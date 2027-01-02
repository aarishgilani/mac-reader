set -u; B=ca.local.readingale; T="$RUNNER_TEMP"
shot() { screencapture -x /tmp/s.png; sips -s format jpeg -s formatOptions 75 /tmp/s.png --out /tmp/$1.jpg >/dev/null; echo "JPG $1"; base64 -i /tmp/$1.jpg | fold -w 20000; echo; echo END; }
setup() { for c in "Add SUPublicEDKey string x" "Set PostHogKey phc_test" "Set PostHogHost http://localhost:8799" "Add NSAppTransportSecurity dict" "Add NSAppTransportSecurity:NSAllowsLocalNetworking bool true"; do /usr/libexec/PlistBuddy -c "$c" "$1/Contents/Info.plist"; done; bash codesign_all.sh "$1" --sign - 2>/dev/null || codesign -f -s - "$1"; }
: > /tmp/server.log; python3 tmp/server.py >> /tmp/server.log 2>&1 &
sleep 1; cp -R /Applications/Readingale.app $T/plain.app
echo "  -- a copy without a key"; defaults delete $B 2>/dev/null; echo "STEP no key" >> /tmp/server.log; open $T/plain.app; sleep 6; pkill -x Readingale
setup /Applications/Readingale.app
echo "  -- first launch"; echo "STEP real app, first launch" >> /tmp/server.log; open /Applications/Readingale.app; sleep 6; shot u1welcome; pkill -x Readingale; sleep 1
echo "STEP real app, second launch" >> /tmp/server.log; open /Applications/Readingale.app; sleep 6; pkill -x Readingale; sleep 1
echo "STEP updated from 1.8.5" >> /tmp/server.log; defaults write $B lastVersion 1.8.5; open /Applications/Readingale.app; sleep 6; pkill -x Readingale; sleep 1
echo "STEP updated from before counting" >> /tmp/server.log; defaults delete $B lastVersion; defaults write $B setUp -bool true; open /Applications/Readingale.app; sleep 6; pkill -x Readingale; sleep 1; defaults delete $B setUp
echo "STEP real app, switched off" >> /tmp/server.log; defaults write $B sharesUsage -bool false; open /Applications/Readingale.app; sleep 6; pkill -x Readingale; sleep 1; defaults delete $B sharesUsage
sudo sqlite3 "/Library/Application Support/com.apple.TCC/TCC.db" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,indirect_object_identifier,flags) VALUES ('kTCCServiceScreenCapture','$B',0,2,4,1,'UNUSED',0),('kTCCServiceAccessibility','$B',0,2,4,1,'UNUSED',0),('kTCCServiceScreenCapture','ca.local.usagetest',0,2,4,1,'UNUSED',0);"
defaults write $B setUp -bool true; open /Applications/Readingale.app; sleep 5; osascript -e 'tell application "System Events" to tell process "Readingale" to click menu bar item 1 of menu bar 2' & sleep 3; shot u2menu; pkill -x Readingale
A=$T/U.app/Contents; mkdir -p $A/MacOS; cp Info.plist $A/; /usr/libexec/PlistBuddy -c "Set CFBundleExecutable u" -c "Set CFBundleIdentifier ca.local.usagetest" $A/Info.plist
swiftc -swift-version 5 -suppress-warnings -target arm64-apple-macos14.0 -F .sparkle -framework Sparkle -Xlinker -rpath -Xlinker "$PWD/.sparkle" -I .posthog/arm64 -I .posthog/source/PostHog/PrivateModules/PostHogObjCExceptionSupport -L .posthog/arm64 -lPostHog Sources/Core/*.swift $(ls Sources/App/*.swift | grep -v ReadingaleApp) tmp/main.swift -o $A/MacOS/u
for c in "Add SUPublicEDKey string x" "Set PostHogKey phc_test" "Set PostHogHost http://localhost:8799" "Add NSAppTransportSecurity dict" "Add NSAppTransportSecurity:NSAllowsLocalNetworking bool true"; do /usr/libexec/PlistBuddy -c "$c" $A/Info.plist; done; codesign -f -s - $T/U.app
echo "Pride and Prejudice secretbookword. It is a truth universally acknowledged, that a single man in possession of a good fortune, must be in want of a wife. However little known the feelings or views of such a man may be on his first entering a neighbourhood, this truth is so well fixed." > /tmp/secrettitle.txt; open -a TextEdit /tmp/secrettitle.txt; sleep 4
echo "STEP test reader" >> /tmp/server.log; $A/MacOS/u
echo "SERVERLOG"; cat /tmp/server.log | cut -c1-1500
grep -ciE "secretbookword|secrettitle|$(whoami)|$(hostname -s)" /tmp/server.log | sed 's/^/  lines with book text, title, user or computer name: /'
