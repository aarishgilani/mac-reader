C="$RUNNER_TEMP/click"
shot() { screencapture -x /tmp/s.png; sips -c 760 900 --cropOffset 0 10000 /tmp/s.png --out /tmp/c.png >/dev/null 2>&1 || cp /tmp/s.png /tmp/c.png; sips -s format jpeg -s formatOptions 75 /tmp/s.png --out /tmp/$1.jpg >/dev/null; echo "JPG $1"; base64 -i /tmp/$1.jpg | fold -w 20000; echo; echo END; }
mode() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1"; sleep 2; }
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) VALUES ('kTCCServiceScreenCapture','ca.local.readingale',0,2,4,1,'UNUSED',0),('kTCCServiceAccessibility','ca.local.readingale',0,2,4,1,'UNUSED',0);"
defaults write ca.local.readingale setUp -bool true
try() { # name app
  mode false; pkill -x Readingale; sleep 1; open "$2"; sleep 5; "$C" icon; sleep 2; shot $1-light; "$C" icon; sleep 1
  mode true; "$C" icon; sleep 2; shot $1-switched; "$C" icon; sleep 1
  pkill -x Readingale; sleep 1; open "$2"; sleep 5; "$C" icon; sleep 2; shot $1-dark
}
curl -sL -o /tmp/r.dmg https://github.com/aarishgilani/mac-reader/releases/download/v1.8.0/Readingale.dmg; hdiutil attach -quiet -nobrowse -mountpoint /tmp/r /tmp/r.dmg; cp -R /tmp/r/Readingale.app /tmp/old.app; xattr -cr /tmp/old.app
try old$1 /tmp/old.app; try new$1 /Applications/Readingale.app
Y=$(echo "${VOICE_Y:-250}"); "$C" at 200 $Y; sleep 2; shot new$1-open; "$C" key 125; "$C" key 125; "$C" key 36; sleep 1; shot new$1-chosen
echo "  voice saved: $(defaults read ca.local.readingale voice 2>&1 | tail -1)"
