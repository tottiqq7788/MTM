本项目规范在 `governance/`，先读那里的 `AGENTS.md`。

规范：`governanceStandard` v0.1.1，规范根 `governance/`（子目录，`--mode existing`）。项目事实以 `governance/architecture/governance.json` 为准。治理骨架已接入，onboarding 尚未完成；下一步是「存量系统发现」。不要从代码自动批准 L0。

`governance/architecture/tools/audit_project.py --target .` 只扫规范根，看不到本目录的源码。审源码时指定 `--target ..`。
