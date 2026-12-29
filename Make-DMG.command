#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
exec > >(tee "$PWD/Make-DMG.log") 2>&1
[[ $(uname -s) == Darwin ]] || { echo "Requires macOS and Xcode."; exit 1; }
out="$PWD/MacGauge-0.1.31.dmg"
[[ ! -e "$out" ]] || { echo "Move the existing DMG before retrying."; exit 1; }
tmp=$(mktemp -d "$PWD/.mg.XXXXXXXX")
cleanup() {
    if [[ -d "$tmp/mount" ]]; then
        hdiutil detach "$tmp/mount" >/dev/null 2>&1 || rmdir "$tmp/mount" 2>/dev/null || return
    fi
    rm -rf "$tmp"
}
trap cleanup EXIT
stage="portable checks"
trap 'echo "Build stopped during $stage (line $LINENO). No new DMG was saved." >&2' ERR
echo "1/4 Testing sensors, pressure, clicks, fixed menu geometry and memory math"
xcrun clang -Wall -Wextra -Werror -ISources/Probe/include Sources/Probe/Logic.c Checks/logic.c -o "$tmp/logic"
"$tmp/logic"
xcrun clang -Wall -Wextra -Werror -ISources/Probe/include Sources/Probe/Logic.c Checks/menu.c -o "$tmp/menu-tests"
"$tmp/menu-tests"
xcrun clang -Wall -Wextra -Werror -ISources/Probe/include Sources/Probe/Logic.c Checks/order.c -o "$tmp/order-tests"
"$tmp/order-tests"
xcrun clang -Wall -Wextra -Werror -ISources/Probe/include Sources/Probe/Ink.c Checks/alignment.c -o "$tmp/alignment"
"$tmp/alignment"
stage="compilation and signing"
echo "2/4 Building and checking the release candidate"
mkdir "$tmp/stage"
MG_OUTPUT="$tmp/stage" bash build.command
app="$tmp/stage/MacGauge.app"
plutil -lint "$app/Contents/Info.plist"
codesign --verify --strict --deep "$app"
stage="menu rendering checks"
"$app/Contents/MacOS/MacGauge" --self-test-menu
stage="menu-only startup"
echo "Checking menu-only startup..."
"$app/Contents/MacOS/MacGauge" --self-test-startup
stage="DMG creation"
echo "3/4 Creating disk image"
ln -s /Applications "$tmp/stage/Applications"
hdiutil create -volname MacGauge -srcfolder "$tmp/stage" -format UDZO -fs HFS+ "$tmp/output.dmg"
stage="DMG verification"
echo "4/4 Verifying disk image and bundled executable"
hdiutil verify "$tmp/output.dmg"
mkdir "$tmp/mount"
hdiutil attach -readonly -nobrowse -mountpoint "$tmp/mount" "$tmp/output.dmg"
codesign --verify --strict --deep "$tmp/mount/MacGauge.app"
cmp "$app/Contents/MacOS/MacGauge" "$tmp/mount/MacGauge.app/Contents/MacOS/MacGauge"
[[ $(readlink "$tmp/mount/Applications") == /Applications ]]
hdiutil detach "$tmp/mount"
mv "$tmp/output.dmg" "$out"
trap - ERR
echo "Verified local build: $out"
open -R "$out" || open "$PWD" || echo "Open the path above in Finder."
