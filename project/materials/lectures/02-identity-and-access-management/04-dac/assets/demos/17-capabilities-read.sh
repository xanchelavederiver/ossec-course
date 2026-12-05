#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='CAP_DAC_READ_SEARCH: чтение /etc/shadow без смены UID'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc setcap getcap
cleanup() {
  remove_users
}
new_users "$U1"
R="/home/$U1/read_protected"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/read_protected.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/read_protected.c"
as "$U1" 'gcc -Wall -Wextra -o read_protected read_protected.c'
run chown root:root "$R"
run chmod 0755 "$R"

echo
echo '===== Без capability: /etc/shadow недоступен ====='
run ls -l "$R" /etc/shadow
as "$U1" './read_protected /etc/shadow'

echo
echo '===== CAP_DAC_READ_SEARCH: чтение без смены UID ====='
run setcap cap_dac_read_search=ep "$R"
run getcap "$R"
as "$U1" './read_protected /etc/shadow'

echo
echo '===== Capability не привязана к одному файлу ====='
as "$U1" './read_protected /etc/gshadow'

echo
echo '===== Удаление файловой capability отзывает этот путь получения доступа ====='
run setcap -r "$R"
run getcap "$R"
as "$U1" './read_protected /etc/shadow'
