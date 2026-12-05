#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='cgroup2: identify the mounted hierarchy and process membership'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need stat findmnt cat

printf '===== Проверка версии механизма =====\n'
run stat -fc %T /sys/fs/cgroup
run findmnt -no FSTYPE,OPTIONS /sys/fs/cgroup
run cat /proc/self/cgroup
