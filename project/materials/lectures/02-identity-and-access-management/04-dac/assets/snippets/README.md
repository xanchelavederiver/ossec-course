# Source-code snippets

Verbatim excerpts shown via the `CodeSnippet` component on the kernel
implementation slides. All snippets come from
**Linux v7.3**: sparse clone in `.sources/kernel-7.3` (mainline tag `v7.3`,
commit `c03c1a14507dfaf8b856c2608f9ac216021fc222`). Links on the slides
point to `github.com/torvalds/linux/blob/v7.3/…`.

Format: lines are copied from the kernel byte-for-byte; a marker line `@@ <n>`
says the following lines are file lines `<n>, <n+1>, …` (at the top of the file
it only sets the numbering, elsewhere it also renders a `⋯` skip row); a bare
`@@` renders a skip row without renumbering. TCallout coordinates on the slides
are 1-based rows of the shown excerpt (skip rows count) and tab-expanded
(8-cell) columns – recompute them if an excerpt changes.

| Snippet | Source | Lines |
|---|---|---|
| `fs-inode.h` | `include/linux/fs.h` | 762–771 |
| `uidgid-kuid-kgid.h` | `include/linux/uidgid_types.h` | 7–13 |
| `types-uid-gid.h` | `include/linux/types.h` | 23, 36–37 |
| `posix-uid-gid.h` | `include/uapi/asm-generic/posix_types.h` | 48–51 |
| `stat-mode.h` | `include/uapi/linux/stat.h` | 9–42 |
| `namei-generic_permission.c` | `fs/namei.c` | 521–564 |
| `namei-do-inode-permission.c` | `fs/namei.c` | 578–591 |
| `namei-acl_permission_check.c` | `fs/namei.c` | 438–497 |
| `namei-may_delete_dentry.c` | `fs/namei.c` | 3678–3719 |
| `namei-vfs_create.c` | `fs/namei.c` | 4177–4201 |
| `namei-may_create.c` | `fs/namei.c` | 3731–3743 |
| `open-sys_open.c` | `fs/open.c` | 1427–1432 |
| `namei-do_open.c` | `fs/namei.c` | 4822–4838 |
| `namei-may_open.c` | `fs/namei.c` | 4231–4267 |
| `namei-may_open-rest.c` | `fs/namei.c` | 4269–4288 |
| `namei-link_path_walk.c` | `fs/namei.c` | 2578–2579, 2597–2598, 2603–2606, 2653–2657 |
| `namei-may_lookup.c` | `fs/namei.c` | 1955–1977 |
| `fs-fileattr-storage.h` | `include/linux/fs.h` | 762–765, 2098–2101, 2146–2148 |
| `inode-set-flags.c` | `fs/inode.c` | 2813–2819 |
| `bitops-set-mask-bits.h` | `include/linux/bitops.h` | 364–375 |
| `fileattr-vfs-get.c` | `fs/file_attr.c` | 86–100 |
| `fileattr-kattr.h` | `include/linux/fileattr.h` | 44–55 |
| `fileattr-set-prepare.c` | `fs/file_attr.c` | 184–250 |
| `fileattr-vfs-set.c` | `fs/file_attr.c` | 268–310 |
| `namei-inode-permission.c` | `fs/namei.c` | 628–662 |
| `namei-may-delete-attrs.c` | `fs/namei.c` | 3697–3706 |
| `xattr-shmem-inode.h` | `include/linux/shmem_fs.h` | 34–57 |
| `xattr-representation.h` | `include/linux/xattr.h` | 109–121 |
| `xattr-rhashtable.c` | `fs/xattr.c` | 1308–1314 |
| `xattr-handler.h` | `include/linux/xattr.h` | 41–53, 104–107 |
| `fs-super-block-xattr.h` | `include/linux/fs/super_types.h` | 135, 157 |
| `xattr-resolve-name.c` | `fs/xattr.c` | 61–87 |
| `xattr-set-locked.c` | `fs/xattr.c` | 297–323 |
| `xattr-get.c` | `fs/xattr.c` | 432–448 |
| `xattr-simple-get.c` | `fs/xattr.c` | 1336–1337, 1343–1346, 1354–1355 |
| `xattr-permission.c` | `fs/xattr.c` | 125–179 |
| `namei-check-acl.c` | `fs/namei.c` | 374–401 |
| `posix-acl-struct.h` | `include/linux/posix_acl.h` | 20–37, 41–42 |
| `posix-acl-permission.c` | `fs/posix_acl.c` | 380–449 |
| `posix-acl-create.c` | `fs/posix_acl.c` | 639–680, 688 |
| `posix-acl-set.c` | `fs/posix_acl.c` | 939–961 |
| `posix-acl-get.c` | `fs/posix_acl.c` | 121–193 |
| `cred-capabilities.h` | `include/linux/cred.h` | 126–130, 143 |
| `proc-cap-status.c` | `fs/proc/array.c` | 325–329, 334 |
| `commoncap-exec.c` | `security/commoncap.c` | 919–933, 935–937, 946–961, 966–968, 970–983 |
| `capability-checks.c` | `kernel/capability.c` | 330–347, 360–364, 413–417 |
| `security-capable.c` | `security/security.c` | 655–661 |
| `commoncap-capable.c` | `security/commoncap.c` | 68–82, 88–89, 95–96, 102–103, 124–132 |
| `inet-bind-service.c` | `net/ipv4/af_inet.c` | 478–479, 483, 514–519 |

The `capng-*.c` excerpts (`capng-read.c`, `capng-activate.c`, `capng-drop.c`)
are verbatim fragments of the demo program
[`../src/bind_low_port_capng.c`](../src/bind_low_port_capng.c), shown on the
libcap-ng slides (section 7.5) with the same `@@ <n>` numbering convention;
they follow the project source, not the kernel tree. The same holds for
`bind-low-port.c` (fragment of [`../src/bind_low_port.c`](../src/bind_low_port.c),
intro demo of section 7.1) and `read-protected.c` (fragment of
[`../src/read_protected.c`](../src/read_protected.c), section 7.1).

Illustrative fragments that are not verbatim sources stay inline on the slides:
the `ioctl(FS_IOC_GETFLAGS/SETFLAGS)` pseudocode (section 4, `CodeSnippet`
with `code=`) and the two bash excerpts on the «Запуск скрипта» slide.

To (re-)extract a range verbatim:

```sh
{ echo "@@ 438"; sed -n '438,442p' .sources/kernel-7.3/fs/namei.c; } >> snippet.c
```
