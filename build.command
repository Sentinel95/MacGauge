#!/bin/bash
set -eu
cd "$(dirname "$0")"
swift build -c release
bin=$(swift build -c release --show-bin-path)
app="${MG_OUTPUT:-$PWD}/MacGauge.app"
mkdir -p "$app/Contents/MacOS"
cp "$bin/MacGauge" "$app/Contents/MacOS/MacGauge"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>MacGauge</string>
<key>CFBundleName</key><string>MacGauge</string>
<key>CFBundleIdentifier</key><string>local.macgauge.monitor</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>CFBundleShortVersionString</key><string>0.1.31</string><key>CFBundleVersion</key><string>32</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
if [[ -z "${MG_OUTPUT:-}" ]]; then open "$app"; fi
