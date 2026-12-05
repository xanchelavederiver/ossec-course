#!/usr/bin/env bash

# Shared by the numbered PAM demos. Run only in a disposable Ubuntu 26.04 VM.
set -Eeuo pipefail
export LC_ALL=C

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

run() {
  printf '\n$'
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
    printf '%s\n' "$(basename "$0"): ${DEMO_DESCRIPTION:-OSSec PAM demo}" \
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
  exec 9>/run/lock/ossec-pam-demo.lock
  flock -n 9 || die 'Another OSSec demo is running on this VM'

  umask 077
  DEMO_TMP=$(mktemp -d /tmp/ossec-pam.XXXXXXXX)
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

  if [[ -n ${DEMO_TMP:-} && $DEMO_TMP == /tmp/ossec-pam.* && -d $DEMO_TMP ]]; then
    rm -r -- "$DEMO_TMP"
  fi

  exit "$status"
}

# PAM configs are live for every login path: keep byte-exact backups and restore
# them even on failures half-way through a demo.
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

new_user() {
  DEMO_USER=ossec-demo
  ! getent passwd "$DEMO_USER" >/dev/null || die 'ossec-demo already exists'
  ! getent group "$DEMO_USER" >/dev/null || die 'ossec-demo group already exists'

  run useradd -m -U -s /bin/bash "$DEMO_USER"
  DEMO_CREATED=1
}

remove_user() {
  if [[ ${DEMO_CREATED:-0} == 1 ]]; then
    # A finished ssh session leaves "systemd --user" running for a few seconds;
    # userdel refuses to remove an account that still owns processes.
    if command -v loginctl >/dev/null; then
      loginctl terminate-user "$DEMO_USER" 2>/dev/null

      local attempt
      for attempt in 1 2 3 4 5; do
        pgrep -u "$DEMO_USER" >/dev/null || break
        sleep 1
      done
    fi

    userdel -r "$DEMO_USER" 2>/dev/null ||
      userdel "$DEMO_USER" || {
        printf 'Cleanup failed: remove %s manually before reusing VM\n' "$DEMO_USER" >&2
        return 1
      }
  fi
}

pause_demo() {
  read -r -p "${1:-Press Enter to clean up and exit.}" _ </dev/tty
}
