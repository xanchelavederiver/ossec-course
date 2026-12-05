#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='SECURE_NOROOT disables UID 0 capability compatibility rules'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc setpriv
cleanup() {
  remove_users
}
new_users "$U1"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/bind_low_port.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/bind_low_port.c"
as "$U1" 'gcc -Wall -Wextra -o bind_low_port bind_low_port.c'
run chown root:root "/home/$U1/bind_low_port"
run chmod 4755 "/home/$U1/bind_low_port"

echo
echo '===== setuid-root: обычные правила UID 0 ====='
run ls -l "/home/$U1/bind_low_port"
as "$U1" './bind_low_port'

echo
echo '===== SECURE_NOROOT: effective UID 0 без capabilities ====='
tryrun setpriv --securebits +noroot --reuid 1001 \
  --regid 1001 --clear-groups "/home/$U1/bind_low_port"
