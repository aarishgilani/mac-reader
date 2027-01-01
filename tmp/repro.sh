#!/bin/bash
# Real 1.6.0, real feed: click through the update like a person would.
OUT=$1; VERSION=$2; FRONT=$3; mkdir -p "$OUT"
shot() { screencapture -x "$OUT/$1.png"; sips -Z 1000 -s format jpeg -s formatOptions 45 "$OUT/$1.png" --out "$OUT/$1.jpg" >/dev/null; echo "JPG old$FRONT$1"; base64 -i "$OUT/$1.jpg" | fold -w 20000; echo; echo END; }
state() { osascript -e 'tell application "System Events" to tell process "Readingale" to get {name, subrole, position, size} of windows' -e 'tell application "System Events" to get name of first process whose frontmost is true' 2>&1; }
ui() { osascript -e 'tell application "System Events" to tell process "Readingale"' -e "$1" -e 'end tell' 2>&1; }
sw_vers -productVersion
curl -fsSL -o r.dmg "https://github.com/aarishgilani/mac-reader/releases/download/v$VERSION/Readingale.dmg"
hdiutil attach -quiet -mountpoint /tmp/r r.dmg; pkill -x Readingale; rm -rf /Applications/Readingale.app; ditto /tmp/r/Readingale.app /Applications/Readingale.app; hdiutil detach -quiet /tmp/r
xattr -dr com.apple.quarantine /Applications/Readingale.app 2>/dev/null
defaults delete ca.local.readingale 2>/dev/null
open -a /Applications/Readingale.app; sleep 8
echo hello > /tmp/note.txt; open -a TextEdit /tmp/note.txt; sleep 3
[ "$FRONT" = full ] && osascript -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window 1 to true' && sleep 3
echo "menu: $(ui 'click menu bar item 1 of menu bar 1')"; sleep 2; state; shot 1menu
echo "buttons: $(ui 'get name of every button of entire contents of window 1' | head -c 400)"
ui 'set hit to ""
repeat with e in (entire contents of window 1)
try
if role of e is "AXButton" and ((title of e starts with "Update to") or (title of e is "Check now")) then
set hit to title of e
click e
exit repeat
end if
end try
end repeat
return "clicked " & hit'
sleep 3; state; shot 2clicked
ui 'set hit to ""
repeat with w in windows
repeat with e in (entire contents of w)
try
if role of e is "AXButton" and title of e is "Install Update" then
set hit to title of e
click e
exit repeat
end if
end try
end repeat
end repeat
return "clicked " & hit'
for i in 1 2 3 4; do sleep 4; echo "t$i $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' /Applications/Readingale.app/Contents/Info.plist) pid $(pgrep -x Readingale)"; state; done; shot 3after
log show --last 2m --style compact --predicate 'process == "Readingale" OR process == "Autoupdate" OR process == "Updater"' 2>/dev/null | grep -i -E "sparkle|update|error|activat" | cut -c1-260 | tail -40
