#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: asynchronous freezing and atomic subtree kill'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  cg_cleanup
}
cg_init 'cpu'

wait_frozen() {
  local expected=$1 current
  for _ in $(seq 1 100); do
    current=$(awk '$1 == "frozen" {print $2}' "$CG/cgroup.events")
    [[ $current == "$expected" ]] && return 0
    sleep 0.1
  done
  die "Timed out waiting for frozen $expected"
}

printf '===== Заморозка и завершение поддерева =====\n'
mkdir "$CG"
sleep 200 &
SP=$!
echo "$SP" > "$CG/cgroup.procs"
echo 1 > "$CG/cgroup.freeze"
wait_frozen 1
printf 'freeze_completed=1\n'
run cat "$CG/cgroup.events"
awk '$1 == "populated" && $2 == 1 {p=1} $1 == "frozen" && $2 == 1 {f=1} END {exit !(p && f)}' "$CG/cgroup.events"
echo 0 > "$CG/cgroup.freeze"
wait_frozen 0
printf 'thaw_completed=1\n'
echo 1 > "$CG/cgroup.kill"
set +e
wait "$SP"
status=$?
set -e
[[ $status -eq 137 ]] || die "Expected killed worker, got $status"
run cat "$CG/cgroup.events"
awk '$1 == "populated" && $2 == 0 {ok=1} END {exit !ok}' "$CG/cgroup.events"
expect_status 0 rmdir "$CG"
