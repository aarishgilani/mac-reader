#!/bin/bash
# Builds Page Reader and installs it in ~/Applications.
#   bash install.sh              app + neural voice (about 350 MB plus Python packages)
#   bash install.sh --no-voice   app only, using the voices built into macOS
set -euo pipefail
cd "$(dirname "$0")"

ID=ca.local.pagereader
APP="$HOME/Applications/Page Reader.app"
DATA="$HOME/Library/Application Support/PageReader"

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
swiftc -O -swift-version 5 -parse-as-library -suppress-warnings -target "$(uname -m)-apple-macos14.0" \
    Sources/Core/*.swift Sources/App/*.swift -o "$BUILD/PageReader"

osascript -e "if application id \"$ID\" is running then tell application id \"$ID\" to quit" >/dev/null 2>&1 || true
if [ -d "$APP" ]; then
    # A rebuilt app counts as a new one, so clear its old permissions to be asked again.
    tccutil reset ScreenCapture $ID >/dev/null || true
    tccutil reset Accessibility $ID >/dev/null || true
fi
mkdir -p "$APP/Contents/MacOS"
cp "$BUILD/PageReader" "$APP/Contents/MacOS/PageReader"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - --identifier $ID "$APP"

if [ "${1:-}" = "--no-voice" ]; then
    echo "Skipped the neural voice."
elif [ "$(uname -m)" != arm64 ]; then
    echo "The neural voice needs an Apple silicon Mac; the built-in macOS voices will be used."
else
    echo "Installing the neural voice (one time, a few minutes)..."
    mkdir -p "$DATA/model"
    rm -f "$DATA/installed"
    cp voice/*.py "$DATA/"
    # uv fetches its own Python 3.12, so nothing else on the Mac is touched.
    python3 -m venv "$DATA/setup"
    "$DATA/setup/bin/pip" install --quiet --disable-pip-version-check uv
    "$DATA/setup/bin/uv" venv --quiet --allow-existing --python 3.12 "$DATA/venv"
    "$DATA/setup/bin/uv" pip install --quiet --python "$DATA/venv/bin/python" -r voice/requirements.txt

    fetch() {   # name, sha256
        local file="$DATA/model/$1"
        if ! echo "$2  $file" | shasum -a 256 -c - >/dev/null 2>&1; then
            curl -L --fail --progress-bar -o "$file" \
                "https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/$1"
            echo "$2  $file" | shasum -a 256 -c - >/dev/null || { echo "$1 did not download correctly. Run this again."; exit 1; }
        fi
    }
    fetch kokoro-v1.0.onnx 7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5
    fetch voices-v1.0.bin bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d
    touch "$DATA/installed"
fi

open "$APP"
echo "Done. Look for the book icon in the menu bar."
