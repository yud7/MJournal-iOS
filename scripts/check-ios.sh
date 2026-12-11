#!/bin/bash
# Works without Simulator.app. The iOS runtime and simctl must be installed.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -x /Applications/Xcode.app/Contents/Developer/usr/bin/simctl ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
device="$(bash scripts/device.sh)"
out="${1:-$PWD/.build/iphone-check}"
mkdir -p "$out"
xcrun simctl bootstatus "$device" -b >/dev/null
app="$(MJ_CHECK=1 bash scripts/build-simulator.sh)"
id=ru.mjournal.demo.check
xcrun simctl install "$device" "$app"
data="$(xcrun simctl get_app_container "$device" "$id" data)"
report="$data/Documents/result.txt"
number=0
for step in start squads initial editor saved reopened blocked card attendance roster stats; do
    number=$((number+1))
    xcrun simctl launch --terminate-running-process "$device" "$id" -AppleLanguages '(ru)' -AppleLocale ru_RU "$step" >/dev/null
    for attempt in {1..100}; do
        if [[ -s "$report" ]] && grep -q "^$step " "$report"; then break; fi
        sleep 0.2
    done
    if ! grep -q "^$step PASS" "$report"; then
        echo "Не прошёл этап $step" >&2
        exit 1
    fi
    echo "$(cat "$report")"
    xcrun simctl io "$device" screenshot "$(printf '%s/%02d-%s.png' "$out" "$number" "$step")" 2>/dev/null
done
xcrun simctl terminate "$device" "$id"
