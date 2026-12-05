#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: controllers, no-internal-process, populated notifications'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  cg_cleanup
}
cg_init 'cpu memory pids'
need python3

printf '===== Доступные и включённые контроллеры =====\n'
run mkdir "$CG"
run cat "$CG/cgroup.controllers"
run cat "$CG/cgroup.subtree_control"
echo "+cpu +memory -io" > "$CG/cgroup.subtree_control"
run cat "$CG/cgroup.subtree_control"

printf '===== Ограничение сверху вниз =====\n'
run mkdir "$CG/child"
run cat "$CG/child/cgroup.controllers"
expect_status 1 bash -c "echo +pids > '$CG/child/cgroup.subtree_control'"

printf '===== Без внутренних процессов =====\n'
mkdir "$CG/internal"
expect_status 1 bash -c "
  echo \$\$ > '$CG/internal/cgroup.procs'
  echo +memory > '$CG/internal/cgroup.subtree_control'
"
mkdir "$CG/internal/manager" "$CG/internal/job"
echo $$ > "$CG/internal/manager/cgroup.procs"
echo +memory > "$CG/internal/cgroup.subtree_control"
run cat "$CG/internal/cgroup.subtree_control"
expect_status 1 bash -c "echo \$\$ > '$CG/internal/cgroup.procs'"

printf '===== Уведомление о населённости поддерева =====\n'
WATCH="$CGROOT/watch"
mkdir "$WATCH" "$WATCH/child"
python3 "$(dirname "${BASH_SOURCE[0]}")/lib/events_monitor.py" \
  "$WATCH/cgroup.events" &
MON=$!
sleep 0.5
run cat "$WATCH/cgroup.events"
sleep 200 &
SP=$!
echo "$SP" > "$WATCH/child/cgroup.procs"
run cat "$WATCH/cgroup.events"
kill "$SP" 2>/dev/null || true
sleep 0.2
run cat "$WATCH/child/cgroup.events"
wait "$MON"
expect_status 0 rmdir "$WATCH/child" "$WATCH" "$CG/child"
echo $$ > "$CGROOT/manager/cgroup.procs"
cg_cleanup
