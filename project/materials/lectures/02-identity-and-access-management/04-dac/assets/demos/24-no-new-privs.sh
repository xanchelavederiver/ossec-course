#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='no_new_privs prevents privilege gain and cannot be cleared'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc setcap getcap setpriv
cleanup() {
  remove_users
}
new_users "$U1"
SRC_DIR="$(dirname "${BASH_SOURCE[0]}")/../src"
install -o "$U1" -g "$U1" -m 644 "$SRC_DIR/bind_low_port.c" "/home/$U1/bind_low_port.c"
install \
  -o "$U1" -g "$U1" -m 644 \
  "$SRC_DIR/clear_no_new_privs.c" \
  "/home/$U1/clear_no_new_privs.c"
as "$U1" 'gcc -Wall -Wextra -o bind_low_port bind_low_port.c'
as "$U1" 'gcc -Wall -Wextra -o clear_no_new_privs clear_no_new_privs.c'
run chown root:root "/home/$U1/bind_low_port"
run chmod 0755 "/home/$U1/bind_low_port"
run setcap cap_net_bind_service=ep "/home/$U1/bind_low_port"

echo
echo '===== Контроль: execve() предоставляет файловую capability ====='
run getcap "/home/$U1/bind_low_port"
as "$U1" './bind_low_port'

echo
echo '===== no_new_privs: повышение полномочий и сброс флага запрещены ====='
as "$U1" 'setpriv --no-new-privs ./bind_low_port'
as "$U1" 'setpriv --no-new-privs ./clear_no_new_privs'
