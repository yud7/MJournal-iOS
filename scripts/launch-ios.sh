#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -x /Applications/Xcode.app/Contents/Developer/usr/bin/simctl ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
echo "Готовлю iPhone для MJournal…"
device="$(bash scripts/device.sh)"
xcrun simctl bootstatus "$device" -b >/dev/null
mac_major=$(sw_vers -productVersion | cut -d. -f1)
xcode_major=$(xcodebuild -version | awk '/^Xcode / {print int($2)}')
if [[ "$mac_major" -ge 27 && "$xcode_major" -le 15 ]]; then
    echo "На этой связке macOS и Xcode используем фоновый симулятор."
    export MJ_HEADLESS=1
fi
if [[ "${MJ_HEADLESS:-0}" != 1 ]]; then
    open -a Simulator --args -CurrentDeviceUDID "$device"
fi
echo "Собираю приложение…"
bundle="$(bash scripts/build-simulator.sh)"
xcrun simctl install "$device" "$bundle"
xcrun simctl launch --terminate-running-process "$device" ru.mjournal.demo -AppleLanguages '(ru)' -AppleLocale ru_RU
if [[ "${MJ_HEADLESS:-0}" == 1 ]]; then
    mkdir -p .build
    sleep 2
    xcrun simctl io "$device" screenshot "$PWD/.build/iphone.png"
    echo "MJournal запущен на iPhone. Снимок → .build/iphone.png"
else
    echo "MJournal открыт. Нажмите «Войти в журнал» и выберите взвод 101."
fi
