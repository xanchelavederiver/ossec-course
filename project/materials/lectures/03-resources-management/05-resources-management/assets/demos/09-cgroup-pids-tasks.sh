#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: pids counts threads and limits subsequent task creation'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  cg_cleanup
}
cg_init 'pids'
need python3
WORKER="$(dirname "${BASH_SOURCE[0]}")/lib/threaded_worker.py"

printf '===== Потоки занимают места в pids =====\n'
mkdir "$CG"
python3 "$WORKER" "$DEMO_TMP/create-thread" \
  >"$DEMO_TMP/worker.log" 2>&1 &
PID=$!
for _ in $(seq 1 100); do
  grep -q 'threads_ready=4' "$DEMO_TMP/worker.log" 2>/dev/null && break
  sleep 0.1
done
echo "$PID" > "$CG/cgroup.procs"
cat "$DEMO_TMP/worker.log"
run grep '^Threads:' "/proc/$PID/status"
run cat "$CG/pids.current"
[[ $(<"$CG/pids.current") -eq 4 ]] || die 'Expected four tasks in pids.current'

printf '===== current > max запрещает только новые задачи =====\n'
echo 2 > "$CG/pids.max"
run cat "$CG/pids.max" "$CG/pids.current"
kill -0 "$PID"
touch "$DEMO_TMP/create-thread"
for _ in $(seq 1 100); do
  grep -q 'new_thread=' "$DEMO_TMP/worker.log" 2>/dev/null && break
  sleep 0.1
done
cat "$DEMO_TMP/worker.log"
grep -q 'new_thread=RuntimeError' "$DEMO_TMP/worker.log" || die 'Expected thread creation failure'
run cat "$CG/pids.events"
awk '$1 == "max" && $2 > 0 {ok=1} END {exit !ok}' "$CG/pids.events"
kill -0 "$PID"
wait "$PID"
