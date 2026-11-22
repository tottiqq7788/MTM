#!/usr/bin/env python3
"""Live CLI checks against a running MTM.

Queries run first. Reversible actions are checked by a query before and after,
then restored. Destructive commands are sent without --yes and must be refused.
This script does not sleep the Mac, kill a process, empty the Trash, change
fans, start a recording, read clipboard text, toggle Wi-Fi, or open a window.
"""

import json
import subprocess
import sys

CLI = sys.argv[1] if len(sys.argv) > 1 else "/Applications/MTM (Developer).app/Contents/MacOS/mtm"
BUNDLE = ["--bundle-id", "com.mtm.app.dev"]

QUERIES = [
    "ping",
    "capabilities",
    "feature.list",
    "permission.status",
    "window.list",
    "display.list",
    "audio.volume.get",
    "audio.mute.get",
    "audio.output.list",
    "awake.status",
    "mic.mute.get",
    "monitor.snapshot",
    "port.list",
    "clipboard.list",
    "system.wifi.get",
    "appearance.get",
]

DESTRUCTIVE = [
    ["process.kill", "pid=1"],
    ["trash.empty"],
    ["power.perform", "action=restart"],
    ["power.perform", "action=shutDown"],
    ["power.perform", "action=logOut"],
    ["fan.set", "mode=system"],
    ["app.restart"],
    ["app.uninstall"],
    ["capture.record"],
    ["clipboard.read", "id=00000000-0000-0000-0000-000000000000"],
    ["cleaner.delete"],
    ["todo.delete", "id=00000000-0000-0000-0000-000000000000"],
    ["todo.project.delete", "id=00000000-0000-0000-0000-000000000000"],
]

# Switches whose brief flip does not grab input, move windows, or restart Finder.
SAFE_FEATURES = [
    "pastePlain",
    "urlCleaner",
    "diskImageInstaller",
    "wallpaper",
    "appUpdates",
    "homebrew",
    "cleaningMode",
    "shelf",
    "scratchpad",
    "textSnippets",
    "quickLauncher",
]

EXIT_FOR = {
    "usage": 1,
    "app_not_running": 2,
    "feature_unavailable": 3,
    "permission_required": 4,
    "needs_confirmation": 5,
    "not_headless": 6,
    "failed": 7,
}

failures = []
skips = []


def note(message):
    failures.append(message)
    print(f"FAIL {message}")


def skip(message):
    skips.append(message)
    print(f"SKIP {message}")


def run(args, yes=False):
    command = [CLI, *BUNDLE, *(["--yes"] if yes else []), *args]
    completed = subprocess.run(command, capture_output=True, text=True)
    text = completed.stdout.strip()
    line = text.splitlines()[-1] if text else ""
    try:
        body = json.loads(line)
    except json.JSONDecodeError:
        note(f"{' '.join(args)} did not return JSON (exit {completed.returncode}): {line!r} {completed.stderr!r}")
        return completed.returncode, None
    if not isinstance(body, dict) or "ok" not in body:
        note(f"{' '.join(args)} JSON has no ok field: {line}")
        return completed.returncode, None
    error = body.get("error") or {}
    code = error.get("code")
    if body.get("ok"):
        expected = 0
    else:
        expected = EXIT_FOR.get(code)
    if expected is None or completed.returncode != expected:
        note(f"{' '.join(args)} exit {completed.returncode} does not match {code or 'ok'}")
    elif body.get("ok") and body.get("error") is not None:
        note(f"{' '.join(args)} is ok and also has an error")
    elif not body.get("ok") and not error.get("message"):
        note(f"{' '.join(args)} failed without a message")
    return completed.returncode, body


def data_of(body):
    if not body or not body.get("ok"):
        return None
    data = body.get("data")
    return data if isinstance(data, dict) else None


def features(body):
    data = data_of(body)
    rows = data.get("features") if data else None
    return rows if isinstance(rows, list) else []


def feature_row(rows, name):
    for row in rows:
        if isinstance(row, dict) and row.get("id") == name:
            return row
    return None


def switch_enabled(row, key):
    for item in row.get("switches") or []:
        if isinstance(item, dict) and item.get("key") == key:
            return item.get("enabled")
    return None


def main():
    results = {}
    for query in QUERIES:
        code, body = run([query])
        results[query] = body
        print(f"QUERY {query} exit={code} ok={None if body is None else body.get('ok')}")
        if query == "ping" and (body is None or not body.get("ok")):
            note("ping did not reach a running MTM; later checks would be meaningless")
            return finish()

    catalog = data_of(results["capabilities"])
    commands = catalog.get("commands") if catalog else None
    if not isinstance(commands, list) or not commands:
        note("capabilities did not list commands")
    else:
        ids = [item.get("id") for item in commands if isinstance(item, dict)]
        if len(ids) != len(set(ids)):
            note("capabilities repeats a command id")
        missing = [query for query in QUERIES if query not in ids]
        if missing:
            note(f"capabilities is missing {', '.join(missing)}")
        if catalog.get("protocol") != 1:
            note(f"protocol is {catalog.get('protocol')}, expected 1")
        by_id = {item.get("id"): item for item in commands if isinstance(item, dict)}
        layout_choices = (by_id.get("window.layout") or {}).get("choices") or []
        if "leftHalf" not in layout_choices or "restore" not in layout_choices:
            note("window.layout does not publish its layout names")
        settings_choices = (by_id.get("open.settings") or {}).get("choices") or []
        if "general" not in settings_choices or "about" not in settings_choices:
            note("open.settings does not publish its page names")
        print(f"QUERY capabilities count={len(ids)}")

    listed = features(results["feature.list"])
    if results["feature.list"] and results["feature.list"].get("ok") and not listed:
        note("feature.list succeeded with no features")

    clipboard = data_of(results["clipboard.list"])
    if clipboard:
        for entry in clipboard.get("entries") or []:
            if isinstance(entry, dict) and "text" in entry:
                note("clipboard.list included entry text")
                break

    snapshot = data_of(results["monitor.snapshot"])
    if snapshot:
        leaked = [key for key in snapshot if "history" in key.lower() or "History" in key]
        if leaked:
            note(f"monitor.snapshot included history: {', '.join(leaked)}")

    _, again = run(["feature.list"])
    if features(again) != listed:
        note("queries changed feature.list")

    # Non-mutating operation paths.
    run(["feature.set"])
    run(["window.layout", "action=notARealAction"])
    run(["audio.volume.set", "percent=101"])
    run(["display.brightness.set", "percent=101"])
    run(["awake.set", "minutes=7"])

    exercise_switch(listed)
    exercise_volume(results["audio.volume.get"], results["audio.mute.get"])
    exercise_brightness(results["display.list"])
    exercise_awake(results["awake.status"])
    exercise_appearance(results["appearance.get"])
    exercise_microphone(results["mic.mute.get"])

    for args in DESTRUCTIVE:
        code, body = run(args)
        refused = body and not body.get("ok") and (body.get("error") or {}).get("code") == "needs_confirmation"
        print(f"REFUSE {' '.join(args)} exit={code} refused={bool(refused)}")
        if not refused:
            note(f"{' '.join(args)} without --yes was not needs_confirmation")

    for command, feature in (("app.uninstall", "uninstaller"), ("cleaner.delete", "cleaner")):
        row = feature_row(listed, feature)
        code, body = run([command], yes=True)
        if row and row.get("available"):
            headless = body and (body.get("error") or {}).get("code") == "not_headless"
            print(f"HEADLESS {command} exit={code}")
            if not headless:
                note(f"{command} --yes did not stay in the review window")
        else:
            print(f"HEADLESS {command} exit={code} feature-off")

    return finish()


def exercise_switch(listed):
    chosen = None
    for name in SAFE_FEATURES:
        row = feature_row(listed, name)
        switches = (row or {}).get("switches") or []
        if row and row.get("available") and len(switches) == 1 and "key" in switches[0]:
            chosen = (name, switches[0]["key"], bool(switches[0].get("enabled")))
            break
    if chosen is None:
        skip("no safe installed switch to flip")
        return
    name, key, before = chosen
    target = not before
    print(f"ACTION feature.set {name} {before} -> {target}")
    try:
        run(["feature.set", f"feature={name}", f"key={key}", f"enabled={str(target).lower()}"])
        _, body = run(["feature.list"])
        row = feature_row(features(body), name)
        seen = switch_enabled(row, key) if row else None
        if seen is not target:
            note(f"feature.list did not show {name} {key} as {target}")
    finally:
        run(["feature.set", f"feature={name}", f"key={key}", f"enabled={str(before).lower()}"])
        _, body = run(["feature.list"])
        row = feature_row(features(body), name)
        seen = switch_enabled(row, key) if row else None
        if seen is not before:
            note(f"feature.set did not restore {name} {key} to {before}")


def exercise_volume(volume_body, mute_body):
    volume = data_of(volume_body)
    if volume is None or not isinstance(volume.get("percent"), int):
        skip("volume query is unavailable")
        return
    current = volume["percent"]
    target = 1 if current == 0 else current - 1
    mute = data_of(mute_body) or {}
    muted = mute.get("muted") if mute.get("supported") else None
    print(f"ACTION audio.volume.set {current} -> {target}")
    try:
        run(["audio.volume.set", f"percent={target}"])
        _, after = run(["audio.volume.get"])
        seen = (data_of(after) or {}).get("percent")
        if not isinstance(seen, int) or abs(seen - target) > 1:
            note(f"audio.volume.get read {seen} after setting {target}")
    finally:
        run(["audio.volume.set", f"percent={current}"])
        if muted is True:
            run(["audio.mute.set", "muted=true"])
        _, restored = run(["audio.volume.get"])
        seen = (data_of(restored) or {}).get("percent")
        if not isinstance(seen, int) or abs(seen - current) > 1:
            note(f"audio.volume.get did not restore {current}; it reads {seen}")


def exercise_brightness(display_body):
    data = data_of(display_body)
    if data is None:
        skip("display query is unavailable")
        return
    if data.get("enabled") is not True:
        skip("brightness control is off")
        return
    displays = [item for item in data.get("displays") or [] if isinstance(item, dict)]
    chosen = next((item for item in displays if item.get("readable") and isinstance(item.get("brightness"), int)), None)
    if chosen is None:
        chosen = next((item for item in displays if isinstance(item.get("brightness"), int)), None)
    if chosen is None:
        skip("no display reported a brightness percent")
        return
    current = chosen["brightness"]
    target = 1 if current <= 1 else current - 1
    display = chosen.get("id")
    set_args = ["display.brightness.set", f"percent={target}"]
    restore_args = ["display.brightness.set", f"percent={current}"]
    if isinstance(display, int):
        set_args.append(f"display={display}")
        restore_args.append(f"display={display}")
    print(f"ACTION display.brightness.set {current} -> {target}")
    try:
        code, body = run(set_args)
        if body and body.get("ok"):
            reported = (data_of(body) or {}).get("percent")
            if reported != target:
                note(f"brightness set reported {reported}, not {target}")
        elif code not in (3, 4, 7):
            note(f"brightness set failed with exit {code}")
    finally:
        run(restore_args)


def exercise_awake(status_body):
    status = data_of(status_body)
    if status is None:
        skip("keep awake query is unavailable")
        return
    if status.get("active") is True:
        skip("keep awake is already active, left untouched")
        return
    print("ACTION awake.set 15 then 0")
    try:
        run(["awake.set", "minutes=15"])
        _, mid = run(["awake.status"])
        if (data_of(mid) or {}).get("active") is not True:
            note("awake.status did not become active after 15 minutes")
    finally:
        run(["awake.set", "minutes=0"])
        _, end = run(["awake.status"])
        if (data_of(end) or {}).get("active") is not False:
            note("awake.status did not return to inactive")


def exercise_appearance(status_body):
    status = data_of(status_body)
    if status is None or not isinstance(status.get("dark"), bool):
        skip("appearance query is unavailable")
        return
    current = status["dark"]
    target = not current
    print(f"ACTION toggle.dark-mode {current} -> {target}")
    try:
        run(["toggle.dark-mode", f"dark={str(target).lower()}"])
        _, mid = run(["appearance.get"])
        if (data_of(mid) or {}).get("dark") is not target:
            note(f"appearance.get did not become {target}")
    finally:
        run(["toggle.dark-mode", f"dark={str(current).lower()}"])
        _, end = run(["appearance.get"])
        if (data_of(end) or {}).get("dark") is not current:
            note(f"appearance.get did not restore {current}")


def exercise_microphone(status_body):
    status = data_of(status_body)
    if status is None or not isinstance(status.get("muted"), bool):
        skip("microphone query is unavailable")
        return
    current = status["muted"]
    target = not current
    print(f"ACTION mic.mute.set {current} -> {target}")
    try:
        run(["mic.mute.set", f"muted={str(target).lower()}"])
        _, mid = run(["mic.mute.get"])
        if (data_of(mid) or {}).get("muted") is not target:
            note(f"mic.mute.get did not become {target}")
    finally:
        run(["mic.mute.set", f"muted={str(current).lower()}"])
        _, end = run(["mic.mute.get"])
        if (data_of(end) or {}).get("muted") is not current:
            note(f"mic.mute.get did not restore {current}")


def finish():
    print(f"RESULT failures={len(failures)} skips={len(skips)}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
