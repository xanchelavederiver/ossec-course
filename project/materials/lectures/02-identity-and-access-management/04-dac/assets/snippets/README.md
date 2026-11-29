# Source-code snippets

Verbatim excerpts shown via the `CodeSnippet` component on the kernel
implementation slides. All snippets come from
**Linux v6.18 (LTS)**: sparse clone in `.sources/kernel` (tag `v6.18`);
`include/uapi/linux/stat.h` is outside the sparse checkout and was extracted
with `git show v6.18:include/uapi/linux/stat.h`. Links on the slides point to
`github.com/torvalds/linux/blob/v6.18/…`.

Format: lines are copied from the kernel byte-for-byte; a marker line `@@ <n>`
says the following lines are file lines `<n>, <n+1>, …` (at the top of the file
it only sets the numbering, elsewhere it also renders a `⋯` skip row); a bare
`@@` renders a skip row without renumbering. TCallout coordinates on the slides
are 1-based rows of the shown excerpt (skip rows count) and tab-expanded
(8-cell) columns – recompute them if an excerpt changes.

| Snippet | Source | Lines |
|---|---|---|
| `fs-inode.h` | `include/linux/fs.h` | 793–803 |
| `uidgid-kuid-kgid.h` | `include/linux/uidgid_types.h` | 7–13 |
| `types-uid-gid.h` | `include/linux/types.h` | 24, 37–38 |
| `posix-uid-gid.h` | `include/uapi/asm-generic/posix_types.h` | 48–51 |
| `stat-mode.h` | `include/uapi/linux/stat.h` | 9–43 |
| `namei-generic_permission.c` | `fs/namei.c` | 464–486 |
| `namei-acl_permission_check.c` | `fs/namei.c` | 381–440 |
| `namei-may_delete.c` | `fs/namei.c` | 3255–3296 |
| `namei-vfs_create.c` | `fs/namei.c` | 3477–3497 |
| `namei-may_create.c` | `fs/namei.c` | 3307–3319 |
| `open-sys_open.c` | `fs/open.c` | 1456–1461 |
| `namei-do_open.c` | `fs/namei.c` | 3961–3977 |
| `namei-may_open.c` | `fs/namei.c` | 3527–3563 |
| `namei-may_open-rest.c` | `fs/namei.c` | 3565–3584 |
| `namei-link_path_walk.c` | `fs/namei.c` | 2441–2442, 2460–2461, 2466–2469 |
| `namei-may_lookup.c` | `fs/namei.c` | 1852–1858 |
| `fileattr-set-prepare.c` | `fs/file_attr.c` | 181–193 |
| `fileattr-vfs-set.c` | `fs/file_attr.c` | 265–279, 292–306 |
| `namei-inode-permission.c` | `fs/namei.c` | 568–602 |
| `namei-may-delete-attrs.c` | `fs/namei.c` | 3274–3283 |
| `xattr-resolve-name.c` | `fs/xattr.c` | 55–81 |
| `xattr-set-locked.c` | `fs/xattr.c` | 274–300 |
| `xattr-permission.c` | `fs/xattr.c` | 112–156 |
| `namei-check-acl.c` | `fs/namei.c` | 317–344 |
| `posix-acl-permission.c` | `fs/posix_acl.c` | 373–385, 393–398, 407–415, 418–422, 429–442 |
| `posix-acl-create.c` | `fs/posix_acl.c` | 632–673, 681 |
| `posix-acl-set.c` | `fs/posix_acl.c` | 933–955 |

Illustrative fragments that are not verbatim sources stay inline on the slides:
the `ioctl(FS_IOC_GETFLAGS/SETFLAGS)` pseudocode (section 4, `CodeSnippet`
with `code=`) and the two bash excerpts on the «Запуск скрипта» slide.

To (re-)extract a range verbatim:

```sh
{ echo "@@ 381"; sed -n '381,385p' .sources/kernel/fs/namei.c; } >> snippet.c
```
