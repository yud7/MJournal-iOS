#!/bin/bash
set -euo pipefail
# Use a dedicated demo phone. User devices and their contents are never erased.
if [[ -z "${DEVELOPER_DIR:-}" && -x /Applications/Xcode.app/Contents/Developer/usr/bin/simctl ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
if ! xcrun --find simctl >/dev/null 2>&1; then
    echo "Откройте Xcode, установите компоненты и образ симулятора iOS 17 или новее." >&2
    exit 1
fi
python3 - <<'PY'
import json, os, subprocess, sys
def sim(*args):
    return subprocess.check_output(["xcrun", "simctl", *args], text=True)
def version(r):
    return tuple(map(int, r["version"].split(".")))
def main():
    listing = json.loads(sim("list", "--json"))
    runtimes = sorted((r for r in listing["runtimes"] if r["isAvailable"] and
                      ".iOS-" in r["identifier"] and version(r) >= (17,)), key=version, reverse=True)
    if not runtimes:
        sys.exit("Установите iOS Simulator 17 или новее в Xcode → Settings → Platforms / Components.")
    requested = os.environ.get("MJ_DEVICE")
    for runtime in runtimes:
        for device in listing["devices"].get(runtime["identifier"], []):
            if device.get("isAvailable") and (device["udid"] == requested if requested else
                                               device["name"] == "MJournal Demo"):
                print(device["udid"])
                return
    if requested:
        sys.exit("Симулятор MJ_DEVICE не найден.")
    runtime = runtimes[0]
    types = [d for d in runtime.get("supportedDeviceTypes", listing["devicetypes"]) if d["name"].startswith("iPhone")]
    phone = next((t for t in types if t["name"] == "iPhone 15 Pro"), types[0])
    print(sim("create", "MJournal Demo", phone["identifier"], runtime["identifier"]).strip())
main()
PY
