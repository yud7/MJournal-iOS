#!/bin/bash
# Compile the same Swift files as the Xcode target, including on Macs where the
# installed 17.x runtime is older than the SDK shipped with Xcode.
set -euo pipefail
cd "$(dirname "$0")/.."
dest="${1:-${TMPDIR:-/tmp}/MJournal-$UID}"
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
arch="$(uname -m)"
extra=()
source="app/MJournalApp.swift"
bundleID="ru.mjournal.demo"
if [[ "${MJ_CHECK:-0}" == 1 ]]; then
    extra=(-D SIMULATOR_CHECK tests/Simulator/Check.swift)
    bundleID="ru.mjournal.demo.check"
fi
key="$( { echo "$sdk $arch $bundleID"; shasum -a 256 tests/Simulator/Check.swift "$0" app/Domain/*.swift app/Data/*.swift app/UI/*.swift app/MJournalApp.swift app/Assets.xcassets/AppIcon.appiconset/AppIcon.png; } | shasum -a 256 | cut -d ' ' -f1)"
cached="$dest/$key/MJournal.app"
if [[ -x "$cached/MJournal" ]] && codesign -v "$cached" 2>/dev/null; then
    echo "$cached"
    exit 0
fi
umask 077
mkdir -p "$dest"
temp="$(mktemp -d "$dest/compile.XXXXXX")"
app="$temp/MJournal.app"
mkdir -p "$app"
xcrun --sdk iphonesimulator swiftc -sdk "$sdk" -target "$arch-apple-ios17.0-simulator" \
    -module-name MJournal -parse-as-library app/Domain/*.swift app/Data/*.swift app/UI/*.swift \
    "$source" ${extra[@]+"${extra[@]}"} -o "$app/MJournal"
cat > "$app/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MJournal</string>
<key>CFBundleDisplayName</key><string>MJournal</string>
<key>CFBundleName</key><string>MJournal</string>
<key>CFBundleIdentifier</key><string>$bundleID</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>ru</string>
<key>CFBundleSupportedPlatforms</key><array><string>iPhoneSimulator</string></array>
<key>UIDeviceFamily</key><array><integer>1</integer></array>
<key>MinimumOSVersion</key><string>17.0</string>
<key>UILaunchScreen</key><dict/>
<key>CFBundleIcons</key><dict><key>CFBundlePrimaryIcon</key><dict>
<key>CFBundleIconFiles</key><array><string>AppIcon60x60</string></array></dict></dict>
</dict></plist>
PLIST
for scale in 2 3; do
    size=$((60 * scale))
    sips -z "$size" "$size" app/Assets.xcassets/AppIcon.appiconset/AppIcon.png \
        --out "$app/AppIcon60x60@${scale}x.png" >/dev/null
done
codesign --force --sign - "$app" >&2
if [[ ! -e "$dest/$key" ]]; then
    mv "$temp" "$dest/$key"
    echo "$cached"
else
    echo "$app"
fi
