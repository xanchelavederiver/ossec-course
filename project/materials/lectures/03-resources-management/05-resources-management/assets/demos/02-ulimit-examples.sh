#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='ulimit: resource exhaustion (nofile, nproc, fsize, as, cpu)'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  local status=0
  cg_cleanup || status=1
  rm -f /tmp/file_* /tmp/dd 2>/dev/null || true
  remove_users || status=1
  return "$status"
}
cg_init 'pids'
new_users "$U1"
need python3 dd

as_expect 1 "$U1" "ulimit -n 128; \
  python3 -c \"[open(f'/tmp/file_{i}', 'w') for i in range(128+10)]\""
rm -f /tmp/file_*

mkdir "$CG"
(
  echo "$BASHPID" > "$CG/cgroup.procs"
  as "$U1" 'ulimit -u 200; :(){ :|:& };: ; sleep 6'
) >"$DEMO_TMP/bomb.log" 2>&1 &
LAUNCH=$!
expect_status 0 wait "$LAUNCH"
head -n 8 "$DEMO_TMP/bomb.log"
grep -q 'Resource temporarily unavailable' "$DEMO_TMP/bomb.log" || die 'Expected fork failure was not observed'
cg_cleanup

as_expect 153 "$U1" 'ulimit -f 10240; dd if=/dev/urandom bs=11M count=1 of=/tmp/dd'
rm -f /tmp/dd

as_expect 1 "$U1" "ulimit -v 102400; python3 -c 'import os; os.urandom(100 * 1024 * 1024)'"
as_expect 1 "$U1" 'ulimit -v 102400; dd if=/dev/urandom bs=92M count=1 of=/dev/null'

as_expect 137 "$U1" "ulimit -t 5; python3 -c 'while True: pass'"
