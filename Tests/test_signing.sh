#!/bin/bash
# Signs two different builds with a throwaway certificate and checks macOS would treat them as the same app.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
use() {
    bash make_certificate.sh --local "$WORK/$1"
    SIGNING_CERTIFICATE=$(base64 -i "$WORK/$1/certificate.p12") SIGNING_PASSWORD=$(cat "$WORK/$1/password.txt")
    export SIGNING_CERTIFICATE SIGNING_PASSWORD
}
hash_of() { codesign -dvvv "$1" 2>&1 | sed -n 's/^CDHash=//p'; }

use first
bash build_app.sh "$WORK/one"
ditto "$WORK/one" "$WORK/two"; ditto "$WORK/one" "$WORK/other"
/usr/libexec/PlistBuddy -c "Set CFBundleShortVersionString 9.9.9" "$WORK/two/Readingale.app/Contents/Info.plist"
bash sign_app.sh "$WORK/one/Readingale.app"
bash sign_app.sh "$WORK/two/Readingale.app"
RULE=$(codesign -d -r- "$WORK/one/Readingale.app" 2>/dev/null | sed -n 's/^designated => //p')
[ -n "$RULE" ] && [[ $RULE != cdhash* ]] || { echo "FAILED: tied to one build: $RULE"; exit 1; }
[ "$(hash_of "$WORK/one/Readingale.app")" != "$(hash_of "$WORK/two/Readingale.app")" ] || { echo "FAILED: builds are the same"; exit 1; }
codesign --verify -R="$RULE" "$WORK/two/Readingale.app" || { echo "FAILED: update looks like another app"; exit 1; }
use second
bash sign_app.sh "$WORK/other/Readingale.app"
if codesign --verify -R="$RULE" "$WORK/other/Readingale.app" 2>/dev/null; then echo "FAILED: another certificate was accepted"; exit 1; fi
if bash make_certificate.sh --local "$WORK/first" >/dev/null; then echo "FAILED: replaced a certificate"; exit 1; fi
"$WORK/two/Readingale.app/Contents/MacOS/Readingale" & PID=$!
sleep 4; kill -0 $PID || { echo "FAILED: signed app does not run"; exit 1; }; kill $PID
echo "Signing tests passed"
