#!/bin/bash
# Downloads Sparkle, which installs updates, into .sparkle once. https://sparkle-project.org
set -euo pipefail
cd "$(dirname "$0")"
VERSION=2.11.2
SHA=5bf1bedbee125ed4de7fa2499969976ba5bd8e2a5bd0c2e3a6ad8757178ac528
[ "$(cat .sparkle/version 2>/dev/null)" != $VERSION ] || exit 0
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
curl -fsSL --retry 3 -o "$WORK/sparkle.tar.xz" \
    "https://github.com/sparkle-project/Sparkle/releases/download/$VERSION/Sparkle-$VERSION.tar.xz"
echo "$SHA  $WORK/sparkle.tar.xz" | shasum -a 256 -c - >/dev/null || { echo "The Sparkle download is not the expected file."; exit 1; }
rm -rf .sparkle
mkdir .sparkle
tar -xf "$WORK/sparkle.tar.xz" -C .sparkle
echo $VERSION > .sparkle/version
