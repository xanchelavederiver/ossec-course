#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: process migration does not migrate historical memory charges'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  cg_cleanup
}
cg_init 'memory'
need python3
WORKER="$(dirname "${BASH_SOURCE[0]}")/lib/memory_owner_worker.py"

printf '===== Старые и новые memory charges =====\n'
mkdir "$CG"
echo +memory > "$CG/cgroup.subtree_control"
mkdir "$CG/A" "$CG/B"
python3 "$WORKER" "$DEMO_TMP/allocate-more" \
  >"$DEMO_TMP/worker.log" 2>&1 &
PID=$!
echo "$PID" > "$CG/A/cgroup.procs"
for _ in $(seq 1 100); do
  grep -q 'allocated_initial=64' "$DEMO_TMP/worker.log" 2>/dev/null && break
  sleep 0.1
done
grep -q 'allocated_initial=64' "$DEMO_TMP/worker.log" || die 'Initial allocation failed'
printf 'A before move: '
cat "$CG/A/memory.current"
printf 'B before move: '
cat "$CG/B/memory.current"
echo "$PID" > "$CG/B/cgroup.procs"
touch "$DEMO_TMP/allocate-more"
for _ in $(seq 1 100); do
  grep -q 'allocated_after_move=16' "$DEMO_TMP/worker.log" 2>/dev/null && break
  sleep 0.1
done
grep -q 'allocated_after_move=16' "$DEMO_TMP/worker.log" || die 'Post-move allocation failed'
printf 'A after move:  '
cat "$CG/A/memory.current"
printf 'B after move:  '
cat "$CG/B/memory.current"
A=$(<"$CG/A/memory.current")
B=$(<"$CG/B/memory.current")
(( A > 48 * 1024 * 1024 )) || die 'Old charge unexpectedly left group A'
(( B > 8 * 1024 * 1024 && B < 48 * 1024 * 1024 )) || die 'Unexpected charge in group B'
cat "$DEMO_TMP/worker.log"
wait "$PID"
