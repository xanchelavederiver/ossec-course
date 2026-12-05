#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: create, migrate, pids.max, remove'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  cg_cleanup
}
cg_init 'cpu memory pids'

printf '===== Создание группы управления =====\n'
run mkdir "$CG"
run ls "$CG"
run cat "$CG/cgroup.controllers"
run grep descendants "$CG/cgroup.stat"

printf '===== Добавление процесса в группу =====\n'
bash -c '
  echo $$ > "$1/cgroup.procs"
  cat "$1/cgroup.procs"
  cat "$1/pids.current"
  cat "/proc/$$/cgroup"
' bash "$CG"

printf '===== Лимит числа процессов =====\n'
set +e
bash -c '
  echo $$ > "$1/cgroup.procs"
  echo 5 > "$1/pids.max"
  cat "$1/pids.max"
  for a in $(seq 1 5); do sleep 3 & done
  sleep 4
  cat "$1/pids.events"
' bash "$CG"
status=$?
set -e
[[ $status -eq 0 || $status -eq 1 || $status -eq 254 ]] || die "Unexpected pids demo status: $status"
grep -Eq '^max [1-9][0-9]*$' "$CG/pids.events" || die 'pids.max was not enforced'

printf '===== Удаление группы =====\n'
sleep 200 &
SP=$!
echo "$SP" > "$CG/cgroup.procs"
expect_status 1 rmdir "$CG"
echo 1 > "$CG/cgroup.kill"
expect_status 0 rmdir "$CG"
