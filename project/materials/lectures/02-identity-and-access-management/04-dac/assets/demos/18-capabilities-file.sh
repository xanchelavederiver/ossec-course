#!/usr/bin/env bash
set -Eeuo pipefail
DEMO_DESCRIPTION='file capabilities, execve, and no_new_privs'
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"
need gcc setcap getcap getfattr setpriv
cleanup() { remove_users; }
new_users "$U1"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/bind_low_port.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/bind_low_port.c"

echo; echo '===== Без файловой capability ====='
as "$U1" 'gcc -Wall -Wextra -o bind_low_port bind_low_port.c'
as "$U1" './bind_low_port'

echo; echo '===== cap_net_bind_service=ep ====='
run setcap cap_net_bind_service=ep "/home/$U1/bind_low_port"
run getcap "/home/$U1/bind_low_port"
run getfattr -n security.capability "/home/$U1/bind_low_port"
as "$U1" './bind_low_port'

echo; echo '===== no_new_privs запрещает получение capability при execve ====='
as "$U1" 'setpriv --no-new-privs ./bind_low_port'
