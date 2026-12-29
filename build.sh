#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${1:-build}/Simgeç.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
cp Assets/AppIcon.icns LICENSE-Disbar.txt "$app/Contents/Resources/"
xcrun swiftc -swift-version 6 -parse-as-library -Osize -target arm64-apple-macosx27.3 Sources/*.swift -o "$app/Contents/MacOS/Simgec"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - --options runtime "$app"
codesign --verify --strict --verbose=2 "$app"
