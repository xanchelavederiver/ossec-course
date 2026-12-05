#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='capability scope in user and network namespaces'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc unshare readlink sysctl
cleanup() {
  remove_users
}
new_users "$U1"
run chmod 755 "/home/$U1"
B="/home/$U1/bind_low_port"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/bind_low_port.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/bind_low_port.c"
as "$U1" 'gcc -Wall -Wextra -o bind_low_port bind_low_port.c'
run sysctl net.ipv4.ip_unprivileged_port_start

echo
echo '===== Без новых namespaces ====='
as "$U1" "$B"

echo
echo '===== Root в user namespace, исходный network namespace ====='
tryrun env BIND="$B" unshare --user --map-root-user \
  sh -c 'printf "user: "; readlink /proc/self/ns/user; printf "net: "; readlink /proc/self/ns/net; cat /proc/self/uid_map; exec "$BIND"'

echo
echo '===== Network namespace принадлежит новому user namespace ====='
run env BIND="$B" unshare --user --map-root-user --net \
  sh -c 'printf "user: "; readlink /proc/self/ns/user; printf "net: "; readlink /proc/self/ns/net; cat /proc/self/uid_map; exec "$BIND"'
