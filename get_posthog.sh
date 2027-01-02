#!/bin/bash
# Downloads PostHog's Swift SDK once and builds it into .posthog/<arch>: bash get_posthog.sh [arch ...]
# Its screen recording, crash reporting, survey and Shortcuts parts are left out. https://github.com/PostHog/posthog-ios
set -euo pipefail
cd "$(dirname "$0")"
VERSION=4.8.0
SHA=e0d96ced37c7b36f9ceb9802263e3d9c44d0f289fc7bfc07956a24f70c5823e7
if [ "$(cat .posthog/version 2>/dev/null)" != $VERSION ]; then
    WORK=$(mktemp -d)
    trap 'rm -rf "$WORK"' EXIT
    curl -fsSL --retry 3 -o "$WORK/posthog.tar.gz" "https://github.com/PostHog/posthog-ios/archive/refs/tags/$VERSION.tar.gz"
    echo "$SHA  $WORK/posthog.tar.gz" | shasum -a 256 -c - >/dev/null || { echo "The PostHog download is not the expected file."; exit 1; }
    rm -rf .posthog
    mkdir -p .posthog/source
    tar -xf "$WORK/posthog.tar.gz" -C .posthog/source --strip-components 1
    echo $VERSION > .posthog/version
fi
for arch in "${@:-$(uname -m)}"; do
    OUT=".posthog/$arch" SDK=.posthog/source/PostHog
    [ ! -e "$OUT/done" ] || continue
    mkdir -p "$OUT"
    for file in "$SDK"/ObjCExceptionSupport/*.m; do
        clang -c -O2 -fobjc-arc -fmodules -target "$arch-apple-macos14.0" -isysroot "$(xcrun --show-sdk-path)" "$file" -o "$OUT/$(basename "$file").o"
    done
    find "$SDK" -name "*.swift" ! -path "*/AppIntents/*" | sed 's/.*/"&"/' > "$OUT/files"
    swiftc -O -whole-module-optimization -swift-version 5 -parse-as-library -suppress-warnings -target "$arch-apple-macos14.0" \
        -D SWIFT_PACKAGE -I "$SDK/PrivateModules/PostHogObjCExceptionSupport" -module-name PostHog \
        -emit-module -emit-module-path "$OUT/PostHog.swiftmodule" -emit-object @"$OUT/files" -o "$OUT/PostHog.o"
    rm -f "$OUT/libPostHog.a"
    libtool -static -o "$OUT/libPostHog.a" "$OUT"/*.o 2>/dev/null
    touch "$OUT/done"
done
