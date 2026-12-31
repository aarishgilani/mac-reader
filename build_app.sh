#!/bin/bash
# Builds "Page Reader.app" into a folder: bash build_app.sh <folder> [arch ...]
set -euo pipefail
cd "$(dirname "$0")"
OUT=$1; shift
ARCHS=("${@:-$(uname -m)}")
APP="$OUT/Page Reader.app"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

for arch in "${ARCHS[@]}"; do
    swiftc -O -swift-version 5 -parse-as-library -suppress-warnings -target "$arch-apple-macos14.0" \
        Sources/Core/*.swift Sources/App/*.swift -o "$WORK/$arch"
done
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/voice" "$WORK/icon.iconset"
lipo -create $(printf "$WORK/%s " "${ARCHS[@]}") -output "$APP/Contents/MacOS/PageReader"
cp Info.plist "$APP/Contents/"
cp voice/*.py voice/*.sh voice/requirements.txt "$APP/Contents/Resources/voice/"
for size in 16 32 128 256 512; do
    sips -z $size $size icon.png --out "$WORK/icon.iconset/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) icon.png --out "$WORK/icon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/icon.iconset" -o "$APP/Contents/Resources/icon.icns"
codesign --force --sign - --identifier ca.local.pagereader "$APP"
