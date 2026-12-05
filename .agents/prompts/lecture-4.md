update lecture `04-dac`:

1. general updates

- change reference `assets/demos/` -> `demos/`, `assets/src/` -> `src/` since `demos` and `src` folders are exported by themselves, not as subfolders
- wrap the first paragraph of regular (non-demo) slides with `<div> </div>` so the first sentences on the slide are not shown in grey font
- move slides 6-7 to section 2 (subsection `2.1 Субъекты и объекты`); make sure the crsss-references are updated accordingly
- important:


2. per-slide updates

- slide 4:
  * add reference to the source(-es) i. that presented DAC (clickable reference right on the slide) and / or the autoritative reference to the source on DAC (if missing)

- slide 7:
  * make the scheme smaller to fit the rest of the text

- slide 9:
  * increase margin between the main test and italic in the table's cells
  * **IMPORTANT**: section 1.3 of `02-identity-and-access-management/04-dac/lecture-notes.adoc` discusses peculiarities of access for files and for folders (4 for each, `Комментарии по доступу к файлам` and `Комментарии по доступу к директориям`):
    ** add this text to the slides
    ** if these don't fit to the current slide 9 add one or two extra slides
    ** in comments for files add references to demo 01 (+ the relevant slide)
    ** in comments for folders add references to demo 02 (+ the relevant slide)
    ** make sure all three code snippets in section 1.3 of `02-identity-and-access-management/04-dac/lecture-notes.adoc` are covered by demo 02

- slide 12:
  * update demo 02: show output of `$ ls -ld f` before `chmod 0400 f` to show that bob has `r` access  to file `f/3.txt`
  * split the slide into 2x2 grid: the first terminal and callouts 1-3 - on the first row, the second terminal and the remaining callouts 4-6 - the second row

- slide 15:
  * make the first red box smaller
  * add memo (in red box): in Linux FSUID/FSGID are used, not effective IDs

- slide 17:
  * update the slide's built-in demo to include example of `S` in `ls` output - setuid program without execute bit `x` (as second command shown below the existing output)

- slide 18:
  * align height of the left terminal with the right terminal's

---

- slide 32:
  * let's add table from section 1.7.1 of `02-identity-and-access-management/04-dac/lecture-notes.adoc` with its pre-text `Возможной реализацией хранения ...` on a slide that preceedes this current slide 32
  * start this slide with `Подход на основе матрицы доступа сопряжён с целым рядом ограничений и недостатков, в частности:`

- slide 33:
  * show definition of kuid_t and kgid_t types - down to unsigned int (as done in section 1.7.2 `2-identity-and-access-management/04-dac/lecture-notes.adoc`) - make it compact so that all code snippets fit in this slide

- slide 43:
  * show all `#define S_I*USR`, `#define S_I*GRP`, `#define S_I*OTHER` in the code snippet
  * show some of the macroses like `#define S_ISLNK(m)` so that the text in the 1st callout is easier to understand
  * keep the callouts as in section 1.7.2 `2-identity-and-access-management/04-dac/lecture-notes.adoc`

- slide 39 - update `Удаление файла` subsection:
  * make the presentaion of the basic file operations follow the same template:
    ** call sequence chart/graph that leads from Linux system function (userspace) up to `acl_permission_check`
    ** it is preferable to show the call sites in these sequence along the way and identify the arguments being passed along that contain the necessary for the checks info (inode, dentry, modes, etc)
    ** show in full the main check function: `may_unlink`, `may_create`, `may_open`; discuss the high-level logic that is relevan to the access control: the triplets and ACLs are checked, the linux file attributes and extended attibutes are checked, the capabilities are checked, etc.

  * with this template in mind update the unlink (`may_unlink`) and create (`may_create`) system calls

- slides 42-44:
  * update to match the common template described above

---

1. move slides of the current sections `3.1 Хранение: структура inode` (slides 32-35) and `3.2 Проверка триплетов прав` (slides 37-38) to a new section `2.8 Реализация в ядре`

2. move the rest of the current secion 3 to the end of the presentaion - as its last section dedicated to implementation of the basic file operations in the Linux kernel
   * in this section we show how open, create, unlink (smth. else?) are implemented and outline the functions like `acl_permission_check` that were already discussed

3. add `x.y Реализация в ядре` section to `Дополнительные атрибуты файлов`, `Расширенные атрибуты xattr`, and `Списки контроля доступа`
   * the goal of these sections is to discuss kernel implementations of the corresponding methods and checks

---

- slide 12:
  * turn amber boxes into blue boxes (just like on slide 11)
  * update demo 02 to show `2. x проверяется на каждом каталоге пути`, add a new slide dedicated to this behaviour
  * update the reference from the currently amber box `2. x проверяется на каждом каталоге пути` to point to the new slide

- slide 18:
  * add `Алгоритм проверки прав в Unix` + in-text reference to Kerrisk

- slide 36:
  * extend the source code shown in the custom Vue object:
    ** show the full `generic_permission` function
    ** everything starting from line 487 is a collapsed block
    ** show the closing `}`
    ** don't comment on the collapsed block - it is there just for the sake of completeness

- slide 39:
  * `Мы уже видели в may_delete() и may_open()` - these functions are not shown at this point now, reference the last section

- slide 42:
  * ACLs are also implemented using xattr, so the table's row dedicated to xattr can mension ACLs

---

- slide 17:
  * let's try to make this demo more interesting:
    ** cut `x` on a folder `f4` for user alice, keep for bob
    ** cd into this folder as bob
    ** read file.txt placed in this folder via relative path `cat ./file.txt` and the absolute path `/.../f4/file.txt` - as bob, succesfully
    ** then read this file as alice - via absolute path should fail and via `cat ./file.txt` successd
    ** **IMPORTANT**: first verify that this idea is correct, if it is updated the demo and this slide

- slide 37:
  * the expanded code block moves beyond the slide - a vertical scrollbar is not shown
  * decrease the margin between the first sentence and the source code terminal so the `Linux v6.18: ...` is not too close to `Источники:[19][22]`

---

- slide 47:
  * `Атакующий с правами root иногда сам ставит <code>i</code> на свои файлы – <MitreAttack t="T1222.002" />.` - give a concrete example; don't add this example to the slides

- slide 53
  * after `mount "$LOOP" /mnt` add `echo "Hello, secure deletion via attr s!" > /mnt/file.txt` to show how file `file.txt` is created and its contents (`cat ...` can also be added) - in the left terminal

- slide 55:
  * put `Почему от идеи отказались:` part on the right in a box of an appropriate color

- slide 57:
  * first show how attr are stored and their basic handling functions (getter/sertter macors or inline functions) - one slide
  * then show `vfs_fileattr_get` - one slide
  * then update the current slide:
    ** show the full function `vfs_fileattr_set` text in the source, make the currently ommited code block collapsible, set the max heght of the element so that expanding the block does not move it beyond the slide
    ** increase the right terminal's size, show ` fileattr_set_prepare` in full with clooapsed block currently ommited and fixed max height
    ** make `ioctl(fd, FS_IOC_SETFLAGS, …)` fit one line (e.g. increase the rectangle)
    ** make sure the callout's rectangles wrap their text parts tightly

- slide 58:
  * remove the collapsibility for blocks - show `inode_permission` in full
  * mode the callouts explanations 1-3 to the right
  * make sure the callout's rectangles wrap their text parts tightly

- slide 60:
  * align `Каждый атрибут состоит из` and the blue box on its right horizontally

- slide 65-66
  * first show how xatrr are stored in inode, comment on the main parts of this machanism and show the macroses/functions that get/set their properties (e.g. `xattr_prefix`) - one slide
  * make sure the callout's rectangles wrap their text parts tightly

---

- slide 57:
  * add `set_mask_bits` source code - show on the left

- slide 58:
  * show `struct file_kattr` on slide, comment on its fields

- slide 62:
  * align `Каждый атрибут состоит из` text block with the blue box on its right horizontally

- slide 67:
  * try to squeese `rb_root` and `rb_node` definitions - otherwise it is not clear how `simple_xattr` is stored and referenced - `shmem_inode_info` only has `struct simple_xattrs`
  * in `include/linux/fs.h` view add `struct super_block {` so it is clearer where this handler is defined

- slide 68:
  * `__vfs_setxattr_locked` show almost nothing, let's show a getter function that would make use of `xattr_resolve_name` and the getter function from the handler it locates

---

update section 6:

- rename subsection title `Организация списков` -> `Организация списков контроля доступа`


- slide 71:
  * align text `Каждая запись (ACL entry) состоит из трёх частей` with the table on the right horizontally
  * remove the format remark in the blue box, add a new slide dedicated to the format (follow section `4.2.2. Текстовый формат правил списка контроля доступа` of `02-identity-and-access-management/04-dac/lecture-notes.adoc`) - place this slide after the current 72

- slide 75:
  * add in-text reference to Kerrisk
  * let's add clarification for the `ACL_GROUP`: the groups are enumerated until the one that gives the access rights

- slide 80:
  * in the right terminal show the output of the last command `$ sudo -u johnny ./file_reader 8.sh`
  * add the missing part of the demo: show that `./8.sh` is accessible for rw and is executable, despite being a shell script (which requires both r and x)
    ** show commands `$ sudo -u johnny cat 8.sh` and `sudo -u johnny ./8.sh`
    ** add this snippet after `$ sudo -u johnny ./file_reader 8.sh\nError opening file '8.sh': Permission denied` and before `$ setfacl -m g:alice:rw- 8.sh`
    ** add a remark in the explanations (just point at the fact that .sh is executed, the next slide elaborates on it)

- slide 81:
  * update the source code snippets to use the custom Vue object
  * show a little more code from functions `shell_execve ` and `open_shell_script `, but not the full text

- slide 83:
  * update the source code snippets to use the custom Vue object
  * update this motivating example to closely follow section `4.4.1. Механизм маски прав ACL_MASK` of `02-identity-and-access-management/04-dac/lecture-notes.adoc`:
    ** one the first slide show the problem of `chmod 0700` for a given example ACL
    ** on the next slide show the solution that uses the mask
    ** on the third slide add the commentary that the reverse is not true
    ** keep the current slide 84 as is

- slide 84:
  * add in blue box:
    ```
    Объединение именованных пользователей и групп с группой владельцев файла можно рассматривать как своего рода расширенную группу владельцев: эти правила указываются для конкретных, идентифицируемых пользователей, остальные пользователи (кроме владельца файла) явно не указываются и попадают под правило `ACL_OTHER`.
    ```
  * align text font in every box and paragraf of the slide

- slide 85:
  * update the demo according to section `4.4.1. Примеры использования маски прав` of `02-identity-and-access-management/04-dac/lecture-notes.adoc`:
    ** show all three examples to back the claim experimentally

- slide 87:
  * align text `При создании объекта с запрошенным режимом` with the terminal on its right horizontally
  * decrease the font so the text on the rignt fits the slide

---

- slide 88:
  * align amber boxes - make a grid 2x3, in the first row show the three terminals, in the second row - the three amber boxes

- slide 94
  * instead of `posix_acl_permission` show `get_inode_acl` on the right
  * move the explanations 1-3 to the right
  * make sure the callout's rectangles wrap their text parts tightly
  * add short comment on what these functions are for - in the beginning of the slide
  * **IMPORTANT**: `posix_acl_permission` must be shown on its own slide - the next one:
    ** use all the height of the slide for the custom Vue source code viewer
    ** make sure the max height is set so it does not grow on expanding
    ** make sure in the expanded for it shows the whole function
    ** add collapsed blocks so the main code fragments are shown on slide opening
    ** make sure the callout's rectangles wrap their text parts tightly

- slide 95
  * increase the height of the right terminal so it matches the left one
  * set max height for the right terminal so it does not move when the block is expanded
  * make sure the callout's rectangles wrap their text parts tightly

---

- slide 94:
  * add a slide (before the curent 94, first in subsection 6.5)  that shows and describes `struct posix_acl`

- slide 95:
  * make the source code viewer narrower - to save space for the explanations
  * use callouts to identify all the steps in the ACLpbased permission check algorithm (as shown on slide 76): use the six steps and the callouts to show where the respective checks are done
  * start with expanded source code view

---

- slide 38:
  * after `acl_permission_check` add a new slide, on this new slide show:
    ** `inode_permission` - identify this fuction as most commonly used function for access control checks for various types of objects in various other funtions (**IMPORTANT**: also verify this claim)
    ** add sequence of function calls that lead to call `generic_permission`; outline the selection of custom FS function if it defines and show that `generic_permission` is used otherwise

- slides 99, 100, 102-104:
  * make sure the callout's rectangles wrap their text parts tightly

---

- slide 103
  * make sure the callout's rectangles wrap their text parts tightly
  * callouts 2-3 and 4-6 don't fit the numbered bubble - use separate bubbles
  * show the main parts of the demo source `bind_low_port.c` with comments (espetially the bind command)
  * change the title to `Демо #: CAP_NET_BIND_SERVICE позволяет bind(81, ...) без EUID 0`

- slide 104
  * make sure the callout's rectangles wrap their text parts tightly
  * callouts 1-2 and 3-4 don't fit the numbered bubble - use separate bubbles
  * add in-text reference to Object-capability model
  * show the main parts of the demo source `read_protected.c` with comments (espetially the read)
  * change the title to `Демо #: CAP_DAC_READ_SEARCH позволяет чтение без FSUID 0`
  * remake the demo:
    ** show `uid`, `Cap*`, `NoNewPrivs` in the output of `./read_protected`
    ** keep the compiled program in `./read_protected`
    ** use the `./read_protected` to read `/etc/shadow`, don't create new files

- slide 106
  * for `permitted` capabilities use term `разрешенные`

- slide 107
  * keep this slide dedicated to the file capabilities only
  * add info on capabilities reading:
    ** the setcap(8) and getcap(8) commands
    ** `/proc/PID/status` and `/proc/PID/task/TID/status`
    ** capsh
    ** based on Kerrisk `39.3.6 Assigning and Viewing File Capabilities from the Shell` and the relevant parts of `.tmp/Linux_Capabilities_In_Depth_Review.pdf`
    ** if there is too much info then move it to the next slide
  * then add a new slide dedicated to the inheritable sets (include info from Kerrisk `39.3.5 Purpose of the Process and File Inheritable Sets` and the relevant parts of `.tmp/Linux_Capabilities_In_Depth_Review.pdf`)

- slide 108
  * move the table `Поле /proc/<pid>/status` from this slide to the previous slide
  * increase the font since there is space on the slide
  * make sure the callout's rectangles wrap their text parts tightly

- slide 109
  * increase the font since there is space on the slide
  * make sure the callout's rectangles wrap their text parts tightly

---

- slide 103
  * arrange numbered bubles column-wise (1, 2, 3, 4 in the first column)

- slide 104
  * arrange numbered bubles column-wise (1, 2, 3, 4 in the first column)

- slide 107
  * this slide is cluttered - slit into to by moving the info on reading/writing capabilities
  * `f_E` flag is not defined and it is unclear, what this notation means

- slide 108
  * the slide is quite unfortunate:
    ** it uses notation that is not [yet] defined (`I ∩ F_I`, etc.)
    ** the text instantly turns to exec discussion, that is actually postponed to the later section
    ** rewrite this slide following closely:
       *** Kerrisk, section 39.3.5
       *** sections `Inheritable does not mean "automatically usable by every child"`, `Ambient exists to carry selected authority through ordinary execution` in `.tmp/Linux_Capabilities_In_Depth_Review.pdf`
    ** also mension the ambient and bounded sets (but don't delve into details as these are the topics of the further slides)

---

update slides of lecture 4 section 7:

- demos in the section 7:
  * update the source codes to output fsuid along with ruid and euid (and consolidate the output format)
- rename subsection title `7.2 Наборы процесса и файла` -> `7.2 Наборы потока и файла`

- slide 101
  * reference the draft POSIX 1003.1e and apabilities(7) on the slide
  * fit the new text on the slide - e.g. make the font __a little__ smaller

- slide 107
  * align the table and the amber box horizontally
  * add a memo about the former file caps sets names forced and allowed from this text (a brif in a properrly colored box):
    ```
    The permitted and inheritable file capabilities were formerly known as forced
and allowed. Those terms are now obsolete, but they are still informative. The
permitted file capabilities are the ones that are forced into the process’s permitted
set during an exec(), regardless of the process’s existing capabilities. The
inheritable file capabilities are the ones that the file allows into the process’s
permitted set during an exec(), if those capabilities are also enabled in the process’s
inheritable capability set.
    ```

- slide 108
  * NoNewPrivs  связанный флаг – раздел 7.3

- slide 109
  * move this slide after the two demos slides (after the current slide 111)

- slide 111:
  * outline `=p` on the first line of the left terminal with bounded box numbered 1
  * similarly, outline `=ep` on the first line of the right terminal with bounded box numbered 3

- slides 114 and 115
  * move to the subsection 7.2 - as the last two slides
- slide 114
  * translate the english text in list item 2 and the first blue box
  * align fonts, margins and paddings
- slide 115
  * add the following memo on the slide
    ```It also means that helper programs and descendants require attention: ambient authority is
deliberately designed to travel through ordinary execution.
    ```

---

- slide 115
  * `Новый permitted объединяет три вклада:` - make the list with three rows, move out of the blue box

- slide 116
  * use the regular split (terminal on the left, text on the right; 1.25 vs 1 - check this on other slides)
  * show the commands with line wrapping  (`\` to signify the continuation of the command on the next line)
  * increase font slize in the teminals (and the text to match)

- slide 117
  * sim.: split the slide into two parts as usual, use line wrapping in the command if necessary, increase font size

- slide 118
  * replace text viewer with a bounding box (analogous to slide 115)
  * update the rules to use the full caps sets names (again, similarlty to slide 115)

- slide 120
  * increase font size in the terminals
  * show the numbered bubbles colomn-wise (1 and 1 in the first column, under the left terminal)
  * make sure the callout's rectangles wrap their text parts tightly

- slide 122
  * update according to the changes in slide 120 (described above)

---

- slide 128
  * show `struct cred` in full
  * move the `array.c` on the right, add some more code (at least function name and its `{`, `}`)
  * move the explanations and the blue box to the right
  * move `Поля Cap* в /proc читаются напрямую из struct cred: вывод демо 16 – это и есть содержимое этих полей.` to either callout explanation of a blue box as well

- slide 129
  * show `cap_bprm_creds_from_file` in full with collapsed extra blocks
  * make the code viewer occupy all the space below, sefixt its max height
  * make the callouts numbered bubbles on the right clickable - to scroll the source code to the respective line
  * make sure the callout's rectangles wrap their text parts tightly

- slide 130
  * show `__inet_bind` in full with collapsed extra blocks
  * make the code viewer occupy all the space below, sefixt its max height
  * make the callouts numbered bubbles on the right clickable - to scroll the source code to the respective line
  * make sure the callout's rectangles wrap their text parts tightly

- slide 131
  * show the functions in full with collapsed extra blocks
  * make the code viewers occupy as much space as possible (movein the exlpanations block below)
  * make the callouts numbered bubbles clickable - to scroll the source code to the respective line; place the numbered bubbles column-wise
  * make sure the callout's rectangles wrap their text parts tightly




## TODO

1. show `int vfsgid_in_group_p(vfsgid_t vfsgid)` -> `int in_group_p(kgid_t grp)`;  ` i_gid_into_vfsgid`; `vfsuid = i_uid_into_vfsuid(idmap, inode);` - the UID/GID searches
2. show `inode_owner_or_capable (slide 57)
3. in section on default ACLs use examples from lecture notes, section 4.4.2
4. fix xattr source code `FS связывает значения xattr с inode` (slide 69)
5. !!! review all of the lecture 4 - every section (review of the section 2 is in `docs/todos/`)
6. add slide before `check_acl` that outlines the checks made before tha catual ACL checks call (`if (IS_POSIXACL(inode) && (mode & S_IRWXG))`, `-EAGAIN`, etc.)
7. commen on what VFS is (drive through some other common kernel objects like inode before the snippets discussion?)
8. show checks that are performed outside VFS (socket, pipe)
9.
