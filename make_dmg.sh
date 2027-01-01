#!/bin/bash
# Makes and checks a disk image: bash make_dmg.sh <folder> <dmg>
# The system is sometimes busy with the files for a moment, so both steps get another try.
set -euo pipefail
for try in 1 2 3 4 5; do
    if hdiutil create -quiet -volname Readingale -srcfolder "$1" -ov -format UDZO "$2" && sleep 1 && hdiutil verify -quiet "$2"; then
        exit 0
    fi
    sleep 5
done
echo "The disk image could not be made."
exit 1
