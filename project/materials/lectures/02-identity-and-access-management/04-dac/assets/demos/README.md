# Демонстрации лекции 4

Нумерованные сценарии повторяют демонстрации слайдов (номера совпадают с
файлами в `../captures/`). Запуск – **только в одноразовой ВМ**
Ubuntu Server 26.04:

```console
sudo env OSSEC_DEMO_VM=1 bash 01-file-perms.sh
```

Каждый сценарий сам создаёт одноразовых пользователей (`ossec-bob`,
`ossec-alice`, `ossec-carol`, `ossec-dave`, в демо 14 – `ossec-johnny`) и
удаляет их при завершении; изменяемые системные файлы резервируются
(`backup_file`/`restore_files` в `lib/common.sh`) и восстанавливаются даже
при ошибке посередине. Ожидаемые отказы (`Permission denied`,
`Operation not permitted`) – часть демонстраций: сценарий продолжает работу.

Требования: базовая система + `gcc`, `acl`, `attr` (на сервере по умолчанию
не установлены: `sudo apt-get install gcc acl attr`), `libcap2-bin`,
`e2fsprogs`, `xxd`; для 09 – работающие `rsyslog` и `openssh-server`;
для 11 – возможность создавать loop-устройства; для 22 – разрешённые user
namespaces. Исходные тексты программ (`userinfo.c`, `groupinfo.c`, `hello.c`,
`file_reader.c`, `bind_low_port.c`, `read_protected.c`, `open_descriptor.py`) – в `../src/`.

| Сценарий | Слайды | Что показывает |
|---|---|---|
| `01-file-perms.sh` | разделы 2.2–2.3 | ELF без `r`; скрипт и шебанг; выбор категории владелец/группа/остальные |
| `02-dir-perms.sh` | раздел 2.2 | `r`/`x`/`w` на каталоге; абсолютный и относительный путь из `restricted/f4` |
| `03-setuid.sh` | раздел 2.4 | setuid, буква `S`, скрипты |
| `04-setgid.sh` | раздел 2.5 | setgid на файле и каталоге |
| `05-sticky.sh` | раздел 2.6 | sticky-бит в /tmp; запись в файл и удаление записи каталога |
| `06-umask.sh` | раздел 2.7 | umask 022/077 |
| `08-chattr-immutable.sh` | раздел 4.2 | `+i` на PAM-конфигах (с восстановлением) |
| `09-chattr-append.sh` | раздел 4.2 | `+a` на auth.log |
| `10-chattr-dir.sh` | раздел 4.2 | `a`/`i` на каталоге |
| `11-secure-delete.sh` | раздел 4.3 | атрибут `s` не работает (ext2, loop) |
| `12-xattr.sh` | раздел 5 | пространства имён, setcap |
| `13-acl-basics.sh` | раздел 6.1 | минимальный/расширенный ACL |
| `14-acl-algorithm.sh` | раздел 6.2 | алгоритм проверки, johnny, O_RDWR |
| `15-acl-mask.sh` | раздел 6.3 | chmod и ACL_MASK |
| `16-acl-default.sh` | раздел 6.4 | default ACL |
| `17-capabilities-process.sh` | раздел 7.2 | наборы capabilities, `/proc`, `capsh` |
| `18-capabilities-file.sh` | разделы 7.2–7.3 | permitted/effective, `execve`, `no_new_privs` до и после получения capability |
| `19-capabilities-bounding.sh` | раздел 7.3 | bounding маскирует file permitted, но не inheritable-вклад |
| `20-capabilities-ambient.sh` | раздел 7.3 | ambient при обычном и привилегированном `execve()` |
| `21-capabilities-uid0.sh` | раздел 7.4 | setuid-root с файловыми capabilities и без них |
| `22-capabilities-userns.sh` | раздел 7.4 | область capability в user/network namespaces |
| `23-open-descriptor.sh` | раздел 8.2 | открытый descriptor после `chmod`, `rename`, `unlink` |
| `24-capabilities-read.sh` | раздел 7.1 | `CAP_DAC_READ_SEARCH`: чтение `/etc/shadow` и `/etc/gshadow` без смены UID; область не ограничена одним файлом |
| `25-capabilities-libcap-ng.sh` | раздел 7.5 | capability-aware служба на libcap-ng 1.0: чтение наборов, активация, привязка, необратимый сброс |

Сценарии 01–16 проверены 17.11.2026 на установленном Ubuntu Server 26.04.1
(эталонная ВМ, `project/scripts/vm/`): все 15 завершаются с кодом 0 и
возвращают систему в исходное состояние. Сценарии 17–18 проверены так же
01.12.2026. Изменённые сценарии 01, 05, 18 и новые 19–23 перепроверены
02.12.2026: все восемь завершаются с кодом 0 и удаляют созданных пользователей.
Сценарий 24 проверен так же 03.12.2026: завершается с кодом 0 и удаляет
созданного пользователя. Тем же днём сценарий 24 переработан (чтение
`/etc/shadow` вместо создаваемых файлов, вывод UID и наборов самой
программой) и перепроверен на новом оверлее: завершается с кодом 0 и удаляет
созданного пользователя. Сценарий 25 проверен так же 03.12.2026 на оверлее с
установленной libcap-ng 1.0: завершается с кодом 0 и удаляет созданного
пользователя.
Особенности сервера: `/tmp` – tmpfs
(демо 05, 10, 16 работают на нём: sticky-бит, `chattr +a/+i` и ACL
поддерживаются; формат-атрибута `e` в `lsattr` там нет, поэтому демо 10
снимает атрибут `chattr -i`, а не `chattr =e`); домашние каталоги создаются
`0750`, поэтому сценарии, где программы владельца запускают другие
пользователи, сами делают `chmod 755` домашнего каталога. В контейнере поверх
overlayfs `chattr` и loop-устройства не работают – см. `../captures/README.md`.
