#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='capability bounding set versus the inheritable execve path'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc setcap getcap setpriv capsh grep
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
run setcap cap_net_bind_service=eip "$B"
run getcap "$B"

echo
echo '===== Полный bounding: capability получена из файла ====='
as "$U1" "$B"

echo
echo '===== Bounding маскирует F(permitted): execve завершается EPERM ====='
tryrun env BIND="$B" setpriv --reuid="$U1" --regid="$U1" --clear-groups \
  --inh-caps=-all --bounding-set=-net_bind_service \
  sh -c 'grep -E "^(Cap(Inh|Prm|Eff|Bnd|Amb)|NoNewPrivs):" /proc/$$/status; exec "$BIND"'

echo
echo '===== Inheritable-вклад не маскируется bounding ====='
run env BIND="$B" capsh --inh=cap_net_bind_service \
  --drop=cap_net_bind_service --user="$U1" \
  -- -c 'grep -E "^(Cap(Inh|Prm|Eff|Bnd|Amb)|NoNewPrivs):" /proc/$$/status; exec "$BIND"'
