#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='a capability-aware listener using libcap-ng 1.0'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"

need gcc pkg-config runuser setcap getcap ss sysctl
SRC=$(realpath "$(dirname "${BASH_SOURCE[0]}")/../src/bind_low_port_capng.c")
work=$(mktemp -d /opt/ossec-capng.XXXXXXXX)
DEMO_USERS=()
cleanup() {
  rm -rf -- "$work"
  remove_users
}
new_users "$U1"
cd "$work"
chmod 0755 .
echo '===== Сборка и условия опыта ====='
run pkg-config --modversion libcap-ng
pkg-config --exact-version=1.0 libcap-ng || die 'Expected libcap-ng 1.0'
# Link the archive from the checked installation so the marked ELF uses this version.
libdir=$(pkg-config --variable=libdir libcap-ng)
incdir=$(pkg-config --variable=includedir libcap-ng)
run gcc \
  -Wall -Wextra -Werror \
  -I"$incdir" "$SRC" \
  -o listener \
  -L"$libdir" \
  -Wl,-Bstatic -lcap-ng -Wl,-Bdynamic
run sysctl net.ipv4.ip_unprivileged_port_start
(( $(sysctl -n net.ipv4.ip_unprivileged_port_start) > 82 )) || die 'Ports 81 and 82 must be protected'
[[ -z $(ss -Htan '( sport = :81 or sport = :82 )') ]] || die 'Ports 81 and 82 must be free'

echo '===== Контрольный запуск без файловой capability ====='
status=0
run runuser -u "$U1" -- ./listener || status=$?
[[ $status == 2 ]] || die "Expected missing permitted bit, got exit $status"

echo '===== Запуск с cap_net_bind_service=p ====='
run setcap cap_net_bind_service=p ./listener
run getcap ./listener
run runuser -u "$U1" -- ./listener
