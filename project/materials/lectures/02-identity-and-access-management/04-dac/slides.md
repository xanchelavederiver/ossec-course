---
theme: default
title: Механизмы разграничения доступа ОС Linux
author: OSSec
addons: [../../../theme]
layout: cover
colorSchema: light
duration: 115min
mdc: true
selectable: true
transition: slide-left
defaults:
  class: lecture-dac
---

# Лекция 4

## Механизмы разграничения доступа ОС Linux

<!--
Сквозные правила деки: номер слайда – в правом нижнем углу (тема);
внизу каждого слайда (кроме демо) – блок «Источники: [n]» (<Refs ids="…"/>,
номера по sources.json, клик ведёт на слайд routeAlias: refs и подсвечивает
источник); упоминания man-страниц – ссылки (<Man p="name(sec)"/>).
Демонстрационная среда – установленный Ubuntu Server 26.04.1 LTS (эталонная ВМ,
hostname srv, пользователи bob/alice/carol/dave; /tmp на сервере – tmpfs,
остальное – ext4; см. assets/captures/README.md). Фрагменты ядра – v7.3.
-->

---
layout: default
---

# План лекции

<div class="grid grid-cols-2 gap-x-8 mt-4 plan-list">
<div>

1. **Введение** – дискреционная модель управления доступом
2. **Классическая модель Unix** – триплеты прав, специальные биты, umask
3. **Ограничения классической модели** – задачи, которые трудно или невозможно
решить с помощью триплетов
4. **Дополнительные атрибуты файлов** – `chattr`: immutable, append-only

</div>
<div>

5. **Расширенные атрибуты xattr** – метаданные «ключ–значение»
6. **Списки контроля доступа** – POSIX ACL: записи, маска, наследование
7. **Linux Capabilities** – назначение, наборы, `execve`, диагностика
8. **Базовые файловые операции в ядре Linux** – `open`, создание, `unlink`

<div class="mt-4 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Сквозной пример: сервер Ubuntu 26.04 (хост <code>srv</code>), пользователи
<code>bob</code>, <code>alice</code>, <code>carol</code>, <code>dave</code>;
разделы 2, 4–8 сопровождаются демонстрациями
(<code>demos/01–24</code>).
</div>

</div>
</div>

<style>
.plan-list li { margin: 0.45em 0; }
</style>

<!--
Восемь разделов. Центральный вывод лекции: классическая дискреционная модель
Unix остаётся ядром разграничения доступа в Linux, однако на практике её
дополняют дополнительные атрибуты файлов, расширенные атрибуты, списки
контроля доступа и capabilities. Каждый механизм решает свой класс задач и
имеет собственные ограничения. Разделы 1–2 вводят модель, её механизмы и
представление в VFS, раздел 3 формулирует ограничения, разделы 4–6 разбирают
атрибуты и ACL. Раздел 7 начинается с назначения capabilities, терминологии и
вводных демонстраций bind и read-only доступа, затем разбирает process/file
capability sets, execve, UID 0, no_new_privs и user namespaces, а завершается
диагностикой и проектированием служб. Раздел 8 объединяет эти сведения на
путях исполнения open, создания и unlink. Лекция опирается на материал
лекции 2: пользователи и группы, идентификаторы процесса.
-->

---
layout: section
---

# 1. Введение
## Дискреционная модель управления доступом

---

# Списки правил доступа – сердце дискреционной модели

<div>

**Избирательное (дискреционное) управление доступом** (discretionary access
control, DAC) – управление доступом субъектов к объектам на основе списков
управления доступом или матрицы доступа; права на объект определяет его
владелец.
</div>

<div class="mt-1 text-xs">
Теоретическая основа – <a href="https://doi.org/10.1145/775265.775268">матрица доступа B. W. Lampson, «Protection» (1971; переиздание 1974)</a>;
<a href="https://csrc.nist.gov/glossary/term/discretionary_access_control">авторитетное определение DAC – NIST</a>.
</div>

<div class="grid grid-cols-2 gap-3 mt-2">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Владелец ресурса</b><br/>
пользователь, создавший ресурс, становится его владельцем и устанавливает,
кто и какие действия может выполнять с этим ресурсом
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Делегирование прав</b><br/>
владелец может передавать права доступа другим пользователям
или группам пользователей
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Контроль действий</b><br/>
для каждой пары «субъект–объект» явно определяются допустимые операции:
чтение, запись, выполнение
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Идентификация</b><br/>
все субъекты и объекты однозначно идентифицированы – в Unix
идентификаторами служат UID и GID (лекция 2)
</div>
</div>

<v-click>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10">
Модель разрабатывалась в 1970-х годах для организации многопользовательской
работы; требования защищённости выводились из задачи <b>разделения</b>
пользователей, а не из современной модели угроз.
</div>

</v-click>

<Refs ids="lampson-protection nist-dac kerrisk-tlpi" />

<!--
Определение дискреционной модели: доступ субъектов к объектам управляется на
основе прав, назначаемых владельцем объекта. Четыре принципа: владелец,
делегирование, контроль действий, идентификация. Подчеркнуть связь с
лекцией 2: идентификация субъектов уже построена – UID/GID; эта лекция
отвечает на следующий вопрос: как идентифицированным субъектам
разграничивается доступ к объектам. Янтарное замечание – исторический
контекст: модель 1970-х, задача – многопользовательская работа; свойства
защиты от современных атак из неё не следуют автоматически. Прямые ссылки
на слайде ведут на статью Лампсона, где представлена матрица доступа, и на
глоссарий NIST с определениями DAC из NIST SP 800-192 и SP 800-53 Rev. 5.
-->

---

# Unix реализует смешанный вариант дискреционной модели

<div>

Возможны несколько подходов к построению дискреционного управления доступом:
</div>

<div class="t-table mt-3">

| Подход | Кто назначает права |
|---|---|
| Владелец | каждый объект имеет привязанного субъекта-**владельца**; именно он устанавливает права доступа |
| Суперпользователь | выделенный субъект устанавливает права владения для всех остальных субъектов системы |
| Передача прав | субъект, обладающий правом доступа, может передать это право любому другому субъекту |
| **Смешанный** | владельцы устанавливают права на свои объекты, **и** суперпользователь может изменять права и владельца любого объекта |

</div>

<v-click>

<div class="mt-4 p-3 border-l-4 border-teal-500 bg-teal-500/10">
В Unix реализован <b>смешанный вариант</b>: права на файл задаёт владелец,
однако суперпользователь <code>root</code> игнорирует результаты проверок и
может изменить права и владельца любого объекта. Вследствие этого ограничить
действия <code>root</code> средствами самой модели невозможно – к этому
ограничению мы вернёмся в разделе 3.
</div>

</v-click>

<Refs ids="dac-wiki kerrisk-tlpi" />

<!--
Таксономия подходов к построению DAC. В Unix – смешанный вариант: и владельцы,
и всевластный суперпользователь. Это проектное решение 1970-х имеет прямое
следствие для безопасности: политика, которую нельзя навязать root, не
защищает от компрометации root. Заложить мост к разделу 3 (ограничения) и
разделу 4 (атрибут i, который ограничивает даже root, но вводится уже другим
механизмом).
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="1" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# Субъекты – процессы, объекты – файлы

<div>

**Субъект доступа** – программа (процесс), запущенная от имени некоторого
пользователя: права процесса определяются идентификаторами его пользователя
(лекция 2 – эффективный UID, список групп). Объекты доступа различаются по
типу – тип показывает первый символ вывода `ls -l`:
</div>

<div class="t-table text-xs mt-2">

| Тип (`ls`) | Объект | Замечание |
|:---:|---|---|
| `-` | обычный файл | содержимое и метаданные файла |
| `d` | каталог | «файл-список»: список названий файлов и ссылок на их inode |
| `l` | символическая ссылка | права `rwxrwxrwx` фиктивны – действуют права целевого файла |
| `c` | символьное устройство | поток байтов: терминал, `/dev/null` |
| `b` | блочное устройство | обмен блоками данных: диск, DVD-привод |
| `p`, `s` | именованный канал, сокет | механизмы IPC (лекция 2, раздел 2.1) |

</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Права доступа хранятся в метаданных объекта, поэтому единые правила
разграничения действуют для всех перечисленных типов объектов – файловый
интерфейс унифицирует доступ к устройствам и механизмам IPC.
</div>

<Refs ids="nemeth shotts" />

<!--
Субъект – не пользователь, а процесс, действующий от имени пользователя:
проверки прав используют идентификаторы процесса. Таблица типов объектов –
повторение из лекции 2, расширенное замечанием о символических ссылках: их
права фиктивны, проверяются права целевого файла. Единообразие файлового
интерфейса – причина, по которой одна модель прав покрывает устройства,
каналы и сокеты.
-->

---

# Категории субъектов и виды прав доступа

<div>

Права доступа (режим, *file mode*) записываются **триплетами прав**
(permissions triplet) – по одному на каждую категорию субъектов
(<Man p="inode(7)" />, <Man p="chmod(1)" />).
</div>

<div class="tri-scheme">
  <div class="tri-cell"><div class="tri-head">владелец<br/><b>user</b></div><div class="tri-bits">r w x</div></div>
  <div class="tri-cell"><div class="tri-head">группа владельцев<br/><b>group</b></div><div class="tri-bits">r w x</div></div>
  <div class="tri-cell"><div class="tri-head">остальные<br/><b>other</b></div><div class="tri-bits">r w x</div></div>
</div>

<div class="grid grid-cols-[1.2fr_1fr] gap-5 mt-2 items-start">
<div>

**Права доступа:**

- **чтение** (read, `r`) – содержимое объекта можно читать;
- **запись** (write, `w`) – содержимое можно изменять;
- **выполнение** (execute, `x`) – файл можно исполнить как программу.

</div>
<div>

**Категории субъектов:**

1. **владелец** (user) – единственный пользователь, обозначенный владельцем файла;
2. **группа** (group) – пользователи, входящие в группу владельцев файла;
3. **остальные** (other) – прочие пользователи системы.

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Категории <b>не пересекаются при проверке</b>: для конкретного процесса
действует ровно один триплет – первый подходящий по порядку
«владелец → группа → остальные» (раздел 2.3).
</div>

<Refs ids="kerrisk-tlpi rh-dac" />

<style>
.tri-scheme { display: flex; gap: 0.45em; width: 82%; margin: 0 auto; }
.tri-cell { flex: 1; border: 1px solid var(--slidev-theme-primary, #2b90b6); border-radius: 6px; overflow: hidden; text-align: center; }
.tri-head { font-size: 0.62rem; padding: 0.2em; background: rgba(43,144,182,0.12); line-height: 1.2; }
.tri-bits { font-family: var(--slidev-code-font-family, monospace); font-size: 1.05rem; letter-spacing: 0.14em; padding: 0.15em 0; }
</style>

<!--
Девять атрибутов = три триплета по три права. Смысл r/w/x для файлов очевиден,
для каталогов – нет, этому посвящён следующий раздел. Ключевая деталь в
янтарной рамке: категории проверяются по порядку и выбирается ровно один
триплет – отсюда неожиданные эффекты, когда права владельца меньше прав
группы. Это тезис-мост к алгоритму проверки (раздел 2.3).
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="2" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# Права доступа к файлам и директориям

<div class="t-table text-xs mt-3">

| Право | Файлы | Каталоги |
|:---:|---|---|
| `r` | разрешает открытие и чтение файла | разрешает получение **списка файлов** каталога<br/><span class="permission-note">для вывода содержимого файлов каталога или информации о них также требуется атрибут исполнения `x`</span> |
| `w` | разрешает запись в файл и его усечение<br/><span class="permission-note"><b>не</b> позволяет переименовывать или удалять файлы – права на эти операции определяются атрибутами каталога</span> | разрешает создание, удаление и переименование файлов в каталоге<br/><span class="permission-note"><b>только вместе с</b> `x`</span> |
| `x` | позволяет исполнить файл как программу | разрешает:<br/>- «проход» через каталог (`cd`)<br/>- доступ к метаданным его файлов<br/><span class="permission-note">также называется правом **поиска** (search)</span> |

</div>

<Refs ids="nemeth shotts kerrisk-tlpi rh-dac" />

<style>
.permission-note { display: inline-block; margin-top: 0.45rem; font-style: italic; }
</style>

<!--
Таблица интерпретации прав. Следующие два слайда раскрывают по четыре
практических следствия для файлов и каталогов. В ядре право прохода проверяется
при разрешении каждого компонента пути (раздел 8.2, функция may_lookup).
-->

---

# Доступ к файлам: четыре особенности

<div class="grid grid-cols-2 gap-3 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>1. Копирование требует <code>r</code>.</b> 
<div class="mt-2">
Содержимое исходного файла необходимо прочитать, поэтому одних прав 
<code>w</code> и <code>x</code> на каталог, содержащий файл, недостаточно.</div>
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>2. <code>w</code> не разрешает переименование и удаление.</b>
<div class="mt-2">
Для этих операций требуются <code>w</code> и <code>x</code> на каталог, содержащий
файл; право <code>w</code> на сам файл не участвует в проверке.
</div>
<div class="mt-2">Демо 02 → слайд «Демо 02: запись в каталог требует права прохода».</div>
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>3. Бинарному файлу ELF достаточно <code>x</code>.</b>
<div class="mt-2">
Код загружает ядро при исполнении системного вызова <code>execve(2)</code>; 
право <code>r</code> для запуска не требуется, но без него прочитать файл нельзя.
</div>
<div class="mt-2">Демо 01 → слайд «Демо 01: бинарному файлу достаточно x».</div>
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>4. Скрипту требуются <code>r</code>, <code>x</code> и шебанг.</b>
<div class="mt-2">
Шебанг указывает интерпретатор (в случае отсутствия подразумевается <code>/bin/sh</code>); 
<code>x</code> разрешает запуск, а <code>r</code> позволяет интерпретатору прочитать 
текст программы.
</div>
<div class="mt-2">Демо 01 → слайд «Демо 01: исполнение скрипта требует и r, и x».</div>
</div>
</div>

<SrcRef>
См. <code>demos/01-file-perms.sh</code> и <code>demos/02-dir-perms.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi man-execve rh-dac" />

<!--
Комментарии по доступу к файлам из раздела 1.3 конспекта. Пункты 1, 3 и 4
показаны в демо 01, пункт 2 – в демо 02. Для скрипта без шебанга оболочка может
попытаться исполнить его сама; явный шебанг устраняет зависимость от этого
поведения и необходим для выбора нужного интерпретатора.
-->

---

# Доступ к каталогам: четыре особенности

<div class="grid grid-cols-2 gap-3 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>1. <code>r</code> без <code>x</code>: видны только названия файлов.</b>
<div class="mt-2">
Содержимое файлов недоступно даже при <code>r</code> на сами файлы; метаданные inode,
включая владельцев и триплеты прав, также недоступны.
</div>
<div class="mt-2">Демо 02 → слайд «Демо 02: действия прав r и x на каталоге», выноски 1–3.</div>
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>2. <code>x</code> проверяется на каждом каталоге пути.</b>
<div class="mt-2">
Для чтения <code>/home/bob/file.txt</code> нужны <code>x</code> на <code>/</code>,
<code>/home</code>, <code>/home/bob</code> и <code>r</code> на файл. В
относительном пути проверяются только входящие в него каталоги.
</div>
<div class="mt-2">Демо 02 → слайд «Демо 02: относительный путь начинается с текущего каталога»; реализация – раздел 8.2.</div>
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>3. <code>x</code> без <code>r</code>: доступ по известному имени.</b>
<div class="mt-2">
Перечислить названия файлов нельзя, но открыть файл с известным именем можно.
Такой режим применяют для контроля доступа к содержимому общедоступных каталогов.
</div>
<div class="mt-2">Демо 02 → слайд «Демо 02: действия прав r и x на каталоге», выноски 4–6.</div>
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>4. Изменение содержимого каталога требует <code>w</code> и <code>x</code>.</b>
<div class="mt-2">
Создание и удаление файла изменяют список записей каталога и обращаются к
метаданным, поэтому одного <code>w</code> недостаточно.
</div>
<div class="mt-2">Демо 02 → слайд «Демо 02: запись в каталог требует права прохода».</div>
</div>
</div>

<SrcRef>
См. <code>demos/02-dir-perms.sh</code>.
</SrcRef>

<Refs ids="nemeth shotts kerrisk-tlpi rh-dac" />

<!--
Комментарии по доступу к каталогам из раздела 1.3 конспекта. Для
относительного пути ../sub2/file.txt из /home/bob/sub1 требуется x на
/home/bob и /home/bob/sub2, но не на / и /home. Все четыре свойства прав
на каталоги воспроизводятся в demos/02-dir-perms.sh.
-->

---

# Демо 01: бинарному файлу достаточно x

<div class="grid grid-cols-[1.15fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/01-file-perms.txt" section="1" title="bob@srv · ELF без права чтения" fontSize="0.55rem">
  <TCallout :line="2" :col="3" :span="13" :n="1" />
  <TCallout :line="5" :col="3" :span="10" :n="2" />
  <TCallout :line="8" :col="1" :span="26" :n="3" />
</TerminalCapture>

</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> копии <code>/bin/ls</code> оставлены только биты исполнения: режим <code>0111</code></div>
<div><span class="co-ball">2</span> запуск бинарного файла ELF выполняется успешно – право <code>r</code> для этого не требуется</div>
<div><span class="co-ball">3</span> прочитать тот же файл нельзя: загрузку кода выполняет ядро при <code>execve(2)</code>, а не процесс пользователя</div>
</div>

</div>
</div>

<SrcRef>
См. <code>demos/01-file-perms.sh</code>.
</SrcRef>

<Refs ids="man-execve kerrisk-tlpi" />

<!--
Право x без r для ELF: исполнение выполняется успешно, чтение – нет. Причина:
код загружает ядро в ходе execve, процессу пользователя дескриптор файла не
выдаётся. Деталь про multi-call binary объяснить устно: /bin/ls в Ubuntu
26.04 – тонкая обёртка над единым coreutils, который диспетчеризуется по
argv[0]; переименованная копия отвечает «unknown program», поэтому копия в
демонстрации сохраняет имя ls.
-->

---

# Демо 01: исполнение скрипта требует и r, и x

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/01-file-perms.txt" section="2" title="bob@srv · скрипты: bash и python" fontSize="0.5rem">
  <TCallout :line="4" :col="1" :span="32" :n="1" />
  <TCallout :line="6" :col="1" :span="9" :n="2" />
  <TCallout :line="14" :col="1" :rows="3" :span="66" :n="3" />
  <TCallout :line="20" :col="1" :span="18" :n="4" />
</TerminalCapture>

</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> скрипт с режимом <code>0111</code> не исполняется: интерпретатору требуется <b>прочитать</b> текст программы</div>
<div><span class="co-ball">2</span> после <code>chmod 0555</code> (чтение + исполнение) запуск успешен – даже без шебанга: ядро выберет <code>/bin/sh</code> для исполнения этого файла</div>
<div><span class="co-ball">3</span> python-код без шебанга также исполняется с помощью <code>/bin/sh</code>, что порождает синтаксические ошибки</div>
<div><span class="co-ball">4</span> первая строка-<b>шебанг</b> <code>#!/usr/bin/python3</code> указывает ядру интерпретатор – запуск успешен</div>
</div>
</div>
</div>

<SrcRef>
См. <code>demos/01-file-perms.sh</code>.
</SrcRef>

<Refs ids="man-execve kerrisk-tlpi" />

<!--
Скрипт – текстовый файл: право x разрешает execve, но затем интерпретатор
открывает файл на чтение обычным open – требуется r. Отличие от ELF
принципиально и позже объяснит, почему setuid на скриптах игнорируется
(раздел 2.4) и почему при ACL права r и x могут быть выданы разными
правилами (раздел 6.2). Шебанг обрабатывает ядро в sys_execve: извлекает
путь интерпретатора и перезапускает execve для него.
-->

---

# Демо 02: действия прав r и x на каталоге

<div class="grid grid-cols-2 gap-x-4 gap-y-2 mt-2 items-start">
<div>

<TerminalCapture src="captures/02-dir-perms.txt" section="1" title="bob@srv · r без x" fontSize="0.43rem">
  <TCallout :line="12" :col="1" :span="10" :n="1" />
  <TCallout :line="15" :col="1" :rows="3" :span="31" :n="2" />
  <TCallout :line="19" :col="1" :span="31" :n="3" />
</TerminalCapture>

</div>
<div class="p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1.5">
<div><span class="co-ball">1</span> до <code>chmod</code> владелец <code>bob</code> имеет <code>r</code> на <code>f/3.txt</code>; после <code>chmod 0400 f</code> у каталога остаётся только чтение</div>
<div><span class="co-ball">2</span> названия файлов видны, но метаданные inode недоступны – владельцы и права доступа скрыты знаками <code>?</code></div>
<div><span class="co-ball">3</span> до смены режима содержимое читается, после – недоступно, несмотря на <code>r</code> на сам файл</div>
</div>
</div>
<div>

<TerminalCapture src="captures/02-dir-perms.txt" section="2" title="bob@srv · x без r" fontSize="0.47rem" padBottom="0.4em">
  <TCallout :line="5" :col="1" :span="10" :n="4" />
  <TCallout :line="7" :col="1" :span="50" :n="5" />
  <TCallout :line="9" :col="1" :span="6" :n="6" />
</TerminalCapture>

</div>
<div class="p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1.5">
<div><span class="co-ball">4</span> режим <code>0100</code>: только «проход» в каталог</div>
<div><span class="co-ball">5</span> список названий файлов получить нельзя</div>
<div><span class="co-ball">6</span> доступ по известному названию файла работает</div>
</div>
</div>
</div>

<SrcRef>
См. <code>demos/02-dir-perms.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi shotts" />

<!--
Каталог – «файл-список»: r даёт чтение списка имён, x – проход к inode
файлов. По отдельности права дают два несимметричных режима: r без x –
видны имена, но ни метаданные, ни содержимое недоступны (ls показывает
знаки вопроса); x без r – имена перечислить нельзя, но файл с известным
именем полностью доступен. Второй режим применяют для общедоступных
каталогов, где содержимое выдаётся только знающим имя файла.
-->

---

# Демо 02: запись в каталог требует права прохода

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/02-dir-perms.txt" section="3" title="bob@srv · w без x и w с x" fontSize="0.5rem">
  <TCallout :line="8" :col="1" :span="10" :n="1" />
  <TCallout :line="9" :col="1" :rows="8" :span="53" :n="2" />
  <TCallout :line="18" :col="1" :rows="6" :span="28" :n="3" />
</TerminalCapture>

</div>
<div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> каталогу оставлено только право записи: <code>d-w-------</code></div>
<div><span class="co-ball">2</span> создание, копирование, переименование и удаление завершаются отказом: операции записи в каталог требуют доступа к метаданным, то есть права <code>x</code></div>
<div><span class="co-ball">3</span> при <code>0700</code> те же операции выполняются успешно</div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10">
<b>Вывод:</b> право <code>w</code> на каталог действует только в сочетании
с <code>x</code>; право <code>w</code> на сам файл не участвует
в операциях создания, переименования и удаления.
</div>

</div>
</div>

<SrcRef>
См. <code>demos/02-dir-perms.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi nemeth" />

<!--
Право w на каталог без x бесполезно: любая операция изменения списка файлов
обращается к метаданным и требует права прохода. В ядре это видно по флагам
проверки MAY_WRITE | MAY_EXEC в may_create и may_delete_dentry – покажем в разделе
7.1. Повторить тезис о том, что rm/mv регулируются каталогом, а не файлом.
-->

---

# Демо 02: относительный путь начинается с текущего каталога

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/02-dir-perms.txt" section="4" title="bob@srv · cwd=/home/bob/restricted/f4" fontSize="0.43rem">
  <TCallout :line="3" :col="1" :rows="5" :span="41" :n="1" />
  <TCallout :line="8" :col="1" :rows="4" :span="38" :n="2" />
  <TCallout :line="12" :col="1" :rows="2" :span="56" :n="3" />
  <TCallout :line="14" :col="1" :rows="2" :span="30" :n="4" />
</TerminalCapture>

</div>
<div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> <code>bob</code> уже находится в <code>restricted/f4</code>; у <code>restricted</code> нет <code>x</code> для <code>alice</code>, а у <code>f4</code> и файла нужные права доступа есть</div>
<div><span class="co-ball">2</span> у <code>bob</code> относительный и абсолютный пути работают</div>
<div><span class="co-ball">3</span> абсолютный путь от <code>alice</code> проходит через <code>restricted</code> – отказ</div>
<div><span class="co-ball">4</span> <code>./file.txt</code> разрешается внутри уже текущего <code>f4</code>; каталог <code>restricted</code> повторно не проходится – успех</div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
<b>Вывод:</b> относительный путь не требует повторной проверки <code>x</code>
на родительских каталогах текущего каталога. Однако <code>x</code> на самом
<code>f4</code> и <code>r</code> на файле по-прежнему необходимы.
</div>

</div>
</div>

<SrcRef>
См. <code>demos/02-dir-perms.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi nemeth" />

<!--
Каталог restricted недоступен для alice (0700), а bob входит в restricted/f4.
У f4 остаётся режим 0755, у файла – 0644. Команды sudo -u
alice сохраняют текущий каталог bob: сама alice войти в f4 через restricted
уже не могла бы. Абсолютный путь требует пройти restricted и завершается
отказом. Путь ./file.txt разрешается от уже выбранного каталога f4, поэтому
restricted повторно не проверяется и чтение успешно. При этом x на f4 и r на
файле остаются обязательными: если снять x с самого f4, относительное чтение
тоже завершится отказом.
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="3" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# Алгоритм проверки прав в Unix

<div>

Ядро проверяет права при каждом системном вызове, получающем **путь** к файлу;
в проверках участвуют идентификаторы процесса (эффективные UID и GID, список
дополнительных групп – лекция 2). Порядок проверки приведён по
<a href="https://man7.org/tlpi/">Керриску, раздел 15.4.3</a>.
</div>

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

1. Процесс **привилегирован** (эффективный UID 0 или соответствующие
   capabilities) → полный доступ.
2. Эффективный UID процесса **равен UID владельца** файла → действует
   **первый** триплет (владелец файла).
3. Эффективный GID или любая дополнительная группа процесса **совпадает
   с группой** файла → действует **второй** триплет (группа владельцев файла).
4. Иначе → действует **третий** триплет (остальные пользователи).

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Проверки выполняются <b>по порядку и прекращаются</b> на первом подходящем
правиле. Если права группы шире прав владельца, владелец получит
<b>меньше</b> прав, чем участники группы, – правило владельца уже выбрано.
</div>

</div>
<div>

<div class="p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
<b>Проверка выполняется при открытии.</b> После <code>open()</code> вызовы
<code>read()</code>, <code>write()</code>, <code>mmap()</code> по полученному
дескриптору <b>права не проверяют</b>: изменение режима файла на уже открытый
дескриптор не действует.
</div>

<div class="mt-2 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
<b>Важно для Linux:</b> файловые проверки используют <b>FSUID и FSGID</b>,
а не эффективные UID и GID. Обычно эти пары идентификаторов совпадают.
</div>

<v-click>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
В ядре проверка привилегированности выполняется <b>после</b> обычных
проверок – чтобы не вычислять capabilities, когда доступ и так разрешён
(раздел 2.8, <code>generic_permission</code>).
</div>

</v-click>

</div>
</div>

<Refs ids="kerrisk-tlpi man-open" />

<!--
Алгоритм по Керриску, р. 15.4.3. Два важных следствия. Первое: порядок
строгий, правило выбирается одно – триплеты не объединяются; парадокс
«владелец с меньшими правами, чем группа» реален. Второе: проверка
привязана к open; выданный дескриптор не перепроверяется – отсюда классы
атак TOCTOU и практика передачи дескрипторов. В Linux при файловых проверках
формально используются FSUID/FSGID, а не EUID/EGID; обычно они совпадают, но
различие существенно при явной смене fsuid/fsgid. Замечание о порядке проверки
привилегий – оптимизация в ядре, подтвердим кодом generic_permission.
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="4" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# setuid: процесс получает UID владельца файла

<div>

Бит **setuid** (`04000`, SUID) выполняет единственную функцию: исполняемый файл с SUID
всегда выполняется с **эффективным UID владельца файла**, независимо от того,
какой пользователь выполнил запуск (<Man p="execve(2)" />).
Эксплуатация setuid/setgid-программ – часто применяемая техника
повышения привилегий <MitreAttack t="T1548.001" />.
</div>

<div class="grid grid-cols-[1.15fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/03-setuid.txt" section="1" title="bob@srv · setuid-root и S без x" fontSize="0.5rem">
  <TCallout :line="2" :col="4" :span="1" :n="1" />
  <TCallout :line="4" :col="14" :span="4" :n="2" />
  <TCallout :line="14" :col="4" :span="1" :n="1" />
</TerminalCapture>

</div>
<div>

- в выводе `ls` setuid показан символом **`s`** вместо `x` в первом
  триплете <span class="co-ball">1</span>;
- заглавная **`S`** означает: setuid установлен, а права `x` у владельца
  **нет**;
- файлы с владельцем `root` <span class="co-ball">2</span> называют
  **setuid-root**: их запуск даёт процесс с эффективным UID 0.

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
С помощью этого механизма обычный пользователь может изменить собственный пароль:
<code>passwd</code> – setuid-root программа, поэтому имеет доступ на запись к файлу
<code>/etc/shadow</code> (лекция 2).
</div>

<div class="mt-2 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
Каждая setuid-root программа – часть <b>поверхности атаки</b>: ошибка в ней
исполняется с привилегиями суперпользователя.
</div>

</div>
</div>

<SrcRef>
См. <code>demos/03-setuid.sh</code>.
</SrcRef>

<Refs ids="rh-suid kerrisk-tlpi" />

<!--
Определение setuid и нотация s/S. Список setuid-root программ базовой
системы – su, mount/umount, passwd, chsh/chfn, gpasswd, newgrp, sudo (в 26.04 –
sudo.ws), на установленном сервере ещё fusermount3 и ntfs-3g: у каждой
есть законная причина работать с euid 0. Связка с лекцией 2: смена пароля
пользователем – запись в /etc/shadow, доступный только root. Красная
рамка – тезис о поверхности атаки: исторически значительная часть
локальных повышений привилегий – ошибки в setuid-программах.
-->

---

# Демо 03: эффективный UID определяется владельцем файла

<div>

Программа <code>userinfo.c</code> печатает <code>getuid()</code> и
<code>geteuid()</code> – реальный и эффективный UID процесса
(исходный код: <code>src/userinfo.c</code>).

</div>

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/03-setuid.txt" section="2" title="bob@srv · без setuid" fontSize="0.5rem" style="height: 12rem" />

</div>
<div>

<TerminalCapture src="captures/03-setuid.txt" section="3" title="bob@srv · с setuid" fontSize="0.5rem" padBottom="0.4em" style="height: 12rem">
  <TCallout :line="4" :col="1" :span="10" :n="1" />
  <TCallout :line="4" :col="14" :span="5" :n="1" />
  <TCallout :line="7" :col="36" :span="12" :n="2" />
  <TCallout :line="10" :col="36" :span="12" :n="3" />
</TerminalCapture>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> файл передан пользователю <code>alice</code>, установлен setuid: <code>-rwsr-xr-x</code></div>
<div><span class="co-ball">2</span> запуск от <code>bob</code>: реальный UID – <code>bob</code>, эффективный – <code>alice</code></div>
<div><span class="co-ball">3</span> запуск от <code>carol</code>: эффективный UID снова <code>alice</code> – определяется владельцем файла, а не запускающим</div>
</div>
</div>

<SrcRef>
См. <code>demos/03-setuid.sh</code> · <code>src/userinfo.c</code>.
</SrcRef>

<Refs ids="rh-suid kerrisk-tlpi" />

<!--
Слева контроль: без setuid реальный и эффективный UID совпадают с
запустившим. Справа эксперимент: после chown alice + chmod u+s эффективный
UID всегда alice – у процесса появляются права alice на время исполнения.
Механизм наследования идентификаторов при execve разобран в лекции 2
(раздел 2.4): euid перезаписывается UID владельца файла при установленном
setuid, сохранённый UID получает копию нового euid.
-->

---

# Демо 03: S – setuid без права исполнения

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/03-setuid.txt" section="4" title="bob@srv · бит s при снятом x владельца" fontSize="0.55rem">
  <TCallout :line="3" :col="4" :span="1" :n="1" />
  <TCallout :line="5" :col="1" :span="67" :n="2" />
  <TCallout :line="8" :col="36" :span="12" :n="3" />
</TerminalCapture>

</div>
<div>

<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> <code>ls</code> показывает <code>S</code>: setuid установлен, но права исполнения у владельца нет</div>
<div><span class="co-ball">2</span> владелец <code>alice</code> запустить файл <b>не может</b> – в её триплете нет <code>x</code></div>
<div><span class="co-ball">3</span> остальные запускают файл по своим триплетам, и эффективным UID становится владелец <code>alice</code></div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Бит setuid и право исполнения – <b>независимые атрибуты</b>: setuid
определяет, <i>от чьего имени</i> исполнять, триплеты – <i>кому</i>
разрешён запуск.
</div>

</div>
</div>

<SrcRef>
См. <code>demos/03-setuid.sh</code>.
</SrcRef>

<Refs ids="rh-suid" />

<!--
Любопытный угловой случай: setuid установлен, а права x у владельца нет.
Владелец запустить файл не может (его собственный триплет запрещает), а
прочие пользователи могут – и получают эффективный UID владельца. Вывод в
голубой рамке: два ортогональных вопроса – кому разрешён запуск (триплеты)
и от чьего имени он выполняется (setuid).
-->

---

# setuid на скриптах игнорируется

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/03-setuid.txt" section="5" title="bob@srv · setuid-скрипт" fontSize="0.55rem">
  <TCallout :line="9" :col="4" :span="1" :n="1" />
  <TCallout :line="9" :col="14" :span="5" :n="1" />
  <TCallout :line="11" :col="1" :span="13" :n="2" />
</TerminalCapture>

</div>
<div>

<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1.5">
<div><span class="co-ball">1</span> скрипт принадлежит <code>alice</code>, бит <code>s</code> установлен</div>
<div><span class="co-ball">2</span> тем не менее <code>id</code> показывает <code>uid=1001(bob)</code> – эффективный UID <b>не изменился</b></div>
</div>
</div>

<div class="mt-3 p-3 border-l-4 border-red-500 bg-red-500/10">
Для скриптов (файлов с шебангом) ядро Linux <b>игнорирует</b> setuid- и
setgid-биты: исполнение скрипта – это два разнесённых во времени действия,
<code>execve(2)</code> интерпретатора и чтение файла, – и между ними файл
можно подменить.
</div>

</div>
</div>

<SrcRef>
См. <code>demos/03-setuid.sh</code>.
</SrcRef>

<Refs ids="unix-se-setuid kerrisk-tlpi man-execve" />

<!--
Setuid-скрипты запрещены со времён классических атак на Unix: между execve,
который поднимает привилегии, и открытием скрипта интерпретатором файл по
тому же пути может быть подменён (гонка, вариант TOCTOU). Поэтому ядро
просто не применяет setuid к файлам с шебангом. Механика двухшагового
исполнения скриптов подробно разобрана в разделе 6.2 на исходном коде bash.
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="5" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# setgid: процесс получает GID группы файла вместо первичной группы запустившего

<div>

Бит **setgid** (`02000`, SGID) в выводе `ls` занимает позицию `x` **второго**
триплета и выполняет три функции:
</div>

<div class="grid grid-cols-[1fr_1.15fr] gap-4 mt-2 items-start">
<div>

1. на исполняемом файле – процесс получает **эффективный GID группы
   владельцев** файла (аналогично setuid);
2. на каталоге – новые файлы наследуют **группу каталога**,
   а не первичную группу создателя;
3. на неисполняемом файле – включает принудительную блокировку
   (mandatory locking; исторический режим).

</div>
<div>

<TerminalCapture src="captures/04-setgid.txt" section="2" title="bob@srv · setgid на исполняемом файле" fontSize="0.5rem">
  <TCallout :line="4" :col="7" :span="1" :n="1" />
  <TCallout :line="4" :col="18" :span="5" :n="1" />
  <TCallout :line="7" :col="38" :span="12" :n="2" />
  <TCallout :line="10" :col="38" :span="12" :n="2" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> файл передан группе <code>carol</code>,
бит установлен: <code>-rwxr-sr-x</code>&ensp;</div>
<div><span class="co-ball">2</span> у процесса <code>bob</code> эффективный
GID – <code>carol</code>, от какого бы пользователя ни шёл запуск</div>
</div>
</div>

</div>
</div>

<SrcRef>
См. <code>demos/04-setgid.sh</code> · <code>src/groupinfo.c</code>.
</SrcRef>

<Refs ids="rh-suid kerrisk-tlpi" />

<!--
Симметричный setuid механизм для групп. Программа groupinfo печатает
getgid/getegid. Функция 3 – принудительная блокировка файлов (setgid без
группового x) – историческая, упоминаем для полноты по Керриску, р. 51.4.
Главная практическая функция сегодня – вторая: наследование группы каталога,
следующий слайд.
-->

---

# Демо 04: пример setgid на каталоге – общие файлы проекта

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/04-setgid.txt" section="3" title="bob@srv · наследование группы каталога" fontSize="0.55rem">
  <TCallout :line="5" :col="7" :span="1" :n="1" />
  <TCallout :line="5" :col="18" :span="5" :n="1" />
  <TCallout :line="11" :col="20" :span="5" :n="2" />
  <TCallout :line="12" :col="20" :span="5" :n="3" />
</TerminalCapture>

</div>
<div>

<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> каталог <code>shared</code>: группа <code>carol</code>, режим <code>2775</code> (<code>drwxrwsr-x</code>)</div>
<div><span class="co-ball">2</span> файл, созданный <code>bob</code>, получает группу <b>каталога</b> – <code>carol</code>, а не первичную группу создателя</div>
<div><span class="co-ball">3</span> файл от <code>carol</code> – та же группа</div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10">
<b>Вывод:</b> setgid-каталог + групповое право записи – классический
способ организовать общий каталог проекта: все созданные файлы
принадлежат группе команды и доступны её участникам по второму триплету.
</div>

</div>
</div>

<SrcRef>
См. <code>demos/04-setgid.sh</code>.
</SrcRef>

<Refs ids="rh-suid nemeth" />

<!--
Польза setgid-каталога: без него каждый файл получает первичную группу
создателя, и коллеги по проекту не попадают во второй триплет. С setgid
группа наследуется от каталога – права группы работают предсказуемо для
всей команды. Ограничение подхода – одна группа на каталог; более гибкое
решение дадут ACL-списки по умолчанию (раздел 6.4).
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="6" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# sticky-бит: защита от удаления чужих файлов в общем каталоге

<div>

Бит **sticky** (`01000`, символ `t` в третьем триплете) на каталоге
интерпретируется как флаг запрещения удаления: непривилегированный пользователь
может удалять и переименовывать только **свои**
файлы – даже имея право `w` на каталог.
</div>

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/05-sticky.txt" section="2" title="bob@srv · каталог без sticky" fontSize="0.5rem">
  <TCallout :line="8" :col="15" :span="5" :n="1" />
  <TCallout :line="11" :col="1" :span="31" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/05-sticky.txt" section="3" title="bob@srv · /tmp со sticky (drwxrwxrwt)" fontSize="0.5rem" padBottom="0.4em">
  <TCallout :line="4" :col="14" :span="5" :n="3" />
  <TCallout :line="6" :col="1" :span="59" :n="4" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1">
<div><span class="co-ball">1</span><span class="co-ball">2</span> в собственном каталоге <code>bob</code> удаляет файл <code>alice</code> свободно</div>
<div><span class="co-ball">3</span><span class="co-ball">4</span> в <code>/tmp</code> (<code>drwxrwxrwt</code>) файл <code>alice</code> удалить нельзя: <code>Operation not permitted</code></div>
</div>
</div>

</div>
</div>

<v-click>

<HistoryNote class="mt-2 text-xs">
В ранних реализациях UNIX данный бит служил как средство ускорения запуска часто применяемых программ:
при установке на исполняемый файл во время первого запуска его копия сохранялась в области подкачки -
закреплялась в ней и загружалась быстрее при последующих выполнениях. Такое поведение дало название данному биту (<i>sticky</i> - липкий).
Для файлов современный Linux его игнорирует; осталась только семантика защиты от удаления на каталогах.
</HistoryNote>

</v-click>

<SrcRef>
См. <code>demos/05-sticky.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi rh-suid" />

<!--
Мотивация: общий каталог /tmp с правами записи для всех. Без sticky право w
на каталог позволяет удалить любой файл (операция над каталогом, раздел 2.2).
Sticky добавляет условие: удаление и переименование – только владельцу файла,
владельцу каталога или root. Слева контрольный случай: в каталоге без sticky
bob удаляет файл alice. Справа: /tmp – rm отвечает Operation not permitted.
Историческая справка о названии – в рамке.
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="7" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# umask: маска всегда отключаемых прав

<div>

Права нового файла задаёт аргумент `mode` вызова `open()`/`mkdir()`,
**ослабленный** маской процесса: `mode & ~umask`. Маска наследуется
от родительской оболочки и управляется утилитой <Man p="umask(2)" />.
</div>

<div class="grid grid-cols-[1.1fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/06-umask.txt" section="1" title="bob@srv · umask 022 и 077" fontSize="0.5rem">
  <TCallout :line="2" :col="1" :span="4" :n="1" />
  <TCallout :line="8" :col="1" :span="10" :n="2" />
  <TCallout :line="19" :col="1" :span="10" :n="3" />
</TerminalCapture>

</div>
<div>

<div class="t-table text-xs">

| Вызов | Аргумент mode | Итог при umask 022 |
|---|---|---|
| `open()` | `0666` | `0644` – `rw-r--r--` |
| `mkdir()` | `0777` | `0755` – `rwxr-xr-x` |

</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1">
<div><span class="co-ball">1</span> маска <code>022</code>: группе и остальным всегда снимается право записи</div>
<div><span class="co-ball">2</span> файл создан с <code>0644</code> = <code>0666 &amp; ~022</code></div>
<div><span class="co-ball">3</span> при <code>umask 077</code> новый файл – <code>0600</code>: доступ только владельцу</div>
</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Маска <b>только снимает</b> биты – добавить права она не может. Значение
зависит от конфигурации: login-сеансы Ubuntu с «личными» группами получают
<code>002</code> (<code>pam_umask</code>); на демонстрационном сервере для <code>bob</code>
задано классическое <code>022</code> (строка <code>umask 022</code> в <code>~/.profile</code>).
</div>

</div>
</div>

<SrcRef>
См. <code>demos/06-umask.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi man-chmod" />

<!--
umask – атрибут процесса: какие биты прав всегда отключать при создании
файлов и каталогов. Стандартные mode: 0666 для open, 0777 для mkdir;
итоговые права – поразрядное И с инверсией маски. Подчеркнуть
направленность: маска запрещающая. Область применимости значения по
умолчанию: 022 – классика (так настроен bob на нашем сервере – строкой в ~/.profile,
чтобы примеры читались привычно), 002 – login-сеансы Ubuntu (pam_umask),
где у каждого пользователя личная группа; без этой строки все права группы в
примерах лекции были бы на бит записи шире. В разделе 6.4 увидим, что при
наличии ACL-списка по умолчанию umask при создании не используется.
-->

---
layout: section
---

# 2. Классическая модель Unix

<SectionTOC prefix="2" :current="8" :items="[
  'Субъекты и объекты',
  'Права файлов и каталогов',
  'Алгоритм проверки прав',
  'Бит setuid',
  'Бит setgid',
  'sticky-бит',
  'Маска umask',
  'Реализация в ядре',
]" />

---

# Матрица доступа: права для каждой пары «объект–субъект»

<div>

Возможной реализацией хранения атрибутов доступа является создание единой
таблицы, задающей права доступа к каждому объекту (по строкам) для каждого
субъекта (по столбцам) – как показано в примере ниже.
</div>

<div class="t-table mt-5 text-sm">

| Объект доступа | user1 | user2 | user3 | … |
|---|:---:|:---:|:---:|:---:|
| `file.txt` | `rwx` | `r--` | `r-x` | … |
| `docs/` | `r-x` | `rwx` | `r--` | … |
| `script.sh` | `rwx` | `r-x` | `r-x` | … |
| `data/` | `rw-` | `r--` | `rw-` | … |
| … | … | … | … | … |

</div>

<div class="mt-5 p-3 border-l-4 border-sky-500 bg-sky-500/10">
Каждая ячейка задаёт права одного субъекта на один объект. Такая таблица –
прямое представление <b>матрицы доступа</b>; следующий слайд показывает,
почему Unix не хранит её как единую структуру.
</div>

<Refs ids="lampson-protection dac-wiki" />

<!--
Матрица доступа – абстрактная модель: строки соответствуют объектам, столбцы –
субъектам, ячейки содержат допустимые операции. Пример дословно воспроизводит
таблицу из раздела 1.7.1 конспекта. Важно отделить модель от конкретной
реализации: существование матрицы как понятия не требует хранить один общий
файл с полной таблицей. Этот переход раскрывает следующий слайд.
-->

---

# Принцип хранения и представления атрибутов доступа

<div>

Подход на основе матрицы доступа сопряжён с целым рядом ограничений и
недостатков, в частности:
</div>

<div class="grid grid-cols-[1.35fr_1fr] gap-4 mt-2 items-start">
<div>

1. **Масштаб и стоимость поиска.** Количество файлов в типичной ОС  – сотни 
   тысяч и миллионы (см. счётчик inode справа); каждая проверка прав требовала 
   бы выполнять поиск по таблице.
2. **Единая точка отказа.** Повреждение одного файла-таблицы уничтожает
   важнейшие метаданные всей файловой системы.
3. **Монтирование.** Иерархия Linux собирается из нескольких файловых
   систем, точки монтирования меняются – абсолютный путь не может служить
   идентификатором файла в таблице.


</div>
<div>

<TerminalCapture src="captures/07-inodes.txt" title="сервер · счётчик inode корневой FS" fontSize="0.52rem" />

<v-click>

<HistoryNote class="mt-3 text-xs">
Контрпример существует: NTFS хранит метаданные в единой Master File Table
(<code>$MFT</code>). Однако Windows не строит единой иерархии – экземпляры
NTFS монтируются отдельными томами, и модель доступа там иная.
</HistoryNote>

</v-click>

</div>
</div>

<div class="mt-2 p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>Решение</b>: хранить атрибуты доступа <b>рядом с каждым файлом</b> – в структуре
метаданных <b>inode</b>, вместе с размером, временными метками, счётчиком
ссылок и прочими атрибутами.
</div>

<Refs ids="kerrisk-tlpi nemeth" />

<!--
Мысленный эксперимент с таблицей «объекты × субъекты» и три возражения:
стоимость поиска при сотнях тысяч и миллионах inode (на только что установленном
учебном сервере занято около 150 тысяч из 1,3 млн), единая точка отказа, и невозможность адресовать файл
путём при переменных точках монтирования. Историческая рамка: NTFS с её
MFT – реальная система с табличным хранением, но без единой иерархии
монтирования. Вывод: метаданные хранятся пофайлово в inode.
-->

---

# inode: 32-битные UID/GID и 16-битный режим доступа

<div class="text-sm">

VFS скрывает различия файловых систем; её `inode` хранит владельцев, режим
доступа, ссылки на ACL и дополнительные атрибуты (<Man p="inode(7)" />).
</div>

<div class="grid grid-cols-[1.05fr_1fr] gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/uidgid-kuid-kgid.h" title="include/linux/uidgid_types.h" tag="обёртки UID/GID" fontSize="0.42rem">
  <TCallout :line="2" :col="2" :rows="2" :span="17" :n="2" />
  <TCallout :line="6" :col="2" :rows="2" :span="17" :n="2" />
</CodeSnippet>

<CodeSnippet src="snippets/types-uid-gid.h" title="include/linux/types.h" tag="базовые типы" fontSize="0.42rem" class="mt-1">
  <TCallout :line="1" :col="1" :span="40" :n="1" />
  <TCallout :line="3" :col="1" :span="38" :rows="2" :n="2" />
</CodeSnippet>

<CodeSnippet src="snippets/posix-uid-gid.h" title="include/uapi/asm-generic/posix_types.h" tag="32 бита" fontSize="0.42rem" class="mt-1">
  <TCallout :line="2" :col="1" :span="41" :rows="2" :n="2" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Цепочка типов: <code>kuid_t → uid_t → __kernel_uid32_t → unsigned int</code>;<br/>
<code>kgid_t → gid_t → __kernel_gid32_t → unsigned int</code>.
</div>

</div>
<div>

<CodeSnippet src="snippets/fs-inode.h" title="include/linux/fs.h" tag="Linux v7.3" fontSize="0.46rem">
  <TCallout :line="2" :col="9" :span="32" :n="1" />
  <TCallout :line="9" :col="9" :span="30" :rows="2" :n="2" />
  <TCallout :line="6" :col="33" :span="15" :rows="2" :n="3" />
  <TCallout :line="4" :col="33" :span="8" :n="4" />
</CodeSnippet>

<div class="text-xs mt-2 space-y-1.5">
<div><span class="co-ball">1</span> <code>i_mode</code> – <code>umode_t</code>, то есть <code>unsigned short</code>: тип файла, специальные биты и триплеты прав</div>
<div><span class="co-ball">2</span> <code>kuid_t</code> и <code>kgid_t</code> – структуры-обёртки; вложенные <code>uid_t</code>/<code>gid_t</code> в итоге сводятся к 32-битному <code>unsigned int</code></div>
<div><span class="co-ball">3</span> указатели на ACL-списки (раздел 6)</div>
<div><span class="co-ball">4</span> <code>i_flags</code> – дополнительные атрибуты файла (раздел 4)</div>
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/fs.h#L762">fs.h#L762</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/uidgid_types.h#L7">uidgid_types.h#L7</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/types.h#L23">types.h#L23</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/uapi/asm-generic/posix_types.h#L48">posix_types.h#L48</a>.
</div>

<Refs ids="linux-kernel kerrisk-tlpi" />

<!--
VFS унифицирует работу с файловыми системами; inode – центральная структура
метаданных. Проследить определения слева сверху вниз: kuid_t содержит uid_t,
который является псевдонимом __kernel_uid32_t, а тот – unsigned int; аналогично
устроен kgid_t. Поэтому обёртка занимает 32 бита, но не позволяет случайно
смешать UID и GID как значения несовместимых типов. Поле i_mode имеет тип
umode_t, то есть unsigned short. Указатели на ACL и i_flags связывают базовую
структуру с механизмами разделов 6 и 4.
-->

---

# i_mode: шестнадцать битов на тип и права

<div class="grid grid-cols-[1.35fr_1fr] gap-4 mt-1 items-start">
<div>

<CodeSnippet src="snippets/stat-mode.h" title="include/uapi/linux/stat.h" tag="Linux v7.3" fontSize="0.43rem" highlight="13-19">
  <TCallout :line="1" :col="9" :span="16" :n="7" />
  <TCallout :line="9" :col="9" :span="16" :n="4" />
  <TCallout :line="10" :col="9" :span="16" :n="5" />
  <TCallout :line="11" :col="9" :span="16" :n="6" />
  <TCallout :line="21" :col="9" :span="13" :n="1" />
  <TCallout :line="26" :col="9" :span="13" :n="2" />
  <TCallout :line="31" :col="9" :span="13" :n="3" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/include/uapi/linux/stat.h#L9">include/uapi/linux/stat.h#L9–42</a>.
</div>

</div>
<div class="text-xs">
<div class="space-y-1.5">
<div><span class="co-ball">1</span> <b>Триплет владельца</b>: <code>S_IRWXU</code> объединяет <code>S_IRUSR</code>, <code>S_IWUSR</code>, <code>S_IXUSR</code></div>
<div><span class="co-ball">2</span> <b>Триплет группы владельцев</b>: <code>S_IRWXG</code> и биты <code>S_I{R,W,X}GRP</code></div>
<div><span class="co-ball">3</span> <b>Триплет остальных пользователей</b>: <code>S_IRWXO</code> и биты <code>S_I{R,W,X}OTH</code></div>
<div><span class="co-ball">4</span> <code>S_ISUID</code> – <b>setuid-бит</b> (<code>04000</code>)</div>
<div><span class="co-ball">5</span> <code>S_ISGID</code> – <b>setgid-бит</b> (<code>02000</code>)</div>
<div><span class="co-ball">6</span> <code>S_ISVTX</code> – <b>sticky-бит</b> (<code>01000</code>); имя отражает историческое «saved text»</div>
<div><span class="co-ball">7</span> <code>S_IFMT</code> – маска <b>типа файла</b>: обычный файл, каталог, ссылка, устройство, сокет или канал</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Макросы <code>S_ISLNK(m)</code>, <code>S_ISREG(m)</code>,
<code>S_ISDIR(m)</code> и остальные выделяют тип выражением
<code>m &amp; S_IFMT</code>, а затем сравнивают его с <code>S_IF*</code>.
Например, <code>S_ISLNK(0120777)</code> истинно.
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10">
Восьмеричная запись читается прямо из определений:
<code>04755</code> = setuid + <code>rwxr-xr-x</code> (<Man p="chmod(1)" />,
<Man p="inode(7)" />).
</div>

</div>
</div>

<Refs ids="linux-kernel" />

<!--
Семь выносок соответствуют разделу 1.7.2 конспекта: триплеты владельца,
группы и остальных; setuid, setgid и sticky; маска типа файла. Теперь в
листинге показаны не только объединяющие константы S_IRWXU/G/O, но и все
девять отдельных битов. Макросы S_IS* раскрывают смысл маски S_IFMT: сначала
из режима извлекаются биты типа, затем результат сравнивается с S_IFLNK,
S_IFREG и другими константами. Пример 04755 связывает определения с chmod.
-->

---

# generic_permission: сначала проверяются триплеты, затем привилегии

<div>

Для файловых систем без собственной функции проверки ядро вызывает общую
`generic_permission()`:
</div>

<div class="grid grid-cols-[1.3fr_1fr] gap-4 -mt-2 items-start">
<div>

<CodeSnippet src="snippets/namei-generic_permission.c" title="fs/namei.c" tag="Linux v7.3" fontSize="0.5rem" collapse="24-43" maxHeight="310px">
  <TCallout :line="9" :col="15" :span="40" :n="1" />
  <TCallout :line="17" :col="54" :span="19" :n="2" />
  <TCallout :line="20" :col="46" :span="16" :n="2" />
  <TCallout :line="31" :col="46" :span="19" :n="2" />
  <TCallout :line="40" :col="46" :span="16" :n="2" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L521">fs/namei.c#L521–564</a>.
</div>

</div>
<div class="text-xs">

<div class="space-y-1.5">
<div><span class="co-ball">1</span> сначала выполняется проверка прав доступа по триплетам и ACL – вынесена в <code>acl_permission_check</code></div>
<div><span class="co-ball">2</span> при отказе (<code>-EACCES</code>, триплеты не дают прав) выполняется проверка привилегий: capability <code>CAP_DAC_OVERRIDE</code> («игнорировать DAC») или <code>CAP_DAC_READ_SEARCH</code> («читать и искать всюду»), <Man p="capabilities(7)" /></div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Порядок проверок обусловлен соображениями эффективности: 
извлечение дополнительных атрибутов и метаданных, вычисление capabilities 
являются дорогостоящими операциями, к тому же ненужными, если запрашиваемые
права доступа выдаются триплетами.
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10">
Правило «root имеет полный доступ» в ядре выражен гранулярно: проверяется 
не UID 0, а наличие конкретных capabilities у процесса.
</div>

</div>
</div>

<Refs ids="linux-kernel man-capabilities" />


<!--
generic_permission – общая проверка POSIX-подобной FS. Две идеи. Первая:
триплеты проверяются первыми, привилегии – только при отказе (оптимизация).
Вторая: «привилегированность» в ядре гранулярна – это capabilities
CAP_DAC_OVERRIDE и CAP_DAC_READ_SEARCH, а не сравнение euid с нулём;
подробно о capabilities – в разделе 7.
-->

---

# acl_permission_check: владелец → группа → остальные

<div class="grid grid-cols-[1.3fr_1fr] gap-4 mt-1 items-start">
<div>

<CodeSnippet src="snippets/namei-acl_permission_check.c" title="fs/namei.c" tag="Linux v7.3" fontSize="0.42rem" collapse="6-21,28,36-43,46-51" maxHeight="340px" calloutId="acl-permission-check">
  <TCallout :line="22" :col="13" :span="28" :n="1" />
  <TCallout :line="30" :col="9" :rows="2" :span="52" :n="2" />
  <TCallout :line="33" :col="17" :span="11" :n="3" />
  <TCallout :line="52" :col="13" :span="27" :n="4" />
  <TCallout :line="55" :col="25" :span="11" :n="5" />
  <TCallout :line="59" :col="9" :span="36" :n="6" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L438">fs/namei.c#L438</a>.
</div>

</div>
<div class="text-xs">

<div class="space-y-1.5">
<div><CodeCallout target="acl-permission-check" :line="22" :n="1" /> быстрая проверка: если запрошенные биты установлены во <b>всех</b> триплетах, а ACL не установлены, владельца и группу можно не выяснять</div>
<div><CodeCallout target="acl-permission-check" :line="29" :n="2" /> проверка владельца – сравнение с <code>current_fsuid()</code>: в проверках файловых прав используется <b>FSUID</b> процесса (в обычных процессах равен эффективному UID)</div>
<div><CodeCallout target="acl-permission-check" :line="31" :n="3" /> владелец совпал: первый триплет сдвигается на место младших битов, прочие правила <b>не рассматриваются</b></div>
<div><CodeCallout target="acl-permission-check" :line="52" :n="4" /> если права группы отличаются от прав остальных – ищем группу файла в списке групп процесса, иначе можно использовать третий триплет, что позволяет <b>избежать проверки групп</b></div>
<div><CodeCallout target="acl-permission-check" :line="55" :n="5" /> группа найдена: второй триплет перезаписывает третий</div>
<div><CodeCallout target="acl-permission-check" :line="59" :n="6" /> финальное сравнение по третьему (или перезаписавшему его второму) триплету</div>
</div>

<div class="mt-2 opacity-80">
Фрагмент на строках 474–479 – вызов <code>check_acl</code> для проверки ACL-правил (раздел 6).
</div>

</div>
</div>

<Refs ids="linux-kernel kerrisk-tlpi" />


<!--
Сердце проверки. Алгоритм раздела 2.3 читается прямо из битовых операций:
быстрый путь (все триплеты дают права), затем владелец (mode >>= 6 – сдвиг
первого триплета), затем группа (mode >>= 3), затем остальные. Проверка
владельца завершает алгоритм независимо от результата – парадокс «владелец
с меньшими правами» виден в коде. FSUID – четвёртый идентификатор процесса
из лекции 2 (раздел 2.4): исторический атрибут для файловых серверов, в
обычных процессах синхронизирован с euid. Вызовы check_acl для ACL-правил
свёрнуты – вернёмся в разделе 6.
-->

---

# Демо 01: подходящая категория не заменяется следующей

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/01-file-perms.txt" section="3" title="bob · владелец, alice · группа users, carol · остальные" fontSize="0.36rem">
  <TCallout :line="6" :col="1" :span="37" :n="1" />
  <TCallout :line="9" :col="1" :span="15" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/01-file-perms.txt" section="4" title="Режим 0404: группа получает --- при r для остальных" fontSize="0.37rem">
  <TCallout :line="6" :col="1" :span="52" :n="3" />
  <TCallout :line="9" :col="1" :span="15" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> владелец использует только первый триплет: членство в <code>users</code> не помогает</div>
<div><span class="co-ball">2</span> член группы и прочий пользователь читают файл через свои триплеты</div>
<div><span class="co-ball">3</span> для члена группы пустой второй триплет решает исход: третий не рассматривается</div>
<div><span class="co-ball">4</span> пользователь вне группы относится к остальным и получает <code>r</code></div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Права категорий <b>не объединяются</b>: отказ подходящей категории не вызывает
переход к триплету с большими правами. Владелец при этом сохраняет право изменить
режим файла через <code>chmod</code>.
</div>

<SrcRef>См. <code>demos/01-file-perms.sh</code>.</SrcRef>
<Refs ids="linux-kernel kerrisk-tlpi" />

<!--
Файл без POSIX ACL, поэтому видна именно классическая проверка. При режиме 044
bob является владельцем и членом users, но совпадение FSUID с владельцем сразу
выбирает первый пустой триплет. Alice использует групповой r, Carol – r для
остальных. При режиме 404 Alice уже не может перейти к третьему триплету:
членство в группе файла выбирает второй. Bob может читать через первый триплет,
а Carol по-прежнему через третий. Отсутствие r не лишает владельца возможности
выполнить chmod: это операция над метаданными, где проверяется владение, а не
чтение содержимого. Демонстрация продолжает demo 01 и относится к разделу 2.3.
-->

---

# inode_permission(): общий вход проверки доступа VFS

<div class="text-xs mt-1">
<b>Наиболее часто используемая из функций этой цепочки VFS.</b> Она проверяет
<code>MAY_READ</code>, <code>MAY_WRITE</code> и <code>MAY_EXEC</code> для inode обычных файлов,
каталогов и других объектов при открытии, разрешении пути, создании, удалении,
связывании, переименовании и изменении атрибутов.<br>
<code>MAY_READ</code>, <code>MAY_WRITE</code> и <code>MAY_EXEC</code> обозначают биты запрошенного
доступа <code>r</code>, <code>w</code> и <code>x</code>, соответственно.
</div>

<BlockFlow size="0.48rem" class="mt-2" :blocks="[
  { head: 'may_open() · may_create_dentry()', mono: true, sub: 'may_delete_dentry() · may_lookup() · …', flex: 1.3 },
  { head: 'inode_permission()', mono: true, fill: 'accent', sub: 'idmap, inode, mask', flex: 1.05 },
  { head: 'do_inode_permission()', mono: true, sub: 'выбор реализации DAC', flex: 1.45 },
  { head: 'generic_permission()', mono: true, fill: 'dark', sub: 'если нет i_op->permission', flex: 1.2 },
  { head: 'acl_permission_check()', mono: true, sub: 'триплеты / POSIX ACL', flex: 1.25 },
]" />

<div class="grid grid-cols-[1fr_1.12fr] gap-3 mt-2 items-start">
<div>

<CodeSnippet src="snippets/namei-inode-permission.c" title="fs/namei.c · inode_permission()" tag="Linux v7.3" fontSize="0.33rem" collapse="6-9,18-25" maxHeight="250px">
  <TCallout :line="10" :col="9" :span="23" :n="1" />
  <TCallout :line="14" :col="17" :rows="2" :span="34" :n="2" />
  <TCallout :line="26" :col="9" :span="49" :n="3" />
  <TCallout :line="30" :col="9" :rows="5" :span="49" :n="4" />
</CodeSnippet>

</div>
<div>

<CodeSnippet src="snippets/namei-do-inode-permission.c" title="fs/namei.c · do_inode_permission()" tag="Linux v7.3" fontSize="0.3rem">
  <TCallout :line="5" :col="17" :rows="2" :span="59" :n="5" />
  <TCallout :line="9" :col="17" :rows="3" :span="33" :n="6" />
  <TCallout :line="13" :col="9" :span="46" :n="7" />
</CodeSnippet>

<div class="text-[0.55rem] leading-snug mt-1 space-y-0.5">
<div><span class="co-ball">1</span> при записи (<code>MAY_WRITE</code>) ядро отдельно проверяет дополнительные атрибуты</div>
<div><span class="co-ball">2</span> так проверяется атрибут <code>i</code> (immutable): <code>IS_IMMUTABLE(inode)</code> приводит к <code>−EPERM</code> до DAC/ACL и capabilities</div>
<div><span class="co-ball">3</span> после проверок read-only FS, immutable и отображения UID/GID вызывается диспетчер DAC</div>
<div><span class="co-ball">4</span> затем выполняются проверки device cgroup и LSM</div>
<div><span class="co-ball">5</span> если FS определила <code>inode_operations.permission</code>, вызывается её реализация</div>
<div><span class="co-ball">6</span> иначе флаг <code>IOP_FASTPERM</code> запоминает отсутствие специального метода на время жизни inode</div>
<div><span class="co-ball">7</span> без специального метода вызывается <code>generic_permission()</code>: триплеты, POSIX ACL, затем capabilities</div>
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-0">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L578">fs/namei.c#L578–591</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L628">#L628–662</a>.
</div>

<Refs ids="linux-kernel" />

<!--
Проверка утверждения о частоте выполнена по дереву Git тега v7.3:
inode_permission используется чаще, чем generic_permission, а acl_permission_check
остаётся внутренним helper в fs/namei.c. Поэтому на слайде утверждение ограничено функциями рассматриваемой цепочки; это не статистика всех
возможных механизмов авторизации ядра. Вызовы inode_permission охватывают открытие
и исполнение, поиск компонентов пути, создание и удаление, ссылки, переименование,
xattr и другие операции над объектами с inode. Выноски 1–2 показывают проверку
immutable: при MAY_WRITE макрос IS_IMMUTABLE возвращает −EPERM до DAC/ACL.
do_inode_permission выбирает специальный inode->i_op->permission, если он задан; иначе кеширует IOP_FASTPERM
и вызывает generic_permission. Специальная реализация FS также может сама вызвать
generic_permission как часть своей логики. После DAC inode_permission выполняет
проверки device cgroup и LSM, поэтому generic_permission – не вся проверка доступа.
-->

---
layout: section
---

# 3. Ограничения классической модели

---

# Три задачи, которые триплеты не решают

<div class="grid grid-cols-3 gap-3 mt-3">
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>1. Запретить изменение файла всем – включая root</b><br/><br/>
Снятие права <code>w</code> не действует на суперпользователя: результаты
проверок триплетов для него игнорируются. Средствами модели Unix запрет
для <code>root</code> невыразим.
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>2. Разрешить только дописывание (append-only)</b><br/><br/>
Журналы должны пополняться, но не редактироваться. Право <code>w</code>
неделимо: оно разрешает запись в <b>любое</b> место файла, а также 
усечение файла.
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>3. Запретить удаление, разрешив создание</b><br/><br/>
Создание и удаление файлов требуют одни и те же права – <code>w</code> и <code>x</code> на каталог.
Разделить их (фиксировать набор файлов, разрешая редактирование
содержимого) триплетами нельзя.
</div>
</div>

<v-click>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10">
Решения описанных выше задач не могут быть реализованы в рамках классической модели
триплетов прав, необходим новый механизм – <b>дополнительные атрибуты файлов</b>, раздел 4.
</div>

</v-click>

<Refs ids="tevault kerrisk-tlpi" />

<!--
Первая группа ограничений – три задачи целостности: защита от root,
append-only, запрет удаления при разрешённом создании. Все три упираются в
фундамент модели: root вне проверок, право w неделимо, создание и удаление
неразличимы. Отсылка назад к разделу 2.8: ядро уже показало общий путь проверок;
конкретные проверки IS_IMMUTABLE и IS_APPEND в may_delete_dentry и may_open будут
разобраны в разделах 4.4 и 7.2.
-->

---

# Триплетам не хватает выразительности

<div>

Три категории субъектов – владелец, одна группа, остальные – не описывают
реальные сценарии:
</div>

<div class="mt-3 space-y-2">
<div class="p-2 border-l-4 border-red-500 bg-red-500/10">
<b>i.</b> Пользователю <code>alice</code> – чтение и запись, пользователю
<code>carol</code> – только чтение, прочим – ничего. <i>Второй именованный
пользователь не помещается в схему «владелец + группа + остальные».</i>
</div>
<div class="p-2 border-l-4 border-red-500 bg-red-500/10">
<b>ii.</b> Файлы проекта: команде разработки <code>dev</code> – чтение и
запись, команде тестирования <code>qa</code> – только чтение. <i>Второй
триплет один – две группы с разными правами не выразить; использовать
<code>other</code> для <code>qa</code> означало бы открыть файлы всем.</i>
</div>
<div class="p-2 border-l-4 border-red-500 bg-red-500/10">
<b>iii.</b> Как в ii, но один тестировщик дополнительно получает запись в
<code>project/unittests/</code>. <i>Права отдельного участника поверх
групповых – за пределами модели.</i>
</div>
</div>

<v-click>

<div class="mt-3 p-3 border-l-4 border-sky-500 bg-sky-500/10">
Обходные приёмы (общие группы на каждое сочетание прав, копии файлов)
не масштабируются и размывают ответственность. Штатное решение –
<b>списки контроля доступа POSIX ACL</b>, раздел 6.
</div>

</v-click>

<Refs ids="kerrisk-tlpi" />

<!--
Вторая группа ограничений – выразительность. Три сценария нарастающей
сложности: второй именованный пользователь, вторая группа, точечные права
поверх групповых. Дать аудитории минуту подумать, почему триплетами нельзя
(вопросы в конспекте): для i нужно два «владельца», для ii второй триплет
один, для iii – комбинация обоих. Мост к разделу 6.
-->

---

# Смежные задачи: за границей разграничения доступа

<div class="grid grid-cols-3 gap-3 mt-3">
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>Журналирование данных файла</b><br/><br/>
Журналирование FS защищает целостность при сбоях, но включать его для всех
файлов дорого. Точечное включение для избранных файлов требует
отдельного флага.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>Надёжное удаление</b><br/><br/>
ОС удаляет метаданные, а не содержимое: блоки данных остаются на устройстве
до перезаписи. Гарантированное уничтожение – отдельная задача
(и отдельная история – раздел 4.3).
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>Производительность метаданных</b><br/><br/>
Каждое чтение обновляет <code>atime</code> – лишние записи на устройство;
copy-on-write мешает базам данных. Нужны флаги «не обновлять atime»,
«без COW» для конкретных файлов.
</div>
</div>

<div class="mt-4 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Перечисленные задачи решаются не подсистемой разграничения доступа, однако
реализованы тем же механизмом дополнительных атрибутов (<code>j</code>,
<code>s</code>, <code>A</code>, <code>C</code>) и обязаны согласовываться
с действующими правилами доступа.
</div>

<Refs ids="kerrisk-tlpi tevault" />

<!--
Третья группа – задачи, формально не относящиеся к разграничению доступа:
точечное журналирование, надёжное удаление, оптимизация метаданных. Они
попали в лекцию потому, что реализованы тем же механизмом атрибутов файлов
и согласуются с политикой доступа. Честно разделять: это не «ещё права»,
а свойства хранения.
-->

---

# Расширения классической модели

<div class="t-table text-xs mt-3">

| Задача | Классическая модель | Решение | Раздел |
|---|:---:|---|:---:|
| Запрет изменения файла даже для root | – | атрибут `i` (immutable) | **4** |
| Только дописывание в журнал | – | атрибут `a` (append-only) | **4** |
| Запрет удаления при разрешённом создании | – | атрибуты `a`/`i` на каталоге | **4** |
| Журналирование, atime, COW, надёжное удаление | – | атрибуты `j`, `A`, `C`, `s` | **4** |
| Метаданные подсистем безопасности (метки, подписи) | – | расширенные атрибуты xattr | **5** |
| Права дополнительному пользователю / дополнительной группе | – | ACL: записи `ACL_USER`, `ACL_GROUP` | **6** |
| Умолчания для создаваемых файлов | `umask`, setgid-каталог | ACL по умолчанию | **6** |
| Исполнение с ограниченными привилегиями | setuid/setgid | файловые и процессные capabilities | **7** |

</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10">
Классическая модель остаётся <b>ядром</b> разграничения доступа; механизмы
разделов 4–6 – её расширения, каждое со своей областью применимости
и своими ограничениями.
</div>

<Refs ids="kerrisk-tlpi tevault" />

<!--
Дорожная карта второй половины лекции: каждая строка – задача из предыдущих
слайдов и механизм, который её закрывает. Подчеркнуть центральный тезис
лекции: не «замена» модели, а расширения вокруг неё; у каждого расширения –
своя область применимости и свои ограничения, которые мы будем называть
явно. POSIX ACL тоже хранятся в расширенных атрибутах, поэтому строка xattr
связывает разделы 5 и 6. Последняя строка ведёт к разделу 7: capabilities
разделяют привилегии субъекта, а не добавляют очередной атрибут объекта.
-->

---
layout: section
---

# 4. Дополнительные атрибуты файлов

<SectionTOC prefix="4" :current="1" :items="[
  'Атрибуты и управление ими',
  'Атрибуты i и a на практике',
  'Атрибут s: надёжное удаление',
  'Реализация в ядре',
]" />

---

# Linux file attributes: флаги особых режимов файла

<div>

**Дополнительные атрибуты файла** (Linux file attributes, <Man p="ioctl_iflags(2)" />) – метаданные,
изменяющие поведение файловых операций: возможность изменения и удаления,
журналирование, обновление `atime` и др. Хранятся в поле `i_flags`
структуры `inode` – отдельно от прав доступа.
</div>

<div class="grid grid-cols-2 gap-4 mt-3 items-start">
<div>

<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>Терминологическая ловушка.</b> В литературе сосуществуют:
<ul class="mt-1">
<li>«атрибуты файла» – обычные метаданные (права, временные метки);</li>
<li><b>Linux file attributes</b> (<code>attr</code>) – флаги этого раздела;</li>
<li><b>extended attributes</b> (<code>xattr</code>) – самостоятельный
механизм «ключ–значение» (раздел 5).</li>
</ul>
</div>

</div>
<div>

<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10">
Прочие объекты файловой системы, такие как директории, разделы (тома), специальные файлы, также могут иметь определённые атрибуты.
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Механизм – <b>нестандартное расширение ядра</b>: впервые появился в ext2;
поддерживается ext3/ext4, btrfs, XFS, JFS, ReiserFS, ZFS – набор доступных
атрибутов зависит от файловой системы.
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10">
Типичные применения: защита конфигураций и журналов от изменения
и удаления, управление форматом хранения (сжатие, COW).
</div>

</div>
</div>

<Refs ids="kerrisk-tlpi nemeth fileattr-wiki tevault" />

<!--
Определение и главное предупреждение: три разных понятия с похожими именами.
Linux file attributes – флаги inode (i_flags, мы видели поле в разделе 2.8);
extended attributes – другой механизм, раздел 5. Механизм нестандартный:
вырос из ext2, покрытие и семантика слегка различаются между FS – область
применимости каждого атрибута нужно проверять для своей FS.
-->

---

# Базовый набор атрибутов

<div class="t-table text-xs mt-2">

| Флаг | Атрибут | Константа | Назначение |
|:---:|---|---|---|
| `i` | immutable | `FS_IMMUTABLE_FL` | файл нельзя изменить, переименовать или удалить |
| `a` | append only | `FS_APPEND_FL` | запись – только в конец файла |
| `u` | nounlink | – | нельзя удалить, редактирование разрешено (только ZFS) |
| `s` | secure deletion | `FS_SECRM_FL` | перезапись блоков нулями при удалении (раздел 4.3) |
| `j` | data journaling | `FS_JOURNAL_DATA_FL` | журналирование записей данных файла |
| `A` | no atime update | `FS_NOATIME_FL` | не обновлять время последнего доступа |
| `C` | no copy on write | `FS_NOCOW_FL` | отключить COW (btrfs) |
| `c` | compressed | `FS_COMPR_FL` | прозрачное сжатие (при поддержке FS) |
| `d` | no dump | `FS_NODUMP_FL` | исключить из резервной копии `dump` |
| `S` | sync updates | `FS_SYNC_FL` | синхронная запись (аналог `mount -o sync`) |
| `D` | dirsync | `FS_DIRSYNC_FL` | синхронное обновление каталога |

</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Атрибуты каталога в основном <b>наследуются</b> создаваемыми в нём файлами;
исключения: <code>D</code> наследуют только подкаталоги, <code>i</code>
не наследуется вовсе – он запрещает само создание записей.
</div>

<Refs ids="man-chattr kerrisk-tlpi" />

<!--
Таблица базовых атрибутов. Для курса главные – верхние строки: i, a (и u в
ZFS) – задачи целостности из раздела 3; s – отдельная история в 4.3; j, A,
C – те самые смежные задачи хранения. Наследование: атрибуты каталога
переходят на новые файлы, кроме D (только подкаталоги) и i (immutable
каталог вообще запрещает новые записи).
-->

---

# Управление: lsattr, chattr и ioctl

<div class="grid grid-cols-[1.15fr_1fr] gap-4 mt-2 items-start">
<div>

Чтение и изменение выполняются утилитами пакета `e2fsprogs` (<Man p="lsattr(1)" />, <Man p="chattr(1)" />):

<TerminalCapture title="bob@srv · lsattr и chattr" content="$ lsattr file.conf&#10;--------------e------- file.conf&#10;$ sudo chattr +i file.conf    # установить&#10;$ sudo chattr -i file.conf    # снять&#10;$ sudo chattr =ae journal.log # задать ровно эти" />

Программный интерфейс – <Man p="ioctl(2)" /> с запросами `FS_IOC_GETFLAGS` /
`FS_IOC_SETFLAGS`:

<CodeSnippet title="чтение и запись флагов" tag="псевдокод" :numbers="false" code="int get_flags(int fd, unsigned long *attr) {&#10;    return ioctl(fd, FS_IOC_GETFLAGS, attr);&#10;}&#10;int set_flags(int fd, unsigned long attr) {&#10;    return ioctl(fd, FS_IOC_SETFLAGS, &amp;attr);&#10;}" />

</div>
<div>

**Кто может изменять атрибуты:**

<div class="t-table text-xs mt-2">

| Атрибут | Требование |
|---|---|
| `i`, `a` | привилегированный процесс: capability `CAP_LINUX_IMMUTABLE` |
| остальные | владелец inode или процесс с capability `CAP_FOWNER` |

</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Атрибут <code>e</code> (extents) в выводе <code>lsattr</code> на ext4
установлен у всех файлов – это признак формата хранения, а не защиты;
снять его нельзя.
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Снять <code>i</code>/<code>a</code> может любой процесс с
<code>CAP_LINUX_IMMUTABLE</code> – по умолчанию любой процесс, запущенный от root.
Атрибуты защищают от <b>ошибок и небрежности</b>, а не от компрометации
суперпользователя: это граница применимости механизма. 
Атакующий с правами root иногда сам ставит <code>i</code> на свои файлы –
<MitreAttack t="T1222.002" />.
</div>

</div>
</div>

<Refs ids="man-chattr man-ioctl man-capabilities" />

<!--
Интерфейсы: lsattr/chattr поверх ioctl FS_IOC_GET/SETFLAGS (псевдокод из
конспекта, src/01_attrs.c). Права на изменение: для i и a нужна capability
CAP_LINUX_IMMUTABLE – по умолчанию у root. Отсюда честная оценка силы
механизма: root может сначала снять атрибут, затем изменить файл; значит, i
защищает от случайной порчи и от «ленивого» злоумышленника, но не от
полноценной компрометации root. Деталь про e/extents – чтобы вывод lsattr
в демонстрациях не вызывал вопросов.
Конкретный пример злонамеренного использования: вредоносное ПО Tengu,
потомок Mirai, после установки своего исполняемого файла делает его
неизменяемым командой chattr +i. Тем самым оно затрудняет удаление и
перезапись импланта при очистке заражённого устройства; администратору
сначала приходится снимать атрибут командой chattr -i. Это пример защиты
самим атакующим уже развёрнутого файла, а не отмены атрибута на файле
жертвы. Источник: Nozomi Networks, «Tengu: A Modernized Mirai That Doesn’t
Want to Leave» (https://www.nozominetworks.com/blog/tengu-a-modernized-mirai-that-doesnt-want-to-leave).
-->

---
layout: section
---

# 4. Дополнительные атрибуты файлов

<SectionTOC prefix="4" :current="2" :items="[
  'Атрибуты и управление ими',
  'Атрибуты i и a на практике',
  'Атрибут s: надёжное удаление',
  'Реализация в ядре',
]" />

---

# Демо 07: атрибут i – защита конфигурации от изменений

Защитим файлы `common-*` подсистемы PAM (лекция 3) от изменения:

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/08-chattr-immutable.txt" section="1" title="root@srv · исходное состояние" fontSize="0.5rem">
  <TCallout :line="4" :col="15" :span="1" :n="1" />
  <TCallout :line="12" :col="1" :span="16" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/08-chattr-immutable.txt" section="2" title="root@srv · chattr +i common-*" fontSize="0.45rem" padBottom="0.4em">
  <TCallout :line="4" :col="5" :span="1" :n="3" />
  <TCallout :line="10" :col="1" :rows="6" :span="85" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="mt-1 space-y-1.5 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div><span class="co-ball">1</span> в «чистой» системе установлен лишь формат-атрибут <code>e</code></div>
<div><span class="co-ball">2</span> root свободно дописывает строку в конфигурацию</div>
<div><span class="co-ball">3</span> после <code>chattr +i</code> у файлов появился флаг <code>i</code></div>
<div><span class="co-ball">4</span> теперь запись, удаление и переименование <b>от root</b> завершаются отказом <code>Operation not permitted</code>; чтение и копирование работают</div>
</div>

<SrcRef>
См. <code>demos/08-chattr-immutable.sh</code>.
</SrcRef>

<Refs ids="man-chattr tevault" />

<!--
Задача 1 из раздела 3 решена: после chattr +i файл не изменит даже root.
Причину показывают проверки IS_IMMUTABLE в inode_permission и may_delete_dentry
(разделы 4.4 и 7.1): отказ возникает независимо от идентификаторов процесса. Пример намеренно взят из лекции 3 – PAM-конфиги,
порча которых блокирует вход в систему. Чтение и копирование не
ограничиваются. Сброс атрибута показан в капчере (секция 3) и в
демо-скрипте; права на сброс – CAP_LINUX_IMMUTABLE.
-->

---

# Демо 08: атрибут a – журнал только пополняется

Журнал аутентификации `/var/log/auth.log` должен пополняться службами,
но не редактироваться:

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/09-chattr-append.txt" section="2" title="root@srv · chattr +a и новый вход по ssh" fontSize="0.44rem">
  <TCallout :line="3" :col="6" :span="1" :n="1" />
  <TCallout :line="5" :col="1" :span="16" :n="2" />
  <TCallout :line="10" :col="1" :rows="3" :span="86" :n="3" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/09-chattr-append.txt" section="3" title="root@srv · попытки изменить журнал" fontSize="0.44rem" padBottom="0.4em">
  <TCallout :line="2" :col="1" :rows="6" :span="89" :n="4" />
  <TCallout :line="9" :col="1" :span="36" :n="5" />
</TerminalCapture>

</div>
</div>

<div class="mt-1 space-y-1.5 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div><span class="co-ball">1</span> атрибут <code>a</code> установлен</div>
<div><span class="co-ball">2</span> вход <code>bob</code> по ssh</div>
<div><span class="co-ball">3</span> службы продолжают дописывать журнал – записи о входе и выходе появились</div>
<div><span class="co-ball">4</span> удаление, переименование и усечение от root – <code>Operation not permitted</code></div>
<div><span class="co-ball">5</span> дописывание в конец (<code>&gt;&gt;</code>) разрешено всем, у кого есть право записи, – строка <code>hehehe</code> тоже остаётся в журнале</div>
</div>

<SrcRef>
См. <code>demos/09-chattr-append.sh</code>.
</SrcRef>

<Refs ids="man-chattr tevault" />

<!--
Задача 2 из раздела 3: append-only журнал. Проверки при удалении разобраны
в разделе 4.4, а may_open в разделе 8.2 навязывает O_APPEND и запрещает
O_TRUNC для IS_APPEND-файлов.
Демонстрация: после +a службы (rsyslog, sshd) продолжают работать – им
достаточно дописывания; усечение, удаление, переименование от root
отклоняются. Нюанс с «hehehe»: дописывание не запрещено, атака на
читаемость журнала возможна, но и сама запись остаётся в журнале.
Ротация журналов с +a требует снятия атрибута – оговорить устно.
-->

---

# Демо 09: атрибут a на каталоге фиксирует файлы

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/10-chattr-dir.txt" section="2" title="bob@srv · +a: удалять нельзя, создавать можно" fontSize="0.47rem">
  <TCallout :line="3" :col="6" :span="1" :n="1" />
  <TCallout :line="5" :col="1" :rows="9" :span="50" :n="2" />
  <TCallout :line="15" :col="1" :rows="2" :span="25" :n="3" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/10-chattr-dir.txt" section="3" title="bob@srv · +i: структура фиксируется" fontSize="0.47rem" padBottom="0.4em">
  <TCallout :line="4" :col="5" :span="1" :n="4" />
  <TCallout :line="6" :col="1" :rows="6" :span="67" :n="5" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1">
<div><span class="co-ball">1</span> на каталоге установлен <code>a</code></div>
<div><span class="co-ball">2</span> удаление файлов – отказ для владельцев и для root</div>
<div><span class="co-ball">3</span> создание новых файлов разрешено</div>
<div><span class="co-ball">4</span> атрибут заменён на <code>i</code></div>
<div><span class="co-ball">5</span> запрещено и создание – структура каталога зафиксирована</div>
</div>
</div>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-teal-500 bg-teal-500/10">
<b>Вывод:</b> задача 3 раздела 3 решена: <code>a</code> на каталоге разделяет
неделимое прежде право <code>w</code> – создавать можно, удалять нельзя;
<code>i</code> фиксирует каталог целиком.
</div>

<SrcRef>
См. <code>demos/10-chattr-dir.sh</code>.
</SrcRef>

<Refs ids="man-chattr" />

<!--
Каталожная семантика a и i: append-only каталог разрешает добавление записей
(новые файлы) и запрещает удаление; immutable запрещает любые изменения
списка. Подчеркнуть: содержимое существующих файлов по-прежнему
редактируемо – атрибут стоит на каталоге, а не на файлах. Удаление самого
каталога с атрибутом тоже невозможно (см. полный транскрипт, секция 4).
Деталь вывода: /tmp на установленном сервере – tmpfs, поэтому в строках lsattr нет
формат-атрибута e (он есть только у файлов ext4); атрибуты a и i tmpfs поддерживает,
а «chattr =e» там завершается отказом – в транскрипте атрибут снимается «chattr -i».
-->

---
layout: section
---

# 4. Дополнительные атрибуты файлов

<SectionTOC prefix="4" :current="3" :items="[
  'Атрибуты и управление ими',
  'Атрибуты i и a на практике',
  'Атрибут s: надёжное удаление',
  'Реализация в ядре',
]" />

---

# Атрибут s: проверим заявленное поведение

<div>

По документации `chattr(1)`, атрибут `s` (secure deletion) требует при
удалении файла **перезаписать его блоки нулями**; поддержка заявлена лишь
для ext2. Соберём стенд и проверим:
</div>

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/11-secure-delete.txt" section="1" title="root@srv · ext2 на loop-устройстве" fontSize="0.45rem" lines="1-24">
  <TCallout :line="5" :col="8" :span="33" :n="1" />
  <TCallout :line="18" :col="27" :span="20" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/11-secure-delete.txt" section="2" title="root@srv · где лежит содержимое файла" fontSize="0.45rem" padBottom="0.4em">
  <TCallout :line="3" :col="1" :span="8" :n="3" />
  <TCallout :line="11" :col="11" :rows="3" :span="39" :n="4" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1">
<div><span class="co-ball">1</span> файл-образ превращаем в блочное устройство <code>losetup</code></div>
<div><span class="co-ball">2</span> на устройстве создана файловая система <b>ext2</b></div>
<div><span class="co-ball">3</span> <code>debugfs</code> сообщает блок данных файла: 1037</div>
<div><span class="co-ball">4</span> чтение блока напрямую с устройства показывает содержимое файла</div>
</div>
</div>

</div>
</div>

<SrcRef>
См. <code>demos/11-secure-delete.sh</code>.
</SrcRef>

<Refs ids="man-chattr secure-del-lwn" />

<!--
Методика эксперимента: loop-устройство, ext2 (единственная FS, для которой
secure delete вообще заявлялся), debugfs находит номер блока данных, dd
читает блок в обход файловой системы. Теперь мы можем проверить, что
останется в блоке после удаления файла с атрибутом s. Техника чтения
устройства в обход FS сама по себе поучительна: право на файл – не право
на устройство.
-->

---

# Демо 10: данные не перезаписаны

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/11-secure-delete.txt" section="3" title="root@srv · chattr +s, rm и чтение блока" fontSize="0.52rem">
  <TCallout :line="3" :col="1" :span="1" :n="1" />
  <TCallout :line="4" :col="1" :rows="2" :span="21" :n="2" />
  <TCallout :line="8" :col="11" :rows="3" :span="39" :n="3" />
</TerminalCapture>

</div>
<div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> атрибут <code>s</code> установлен</div>
<div><span class="co-ball">2</span> файл удалён, буферы сброшены <code>sync</code></div>
<div><span class="co-ball">3</span> блок 1037 читается с устройства <b>без изменений</b>: данные не перезаписаны нулями</div>
</div>
</div>

<div class="mt-3 p-3 border-l-4 border-red-500 bg-red-500/10">
Заявленное поведение не реализовано <b>даже для ext2</b>: атрибут
устанавливается, но не действует.
</div>
</div>
</div>

<SrcRef>
См. <code>demos/11-secure-delete.sh</code>.
</SrcRef>

<Refs ids="secure-del-lwn man-chattr" />

<!--
Кульминация: после rm и sync блок данных нетронут. Атрибут s – редкий случай
«документированной, но никогда не реализованной» функции: утилиты умеют его
ставить, man-страница описывает семантику, ядро его игнорирует. История и
причины – следующий слайд. Методический смысл демонстрации: документации
о свойствах безопасности нужно уметь не верить и проверять.
-->

---

# Secure deletion: не реализовано ни в одной стабильной версии

<HistoryNote class="mt-2">
Флаги <code>EXT2_SECRM_FL</code> и <code>EXT2_UNRM_FL</code> появились в
исходном коде ext2 в конце 1990-х, однако логика перезаписи так и не вошла
ни в одну стабильную версию ядра. Существовали внешние патчи и модули
(Bauer и Priyantha; van Hauser; Openwall; Joukov и др.), но основные
дистрибутивы их не применяли; к переходу на ядро 2.6 функция де-факто
признана устаревшей.
</HistoryNote>

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>Практические рекомендации:</b>
<ul class="mt-1">
<li>специализированные инструменты: <Man p="shred(1)" />, <code>wipe</code>,
<code>srm</code> – с оговорками о журналировании и SSD;</li>
<li>полнодисковое шифрование (LUKS): уничтожение ключа обесценивает
остаточные данные;</li>
<li>для носителей с высокими требованиями – физическое уничтожение.</li>
</ul>
</div>

</div>
<div>

<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>Почему от идеи отказались:</b>
<ul class="mt-1">
<li>журналирование и дисковые кеши не позволяют гарантировать момент
и место физической записи;</li>
<li>надёжное стирание магнитных носителей требует многократной перезаписи
(метод Гутмана);</li>
<li>переназначение секторов (remapping) и wear-levelling SSD оставляют
копии данных вне достижимости FS.</li>
</ul>
</div>

</div>
</div>

<Refs ids="secure-del-lwn secure-del-bauer gutmann" />

<!--
История по Corbet (LWN) и статье Bauer/Priyantha: флаги определены, логика
не реализована, патчи существовали вне дерева, к 2.6 тема закрыта. Причины
фундаментальны: между rm и физической записью стоят журнал, кеши,
переназначение секторов и wear-levelling – файловая система не контролирует
устройство. Современный ответ – шифрование всего устройства: гарантированно
уничтожить ключ проще, чем данные. Рекомендации давать с оговоркой о модели
угроз: от кого и какой ценой защищаемся.
-->

---
layout: section
---

# 4. Дополнительные атрибуты файлов

<SectionTOC prefix="4" :current="4" :items="[
  'Атрибуты и управление ими',
  'Атрибуты i и a на практике',
  'Атрибут s: надёжное удаление',
  'Реализация в ядре',
]" />

---

# Флаги атрибутов хранятся в поле `i_flags`

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/fs-fileattr-storage.h" title="include/linux/fs.h · хранение и чтение флагов" tag="Linux v7.3" fontSize="0.4rem">
  <TCallout :line="4" :col="9" :span="32" :n="1" />
  <TCallout :line="8" :col="1" :rows="2" :span="56" :n="2" />
  <TCallout :line="12" :col="1" :rows="2" :span="64" :n="3" />
</CodeSnippet>

<CodeSnippet src="snippets/inode-set-flags.c" title="fs/inode.c · inode_set_flags()" tag="Linux v7.3" fontSize="0.42rem">
  <TCallout :line="5" :col="9" :span="44" :n="4" />
</CodeSnippet>

<CodeSnippet src="snippets/bitops-set-mask-bits.h" title="include/linux/bitops.h · set_mask_bits()" tag="Linux v7.3" fontSize="0.34rem">
  <TCallout :line="6" :col="9" :rows="4" :span="57" :n="5" />
</CodeSnippet>

</div>
<div>

<div class="text-xs mt-2 space-y-1.5">
<div><span class="co-ball">1</span> VFS хранит внутренние флаги inode в битовом поле <code>i_flags</code></div>
<div><span class="co-ball">2</span> <code>S_APPEND</code> и <code>S_IMMUTABLE</code> задаются элементами битового поля</div>
<div><span class="co-ball">3</span> макросы <code>IS_APPEND()</code> и <code>IS_IMMUTABLE()</code> читают эти биты</div>
<div><span class="co-ball">4</span> <code>set_mask_bits()</code> изменяет только биты,
разрешённые маской; остальные флаги inode сохраняются.</div>
<div><span class="co-ball">5</span> цикл <code>try_cmpxchg()</code> повторяет
чтение–изменение–запись при конкурентном обновлении; макрос возвращает прежнее значение</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Пользовательские константы <code>FS_APPEND_FL</code>/<code>FS_IMMUTABLE_FL</code>
и внутренние <code>S_APPEND</code>/<code>S_IMMUTABLE</code> принадлежат разным
интерфейсам. Их преобразование и запись выполняет метод конкретной FS.
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-2">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/fs.h#L762">include/linux/fs.h#L762–765</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/fs.h#L2098">#L2098–2101</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/fs.h#L2146">#L2146–2148</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/inode.c#L2813">fs/inode.c#L2813–2819</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/bitops.h#L364">include/linux/bitops.h#L364–375</a>.
</div>

<Refs ids="linux-kernel man-ioctl" />

<!--
Сначала фиксируем представление: общий inode VFS содержит битовое поле
i_flags. В нём внутренние биты S_APPEND и S_IMMUTABLE не тождественны
пользовательским FS_APPEND_FL и FS_IMMUTABLE_FL, хотя обозначают ту же
семантику. Макросы IS_APPEND и IS_IMMUTABLE только читают состояние.
Общий помощник inode_set_flags атомарно заменяет выбранные маской биты через
set_mask_bits. Сам макрос вычисляет (old & ~mask) | bits и использует
try_cmpxchg: при конкурентном изменении значения цикл повторяется. Возвращаемое
старое значение inode_set_flags не использует. Однако путь от ioctl не пишет
i_flags напрямую: проверки VFS
завершаются вызовом метода fileattr_set конкретной файловой системы, который
преобразует флаги и обновляет как своё хранилище, так и представление VFS.
-->

---

# vfs_fileattr_get(): чтение доп. атрибутов

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/fileattr-vfs-get.c" title="fs/file_attr.c · vfs_fileattr_get()" tag="Linux v7.3" fontSize="0.44rem">
  <TCallout :line="6" :col="9" :span="31" :n="1" />
  <TCallout :line="9" :col="9" :span="48" :n="2" />
  <TCallout :line="13" :col="9" :span="45" :n="3" />
</CodeSnippet>

<CodeSnippet src="snippets/fileattr-kattr.h" title="include/linux/fileattr.h · struct file_kattr" tag="Linux v7.3" fontSize="0.44rem">
  <TCallout :line="2" :col="9" :span="69" :n="4" />
  <TCallout :line="4" :col="9" :rows="5" :span="62" :n="5" />
  <TCallout :line="10" :col="9" :rows="2" :span="22" :n="6" />
</CodeSnippet>

</div>
<div class="text-xs">

<div class="space-y-2">
<div><span class="co-ball">1</span> без метода <code>fileattr_get</code> операция не поддерживается: <code>−ENOIOCTLCMD</code></div>
<div><span class="co-ball">2</span> LSM-хук может запретить чтение атрибутов до обращения к методу файловой системы</div>
<div><span class="co-ball">3</span> метод FS заполняет единый контейнер <code>file_kattr</code></div>
<div><span class="co-ball">4</span> <code>flags</code> – классические флаги <code>FS_*_FL</code> для <code>FS_IOC_GETFLAGS</code>/<code>FS_IOC_SETFLAGS</code></div>
<div><span class="co-ball">5</span> <code>fsx_xflags</code> – флаги XFS; <code>fsx_extsize</code> и <code>fsx_cowextsize</code> – подсказки о размере экстентов; <code>fsx_nextents</code> – их число при чтении; <code>fsx_projid</code> – идентификатор проекта</div>
<div><span class="co-ball">6</span> <code>flags_valid</code> и <code>fsx_valid</code> показывают, какая группа полей инициализирована</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
VFS не читает <code>i_flags</code> напрямую: он запрашивает актуальное
состояние у файловой системы. Этот же вызов выполняется перед изменением
атрибутов, чтобы сохранить поля, не заданные вызывающей стороной.
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-2">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/file_attr.c#L86">fs/file_attr.c#L86–100</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/fileattr.h#L44">include/linux/fileattr.h#L44–55</a>.
</div>

<Refs ids="linux-kernel man-ioctl" />

<!--
Чтение атрибутов обобщено интерфейсом file_kattr: он объединяет классические
флаги ext и расширенные атрибуты XFS. Поле flags содержит FS_*_FL; fsx_xflags
передаёт флаги XFS, fsx_extsize и fsx_cowextsize – подсказки о размере
экстентов, fsx_nextents – число экстентов при чтении, fsx_projid – проектный
идентификатор. Биты flags_valid и fsx_valid выбирают, какая группа полей
действительна; vfs_fileattr_set использует их при слиянии со старым состоянием.
vfs_fileattr_get сначала проверяет
наличие метода FS, затем вызывает security_inode_file_getattr и только после
успеха LSM-хука обращается к inode->i_op->fileattr_get. Возврат ENOIOCTLCMD
позволяет вызывающему коду распознать отсутствие реализации. На следующем
слайде важно проследить повторное использование этого пути: vfs_fileattr_set
получает старое состояние именно через vfs_fileattr_get и дополняет им поля,
которые вызывающая сторона не задала.
-->

---

# vfs_fileattr_set(): изменение доп. атрибутов

<BlockFlow size="0.52rem" :blocks="[
  { head: 'ioctl(fd, FS_IOC_SETFLAGS, …)', mono: true, fill: 'accent', sub: 'chattr', flex: 2.1 },
  { head: 'do_vfs_ioctl()', mono: true, sub: 'выбор запроса', flex: 1.1 },
  { head: 'ioctl_setflags()', mono: true, sub: 'file_kattr', flex: 1.1 },
  { head: 'vfs_fileattr_set()', mono: true, fill: 'dark', sub: 'проверки VFS', flex: 1.1 },
]" />

<div class="grid grid-cols-[1fr_1.05fr] gap-3 mt-2 items-start">
<div>

<CodeSnippet src="snippets/fileattr-vfs-set.c" title="fs/file_attr.c · vfs_fileattr_set()" tag="Linux v7.3" fontSize="0.38rem" collapse="18-27" maxHeight="320px">
  <TCallout :line="11" :col="9" :span="42" :n="1" />
  <TCallout :line="15" :col="9" :span="40" :n="2" />
  <TCallout :line="31" :col="17" :span="46" :n="3" />
  <TCallout :line="34" :col="17" :span="51" :n="4" />
</CodeSnippet>

</div>
<div>

<CodeSnippet src="snippets/fileattr-set-prepare.c" title="fs/file_attr.c · fileattr_set_prepare()" tag="Linux v7.3" fontSize="0.4rem" collapse="15-65" maxHeight="180px">
  <TCallout :line="11" :col="9" :rows="2" :span="69" :n="5" />
</CodeSnippet>

<div class="text-xs mt-2 space-y-1">
<div><span class="co-ball">1</span> любое изменение требует владения inode или <code>CAP_FOWNER</code></div>
<div><span class="co-ball">2</span> VFS читает прежние значения и дополняет незаданные поля</div>
<div><span class="co-ball">3</span> после общих проверок выполняется LSM-хук</div>
<div><span class="co-ball">4</span> запись выполняет метод <code>fileattr_set</code> конкретной FS</div>
<div><span class="co-ball">5</span> изменение <code>i</code>/<code>a</code> дополнительно требует <code>CAP_LINUX_IMMUTABLE</code></div>
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/file_attr.c#L184">fs/file_attr.c#L184–250</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/file_attr.c#L268">#L268–310</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/ioctl.c#L556">fs/ioctl.c#L556–560</a>.
</div>

<Refs ids="linux-kernel man-ioctl man-capabilities" />

<!--
Утилита chattr не изменяет inode напрямую: она вызывает ioctl с запросом
FS_IOC_SETFLAGS. do_vfs_ioctl выбирает ioctl_setflags, где пользовательское
значение преобразуется в file_kattr. vfs_fileattr_set сначала проверяет
владение inode или CAP_FOWNER, затем под блокировкой читает прежнее состояние,
вызывает fileattr_set_prepare и LSM-хук, после чего передаёт запрос методу
fileattr_set файловой системы. Для i и a действует второе, самостоятельное
условие: изменение соответствующего бита требует CAP_LINUX_IMMUTABLE.
Поэтому владение файлом само по себе не позволяет установить или снять эти
атрибуты, а поддержка операции зависит от реализации метода файловой системой.
-->

---

# Атрибуты i и a проверяются внутри VFS

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/namei-inode-permission.c" title="fs/namei.c · inode_permission()" tag="Linux v7.3" fontSize="0.4rem">
  <TCallout :line="10" :col="9" :span="57" :rows="6" :n="1" />
  <TCallout :line="26" :col="9" :span="49" :n="2" />
  <TCallout :line="34" :col="9" :span="46" :n="3" />
</CodeSnippet>

</div>
<div>

<CodeSnippet src="snippets/namei-may-delete-attrs.c" title="fs/namei.c · may_delete_dentry(), фрагмент" tag="Linux v7.3" fontSize="0.43rem">
  <TCallout :line="1" :col="9" :span="59" :n="4" />
  <TCallout :line="4" :col="9" :span="19" :n="5" />
  <TCallout :line="7" :col="9" :span="59" :rows="4" :n="6" />
</CodeSnippet>

<div class="text-xs space-y-1.5 mb-2">
<div><span class="co-ball">1</span> при проверке права на запись (<code>MAY_WRITE</code>) установленный флаг <code>i</code> даёт <code>−EPERM</code> – <b>до</b> проверки DAC/ACL</div>
<div><span class="co-ball">2</span> только после проверки права на запись и доп. атрибута <code>i</code> проверяются триплеты, ACL и capabilities</div>
<div><span class="co-ball">3</span> завершает цепочку LSM-хук <code>security_inode_permission()</code></div>
<div><span class="co-ball">4</span> при удалении сначала проверяется наличие <code>w+x</code> на родительский каталог</div>
<div><span class="co-ball">5</span> атрибут <code>a</code> на каталоге запрещает удаление его записей</div>
<div><span class="co-ball">6</span> атрибуты <code>a</code>/<code>i</code> на самом объекте также дают отказ; sticky-бит проверяется здесь же</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
При открытии <code>may_open()</code> дополнительно запрещает <code>O_TRUNC</code>
для append-only файла и требует <code>O_APPEND</code> при записи (раздел 8.2).
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L628">fs/namei.c#L628–662</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L3697">#L3697–3706</a>.
</div>

<Refs ids="linux-kernel man-chattr man-capabilities" />

<!--
Дополнительные атрибуты участвуют не только в ioctl, но и в проверках обычных
операций. inode_permission до вызова do_inode_permission отклоняет запись в
immutable inode; поэтому ни DAC, ни CAP_DAC_OVERRIDE не обходят этот запрет.
В may_delete_dentry сначала проверяются права на родительский каталог, затем флаг a
каталога и флаги a/i удаляемого объекта. Это объясняет результаты демонстраций
07–09, включая отказ для root без снятия атрибута. При открытии семантика a
реализована отдельно в may_open: разрешено только дописывание с O_APPEND,
усечение запрещено. Полные цепочки unlink и open собраны в заключительном
разделе 8.
-->

---
layout: section
---

# 5. Расширенные атрибуты xattr

<SectionTOC prefix="5" :current="1" :items="[
  'Модель и пространства имён',
  'Реализация в ядре',
]" />

---

# xattr: произвольные метаданные «ключ–значение»

<div>

**Расширенные атрибуты** (extended attributes, xattr) позволяют связать с
файлом произвольные пары «имя–значение», интерпретируемые ядром, модулями
безопасности (LSM) или прикладными программами (<Man p="xattr(7)" />, <Man p="setfattr(1)" />, <Man p="getfattr(1)" />).
</div>

<div class="grid grid-cols-2 gap-4 mt-1 items-start">
<div>

<div class="mb-2">Каждый атрибут состоит из:</div>

- **пространства имён (namespace)**, определяющего политику доступа к атрибуту;
- **названия (name)** с обязательным префиксом пространства имён –
  `user.comment`, `security.selinux`;
- **значения (value)** – произвольного двоичного блока (длиной до нескольких килобайт).

</div>
<div>

<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Стандартные утилиты (<code>ls</code>, <Man p="stat(1)" />) xattr не
показывают; работа с ними выполняется посредством отдельных вызовов
(<code>getxattr</code>/<code>setxattr</code>) и утилит пакета
<code>attr</code>.
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Мотивация та же, что в разделе 3: в девять битов триплетов не вмещаются
ни многоуровневые политики (DAC + RBAC + ABAC + MAC), ни разграничение полномочий root,
ни контекст безопасности объекта. xattr – <b>место хранения</b> этих
данных; семантику им придают другие подсистемы.
</div>

</div>
</div>

<HistoryNote class="text-xs">
Расширенные атрибуты появились в BSD и IRIX в 1990-х; в Linux – в конце
1990-х вместе с поддержкой ACL. Сегодня xattr – транспорт для меток
SELinux/Smack/AppArmor, файловых capabilities и подписей целостности.
</HistoryNote>

<Refs ids="man-xattr kerrisk-tlpi" />

<!--
xattr – механизм-контейнер: сами по себе атрибуты ничего не разрешают и не
запрещают, они хранят данные, которым семантику придают потребители – LSM,
IMA, ядро (ACL, capabilities). Исторический контекст: BSD/IRIX, в Linux
пришли вместе с ACL – и ACL реализованы поверх xattr, что мы увидим в
разделе 6. Значения – двоичные блоки ограниченного размера; на ext4 все
xattr файла обычно должны умещаться в один блок.
-->

---

# Пространства имён с разной политикой доступа

<div class="t-table text-xs mt-2">

| Пространство | Пример | Доступ | Назначение |
|---|---|---|---|
| `user.` | `user.comment` | согласно триплету прав файла; особые правила для sticky-каталогов | пользовательские метаданные |
| `trusted.` | `trusted.md5` | только процессы с `CAP_SYS_ADMIN` | данные системных служб |
| `security.` | `security.selinux`, `security.capability` | модули LSM; чтение – по правилам модуля | метки MAC, файловые capabilities, подписи |
| `system.` | `system.posix_acl_access` | только ядро – через специальные вызовы | ACL и другие структуры ядра |

</div>

<div class="grid grid-cols-2 gap-3 mt-3 text-xs">
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10">
Пространство имён – <b>часть модели доступа</b>: один механизм хранения
обслуживает и пользовательские заметки (<code>user.</code>), и данные,
которые обычному пользователю нельзя ни читать, ни записывать
(<code>trusted.</code>, <code>security.</code>).
</div>
<div class="p-2 border-l-4 border-amber-500 bg-amber-500/10">
Листинг <code>getfattr -d</code> по умолчанию показывает <b>только</b>
<code>user.</code> – даже от root; атрибуты других пространств
запрашиваются явно<br/>(<code>-n имя</code> или <code>-m шаблон</code>).
</div>
</div>

<Refs ids="man-xattr man-setfattr" />

<!--
Таблица пространств имён из xattr(7). Ключевая идея: политика доступа
привязана к префиксу имени. user – обычные права файла; trusted –
CAP_SYS_ADMIN; security – пишут LSM (и root), читают по правилам модуля;
system – вообще не доступно напрямую, только через специализированные
вызовы вроде setfacl. Практическая мелочь из второй рамки объясняет вывод
следующей демонстрации: getfattr -d молчит о trusted/security.
-->

---

# Демо 11: пространства имён на практике

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/12-xattr.txt" section="1" title="bob@srv · setfattr и getfattr" fontSize="0.47rem">
  <TCallout :line="4" :col="1" :span="42" :n="1" />
  <TCallout :line="7" :col="1" :rows="2" :span="40" :n="2" />
  <TCallout :line="14" :col="1" :rows="3" :span="24" :n="3" />
  <TCallout :line="27" :col="1" :span="41" :n="4" />
</TerminalCapture>

</div>
<div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> владелец устанавливает <code>user.mylabel</code> без привилегий</div>
<div><span class="co-ball">2</span> запись в <code>trusted.</code> от обычного пользователя – отказ</div>
<div><span class="co-ball">3</span> <code>getfattr -d</code> даже от root показывает только <code>user.</code>; <code>trusted.</code>/<code>security.</code> – по явному запросу <code>-n</code></div>
<div><span class="co-ball">4</span> удаление атрибута – <code>setfattr -x</code></div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Интерфейс одинаков для всех пространств; различается только то,
<b>кому</b> разрешены операции.
</div>
</div>
</div>

<SrcRef>
См. <code>demos/12-xattr.sh</code>.
</SrcRef>

<Refs ids="man-setfattr man-xattr" />

<!--
Живой показ политик: user ставится владельцем свободно, trusted от
непривилегированного пользователя отклоняется, листинг по умолчанию
показывает только user (даже root должен явно назвать trusted/security),
удаление – setfattr -x. Повторить мысль: механизм один, политика – по
префиксу.
-->

---

# Применение: метки LSM, capabilities, целостность

<div class="grid grid-cols-[1fr_1.2fr] gap-4 mt-2 items-start">
<div>

- **SELinux**: контекст безопасности файла – `security.selinux`
  (например, `system_u:object_r:etc_t:s0`); проверяется ядром при каждом
  обращении по загруженной политике.
- **Целостность**: подсистемы IMA/EVM хранят хеши и подписи файлов
  в `security.ima` и `security.evm`.
- **Файловые capabilities**: `security.capability` наделяет исполняемый
  файл долями привилегий root – замена setuid-root.
- **ACL-списки**: <code>system.posix_acl_access</code>
и <code>system.posix_acl_default</code>.

</div>
<div>

<TerminalCapture src="captures/12-xattr.txt" section="2" title="bob@srv · setcap и security.capability" fontSize="0.55rem" padBottom="0.4em">
  <TCallout :line="2" :col="3" :span="44" :n="1" />
  <TCallout :line="7" :col="1" :span="50" :n="2" />
</TerminalCapture>

<div class="mt-1 space-y-1.5 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div><span class="co-ball">1</span> <code>setcap</code> наделяет файл capability
<code>cap_net_bind_service</code> (привилегированные порты)</div>
<div><span class="co-ball">2</span> «под капотом» это запись атрибута</div>
<code>security.capability</code>
</div>

</div>
</div>

<SrcRef>
См. <code>demos/12-xattr.sh</code>.
</SrcRef>

<Refs ids="man-capabilities selinux-ima man-xattr" />

<!--
Потребители xattr: SELinux (метки контекста – сверяются ядром по политике),
файловые capabilities (здесь только транспорт; полный разбор – в разделе 7),
IMA/EVM (хеши и подписи для контроля
целостности). Демонстрация setcap показывает соответствие: высокоуровневая
команда – это запись security.capability. И мост к разделу 6: ACL тоже
живут в xattr, в пространстве system.
-->

---
layout: section
---

# 5. Расширенные атрибуты xattr

<SectionTOC prefix="5" :current="2" :items="[
  'Модель и пространства имён',
  'Реализация в ядре',
]" />

---

# FS связывает значения xattr с inode

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/xattr-shmem-inode.h" title="include/linux/shmem_fs.h · inode tmpfs" tag="Linux v7.3" fontSize="0.36rem" collapse="2-15,17-22">
  <TCallout :line="16" :col="9" :span="60" :n="1" />
</CodeSnippet>

<div class="grid grid-cols-2 gap-2 items-start">
<div>

<CodeSnippet src="snippets/xattr-representation.h" title="include/linux/xattr.h · simple_xattr" tag="Linux v7.3" fontSize="0.34rem">
  <TCallout :line="1" :col="9" :rows="2" :span="23" :n="2" />
  <TCallout :line="10" :col="9" :rows="3" :span="32" :n="3" />
</CodeSnippet>

</div>
<div>

<CodeSnippet src="snippets/xattr-rhashtable.c" title="fs/xattr.c · simple_xattr_params" tag="Linux v7.3" fontSize="0.34rem" highlight="1-7" />

</div>
</div>

<div class="text-xs mt-1 space-y-1">
<div><span class="co-ball">1</span> tmpfs хранит список <code>xattrs</code> и <code>vfs_inode</code> в <code>shmem_inode_info</code></div>
<div><span class="co-ball">2</span> <code>simple_xattr_cache.ht</code> — <code>rhashtable</code>; кеш tmpfs находится в <code>shmem_sb_info.xa_cache</code></div>
<div><span class="co-ball">3</span> <code>simple_xattr</code> хранит имя, размер, значение и связи с кешем и inode</div>
</div>

</div>
<div>

<CodeSnippet src="snippets/fs-super-block-xattr.h" title="include/linux/fs/super_types.h · super_block" tag="Linux v7.3" fontSize="0.38rem">
  <TCallout :line="3" :col="9" :span="44" :n="5" />
</CodeSnippet>

<CodeSnippet src="snippets/xattr-handler.h" title="include/linux/xattr.h · xattr_handler" tag="Linux v7.3" fontSize="0.36rem">
  <TCallout :line="2" :col="9" :rows="11" :span="69" :n="6" />
  <TCallout :line="17" :col="9" :span="40" :n="7" />
</CodeSnippet>

<div class="text-xs mt-1 space-y-1">
<div><span class="co-ball">5</span> <code>super_block.s_xattr</code> – массив обработчиков FS</div>
<div><span class="co-ball">6</span> обработчик задаёт <code>name</code>/<code>prefix</code> и методы <code>list</code>, <code>get</code>, <code>set</code></div>
<div><span class="co-ball">7</span> <code>xattr_prefix()</code> возвращает <code>prefix</code>, иначе <code>name</code></div>
</div>

</div>
</div>

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/xattr-simple-get.c" title="fs/xattr.c · simple_xattr_get()" tag="Linux v7.3" fontSize="0.34rem">
  <TCallout :line="5" :col="9" :rows="3" :span="63" :n="4" />
</CodeSnippet>

</div>
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<span class="co-ball">4</span> <code>rhashtable_lookup()</code> по ключу <code>(parent, name)</code>
возвращает <code>simple_xattr</code>. Поиск выполняется под RCU; затем функция
возвращает размер значения и при наличии буфера копирует данные.
</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/shmem_fs.h#L34">shmem_fs.h#L34–57, 71, 90–91</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/xattr.h#L41">xattr.h#L41–53, 104–121</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/xattr.c#L1308">fs/xattr.c#L1308–1314</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/xattr.c#L1332">fs/xattr.c#L1332–1355</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/fs/super_types.h#L135">super_types.h#L135, 157</a>.
</div>

<Refs ids="linux-kernel man-xattr" />

<!--
Здесь важно разделить хранение значений и интерфейс доступа. В generic struct
inode нет универсального указателя на все xattr. На примере tmpfs видно, как
файловая система расширяет inode: shmem_inode_info содержит vfs_inode и список
xattrs. В Linux 7.3 generic simple_xattr использует связный список для перечня
атрибутов inode и rhashtable для поиска. Таблица доступна через
simple_xattr_cache.ht; для tmpfs кеш расположен в shmem_sb_info.xa_cache, то есть
относится к суперблоку. Поля parent и name образуют ключ поиска, hash_node связывает
значение с хеш-таблицей, а node — со списком inode. simple_xattr также хранит
полное имя, размер значения и само значение в гибком массиве. В simple_xattr_get
функция rhashtable_lookup возвращает указатель на simple_xattr непосредственно;
операция выполняется под RCU, поэтому прежний rb_entry и rwlock здесь не нужны.
Для дисковых FS представление иное, поэтому этот пример нельзя генерализовать
как формат ext4. Единая часть VFS — массив xattr_handler в super_block.s_xattr,
который в этой версии вынесен в include/linux/fs/super_types.h. Поля name и prefix
задают два способа сопоставления: точное имя либо префикс с непустым суффиксом;
get/set/list реализует FS. xattr_prefix выбирает prefix, если он задан, иначе name.
Следующий слайд показывает, как этот массив используется при разрешении имени.
-->

---

# Обработчик xattr выбирается по префиксу

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/xattr-resolve-name.c" title="fs/xattr.c · xattr_resolve_name()" tag="Linux v7.3" fontSize="0.38rem">
  <TCallout :line="4" :col="9" :span="68" :n="1" />
  <TCallout :line="15" :col="17" :span="48" :n="2" />
  <TCallout :line="22" :col="25" :span="15" :rows="2" :n="3" />
  <TCallout :line="26" :col="9" :span="28" :n="4" />
</CodeSnippet>

<div class="text-xs mt-1 space-y-1">
<div><span class="co-ball">1</span> массив обработчиков задаёт файловая система в <code>super_block.s_xattr</code></div>
<div><span class="co-ball">2</span> префикс имени сопоставляется с <code>xattr_handler</code></div>
<div><span class="co-ball">3</span> обработчику передаётся имя без префикса</div>
<div><span class="co-ball">4</span> неизвестное пространство имён → <code>−EOPNOTSUPP</code></div>
</div>

</div>
<div>

<CodeSnippet src="snippets/xattr-get.c" title="fs/xattr.c · __vfs_getxattr()" tag="Linux v7.3" fontSize="0.38rem">
  <TCallout :line="10" :col="9" :span="43" :n="5" />
  <TCallout :line="13" :col="9" :rows="2" :span="27" :n="6" />
  <TCallout :line="15" :col="9" :span="63" :n="7" />
</CodeSnippet>

<div class="text-xs mt-1 space-y-1">
<div><span class="co-ball">5</span> <code>xattr_resolve_name()</code> возвращает обработчик и заменяет <code>name</code> суффиксом без префикса</div>
<div><span class="co-ball">6</span> отсутствие метода <code>get</code> означает <code>−EOPNOTSUPP</code></div>
<div><span class="co-ball">7</span> выбранный обработчик читает значение в буфер <code>value</code> и возвращает его длину либо код ошибки</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Путь чтения: <code>getxattr() → do_getxattr() → vfs_getxattr() →
__vfs_getxattr()</code>. Обёртка <code>vfs_getxattr()</code> предварительно
выполняет <code>xattr_permission()</code> и LSM-хук.
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/xattr.c#L61">fs/xattr.c#L61–87</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/xattr.c#L432">#L432–448</a>.
</div>

<Refs ids="linux-kernel man-xattr" />

<!--
Вызов getxattr проходит path_getxattrat и do_getxattr; последняя для обычных
атрибутов вызывает vfs_getxattr. Обёртка сначала выполняет xattr_permission и
security_inode_getxattr, затем обращается к __vfs_getxattr. Показанная функция
вызывает xattr_resolve_name, которая использует массив xattr_handler из
super_block.s_xattr, сопоставляет префикс и заменяет name суффиксом без префикса.
Если обработчик не найден или не имеет метода get, возвращается EOPNOTSUPP.
Иначе __vfs_getxattr вызывает handler->get с суффиксом имени, буфером value и
его размером; результат – длина значения либо отрицательный код ошибки.
Отсутствие поддержки IOP_XATTR также приводит к EOPNOTSUPP. Таким образом, VFS
реализует общий порядок проверок, а чтение из физического хранилища выполняет
обработчик конкретной файловой системы.
-->

---

# xattr_permission(): политика определяется пространством имён

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-1 items-start">
<div>

<CodeSnippet src="snippets/xattr-permission.c" title="fs/xattr.c · xattr_permission()" tag="Linux v7.3" fontSize="0.3rem" collapse="13-16,21-23,30-33" maxHeight="355px" calloutId="xattr-permission">
  <TCallout :line="5" :col="9" :span="23" :n="1" />
  <TCallout :line="17" :col="9" :span="71" :rows="3" :n="2" />
  <TCallout :line="24" :col="9" :span="69" :rows="5" :n="3" />
  <TCallout :line="35" :col="9" :span="63" :rows="17" :n="4" />
  <TCallout :line="54" :col="9" :span="44" :n="5" />
</CodeSnippet>

</div>
<div class="text-xs">

<div class="space-y-1.5">
<div><CodeCallout target="xattr-permission" :line="5" :n="1" /> запись запрещена для immutable/append-only inode и при некорректном отображении UID/GID</div>
<div><CodeCallout target="xattr-permission" :line="17" :n="2" /> <code>security.*</code> и <code>system.*</code>: VFS не принимает решение; его выполняют FS, LSM или специализированный путь ACL</div>
<div><CodeCallout target="xattr-permission" :line="24" :n="3" /> <code>trusted.*</code>: требуется <code>CAP_SYS_ADMIN</code>; при чтении без неё возвращается <code>−ENODATA</code></div>
<div><CodeCallout target="xattr-permission" :line="34" :n="4" /> <code>user.*</code>: обычные файлы, каталоги и сокеты; запись в sticky-каталоге требует владения inode или соответствующей capability</div>
<div><CodeCallout target="xattr-permission" :line="54" :n="5" /> для <code>user.*</code> итоговая проверка использует обычные <code>MAY_READ</code>/<code>MAY_WRITE</code> через <code>inode_permission()</code></div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10">
Возврат <code>0</code> для <code>security.*</code> и <code>system.*</code>
<b>не означает разрешение операции</b>: далее действуют LSM и обработчик FS.
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/xattr.c#L103">fs/xattr.c#L103–112</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/xattr.c#L125">#L125–179</a>.
</div>

<Refs ids="linux-kernel man-xattr man-capabilities" />

<!--
Эта функция непосредственно реализует различия пространств имён из раздела
5.1. Для любой записи may_write_xattr сначала проверяет i/a и отображение
идентификаторов. trusted требует CAP_SYS_ADMIN. Для user в Linux 7.3 разрешены
обычные файлы, каталоги и сокеты, а запись в sticky-каталог ограничена владельцем
или привилегированным процессом; в конце выполняется обычная inode_permission с
маской чтения или записи. Для security и system VFS лишь передаёт решение
нижестоящим подсистемам. Поэтому ранее приведённую таблицу следует читать как
описание политик, а не как утверждение, что все security.* доступны root.
Атрибуты POSIX ACL выделяются раньше, в do_setxattr/do_getxattr, и идут через
специальные функции ACL, рассматриваемые в разделе 6.5.
-->

---
layout: section
---

# 6. Списки контроля доступа

<SectionTOC prefix="6" :current="1" :items="[
  'Организация списков контроля доступа',
  'Алгоритм проверки прав',
  'Маска ACL_MASK',
  'Наследование списков',
  'Реализация в ядре',
]" />

---

# Запись ACL: тип тега, квалификатор, права

<div>

**Список контроля доступа** (POSIX ACL) – прямое расширение модели триплетов. 
Список образован записями, каждая из которых выдаёт триплет прав отдельному
пользователю или группе (<Man p="acl(5)" />; утилиты <Man p="setfacl(1)" />, <Man p="getfacl(1)" />).
</div>

<div class="grid grid-cols-[1fr_1.25fr] gap-4 mt-2 items-center">
<div class="text-xs">

Каждая запись (ACL entry) состоит из трёх частей:

1. **тип тега** – определяет (прямо или косвенно) тип субъекта и область применимости правила:
пользователь, группа, маска, остальные пользователи;
2. **тег-квалификатор** – идентифицирует пользователя или группу по имени или числовому ID
(необязательная часть, присутствует только для записей с явно заданным пользователем или группой – `ACL_USER` и `ACL_GROUP`);
3. **права доступа** – триплет прав `rwx`, назначаемых субъекту(-ам) доступа, обозначенным тегом.

</div>
<div>

<div class="t-table text-xs">

| Тип тега | Квалификатор | Права | Текстовая форма |
|---|:---:|:---:|---|
| `ACL_USER_OBJ` | – | `rwx` | `user::rwx` |
| `ACL_USER` | `1003` | `r-x` | `user:alice:r-x` |
| `ACL_USER` | `1337` | `r-x` | `user:1337:r-x` |
| `ACL_GROUP_OBJ` | – | `r-x` | `group::r-x` |
| `ACL_GROUP` | `1010` | `rw-` | `group:dev:rw-` |
| `ACL_GROUP` | `1042` | `rw-` | `group:1042:rw-` |
| `ACL_MASK` | – | `r-x` | `mask::r-x` |
| `ACL_OTHER` | – | `r--` | `other::r--` |

</div>

</div>
</div>

<Refs ids="man-acl kerrisk-tlpi man-setfacl" />

<!--
Структура ACL: записи из трёх частей. Таблица – полный пример списка со
всеми шестью типами тегов; текстовая форма в последнем столбце – то, что
печатает getfacl и принимает setfacl. Квалификатор есть только у
именованных записей ACL_USER/ACL_GROUP – остальным он не нужен. Запись
mask отложим до раздела 6.3.
-->

---

# Шесть типов тегов

<div class="t-table text-xs mt-2">

| Тип тега | Количество записей | Кому выдаёт права |
|---|---|---|
| `ACL_USER_OBJ` | ровно одна | владельцу файла – соответствует первому триплету |
| `ACL_USER` | 0 или более | пользователю, именованному квалификатором; не более одной записи на пользователя |
| `ACL_GROUP_OBJ` | ровно одна | группе владельцев – соответствует второму триплету |
| `ACL_GROUP` | 0 или более | группе, именованной квалификатором; не более одной записи на группу |
| `ACL_MASK` | не более одной | верхняя граница прав записей «класса группы»; **обязательна** при наличии `ACL_USER`/`ACL_GROUP` |
| `ACL_OTHER` | ровно одна | всем прочим – соответствует третьему триплету |

</div>

<div class="mt-3 grid grid-cols-2 gap-3">
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<b>Минимальный список</b> – три обязательные записи
(<code>ACL_USER_OBJ</code>, <code>ACL_GROUP_OBJ</code>,
<code>ACL_OTHER</code>): семантически это классические триплеты, хранятся они
непосредственно в <code>i_mode</code>.
</div>
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<b>Расширенный список</b> – к минимальному списку добавлены именованные записи и маска;
дополнительные записи хранятся в расширенном атрибуте
<code>system.posix_acl_access</code> (раздел 5).
</div>
</div>

<Refs ids="man-acl kerrisk-tlpi" />

<!--
Инвентаризация типов: три обязательные записи повторяют триплеты; именованные
ACL_USER/ACL_GROUP добавляют выразительность, которой не хватало в разделе
3; mask – страховочный механизм совместимости (раздел 6.3). Различие
минимального и расширенного списков важно и для хранения: минимальный – это
просто i_mode, расширенный добавляет xattr system.posix_acl_access. Прямо
отсюда – демонстрация.
-->

---

# Текстовый формат: тег:\[квалификатор\]:права

<div class="text-sm">

Текстовое представление записей используют <Man p="getfacl(1)" />, <Man p="setfacl(1)" />
и некоторые библиотечные функции. В обеих формах
части записи разделяются двоеточиями:
</div>

<div class="grid grid-cols-[1fr_1.15fr] gap-4 mt-3 items-start">
<div class="text-xs">

<CodeSnippet code="tag-type:[tag-qualifier]:permissions" lang="text" title="Структура записи" :numbers="false" fontSize="0.55rem" />

<div class="mt-3 space-y-2">
<div><code>tag-type</code> – <code>user</code>/<code>u</code>, <code>group</code>/<code>g</code>, <code>mask</code>/<code>m</code> или <code>other</code>/<code>o</code>;</div>
<div><code>tag-qualifier</code> – имя или числовой ID пользователя либо группы; для записей без явно заданного субъекта поле остаётся пустым;</div>
<div><code>permissions</code> – последовательность символов <code>r</code>, <code>w</code>, <code>x</code> и <code>-</code>; указываются только выдаваемые права.</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
<b>Длинная форма</b> содержит по одной записи на строку и допускает
комментарии от <code>#</code> до конца строки. В <b>краткой форме</b>
записи перечисляются через запятую.
</div>

</div>
<div>

<CodeSnippet code="user::rwx
user:alice:r-x
user:bob:--x
group::r-x
group:qa:r--
group:dev:rwx
mask::r-x
other::r--" lang="text" title="Длинная форма · getfacl" :numbers="false" fontSize="0.5rem" />

<CodeSnippet code="u::rwx,u:alice:r-x,u:bob:--x,g::r-x,g:qa:r--,g:dev:rwx,m::r-x,o::r--" lang="text" title="Краткая форма · setfacl -m" :numbers="false" fontSize="0.43rem" class="mt-3" />

</div>
</div>

<Refs ids="man-acl kerrisk-tlpi man-setfacl" />

<!--
Длинная и краткая текстовые формы различаются только разделением записей:
переводами строк либо запятыми. Состав записи одинаков. Пустой квалификатор
в user::, group::, mask:: и other:: не означает пропущенное обязательное
значение: для этих типов тега идентификатор не нужен. В длинной форме
допустимы комментарии, начинающиеся с #. В permissions не обязательно
перечислять отсутствующие права: например, r эквивалентно r--.
-->

---

# Демо 12: минимальный и расширенный списки

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/13-acl-basics.txt" section="1" title="bob@srv · минимальный ACL" fontSize="0.5rem">
  <TCallout :line="8" :col="1" :rows="3" :span="10" :n="1" />
  <TCallout :line="13" :col="1" :span="43" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/13-acl-basics.txt" section="2" title="bob@srv · setfacl добавляет записи" fontSize="0.5rem" padBottom="0.4em">
  <TCallout :line="11" :col="1" :span="14" :n="3" />
  <TCallout :line="13" :col="1" :span="9" :n="4" />
  <TCallout :line="17" :col="11" :span="1" :n="5" />
  <TCallout :line="21" :col="1" :span="63" :n="6" />
</TerminalCapture>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">1</span> у нового файла три записи – минимальный список, эквивалент триплетов&ensp;
<span class="co-ball">2</span> расширенного атрибута нет: минимальный список живёт в <code>i_mode</code>&ensp;
<span class="co-ball">3</span> правило для <code>alice</code> добавлено одной командой&ensp;
<span class="co-ball">4</span> вместе с ним появилась маска&ensp;
<span class="co-ball">5</span> знак <code>+</code> в выводе <code>ls</code> – признак расширенного списка&ensp;
<span class="co-ball">6</span> который хранится в <code>system.posix_acl_access</code>
</div>

<SrcRef>
См. <code>demos/13-acl-basics.sh</code>.
</SrcRef>

<Refs ids="man-setfacl man-acl" />

<!--
Демонстрация соответствия: свежий файл – минимальный список (getfacl
показывает три записи, xattr отсутствует). Одна команда setfacl превращает
список в расширенный: именованная запись, автоматически вычисленная маска,
плюс в выводе ls, и – появился xattr system.posix_acl_access. Хранение
прозрачно подтверждает теорию предыдущего слайда.
-->

---
layout: section
---

# 6. Списки контроля доступа

<SectionTOC prefix="6" :current="2" :items="[
  'Организация списков контроля доступа',
  'Алгоритм проверки прав',
  'Маска ACL_MASK',
  'Наследование списков',
  'Реализация в ядре',
]" />

---

# Алгоритм проверки: от владельца к остальным

<div class="text-sm">

Порядок проверки приведён по <a href="https://man7.org/tlpi/">Керриску, раздел 17.2</a>
и <Man p="acl(5)" />.
</div>

<div class="grid grid-cols-[1.3fr_1fr] gap-4 mt-2 items-start">
<div>

1. Процесс **привилегирован** → полный доступ.
2. FSUID процесса = **владелец файла** → действует `ACL_USER_OBJ`,
   проверка **завершается**.
3. FSUID совпал с квалификатором записи **`ACL_USER`** → действует
   `ACL_USER ∧ ACL_MASK`, проверка **завершается**.
4. **Группа файла** содержится в списке групп процесса → действует
   `ACL_GROUP_OBJ` `∧ ACL_MASK`, проверка **завершается**.
5. Записи **`ACL_GROUP`** для групп процесса перебираются, пока одна из них
   не даст все запрошенные права (`ACL_GROUP ∧ ACL_MASK`); если ни одна не
   даёт их, доступ **запрещается**.
6. Если процесс не относится ни к группе файла, ни к именованным группам →
   действуют права записи `ACL_OTHER`.

</div>
<div>

<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
Если привилегированный процесс запускает исполняемый файл, <b>требуется наличие 
права на исполнение <code>x</code> хотя бы в одном из правил ACL-списка</b>!

</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Шаги проверяются по порядку, и первое <b>подходящее по субъекту</b>
правило решает исход – как и в классической модели. Исключение составляет
шаг 5: записи <code>ACL_GROUP</code> перебираются, пока одна из групп
процесса не даст <b>все</b> запрошенные права; права разных записей не суммируются.
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Знак <code>∧</code> – поразрядное И с маской: эффективные права записей
«класса группы» ограничены <code>ACL_MASK</code><br/>(раздел 6.3).
</div>

</div>
</div>

<Refs ids="kerrisk-tlpi man-acl" />

<!--
Алгоритм ACL повторяет каркас классического: владелец → группа → остальные,
с двумя вставками: именованные пользователи между владельцем и группой,
именованные группы после группы владельцев. Маска накладывается на весь
«класс группы». Два тонких места, которые дальше покажем демонстрациями:
привилегированному процессу для исполнения нужен x хотя бы где-то; и внутри
группового шага перебор продолжается, пока какая-нибудь группа процесса не
даст права, – но прав из разных записей не складывают.
-->

---

# Демо 13: root не исполнит файл без единого x

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="1" title="bob@srv · исполнение и привилегии" fontSize="0.5rem">
  <TCallout :line="8" :col="1" :span="74" :n="1" />
  <TCallout :line="14" :col="1" :span="15" :n="2" />
  <TCallout :line="19" :col="1" :span="28" :n="3" />
  <TCallout :line="21" :col="1" :span="6" :n="4" />
</TerminalCapture>

</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> ни одна запись не содержит <code>x</code> – отказ в исполнении даже через <code>sudo</code></div>
<div><span class="co-ball">2</span> добавляем единственный <code>x</code> – группе <code>users</code></div>
<div><span class="co-ball">3</span> <code>bob</code> состоит в <code>users</code>, но запуск запрещён: проверка <b>завершилась</b> на правиле владельца <code>user::rw-</code></div>
<div><span class="co-ball">4</span> root исполняет файл: привилегии + бит <code>x</code> в одной из записей</div>
</div>
</div>
</div>

<SrcRef>
См. <code>demos/14-acl-algorithm.sh</code>.
</SrcRef>

<Refs ids="man-acl kerrisk-tlpi" />

<!--
Два тонких места алгоритма в одной демонстрации. Первое: правило «root может
всё» для исполнения ослаблено – нужен x хотя бы в одной записи (ядро
отличает «никому не исполняемый» файл от «исполняемого, но не этим
пользователем»). Второе – важнее: bob состоит в users, которой выдан x, но
запуск отклонён, потому что bob – владелец, и проверка завершилась на
ACL_USER_OBJ. Первое подходящее по субъекту правило решает – даже если
дальше по списку есть более щедрое.
-->

---

# Демо 13: правило владельца – маска не применяется

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="2" title="bob@srv · ACL_USER_OBJ" fontSize="0.45rem">
  <TCallout :line="5" :col="1" :span="11" :n="1" />
  <TCallout :line="14" :col="1" :span="29" :n="2" />
  <TCallout :line="16" :col="1" :rows="3" :span="17" :n="3" />
  <TCallout :line="25" :col="1" :span="9" :n="4" />
  <TCallout :line="29" :col="1" :span="5" :n="5" />
  <TCallout :line="31" :col="1" :span="29" :n="6" />
</TerminalCapture>

</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> у владельца снято право чтения (<code>--w-r--r--+</code>), остальным чтение разрешено</div>
<div><span class="co-ball">2</span> владелец <code>bob</code> не может прочитать <b>собственный</b> файл – проверка завершилась на <code>user::-w-</code>, щедрые правила дальше по списку не применяются</div>
<div><span class="co-ball">3</span> после возврата владельцу права <code>r</code> чтение разрешено</div>
<div><span class="co-ball">4</span> устанавливаем маску <code>--x</code>: <Man p="getfacl(1)" /> подсказывает эффективные права <code>#effective:---</code></div>
<div><span class="co-ball">5</span> владелец читает файл: к <code>ACL_USER_OBJ</code> маска <b>не применяется</b></div>
<div><span class="co-ball">6</span> для именованной записи <code>alice</code> маска действует – отказ</div>
</div>
</div>
</div>

<SrcRef>
См. <code>demos/14-acl-algorithm.sh</code>.
</SrcRef>

<Refs ids="man-acl kerrisk-tlpi" />

<!--
Шаг 2 алгоритма. Контринтуитивный момент: владелец с правами -w- не читает
собственный файл, хотя other разрешает чтение всем, – правило владельца
терминально. Вторая половина – границы действия маски: ACL_USER_OBJ вне
«класса группы», маска его не ограничивает; именованная запись alice
маскируется. Обратить внимание на сервис getfacl: он сам вычисляет и
печатает эффективные права.
-->

---

# Демо 13: именованный пользователь – маска применяется

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="3" title="bob@srv · ACL_USER" fontSize="0.45rem">
  <TCallout :line="8" :col="1" :span="14" :n="1" />
  <TCallout :line="15" :col="1" :span="29" :n="2" />
  <TCallout :line="17" :col="1" :span="5" :n="3" />
  <TCallout :line="19" :col="1" :span="29" :n="4" />
  <TCallout :line="29" :col="1" :rows="2" :span="29" :n="5" />
</TerminalCapture>

</div>
<div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Читаем демонстрацию:</b>
<div class="mt-1 space-y-1.5">
<div><span class="co-ball">1</span> чтение оставлено только записи <code>user:alice:r--</code></div>
<div><span class="co-ball">2</span> владелец <code>bob</code> – отказ (правило владельца)</div>
<div><span class="co-ball">3</span> <code>alice</code> читает файл – сработал шаг 3 алгоритма</div>
<div><span class="co-ball">4</span> <code>carol</code> – отказ по <code>other::---</code></div>
<div><span class="co-ball">5</span> после маски <code>--x</code> эффективные права <code>alice</code> пусты – отказ: к <code>ACL_USER</code> маска применяется</div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10">
Задача сценария «права дополнительному пользователю» (задача i раздела 3)
решается одной записью.
</div>
</div>
</div>

<SrcRef>
См. <code>demos/14-acl-algorithm.sh</code>.
</SrcRef>

<Refs ids="man-acl kerrisk-tlpi" />

<!--
Шаг 3: именованный пользователь. Файл закрыт для всех, кроме записи
user:alice:r--. Три исхода: владелец – отказ (его правило -w-), alice –
чтение, carol – отказ (other). И действие маски: --x обнуляет эффективные
права alice. Первая из задач выразительности раздела 3 закрыта.
-->

---

# Демо 13: группа файла и именованная группа

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="4" title="bob@srv · ACL_GROUP_OBJ" fontSize="0.45rem">
  <TCallout :line="7" :col="3" :span="10" :n="1" />
  <TCallout :line="17" :col="1" :rows="2" :span="11" :n="2" />
  <TCallout :line="20" :col="1" :rows="4" :span="27" :n="3" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="5" title="bob@srv · ACL_GROUP" fontSize="0.45rem" padBottom="0.4em">
  <TCallout :line="11" :col="1" :span="13" :n="4" />
  <TCallout :line="18" :col="1" :rows="2" :span="11" :n="5" />
  <TCallout :line="21" :col="1" :rows="4" :span="37" :n="6" />
</TerminalCapture>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">1</span> файл передан <code>carol</code>, группа владельцев – <code>bob</code>&ensp;
<span class="co-ball">2</span> процесс <code>bob</code> читает файл по записи <code>group::r--</code>&ensp;
<span class="co-ball">3</span> даже с первичной группой <code>nogroup</code> (<code>sudo -g</code>) доступ идёт по <code>ACL_GROUP_OBJ</code>: группа файла ищется среди <b>всех</b> групп процесса&ensp;
<span class="co-ball">4</span> права только у записи <code>group:bob:rwx</code>&ensp;
<span class="co-ball">5</span> участник группы <code>bob</code> читает файл – шаг 5&ensp;
<span class="co-ball">6</span> процесс без группы <code>bob</code> – отказ по <code>other::---</code>
</div>

<SrcRef>
См. <code>demos/14-acl-algorithm.sh</code>.
</SrcRef>

<Refs ids="man-acl kerrisk-tlpi" />

<!--
Шаги 4 и 5. Слева – группа владельцев: право читать получает любой процесс,
в чьём списке групп есть группа файла; смена первичной группы на nogroup
(у которой запись -wx без чтения) ничего не меняет – группа файла
по-прежнему среди дополнительных групп процесса, срабатывает ACL_GROUP_OBJ.
Справа – именованная группа: файл чужой (carol:carol, 0000), но запись
group:bob:rwx открывает его участникам группы bob; процесс nobody без этой
группы получает отказ. Задача ii раздела 3 – две группы с разными правами –
решается двумя записями ACL_GROUP.
-->

---

# Демо 13: права доступа могут предоставляться разными правилами ACL-списка

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="6" title="bob@srv · johnny: r, w, x из трёх записей" fontSize="0.43rem" lines="1-25">
  <TCallout :line="3" :col="55" :rows="1" :span="34" :n="1" />
  <TCallout :line="15" :col="1" :rows="3" :span="15" :n="2" />
  <TCallout :line="23" :col="11" :span="9" :n="3" />
  <TCallout :line="25" :col="1" :span="6" :n="4" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/14-acl-algorithm.txt" section="7" title="bob@srv · O_RDWR требует rw в одной записи" fontSize="0.4rem" lines="4-18,22,27-35">
  <TCallout :line="1" :col="1" :rows="2" :span="44" :n="5" />
  <TCallout :line="4" :col="1" :span="25" :n="6" />
  <TCallout :line="10" :col="1" :span="23" :n="6" />
  <TCallout :line="16" :col="1" :span="15" :n="7" />
  <TCallout :line="17" :col="1" :span="35" :n="8" />
</TerminalCapture>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">1</span> <code>johnny</code> состоит в трёх группах&ensp;
<span class="co-ball">2</span> каждой группе выдан один бит доступа&ensp;
<span class="co-ball">3</span><span class="co-ball">4</span> <code>johnny</code> и читает (<code>r</code> от <code>alice</code>), и исполняет (<code>x</code> от <code>dave</code>) файл – <b>в разных операциях</b>&ensp;
<span class="co-ball">5</span> но открытие в режиме <code>O_RDWR</code> отклонено: ни одна запись не даёт <code>rw</code> <b>одновременно</b>&ensp;
<span class="co-ball">6</span> при этом <code>8.sh</code> читается и <b>исполняется</b> – несмотря на то, что это скрипт!&ensp;
<span class="co-ball">7</span><span class="co-ball">8</span> после изменения <code>g:alice:rw-</code> открытие в режиме <code>O_RDWR</code> успешно
</div>

<SrcRef>
См. <code>demos/14-acl-algorithm.sh</code> · <code>src/file_reader.c</code>.
</SrcRef>

<Refs ids="man-acl kerrisk-tlpi" />

<!--
Самая тонкая демонстрация раздела. На шаге 5 перебираются все записи
ACL_GROUP для групп процесса – поэтому johnny в разных операциях пользуется
разными записями: чтение по alice, исполнение по dave, запись по carol. Но
в рамках одной проверки права не объединяются: open(O_RDWR) требует r и w
в одной записи – отказ, пока какая-нибудь запись не даст оба бита. После
этого отказа cat и ./8.sh повторно показывают, что чтение и запуск скрипта
доступны; причина успешного запуска раскрывается на следующем слайде.
file_reader – программа из assets/src, открывающая аргумент с O_RDWR.
После setfacl g:alice:rw- последний запуск file_reader успешно открывает файл
и выводит его содержимое, подтверждая, что одно правило теперь даёт оба бита.
-->

---

# Запуск скрипта: x и r проверяются в разные моменты

<div>

Как же `johnny` **исполнил** `8.sh`? Для запуска скрипта нужны и `x`, и `r` –
но они проверяются в двух разных операциях:
</div>

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/bash-shell-execve.c" title="bash/execute_cmd.c · shell_execve()" tag="bash" fontSize="0.39rem">
  <TCallout :line="9" :col="3" :span="28" :n="1" />
</CodeSnippet>

<CodeSnippet src="snippets/bash-open-shell-script.c" title="bash/shell.c · open_shell_script()" tag="bash" fontSize="0.39rem" class="mt-3">
  <TCallout :line="5" :col="3" :span="31" :n="2" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
<a href="https://git.savannah.gnu.org/cgit/bash.git/tree/execute_cmd.c#n6126">bash/execute_cmd.c#L6126</a> ·
<a href="https://git.savannah.gnu.org/cgit/bash.git/tree/shell.c#n1572">bash/shell.c#L1572</a>
</div>

</div>
<div class="text-xs">

<div class="space-y-1.5">
<div><span class="co-ball">1</span> интерактивный bash вызывает <code>execve("./8.sh", …)</code> – ядро проверяет право <b>исполнения</b>; запись <code>g:dave:--x</code> его даёт</div>
<div><span class="co-ball">2</span> ядро извлекает шебанг и исполняет интерпретатор: <code>execve("/bin/bash", ["bash", "8.sh"], …)</code>; новый процесс bash <b>открывает скрипт на чтение</b> – отдельная проверка права <code>r</code>, её удовлетворяет запись <code>g:alice:r--</code></div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10">
Права от разных именованных групп <b>не складываются
в одной проверке</b> – просто запуск скрипта состоит из <b>двух</b>
проверок, и каждую удовлетворяет своя запись списка.
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Это же двухшаговое исполнение объясняет, почему setuid на скриптах
игнорируется (раздел 2.4): между шагами файл можно подменить.
</div>

</div>
</div>

<Refs ids="bash-src man-execve kerrisk-tlpi" />

<!--
Разрешение кажущегося парадокса из демонстрации: прямой запуск скрипта – два
системных события. Сначала execve самого скрипта (нужен x), ядро читает
шебанг и перезапускает execve интерпретатора; затем интерпретатор обычным
open читает текст скрипта (нужен r). Разные проверки – разные записи ACL
могут их удовлетворить. Бонус: та же механика лежит под запретом
setuid-скриптов и под требованием r для скриптов из демо 01.
-->

---
layout: section
---

# 6. Списки контроля доступа

<SectionTOC prefix="6" :current="3" :items="[
  'Организация списков контроля доступа',
  'Алгоритм проверки прав',
  'Маска ACL_MASK',
  'Наследование списков',
  'Реализация в ядре',
]" />

---

# Без `ACL_MASK` команда `chmod 0700` разрушает список

<div class="text-sm">

Программа, не работающая с ACL, понимает `chmod("file", 0700)` как требование
«закрыть файл всем, кроме владельца». Для расширенного списка изменения трёх
обычных триплетов недостаточно:
</div>

<div class="grid grid-cols-3 gap-3 mt-3 items-start">
<div>
<div class="text-xs font-bold mb-1">Исходный ACL</div>
<CodeSnippet code="user::r-x
user:alice:r-x
group::r-x
group:dev:r-x
other::--x" lang="text" title="file · до chmod" :numbers="false" fontSize="0.5rem" />
</div>
<div>
<div class="text-xs font-bold mb-1">После <code>chmod 0700</code></div>
<CodeSnippet code="user::rwx
user:alice:---
group::---
group:dev:---
other::---" lang="text" title="Доступ закрыт" :numbers="false" fontSize="0.5rem" />
</div>
<div>
<div class="text-xs font-bold mb-1">После обратного <code>chmod 0551</code></div>
<CodeSnippet code="user::r-x
user:alice:---
group::r-x
group:dev:---
other::--x" lang="text" title="Именованные записи утрачены" :numbers="false" fontSize="0.5rem" />
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
Пока именованные записи <code>alice</code> и <code>dev</code> сохраняют
<code>r-x</code>, доступ остаётся открытым. Чтобы выполнить семантику
<code>chmod 0700</code> без маски, их приходится обнулить; последующий
<code>chmod 0551</code> восстанавливает триплеты, но <b>не восстанавливает
исходные права именованных субъектов</b>.
</div>

<Refs ids="kerrisk-tlpi man-acl" />

<!--
Мотивирующий пример Керриска, раздел 17.1. Сначала показать, что изменения
только ACL_USER_OBJ, ACL_GROUP_OBJ и ACL_OTHER недостаточно: alice и dev
сохранят доступ. Поэтому гипотетическая реализация chmod без ACL_MASK должна
обнулить и именованные записи. Это решает непосредственную задачу, но стирает
информацию. Обратный chmod 0551 восстанавливает режим 0551, однако не знает,
какие права были у alice и dev, поэтому исходный ACL утрачен безвозвратно.
-->

---

# `ACL_MASK` сохраняет именованные записи при `chmod`

<div class="text-sm">

При наличии маски второй триплет <code>chmod()</code> изменяет
<code>ACL_MASK</code>, а не сами записи класса группы. Их эффективные права
определяются как <code>permissions ∧ ACL_MASK</code>:
</div>

<div class="grid grid-cols-3 gap-3 mt-3 items-start">
<div>
<div class="text-xs font-bold mb-1">Исходный ACL</div>
<CodeSnippet code="user::r-x
user:alice:r-x
group::r-x
group:dev:r-x
mask::r-x
other::--x" lang="text" title="file · до chmod" :numbers="false" fontSize="0.43rem" />
</div>
<div>
<div class="text-xs font-bold mb-1">После <code>chmod 0700</code></div>
<CodeSnippet code="user::rwx
user:alice:r-x  #effective:---
group::r-x      #effective:---
group:dev:r-x   #effective:---
mask::---
other::---" lang="text" title="Доступ закрыт маской" :numbers="false" fontSize="0.43rem" />
</div>
<div>
<div class="text-xs font-bold mb-1">После обратного <code>chmod 0551</code></div>
<CodeSnippet code="user::r-x
user:alice:r-x
group::r-x
group:dev:r-x
mask::r-x
other::--x" lang="text" title="Исходный ACL восстановлен" :numbers="false" fontSize="0.43rem" />
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
После <code>chmod 0700</code> реальный доступ остаётся только у владельца,
однако разрешения в записях <code>ACL_USER</code>, <code>ACL_GROUP_OBJ</code>
и <code>ACL_GROUP</code> <b>сохранены</b>. Возврат маски <code>r-x</code>
восстанавливает исходную семантику списка.
</div>

<Refs ids="kerrisk-tlpi man-acl" />

<!--
Решение той же задачи с ACL_MASK. При chmod 0700 изменяются владелец и other,
а второй триплет записывается в mask::---. Записи класса группы остаются r-x,
но их эффективные права пусты. Поэтому файл действительно закрыт для всех,
кроме владельца, а информация об исходных разрешениях не потеряна. chmod 0551
возвращает mask::r-x, и список восстанавливается полностью. Маска обеспечивает
совместимость традиционного chmod с расширенным ACL.
-->

---

# Обратная совместимость не означает эквивалентность моделей

<div class="text-sm">

Маска отражает изменения <code>chmod()</code> в ACL, но <b>обратное неверно</b>:
значение второго триплета в классическом представлении может не совпадать с
фактическими правами группы владельцев.
</div>

<div class="grid grid-cols-3 gap-3 mt-3 items-start">
<div>
<div class="text-xs font-bold mb-1">Исходный ACL</div>
<CodeSnippet code="user::rw-
group::---
mask::---
other::r--" lang="text" title="file · до chmod" :numbers="false" fontSize="0.48rem" />
</div>
<div>
<div class="text-xs font-bold mb-1">После <code>chmod g+rw file</code></div>
<CodeSnippet code="user::rw-
group::---
mask::rw-
other::r--" lang="text" title="Изменилась только маска" :numbers="false" fontSize="0.48rem" />
</div>
<div>
<div class="text-xs font-bold mb-1">Классическое представление</div>
<CodeSnippet code="$ chmod g+rw file
$ ls -l file
-rw-rw-r--+ 1 user user 0 Dec 31 23:59 file" lang="text" title="ls показывает маску" :numbers="false" fontSize="0.4rem" />
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
Вывод <code>ls</code> показывает <code>rw</code> во втором триплете, поскольку
возвращает <b>маску</b>. Однако запись <code>group::---</code> не изменилась и
по-прежнему запрещает доступ группе владельцев. Полную картину даёт
<Man p="getfacl(1)" />, а не классический режим файла.
</div>

<Refs ids="kerrisk-tlpi man-acl" />

<!--
Предел совместимости по Керриску, раздел 17.4. chmod g+rw меняет только маску,
поэтому ls показывает rw для «группы». Реальная запись ACL_GROUP_OBJ остаётся
--- и запрещает доступ. Следовательно, ACL_MASK позволяет отразить традиционные
операции в ACL, но не делает классическое представление полной заменой ACL:
для файлов с расширенным списком необходимо использовать getfacl.
-->

---

# Поведение ACL_MASK: три правила

<div class="text-xs leading-relaxed">

При наличии маски записи `ACL_USER`, `ACL_GROUP_OBJ` и `ACL_GROUP` образуют
**класс группы**, и:
</div>

<div class="grid grid-cols-3 gap-3 mt-2">
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs leading-relaxed">
<b>1.</b> <Man p="chmod(1)" /> со вторым триплетом изменяет
<b>маску</b>, а не <code>ACL_GROUP_OBJ</code>
</div>
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs leading-relaxed">
<b>2.</b> <code>stat()</code> и <code>ls -l</code> показывают на месте
второго триплета <b>маску</b>
</div>
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs leading-relaxed">
<b>3.</b> эффективные права класса группы = права записи
<code>∧</code> маска; <Man p="getfacl(1)" /> печатает их как
<code>#effective:</code>
</div>
</div>

<div class="mt-2 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs leading-relaxed">
<b>Обратное не выполняется.</b> После <code>chmod g+rw</code> вывод
<code>ls</code> покажет <code>rw</code> у «группы», однако реальная запись
<code>group::---</code> останется запрещающей: вывод <code>ls</code> для
файла с ACL описывает <b>маску, а не фактические права группы</b>. Полную
картину даёт только <code>getfacl</code>.
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs leading-relaxed">
Маска пересчитывается автоматически при <code>setfacl -m</code>
(объединение прав класса группы), поэтому после изменения записей стоит
проверять её значение: автоматический пересчёт может «открыть» маску шире,
чем ожидалось.
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs leading-relaxed">
<b>Класс группы</b> – объединение именованных пользователей и групп с группой владельцев файла можно рассматривать как своего рода расширенную группу владельцев: эти правила указываются для конкретных, идентифицируемых пользователей, остальные пользователи (кроме владельца файла) явно не указываются и попадают под правило <code>ACL_OTHER</code>.
</div>

<Refs ids="kerrisk-tlpi man-acl man-setfacl" />

<!--
Три правила поведения маски: chmod пишет в маску, stat/ls показывают маску,
эффективные права = И с маской. Красная рамка – предел совместимости: ls
может показывать «права группы», которых на самом деле нет (группа
запрещена записью group::---, а ls показывает маску rw) – диагностировать
файлы с плюсом в ls нужно через getfacl. Янтарное замечание – практика:
setfacl пересчитывает маску как ИЛИ прав класса группы, расширяя её.
Завершающая синяя рамка объясняет термин «класс группы»: именованные
пользователи и группы вместе с группой владельцев образуют расширенную
группу идентифицируемых субъектов; все остальные, кроме владельца файла,
попадают под ACL_OTHER.
-->

---

# Демо 14: chmod и маска

<div class="grid grid-cols-[0.92fr_1.08fr_0.92fr] gap-x-3 gap-y-2 mt-2">

<TerminalCapture src="captures/15-acl-mask.txt" section="1" title="bob@srv · минимальный ACL" fontSize="0.4rem">
  <TCallout :line="15" :col="1" :span="10" :n="1" />
</TerminalCapture>

<TerminalCapture src="captures/15-acl-mask.txt" section="2" title="bob@srv · расширенный ACL" fontSize="0.4rem">
  <TCallout :line="12" :col="1" :span="17" :n="2" />
  <TCallout :line="17" :col="1" :rows="3" :span="30" :n="3" />
</TerminalCapture>

<TerminalCapture src="captures/15-acl-mask.txt" section="3" title="bob@srv · явная смена маски" fontSize="0.4rem" padBottom="0.4em">
  <TCallout :line="13" :col="1" :span="28" :n="4" />
  <TCallout :line="15" :col="5" :span="3" :n="4" />
</TerminalCapture>

<div class="h-full p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">1</span> в минимальном списке маски нет:
<code>chmod 0770</code> изменяет саму запись <code>ACL_GROUP_OBJ</code> на <code>rwx</code>
</div>

<div class="h-full p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">2</span> <code>chmod 0333</code> применяется к расширенному списку&ensp;
<span class="co-ball">3</span> записи сохранены, а второй триплет записан в <code>mask::-wx</code>; <code>#effective</code> показывает результат маскирования
</div>

<div class="h-full p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">4</span> <code>setfacl -m mask::--x</code> меняет маску,
и именно она появляется во втором триплете <code>ls</code>: <code>-rw---xr--+</code>
</div>

</div>

<SrcRef>
См. <code>demos/15-acl-mask.sh</code>.
</SrcRef>

<Refs ids="man-setfacl man-acl" />

<!--
Три эксперимента подтверждают правила маски. На минимальном списке chmod 0770
изменяет непосредственно ACL_GROUP_OBJ, поскольку маски нет. После добавления
именованного пользователя список становится расширенным: chmod 0333 сохраняет
сами записи, записывает второй триплет в mask::-wx, а getfacl показывает
эффективные права после маскирования. Наконец, обратное направление: явная
установка mask::--x немедленно отражается во втором триплете вывода ls. Таким
образом, chmod и stat/ls работают с ACL_GROUP_OBJ только при отсутствии маски,
а при её наличии – с ACL_MASK.
-->

---
layout: section
---

# 6. Списки контроля доступа

<SectionTOC prefix="6" :current="4" :items="[
  'Организация списков контроля доступа',
  'Алгоритм проверки прав',
  'Маска ACL_MASK',
  'Наследование списков',
  'Реализация в ядре',
]" />

---

# Default ACL: наследуемые списки каталога

<div>

**Список по умолчанию** (default ACL) устанавливается на каталог, в проверках
доступа **не участвует** и определяет списки создаваемых внутри объектов.
</div>

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div class="text-xs">

<p class="mt-0">При создании объекта с запрошенным режимом <code>mode</code>:</p>

1. записи default-списка **копируются** в обычный список нового объекта;
2. <Man p="umask(2)" /> **не участвует** в процессе формирования триплетов правил;
3. триплет `ACL_USER_OBJ` ограничивается первым триплетом режима создания файла `mode`
   (поразрядное И);
4. триплетом режима создания файла `mode` ограничивается: при отсутствии маски – триплет `ACL_GROUP_OBJ`,
   при наличии – `ACL_MASK`; именованные записи копируются как есть;
5. `ACL_OTHER` ограничивается третьим триплетом режима создания файла `mode`;
6. подкаталоги дополнительно наследуют **сам default-список** –
   иерархия продолжается.

</div>
<div class="mt-6">

<TerminalCapture src="captures/16-acl-default.txt" section="1" title="bob@srv · setfacl -d" fontSize="0.42rem" padBottom="0.4em">
  <TCallout :line="2" :col="11" :span="2" :n="1" />
  <TCallout :line="8" :col="1" :rows="3" :span="18" :n="2" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div><span class="co-ball">1</span> ключ <code>-d</code> – работа со списком по
умолчанию</div>
<div><span class="co-ball">2</span> default-записи видны в <Man p="getfacl(1)" />
с префиксом <code>default:</code></div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Default-список можно читать как <b>расширение <code>umask</code></b>:
маску максимальных прав для всего поддерева задаёт теперь каталог,
причём отдельно по субъектам. 
</div>

</div>
</div>

<SrcRef>
См. <code>demos/16-acl-default.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi man-acl man-setfacl" />

<!--
Default ACL – третий механизм умолчаний после umask и setgid-каталога.
Правила формирования: default-записи копируются, затем маскируются битами
запрошенного режима (владелец – первым триплетом, группа или маска –
вторым, остальные – третьим); umask при этом не участвует – важное
изменение поведения. Подкаталоги наследуют и сам default-список – иерархия
воспроизводится. Интерпретация «umask на каталог, по субъектам» помогает
запомнить семантику.
-->

---

# Демо 15: наследование вместо umask

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/16-acl-default.txt" section="2" title="bob@srv · файл: default ACL вместо umask" fontSize="0.45rem">
  <TCallout :line="3" :col="1" :span="4" :n="1" />
  <TCallout :line="6" :col="1" :span="10" :n="2" />
  <TCallout :line="17" :col="1" :span="10" :n="3" />
  <TCallout :line="20" :col="1" :rows="3" :span="10" :n="4" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/16-acl-default.txt" section="3" title="bob@srv · подкаталог" fontSize="0.45rem" padBottom="0.4em">
  <TCallout :line="3" :col="1" :span="11" :n="5" />
  <TCallout :line="9" :col="1" :rows="3" :span="18" :n="6" />
</TerminalCapture>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<span class="co-ball">1</span> маска процесса – <code>0022</code>&ensp;
<span class="co-ball">2</span> без default-списка файл получает <code>0644</code> = <code>0666 &amp; ~022</code>&ensp;
<span class="co-ball">3</span> в каталоге со списком <code>u::rwx,g::wx,o::x</code> – права <code>rw--w----</code>: default-записи <code>∧</code> триплеты режима <code>0666</code>, <b>umask не участвует</b>&ensp;
<span class="co-ball">4</span> список файла сформирован из default-списка&ensp;
<span class="co-ball">5</span> подкаталог (<code>mode 0777</code>) копирует default-записи без изменений&ensp;
<span class="co-ball">6</span> и наследует сам default-список – наследование продолжится глубже
</div>

<SrcRef>
См. <code>demos/16-acl-default.sh</code>.
</SrcRef>

<Refs ids="man-setfacl kerrisk-tlpi" />

<!--
Контрольный и экспериментальный случаи: тот же umask 022, но в каталоге с
default-списком файл получает rw--w---- – пересечение default-записей с
режимом 0666, без участия umask (иначе группа потеряла бы w). Подкаталог
при mode 0777 получает копию default-записей и сам default-список –
иерархическое наследование. Сопоставить с setgid-каталогом из 2.5: там
наследуется только группа, здесь – вся схема прав.
-->

---

# Демо 15: расширенный default-список; независимость копий

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/16-acl-default.txt" section="4" title="bob@srv · default-список с маской" fontSize="0.42rem">
  <TCallout :line="2" :col="17" :span="11" :n="1" />
  <TCallout :line="8" :col="1" :span="9" :n="2" />
  <TCallout :line="18" :col="1" :rows="2" :span="38" :n="3" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Наследование – <b>одномоментное копирование</b> при создании: правки
default-списка на существующие объекты не распространяются
(<code>setfacl -R</code> – массово); хранится он в атрибуте
<code>system.posix_acl_default</code>.
</div>

</div>
<div>

<TerminalCapture src="captures/16-acl-default.txt" section="5" title="bob@srv · списки живут независимо" fontSize="0.42rem" padBottom="0.4em">
  <TCallout :line="1" :col="1" :span="33" :n="4" />
  <TCallout :line="10" :col="1" :rows="5" :span="54" :n="5" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-1">
<div><span class="co-ball">1</span> в default-список добавлена именованная группа</div>
<div><span class="co-ball">2</span> → появилась и default-маска</div>
<div><span class="co-ball">3</span> у созданного файла именованные записи скопированы как есть, маска ограничена режимом <code>0666</code></div>
<div><span class="co-ball">4</span> меняем список унаследовавшего файла…</div>
<div><span class="co-ball">5</span> …default-список родителя не изменился: после создания списки <b>независимы</b></div>
</div>
</div>

</div>
</div>

<SrcRef>
См. <code>demos/16-acl-default.sh</code>.
</SrcRef>

<Refs ids="man-setfacl man-acl" />

<!--
Расширенный default-список: именованная запись тянет за собой default-маску;
при создании файла именованные записи копируются без изменения, а маска
пересекается с режимом – эффективные права видны сразу. Правая колонка –
важное операционное свойство: наследование не «живая связь», а копирование
при создании; правки детей не трогают родителя и наоборот; рекурсивные
изменения – setfacl -R. Хранение в system.posix_acl_default – замыкание
на раздел 5.
-->

---
layout: section
---

# 6. Списки контроля доступа

<SectionTOC prefix="6" :current="5" :items="[
  'Организация списков контроля доступа',
  'Алгоритм проверки прав',
  'Маска ACL_MASK',
  'Наследование списков',
  'Реализация в ядре',
]" />

---

# struct posix_acl: объект с массивом записей

<div class="text-xs mt-1">
В памяти ядра POSIX ACL – объект со счётчиком ссылок и динамическим массивом записей;
порядок элементов массива задаёт порядок их разбора при проверке доступа.
</div>

<div class="grid grid-cols-[1.15fr_0.85fr] gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/posix-acl-struct.h" title="include/linux/posix_acl.h" tag="Linux v7.3" fontSize="0.42rem" calloutId="acl-struct">
  <TCallout :line="1" :col="1" :rows="8" :span="39" :n="1" />
  <TCallout :line="12" :col="9" :rows="4" :span="43" :n="2" />
  <TCallout :line="17" :col="9" :span="58" :n="3" />
  <TCallout :line="20" :col="1" :rows="2" :span="67" :n="4" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/posix_acl.h#L20">include/linux/posix_acl.h#L20–37</a>,
<a href="https://github.com/torvalds/linux/blob/v7.3/include/linux/posix_acl.h#L41">#L41–42</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/posix_acl.c#L210">fs/posix_acl.c#L210–219</a>.
</div>

</div>
<div class="text-xs mt-1 space-y-2.5">
<div><CodeCallout target="acl-struct" :line="1" :rows="8" :n="1" /> <code>posix_acl_entry</code>: <code>e_tag</code> – тип записи, <code>e_perm</code> – триплет прав доступа; объединение <code>e_uid</code>/<code>e_gid</code> хранит квалификатор именованного пользователя или группы</div>
<div><CodeCallout target="acl-struct" :line="12" :rows="4" :n="2" /> <code>a_refcount</code> учитывает владельцев объекта, <code>a_count</code> – число записей; <code>a_rcu</code> поддерживает отложенное освобождение после RCU-чтения</div>
<div><CodeCallout target="acl-struct" :line="17" :n="3" /> <code>a_entries[]</code> – динамический массив: записи размещены непосредственно за заголовком; <code>__counted_by(a_count)</code> связывает его границу со счётчиком</div>
<div><CodeCallout target="acl-struct" :line="20" :rows="2" :n="4" /> <code>FOREACH_ACL_ENTRY</code> проходит массив от <code>a_entries</code> до <code>a_entries + a_count</code>; этот макрос использует <code>posix_acl_permission()</code></div>
<div class="p-2 border-l-4 border-sky-500 bg-sky-500/10">
Единое выделение памяти: <code>struct_size(acl, a_entries, count)</code> – заголовок и <code>count</code> записей.
</div>
</div>
</div>

<Refs ids="linux-kernel man-acl" />

<!--
Сначала рассматриваем представление списка, которое дальше встретится во всех
функциях раздела. Одна запись содержит тип тега, права и, для именованных
пользователя или группы, внутренний идентификатор kuid_t или kgid_t. Для
ACL_USER_OBJ, ACL_GROUP_OBJ, ACL_OTHER и ACL_MASK квалификатор не используется.
Сам список разделяемый: счётчик ссылок управляет временем жизни, а RCU позволяет
читать объект без блокировки и откладывает освобождение до завершения чтений.
Гибкий массив размещает записи в том же выделении памяти, что и заголовок;
a_count задаёт его логический размер, а макрос FOREACH_ACL_ENTRY – границы
перебора. Следующий слайд показывает, откуда этот объект получает check_acl.
-->

---

# check_acl() → get_inode_acl()

<div class="text-xs mt-1">
<code>check_acl()</code> получает ACL и передаёт его в <code>posix_acl_permission()</code>;
<code>get_inode_acl()</code> возвращает список из кеша либо запрашивает его у файловой системы и обновляет кеш.
</div>

<div class="grid grid-cols-[1fr_1fr] gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/namei-check-acl.c" title="fs/namei.c · check_acl()" tag="Linux v7.3" fontSize="0.4rem">
  <TCallout :line="7" :col="9" :span="61" :rows="8" :n="1" />
  <TCallout :line="17" :col="9" :span="66" :rows="8" :n="2" />
  <TCallout :line="27" :col="9" :span="15" :n="3" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L374">fs/namei.c#L374–401</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/posix_acl.c#L121">fs/posix_acl.c#L121–193</a>.
</div>

</div>
<div>

<CodeSnippet src="snippets/posix-acl-get.c" title="fs/posix_acl.c · __get_acl() → get_inode_acl()" tag="Linux v7.3" fontSize="0.36rem" collapse="6-14,20-34,35-42,52-59,60-62" height="205px" maxHeight="205px">
  <TCallout :line="15" :col="9" :span="34" :rows="3" :n="4" />
  <TCallout :line="43" :col="9" :span="61" :rows="9" :n="5" />
  <TCallout :line="63" :col="9" :span="46" :rows="5" :n="6" />
</CodeSnippet>

<div class="text-[0.65rem] leading-snug mt-1 space-y-1">
<div><span class="co-ball">1</span> RCU-путь использует только кеш; отсутствие списка → <code>−EAGAIN</code>, незаполненный кеш → <code>−ECHILD</code></div>
<div><span class="co-ball">2</span> обычный путь получает <code>ACL_TYPE_ACCESS</code> через <code>get_inode_acl()</code> и освобождает его после проверки</div>
<div><span class="co-ball">3</span> <code>−EAGAIN</code> возвращает <code>acl_permission_check()</code> к триплетам группы и остальных</div>
<div><span class="co-ball">4</span> заполненный кеш возвращается без обращения к файловой системе</div>
<div><span class="co-ball">5</span> метод <code>get_acl</code> или <code>get_inode_acl</code> конкретной FS загружает список</div>
<div><span class="co-ball">6</span> полученный список сохраняется в кеше и возвращается вызывающей стороне</div>
</div>

</div>
</div>

<Refs ids="linux-kernel man-acl" />

<!--
В разделе 2.8 acl_permission_check вызывал check_acl, но сама проверка списка
была свёрнута. Теперь виден путь получения списка. В RCU-режиме разрешено
использовать только закешированный ACL: обращение к файловой системе могло бы
блокироваться, поэтому при незаполненном кеше возвращается ECHILD и VFS повторяет
операцию в обычном режиме. В обычном режиме get_inode_acl сначала проверяет кеш,
а при промахе вызывает метод get_acl или get_inode_acl конкретной файловой системы.
Полученный список кешируется; sentinel и cmpxchg разрешают гонку параллельных
обращений к кешу. Следующий слайд отдельно раскрывает алгоритм проверки списка.
-->

---

# posix_acl_permission(): шесть шагов алгоритма

<div class="text-xs mt-1">
Нумерация повторяет алгоритм раздела 6.2. Функция возвращает <code>0</code> при разрешении и <code>−EACCES</code> при отказе; выноски в пояснениях прокручивают листинг к соответствующей проверке.
</div>

<div class="grid grid-cols-[0.95fr_1.05fr] gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/posix-acl-permission.c" title="fs/posix_acl.c · posix_acl_permission()" tag="Linux v7.3" fontSize="0.38rem" calloutId="acl-steps" height="335px" maxHeight="335px">
  <TCallout :line="15" :col="25" :span="18" :n="2" />
  <TCallout :line="21" :col="25" :span="14" :n="3" />
  <TCallout :line="27" :col="25" :span="19" :n="4" />
  <TCallout :line="35" :col="25" :span="15" :n="5" />
  <TCallout :line="46" :col="25" :span="15" :n="6" />
</CodeSnippet>

</div>
<div class="text-[0.68rem] leading-snug mt-1 space-y-1.5">
<div><CodeCallout target="acl-steps" :line="15" :n="2" /> <b><code>ACL_USER_OBJ</code>:</b> FSUID равен владельцу файла → <code>check_perm</code> без маски; результат окончателен</div>
<div><CodeCallout target="acl-steps" :line="21" :n="3" /> <b><code>ACL_USER</code>:</b> FSUID равен квалификатору записи → <code>mask</code>; эффективные права – <code>ACL_USER ∧ ACL_MASK</code>, результат окончателен</div>
<div><CodeCallout target="acl-steps" :line="27" :n="4" /> <b><code>ACL_GROUP_OBJ</code>:</b> группа файла входит в группы процесса; при достаточных правах → <code>mask</code>, иначе <code>found = 1</code> и перебор продолжается</div>
<div><CodeCallout target="acl-steps" :line="35" :n="5" /> <b><code>ACL_GROUP</code>:</b> перебираются именованные группы процесса; первая запись со всеми запрошенными правами → <code>mask</code>. Если ни одна не даёт их, <code>found</code> приводит к отказу на <code>ACL_OTHER</code></div>
<div><CodeCallout target="acl-steps" :line="46" :n="6" /> <b><code>ACL_OTHER</code>:</b> только при <code>found = 0</code> выполняется <code>check_perm</code> без маски; иначе возвращается <code>−EACCES</code></div>
<div class="p-1.5 border-l-4 border-amber-500 bg-amber-500/10">
Для шага 1 (привилегированный процесс) при запросе <code>MAY_EXEC</code> требуется <code>x</code> хотя бы в одной записи ACL; <code>mask</code> обслуживает шаги 3–5, <code>check_perm</code> – шаги 2 и 6.
</div>
</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/posix_acl.c#L380">fs/posix_acl.c#L380–449</a>.
</div>

<Refs ids="linux-kernel man-acl" />

<!--
Выноски 2–6 связывают шесть шагов раздела 6.2 с конкретными ветвями функции.
Шаг 1 намеренно не отмечен в листинге: capabilities проверяются не здесь, а в
generic_permission после отказа DAC/ACL. Владелец и именованный пользователь
завершают проверку на первой подходящей по субъекту записи. Для групп переменная
found запоминает совпадение по субъекту; если ни одна групповая запись не дала
все запрошенные биты, ACL_OTHER уже не может разрешить доступ. Метка mask
применяет маску к классу группы, check_perm – к владельцу и остальным. Листинг
изначально полностью развёрнут; фиксированная высота включает прокрутку, а
выноски в правой колонке автоматически показывают нужные строки.
-->

---

# ACL: методы set_acl и наследование

<div class="text-xs mt-1">
<b>Назначение:</b> <code>set_posix_acl()</code> — общие проверки и запись через метод FS; <code>posix_acl_create()</code> — независимый ACL нового объекта из default-списка с учётом <code>mode</code> и <code>umask</code>.
</div>

<div class="grid grid-cols-[0.9fr_1.1fr] gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/posix-acl-set.c" title="fs/posix_acl.c · set_posix_acl()" tag="Linux v7.3" fontSize="0.4rem">
  <TCallout :line="14" :col="9" :span="42" :n="1" />
  <TCallout :line="17" :col="9" :span="63" :rows="5" :n="2" />
  <TCallout :line="22" :col="9" :span="54" :n="3" />
</CodeSnippet>

<div class="text-xs mt-2 space-y-1.5">
<div><span class="co-ball">1</span> изменять ACL может владелец inode или процесс с <code>CAP_FOWNER</code></div>
<div><span class="co-ball">2</span> <code>posix_acl_valid()</code> проверяет порядок записей, обязательные элементы и отображения UID/GID</div>
<div><span class="co-ball">3</span> запись выполняет <code>inode_operations.set_acl</code> конкретной FS</div>
</div>

<div class="text-xs opacity-70">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/posix_acl.c#L640">fs/posix_acl.c#L640–688</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/posix_acl.c#L939">#L939–961</a>.
</div>

</div>
<div>

<CodeSnippet src="snippets/posix-acl-create.c" title="fs/posix_acl.c · posix_acl_create()" tag="Linux v7.3" fontSize="0.38rem" collapse="5-14,20-23,30-37,43-44" height="228px" maxHeight="228px">
  <TCallout :line="15" :col="9" :span="41" :n="4" />
  <TCallout :line="16" :col="9" :span="37" :rows="3" :n="5" />
  <TCallout :line="24" :col="9" :span="37" :rows="3" :n="6" />
  <TCallout :line="28" :col="9" :span="41" :n="7" />
  <TCallout :line="38" :col="9" :span="29" :rows="3" :n="8" />
</CodeSnippet>

<div class="text-xs mt-1 space-y-1">
<div><span class="co-ball">4</span> читается <code>ACL_TYPE_DEFAULT</code> родительского каталога</div>
<div><span class="co-ball">5</span> без default-списка применяется <code>current_umask()</code></div>
<div><span class="co-ball">6</span> default-список <b>клонируется</b>, а не связывается с родителем</div>
<div><span class="co-ball">7</span> <code>posix_acl_create_masq()</code> ограничивает копию аргументом <code>mode</code></div>
<div><span class="co-ball">8</span> только подкаталог дополнительно наследует сам default-список</div>
</div>

<div class="mt-0.5 p-1 border-l-4 border-sky-500 bg-sky-500/10 text-[0.65rem] leading-snug">
<code>setfacl</code> → <code>acl_set_file()</code> → <code>setxattr()</code> → <code>do_setxattr()</code> → <code>do_set_acl()</code> → <code>vfs_set_acl()</code> → <code>set_posix_acl()</code>.
</div>

</div>
</div>

<Refs ids="linux-kernel man-acl man-setfacl" />

<!--
setfacl через acl_set_file() библиотеки libacl вызывает setxattr(), однако имена
system.posix_acl_* перехватываются do_setxattr и направляются в do_set_acl. vfs_set_acl выполняет
общие проверки записи и LSM-хуки, после чего set_posix_acl проверяет поддержку
ACL, тип объекта, владение и корректность списка. Фактическую запись делает
set_acl файловой системы. При создании posix_acl_create получает default ACL
каталога. Если его нет, применяется umask; если есть, список клонируется и
posix_acl_create_masq ограничивает копию запрошенным mode. Клонирование
объясняет независимость последующих изменений, а присваивание default_acl
только для каталога – продолжение наследования вниз по иерархии. Связь chmod с
ACL_MASK реализуется отдельно через posix_acl_chmod и __posix_acl_chmod_masq.
-->

---
layout: section
---

# 7. Linux Capabilities

<SectionTOC prefix="7" :current="1" :items="[
  'Назначение и терминология',
  'Наборы процесса и файла',
  'Файловые capabilities и execve()',
  'UID 0 и область действия',
  'Диагностика и безопасное применение',
]" />

---

# Capabilities разделяют полномочия root на отдельные проверки

<div>

**Linux capabilities** – отдельные единицы полномочий суперпользователя, которые
ядро проверяет при выполнении конкретных операций. Вместо подхода «всё или
ничего» программа получает только необходимые capabilities и по-прежнему
подчиняется обычным правам доступа своей учётной записи
(<Man p="capabilities(7)" />).
</div>

<div class="grid grid-cols-2 gap-4 mt-3">
<div class="p-3 text-xs border-l-4 border-red-500 bg-red-500/10">
<b>Классическая модель</b>
<ul class="mt-1">
<li>непривилегированный процесс – проверки UID/GID;</li>
<li>эффективный UID 0 – обход большинства проверок;</li>
<li>setuid-root передаёт сразу широкий набор полномочий.</li>
</ul>
</div>
<div class="p-3 text-xs border-l-4 border-teal-500 bg-teal-500/10">
<b>Модель Linux</b>
<ul class="mt-1">
<li>полномочия назначаются независимо друг от друга;</li>
<li>действие требует конкретной capability в effective-наборе;</li>
<li>программа может сохранить ненулевой UID и обычные права доступа.</li>
</ul>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<b>Терминология.</b> В русских переводах встречаются «привилегии» и
«возможности». В этом разделе фиксируем исходные термины <b>capability</b>
(единственное число) и <b>capabilities</b> (множественное), чтобы отличать
механизм Linux от других видов привилегий. Capabilities – атрибуты <b>потока</b>;
«процесс» далее используется для краткости в однопоточных примерах.
</div>

<Refs ids="kerrisk-tlpi man-capabilities" />

<!--
Центральный вывод раздела: capabilities уменьшают объём полномочий, необходимых
программе, но не заменяют DAC/ACL и другие проверки. Kerrisk, 39.1–39.2: одна
привилегированная операция, например изменение системного времени, в классической
модели требовала effective UID 0 и неявно открывала множество других возможностей.
Linux делит эти полномочия на отдельные проверяемые единицы. Механизм основан на
отозванном проекте POSIX.1e, но не входит в действующий POSIX. Важно не уравнивать
UID 0 и capability: в ядре проверяются конкретные права. Особые правила UID 0 при
execve разбираются в разделе 7.4. Capabilities относятся к потоку; «процесс» на
слайдах – упрощение для однопоточных примеров. Термины capability/capabilities
намеренно не заменяются словами «привилегия» и «возможность».
-->

---

# Одна задача требует лишь небольшого подмножества capabilities

<div class="t-table text-xs mt-3">

| Задача | Capability | Что именно разрешается |
|---|---|---|
| Веб-служба слушает порт 81 или 443 | `CAP_NET_BIND_SERVICE` | bind к защищённому порту, а не администрирование сети |
| Программа резервного копирования читает чужие файлы | `CAP_DAC_READ_SEARCH` | обход проверок чтения и поиска в каталогах, но не записи |
| Диагностический инструмент создаёт raw socket | `CAP_NET_RAW` | создание raw/packet sockets, включая отправку пакетов |
| Программа изменяет системные часы | `CAP_SYS_TIME` | изменение системного и аппаратного времени |
| Утилита изменяет владельца файла | `CAP_CHOWN` | изменение UID/GID файла за пределами обычных прав владельца |

</div>

<div class="grid grid-cols-2 gap-4 mt-4">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<b>Принцип минимальной привилегии</b><br/>
Вместо setuid-root выбирают capability, соответствующую конкретной проверке ядра.
Обычный доступ к файлам процесса при этом определяется его UID/GID и DAC/ACL.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Capabilities имеют разную ширину</b><br/>
<code>CAP_NET_BIND_SERVICE</code> относительно узка, а
<code>CAP_SYS_ADMIN</code> объединяет множество операций. Количество выданных
битов само по себе не измеряет риск.
</div>
</div>

<Refs ids="kerrisk-tlpi man-capabilities capabilities-review" />

<!--
Kerrisk начинает главу с задачи изменения системного времени: обычному date
нужна только CAP_SYS_TIME, тогда как setuid-root добавляет ненужные полномочия.
На слайде приведены пять типичных классов задач, но полный список находится в
capabilities(7); он меняется с развитием ядра. CAP_NET_RAW разрешает как приём,
так и отправку raw datagrams, поэтому не сводится к пассивному наблюдению.
CAP_DAC_READ_SEARCH не даёт общего обхода записи; CAP_DAC_OVERRIDE шире.
Следующие две демонстрации показывают сетевой и файловый примеры до формального
введения наборов. Изменять часы учебной ВМ в лекции не требуется.
-->

---

# Вводное демо: одна capability разрешает bind без UID 0

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/18-capabilities-file.txt" section="1" lines="3-11" title="Обычный executable · без file capabilities" fontSize="0.38rem">
  <TCallout :line="2" :col="1" :span="35" :n="1" />
  <TCallout :line="5" :col="1" :span="28" :n="2" />
  <TCallout :line="9" :col="1" :span="48" :n="3" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/18-capabilities-file.txt" section="3" lines="1-4,12-20" title="cap_net_bind_service=ep · тот же пользователь" fontSize="0.38rem">
  <TCallout :line="1" :col="1" :span="72" :n="4" />
  <TCallout :line="6" :col="1" :span="35" :n="1" />
  <TCallout :line="9" :col="1" :span="28" :n="5" />
  <TCallout :line="13" :col="1" :span="32" :n="6" />
</TerminalCapture>

</div>
</div>

<div class="mt-3 grid grid-cols-3 gap-3 text-xs">
<div><span class="co-ball">1</span> real и effective UID остаются равными 1001</div>
<div><span class="co-ball">2–3</span> без capability в effective-наборе <code>bind()</code> возвращает <code>EACCES</code></div>
<div><span class="co-ball">4–6</span> <code>setcap</code> назначает одну capability; <code>0x400</code> в effective разрешает bind</div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
Программа получила право bind к защищённым портам, но не стала владельцем
файлов root и не получила остальные полномочия суперпользователя.
</div>

<SrcRef>
См. <code>demos/18-capabilities-file.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-capabilities man-proc-status" />

<!--
Сначала обратить внимание на задачу, а не на формулу: служба должна слушать порт
81. На стенде ip_unprivileged_port_start=1024, поэтому обычный UID 1001 получает
Permission denied. Администратор назначает root-owned исполняемому файлу режим
0755 и cap_net_bind_service=ep. После execve UID не изменился, а CapEff=0x400 –
бит 10, CAP_NET_BIND_SERVICE. Bind успешен. Пока не объяснять вычисление p/e:
это будет сделано после введения process/file capability sets. Утверждение о
непредоставлении остальных полномочий относится к выданному файловому набору;
обычные права UID 1001 сохраняются.
-->

---

# Вводное демо: CAP_DAC_READ_SEARCH даёт чтение без UID 0

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/24-capabilities-read.txt" section="1" title="root:root 0600 · обычный запуск" fontSize="0.36rem">
  <TCallout :line="2" :col="1" :span="70" :n="1" />
  <TCallout :line="7" :col="1" :span="46" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/24-capabilities-read.txt" section="2" title="cap_dac_read_search=ep · чтение разрешено" fontSize="0.38rem">
  <TCallout :line="1" :col="1" :span="73" :n="3" />
  <TCallout :line="7" :col="1" :span="72" :n="4" />
</TerminalCapture>

<TerminalCapture src="captures/24-capabilities-read.txt" section="3" title="Другой защищённый файл" fontSize="0.46rem" class="mt-2">
  <TCallout :line="2" :col="1" :span="23" :n="5" />
</TerminalCapture>

</div>
</div>

<div class="mt-3 grid grid-cols-3 gap-3 text-xs">
<div><span class="co-ball">1–2</span> владелец root и режим <code>0600</code> запрещают чтение обычному пользователю</div>
<div><span class="co-ball">3–4</span> capability назначена небольшому native reader; UID остаётся 1001</div>
<div><span class="co-ball">5</span> тот же процесс может прочитать и второй файл с аналогичными ограничениями</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Linux capability – <b>не object capability</b>: это бит полномочия на класс
операций, а не неподделываемая ссылка на один файл.
<code>CAP_DAC_READ_SEARCH</code> не предоставляет общего обхода проверок записи.
</div>

<SrcRef>
См. <code>demos/24-capabilities-read.sh</code> · <code>src/read_protected.c</code>.
</SrcRef>
<Refs ids="kerrisk-tlpi man-capabilities capabilities-review" />

<!--
Все читаемые строки искусственные; файлы /etc/shadow и реальные ключи в
демонстрации не используются. Небольшая программа read_protected открывает файл
только O_RDONLY. Сначала root-owned файл 0600 недоступен. Затем администратор
назначает reader cap_dac_read_search=ep; effective UID остаётся 1001, а чтение
успешно. Третья секция показывает второй root-owned файл: capability не содержит
его имени и потому действует на класс операций в области соответствующего user
namespace. В терминологии безопасности object capability – другая модель:
неподделываемый указатель на конкретный объект вместе с правом на него. Узкий
broker или заранее открытый descriptor может ограничить доступ сильнее, чем
CAP_DAC_READ_SEARCH. В полном сценарии setcap -r удаляет атрибут, после чего
обычный запуск снова получает EACCES.
-->

---

# Capability – дополнительная проверка, а не самостоятельная политика

<BlockFlow size="0.43rem" class="mt-3" :blocks="[
  { head: 'inode_permission()', mono: true, sub: 'точка проверки VFS', flex: 1.25 },
  { head: 'DAC / POSIX ACL', sub: 'generic_permission()', mono: true, flex: 1.15 },
  { head: 'security_capable()', mono: true, fill: 'accent', sub: 'fallback после −EACCES; LSM capable', flex: 1.4 },
  { head: 'device cgroup', sub: 'для устройств', flex: 0.9 },
  { head: 'security_inode_permission()', mono: true, fill: 'dark', sub: 'поздняя LSM-проверка', flex: 1.55 },
]" />

<div class="grid grid-cols-2 gap-4 mt-4">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Когда capability меняет результат</b><br/>
В <code>generic_permission()</code> сначала проверяются триплеты и ACL. При
<code>−EACCES</code> процесс с <code>CAP_DAC_OVERRIDE</code> или, для отдельных
операций, <code>CAP_DAC_READ_SEARCH</code> может получить доступ.
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>Когда capability не является решающей</b><br/>
<code>IS_IMMUTABLE()</code> отклоняет запись до вызова DAC. Проверки LSM также
могут запретить операцию. Иной порядок действует и в других путях ядра.
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Схема показывает упрощённый путь <code>inode_permission()</code>, а не
универсальный порядок всех проверок Linux. Раздел 8 прослеживает конкретные
файловые операции; <code>write()</code> по уже открытому descriptor обычно не
повторяет проверку пути.
</div>

<Refs ids="linux-kernel man-capabilities" />

<!--
Связь с разделом 2: capability не «разрешает файл» сама по себе, а используется
в определённой точке проверки. В generic_permission обычные правила идут первыми,
capability fallback вычисляется после отказа. Сам fallback вызывает
security_capable и LSM-хук capable. Immutable проверяется в inode_permission до
DAC, поэтому CAP_DAC_OVERRIDE его не обходит. После do_inode_permission выполняются
device cgroup и отдельный LSM-хук security_inode_permission. Не распространять этот
порядок на остальные операции ядра и на read/write по уже открытому descriptor.
-->

---
layout: section
---

# 7. Linux Capabilities

<SectionTOC prefix="7" :current="2" :items="[
  'Назначение и терминология',
  'Наборы процесса и файла',
  'Файловые capabilities и execve()',
  'UID 0 и область действия',
  'Диагностика и безопасное применение',
]" />

---

# Пять наборов описывают текущие и будущие привилегии потока

<div class="grid grid-cols-[1.2fr_1fr] gap-4 mt-2 items-start">
<div class="t-table text-xs">

| Набор | Роль |
|---|---|
| **permitted** | верхняя граница capabilities, которые поток может использовать |
| **effective** | capabilities, действующие при проверках прямо сейчас |
| **inheritable** | capabilities, которые могут быть сохранены через `execve()` по правилам файла |
| **bounding** | маскирует вклад `F(permitted)` при `execve()` и ограничивает пополнение inheritable через `capset()` |
| **ambient** | capabilities, сохраняемые при исполнении непривилегированной программы |

</div>
<div>

<CodeSnippet src="snippets/cred-capabilities.h" title="include/linux/cred.h · struct cred" tag="Linux v7.3" fontSize="0.38rem">
  <TCallout :line="3" :col="9" :span="62" :n="1" />
  <TCallout :line="7" :col="9" :span="84" :n="2" />
</CodeSnippet>

<div class="text-xs mt-2 space-y-1">
<div><span class="co-ball">1</span> при проверке ядро читает <code>cap_effective</code></div>
<div><span class="co-ball">2</span> <code>user_ns</code> задаёт пространство, относительно которого действуют credentials</div>
</div>

</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Effective ⊆ permitted</b>. <code>fork()</code> копирует наборы потока, а
<code>execve()</code> заново вычисляет permitted и effective. Bounding не
маскирует вклады inheritable и ambient; inheritable, bounding и ambient не
являются текущими разрешениями сами по себе. Дополнительный инвариант:
<code>ambient ⊆ permitted ∩ inheritable</code>.
</div>

<Refs ids="man-capabilities linux-kernel" />

<!--
Пять наборов нельзя пересказывать как пять одинаковых списков прав. Effective
используется при проверке, permitted ограничивает effective. Bounding маскирует
только файловый permitted-вклад при execve, а не вклады inheritable и ambient;
через capset bounding дополнительно ограничивает пополнение inheritable. Ambient
сохраняется при execve непривилегированной программы и подчинён инварианту
ambient ⊆ permitted ∩ inheritable. Capabilities относятся к потоку и хранятся в
struct cred вместе с UID/GID. Поле user_ns связывает credentials с пространством
имён; область действия будет рассмотрена в разделе 7.4.
-->

---

# Наборы видны в /proc, а изменяются через capset() и prctl()

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<div class="t-table text-xs">

| Поле `/proc/<pid>/status` | Набор |
|---|---|
| `CapInh` | inheritable |
| `CapPrm` | permitted |
| `CapEff` | effective |
| `CapBnd` | bounding |
| `CapAmb` | ambient |
| `NoNewPrivs` | запрет получения новых привилегий при `execve()` |

</div>

<div class="mt-2 text-xs">
<Man p="capget(2)" /> читает, а <Man p="capset(2)" /> изменяет наборы
<b>permitted, effective, inheritable</b>. <Man p="prctl(2)" /> управляет
<b>bounding, ambient</b> и <code>no_new_privs</code>. Для диагностики удобны
<Man p="capsh(1)" /> и <Man p="proc_pid_status(5)" />.
</div>

</div>
<div>

<TerminalCapture title="bob@srv · чтение credentials" content="$ grep -E '^(Cap|NoNewPrivs)' /proc/$$/status&#10;CapInh: 0000000000000000&#10;CapPrm: 0000000000000000&#10;CapEff: 0000000000000000&#10;CapBnd: 000001ffffffffff&#10;CapAmb: 0000000000000000&#10;NoNewPrivs: 0&#10;$ capsh --decode=0000000000000002&#10;0x0000000000000002=cap_dac_override" fontSize="0.48rem" />

<CodeSnippet src="snippets/proc-cap-status.c" title="fs/proc/array.c · формирование полей" tag="Linux v7.3" fontSize="0.36rem" class="mt-2" />

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Шестнадцатеричные значения – битовые маски. <code>CapEff = 0</code> означает,
что ни одна capability не действует сейчас. <code>/proc/&lt;pid&gt;/status</code>
показывает главный поток; остальные – в <code>/proc/&lt;pid&gt;/task/&lt;tid&gt;/status</code>.
</div>

<Refs ids="man-capget man-prctl man-capsh man-proc-status linux-kernel" />

<!--
Сначала сопоставить поля /proc с пятью наборами, затем показать практический
способ чтения. capget/capset работают только с permitted, effective и inheritable;
capset на современном ядре изменяет только вызывающий поток. Bounding и ambient
изменяются операциями PR_CAPBSET_DROP и PR_CAP_AMBIENT, no_new_privs – операцией
PR_SET_NO_NEW_PRIVS. Для демонстрации достаточно capsh, поэтому libcap-dev не
требуется. NoNewPrivs – связанный атрибут, а не шестой набор capabilities. Поле
CapBnd само по себе не предоставляет текущих полномочий. Код fs/proc/array.c
подтверждает прямое чтение полей из struct cred.
-->

---

# Демо 16: наборы процесса и декодирование маски

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/17-capabilities-process.txt" section="1" title="ossec-bob@srv · обычный пользователь" fontSize="0.38rem">
  <TCallout :line="11" :col="1" :span="28" :n="1" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/17-capabilities-process.txt" section="2" title="root@srv · привилегированный процесс" fontSize="0.39rem">
  <TCallout :line="4" :col="1" :span="28" :n="2" />
</TerminalCapture>

<TerminalCapture src="captures/17-capabilities-process.txt" section="3" title="capsh · бит 1" fontSize="0.46rem" class="mt-2">
  <TCallout :line="3" :col="1" :span="37" :n="3" />
</TerminalCapture>

</div>
</div>

<div class="mt-2 grid grid-cols-3 gap-3 text-xs">
<div><span class="co-ball">1</span> у обычного пользователя effective-набор пуст</div>
<div><span class="co-ball">2</span> у root заполнены permitted и effective</div>
<div><span class="co-ball">3</span> <code>capsh</code> переводит маску в имена capabilities</div>
</div>

<SrcRef>
См. <code>demos/17-capabilities-process.sh</code>.
</SrcRef>

<Refs ids="man-capsh man-proc-status man-capabilities" />

<!--
Демонстрация выполнена на Ubuntu Server 26.04.1. У обычного пользователя
CapInh/Prm/Eff/Amb равны нулю, но CapBnd содержит полный набор: это ограничение
будущего роста, а не текущие права. У root permitted и effective заполнены в
результате особых правил UID 0 при execve; они будут рассмотрены в разделе 7.4.
Последняя команда декодирует бит 1 как CAP_DAC_OVERRIDE. capsh также показывает
securebits и no-new-privs; подробно no_new_privs появится в следующей демонстрации.
-->

---
layout: section
---

# 7. Linux Capabilities

<SectionTOC prefix="7" :current="3" :items="[
  'Назначение и терминология',
  'Наборы процесса и файла',
  'Файловые capabilities и execve()',
  'UID 0 и область действия',
  'Диагностика и безопасное применение',
]" />

---

# Файловые capabilities назначают привилегии при execve(), а не при open()

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<div>
Исполняемому файлу назначают наборы <b>permitted</b>, <b>inheritable</b> и
однобитовый признак <b>effective</b>. Они хранятся в расширенном атрибуте
<code>security.capability</code> и участвуют в построении новых credentials при
<Man p="execve(2)" />. Для записи атрибута требуется <code>CAP_SETFCAP</code>.
</div>

<div class="t-table text-xs mt-3">

| Обозначение | Значение |
|---|---|
| `F(permitted)` | capabilities, которые файл может добавить в permitted |
| `F(inheritable)` | ограничение вклада inheritable-набора потока |
| `F(effective)` | если установлен, новый effective равен новому permitted |

</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<code>=ep</code> удобен программе, <b>не знающей о capabilities</b>: permitted
сразу становится effective. <b>Capability-aware</b> программа может получить
<code>=p</code> и включать capability сама. Атрибут является двоичной
версионированной структурой и принадлежит <b>inode</b>, а не учётной записи:
capability получает субъект, который может выполнить файл, если другие
ограничения не препятствуют этому.
</div>

</div>
<div>

<TerminalCapture src="captures/12-xattr.txt" section="2" title="bob@srv · setcap и security.capability" fontSize="0.55rem" padBottom="0.4em">
  <TCallout :line="2" :col="3" :span="44" :n="1" />
  <TCallout :line="7" :col="1" :span="50" :n="2" />
</TerminalCapture>

<div class="mt-1 space-y-1.5 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div><span class="co-ball">1</span> <code>setcap</code> назначает <code>cap_net_bind_service</code> в permitted и effective</div>
<div><span class="co-ball">2</span> <code>getfattr</code> выводит двоичное значение xattr в base64</div>
</div>

</div>
</div>

<SrcRef>
См. <code>demos/12-xattr.sh</code>.
</SrcRef>

<Refs ids="kerrisk-tlpi man-capabilities man-xattr man-execve" />

<!--
Файловая capability начинает действовать при построении нового исполняемого
образа в execve, а не при простом чтении или открытии файла. Обозначения F()
относятся к файлу, P() – к потоку до execve, P'() – после него. Атрибут
security.capability уже показан в разделе 5; здесь раскрывается его семантика.
Значение base64 – представление двоичного xattr утилитой getfattr, а не физическая
раскладка данных на диске. Для записи нужна CAP_SETFCAP в соответствующем user
namespace. Атрибут принадлежит inode и разделяется жёсткими ссылками. Версия 2
содержит только маски; версия 3 дополнительно записывает root UID пространства
имён, поэтому namespaced file capabilities действуют лишь в соответствующем user
namespace и его потомках. Возможность выполнить файл, а не владение им, определяет
круг потенциальных получателей; bounding, no_new_privs, nosuid, namespace и LSM
могут ограничить результат. При установке capabilities в эксплуатируемой системе
исполняемый файл должен принадлежать root и быть недоступным для записи
непривилегированным пользователям.
-->

---

# execve() вычисляет новые наборы из старых credentials и файла

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<CodeSnippet lang="text" :numbers="false" title="capabilities(7) · преобразование наборов" fontSize="0.5rem" code="P'(ambient)     = privileged(file) ? ∅ : P(ambient)
P'(permitted)   = (P(inheritable) ∩ F(inheritable))
                ∪ (F(permitted) ∩ P(bounding))
                ∪ P'(ambient)
P'(effective)   = F(effective) ? P'(permitted) : P'(ambient)
P'(inheritable) = P(inheritable)
P'(bounding)    = P(bounding)" />

</div>
<div class="text-xs">

<ul class="space-y-1.5">
<li><code>P()</code> – набор потока <b>до</b> <code>execve()</code>;</li>
<li><code>P'()</code> – набор потока <b>после</b> <code>execve()</code>;</li>
<li><code>F()</code> – файловый набор;</li>
<li><code>∩</code> – пересечение, <code>∪</code> – объединение;</li>
<li><code>privileged(file)</code> – файл с capabilities или setid-переходом.</li>
</ul>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Bounding и inheritable сохраняются; permitted объединяет три источника. При
<code>F(effective)=1</code> новый effective равен permitted, иначе – только ambient.
</div>

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Формулы описывают обычный переход без особых правил UID 0/securebits и без
дополнительных ограничений <code>no_new_privs</code>, <code>nosuid</code> или
<code>ptrace</code>. Если <code>F(effective)=1</code>, но вычисленный
<code>P'(permitted)</code> не содержит все <code>F(permitted)</code> – обычно
из-за bounding, – <code>execve()</code> завершается с <code>EPERM</code>:
программа без поддержки capabilities не должна незаметно получить неполный набор.
</div>

<Refs ids="kerrisk-tlpi man-capabilities man-execve" />

<!--
Формулы дословно следуют capabilities(7), только & и | записаны как пересечение
и объединение. ambient обнуляется для privileged-файла; permitted получает вклад
inheritable, файлового permitted с учётом bounding и нового ambient. Effective
равен permitted при F(effective), иначе ambient. Inheritable и bounding не
меняются. Формулы не отменяют последующие проверки доступа и LSM. Особые правила
UID 0 и securebits разбираются в разделе 7.4. При privilege-gaining exec флаг
no_new_privs дополнительно пересекает новый permitted со старым; nosuid может
привести к игнорированию файловых capabilities, а небезопасный ptrace – к
ограничению роста привилегий. Отдельно подчеркнуть safety check для программы без
поддержки capabilities: при установленном файловом effective-бите отсутствие
части F(permitted) в вычисленном P'(permitted) приводит к EPERM ещё на execve.
Обычная причина – bounding, однако вклад inheritable тоже учитывается. Инвариант
ambient ⊆ permitted ∩ inheritable сохраняется.
-->

---

# cap_bprm_creds_from_file() строит credentials нового образа

<div class="grid grid-cols-[1.25fr_1fr] gap-3 mt-1 items-start">
<div>

<CodeSnippet src="snippets/commoncap-exec.c" title="security/commoncap.c · cap_bprm_creds_from_file()" tag="Linux v7.3" fontSize="0.29rem" collapse="2-12,21-29,31-36,38-40,42-45,47-51" maxHeight="330px">
  <TCallout :line="13" :col="9" :span="57" :n="1" />
  <TCallout :line="19" :col="9" :span="72" :n="2" />
  <TCallout :line="30" :col="17" :span="45" :n="3" />
  <TCallout :line="46" :col="9" :span="77" :n="4" />
  <TCallout :line="52" :col="9" :rows="4" :span="49" :n="5" />
</CodeSnippet>

</div>
<div class="text-[0.65rem] leading-snug">
<div class="space-y-1.5">
<div><span class="co-ball">1</span> <code>get_file_caps()</code> читает файловые capabilities</div>
<div><span class="co-ball">2</span> отдельная функция применяет особые правила root</div>
<div><span class="co-ball">3</span> <code>NO_NEW_PRIVS</code> ограничивает рост привилегий</div>
<div><span class="co-ball">4</span> permitted объединяется с вычисленным ambient</div>
<div><span class="co-ball">5</span> effective заполняется из permitted либо ambient</div>
</div>
<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10">
<code>bprm-&gt;cred</code> содержит <b>предлагаемые</b> credentials нового образа;
прежний исполняемый образ не изменяется на месте.
</div>
</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/security/commoncap.c#L919">security/commoncap.c#L919–933, 935–937, 946–961, 966–968, 970–983</a>.
</div>

<Refs ids="linux-kernel man-execve man-capabilities man-prctl" />

<!--
Чтение листинга по выноскам. get_file_caps извлекает F(); handle_privileged_root
учитывает UID 0. При небезопасном exec и NO_NEW_PRIVS permitted пересекается со
старым permitted. File caps/setid очищают ambient, затем permitted объединяется
с новым ambient, а effective вычисляется последним. Свёрнуты комментарии и
вспомогательные присваивания; все выноски находятся на видимых строках. Новый
набор формируется в bprm->cred для будущего образа, а не модифицирует старый
процесс до успешного execve. Подробности audit опущены; особые правила root и
securebits рассматриваются в разделе 7.4.
-->

---

# Демо 17: проверка bind использует effective, а не permitted

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/18-capabilities-file.txt" section="2" lines="8-21" title="cap_net_bind_service=p · permitted без effective" fontSize="0.38rem">
  <TCallout :line="9" :col="1" :span="28" :n="1" />
  <TCallout :line="10" :col="1" :span="28" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/18-capabilities-file.txt" section="3" lines="1-4,12-20" title="cap_net_bind_service=ep · permitted + effective" fontSize="0.38rem">
  <TCallout :line="9" :col="1" :span="28" :n="3" />
  <TCallout :line="13" :col="1" :span="32" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> файл добавляет <code>CAP_NET_BIND_SERVICE</code> в permitted: маска <code>0x400</code></div>
<div><span class="co-ball">2</span> effective пуст, поэтому проверка <code>bind()</code> по-прежнему отклоняется</div>
<div><span class="co-ball">3</span> файловый effective-бит копирует новый permitted в effective</div>
<div><span class="co-ball">4</span> UID остаётся прежним, а bind к порту 81 успешно выполняется</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Программа печатает собственные UID и наборы из <code>/proc/self/status</code>.
Исполняемый файл принадлежит root и имеет режим <code>0755</code>.
</div>

<SrcRef>
См. <code>demos/18-capabilities-file.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-capabilities man-proc-status man-xattr" />

<!--
Демонстрация выполнена на Ubuntu Server 26.04.1; порт 81 на loopback свободен,
net.ipv4.ip_unprivileged_port_start равен 1024. Секция 1 capture показывает отказ
без file capabilities. При cap_net_bind_service=p новый permitted содержит бит 10,
но effective остаётся пустым, потому что файловый effective-бит снят, а ambient
пуст. Вариант ep включает capability в обоих наборах, и bind успешно выполняется.
UID не меняется. Полный xattr показан в секции 3 capture, а разобран ранее в
разделе 5. После компиляции файл передан root:root и лишён записи для пользователя.
-->

---

# Демо 17: no_new_privs предотвращает рост, а не отзывает capabilities

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/18-capabilities-file.txt" section="4" title="setpriv --no-new-privs · флаг до execve" fontSize="0.4rem">
  <TCallout :line="8" :col="1" :span="14" :n="1" />
  <TCallout :line="9" :col="1" :span="38" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/18-capabilities-file.txt" section="5" title="bind_low_port --no-new-privs · флаг после execve" fontSize="0.4rem">
  <TCallout :line="4" :col="1" :rows="2" :span="28" :n="3" />
  <TCallout :line="8" :col="1" :span="14" :n="3" />
  <TCallout :line="9" :col="1" :span="32" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> <code>setpriv</code> устанавливает флаг до исполнения файла</div>
<div><span class="co-ball">2</span> permitted и effective пусты: получить новую capability нельзя</div>
<div><span class="co-ball">3</span> программа сначала получает <code>0x400</code> при <code>execve()</code>, затем сама вызывает <code>prctl()</code></div>
<div><span class="co-ball">4</span> <code>NoNewPrivs=1</code> не очищает effective: bind остаётся успешным</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Флаг наследуется при <code>fork()</code>, сохраняется при <code>execve()</code> и
необратим. Последующий <code>execve()</code> пересчитывает наборы по обычным правилам.
</div>

<SrcRef>
См. <code>demos/18-capabilities-file.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-capabilities man-setpriv man-prctl man-proc-status" />

<!--
В левом случае setpriv устанавливает no_new_privs до execve. Старый permitted
пуст, поэтому пересечение при ограничении роста оставляет пустой набор; bind
отклоняется. В правом случае файл cap_net_bind_service=ep сначала предоставляет
capability, после чего программа вызывает prctl(PR_SET_NO_NEW_PRIVS) и лишь затем
читает status и выполняет bind. NoNewPrivs=1 сосуществует с CapEff=0x400: флаг не
отзывает уже полученные полномочия. Оба процесса имеют UID 1001.
-->

---

# Демо 18: bounding ограничивает file permitted, но не inheritable

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/19-capabilities-bounding.txt" section="2" lines="2-8" title="P(inheritable)=∅ · capability удалена из bounding" fontSize="0.4rem">
  <TCallout :line="4" :col="1" :span="28" :n="1" />
  <TCallout :line="7" :col="1" :span="72" :n="2" />
</TerminalCapture>

<div class="mt-2 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
<code>F(permitted) ∩ P(bounding) = ∅</code>; при файловом effective-бите
<code>execve()</code> отклоняется с <code>EPERM</code>.
</div>

</div>
<div>

<TerminalCapture src="captures/19-capabilities-bounding.txt" section="3" lines="2-15" title="P(inheritable)=0x400 · тот же bounding" fontSize="0.35rem">
  <TCallout :line="1" :col="1" :span="28" :n="3" />
  <TCallout :line="9" :col="1" :rows="2" :span="28" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> маска <code>CapBnd</code> не содержит бит <code>0x400</code></div>
<div><span class="co-ball">2</span> программа не запускается: отказ возникает не в <code>bind()</code>, а в <code>execve()</code></div>
<div><span class="co-ball">3</span> до второго запуска inheritable уже содержит <code>0x400</code></div>
<div><span class="co-ball">4</span> вклад <code>P(inheritable) ∩ F(inheritable)</code> восстанавливает permitted и effective; bounding его не маскирует</div>
</div>

<SrcRef>
См. <code>demos/19-capabilities-bounding.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-capabilities man-setpriv man-capsh man-proc-status" />

<!--
Файл имеет cap_net_bind_service=eip, поэтому разрешены оба пути формирования
permitted. В первом случае inheritable пуст, bounding не содержит capability, и
safety check для capability-dumb binary возвращает EPERM ещё на execve. Во втором
capsh сначала задаёт inheritable, затем удаляет capability из bounding и лишь
после этого меняет UID: порядок опций существенен. Обычный bash сохраняет
inheritable, но очищает permitted/effective. При последующем execve вклад
P(inheritable) ∩ F(inheritable) даёт 0x400 несмотря на тот же CapBnd. В полном
capture сохранены длинные команды setpriv и capsh; на слайде они скрыты фильтром.
-->

---

# Демо 19: привилегированный execve очищает ambient

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/20-capabilities-ambient.txt" section="2" lines="2-9" title="Обычный файл · ambient сохраняется" fontSize="0.39rem">
  <TCallout :line="6" :col="1" :span="28" :n="1" />
  <TCallout :line="8" :col="1" :span="32" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/20-capabilities-ambient.txt" section="3" lines="1-3,5-12" title="Файл с capabilities · ambient очищается" fontSize="0.36rem">
  <TCallout :line="9" :col="1" :span="28" :n="3" />
  <TCallout :line="6" :col="1" :span="28" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> <code>setpriv</code> подготавливает inheritable и ambient перед запуском</div>
<div><span class="co-ball">2</span> непривилегированный файл сохраняет <code>0x400</code> в ambient, permitted и effective; bind успешен</div>
<div><span class="co-ball">3</span> любые file capabilities делают файл привилегированным и очищают ambient</div>
<div><span class="co-ball">4</span> permitted содержит только <code>CAP_DAC_OVERRIDE</code> (<code>0x2</code>), effective пуст; capability для bind отсутствует</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
До запуска соблюдается инвариант <code>ambient ⊆ permitted ∩ inheritable</code>.
При обычном <code>execve()</code> ambient добавляется в permitted и effective.
</div>

<SrcRef>
См. <code>demos/20-capabilities-ambient.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-capabilities man-setpriv man-execve man-proc-status" />

<!--
Секция 1 capture подтверждает отказ без ambient. Затем setpriv привносит
CAP_NET_BIND_SERVICE в inheritable и ambient и запускает обычный файл: после
execve все три набора содержат 0x400. Во втором случае файлу назначена другая
capability, cap_dac_override=p. Наличие любых file capabilities очищает ambient;
permitted вычисляется из файла и содержит 0x2, effective равен очищенному ambient,
то есть нулю. Поэтому bind снова отклоняется. Инвариант ambient ⊆ permitted ∩
inheritable обеспечивается до execve утилитой setpriv.
-->

---
layout: section
---

# 7. Linux Capabilities

<SectionTOC prefix="7" :current="4" :items="[
  'Назначение и терминология',
  'Наборы процесса и файла',
  'Файловые capabilities и execve()',
  'UID 0 и область действия',
  'Диагностика и безопасное применение',
]" />

---

# Особые правила UID 0 сохраняют совместимость с классическим root

<div class="grid grid-cols-[1.05fr_1fr] gap-4 mt-3 items-start">
<div>
После setid-перехода ядро в общем случае условно считает файловые наборы
<b>permitted</b> и <b>inheritable</b> заполненными, если real или effective UID
равен 0. При effective UID 0 также устанавливается файловый effective-бит.

<CodeSnippet lang="text" :numbers="false" title="capabilities(7) · root и setuid-root без file capabilities" fontSize="0.48rem" code="P'(permitted) = P(inheritable) ∪ P(bounding)
P'(effective)  = P'(permitted)" />

<div class="mt-2 text-xs">
Так сохраняется привычное поведение: root и setuid-root получают широкий набор
привилегий, ограниченный bounding и inheritable.
</div>
</div>

<div class="t-table text-xs">

| Ситуация | Правило |
|---|---|
| root выполняет обычный файл | permitted и effective заполняются с учётом bounding |
| setuid-root без file capabilities | те же правила действуют после перехода effective UID к 0 |
| setuid-root с file capabilities | при real UID ≠ 0 используются файловые наборы, а не условно полные |
| `SECBIT_NOROOT` | особое пополнение capabilities для UID 0 отключено |

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>UID 0 не тождественен capability.</b> При смене effective UID с 0 на ненулевой
effective-набор по умолчанию очищается; когда real, effective и saved UID все
становятся ненулевыми, очищаются permitted, effective и ambient. Обратный переход
effective UID к 0 копирует permitted в effective. Флаги <b>securebits</b>
изменяют эти правила совместимости.
</div>

<Refs ids="man-capabilities man-execve man-prctl" />

<!--
Слайд объясняет заполненные CapPrm/CapEff у root в демонстрации 16. Ядро сначала
применяет setid-переход, затем обрабатывает root по особым правилам. Если real или
effective UID равен 0, файловые permitted/inheritable условно считаются полными;
при effective UID 0 файловый effective-бит также считается установленным. Важное
исключение: setuid-root с file capabilities, запущенный субъектом с real UID ≠ 0,
использует именно файловые наборы; они могут быть даже пустыми. SECBIT_NOROOT
отключает особые правила. При смене effective UID с 0 на ненулевой effective-набор
очищается; когда все real/effective/saved UID становятся ненулевыми, очищаются
permitted, effective и ambient, если securebits не изменяют это поведение. Подробные
флаги SECBIT_KEEP_CAPS и SECBIT_NO_SETUID_FIXUP оставить для самостоятельного чтения.
-->

---

# Демо 20: file capabilities ограничивают setuid-root при real UID ≠ 0

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/21-capabilities-uid0.txt" section="1" title="setuid-root · без file capabilities" fontSize="0.36rem">
  <TCallout :line="6" :col="1" :span="29" :n="1" />
  <TCallout :line="8" :col="1" :rows="2" :span="28" :n="2" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/21-capabilities-uid0.txt" section="2" title="setuid-root · cap_net_bind_service=ep" fontSize="0.34rem">
  <TCallout :line="7" :col="1" :span="29" :n="3" />
  <TCallout :line="9" :col="1" :rows="2" :span="28" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> setid-переход: real UID 1001, effective UID 0</div>
<div><span class="co-ball">2</span> без file capabilities срабатывает совместимость: permitted и effective заполнены с учётом bounding</div>
<div><span class="co-ball">3</span> после добавления file capabilities effective UID остаётся равным 0</div>
<div><span class="co-ball">4</span> при real UID ≠ 0 используются файловые наборы: вместо полного набора только <code>0x400</code></div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>UID 0 и полный набор capabilities не тождественны.</b> Исключение для
setuid-root с file capabilities позволяет ограничить привилегии программы.
</div>

<SrcRef>
См. <code>demos/21-capabilities-uid0.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-capabilities man-execve man-proc-status" />

<!--
Оба запуска выполняет ossec-bob с нулевыми inheritable/ambient и полным bounding;
securebits имеют значение по умолчанию. В первом случае root-owned файл имеет режим
4755 и не имеет security.capability: effective UID становится 0, а P'(permitted)=
P(inheritable) ∪ P(bounding) даёт полный набор. Во втором файл остаётся setuid-root,
но получает cap_net_bind_service=ep. Поскольку real UID не равен 0, условно полные
файловые наборы не применяются: effective UID 0 сочетается только с 0x400. Секция 3
показывает ту же file capability без setuid, секция 4 – запуск от real UID 0,
который снова даёт полный набор. Это подтверждает таблицу особых правил UID 0.
-->

---

# Программа включает capability только на время операции

<div class="grid grid-cols-[1.1fr_1fr] gap-4 mt-2 items-start">
<div>

<BlockFlow size="0.5rem" class="mt-2" :blocks="[
  { head: 'cap_get_proc()', mono: true, sub: 'получить P / E / I', flex: 1.05 },
  { head: 'cap_set_flag()', mono: true, sub: 'изменить копию', flex: 1.05 },
  { head: 'cap_set_proc()', mono: true, fill: 'accent', sub: 'применить к потоку', flex: 1.1 },
  { head: 'cap_free()', mono: true, sub: 'освободить объект', flex: 0.9 },
]" />

<div class="mt-3 text-xs">
<Man p="capget(2)" /> и <Man p="capset(2)" /> работают с permitted, effective и
inheritable; <b>libcap</b> предпочтительнее прямого использования syscall ABI.
Изменения применяются к вызывающему потоку.
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<code>P′ ⊆ P</code>: обычный <code>capset()</code> не создаёт новый permitted-бит.
Очистка effective при сохранении permitted – временное отключение; удаление из
permitted ограничивает возможность восстановления до нового подходящего
<code>execve()</code>.
</div>

</div>
<div>

<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
<b>Пример Kerrisk: проверка пароля</b><br/>
Файл получает <code>cap_dac_read_search=p</code>. Программа переводит capability
в effective непосредственно перед чтением <code>shadow</code>, а сразу после
него удаляет все capabilities из всех наборов. Дальнейшая аутентификация
выполняется без дополнительных полномочий.
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>Многопоточность</b><br/>
Один поток может сбросить capability, пока другой её сохраняет. По возможности
снижение полномочий завершают до создания рабочих потоков; для согласованного
изменения POSIX threads libcap предоставляет <b>libpsx</b>.
</div>

<div class="mt-3 text-xs">
Bounding и ambient изменяются через <Man p="prctl(2)" />, а не через классический
трёхнаборный объект <code>cap_t</code>.
</div>

</div>
</div>

<Refs ids="kerrisk-tlpi man-capget man-libcap man-prctl capabilities-review" />

<!--
Kerrisk, 39.7: предпочтителен libcap, поскольку он скрывает версии syscall ABI.
Последовательность cap_get_proc, cap_set_flag, cap_set_proc, cap_free показана как
алгоритм, а не как компилируемый листинг. Правила capset включают P′⊆P и E′⊆P′;
для inheritable действуют дополнительные ограничения I, P, B и CAP_SETPCAP, но они
не нужны для первого объяснения. Пример check_password_caps.c поднимает
CAP_DAC_READ_SEARCH только вокруг getspnam и затем вызывает dropAllCaps. Это
демонстрирует различие capability-aware и capability-dumb программ. В обзоре
дополнительно подчёркнут per-thread характер: имя cap_set_proc историческое и не
гарантирует синхронного изменения всех потоков. libpsx координирует такие изменения.
-->

---

# User namespace определяет область действия capability

<div class="grid grid-cols-2 gap-4 mt-3">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b><code>capable(cap)</code></b><br/>
Эквивалентно <code>ns_capable(&amp;init_user_ns, cap)</code>: проверка относится к
исходному пространству имён пользователей.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b><code>ns_capable(target_ns, cap)</code></b><br/>
Проверка выполняется относительно пространства имён <b>целевого ресурса</b>,
явно переданного вызывающим кодом.
</div>
</div>

<BlockFlow size="0.62rem" class="mt-4" :blocks="[
  { head: 'cred->user_ns', mono: true, sub: 'пространство credentials', flex: 1.25 },
  { head: 'cap_effective', mono: true, fill: 'accent', sub: 'действующий набор', flex: 1.1 },
  { head: 'target_ns', mono: true, sub: 'пространство ресурса', flex: 1.1 },
  { head: '0 / −EPERM', mono: true, fill: 'dark', sub: 'результат cap_capable()', flex: 1.0 },
]" />

<div class="mt-4 p-3 border-l-4 border-red-500 bg-red-500/10">
Capability, полученная в дочернем user namespace, <b>не предоставляет тем самым
такой же привилегии в исходном namespace</b>. Для проверки важны оба пространства:
пространство credentials и пространство ресурса.
</div>

<div class="mt-2 text-xs">
Подробности отображения UID/GID, владельца namespace и наследования – в
<Man p="user_namespaces(7)" />; на слайде важна только область действия проверки.
</div>

<Refs ids="man-user-namespaces man-capabilities linux-kernel" />

<!--
capable() всегда использует init_user_ns; ns_capable получает target_ns. В
cap_capable_helper ядро сравнивает cred->user_ns с пространством ресурса и идёт
по родительским namespace. Capability, действующая в target_ns или его предке,
распространяется на потомков; в обратную сторону она не переносится. Отдельное
правило позволяет процессу в родительском namespace, чей effective UID совпадает
с владельцем дочернего namespace, выполнять в нём привилегированные операции.
Эти ветви будут видны в листинге раздела 7.5. Не превращать слайд в инструкцию
по созданию namespace: эта тема относится к следующей теме курса об изоляции.
-->

---

# Демо 21: полный effective-набор не отменяет область namespace

<div class="grid grid-cols-2 gap-3 mt-1 items-start">
<div>

<TerminalCapture src="captures/22-capabilities-userns.txt" section="2" lines="2-12" title="unshare --user · исходный network namespace" fontSize="0.36rem">
  <TCallout :line="4" :col="1" :span="25" :n="1" />
  <TCallout :line="7" :col="1" :span="28" :n="2" />
  <TCallout :line="11" :col="1" :span="38" :n="3" />
</TerminalCapture>

</div>
<div>

<TerminalCapture src="captures/22-capabilities-userns.txt" section="3" lines="2-12" title="unshare --user --net · новый network namespace" fontSize="0.36rem">
  <TCallout :line="7" :col="1" :span="28" :n="2" />
  <TCallout :line="11" :col="1" :span="32" :n="4" />
</TerminalCapture>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 gap-y-1 text-xs mt-2">
<div><span class="co-ball">1</span> UID 0 существует внутри нового user namespace; <code>uid_map</code> задаёт отображение</div>
<div><span class="co-ball">2</span> в обоих случаях effective-набор полный <b>внутри user namespace</b></div>
<div><span class="co-ball">3</span> исходный network namespace принадлежит <code>init_user_ns</code>: capability из дочернего namespace не применяется</div>
<div><span class="co-ball">4</span> новый network namespace принадлежит дочернему user namespace: тот же набор разрешает bind</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Файл не имеет capabilities: различается только пространство, которому принадлежит
сетевой ресурс. Порог <code>ip_unprivileged_port_start = 1024</code> одинаков.
</div>

<SrcRef>
См. <code>demos/22-capabilities-userns.sh</code> · <code>src/bind_low_port.c</code>.
</SrcRef>
<Refs ids="man-user-namespaces man-capabilities man-proc-status" />

<!--
Демонстрация запускается из исходного user namespace от root; при создании нового
user namespace процесс не сохраняет capabilities в прежнем даже в этом случае.
Опция --map-root-user отображает UID 0 внутри на UID 0 снаружи, поэтому uid_map
содержит «0 0 1». Файл не имеет capabilities и не влияет на результат. В первом
случае network namespace остаётся исходным и связан с init_user_ns: полный CapEff
в дочернем user namespace не позволяет выполнить bind к порту 81. Во втором
unshare сначала создаёт user namespace, затем network namespace, принадлежащий
ему; проверка CAP_NET_BIND_SERVICE успешна. Каталог /home/ossec-bob имеет режим
0755, чтобы root внутри namespace мог пройти к файлу без DAC override в исходном
namespace. Полные команды и inode-номера namespaces сохранены в capture.
-->

---
layout: section
---

# 7. Linux Capabilities

<SectionTOC prefix="7" :current="5" :items="[
  'Назначение и терминология',
  'Наборы процесса и файла',
  'Файловые capabilities и execve()',
  'UID 0 и область действия',
  'Диагностика и безопасное применение',
]" />

---

# Проверка capable() проходит через LSM и использует effective-набор

<BlockFlow size="0.4rem" :blocks="[
  { head: 'capable(cap)', mono: true, sub: 'init_user_ns', flex: 0.95 },
  { head: 'ns_capable(ns, cap)', mono: true, sub: 'явный target_ns', flex: 1.15 },
  { head: 'security_capable()', mono: true, fill: 'accent', sub: 'call_int_hook()', flex: 1.15 },
  { head: 'cap_capable()', mono: true, sub: 'capability LSM: effective + namespace', flex: 1.3 },
  { head: 'другие LSM', fill: 'dark', sub: 'могут запретить', flex: 0.85 },
]" />

<div class="grid grid-cols-[1.1fr_1fr] gap-3 mt-2 items-start">
<div>

<CodeSnippet src="snippets/capability-checks.c" title="kernel/capability.c · capable()/ns_capable()" tag="Linux v7.3" fontSize="0.28rem" maxHeight="245px">
  <TCallout :line="12" :col="9" :span="65" :n="1" />
  <TCallout :line="28" :col="9" :span="39" :n="2" />
</CodeSnippet>

</div>
<div>

<CodeSnippet src="snippets/security-capable.c" title="security/security.c · LSM-хук" tag="Linux v7.3" fontSize="0.3rem">
  <TCallout :line="6" :col="9" :span="52" :n="3" />
</CodeSnippet>

<CodeSnippet src="snippets/commoncap-capable.c" title="security/commoncap.c · cap_capable_helper()" tag="Linux v7.3" fontSize="0.27rem" maxHeight="175px" class="mt-1">
  <TCallout :line="15" :col="17" :span="65" :n="4" />
</CodeSnippet>

</div>
</div>

<div class="grid grid-cols-2 gap-x-4 text-[0.62rem] leading-snug mt-1">
<div><span class="co-ball">1</span> <code>ns_capable_common()</code> вызывает <code>security_capable()</code> с текущими credentials</div>
<div><span class="co-ball">2</span> <code>capable()</code> задаёт <code>init_user_ns</code></div>
<div><span class="co-ball">3</span> <code>call_int_hook()</code> вызывает capable-хуки LSM по порядку до первого отказа</div>
<div><span class="co-ball">4</span> capability LSM читает <code>cap_effective</code>; его успех ещё не исключает отказ следующего LSM</div>
</div>

<div class="text-[0.65rem] opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/kernel/capability.c#L330">kernel/capability.c#L330–347, 360–364, 413–417</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/security/security.c#L655">security.c#L655–661</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/security/commoncap.c#L68">commoncap.c#L68–103, 124–132</a>.
</div>

<Refs ids="linux-kernel man-capabilities man-user-namespaces" />

<!--
Читать цепочку слева направо. capable() задаёт init_user_ns, ns_capable() принимает
namespace ресурса. ns_capable_common вызывает security_capable с current_cred(),
а тот проходит через capable-хуки LSM. Capability LSM регистрируется первым и
вызывает cap_capable: при совпадении namespace проверяется cap_effective, далее
действуют правила родительских namespace. Затем могут выполняться capable-хуки
других LSM; любой из них способен запретить операцию. Поэтому cap_capable – один
обработчик в конвейере, а не окончательное решение. Возвраты различаются:
capable/ns_capable возвращают bool, cap_capable – 0 при успехе и отрицательный
код при отказе. security_inode_permission на предыдущей схеме – отдельный хук.
-->

---

# Диагностика начинается с операции и фактического контекста потока

<div class="grid grid-cols-[1fr_1.1fr] gap-4 mt-2 items-start">
<div class="text-[0.78rem] leading-snug">

1. **Операция.** Какой syscall и какая подоперация завершились ошибкой?
2. **Субъект.** Какие UID/GID и пять наборов имеет именно вызывавший поток?
3. **Исполняемый файл.** Что показывают `getcap`, владелец, режим и mount options?
4. **Область.** Какие user/network namespaces связывают процесс и ресурс?
5. **История.** Не изменили ли результат `execve()`, смена UID, bounding,
   ambient или `no_new_privs`?
6. **Другие проверки.** Не отклонили ли операцию DAC/ACL, LSM, seccomp,
   read-only FS или обычная валидация аргументов?

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<code>EPERM</code>/<code>EACCES</code> – наблюдение, а не готовый ответ, какую
capability назначить. Необязательная проверка или альтернативный путь доступа
не должны автоматически приводить к расширению полномочий.
</div>

</div>
<div>

<TerminalCapture title="bob@srv · команды диагностики" content="$ strace -e trace=bind ./bind_low_port&#10;$ grep -E '^(Uid|Gid|Cap|NoNewPrivs|Seccomp)' \&#10;    /proc/$$/status&#10;$ getpcaps $$&#10;$ capsh --decode=0000000000000400&#10;$ getcap -n ./bind_low_port&#10;$ findmnt -T ./bind_low_port -o TARGET,FSTYPE,OPTIONS&#10;$ readlink /proc/$$/ns/user&#10;$ readlink /proc/$$/ns/net&#10;$ cat /proc/sys/kernel/cap_last_cap" fontSize="0.4rem" />

<div class="mt-2 text-xs">
<Man p="capsh(1)" /> декодирует маски, <code>getpcaps</code> показывает наборы
процесса, <code>getcap -n</code> – файловые capabilities и namespace root UID,
а <code>cap_last_cap</code> – наибольший номер capability, поддерживаемый ядром.
</div>

</div>
</div>

<Refs ids="kerrisk-tlpi man-capabilities man-capsh man-getpcaps man-proc-status capabilities-review" />

<!--
Kerrisk, 39.9, предлагает начать со strace: найти syscall, завершившийся EPERM,
затем по man-странице или исходному коду определить проверяемую capability. Он же
предупреждает о ложных срабатываниях: EPERM имеет и другие причины, а программа
может лишь пробовать необязательную операцию. Более точный метод – kernel probe
на capability checks. Современный обзор добавляет контекст: конкретный TID,
namespace ресурса, mount, LSM и историю exec. Команды показаны без выдуманного
вывода. cat /proc/self/status описывает процесс cat; для состояния shell нужен
/proc/$$/status. Tracing отладчиком или strace может повлиять на получение
привилегий при exec, поэтому отказ под tracer не всегда воспроизводит обычный
запуск. Для сети дополнительно проверяют ip_unprivileged_port_start и
ping_group_range, чтобы не делать ложный вывод из успешного bind или ping.
-->

---

# Типичные ошибки связаны с файлом, интерпретатором и временем жизни полномочий

<div class="grid grid-cols-2 gap-3 mt-3 text-xs">
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>Capability на script или general-purpose interpreter</b><br/>
Метаданные обычного <code>#!</code>-скрипта не действуют как file capabilities
native executable. Назначение capability Python или shell распространяет её на
весь код, который интерпретатор сможет загрузить и выполнить. Предпочтителен
небольшой dedicated helper с узким интерфейсом.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>Обновление executable и изменение владельца</b><br/>
Замена файла создаёт новый объект с собственными метаданными, а
<code>chown</code> может очистить файловые capabilities. После установки,
обновления и смены владельца окончательный executable проверяют через
<code>getcap</code>; файл root не должен быть доступен пользователю для записи.
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Текстовый синтаксис <code>setcap</code></b><br/>
Знак <code>+</code> в <code>cap_net_bind_service+ep</code> не означает
гарантированного добавления к прежнему набору. Результат текстового разбора
устанавливается на файл и может заменить прежнюю конфигурацию; проверяйте её,
а не предполагайте сохранение остальных capabilities.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>«Effective пуст» или «bounding уменьшен» не равно полному сбросу</b><br/>
Permitted позволяет reactivate capability; inheritable и ambient влияют на
будущий <code>execve()</code>; другой поток может сохранить полномочие. Удаление
из bounding ограничивает file-permitted путь, но не очищает уже существующие
P/E/I/A и не закрывает inheritable/ambient-маршруты.
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Привилегированный exec может включить secure-execution mode динамического
загрузчика (<code>AT_SECURE</code>); обычное наследование ambient само по себе не
гарантирует очистку окружения.
</div>

<Refs ids="man-capabilities man-execve man-cap-text capabilities-review" />

<!--
Ошибки взяты из обзора и сгруппированы по четырём практическим ситуациям. Для
скрипта binfmt_script переключает исполнение на interpreter, поэтому setcap на
сам скрипт не является способом назначить capability сценарию. Интерпретатор с
capability опасен архитектурно: проверке подлежат все способы выполнить код.
chown очищает file capabilities в соответствующих случаях; replace при deploy
требует повторной проверки. Текстовый формат libcap строит новое состояние, а
не обещает инкрементального редактирования по знаку +. Пустой effective –
временное состояние при сохранённом permitted. Демонстрация bounding показывает,
что inheritable-вклад обходит маску file-permitted. AT_SECURE объясняет, почему
после setcap программа может иначе обрабатывать переменные загрузчика; ptrace
также может изменить privilege acquisition.
-->

---

# Передача готового ресурса может быть уже, чем выдача capability

<div class="grid grid-cols-[1.05fr_1fr] gap-4 mt-2 items-start">
<div>

<CodeSnippet lang="ini" :numbers="false" title="web-listener.service · выбранная capability" fontSize="0.45rem" code="[Service]
User=websvc
ExecStart=/usr/local/libexec/web-listener
CapabilityBoundingSet=CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_BIND_SERVICE
NoNewPrivileges=yes" />

<div class="mt-2 text-xs">
Такая конфигурация подходит, когда служба <b>сама</b> должна выполнить bind:
systemd подготавливает selected ambient capability для ненулевого UID,
ограничивает capability configuration и запрещает новые привилегии при exec.
</div>

</div>
<div class="space-y-2 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>A. Выдать selected capability</b><br/>
Служба получает класс операций: например, bind к любому защищённому порту в
соответствующем network namespace, а не только к порту 443.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>B. Открыть ресурс, затем сбросить полномочия</b><br/>
Программа выполняет privileged setup до обработки недоверенных данных и
сохраняет только необходимые descriptors; capability removal не отзывает уже
полученный доступ ко всем таким ресурсам.
</div>
<div class="p-3 border-l-4 border-emerald-500 bg-emerald-500/10">
<b>C. Использовать broker или socket activation</b><br/>
Другой компонент создаёт listening socket и передаёт его службе. Полученный
descriptor предоставляет конкретный ресурс без общего права
<code>CAP_NET_BIND_SERVICE</code>.
</div>
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Выбор определяется задачей: если нужен один socket, его передача обычно задаёт
более узкий интерфейс, чем capability. Если privileged operations разнообразны,
требуется отдельный анализ операций, namespace scope и путей исполнения.
</div>

<Refs ids="man-systemd-exec man-capabilities capabilities-review" />

<!--
Обзор предлагает три архитектуры, а не одну универсальную рекомендацию. Вариант A
соответствует примеру systemd: User=websvc, CapabilityBoundingSet и
AmbientCapabilities содержат только CAP_NET_BIND_SERVICE, NoNewPrivileges=yes.
Ambient выбран потому, что ordinary executable должен сохранить capability при
exec под ненулевым UID. Вариант B использует время жизни открытого описания файла:
сначала privileged setup, затем снижение UID/GID и capability state, закрытие
лишних descriptors, проверка всех возвратов и потоков. Вариант C сужает полномочие
до конкретного ресурса: systemd socket activation передаёт уже открытый socket.
Это иллюстрация различия Linux capability и object-capability-like интерфейса.
Ни один вариант не отменяет проверку входов, LSM и времени жизни ресурсов.
-->

---

# Четыре вопроса связывают capability с результатом проверки

<div class="grid grid-cols-2 gap-3 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>1. Каково состояние потока?</b><br/>
UID/GID, permitted, effective, inheritable, bounding, ambient и
<code>NoNewPrivs</code>. Effective участвует в обычной capability-проверке;
пустой effective ещё не означает необратимого сброса полномочий.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>2. Какие переходы произошли?</b><br/>
<code>fork()</code> копирует credentials, а <code>execve()</code> пересчитывает
наборы по файлу, inheritable, bounding и ambient. Смена UID и
<code>no_new_privs</code> вводят дополнительные правила.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>3. К какой области относится проверка?</b><br/>
Одинаковая маска <code>CapEff</code> имеет разный смысл в разных user
namespaces. Необходимо сопоставить пространство credentials с пространством,
которому принадлежит целевой ресурс.
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>4. Что ещё может запретить операцию?</b><br/>
DAC/ACL, immutable, read-only FS, LSM, seccomp и проверки аргументов сохраняют
собственный смысл. Наличие capability не гарантирует успех, а её отсутствие не
отменяет обычный доступ владельца.
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Центральный вывод:</b> capabilities разделяют полномочия root по операциям,
но не заменяют разграничение доступа. Минимальная конфигурация связывает
конкретную проверку ядра, узкую область действия, защищённый executable и
явно проверенные переходы <code>execve()</code>.
</div>

<div class="mt-2 text-xs">
Раздел 8 возвращается к <code>open()</code>, созданию и удалению: на этих путях
DAC/ACL, capabilities, дополнительные атрибуты и LSM встречаются в конкретном
порядке.
</div>

<Refs ids="kerrisk-tlpi man-capabilities man-acl capabilities-review linux-kernel" />

<!--
Финальный синтез повторяет четыре вопроса технического обзора и завершает
структуру Kerrisk: назначение, process/file sets, exec, UID, программное
изменение, диагностика. DAC/ACL описывают права субъектов на объект; capabilities
разделяют привилегированные операции субъекта. Механизмы дополняют друг друга.
Ширина capabilities различается: CAP_SYS_ADMIN не является узкой заменой root.
Immutable, no_new_privs, namespace и LSM сохраняют самостоятельные ограничения.
Перед переходом к разделу 8 студент должен уметь объяснить обе вводные
демонстрации, различие p и ep, три источника нового permitted и причину разных
результатов в user/network namespaces.
-->

---
layout: section
---

# 8. Базовые файловые операции в ядре Linux

<SectionTOC prefix="8" :current="1" :items="[
  'Создание и удаление: mknod() и unlink()',
  'Открытие и разрешение пути: open()',
]" />

---

# Удаление: от unlink() до проверки прав каталога

<div class="grid grid-cols-[0.95fr_1.35fr] gap-3 mt-1 items-start">
<div>

<div class="op-chain">
  <div class="bf-block bf-fill-accent"><div class="bf-head">unlink(pathname)</div><div class="bf-sub">user space</div></div>
  <div class="oc-sep">граница ядра</div>
  <div class="bf-block"><div class="bf-head">sys_unlink()</div><div class="bf-sub">filename_unlinkat(AT_FDCWD, name)</div></div>
  <div class="bf-block"><div class="bf-head">filename_unlinkat()</div><div class="bf-sub">filename_parentat(...) → path, last
start_dirop(...) → victim dentry</div></div>
  <div class="bf-block"><div class="bf-head">vfs_unlink()</div><div class="bf-sub">may_delete_dentry(idmap, dir, dentry, false)</div></div>
  <div class="bf-block"><div class="bf-head">may_delete_dentry()</div><div class="bf-sub">inode_permission(idmap, dir,
MAY_WRITE | MAY_EXEC)</div></div>
  <div class="bf-block"><div class="bf-head">inode_permission() → do_inode_permission()</div><div class="bf-sub">inode и mask передаются без изменения</div></div>
  <div class="bf-block"><div class="bf-head">generic_permission()</div><div class="bf-sub">сначала DAC/ACL; при −EACCES –
CAP_DAC_OVERRIDE</div></div>
  <div class="bf-block bf-fill-dark"><div class="bf-head">acl_permission_check()</div><div class="bf-sub">inode-&gt;i_mode, i_uid, i_gid, POSIX ACL</div></div>
</div>

<div class="text-xs mt-2 space-y-1">
<div><span class="co-ball">1</span> <code>dir</code> – inode каталога; <code>victim</code> – dentry файла; права на сам файл не проверяются (<Man p="unlink(2)" />)</div>
<div><span class="co-ball">2</span> sticky и атрибуты <code>a</code>/<code>i</code> запрещают удаление независимо от DAC и capabilities</div>
<div><span class="co-ball">3</span> некорректное отображение UID/GID → <code>−EOVERFLOW</code></div>
</div>

</div>
<div>

<CodeSnippet src="snippets/namei-may_delete_dentry.c" title="fs/namei.c · may_delete_dentry() — полностью" tag="Linux v7.3" fontSize="0.37rem">
  <TCallout :line="20" :col="9" :span="59" :n="1" />
  <TCallout :line="23" :col="9" :span="19" :n="2" />
  <TCallout :line="26" :col="9" :span="58" :rows="4" :n="2" />
  <TCallout :line="14" :col="9" :span="53" :rows="3" :n="3" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L3678">may_delete_dentry: fs/namei.c#L3678–3719</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L5622">vfs_unlink: #L5622</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L5676">filename_unlinkat: #L5676</a>.
</div>

</div>
</div>

<Refs ids="linux-kernel man-capabilities" />

<style>
.op-chain { display: flex; flex-direction: column; gap: 0.25em; font-size: 0.52rem; text-align: center; }
.op-chain .bf-block { padding: 0.28em 0.45em; }
.op-chain .bf-sub { font-size: 0.9em; }
.op-chain .oc-sep { font-size: 0.85rem; opacity: 0.6; border-top: 1px dashed currentColor; margin: 0.1em 1.5em; padding-top: 0.1em; }
</style>

<!--
Цепочка прослежена по Linux v7.3. При разрешении пути filename_unlinkat получает
path родительского каталога и dentry последнего компонента; vfs_unlink
передаёт их в may_delete_dentry. В Linux 7.3 прежний helper may_delete переименован
в may_delete_dentry и экспортирован для использования другими подсистемами. Полный листинг показывает не только DAC, но и проверки типа
объекта, отображений UID/GID, sticky, append-only, immutable и swapfile.
generic_permission вызывает acl_permission_check, а capabilities рассматривает
только после отказа DAC. LSM-хуки находятся вокруг may_delete_dentry:
security_path_unlink вызывается в filename_unlinkat, security_inode_unlink – в
vfs_unlink. Расширенные атрибуты не образуют самостоятельную Unix-проверку;
их метки security.* могут использоваться конкретным LSM.
-->

---

# Создание: mknod() → проверка прав каталога

<div class="grid grid-cols-[0.95fr_1.35fr] gap-3 mt-1 items-start">
<div>

<div class="op-chain">
  <div class="bf-block bf-fill-accent"><div class="bf-head">mknod(filename, S_IFREG | mode, 0)</div><div class="bf-sub">user space</div></div>
  <div class="oc-sep">граница ядра</div>
  <div class="bf-block"><div class="bf-head">sys_mknod() → filename_mknodat()</div><div class="bf-sub">AT_FDCWD, name, mode, dev</div></div>
  <div class="bf-block"><div class="bf-head">filename_mknodat()</div><div class="bf-sub">filename_create(...) → path, dentry
vfs_create(idmap, dentry, mode, &amp;di)</div></div>
  <div class="bf-block"><div class="bf-head">vfs_create()</div><div class="bf-sub">may_create_dentry(idmap, dir, dentry)</div></div>
  <div class="bf-block"><div class="bf-head">may_create_dentry()</div><div class="bf-sub">inode_permission(idmap, dir,
MAY_WRITE | MAY_EXEC)</div></div>
  <div class="bf-block"><div class="bf-head">inode_permission() → do_inode_permission()</div><div class="bf-sub">inode и mask передаются без изменения</div></div>
  <div class="bf-block"><div class="bf-head">generic_permission()</div><div class="bf-sub">триплеты и ACL; при отказе – capabilities</div></div>
  <div class="bf-block bf-fill-dark"><div class="bf-head">acl_permission_check()</div><div class="bf-sub">dir-&gt;i_mode, i_uid, i_gid, POSIX ACL</div></div>
</div>

<div class="text-xs mt-2 space-y-1">
<div><span class="co-ball">1</span> <code>dir</code>/<code>child</code> – каталог и новый объект; <code>MAY_WRITE | MAY_EXEC</code> означают <code>w</code> и <code>x</code> на каталог</div>
<div><span class="co-ball">2</span> отклоняются существующий <code>dentry</code>, неактивный каталог и некорректное отображение UID/GID</div>
<div><span class="co-ball">3</span> <code>vfs_prepare_mode()</code> применяет <code>umask</code> и ограничения setgid; владелец – по FSUID/FSGID</div>
<div><span class="co-ball">4</span> LSM-хуки могут учитывать метки <code>security.*</code> xattr</div>
</div>

</div>
<div>

<CodeSnippet src="snippets/namei-vfs_create.c" title="fs/namei.c · vfs_create() — полностью" tag="Linux v7.3" fontSize="0.35rem">
  <TCallout :line="7" :col="9" :span="47" :n="2" />
  <TCallout :line="14" :col="9" :span="62" :n="3" />
  <TCallout :line="15" :col="9" :span="49" :n="4" />
</CodeSnippet>

<CodeSnippet src="snippets/namei-may_create.c" title="fs/namei.c · may_create_dentry() — полностью" tag="Linux v7.3" fontSize="0.38rem" class="mt-1">
  <TCallout :line="12" :col="9" :span="58" :n="1" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L3731">may_create_dentry: #L3731–3743</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L4177">vfs_create: #L4177–4201</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L4315">may_o_create: #L4315</a>.
</div>

</div>
</div>

<Refs ids="linux-kernel man-open man-xattr" />

<style>
.op-chain { display: flex; flex-direction: column; gap: 0.25em; font-size: 0.52rem; text-align: center; }
.op-chain .bf-block { padding: 0.28em 0.45em; }
.op-chain .bf-sub { font-size: 0.9em; }
.op-chain .oc-sep { font-size: 0.85rem; opacity: 0.6; border-top: 1px dashed currentColor; margin: 0.1em 1.5em; padding-top: 0.1em; }
</style>

<!--
Для пути vfs_create показан системный вызов mknod с типом S_IFREG: в Linux 7.3
он проходит filename_mknodat → vfs_create → may_create_dentry. Новый vfs_create
получает родительский inode из dentry и дополнительно обрабатывает делегирование
через delegated_inode. Это не единственный способ создать файл. Обычный open с
O_CREAT идёт через lookup_open и may_o_create; там непосредственно повторяется
проверка MAY_WRITE | MAY_EXEC.
Различие существенно для точности схемы, но высокоуровневое правило одно:
изменять содержимое каталога может процесс с w и x на него. После DAC/ACL
generic_permission может применить CAP_DAC_OVERRIDE. Полный vfs_create также
показывает подготовку mode и LSM-хук security_inode_create. Произвольные xattr
сами по себе доступ не разрешают: их security.*-метки использует политика LSM.
-->

---
layout: section
---

# 8. Базовые файловые операции в ядре Linux

<SectionTOC prefix="8" :current="2" :items="[
  'Создание и удаление: mknod() и unlink()',
  'Открытие и разрешение пути: open()',
]" />

---

# Открытие: от open() до acl_permission_check()

<div class="grid grid-cols-[1fr_1.15fr] gap-4 mt-1 items-start">
<div>

<div class="op-chain">
  <div class="bf-block bf-fill-accent"><div class="bf-head">open(), openat(), openat2()</div><div class="bf-sub">user space: filename, dfd, flags, mode / open_how</div></div>
  <div class="oc-sep">граница ядра</div>
  <div class="bf-block"><div class="bf-head">sys_open*()</div><div class="bf-sub">do_sys_open(...) / do_sys_openat2(...)</div></div>
  <div class="bf-block"><div class="bf-head">do_sys_openat2()</div><div class="bf-sub">build_open_flags(how, &amp;op) → op.acc_mode,
op.open_flag, op.mode; do_file_open(dfd, tmp, &amp;op)</div></div>
  <div class="bf-block"><div class="bf-head">do_file_open() → path_openat()</div><div class="bf-sub">set_nameidata(&amp;nd, dfd, pathname, NULL)
path_openat(&amp;nd, op, flags)</div></div>
  <div class="bf-block"><div class="bf-head">path_openat()</div><div class="bf-sub">link_path_walk(s, nd) → nd.path
open_last_lookups(...); do_open(nd, file, op)</div></div>
  <div class="bf-block"><div class="bf-head">do_open() → may_open()</div><div class="bf-sub">may_open(idmap, &amp;nd.path, acc_mode, open_flag)</div></div>
  <div class="bf-block"><div class="bf-head">may_open()</div><div class="bf-sub">inode = path-&gt;dentry-&gt;d_inode
inode_permission(idmap, inode, MAY_OPEN | acc_mode)</div></div>
  <div class="bf-block bf-fill-dark"><div class="bf-head">inode_permission() → generic_permission()</div><div class="bf-sub">→ acl_permission_check(): триплеты и POSIX ACL;
при отказе – capabilities</div></div>
</div>

</div>
<div>

<CodeSnippet src="snippets/open-sys_open.c" title="fs/open.c · системный вызов open" tag="Linux v7.3" fontSize="0.43rem">
  <TCallout :line="5" :col="9" :span="52" :n="1" />
</CodeSnippet>

<CodeSnippet src="snippets/namei-do_open.c" title="fs/namei.c · do_open(): передача режима и пути" tag="Linux v7.3" fontSize="0.4rem" class="mt-1">
  <TCallout :line="6" :col="17" :span="13" :n="2" />
  <TCallout :line="13" :col="9" :span="56" :n="3" />
  <TCallout :line="17" :col="17" :span="52" :n="4" />
</CodeSnippet>

<div class="text-xs mt-2 space-y-1">
<div><span class="co-ball">1</span> <Man p="open(2)" />: <code>filename</code>, <code>flags</code>, <code>mode</code> передаются в общий путь; <code>O_RDONLY/O_WRONLY/O_RDWR</code> → <code>acc_mode</code></div>
<div><span class="co-ball">2</span> после создания с <code>O_CREAT</code>: <code>acc_mode = 0</code> – доступ к каталогу уже проверен</div>
<div><span class="co-ball">3</span> <code>nd.path</code> → <code>dentry</code>/<code>inode</code>; <code>acc_mode</code> – запрашиваемые права</div>
<div><span class="co-ball">4</span> после <code>vfs_open()</code> – LSM-хук <code>security_file_post_open()</code></div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/open.c#L1408">fs/open.c#L1408–1467</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L4788">do_open: fs/namei.c#L4788–4848</a>.
</div>

</div>
</div>

<Refs ids="linux-kernel man-open" />

<style>
.op-chain { display: flex; flex-direction: column; gap: 0.25em; font-size: 0.52rem; text-align: center; }
.op-chain .bf-block { padding: 0.28em 0.45em; }
.op-chain .bf-sub { font-size: 0.9em; }
.op-chain .oc-sep { font-size: 0.85rem; opacity: 0.6; border-top: 1px dashed currentColor; margin: 0.1em 1.5em; padding-top: 0.1em; }
</style>

<!--
Цепочка открытия показана с аргументами, необходимыми для проверок. open_how
и open_flags сохраняют flags/mode; build_open_flags формирует acc_mode.
nameidata содержит путь, а после разрешения nd.path связывает mount и dentry;
may_open извлекает inode и передаёт запрошенный режим в inode_permission.
Созданный в ходе O_CREAT файл повторно по своим триплетам не проверяется:
acc_mode обнуляется, поскольку разрешение на создание уже проверено на
родительском каталоге. После vfs_open выполняется security_file_post_open;
это отдельный LSM-этап, а не часть may_open.
-->

---

# may_open(): полный набор проверок

<div class="grid grid-cols-[1fr_1fr] gap-4 mt-1 items-start">
<div>

<CodeSnippet src="snippets/namei-may_open.c" title="fs/namei.c · may_open(), строки 4231–4267" tag="Linux v7.3" fontSize="0.4rem">
  <TCallout :line="11" :col="9" :span="33" :n="1" />
  <TCallout :line="31" :col="9" :span="55" :rows="4" :n="2" />
</CodeSnippet>

</div>
<div>

<CodeSnippet src="snippets/namei-may_open-rest.c" title="fs/namei.c · may_open(), продолжение" tag="Linux v7.3" fontSize="0.43rem">
  <TCallout :line="1" :col="9" :span="60" :n="3" />
  <TCallout :line="8" :col="9" :span="66" :rows="6" :n="4" />
  <TCallout :line="16" :col="9" :span="62" :rows="2" :n="5" />
</CodeSnippet>

<div class="text-xs mt-2 space-y-1">
<div><span class="co-ball">1</span> <code>i_mode &amp; S_IFMT</code> – проверки <b>типа</b>: запрещены ссылка, запись в каталог и исполнение специальных файлов</div>
<div><span class="co-ball">2</span> <code>path_noexec()</code>: <code>noexec</code> запрещает исполнение независимо от триплетов</div>
<div><span class="co-ball">3</span> DAC/ACL для <code>acc_mode</code></div>
<div><span class="co-ball">4</span> <b>append-only</b>: запись только с <code>O_APPEND</code>, без <code>O_TRUNC</code></div>
<div><span class="co-ball">5</span> <code>O_NOATIME</code>: владелец inode или <code>CAP_FOWNER</code></div>
</div>

<div class="mt-1 text-xs">
LSM: <code>vfs_open()</code>, <code>security_file_post_open()</code>; метки
политики могут храниться в <code>security.*</code> xattr – это отдельный этап.
</div>

</div>
</div>

<div class="text-xs opacity-70 mt-1">
Linux v7.3: <a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L4231">may_open: fs/namei.c#L4231–4288</a>.
</div>

<Refs ids="linux-kernel man-open man-capabilities man-xattr" />


<!--
may_open показана целиком, без скрытых строк. Входной path одновременно несёт
dentry и mount: первый даёт inode и его i_mode, второй нужен path_noexec.
acc_mode выражает чтение, запись или исполнение; flag сохраняет O_APPEND,
O_TRUNC, O_NOATIME. Порядок функции: тип и ограничения монтирования, затем
inode_permission с триплетами/ACL и возможным override через capabilities,
затем append-only и O_NOATIME. Для O_NOATIME inode_owner_or_capable разрешает
операцию владельцу или обладателю CAP_FOWNER в соответствующем пространстве
имён. LSM-хуки вынесены в vfs_open/do_open и не смешиваются с DAC-проверкой.
-->

---

# Проверка пути: MAY_EXEC на каждом каталоге

<BlockFlow size="0.43rem" :blocks="[
  { head: 'link_path_walk(s, nd)', mono: true, sub: 'цикл по компонентам\nnd.path – текущий каталог', flex: 1.2 },
  { head: 'may_lookup(idmap, nd)', mono: true, sub: 'inode = nd.path.dentry->d_inode', flex: 1.2 },
  { head: 'lookup_inode_permission_may_exec()', mono: true, sub: 'MAY_EXEC; быстрый путь для каталога', flex: 1.9 },
  { head: 'inode_permission(..., MAY_EXEC)', mono: true, sub: 'общий путь: DAC/ACL и LSM', flex: 1.65 },
  { head: 'generic_permission() → acl_permission_check()', mono: true, fill: 'dark', sub: 'триплеты и ACL → capabilities', flex: 1.65 },
]" />

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<CodeSnippet src="snippets/namei-link_path_walk.c" title="fs/namei.c · link_path_walk(): цикл разрешения пути" tag="Linux v7.3" fontSize="0.34rem">
  <TCallout :line="5" :col="9" :span="7" :n="1" />
  <TCallout :line="8" :col="23" :span="22" :n="2" />
</CodeSnippet>

<CodeSnippet src="snippets/namei-may_lookup.c" title="fs/namei.c · may_lookup() — полностью" tag="Linux v7.3" fontSize="0.32rem" class="mt-1">
  <TCallout :line="7" :col="9" :span="58" :n="3" />
</CodeSnippet>

<div class="text-xs opacity-70 mt-1">
Linux v7.3:
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L2578">link_path_walk: #L2578–2579, 2597–2606, 2653–2657</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L1955">may_lookup: #L1955–1977</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L683">lookup_inode_permission_may_exec: #L683–699</a> ·
<a href="https://github.com/torvalds/linux/blob/v7.3/fs/namei.c#L628">inode_permission: #L628–662</a>.
</div>

</div>
<div class="text-xs">

<div class="space-y-1">
<div><span class="co-ball">1</span> <code>nameidata</code> (<code>nd</code>) хранит состояние разрешения пути и текущий <code>path</code> (<Man p="path_resolution(7)" />)</div>
<div><span class="co-ball">2</span> перед переходом к следующему компоненту вызывается <code>may_lookup()</code></div>
<div><span class="co-ball">3</span> <code>lookup_inode_permission_may_exec()</code> добавляет <code>MAY_EXEC</code>: общий путь вызывает <code>inode_permission()</code>; если всем категориям дано <code>x</code> и ACL нет, быстрый путь сразу вызывает LSM-хук</div>
</div>

<div class="mt-2 p-2 border-l-4 border-teal-500 bg-teal-500/10">
<b>Полный конвейер открытия существующего файла:</b>
<ul class="mt-1">
<li><code>x</code> на каждый каталог пути – <code>link_path_walk()</code>;</li>
<li>тип и <code>noexec</code> – <code>may_open()</code>;</li>
<li>read-only FS и immutable при записи – <code>inode_permission()</code>;</li>
<li>триплеты, POSIX ACL, затем capabilities – <code>generic_permission()</code>;</li>
<li>append-only и <code>O_NOATIME</code> – <code>may_open()</code>;</li>
<li>LSM – <code>security_inode_permission()</code>, <code>vfs_open()</code>, <code>security_file_post_open()</code>; возможны проверки меток <code>security.*</code> xattr.</li>
</ul>
</div>

</div>
</div>

<Refs ids="linux-kernel man-open man-xattr" />

<!--
Схема замыкает общий шаблон: call site link_path_walk передаёт may_lookup
idmap и nameidata. В Linux 7.3 may_lookup вызывает специализированную
lookup_inode_permission_may_exec, которая добавляет MAY_EXEC. Общий путь по-прежнему
проходит inode_permission, generic_permission и acl_permission_check. Однако для
каталога с правами исполнения для всех категорий и без ACL быстрый путь сразу вызывает
security_inode_permission, минуя повторную проверку триплетов. Поэтому схема показывает
общий путь, а выноска отдельно ограничивает условия оптимизации. Продолжение
link_path_walk показывает переход к walk_component, а полный may_lookup — повторную
проверку после выхода из RCU-режима. inode_permission также проверяет read-only FS,
immutable при MAY_WRITE и вызывает security_inode_permission. Итоговый список не
сводится к триплетам: тип и монтирование, дополнительные атрибуты, capabilities и LSM
могут независимо отклонить операцию. Расширенные атрибуты участвуют опосредованно
через политику LSM, а не как универсальный список прав Unix.
-->

---

# Демо 22: открытый descriptor ссылается на inode, а не на имя

<div class="grid grid-cols-[1.15fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture src="captures/23-open-descriptor.txt" section="1" title="ossec-bob@srv · chmod, rename и unlink после open" fontSize="0.43rem">
  <TCallout :line="4" :col="1" :span="29" :n="1" />
  <TCallout :line="5" :col="1" :span="44" :n="2" />
  <TCallout :line="7" :col="1" :span="43" :n="3" />
  <TCallout :line="9" :col="1" :span="27" :n="4" />
</TerminalCapture>

</div>
<div class="text-xs">
<div class="space-y-2">
<div><span class="co-ball">1</span> после <code>chmod 000</code> новый <code>open()</code> отклоняется при проверке пути</div>
<div><span class="co-ball">2</span> чтение через ранее открытый descriptor продолжается: <code>chmod</code> не отзывает его</div>
<div><span class="co-ball">3</span> <code>rename()</code> меняет имя в каталоге, но не привязку descriptor к inode; запись остаётся возможной</div>
<div><span class="co-ball">4</span> после <code>unlink()</code> число имён равно нулю, однако inode существует, пока открыт descriptor</div>
</div>
<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Обычные <code>read()</code> и <code>write()</code> используют уже установленное
описание файла и <b>не повторяют проверку пути</b>. Это не универсальное правило
для всех операций над descriptor.
</div>
</div>
</div>

<SrcRef>
См. <code>demos/23-open-descriptor.sh</code> · <code>src/open_descriptor.py</code>.
</SrcRef>
<Refs ids="man-open man-unlink linux-kernel" />

<!--
Программа открывает обычный файл O_RDWR, записывает alpha, затем изменяет режим,
имя и наконец удаляет единственное имя. Новый open после chmod 000 завершается
EACCES, тогда как существующий descriptor сохраняет доступ. Rename изменяет
directory entry, но не struct file и не inode. Дописанная строка beta читается
после unlink; fstat в этот момент показывает st_nlink=0. Inode освобождается
после закрытия последнего descriptor при отсутствии других ссылок. Утверждение
ограничено обычными read/write и не отменяет отдельные проверки в других
системных вызовах или политику LSM. Демонстрация выполнена на Ubuntu Server
26.04.1 под непривилегированным пользователем.
-->

---

# Итоги: базовая модель и дополняющие механизмы

<div class="t-table text-xs mt-3">

| Механизм | Что добавляет | Границы применимости |
|---|---|---|
| Триплеты, специальные биты, umask | базовое разграничение по владельцу, группе, остальным | три категории субъектов; `root` вне ограничений; право `w` неделимо |
| Дополнительные атрибуты (`chattr`) | режимы файла: immutable, append-only, свойства хранения | снимаются обладателем `CAP_LINUX_IMMUTABLE`; набор зависит от FS; `s` не реализован |
| Расширенные атрибуты (xattr) | хранение меток LSM, capabilities, подписей, ACL | только контейнер: семантику придают потребители |
| POSIX ACL | права именованным пользователям и группам, наследуемые умолчания | права не складываются в одной проверке; `ls` показывает маску; сложнее аудит |
| Linux Capabilities | разделение полномочий root на отдельные проверки | действует effective-набор; переходы при `execve()`, область namespace и LSM; ширина capabilities различается |

</div>

<div class="mt-3 p-3 border-l-4 border-teal-500 bg-teal-500/10">
Классическая дискреционная модель остаётся <b>ядром</b> разграничения доступа
Linux – проверки в <code>acl_permission_check()</code> исполняются при
разрешении пути и открытии файла. Механизмы-расширения снимают её ограничения
точечно, и у каждого есть собственные границы – выбор механизма определяется
задачей и моделью угроз. Полномочия <code>root</code> разделяются и
ограничиваются capabilities из раздела 7, но DAC/ACL, immutable и LSM остаются
самостоятельными условиями доступа.
</div>

<Refs ids="kerrisk-tlpi man-capabilities" />

<!--
Финальный синтез: таблица «механизм – вклад – границы» по всем разделам.
Центральный вывод лекции повторён явно: классическая модель остаётся ядром,
а дополняющие механизмы действуют точечно и имеют собственные ограничения.
Проверка пути не повторяется при каждом read/write по уже открытому descriptor;
это показывает демонстрация 22. Capabilities систематически разбираются в
разделе 7 и в итоговой таблице стоят в одном ряду с остальными механизмами.
-->

---
layout: section
---

# Источники

---
routeAlias: refs
---

# Источники

<SourcesList class="mt-2 sources-dense" />

<div class="text-xs opacity-70 mt-3">
Нумерация сквозная для всей лекции; ссылки «[n]» внизу слайдов ведут сюда и
подсвечивают источник. Демонстрации выполнены на Ubuntu Server 26.04 LTS;
фрагменты исходного кода ядра – Linux v7.3, точные ссылки на строки – в
подписях под листингами.
</div>

<style>
.sources-dense { font-size: 0.49rem; line-height: 1.22; }
.sources-dense .src-item { padding: 0.16em 0.35em; }
</style>
