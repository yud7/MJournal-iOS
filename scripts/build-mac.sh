#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && -x /Applications/Xcode.app/Contents/Developer/usr/bin/simctl ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
sdk="$(xcrun --sdk macosx --show-sdk-path)"
ios="$sdk/System/iOSSupport"
arch="$(uname -m)"
dest="${TMPDIR:-/tmp}/MJournal-$UID"
umask 077
mkdir -p "$dest"
key="$( { echo "mac $sdk $arch"; shasum -a 256 "$0" app/Domain/*.swift app/Data/*.swift app/UI/*.swift app/MJournalApp.swift app/Assets.xcassets/AppIcon.appiconset/AppIcon.png; } | shasum -a 256 | cut -d ' ' -f1)"
cached="$dest/$key/MJournal.app"
if [[ -x "$cached/Contents/MacOS/MJournal" ]] && codesign -v "$cached" 2>/dev/null; then
    echo "$cached"
    exit 0
fi
temp="$(mktemp -d "$dest/mac.XXXXXX")"
app="$temp/MJournal.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
xcrun --sdk macosx swiftc -sdk "$sdk" -target "$arch-apple-ios17.0-macabi" \
    -F "$ios/System/Library/Frameworks" -I "$ios/usr/include" -L "$ios/usr/lib" \
    -module-name MJournal -parse-as-library app/Domain/*.swift app/Data/*.swift app/UI/*.swift \
    app/MJournalApp.swift -o "$app/Contents/MacOS/MJournal"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MJournal</string>
<key>CFBundleName</key><string>MJournal</string>
<key>CFBundleIdentifier</key><string>ru.mjournal.demo.mac</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleDevelopmentRegion</key><string>ru</string>
<key>CFBundleShortVersionString</key><string>1.0.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleIconFile</key><string>MJournal</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>UIUserInterfaceIdiomMac</key><false/>
<key>UIDeviceFamily</key><array><integer>2</integer></array>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>UIApplicationSceneManifest</key><dict><key>UIApplicationSupportsMultipleScenes</key><false/></dict>
</dict></plist>
PLIST
mkdir "$temp/MJournal.iconset"
for size in 16 32 128 256 512; do
    for scale in 1 2; do
        px=$((size*scale))
        suffix=""
        if [[ "$scale" == 2 ]]; then suffix="@2x"; fi
        sips -z "$px" "$px" app/Assets.xcassets/AppIcon.appiconset/AppIcon.png \
            --out "$temp/MJournal.iconset/icon_${size}x${size}${suffix}.png" >/dev/null
    done
done
iconutil -c icns "$temp/MJournal.iconset" -o "$app/Contents/Resources/MJournal.icns"
cat > "$temp/entitlements.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>com.apple.security.app-sandbox</key><true/></dict></plist>
PLIST
codesign --force --sign - --entitlements "$temp/entitlements.plist" "$app" >&2
if [[ ! -e "$dest/$key" ]]; then
    mv "$temp" "$dest/$key"
    echo "$cached"
else
    echo "$app"
fi
