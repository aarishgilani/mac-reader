#!/bin/bash
# Makes the free certificate that Readingale releases are signed with, and stores it in the repo's GitHub secrets.
# Run it once, on your own Mac:  bash make_certificate.sh
# Nothing secret is printed. A backup stays in ~/Documents/Readingale signing.
#   --local <folder>   only make the files, for tests
set -euo pipefail
umask 077
REPO=aarishgilani/mac-reader
OUT="$HOME/Documents/Readingale signing"
LOCAL=
if [ "${1:-}" = --local ]; then LOCAL=1 OUT=$2; fi

if [ -e "$OUT" ]; then
    echo "There is already a certificate in: $OUT"
    echo "Keep using it. A new one would make macOS ask everyone for permissions again."
    exit 1
fi
if [ -z "$LOCAL" ]; then
    command -v gh >/dev/null || { echo "Install the GitHub command line tool first: brew install gh"; exit 1; }
    gh auth status >/dev/null 2>&1 || { echo "Sign in to GitHub first: gh auth login"; exit 1; }
    gh secret list --repo $REPO >/dev/null || { echo "Your GitHub login can't change the secrets of $REPO."; exit 1; }
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
cat > "$WORK/certificate.conf" <<'EOF'
[req]
distinguished_name = name
x509_extensions = use
prompt = no
[name]
CN = Readingale Signing
[use]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF
/usr/bin/openssl rand -hex 24 > "$WORK/password.txt"
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -sha256 -days 7300 -config "$WORK/certificate.conf" \
    -keyout "$WORK/key.pem" -out "$WORK/certificate.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -name "Readingale Signing" -inkey "$WORK/key.pem" -in "$WORK/certificate.pem" \
    -passout "file:$WORK/password.txt" -out "$WORK/certificate.p12"

mkdir -p "$OUT"
cp "$WORK/certificate.p12" "$WORK/password.txt" "$OUT/"
[ -z "$LOCAL" ] || exit 0

/usr/bin/base64 -i "$OUT/certificate.p12" | gh secret set SIGNING_CERTIFICATE --repo $REPO
gh secret set SIGNING_PASSWORD --repo $REPO < "$OUT/password.txt"
echo
echo "Done. The next release will be signed with your certificate."
echo "Back up this folder somewhere private, such as a password manager: $OUT"
