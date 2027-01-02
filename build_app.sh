#!/bin/bash
# Builds "Readingale.app" into a folder: bash build_app.sh <folder> [arch ...]
set -euo pipefail
cd "$(dirname "$0")"
OUT=$1; shift
ARCHS=("${@:-$(uname -m)}")
APP="$OUT/Readingale.app"
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

bash get_sparkle.sh
bash get_posthog.sh "${ARCHS[@]}"
for arch in "${ARCHS[@]}"; do
    swiftc -O -swift-version 5 -parse-as-library -suppress-warnings -target "$arch-apple-macos14.0" \
        -F .sparkle -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
        -I ".posthog/$arch" -I .posthog/source/PostHog/PrivateModules/PostHogObjCExceptionSupport -L ".posthog/$arch" -lPostHog \
        Sources/Core/*.swift Sources/App/*.swift -o "$WORK/$arch"
done
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/voice" "$WORK/icon.iconset"
lipo -create $(printf "$WORK/%s " "${ARCHS[@]}") -output "$APP/Contents/MacOS/Readingale"
cp Info.plist "$APP/Contents/"
cp voice/*.py voice/*.sh voice/requirements.txt "$APP/Contents/Resources/voice/"
for size in 16 32 128 256 512; do
    sips -z $size $size icon.png --out "$WORK/icon.iconset/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) icon.png --out "$WORK/icon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/icon.iconset" -o "$APP/Contents/Resources/icon.icns"
mkdir -p "$APP/Contents/Frameworks"
ditto .sparkle/Sparkle.framework "$APP/Contents/Frameworks/Sparkle.framework"
# Only sandboxed apps need the XPC services, and only developers need the headers.
for extra in XPCServices Headers PrivateHeaders Modules; do
    rm -rf "$APP/Contents/Frameworks/Sparkle.framework/$extra" "$APP/Contents/Frameworks/Sparkle.framework/Versions/B/$extra"
done
cp LICENSE NOTICES.md "$APP/Contents/Resources/"
cp .sparkle/LICENSE "$APP/Contents/Resources/Sparkle-LICENSE.txt"
cp .posthog/source/LICENSE "$APP/Contents/Resources/PostHog-LICENSE.txt"
bash codesign_all.sh "$APP" --sign -
