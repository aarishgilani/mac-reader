#!/bin/bash
# Downloads the offline neural voice into ~/Library/Application Support/Readingale.
# Run by the app's "Add the natural voice" button and by install.sh. Prints progress, one line at a time.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DATA="$HOME/Library/Application Support/Readingale"

[ "$(uname -m)" = arm64 ] || { echo "The natural voice needs an Apple silicon Mac."; exit 1; }
mkdir -p "$DATA/model"
# If Readingale was reopened part way, stop what the earlier download left running: two would spoil each other's files.
pkill -f "$DATA/(setup/|model/|uv.zip)" && sleep 1 || true
rm -f "$DATA/installed"

matches() { echo "$2  $1" | shasum -a 256 -c - >/dev/null 2>&1; }

fetch() {   # url, file, sha256, bytes, label
    matches "$2" "$3" && return
    curl -sSL --fail --retry 3 -o "$2.part" "$1" &
    local pid=$! size
    while kill -0 $pid 2>/dev/null; do
        size=$(stat -f%z "$2.part" 2>/dev/null || echo 0)
        echo "$5: $((size * 100 / $4))%"
        sleep 1
    done
    wait $pid || { echo "Download failed. Check your internet connection and try again."; exit 1; }
    matches "$2.part" "$3" || { rm -f "$2.part"; echo "A download was damaged. Please try again."; exit 1; }
    mv "$2.part" "$2"
}

# uv brings its own Python, so nothing else on the Mac is needed or changed.
fetch https://files.pythonhosted.org/packages/4f/b6/53273f03693939d28b735d44d37dadd578187efefab8f91e1b3fdfb5dbfe/uv-0.14.0-py3-none-macosx_11_0_arm64.whl \
    "$DATA/uv.zip" facb765f1064d5831935155ff350e181a691aeb57671edac3df03e4fc19c43ee 14868923 "Getting ready"
rm -rf "$DATA/setup"
unzip -q "$DATA/uv.zip" -d "$DATA/setup"
UV=$(find "$DATA/setup" -name uv -type f | head -1)
chmod +x "$UV"

echo "Setting up the voice engine..."
"$UV" venv --quiet --allow-existing --python 3.12 --managed-python "$DATA/venv"
"$UV" pip install --quiet --python "$DATA/venv/bin/python" -r "$HERE/requirements.txt"

MODELS=https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0
fetch $MODELS/voices-v1.0.bin "$DATA/model/voices-v1.0.bin" \
    bca610b8308e8d99f32e6fe4197e7ec01679264efed0cac9140fe9c29f1fbf7d 28214398 "Downloading voices"
fetch $MODELS/kokoro-v1.0.onnx "$DATA/model/kokoro-v1.0.onnx" \
    7d5df8ecf7d4b1878015a32686053fd0eebe2bc377234608764cc0ef3636a6c5 325532387 "Downloading the voice model"

touch "$DATA/installed"
echo "The natural voice is ready."
