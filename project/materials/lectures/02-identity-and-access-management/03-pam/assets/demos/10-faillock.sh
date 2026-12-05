#!/usr/bin/env bash

set -Eeuo pipefail

DEMO_DESCRIPTION='pam_faillock and a complete password policy based on FSTEC IAF.3'

source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"
need chage faillock grep sed

cleanup() {
  restore_files
  faillock --user "$DEMO_USER" --reset 2>/dev/null
  remove_user
}
new_user
echo "$DEMO_USER:Winter#2026x" | chpasswd
backup_file /etc/security/faillock.conf /etc/security/pwquality.conf \
  /etc/security/pwhistory.conf /etc/pam.d/common-auth /etc/pam.d/common-password

sed -i \
  's/^#\? \?deny = .*/deny = 5/; s/^#\? \?unlock_time = .*/unlock_time = 900/' \
  /etc/security/faillock.conf
run grep -E '^(deny|unlock_time)' /etc/security/faillock.conf

# preauth before pam_unix, authfail after it; the pam_unix success jump grows
# from 1 to 2 so that a good password skips BOTH authfail and pam_deny.
cat > /etc/pam.d/common-auth <<'EOF'
auth	required			pam_faillock.so preauth
auth	[success=2 default=ignore]	pam_unix.so nullok
auth	[default=die]			pam_faillock.so authfail
auth	requisite			pam_deny.so
auth	required			pam_permit.so
auth	optional			pam_faillock.so authsucc
EOF
run grep -Ev '^#|^$' /etc/pam.d/common-auth

cat > /etc/security/pwquality.conf <<'EOF'
minlen = 12
dcredit = -1
ucredit = -1
lcredit = -1
ocredit = -1
enforce_for_root
EOF
cat > /etc/security/pwhistory.conf <<'EOF'
remember = 5
enforce_for_root
EOF
if grep -q pam_pwhistory /etc/pam.d/common-password; then
  sed -i 's/pam_pwhistory\.so.*/pam_pwhistory.so use_authtok enforce_for_root/' /etc/pam.d/common-password
else
  sed -i '/pam_pwquality/a password\trequisite\t\t\tpam_pwhistory.so use_authtok enforce_for_root' \
    /etc/pam.d/common-password
fi
run grep -Ev '^#|^$' /etc/security/pwquality.conf
run grep -Ev '^#|^$' /etc/security/pwhistory.conf
run chage -M 90 "$DEMO_USER"
printf '\n$ chage -l %q | grep Maximum\n' "$DEMO_USER"
chage -l "$DEMO_USER" | grep Maximum

printf '\nFrom another non-root account:\n'
printf '  su - %s -c id      # 5 times with a wrong password\n' "$DEMO_USER"
printf '  su - %s -c id      # with the RIGHT password: account is locked\n' "$DEMO_USER"
printf 'Then back here as root:\n'
printf '  faillock --user %s          # show the counter\n' "$DEMO_USER"
printf '  faillock --user %s --reset  # unlock\n' "$DEMO_USER"
printf 'Then as %s:\n' "$DEMO_USER"
printf '  passwd    # try Buh2026!, отчётбухгалтерии, Отчёт-Buh#2026\n'
printf '  passwd    # change again, then try to reuse Отчёт-Buh#2026\n'
pause_demo
