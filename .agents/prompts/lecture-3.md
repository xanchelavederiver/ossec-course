update section 1 (lecture 3, PAM):

- change subtitle `Зачем нужен PAM` -> `Назначение PAM`

- slide 4:
  * `Источник данных фиксирован` -> `Источник аутентифицирующих данных фиксирован`
  * `Решение` - make it a list with two els
  * reference lecture 2, slides 101-102, which discussed this issuse in the context of identification
  * remind the viewer on NSS on the slide - that is used to solve the first two (or all three) problems for identification

- slide 5-6:
  * this slide keep title `Назначение PAM`
  * rearrange the slide in the style of slide 103 of lecture 2
  * add timeline with the most important PAM-related events, add comments blow the timeline if necessary
  * incorporate the relevant info from `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf` (section 1)

  * add a new slide (bwtween the current slides 5 and 6) with the architecture (analogous to slide 105 of lecture 2)
  * this new slide gets a new title (e.g. `Архитектура PAM`)
  * incorporate the relevant info from `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf` (section 1, `Critical boundary` note in particular)

  * after the current slide 6 add a new slide based slide 20 of dpo's deck 2 (`../dpo/decks/02-identification-authentication`) - as an example of PAM typical usage
  * keep the style generally unchanged


update section 2 (lecture 3, PAM):

- remove subsection 2.5 (its contents will be dispersed into the other subsections)

- slide 8:
  * add text "PAM представляет собой библиотеку `libpam.so` и систему модулей – динамически подгружаемых библиотек `pam_*.so`." above `PAM-aware`
  * update the text in blue box - make it start with ``libpam` загружает модули с помощью...`
  * align the terminal and the explanations block horizontally (it starts higher then the term)

- slide 9:
  * swap the table with caption and the terminal
  * align the terminal and the table caption horizontally
  * move the blue box from the right column - make it stratch the whole slide
  * `Уже в базовой системе ` -> `В Ubuntu Server 26.04 предустановлены ...`
  * change highlight type: use our custom rounded box - but without callouts (numbered bubles)

- slide 11:
  * don't discuss the config format yet - remove `Строка /etc/pam.conf: service type control module-path module-arguments` and `Строка файла в /etc/pam.d/ – та же без поля service: type control module-path module-arguments`
  * incorporate a missing info from `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf` (sections 2.1, 2.3, 2.4; add the tables of Primary configuration locations and Common services purpose)
  * then acknowledge the special meaning of `other` service - move the current slide 20 here and update it if necessary
  * add a new slide (or add this info where appropriate and fit) after this one that discusses `Precedence of configuration files`
  **N.B.** if the current slide 11 after the incorporating the additional info becomes too bloated it is OK to split it into two (e.g. primary locations, then services' configs from `/etc/pam.d`)

- slide 12:
  * incorporate a missing info from `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf` (section 2.5)
  
  * add a new slide(-s) dedicated to the config format specification:
    ** incorporate info and follow the style of slide 23 of dpo's deck 2 (`../dpo/decks/02-identification-authentication`);
      the style of format line breakout should match the on used througout lecture 2 for files `/etc/passwd`, `/etc/shadow`, etc.
    ** incorporate a missing info from `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf` (section 3)
    ** start with `/etc/pam.conf` moving to the modern `/etc/pam.d/*.conf`
    ** add in-slide examples to demonstrate the configuration rules and convention staying on these slides (i.e. not postponing to the demo slides)

- slide 14:
  * move the current slide 19 here, update accordingly or remove it (see below)
  * update the two slides of this section (current slides 14 and moved 19) with info from `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf` (sections 4 and 5) - actually, make these sections 4 and 5 the barebones of the subsection 2.3

- slide 16:
  * based on `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf`, section 6
  * don't use `historical syntax` since it is actually in active use now
  * keep in-slide examples to demonstrate the concepts and conventiosn staying on these slides

- slide 17
  * based on `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf`, section 7
  * keep in-slide examples to demonstrate the concepts and conventiosn staying on these slides

- add new subsection 2.5
  * the purpose of subsection - demos
  * based on `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf`, section 8

- add new subsection 2.6
  * the subsection purpose: include and substack: Reusing PAM policies
  * based on `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf`, section 9
  * keep in-slide examples to demonstrate the concepts and conventiosn staying on these slides

---

update section 3:

- change the title `3. Конфигурация Ubuntu Server 26.04` to smth like `Типичные конфигурации PAM`
- update the section based on `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf`, section 10
- add Astra Linux


add new section 4:

- based on `.tmp/Linux_PAM_Configuration_Comprehensive_Guide.pdf`, section 11

---

update section 1:

- slide 5:
  * try to make some space between `Обратите внимание` block and the references (e.g. move the scheme up a little bit)

- slide 6:
  * arrows' heads are overlaped by the blocks - move them above
  * center the arrows blocks (on both levels)
  * align `auth`, `account`, `password`, `session` horizontally on the third row of blocks
  * wrap every `pam_*` on the third row of blocks with `<code>...</code>`

- slide 7:
  * fix `pam_sss(8)` reference (e.g. use https://linux.die.net/? - add an object for this; alternatively, make a generic MAN page ref object that accepts direct URL and applies the styling)

- slide 8:
  * move `в OpenSSH 10 сеанс обслуживает...` in amber box
  * align block names (`agetty`, `login`, ...; `sshd`, `sshd-session`, etc.) horizontally
  * add some padding around the block with two schemes

- slide 11:
  * align the terminal and the text on the left horizontaly
  * fix rounding boxes - there must be single border, but each has two now

- slide 13:
  * add comments on `vendordir` under `Linux-PAM` box - why is it needed (give an example usage)

- slide 14:
  * align horizontaly the scheme on the left and the text on the right
  * align arrows on center of the blocks

- slide 15:
  * align horizontaly the table and the amber box

- slide 16:
  * split the slide into two parts, in the first set a 2x2 grid with the terminal and code on the left column and the two amber boxs on the right column

- slide 17:
  * split the slide into two parts, each part is a 1x2 table (2 columns)
  * in the first part the table with caption and the juornaling code with its text are shown
  * in the second part `два уровня конфигурации` and `Два уровня: правило...`
  * align the blocks, justify fonts

- slide 18:
  * center-align the FieldRecord
  * align horizontaly source code block on the left and blue box on the right

- slide 19:
  * center-align the FieldRecord
  * align horizontaly source code block on the left and blue box on the right

---

- silde 22:
  * check the list formating in the blue box
  * highlight the right block `Тип – свойство правила` with the propper formating

- slide 23:
  * the example is off: at this point the four types (management groups) are in the focus, not 
    even more misleading - the control flags are not defined at all
    redo the example to draw attention to the types and their purpose (e.g. in this `auth` stack we authenticate a user, in the following `account` - ..., `password` - ..., `session` - ...)

- slide 24:
  * this slide is also too early to show - it should be somewhere in section 8; move it there for now

- slides 26:
  * move in between the current slides 33 and 34

- slide 27:
  * move in between the current slides 31 and 32

- slide 29:
  * add `include` and `substack` to the table - describe them
  * fix rendering of the blue and amber boxes

- slide 30:
  * make the table a little smaller so its height is equal to the code block's to its left; also slign them horizontally

- slide 31:
  * center-aligne FieldRecord
  * move the numbered bubble of callout #1 to the upper left corner

keep my edits intact

--- 

- all slides
  * check spelling

- slide 11:
  * remove the callouts and the relevant text - we use a lot of PAM modules, not just these two

- slide 13:
  * `в Ubuntu 26.04 каталог поставщика не используется` - that is false
    ** Ubuntu 26.04 installed on a machine **does have** `/usr/lib/pam.d` (usually with two files `polkit-1`, `systemd-user`) - perhaps, a container does not have it?
    ** additional vendordir is also seems to be in use - `/usr/share/pam` (although '/usr/share/security` or '/usr/share/pam/security` dir is missing)
  * in the example teal block also show how `vendordir` forms the two folders paths
    ** verify the example `vendordir=/usr/etc (openSUSE, 2019–2024) pam_limits(8) читает /etc/security/limits.conf, а при его отсутствии – /usr/etc/security/limits.conf`
    ** also investigate the Ubuntu case above - it seems the additional vendor dir is there, but security subfolder is nowhere to be found - is this behaviour openSUSE-specific?
- slide 14:
  * verify the config file search algorithm

- slide 15:
  * add an example of service name swithching (`def_pam_login_service` vs `def_pam_service`) done in PAM-aware `sudo` installed with `--with-pam-login` option (link: https://github.com/sudo-project/sudo/blob/main/plugins/sudoers/auth/pam.c#L270)
  * add descriptive text that clearly states the condition under which this is done (partically covered by me above)
  * make it a new slide that follows slide 15 with the source code, the source reference, etc.

- slide 28:
  * update the FieldRecord: add `[` and `]`, add `...` before the `default=ignore` to show that there can be different number of ret=action pairs

- slide 40:
  * describe the two forms of include: `@include` (Shorthand / Legacy Directive) and `{type} include`  (Standard 4-Column Syntax);
    add example of `@include`
    compare the two, identify their differences
  * add an analogy: `include` is analogous to a macros

- slide 41:
  * add `Отличия `include` и `substack`:` above the teal block as its caption (kind of)
  * add an analogy: `substack` is analogous to a macros

- slide 42:
  * move `Сокращение Debian ` to the current slide 40, also verity the claim - is it realy a Debian-specific syntax, or other Linux OSes actually used it

keep my edits intact unless these edits are required to perform the updates described above

---

- slide 35
  * pamtester - show as a link to man page

- slide 37
  * add a box that explains what 

- slide 38
  * align lower border of the blue box with th two boxes on its right

- slide 48
  * describe `[default=1] pam_permit.so` in more details

- update section 3.1:
  * describe the basics of `pam-auth-update` - analogous to `authselect`

- update section 3.3 caption:
  * `Семейство RHEL: system-auth и authselect` -> `Семейство RHEL: system-auth и `authselect`` - outline authselect

- update section 4:
  * after the tables in section 4.1 for several modules add short but clear descriptions of the module purpose, basic functions, the most commonly used parameters - one slide per module (several for the most important and huge modules like `pam_unix`) with short examples on the slides (if necessary); no separate demo as the following will be such demos
    ** pam_unix
    ** pam_permit, pam_deny
    ** pam_faillock, pam_nologin
    ** pam_access и pam_listfile
    ** pam_time
    ** pam_limits

- **IMPORTANT** switch sections 3 and 4 - change their order:
  * the current section 4 must should preceed the current section 3 since typical configurations use PAM modules extencively, and it is necessary to clarify what they are for

---

slide 53:
  * show `access.conf(5)` rule format

slide 55:
  * show `time.conf(5)` rule format

- update section 4: add short cut clear deactiptions for additional modules (anaogous to pam_unix, pam_permit, pam_deny, pam_faillock, pam_nologin, pam_access, pam_listfile, pam_time, pam_limits)
  * pam_env - between the currents lides 55 and 56
  * pam_succeed_if - after pam_permit, pam_deny (current slide 50)
  * pam_faildelay - after pam_faillock (current slide 51)
  * pam_lastlog - after the new pam_faildelay

---

update `pam_permit и pam_deny` slide (current 50):
  * add analogy (in a blue box): `pam_permit == return 0` in a typical C program, and `pam_deny == return 1` (or `return true` and `return false`, respectively)

update slide 51:
  * move `Вместе с флагом в подробной форме он даёт стеку условный переход.` in a blue box - an analogy box that says `**Аналогия**: подобно флагу перехода на N правил, модуль `pam_succeed_if` позволяет реализовать **оператор ветвления**.`

update slide 54:
  * show pam_lastlog2 and lastlog2 as a reference to Man page

update slides 56 and 58 (pam_access and pam_time)
  * center-align the rules format

update slide 59:
  * reference pam_env.conf(5)

---

analyze typical administrative tasks covered in section 5:
  * verify correctness
  * suggest other examples that worth covering in this section

N.B. password quality and 2FA/MFA are covered later in their own subsections

---

update section 6 (lecture 3):

- in the beginning add a 1-2 slides on passwords:
  * what is password
  * what are the current best practices (OWASP, other sources) - with basic motivation and comments
- then add slide 12 from deck 2 `../dpo/decks/02-identification-authentication/` on password requirements, also add some other standard(-s) (in addition to the two that are already there)

- update demo 9 (slide 113:
  * first show `ls /usr/share/pam-configs/` before `libpam_pwquality` installation
  * then `apt-get install -y libpam-pwquality` that is already there
  * then again `ls /usr/share/pam-configs/` - to show that `libpam_pwquality`'s profile is created; use `cat` to show the contents of this profile
  * and then show `grep -Ev '^#|^$' /etc/pam.d/common-password` that is also already there

- slide 114:
  * remove `Требования ФСТЭК` (to this point there will be a dedicated slide )
  * update the slide - similarly to slides 48-58

- slide 116:
  * remove slide 116 (since `pam_pwqality` has already been covered)
  * replace this slide with a new slide on `pam_pwhistory` which is missing
  * for this new slide use style similar to slides 48-58

- slide 118
  * add one more demo - implemntation of policy based on ФСТЭК rules
  * based on slides 31-32 from deck 2 `../dpo/decks/02-identification-authentication/` (`Настраиваем политику по требованиям ФСТЭК` and `Политика в деле: слабые пароли не проходят`)

---

- slide 114
  * add the clickable references to the relevant OWASP and NIST pages under the table

- slide 115
  * replace plain text `ASVS L2` with a link that leads to the relevant OWASP page
  * similarly for `CIS Controls v8, safeguard 5.2` - add reference

- slide 117
  * repeat `password  requisite                    pam_pwquality.so retry=7 minlen=10 dcredit=-2 ucredit=-2 lcredit=-2 ocredit=-2 dictcheck=0` line ad the output of the first command in the terminal - so that the experiments below are clearer

-slide 122
  * add reference to `ИАФ.3`

---

update section 7:

- slide 125
  * integrate information from slide 11 from deck 2 `../dpo/decks/02-identification-authentication/` on authentication factors into the firstslide of the section;
    ** the table may move to a separate slide with mot info on the mechanisms form this table shon on the slide
    ** don't add reference to the deck 02
  * `по данным отраслевых отчётов MFA отсекает подавляющую часть атак на учётные записи с утёкшими паролями` - add reference to the source
  * turn `pam_google_authenticator` into a link to its man-page using the `Man` (`DebianMan`) Vue custom object

- slide 127
  * turn plain text `RFC 86.0` into an RFC link using custom Vue object

- slide 128
  * show pam_u2f PAM module call added to common-auth - to show the students how 2FA can be setup system-wide

---



## TODO

1. описать базовые модули PAM до типичных конфигуркций (раздел 3), иначе примеры слабо понятны - нужно пояснять, что делает каждый модуль
2. `pam_unix` - как он определяет, что запись о пользователе пришла из `sssd` (через * в хеше)
3. !!! подробнее про контекст PAM (`PAM_AUTHTOK `, `PAM_RHOST` и проч.) - что такое, для чего нужны, какие есть, спец. демо
4. исправить `loginpam_auth` (разбор утилиты `login`) - показать блок `retries = getlogindefs_num("LOGIN_RETRIES", LOGIN_MAX_TRIES);` выше и проч.
5. добравить про различия между `pam_open_session` и `pam_close_session`
```
Both pam_open_session and pam_close_session execute the exact same stack of session rules in your PAM configuration file, in the same top-to-bottom order, calling two different C functions inside each module (pam_sm_open_session() vs. pam_sm_close_session()).
```

general updates:

- change reference `assets/demos/` -> `demos/`, `assets/src/` -> `src/` since `demos` and `src` folders are exported by themselves, not as subfolders
- wrap the first paragraph of regular (non-demo) slides with `<div> </div>` so the first sentences on the slide are not shown in grey font
- move slides 6-7 to section 2 (subsection `2.1 Субъекты и объекты`); make sure the crsss-references are updated accordingly
