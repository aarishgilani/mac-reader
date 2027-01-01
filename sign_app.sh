#!/bin/bash
# Signs an app with the certificate in SIGNING_CERTIFICATE (base64) and SIGNING_PASSWORD: bash sign_app.sh <app>
# The same certificate every time lets macOS see each release as the same app, so permissions are kept.
set -euo pipefail
APP=$1
WORK=$(mktemp -d)
KEYCHAIN="$WORK/signing.keychain-db"
trap 'security delete-keychain "$KEYCHAIN" >/dev/null 2>&1 || true; rm -rf "$WORK"' EXIT
PASS=$(openssl rand -hex 16)

(umask 077; printf %s "$SIGNING_CERTIFICATE" | base64 -D > "$WORK/certificate.p12")
security create-keychain -p "$PASS" "$KEYCHAIN"
security unlock-keychain -p "$PASS" "$KEYCHAIN"
security import "$WORK/certificate.p12" -k "$KEYCHAIN" -f pkcs12 -P "$SIGNING_PASSWORD" -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -s -k "$PASS" "$KEYCHAIN" >/dev/null
# codesign only finds identities in the search list.
security list-keychains -d user -s "$KEYCHAIN" $(security list-keychains -d user | tr -d '"')
IDENTITY=$(security find-identity -p codesigning "$KEYCHAIN" | awk '/Readingale Signing/ {print $2; exit}')
[ -n "$IDENTITY" ] || { echo "The signing certificate was not found."; exit 1; }
codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" --identifier ca.local.readingale "$APP"
codesign --verify --deep --strict "$APP"
codesign -d -r- "$APP" 2>/dev/null
