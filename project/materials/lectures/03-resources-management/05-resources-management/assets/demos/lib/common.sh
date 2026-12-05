#!/usr/bin/env bash

# Shared by the numbered resource-management demos (lecture 5). Run only in a
# disposable Ubuntu 26.04 VM: several demos edit PAM configuration, start sshd,
# and run workloads in delegated cgroup2 scopes.
set -Eeuo pipefail
export LC_ALL=C

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

run() {
  printf '\n#'
  printf ' %q' "$@"
  printf '\n'
  "$@"
}

need() {
  local command_name

  for command_name in "$@"; do
    command -v "$command_name" >/dev/null ||
      die "Missing command: $command_name (see README.md)"
  done
}

demo_init() {
  if [[ ${1:-} == --help ]]; then
    printf '%s\n' "$(basename "$0"): ${DEMO_DESCRIPTION:-OSSec resource-management demo}" \
      'Usage: sudo env OSSEC_DEMO_VM=1 bash NN-name.sh' \
      'Only on a disposable Ubuntu 26.04 VM. See README.md.'
    exit 0
  fi

  [[ $# == 0 ]] || die 'Unsupported argument; use --help'
  [[ $EUID == 0 ]] || die 'Run as root in the lab VM'
  [[ ${OSSEC_DEMO_VM:-} == 1 ]] || die 'Set OSSEC_DEMO_VM=1 only in a disposable VM'

  source /etc/os-release
  [[ $ID == ubuntu && $VERSION_ID == 26.04 ]] || die 'Expected Ubuntu 26.04'

  need flock mktemp
  exec 9>/run/lock/ossec-res-demo.lock
  flock -n 9 || die 'Another OSSec demo is running on this VM'

  umask 022
  DEMO_TMP=$(mktemp -d /tmp/ossec-res.XXXXXXXX)
  trap demo_cleanup EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM
}

demo_cleanup() {
  local status=$?

  trap - EXIT INT TERM
  set +e

  if declare -F cleanup >/dev/null; then
    cleanup
    local cleanup_status=$?

    if [[ $cleanup_status != 0 ]]; then
      printf 'Cleanup failed; diagnostic files retained at %s. Revert VM snapshot.\n' "$DEMO_TMP" >&2
      exit 1
    fi
  fi

  if [[ -n ${DEMO_TMP:-} && $DEMO_TMP == /tmp/ossec-res.* && -d $DEMO_TMP ]]; then
    rm -r -- "$DEMO_TMP"
  fi

  exit "$status"
}

backup_file() {
  local file

  for file in "$@"; do
    [[ -e $file ]] || die "backup_file: $file does not exist"
    mkdir -p "$DEMO_TMP/backup/$(dirname "$file")"
    cp -a -- "$file" "$DEMO_TMP/backup/$file"
  done
}

restore_files() {
  local status=0 file source

  [[ -d $DEMO_TMP/backup ]] || return 0

  while IFS= read -r -d '' source; do
    file=${source#"$DEMO_TMP/backup"}
    cp -a -- "$source" "$file" || {
      printf 'Failed to restore %s\n' "$file" >&2
      status=1
    }
  done < <(find "$DEMO_TMP/backup" -type f -print0)

  return "$status"
}

# Used by the numbered user-session demos.
# shellcheck disable=SC2034
U1=ossec-bob
U2=ossec-x

new_users() {
  local user

  for user in "$@"; do
    ! getent passwd "$user" >/dev/null || die "$user already exists"
    run useradd -m -U -s /bin/bash "$user"
  done

  DEMO_USERS=("$@")
}

remove_users() {
  local user status=0

  for user in "${DEMO_USERS[@]:-}"; do
    [[ -n $user ]] || continue
    userdel -r "$user" 2>/dev/null ||
      userdel "$user" || {
        printf 'Cleanup failed: remove %s manually before reusing VM\n' "$user" >&2
        status=1
      }
  done

  return "$status"
}

as() {
  local user=$1
  shift

  printf '\n$ %s\n' "$*"
  runuser -u "$user" -- bash -c "cd ~ 2>/dev/null; $*"
}

as_expect() {
  local expected=$1 user=$2 output status
  shift 2

  printf '\n$ %s\n' "$*"
  set +e
  output=$(runuser -u "$user" -- bash -c "cd ~ 2>/dev/null; $*" 2>&1)
  status=$?
  set -e
  printf '%s\n' "$output"
  [[ $status -eq $expected ]] || die "Expected exit $expected, got $status: $*"
}

expect_status() {
  local expected=$1 status
  shift

  printf '\n#'
  printf ' %q' "$@"
  printf '\n'
  set +e
  "$@"
  status=$?
  set -e
  [[ $status -eq $expected ]] || die "Expected exit $expected, got $status: $*"
}

CGROOT=''
CG=/sys/fs/cgroup/ossec-demo

cg_init() {
  local controllers=$1 unit

  if [[ ${OSSEC_CG_SCOPE:-} != 1 ]]; then
    unit="ossec-l5-$(basename "$0" .sh)-$$"
    trap - EXIT INT TERM
    rm -r -- "$DEMO_TMP"
    exec 9>&-
    exec systemd-run --unit="$unit" --scope --collect \
      -p "Delegate=$controllers" \
      env OSSEC_DEMO_VM=1 OSSEC_CG_SCOPE=1 bash "$0"
  fi

  [[ $(stat -fc %T /sys/fs/cgroup) == cgroup2fs ]] || die 'Требуется cgroup2'
  CGROOT="/sys/fs/cgroup$(awk -F: '$1 == "0" {print $3}' /proc/self/cgroup)"
  [[ -d $CGROOT ]] || die "Delegated scope not found: $CGROOT"

  local controller
  for controller in $controllers; do
    grep -qw -- "$controller" "$CGROOT/cgroup.controllers" ||
      die "Controller $controller is not delegated to $CGROOT"
  done

  mkdir "$CGROOT/manager"
  echo $$ >"$CGROOT/manager/cgroup.procs"
  echo "+${controllers// / +}" >"$CGROOT/cgroup.subtree_control"
  CG="$CGROOT/lab"
}

cg_cleanup() {
  [[ -n ${CG:-} && -d $CG ]] || return 0

  if [[ -w $CG/cgroup.kill ]]; then
    echo 1 >"$CG/cgroup.kill" 2>/dev/null || true
  fi

  local attempt
  for attempt in $(seq 1 50); do
    [[ -d $CG ]] || return 0
    find "$CG" -depth -type d -exec rmdir {} \; 2>/dev/null && return 0
    sleep 0.1
  done

  printf 'Cleanup failed: %s still exists\n' "$CG" >&2
  return 1
}
