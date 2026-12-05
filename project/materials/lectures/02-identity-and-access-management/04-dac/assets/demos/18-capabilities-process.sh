#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='process capability sets, /proc status, and capsh decoding'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need capsh grep
cleanup() {
  remove_users
}
new_users "$U1"

echo
echo '===== Непривилегированный процесс ====='
as "$U1" 'id; capsh --print | grep -E "^(Current:|Ambient set|Securebits:|uid=)"'
as "$U1" 'grep -E "^(Cap(Inh|Prm|Eff|Bnd|Amb)|NoNewPrivs):" /proc/$$/status'

echo
echo '===== Привилегированный процесс и декодирование маски ====='
run sh -c 'grep -E "^(Cap(Inh|Prm|Eff|Bnd|Amb)|NoNewPrivs):" /proc/$$/status'
run capsh --decode=0000000000000002
