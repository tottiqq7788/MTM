from __future__ import annotations

import argparse
import json
import re
import subprocess
from pathlib import Path


# This copy audits one repository. The script lives at
# governance/architecture/tools/audit_project.py; product files live in the
# parent of governance/.
GOVERNANCE_ROOT = Path(__file__).resolve().parents[2]
PROJECT_ROOT = GOVERNANCE_ROOT.parent
SHA = re.compile(r"^[0-9a-f]{40}$")


def read_json(path: Path, errors: list[str]) -> dict:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        errors.append(f"missing file: {path}")
        return {}
    except json.JSONDecodeError as error:
        errors.append(f"invalid JSON: {path}: {error}")
        return {}
    if not isinstance(value, dict):
        errors.append(f"expected object: {path}")
        return {}
    return value


def unique_ids(items: object, label: str, errors: list[str]) -> set[str]:
    if not isinstance(items, list):
        errors.append(f"{label} must be an array")
        return set()
    ids: list[str] = []
    for index, item in enumerate(items):
        if not isinstance(item, dict) or not isinstance(item.get("id"), str) or not item["id"]:
            errors.append(f"{label}[{index}] has no stable id")
            continue
        ids.append(item["id"])
    duplicates = sorted({item for item in ids if ids.count(item) > 1})
    if duplicates:
        errors.append(f"duplicate {label} ids: {', '.join(duplicates)}")
    return set(ids)


def resolve_target(target: Path | None) -> list[str]:
    """Accept this project root or its governance/ directory. Anything else is refused."""
    if target is None:
        return []
    resolved = target.expanduser().resolve()
    if resolved in {PROJECT_ROOT, GOVERNANCE_ROOT}:
        return []
    return [
        "this audit only covers "
        f"{PROJECT_ROOT} (governance data in {GOVERNANCE_ROOT}); got {resolved}"
    ]


def baseline_errors(baseline: object) -> list[str]:
    if not isinstance(baseline, dict) or baseline.get("status") not in {"frozen", "unversioned", "candidate"}:
        return ["invalid baseline declaration"]
    status = baseline.get("status")
    commit = baseline.get("commit")
    if status == "unversioned":
        if commit != "unversioned":
            return ["unversioned baseline commit must be the string unversioned"]
        return []
    if status != "frozen":
        return []
    if not isinstance(commit, str) or not SHA.fullmatch(commit):
        return ["frozen baseline commit must be a 40-character hex sha"]
    result = subprocess.run(
        ["git", "-C", str(PROJECT_ROOT), "rev-parse", "--verify", f"{commit}^{{commit}}"],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode != 0:
        return [f"frozen baseline commit is not in this repository: {commit}"]
    return []


def audit() -> list[str]:
    errors: list[str] = []
    protocol = PROJECT_ROOT / "AGENTS.md"
    if not protocol.is_file():
        errors.append(f"missing project agent protocol: {protocol}")
    merged_copy = GOVERNANCE_ROOT / "AGENTS.md"
    if merged_copy.exists():
        errors.append(
            "governance/AGENTS.md must stay merged into the project-root AGENTS.md"
        )

    architecture = GOVERNANCE_ROOT / "architecture"
    manifest = read_json(architecture / "governance.json", errors)
    if manifest.get("schema_version") != "governance-manifest:v0.1":
        errors.append("unsupported or missing governance manifest schema_version")
    if manifest.get("project_id") != PROJECT_ROOT.name:
        errors.append(f"project_id must be {PROJECT_ROOT.name}")
    if manifest.get("mode") not in {"new", "existing"}:
        errors.append("governance mode must be new or existing")
    errors.extend(baseline_errors(manifest.get("baseline")))

    paths = manifest.get("paths") if isinstance(manifest.get("paths"), dict) else {}
    for name in ("semantic_map", "contracts", "inventories", "work_packages", "evidence"):
        value = paths.get(name)
        if not isinstance(value, str) or not (GOVERNANCE_ROOT / value).exists():
            errors.append(f"manifest path is missing or unresolved: {name}")

    semantic_path = GOVERNANCE_ROOT / paths.get("semantic_map", "architecture/traceability/semantic-map.json")
    semantic = read_json(semantic_path, errors)
    if semantic.get("schema_version") != "semantic-map:v0.1":
        errors.append("unsupported or missing semantic map schema_version")
    l0_ids = unique_ids(semantic.get("l0_rules"), "l0_rules", errors)
    l1_ids = unique_ids(semantic.get("l1_responsibilities"), "l1_responsibilities", errors)
    unique_ids(semantic.get("l2_components"), "l2_components", errors)

    for item in semantic.get("l1_responsibilities", []) if isinstance(semantic.get("l1_responsibilities"), list) else []:
        for reference in item.get("l0_refs", []):
            if reference not in l0_ids:
                errors.append(f"L1 {item.get('id')} references unknown L0 {reference}")
    for item in semantic.get("l2_components", []) if isinstance(semantic.get("l2_components"), list) else []:
        for reference in item.get("l1_refs", []):
            if reference not in l1_ids:
                errors.append(f"L2 {item.get('id')} references unknown L1 {reference}")

    envelopes = architecture / "task-envelopes"
    for path in sorted(envelopes.glob("*.json")) if envelopes.exists() else []:
        envelope = read_json(path, errors)
        required = ("schema_version", "task_id", "role", "baseline_commit", "allowed_scope", "l0_impact", "required_evidence", "stop_conditions")
        for field in required:
            if field not in envelope:
                errors.append(f"task envelope {path.name} missing {field}")
        if envelope.get("l0_impact") in {"modify_existing", "add_new"} and not envelope.get("l0_rule_ids"):
            errors.append(f"task envelope {path.name} changes L0 without l0_rule_ids")

    return errors


def report(errors: list[str]) -> int:
    payload = {
        "project_root": str(PROJECT_ROOT),
        "governance_root": str(GOVERNANCE_ROOT),
        "scope": "structure_and_references_only",
        "runtime_evidence": "not_evaluated",
    }
    if errors:
        payload["status"] = "failed"
        payload["errors"] = errors
        print(json.dumps(payload, ensure_ascii=False, indent=2))
        return 1
    payload["status"] = "passed"
    print(json.dumps(payload, ensure_ascii=False, indent=2))
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Audit the mtm governance layout")
    parser.add_argument(
        "--target",
        type=Path,
        default=None,
        help="This project root or its governance/ directory. Default: this repository.",
    )
    args = parser.parse_args()
    errors = resolve_target(args.target)
    if not errors:
        errors = audit()
    return report(errors)


if __name__ == "__main__":
    raise SystemExit(main())
