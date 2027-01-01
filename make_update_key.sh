#!/bin/bash
# Makes the key that proves an update came from you, and stores it in the repo's GitHub secrets.
# Run it once, on your own Mac:  bash make_update_key.sh
# Nothing secret is printed. A backup stays in ~/Documents/Readingale signing.
#   --local <folder>   only make the key, for tests
set -euo pipefail
umask 077
REPO=aarishgilani/mac-reader
OUT="$HOME/Documents/Readingale signing"
LOCAL=
if [ "${1:-}" = --local ]; then LOCAL=1 OUT=$2; fi
KEY="$OUT/update_key.txt"

if [ -z "$LOCAL" ]; then
    command -v gh >/dev/null || { echo "Install the GitHub command line tool first: brew install gh"; exit 1; }
    gh auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login"; exit 1; }
    SECRETS=$(gh secret list --repo $REPO) || { echo "Your GitHub login can't change the secrets of $REPO."; exit 1; }
    if [ ! -e "$KEY" ] && grep -q '^UPDATE_KEY[[:space:]]' <<< "$SECRETS"; then
        echo "GitHub already has an update key, but there is no copy in: $OUT"
        echo "Put your backup there. A new key could stop installed copies from updating."
        exit 1
    fi
fi

mkdir -p "$OUT"
# An existing key is kept, and only sent to GitHub again.
if [ ! -e "$KEY" ]; then
    /usr/bin/openssl rand -base64 32 > "$KEY.new"
    mv "$KEY.new" "$KEY"
fi
[ -z "$LOCAL" ] || exit 0

gh secret set UPDATE_KEY --repo $REPO < "$KEY"
echo
echo "Done. Releases can now be installed from inside the app."
echo "Back up this folder somewhere private again, because it has a new file: $OUT"
