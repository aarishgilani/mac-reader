#!/bin/bash
# Clicks through an update to the real latest release: bash tmp/click.sh <out> <name> <public key> <full|window>
OUT=$1; NAME=$2; KEY=$3; mkdir -p "$OUT"; APP=/Applications/Readingale.app
shot() { screencapture -x "$OUT/$1.png"; sips -Z 1100 -s format jpeg -s formatOptions 45 "$OUT/$1.png" --out "$OUT/$1.jpg" >/dev/null; echo "JPG $NAME$1"; base64 -i "$OUT/$1.jpg" | fold -w 20000; echo; echo END; }
ui() { osascript -e 'tell application "System Events" to tell process "Readingale"' -e "$1" -e 'end tell' 2>&1; }
press() { ui "set hit to \"none\"
repeat with e in (entire contents of window 1)
try
if role of e is \"AXButton\" and (title of e is \"$1\" or description of e is \"$1\") then
set hit to \"$1\"
click e
exit repeat
end if
end try
end repeat
return \"clicked \" & hit"; }
texts() { ui 'set out to ""
repeat with e in (entire contents of window 1)
try
if role of e is "AXStaticText" then set out to out & (value of e) & " / "
end try
end repeat
return out'; }
version() { /usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' $APP/Contents/Info.plist; }
pkill -x Readingale; rm -rf $APP; ditto "$RUNNER_TEMP/app/Readingale.app" $APP
/usr/libexec/PlistBuddy -c "Set CFBundleShortVersionString 1.0.0" -c "Set CFBundleVersion 1" -c "Add SUPublicEDKey string $KEY" $APP/Contents/Info.plist
bash sign_app.sh $APP
defaults delete ca.local.readingale 2>/dev/null
open $APP; sleep 7; echo hello > /tmp/note.txt; open -a TextEdit /tmp/note.txt; sleep 3
[ "$4" = full ] && osascript -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window 1 to true' && sleep 3
echo "menu: $(ui 'click menu bar item 1 of menu bar 2')"; sleep 2; texts; shot 1
press "Update"; for i in 1 2 3 4; do sleep 0.7; texts; done; shot 2; sleep 14
echo "$NAME now $(version), running: $(pgrep -x Readingale)"; texts; shot 3
if [ "$NAME" = good ]; then [ "$(version)" = 1.6.1 ] && [ -n "$(pgrep -x Readingale)" ]; else [ "$(version)" = 1.0.0 ] && texts | grep -q "didn't work"; fi || { echo "FAILED: $NAME"; exit 1; }
