#!/usr/bin/env bash

# Shared by the numbered DAC demos (lecture 4). Run only in a disposable
# Ubuntu 26.04 VM: several demos touch live paths (/etc/pam.d, /var/log, /tmp).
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
    printf '%s\n' "$(basename "$0"): ${DEMO_DESCRIPTION:-OSSec DAC demo}" \
      'Usage: sudo env OSSEC_DEMO_VM=1 bash NN-name.sh' \
      'Only on a disposable Ubuntu 26.04 VM. See README.md for prerequisites and cleanup.'
    exit 0
  fi

  [[ $# == 0 ]] || die 'Unsupported argument; use --help'
  [[ $EUID == 0 ]] || die 'Run as root in the lab VM'
  [[ ${OSSEC_DEMO_VM:-} == 1 ]] || die 'Set OSSEC_DEMO_VM=1 only in a disposable VM'

  # shellcheck source=/dev/null
  source /etc/os-release
  [[ $ID == ubuntu && $VERSION_ID == 26.04 ]] || die 'Expected Ubuntu 26.04'

  need flock mktemp
  exec 9>/run/lock/ossec-dac-demo.lock
  flock -n 9 || die 'Another OSSec demo is running on this VM'

  umask 022
  DEMO_TMP=$(mktemp -d /tmp/ossec-dac.XXXXXXXX)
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

  if [[ -n ${DEMO_TMP:-} && $DEMO_TMP == /tmp/ossec-dac.* && -d $DEMO_TMP ]]; then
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

# Demo subjects. The lecture transcripts use bob (owner), alice, carol, dave;
# the scripts create disposable stand-ins so a student VM stays clean.
U1=ossec-bob
U2=ossec-alice
U3=ossec-carol
U4=ossec-dave

new_users() {
  local user

  DEMO_USERS=()
  for user in "$@"; do
    ! getent passwd "$user" >/dev/null || die "$user already exists"
    ! getent group "$user" >/dev/null || die "group $user already exists"
    run useradd -m -U -s /bin/bash "$user"
    DEMO_USERS+=("$user")   # registered one by one: cleanup works after a mid-way failure
  done
}

remove_users() {
  local user index status=0

  # Reverse order: users added later (e.g. a member of the others' groups) go
  # first, otherwise userdel keeps a private group that still has members.
  for ((index = ${#DEMO_USERS[@]} - 1; index >= 0; index--)); do
    user=${DEMO_USERS[index]}
    [[ -n $user ]] || continue
    userdel -r "$user" 2>/dev/null ||
      userdel "$user" || {
        printf 'Cleanup failed: remove %s manually before reusing VM\n' "$user" >&2
        status=1
      }
    ! getent group "$user" >/dev/null || groupdel "$user" 2>/dev/null || true
  done

  return "$status"
}

# Print and execute a command as a demo user ($ prompt), in that user's home
# unless an explicit `cd` is part of the command string.
as() {
  local user=$1
  shift

  printf '\n$ %s\n' "$*"
  # Expected-failure steps (Permission denied, EPERM) are part of the demos,
  # so a non-zero status does not abort the script.
  runuser -u "$user" -- bash -c "cd ~ 2>/dev/null; $*" || true
}

# Same, but for root steps whose failure is the demonstrated effect.
tryrun() {
  printf '\n#'
  printf ' %q' "$@"
  printf '\n'
  "$@" || true
}
