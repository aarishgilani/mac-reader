#!/bin/bash
# Prints the next version: git tag | bash next_version.sh <patch|minor|major> <version in Info.plist>
# The version in Info.plist wins when it is higher than every released one.
set -euo pipefail
bump=$1 floor=$2
number='^[0-9]+\.[0-9]+\.[0-9]+$'
[[ $floor =~ $number ]] || { echo "Info.plist needs a version like 1.2.0, not $floor" >&2; exit 1; }
last=$(sed -n 's/^v//p' | { grep -E "$number" || true; } | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
highest=$(printf '%s\n' "${last:-0.0.0}" "$floor" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)
if [ "$highest" != "${last:-}" ]; then echo "$floor"; exit; fi
IFS=. read -r major minor patch <<< "$last"
case $bump in
    major) echo "$((major + 1)).0.0" ;;
    minor) echo "$major.$((minor + 1)).0" ;;
    patch) echo "$major.$minor.$((patch + 1))" ;;
    *) echo "Unknown bump: $bump" >&2; exit 1 ;;
esac
