#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='open descriptor across chmod, rename, and unlink'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need python3
cleanup() {
  remove_users
}
new_users "$U1"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/open_descriptor.py"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/open_descriptor.py"

echo
echo '===== Открытый descriptor сохраняет доступ к inode ====='
as "$U1" 'python3 open_descriptor.py'
