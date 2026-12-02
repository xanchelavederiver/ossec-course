# Lecture 4, section 2: review and recommendations

This review covers section 2 in both `slides.md` and `lecture-notes.adoc`, together with demos 01–06 and their captured output. Paths below are relative to `project/materials/lectures/02-identity-and-access-management/04-dac/`.

Overall, the central explanation is good: the owner → group → other selection, directory `rwx` semantics, normal setuid/setgid behavior, `umask`, and the VFS call sequence are mostly correct. However, several claims need correction, and the lecture notes contain additional errors.

## 1. Claims that need correction

1. **A script without a shebang is not passed to `/bin/sh` by the kernel.**  
   `slides.md:387-390` and especially `slides.md:522-524` attribute the fallback to the kernel. Normally, `execve()` returns `ENOEXEC` for an unrecognized text file; **Bash** subsequently attempts to interpret it as a shell script. This is confirmed by [execve(2)](https://man7.org/linux/man-pages/man2/execve.2.html) and the [Bash execution manual](https://www.gnu.org/software/bash/manual/html_node/Command-Search-and-Execution.html).

   The surrounding claim also needs qualification:
   - direct execution of `./script` with a shebang normally requires `x` for `execve()` and `r` so the interpreter can reopen the file;
   - `bash script` requires only `r`;
   - a shebang is required for reliable kernel-level interpreter selection, not for every possible way of running script text.

2. **“A privileged process receives full access” is too broad.**  
   `slides.md:728-729` and `lecture-notes.adoc:375` omit two important rules:
   - `CAP_DAC_OVERRIDE` permits execution only when **at least one** execute bit is set on a regular file;
   - `CAP_DAC_READ_SEARCH` grants read/search bypass, not arbitrary write or execute access.

   The lecture’s own `assets/snippets/namei-generic_permission.c:34-42` shows the execute exception explicitly. See also [path_resolution(7)](https://man7.org/linux/man-pages/man7/path_resolution.7.html). The later demo “root не исполнит файл без единого x” already illustrates the correct behavior, so section 2.3 currently contradicts section 6.

3. **Setuid does not “always” change the effective UID.**  
   `slides.md:806-808` should describe the normal case, not an unconditional rule. Linux ignores the setuid/setgid ID transitions when, among other cases:
   - the filesystem is mounted `nosuid`;
   - the thread has `no_new_privs`;
   - the process is being traced;
   - the file is an interpreter script.

   These conditions are listed in [execve(2)](https://man7.org/linux/man-pages/man2/execve.2.html). Lecture 2 already discusses some of them, so a cross-reference would suffice.

4. **Mandatory locking is not a current third function of setgid on Linux.**  
   `slides.md:1044-1045` calls it a “historical mode”, but still presents it as something the bit currently enables. Mandatory locking is unsupported in Linux 5.15 and later; the target kernel is 6.18. Keep it only in a clearly historical note, citing [fcntl_locking(2)](https://man7.org/linux/man-pages/man2/fcntl_locking.2.html).

5. **The sticky-bit rule omits the directory owner.**  
   `slides.md:1155-1158` says an unprivileged user can remove or rename only their own files. The complete rule is: file owner, **directory owner**, or a suitably privileged process (`CAP_FOWNER` on Linux). The speaker notes at `slides.md:1204-1209` already state this correctly; the slide body should agree. See [inode(7)](https://man7.org/linux/man-pages/man7/inode.7.html).

6. **The relative-path example in the notes omits search permission on the starting directory.**  
   For `../sub2/file.txt` from `/home/x/sub1`, `lecture-notes.adoc:296-299` lists only `/home/x` and `/home/x/sub2`. Search permission on `sub1` is also needed to resolve `..`. I reproduced this locally: after entering `sub1` and removing its `x`, opening `../sub2/file` failed with `EACCES`.  
   The slide’s separate `./file.txt` conclusion at `slides.md:670-673` is correct.

7. **The description of descriptor-based access checks is too absolute.**  
   `slides.md:719-749` and `lecture-notes.adoc:364-370` should distinguish:
   - inode mode/ACL checks are normally not repeated by `read()`/`write()` on an already-open local file;
   - `mmap()` still checks mapping protection against the descriptor’s open mode;
   - NFS can perform server-side checks after a permission change;
   - other mechanisms—LSM policy, seals, append mode, descriptor validity—remain relevant.

   A safer formulation is: **“On local filesystems, changing inode mode or ACL does not retroactively revoke the access represented by an existing open file description.”**  
   Sources: [mmap(2)](https://man7.org/linux/man-pages/man2/mmap.2.html) and the NFS note in [chmod(2)](https://man7.org/linux/man-pages/man2/chmod.2.html).

8. **“Symlink permissions are fictitious; target permissions apply” is incomplete.**  
   `slides.md:231` is correct only when an operation follows the link. Linux ignores ordinary symlink permission bits, but `unlink`, `rename`, `lstat`, and `readlink` operate on the link itself; symlink ownership matters in sticky directories and under `fs.protected_symlinks`. See [symlink(7)](https://man7.org/linux/man-pages/man7/symlink.7.html).

9. **The NTFS comparison should be removed or rewritten.**  
   `slides.md:1384-1388` says Windows does not construct a unified hierarchy. Windows supports mounting volumes into NTFS folders, so this is false as written; see [Microsoft’s mounted-folder documentation](https://learn.microsoft.com/en-us/windows-server/storage/disk-management/assign-a-mount-point-folder-path-to-a-drive).

   More fundamentally, `$MFT` is not an object × subject access matrix. Search cost and single-point-of-failure concerns describe one naïve implementation, not intrinsic properties of the access-matrix model. A distributed per-object ACL is itself a representation of that model.

10. **Several claims need sourcing or narrower wording rather than outright reversal.**
    - The efficiency rationale for capability fallback at `slides.md:1577-1581` is plausible, but the cited code does not establish that design motivation.
    - “Most frequently used” at `slides.md:1661-1663` cannot be inferred from static source-reference counts; those counts do not measure runtime frequency.
    - The Ubuntu `002` statement at `slides.md:1271-1274` should be explicitly limited to the demonstrated Ubuntu 26.04 configuration rather than presented as a general Ubuntu rule.
    - The VFS `inode` is an **in-memory abstraction**; it should not be conflated with the on-disk inode format of every filesystem.

### Additional errors in the lecture notes

These deserve a separate correction pass:

- `lecture-notes.adoc:1235`: requested access for `open()` is determined primarily by `flags` (`O_RDONLY`, `O_WRONLY`, `O_RDWR`, `O_TRUNC`), not by `mode_t mode`; `mode` is for creation.
- `lecture-notes.adoc:1378-1379`: `O_TMPFILE` creates an **unnamed**, not named, temporary file.
- `lecture-notes.adoc:1411-1412`: new-file permissions are not universally `0666 & umask`; the normal simplified formula is caller-supplied `mode & ~umask`, with default-ACL handling as the important exception.
- `lecture-notes.adoc:1483`: `MAY_OPEN` does not “add read permission”; it is an internal operation flag, distinct from `MAY_READ`.
- `lecture-notes.adoc:842-844`: filesystem-specific inode structures are not generally contained in `inode::i_private`; they commonly embed the VFS inode as `vfs_inode`, as illustrated by `assets/snippets/xattr-shmem-inode.h:24`.

The first four can be checked against [open(2)](https://man7.org/linux/man-pages/man2/open.2.html) and [umask(2)](https://man7.org/linux/man-pages/man2/umask.2.html).

## 2. Material worth adding

1. **Who administers the policy: `chmod`, `chgrp`, and `chown`.**  
   This is the largest conceptual omission in a section about discretionary access control. Explain:
   - the owner or `CAP_FOWNER` can change mode;
   - an owner can change the group only to a group of which they are a member;
   - arbitrary ownership changes require `CAP_CHOWN`;
   - ownership changes and unprivileged writes can clear setuid/setgid bits; ownership changes clear file capabilities.

   This also explains why “the owner may delegate arbitrary rights” needs qualification in the classical model. Sources: [chown(2)](https://man7.org/linux/man-pages/man2/chown.2.html) and [chmod(2)](https://man7.org/linux/man-pages/man2/chmod.2.html).

2. **A unified “name → inode → open file description” slide.**  
   This would connect several currently dispersed observations:
   - hard links are multiple names for one inode and therefore one mode/owner;
   - symlinks are names pointing to other names;
   - permission checks during pathname resolution produce an open file description;
   - subsequent chmod/rename/unlink does not necessarily invalidate that description.

   It would also provide a sound basis for the later TOCTOU discussion.

3. **What setgid directories do—and do not—provide for collaboration.**  
   Add two points:
   - newly created subdirectories inherit both the group and the setgid bit;
   - setgid changes group ownership, **not permission bits**. A shared writable project still needs a suitable `umask` such as `002`, explicit modes, or default ACLs.

4. **Explicit POSIX-versus-Linux boundaries.**  
   Mark which behavior is classical/POSIX-like and which is Linux-specific: FSUID/FSGID, setuid-script handling, capabilities, mandatory-locking history, and mount/`no_new_privs` restrictions. This can be done with small labels rather than new long slides.

5. **Replace the NTFS digression with access-matrix representations.**  
   A more useful transition to section 6 would be:
   - full matrices are sparse;
   - per-object storage leads to ACLs;
   - per-subject storage leads to capability-list-style representations;
   - classical Unix mode bits are a compact per-object approximation with one owner, one group, and everyone else.

   This would preserve the teaching time currently spent on the weak MFT argument and make section 2.8 lead naturally into POSIX ACLs.

## 3. Demo review and proposed additions

### Existing demos

- **01 — good ELF experiment, misleading script framing.**  
  Keep the execute-only ELF case. Use a shebang script for the main `r+x` demonstration. Treat the no-shebang case separately, showing direct `execve()` returning `ENOEXEC`, followed by Bash fallback. A tiny C launcher or Python `os.execve()` is enough.

- **02 — the strongest demo.**  
  It covers directory `r`, `x`, `w+x`, and retained current-directory references well. Add the missing `../` case where the current directory loses `x`; this exposes the error in the notes.

- **03 — good normal setuid, `S`, and script cases.**  
  Keep it, but do not use it to support the word “always”. There is no need to duplicate the lecture 2 `nosuid` material here.

- **04 — demonstrates group inheritance, not full collaborative write access.**  
  The captured files are `0644` (`assets/captures/04-setgid.txt:37-38`), so Carol cannot edit Bob’s file. For a real project example, use a dedicated project group with at least two non-owner members, `umask 002`, mutual modification, and a newly created subdirectory.

- **05 — useful, but the control changes more than the sticky bit.**  
  The non-sticky directory belongs to Bob, whereas sticky `/tmp` belongs to root. Use the same test directory immediately before and after `chmod ±t`, and separately show:
  1. an unrelated user cannot delete the file;
  2. the file owner can;
  3. the directory owner can delete another user’s file.

- **06 — adequate and concise.**  
  Optionally add an application requesting `0600` to demonstrate that `umask` cannot add permissions, and show that changing `umask` does not alter existing files.

### Additional high-value demos

1. **First matching class wins.**  
   Use a file with mode `0044`. The owner is denied read access despite group/other read bits, while a non-owner can read it. This demonstrates that triplets are selected, not combined.

2. **An open descriptor survives permission and pathname changes.**  
   Open a file, then `chmod 000`, rename or unlink it, and show:
   - reading through the existing descriptor still works on the local filesystem;
   - opening the pathname again fails or refers to a different object;
   - data remains accessible through another hard link or an open descriptor.

3. **Setid bits are deliberately fragile.**  
   Show the effective UID before and after `chown`, an ownership/group change, or an unprivileged write. This demonstrates a security property that students commonly encounter when setuid “mysteriously disappears”.

4. **Hard link versus symlink.**  
   Change the mode through one hard link and observe it through the other; then contrast this with following a symlink versus removing the symlink itself. Include sticky-directory symlink ownership if a more advanced case is wanted.

5. **Optional advanced demo: `access(2)` versus `open()`.**  
   In a setuid helper, show that `access()` checks real IDs while `open()` normally uses effective/filesystem IDs. Finish with the documented check-then-open race and why `access(); open()` is unsafe. See [access(2)](https://man7.org/linux/man-pages/man2/access.2.html).

Finally, the demo harness needs assertions. `assets/demos/lib/common.sh:95-100` ends `as()` with `|| true`, and `02-dir-perms.sh:30-35` does the same for `as_from()`. Consequently, an exit status of 0 does not prove that expected successes succeeded or expected failures failed. Separate `expect_success` and `expect_failure` helpers, plus mode/ownership assertions, would make the recorded verification substantially stronger.

## Verification notes

All six scripts pass `bash -n`. The state-changing Ubuntu VM scenarios were not rerun during this review; local, self-cleaning checks confirmed the shebang/`ENOEXEC`, starting-directory `x`, and open-descriptor findings. No lecture source or demo files were changed during the analysis.
