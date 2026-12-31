#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
check() {
    got=$(printf "$1" | bash next_version.sh "$2" "$3")
    [ "$got" = "$4" ] || { echo "FAILED: tags '$1', $2, $3: got $got, wanted $4"; exit 1; }
}
check ''                              patch 1.1.0 1.1.0
check 'v1.1.0\n'                      patch 1.1.0 1.1.1
check 'v1.1.9\nv1.1.10\nv1.1.2\n'     patch 1.1.0 1.1.11
check 'v1.1.3\n'                      minor 1.1.0 1.2.0
check 'v1.4.3\n'                      major 1.1.0 2.0.0
check 'v1.1.3\n'                      patch 2.0.0 2.0.0
check 'v1.1.0\nv9\nvoice\nv3.0.0-b\n' patch 1.1.0 1.1.1
if echo | bash next_version.sh patch 1.1 2>/dev/null; then echo "FAILED: accepted 1.1"; exit 1; fi
echo "Version tests passed"
