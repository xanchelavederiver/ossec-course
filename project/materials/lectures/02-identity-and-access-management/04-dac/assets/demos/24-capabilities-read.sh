#!/usr/bin/env bash
set -Eeuo pipefail
DEMO_DESCRIPTION='read-only file capability and capability scope across objects'
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"
need gcc setcap getcap
cleanup() { remove_users; }
new_users "$U1"
R="/home/$U1/read_protected"
S1="/home/$U1/backup-key.txt"
S2="/home/$U1/second-key.txt"
SRC="$(dirname "${BASH_SOURCE[0]}")/../src/read_protected.c"
install -o "$U1" -g "$U1" -m 644 "$SRC" "/home/$U1/read_protected.c"
as "$U1" 'gcc -Wall -Wextra -o read_protected read_protected.c'

run sh -c "printf '%s\n' 'artificial backup key' > '$S1'"
run sh -c "printf '%s\n' 'another artificial key' > '$S2'"
run chown root:root "$R" "$S1" "$S2"
run chmod 0755 "$R"
run chmod 0600 "$S1" "$S2"
run ls -l "$R" "$S1" "$S2"

echo; echo '===== Без capability: файл недоступен ====='
as "$U1" './read_protected backup-key.txt'

echo; echo '===== CAP_DAC_READ_SEARCH: чтение без UID 0 ====='
run setcap cap_dac_read_search=ep "$R"
run getcap "$R"
as "$U1" 'id; ./read_protected backup-key.txt'

echo; echo '===== Capability не привязана к одному файлу ====='
as "$U1" './read_protected second-key.txt'

echo; echo '===== Удаление файловой capability отзывает этот путь получения доступа ====='
run setcap -r "$R"
run getcap "$R"
as "$U1" './read_protected backup-key.txt'
