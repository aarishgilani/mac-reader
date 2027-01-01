#!/bin/bash
# Signs Sparkle's parts and then the app, from the inside out: bash codesign_all.sh <app> <codesign options ...>
set -euo pipefail
APP=$1; shift
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
for part in "$SPARKLE/Versions/B/Autoupdate" "$SPARKLE/Versions/B/Updater.app" "$SPARKLE"; do
    codesign --force "$@" "$part"
done
codesign --force "$@" --identifier ca.local.readingale "$APP"
