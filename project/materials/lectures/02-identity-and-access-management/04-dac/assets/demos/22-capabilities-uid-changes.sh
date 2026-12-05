#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='UID transitions clear and restore capability sets'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc
cleanup() {
  remove_users
}
new_users "$U1"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/uid_capability_changes.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/uid_capability_changes.c"
as "$U1" 'gcc -Wall -Wextra -o uid_capability_changes uid_capability_changes.c'

echo
echo '===== Смена UID пересчитывает наборы capabilities ====='
run "/home/$U1/uid_capability_changes"
