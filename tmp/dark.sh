C="$RUNNER_TEMP/click"
icon() { osascript -e 'tell application "System Events" to tell process "Readingale" to click menu bar item 1 of menu bar 2' >/dev/null 2>/tmp/e & sleep 1.5; cat /tmp/e; }
shot() { screencapture -x /tmp/s.png; sips -c 760 900 --cropOffset 0 10000 /tmp/s.png --out /tmp/c.png >/dev/null 2>&1 || cp /tmp/s.png /tmp/c.png; sips -s format jpeg -s formatOptions 75 /tmp/s.png --out /tmp/$1.jpg >/dev/null; echo "JPG $1"; base64 -i /tmp/$1.jpg | fold -w 20000; echo; echo END; }
mode() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1"; sleep 2; }
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) VALUES ('kTCCServiceScreenCapture','ca.local.readingale',0,2,4,1,'UNUSED',0),('kTCCServiceAccessibility','ca.local.readingale',0,2,4,1,'UNUSED',0);"
defaults write ca.local.readingale setUp -bool true
try() { # name app
  mode false; pkill -x Readingale; sleep 1; open "$2"; sleep 5; icon; sleep 2; shot $1-light; icon; sleep 1
  mode true; icon; sleep 2; shot $1-switched; icon; sleep 1
  pkill -x Readingale; sleep 1; open "$2"; sleep 5; icon; sleep 2; shot $1-dark
}
curl -sL -o /tmp/r.dmg https://github.com/aarishgilani/mac-reader/releases/download/v1.8.0/Readingale.dmg; hdiutil attach -quiet -nobrowse -mountpoint /tmp/r /tmp/r.dmg; cp -R /tmp/r/Readingale.app /tmp/old.app; xattr -cr /tmp/old.app
try old$1 /tmp/old.app; try new$1 /Applications/Readingale.app
Y=$(echo "${VOICE_Y:-284}"); "$C" at 200 $Y; sleep 2; shot new$1-open; "$C" key 125; "$C" key 125; "$C" key 36; sleep 1; shot new$1-chosen
"$C" at 250 "$(( Y + 133 ))"; sleep 2; shot new$1-timer; "$C" key 125; "$C" key 125; "$C" key 36; sleep 1; shot new$1-timed
echo "  voice saved: $(defaults read ca.local.readingale voice 2>&1 | tail -1)"
