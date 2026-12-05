#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='ambient capabilities across ordinary and privileged execve'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc setcap getcap setpriv
cleanup() {
  remove_users
}
new_users "$U1"
B="/home/$U1/bind_low_port"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/bind_low_port.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/bind_low_port.c"
as "$U1" 'gcc -Wall -Wextra -o bind_low_port bind_low_port.c'
run chown root:root "$B"
run chmod 0755 "$B"

echo
echo '===== Обычный запуск без ambient ====='
as "$U1" "$B"

echo
echo '===== Ambient сохраняется при execve непривилегированного файла ====='
run setpriv --reuid="$U1" --regid="$U1" --clear-groups \
  --inh-caps=+net_bind_service --ambient-caps=+net_bind_service "$B"

echo
echo '===== Файловые capabilities очищают ambient ====='
run setcap cap_dac_override=p "$B"
run getcap "$B"
tryrun setpriv --reuid="$U1" --regid="$U1" --clear-groups \
  --inh-caps=+net_bind_service --ambient-caps=+net_bind_service "$B"
