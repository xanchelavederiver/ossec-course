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

echo; echo '===== permitted без effective: cap_net_bind_service=p ====='
run chown root:root "/home/$U1/bind_low_port"
run chmod 0755 "/home/$U1/bind_low_port"
run ls -l "/home/$U1/bind_low_port"
run setcap cap_net_bind_service=p "/home/$U1/bind_low_port"
run getcap "/home/$U1/bind_low_port"
as "$U1" './bind_low_port'

echo; echo '===== permitted + effective: cap_net_bind_service=ep ====='
run setcap cap_net_bind_service=ep "/home/$U1/bind_low_port"
run getcap "/home/$U1/bind_low_port"
run getfattr -n security.capability "/home/$U1/bind_low_port"
as "$U1" './bind_low_port'

echo; echo '===== no_new_privs до execve запрещает получение capability ====='
as "$U1" 'setpriv --no-new-privs ./bind_low_port'

echo; echo '===== no_new_privs после execve не отзывает effective ====='
as "$U1" './bind_low_port --no-new-privs'
