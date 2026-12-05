#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='Directory permissions: r, x and w act together'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  remove_users
}
new_users "$U1" "$U2"
chmod 755 "/home/$U1"

echo
echo '===== r без x ====='
as "$U1" 'mkdir -p d2/f && touch d2/f/1.txt d2/f/2.txt && echo Hello > d2/f/3.txt'
as "$U1" 'ls -l d2/f/'
as "$U1" 'ls -ld d2/f; ls -l d2/f/3.txt; cat d2/f/3.txt'
as "$U1" 'chmod 0400 d2/f'
as "$U1" 'ls -ld d2/f; ls -l d2/f/; cat d2/f/3.txt'

echo
echo '===== x без r ====='
as "$U1" 'mkdir -p d2/f2 && echo "Hello!" > d2/f2/file.txt'
as "$U1" 'chmod 0100 d2/f2'
as "$U1" 'ls -ld d2/f2; ls -l d2/f2/; cat d2/f2/file.txt'

echo
echo '===== w требует x ====='
as "$U1" 'mkdir -p d2/f3 && echo Hello > d2/f3/1.txt'
as "$U1" 'ls -l d2/f3/'
as "$U1" 'chmod 0200 d2/f3'
as "$U1" 'ls -ld d2/f3'
as "$U1" 'touch d2/f3/2.txt; cp d2/f3/1.txt d2/f3/1-copy.txt; mv d2/f3/1.txt d2/f3/1-moved.txt; rm d2/f3/1.txt'
as "$U1" 'chmod 0700 d2/f3 && touch d2/f3/2.txt && cp d2/f3/1.txt d2/f3/1-copy.txt && mv d2/f3/1.txt d2/f3/1-moved.txt && rm d2/f3/1-moved.txt && ls d2/f3/'

as_from() {
  local user=$1
  local directory=$2
  shift 2

  printf '\n$ %s\n' "$*"
  (cd "$directory" && runuser -u "$user" -- bash -c "$*") || true
}

echo
echo '===== относительный путь из уже открытого каталога ====='
F4="/home/$U1/d2/restricted/f4"
as "$U1" 'mkdir -p d2/restricted/f4 && echo Hello > d2/restricted/f4/file.txt && chmod 0700 d2/restricted'
as "$U1" "cd d2/restricted/f4 && ls -ld . .. && cat ./file.txt && cat $F4/file.txt"
as_from "$U2" "$F4" "cat $F4/file.txt"
as_from "$U2" "$F4" 'cat ./file.txt'
