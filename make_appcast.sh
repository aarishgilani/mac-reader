#!/bin/bash
# Prints the file that tells installed copies about an update, signed with the key in UPDATE_KEY:
#   bash make_appcast.sh <dmg> <version> <build number> <address of the dmg> < notes.txt
set -euo pipefail
DMG=$1 VERSION=$2 BUILD=$3 URL=$4
SIGNATURE=$(printf '%s\n' "$UPDATE_KEY" | "$(dirname "$0")/.sparkle/bin/sign_update" --ed-key-file - -p "$DMG")
[ -n "$SIGNATURE" ] || { echo "The update was not signed." >&2; exit 1; }
NOTES=$(sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
cat <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel>
<title>Readingale</title>
<item>
<title>$VERSION</title>
<sparkle:version>$BUILD</sparkle:version>
<sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
<description sparkle:format="plain-text">$NOTES</description>
<enclosure url="$URL" length="$(stat -f %z "$DMG")" type="application/octet-stream" sparkle:edSignature="$SIGNATURE"/>
</item>
</channel>
</rss>
EOF
