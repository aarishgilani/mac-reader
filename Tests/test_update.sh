#!/bin/bash
# Installs a signed build, updates it over a local web server, and checks a forged update is refused.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
WORK=$(cd "$WORK" && pwd -P)
SERVER=
trap 'pkill -f "$WORK" || true; [ -z "$SERVER" ] || kill $SERVER 2>/dev/null || true; rm -rf "$WORK"' EXIT
fail() { echo "FAILED: $1"; exit 1; }
APP="$WORK/installed/Readingale.app"
version() { /usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist"; }
set_plist() { /usr/libexec/PlistBuddy -c "$2" "$1/Readingale.app/Contents/Info.plist"; }

bash make_certificate.sh --local "$WORK/keys"
bash make_update_key.sh --local "$WORK/keys"
bash make_update_key.sh --local "$WORK/forged"
KEPT=$(cat "$WORK/keys/update_key.txt")
bash make_update_key.sh --local "$WORK/keys"
[ "$KEPT" = "$(cat "$WORK/keys/update_key.txt")" ] || fail "the update key was replaced"
SIGNING_CERTIFICATE=$(base64 -i "$WORK/keys/certificate.p12") SIGNING_PASSWORD=$(cat "$WORK/keys/password.txt")
export SIGNING_CERTIFICATE SIGNING_PASSWORD

bash build_app.sh "$WORK/installed"
set_plist "$WORK/installed" "Add SUPublicEDKey string $(swift public_key.swift < "$WORK/keys/update_key.txt")"
set_plist "$WORK/installed" "Set PostHogKey ''"   # tests are not readers
mkdir "$WORK/site"
for number in 8 9; do
    ditto "$WORK/installed" "$WORK/v$number"
    set_plist "$WORK/v$number" "Set CFBundleShortVersionString $number.0.0"
    set_plist "$WORK/v$number" "Set CFBundleVersion 900$number"
    bash sign_app.sh "$WORK/v$number/Readingale.app"
    ln -s /Applications "$WORK/v$number/Applications"
    bash make_dmg.sh "$WORK/v$number" "$WORK/site/v$number.dmg"
done
set_plist "$WORK/installed" "Set CFBundleVersion 1"
bash sign_app.sh "$APP"
RULE=$(codesign -d -r- "$APP" 2>/dev/null | sed -n 's/^designated => //p')

PORT=8765
python3 -m http.server $PORT --bind 127.0.0.1 --directory "$WORK/site" >/dev/null 2>&1 & SERVER=$!
feed() { # <key folder> <number>
    UPDATE_KEY=$(cat "$WORK/$1/update_key.txt") bash make_appcast.sh "$WORK/site/v$2.dmg" $2.0.0 900$2 \
        "http://127.0.0.1:$PORT/v$2.dmg" <<< "• Louder & <clearer>" > "$WORK/site/$1-$2.xml"
}
feed keys 8; feed forged 9
swiftc -swift-version 5 -F .sparkle -framework Sparkle -Xlinker -rpath -Xlinker "$WORK/v8/Readingale.app/Contents/Frameworks" \
    Tests/updater/main.swift -o "$WORK/updater"

"$APP/Contents/MacOS/Readingale" & OLD=$!
sleep 3; kill -0 $OLD || fail "the app does not run"
OUT=$("$WORK/updater" "$APP" "http://127.0.0.1:$PORT/keys-8.xml"); echo "$OUT"
[ "$(tail -1 <<< "$OUT")" = updated ] && [ "$(version)" = 8.0.0 ] || fail "the update was not installed"
grep -q "• Louder & <clearer>" <<< "$OUT" || fail "the notes are damaged"
codesign --verify --deep --strict -R="$RULE" "$APP" || fail "the updated app looks like another app"
sleep 3; if kill -0 $OLD 2>/dev/null; then fail "the old version is still running"; fi
pgrep -f "$APP/Contents/MacOS/Readingale" >/dev/null || fail "the new version did not open"
xattr -r "$APP" | grep quarantine && fail "macOS would block the update" || true

OUT=$("$WORK/updater" "$APP" "http://127.0.0.1:$PORT/keys-8.xml"); echo "$OUT"
[ "$OUT" = "nothing new" ] || fail "offered the same version again"
OUT=$("$WORK/updater" "$APP" "http://127.0.0.1:$PORT/forged-9.xml"); echo "$OUT"
grep -q "^refused" <<< "$OUT" && [ "$(version)" = 8.0.0 ] || fail "a forged update was accepted"
echo "Update tests passed"
