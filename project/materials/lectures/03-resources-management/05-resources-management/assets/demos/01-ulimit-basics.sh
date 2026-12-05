#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='ulimit: display limits, soft vs hard'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

cleanup() {
  remove_users
}
new_users "$U1"

as "$U1" 'ulimit -a'

as "$U1" 'ulimit -Sn'
as "$U1" 'ulimit -Hn'
as "$U1" 'ulimit -Sn 2048; ulimit -Sn'
as_expect 1 "$U1" 'ulimit -Sn 1048576'
as "$U1" 'ulimit -Hn 4096; ulimit -Hn'
as_expect 1 "$U1" 'ulimit -Hn 1048576'
