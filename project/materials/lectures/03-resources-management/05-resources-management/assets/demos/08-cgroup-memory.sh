#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: memory.high backpressure and memory.max memcg OOM'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  cg_cleanup
}
cg_init 'memory'
need python3
ALLOCATOR="$(dirname "${BASH_SOURCE[0]}")/lib/memory_allocate.py"

mkdir "$CG"
echo +memory > "$CG/cgroup.subtree_control"
printf '===== memory.high — противодавление без OOM =====\n'
mkdir "$CG/high"
echo $((64 * 1024 * 1024)) > "$CG/high/memory.high"
echo $((96 * 1024 * 1024)) > "$CG/high/memory.max"
run cat "$CG/high/memory.high" "$CG/high/memory.max"
printf '$ python3 memory_allocate.py 80\n'
python3 "$ALLOCATOR" 80 3 >"$DEMO_TMP/high.log" &
PID=$!
echo "$PID" > "$CG/high/cgroup.procs"
for _ in $(seq 1 100); do
  grep -q 'allocated 80 MiB' "$DEMO_TMP/high.log" 2>/dev/null && break
  kill -0 "$PID" 2>/dev/null || die 'High-memory worker exited early'
  sleep 0.1
done
grep -q 'allocated 80 MiB' "$DEMO_TMP/high.log" || die 'High-memory worker did not allocate 80 MiB'
run cat "$CG/high/memory.current"
run grep -E '^(high|max|oom|oom_kill) ' "$CG/high/memory.events"
run cat "$CG/high/memory.pressure"
wait "$PID"
cat "$DEMO_TMP/high.log"
awk '$1 == "high" && $2 > 0 {ok=1} END {exit !ok}' "$CG/high/memory.events"
awk '$1 == "max" && $2 == 0 {ok=1} END {exit !ok}' "$CG/high/memory.events"
awk '$1 == "oom" && $2 == 0 {ok=1} END {exit !ok}' "$CG/high/memory.events"
awk '$1 == "oom_kill" && $2 == 0 {ok=1} END {exit !ok}' "$CG/high/memory.events"

printf '===== memory.max — OOM внутри cgroup =====\n'
mkdir "$CG/max"
echo max > "$CG/max/memory.high"
echo $((64 * 1024 * 1024)) > "$CG/max/memory.max"
echo 0 > "$CG/max/memory.swap.max"
echo 1 > "$CG/max/memory.oom.group"
run cat "$CG/max/memory.max" "$CG/max/memory.swap.max"
printf '$ python3 memory_allocate.py 96\n'
python3 "$ALLOCATOR" 96 10 >"$DEMO_TMP/max.log" 2>&1 &
PID=$!
echo "$PID" > "$CG/max/cgroup.procs"
run cat "/proc/$PID/cgroup"
set +e
wait "$PID"
status=$?
set -e
cat "$DEMO_TMP/max.log"
run cat "$CG/max/memory.current"
run grep -E '^(max|oom|oom_kill) ' "$CG/max/memory.events"
[[ $status -eq 137 ]] || die "Expected memcg OOM kill (137), got $status"
for event in max oom oom_kill; do
  awk -v event="$event" '$1 == event && $2 > 0 {ok=1} END {exit !ok}' "$CG/max/memory.events"
done
