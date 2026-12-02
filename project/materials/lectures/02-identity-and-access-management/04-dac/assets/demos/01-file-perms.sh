#!/usr/bin/env bash
set -Eeuo pipefail
DEMO_DESCRIPTION='File permissions: ELF needs only x, a script needs r and x'
source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
demo_init "$@"
need gcc python3
cleanup() { remove_users; }
new_users "$U1" "$U2" "$U3"
run chmod 755 "/home/$U1"
run usermod -a -G users "$U1"
run usermod -a -G users "$U2"

echo; echo '===== ELF: права x достаточно ====='
as "$U1" 'mkdir demo01 && cd demo01 && cp /bin/ls ./ls && chmod 0111 ls && /bin/ls -l ls'
as "$U1" 'cd demo01 && ./ls -l ls'        # исполняется без права r
as "$U1" 'cd demo01 && cat ls'            # чтение запрещено

echo; echo '===== Скрипт: нужны r и x ====='
as "$U1" 'cd demo01 && echo "/bin/ls -l" > ls.sh && chmod 0111 ls.sh && ./ls.sh'   # отказ: нет r
as "$U1" 'cd demo01 && chmod 0555 ls.sh && ./ls.sh'                                # успех
as "$U1" "cd demo01 && printf 'import os\nos.system(\"/bin/ls -l\")\n' > ls.py && chmod 0555 ls.py && ./ls.py"
as "$U1" 'cd demo01 && sed -i "1i #!/usr/bin/python3" ls.py && ./ls.py'            # шебанг решает

echo; echo '===== Владелец: переход к группе и остальным не выполняется ====='
as "$U1" 'echo "class selection" > classes.txt && chmod 044 classes.txt'
run chown "$U1:users" "/home/$U1/classes.txt"
as "$U1" 'id; ls -l classes.txt; cat classes.txt'
as "$U2" "id; cat /home/$U1/classes.txt"
as "$U3" "id; cat /home/$U1/classes.txt"

echo; echo '===== Группа: права остальных не заменяют групповой триплет ====='
as "$U1" 'chmod 404 classes.txt; ls -l classes.txt; cat classes.txt'
as "$U2" "id; cat /home/$U1/classes.txt"
as "$U3" "id; cat /home/$U1/classes.txt"
