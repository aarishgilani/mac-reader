#!/bin/bash
# Builds Page Reader from source and installs it in ~/Applications.
#   bash install.sh              app + natural voice (about 350 MB plus Python packages)
#   bash install.sh --no-voice   app only; the voice can be added later from the app
set -euo pipefail
cd "$(dirname "$0")"

ID=ca.local.pagereader
APP="$HOME/Applications/Page Reader.app"

if ! xcode-select -p >/dev/null 2>&1; then
    echo "Apple's command line tools are needed. Finish the installer that opens, then run this again."
    xcode-select --install
    exit 1
fi
if [ "$(sw_vers -productVersion | cut -d. -f1)" -lt 14 ]; then
    echo "Page Reader needs macOS 14 or later."; exit 1
fi

echo "Building the app..."
BUILD=$(mktemp -d)
trap 'rm -rf "$BUILD"' EXIT
bash build_app.sh "$BUILD"

osascript -e "if application id \"$ID\" is running then tell application id \"$ID\" to quit" >/dev/null 2>&1 || true
if [ -d "$APP" ]; then
    # A rebuilt app counts as a new one, so clear its old permissions to be asked again.
    tccutil reset ScreenCapture $ID >/dev/null || true
    tccutil reset Accessibility $ID >/dev/null || true
    rm -rf "$APP"
fi
mkdir -p "$HOME/Applications"
ditto "$BUILD/Page Reader.app" "$APP"

if [ "${1:-}" != "--no-voice" ] && [ "$(uname -m)" = arm64 ]; then
    bash voice/install_voice.sh
fi
open "$APP"
echo "Done. Look for the book icon in the menu bar."
