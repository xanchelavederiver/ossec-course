#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: CPU quotas, aggregate enforcement, overcommit'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  declare -F stop_workers >/dev/null && stop_workers
  cg_cleanup
}
cg_init 'cpu'
need stress-ng pidstat pgrep python3
WORKER_PIDS=()
PARENT_PIDS=()

stop_workers() {
  local pid
  for pid in "${WORKER_PIDS[@]:-}" "${PARENT_PIDS[@]:-}"; do
    [[ -n $pid ]] && kill -9 "$pid" 2>/dev/null || true
  done
  for pid in "${PARENT_PIDS[@]:-}"; do
    [[ -n $pid ]] && wait "$pid" 2>/dev/null || true
  done
  WORKER_PIDS=()
  PARENT_PIDS=()
}

start_worker() {
  local group=$1 parent worker
  (
    cd /tmp &&
      exec stress-ng --temp-path /tmp --cpu 1 --timeout 30s \
        >/dev/null 2>&1
  ) &
  parent=$!
  PARENT_PIDS+=("$parent")

  for _ in $(seq 1 50); do
    worker=$(pgrep -P "$parent" -x stress-ng-cpu | head -n 1 || true)
    [[ -n $worker ]] && break
    sleep 0.1
  done
  [[ -n ${worker:-} ]] || die "No stress-ng worker for $group"
  echo "$worker" > "$CG/A/$group/cgroup.procs"
  WORKER_PIDS+=("$worker")
}

measure_pidstat() {
  local pids
  pids=$(IFS=,; printf '%s' "${WORKER_PIDS[*]}")
  sleep 3
  pidstat -u 5 1 -p "$pids"
  stop_workers
}

mkdir "$CG"
echo +cpu > "$CG/cgroup.subtree_control"
mkdir "$CG/A"
echo +cpu > "$CG/A/cgroup.subtree_control"
mkdir "$CG/A/P" "$CG/A/Q" "$CG/A/R"

printf '===== Квоты по иерархии: A=50%%, P=10%%, Q=15%%, R=25%% =====\n'
run cat "$CG/A/cpu.max"
echo "50000 100000" > "$CG/A/cpu.max"
echo "10000 100000" > "$CG/A/P/cpu.max"
echo "15000 100000" > "$CG/A/Q/cpu.max"
echo "25000 100000" > "$CG/A/R/cpu.max"
run cat "$CG/A/P/cpu.max" "$CG/A/Q/cpu.max" "$CG/A/R/cpu.max"

printf '===== По одному процессу в P, Q, R =====\n'
start_worker P
start_worker Q
start_worker R
measure_pidstat

printf '===== Три процесса в одной группе R (делят 25%%) =====\n'
start_worker R
start_worker R
start_worker R
measure_pidstat

printf '===== Over-commit: 3 × 30 %% при A=50 %% =====\n'
echo "30000 100000" | tee "$CG/A/P/cpu.max" "$CG/A/Q/cpu.max" "$CG/A/R/cpu.max"
run cat "$CG/A/P/cpu.max" "$CG/A/Q/cpu.max" "$CG/A/R/cpu.max"
start_worker P
start_worker Q
start_worker R
sleep 3
python3 "$(dirname "${BASH_SOURCE[0]}")/lib/cpu_stat_delta.py" "$CG/A" 5
stop_workers
