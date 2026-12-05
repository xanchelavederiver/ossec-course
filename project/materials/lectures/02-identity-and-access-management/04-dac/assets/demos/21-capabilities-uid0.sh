#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='UID 0 compatibility with and without file capabilities'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc setcap getcap
cleanup() {
  remove_users
}
new_users "$U1"
B="/home/$U1/bind_low_port"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/bind_low_port.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/bind_low_port.c"
as "$U1" 'gcc -Wall -Wextra -o bind_low_port bind_low_port.c'
run chown root:root "$B"

echo
echo '===== setuid-root без файловых capabilities ====='
run chmod 4755 "$B"
run getcap "$B"
run ls -l "$B"
as "$U1" "$B"

echo
echo '===== setuid-root + cap_net_bind_service=ep ====='
run setcap cap_net_bind_service=ep "$B"
run getcap "$B"
run ls -l "$B"
as "$U1" "$B"

echo
echo '===== Та же file capability без setuid ====='
run chmod 0755 "$B"
run getcap "$B"
run ls -l "$B"
as "$U1" "$B"

echo
echo '===== Real UID 0: особые правила снова дают полный набор ====='
run "$B"
