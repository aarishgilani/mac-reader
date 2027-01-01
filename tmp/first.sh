# Walks the real app through its first launch.
APP=/Applications/Readingale.app; C="$RUNNER_TEMP/click"; BAD=0
shot() { screencapture -x /tmp/s.png; sips -s format jpeg -s formatOptions 55 --resampleWidth 1000 /tmp/s.png --out /tmp/$1.jpg >/dev/null; echo "JPG $1"; base64 -i /tmp/$1.jpg | fold -w 20000; echo; echo END; }
grant() { sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) VALUES ('$1','ca.local.readingale',0,2,4,1,'UNUSED',0);"; }
has() { "$C" list | grep -q Readingale; }
ok() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; BAD=1; fi; }
pref() { defaults read ca.local.readingale "$1" 2>/dev/null; }
bash sign_app.sh $APP; defaults delete ca.local.readingale 2>/dev/null; rm -rf "$HOME/Library/Application Support/Readingale"
open -a TextEdit; sleep 2; open $APP; sleep 6
ok "window opens by itself" has; "$C" list; shot f1see
"$C" 110 368; sleep 4; ok "one thing at a time" '! pgrep -x "System Settings" >/dev/null'; "$C" list; shot f2asks
"$C" 300 146 universalAccessAuthWarn; sleep 5; ok "System Settings opened" 'pgrep -x "System Settings" >/dev/null'; shot f2list
grant kTCCServiceScreenCapture; OLD=$(pgrep -x Readingale)
osascript -e 'tell application "System Settings" to quit'; sleep 3; ok "window is in front again" '"$C" list | head -1 | grep -q Readingale'; "$C" list; shot f3back
pgrep -x Readingale | grep -q "^$OLD$" && "$C" 110 368; sleep 6
NEW=$(pgrep -x Readingale); echo "pid $OLD then $NEW"
ok "reopened by itself" '[ -n "$NEW" ] && [ "$NEW" != "$OLD" ]'; ok "window came back" has; shot f4turn
"$C" 110 368; sleep 4; shot f5accessibility; "$C" 300 146 universalAccessAuthWarn; sleep 4; "$C" list
grant kTCCServiceAccessibility; "$C" notify; sleep 3; shot f6voice
osascript -e 'tell application "System Settings" to quit'; 
for i in $(seq 90); do [ -e "$HOME/Library/Application Support/Readingale/installed" ] && break; sleep 2; done
ok "voice arrived" '[ -e "$HOME/Library/Application Support/Readingale/installed" ]'; sleep 3; shot f6after; ok "still in front after Settings closes" '"$C" list | head -1 | grep -q Readingale'
OLD=$(pgrep -x Readingale); "$C" 400 368; sleep 5; NEW=$(pgrep -x Readingale)
[ "$OLD" = "$NEW" ] && echo "note permission was noticed live" || echo "note permission needed reopening"
ok "window came back again" has; shot f7hear
ok "not finished too early" '[ "$(pref setUp)" != 1 ]'
"$C" 110 368; sleep 7; ok "voice helper is speaking" 'pgrep -f voice_server.py >/dev/null'; shot f8speaking; sleep 8; shot f9read
ok "finished" '[ "$(pref setUp)" = 1 ]'
"$C" 110 368; sleep 4; ok "window closes at the end" '! has'; "$C" list
pkill -x Readingale; sleep 2; open $APP; sleep 5; ok "stays closed next time" '! has'
pkill -x Readingale; sleep 1; defaults delete ca.local.readingale; open $APP; sleep 5; ok "someone already set up is not asked" '! has && [ "$(pref setUp)" = 1 ]'
exit $BAD
