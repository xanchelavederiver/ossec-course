---
theme: default
title: "Изоляция процессов: chroot и Linux namespaces"
author: OSSec
addons: [../../../theme]
layout: cover
colorSchema: light
duration: 120min
mdc: true
selectable: true
transition: slide-left
defaults:
  class: lecture-namespaces
---

# Лекция 6

## Изоляция процессов: chroot и Linux namespaces

<LecturerDetails />

<!--
Центральный вывод: chroot изменяет лишь один параметр разрешения путей,
а пространства имён создают процессам отдельные представления глобальных
ресурсов ядра. Ни один из механизмов сам по себе не является полноценной
песочницей: контейнер строится сочетанием namespaces, cgroups, capabilities,
seccomp и мандатного управления доступом. Структура и терминология следуют
конспекту lecture-notes.adoc; утверждения сверены с man-pages 6.19 и
документацией ядра. Все числовые PID и ID в учебных транскриптах иллюстративны.
-->

---
layout: default
---

# План лекции

<div class="grid grid-cols-2 gap-x-7 mt-3 plan-list text-xs">
<div>

1. **Механизм chroot** – история, разрешение путей, применение
2. **Linux namespaces** – назначение, типы, API и время жизни
3. **Mount namespace** – peer groups, shared subtrees, `pivot_root`
4. **PID namespace** – иерархия идентификаторов и namespace init
5. **Network namespace** – сетевой стек, loopback и `veth`

</div>
<div>

6. **UTS namespace** – имя хоста и доменное имя NIS
7. **User namespace** – capabilities, отображения UID/GID, `setgroups`
8. **Безопасность** – границы изоляции и сопутствующие механизмы
9. **Контейнер** – совместное применение механизмов и Docker

<div class="mt-4 p-2 border-l-4 border-sky-500 bg-sky-500/10">
Сквозной вопрос: <b>какое представление ресурса видит процесс</b> и какие
операции остаются доступны за пределами этого представления?
</div>

</div>
</div>

<style>
.plan-list li { margin: 0.48em 0; }
</style>

<!--
Девять разделов сохраняют порядок конспекта: сначала chroot, затем общая
модель namespaces, отдельные типы и, наконец, безопасность и контейнер.
Раздел 2 дополнительно систематизирует API и время жизни: эти сведения в
конспекте распределены по примерам, но необходимы для понимания всех типов.
-->

---
layout: section
---

# 1. Механизм chroot в Unix/Linux

<SectionTOC prefix="1" :current="1" :items="[
  'Краткий исторический обзор',
  'Назначение chroot',
  'Механизм работы chroot',
  'Практические примеры использования',
  'Заключение',
]" />

---

# chroot появился как инструмент альтернативной файловой иерархии

`chroot` (*change root*) – один из самых ранних способов изменить для
процесса видимый корневой каталог. Системный вызов был представлен в
**Unix Version 7 в 1979 году**.

<Timeline class="mt-5 timeline-chroot" height="14em" :items="[
  { year: '1979', head: 'Unix V7', text: 'chroot: тестирование и\nальтернативная иерархия' },
  { year: '2000', head: 'FreeBSD Jails', text: 'более сильная\nизоляция окружения' },
  { year: '2005', head: 'Solaris Zones', text: 'виртуализация\nна уровне ОС' },
  { year: '2008+', head: 'LXC, Docker', text: 'контейнеры Linux:\nсовокупность механизмов', hot: true },
]" />

<style>
.timeline-chroot { width: 85%; margin-left: auto; margin-right: auto; }
</style>

<HistoryNote>
Изначально <code>chroot</code> <b>не задумывался как механизм безопасности</b>.
Современная страница <Man p="chroot(2)" /> прямо указывает, что вызов не
предназначен ни для полноценной изоляции процесса, ни для ограничения
файловых системных вызовов.
</HistoryNote>

<Refs ids="wiki-chroot man-chroot" />

<!--
Сохранена историческая рамка конспекта, но удалено неопределённое
приписывание авторства: доступные сведения о конкретном авторе противоречивы.
Важны не имена, а исходное назначение: тестирование и работа с альтернативной
иерархией. FreeBSD Jails, Solaris Zones и контейнеры Linux показаны как
последующее развитие идей изоляции, а не как простые версии chroot.
-->

---
layout: section
---

# 1. Механизм chroot в Unix/Linux

<SectionTOC prefix="1" :current="2" :items="[
  'Краткий исторический обзор',
  'Назначение chroot',
  'Механизм работы chroot',
  'Практические примеры использования',
  'Заключение',
]" />

---

# chroot меняет корневой каталог, а не файловую систему

`chroot` изменяет корневой каталог (`/`) для вызывающего процесса; этот
корень наследуют его потомки. Основная идея: абсолютные пути процесса
разрешаются внутри выбранного поддерева.

<div class="t-table mt-4 text-xs">
<table>
<thead><tr><th>Задача</th><th>Как помогает chroot</th></tr></thead>
<tbody>
<tr><td>Тестирование ПО</td><td>использование альтернативных <code>/lib</code>, <code>/etc</code></td></tr>
<tr><td>Изоляция приложения</td><td>уменьшение части дерева, доступной по обычным абсолютным путям</td></tr>
<tr><td>Восстановление системы</td><td>работа с установленной ОС из Live-среды</td></tr>
<tr><td>Сборка и отладка</td><td>воспроизводимое окружение с выбранными программами и библиотеками</td></tr>
</tbody>
</table>
</div>

<div class="mt-4 p-3 border-l-4 border-amber-500 bg-amber-500/10">
Это <b>не новая файловая система</b> и не копия дерева: меняется только
каталог, с которого начинается разрешение абсолютных путей. Содержимое нового
корня необходимо подготовить заранее.
</div>

<Refs ids="man-chroot arch-chroot" />

<!--
Формулировка конспекта «создаёт новую изолированную файловую систему»
исправлена: chroot не создаёт файловую систему и не меняет mount table.
Утверждение об ограничении ущерба намеренно не вынесено в безусловную форму:
открытые дескрипторы, текущий каталог и привилегии могут оставить доступ за
пределами нового корня.
-->

---

# chroot не образует границу безопасности

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

**Механизм не изолирует:**

- сеть и пространство портов;
- процессы и их идентификаторы;
- пользователей и capabilities;
- IPC;
- системные вызовы;
- общее ядро ОС.

</div>
<div>

**Вызов не изменяет:**

- текущий рабочий каталог;
- уже открытые файловые дескрипторы;
- список точек монтирования;
- права доступа и идентификаторы процесса.

</div>
</div>

<div class="mt-4 p-3 border-l-4 border-red-500 bg-red-500/10">
Привилегированный процесс может выйти из неправильно подготовленного
<code>chroot jail</code>. Например, <Man p="chroot(2)" /> не меняет текущий
каталог, поэтому после вызова <code>.</code> может находиться вне нового
корня; сохранённый дескриптор также может ссылаться на внешний объект.
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Поэтому <code>chroot</code> следует рассматривать как операцию над
<b>разрешением путей</b>, а защиту строить с привлечением других механизмов.
</div>

<Refs ids="man-chroot" />

<!--
Исправлена грамматически и технически неточная фраза «не способен
пользователю root выйти»: правильный смысл противоположный – привилегированный
процесс при определённых условиях способен выйти. Не утверждаем, что любой
root всегда мгновенно выходит из любого chroot; приводим документированные
условия: cwd за пределами корня, открытые дескрипторы и повторный chroot.
-->

---
layout: section
---

# 1. Механизм chroot в Unix/Linux

<SectionTOC prefix="1" :current="3" :items="[
  'Краткий исторический обзор',
  'Назначение chroot',
  'Механизм работы chroot',
  'Практические примеры использования',
  'Заключение',
]" />

---

# Системный вызов chroot меняет только начало абсолютных путей

<div class="grid grid-cols-[1fr_1.2fr] gap-5 mt-3 items-start">
<div>

<CodeSnippet code="#include <unistd.h>
int chroot(const char *path);" title="chroot(2) · прототип" :numbers="false" fontSize="0.58rem" />

В Linux вызов доступен процессу с `CAP_SYS_CHROOT` в его пространстве имён
пользователя, а не просто процессу с именем `root`.

</div>
<div>

**До `chroot("/newroot")`:**

<TerminalCapture content="/etc/passwd → /etc/passwd" title="разрешение абсолютного пути" fontSize="0.55rem" />

**После `chroot("/newroot")`:**

<TerminalCapture content="/etc/passwd → /newroot/etc/passwd" title="новый корень процесса" fontSize="0.55rem" />

</div>
</div>

<div class="mt-2 p-3 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
Относительные пути продолжают разрешаться относительно текущего каталога.
Корень наследуется при <Man p="fork(2)" /> и сохраняется при
<Man p="execve(2)" />; текущий каталог вызов <code>chroot()</code> не меняет.
</div>

<Refs ids="man-chroot" />

<!--
Схема стрелок обозначает фактический объект при разрешении пути, а не
переписывание строки в пользовательской программе. В конспекте сказано
«только root»; уточнено по capabilities: проверяется CAP_SYS_CHROOT.
-->

---

# Минимальное chroot-окружение должно содержать программу и загрузчик

<div class="grid grid-cols-[1.25fr_1fr] gap-4 mt-2 items-start">
<div>

<TerminalCapture content="$ sudo chroot /tmp/chroot-test /bin/bash
chroot: failed to run command ‘/bin/bash’: No such file or directory
$ mkdir -p /tmp/chroot-test/bin
$ cp /bin/bash /tmp/chroot-test/bin/
$ sudo chroot /tmp/chroot-test /bin/bash
chroot: failed to run command ‘/bin/bash’: No such file or directory
$ ldd /bin/bash
    libtinfo.so.6 =&gt; /lib/x86_64-linux-gnu/libtinfo.so.6
    libc.so.6 =&gt; /lib/x86_64-linux-gnu/libc.so.6
    /lib64/ld-linux-x86-64.so.2" title="учебный пример · два разных ENOENT" fontSize="0.46rem">
  <TCallout :line="1" :col="1" :span="49" :n="1" />
  <TCallout :line="5" :col="1" :span="49" :n="2" />
  <TCallout :line="7" :col="1" :span="12" :n="3" />
</TerminalCapture>

</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<div class="space-y-2">
<div><span class="co-ball">1</span> сначала в новом корне отсутствует сам <code>/bin/bash</code></div>
<div><span class="co-ball">2</span> после копирования тот же текст ошибки может означать отсутствие интерпретатора ELF или нужной библиотеки</div>
<div><span class="co-ball">3</span> <code>ldd</code> показывает динамические зависимости конкретной сборки</div>
</div>
</div>
</div>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Одинаковое <code>ENOENT</code> не локализует причину: проверяют путь к
программе, интерпретатор ELF и библиотеки. Состав и пути зависят от ОС.
</div>

<Refs ids="man-chroot arch-chroot" />

<!--
Сохранён дидактический ход конспекта: два одинаковых сообщения имеют разные
причины. Список ldd сокращён и не должен копироваться как универсальный:
версии библиотек и пути зависят от дистрибутива. Для безопасного анализа
неизвестного исполняемого файла ldd не следует запускать без оговорок, но здесь
рассматривается штатный /bin/bash.
-->

---

# Полноценное окружение требует служебных файловых систем и очистки

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture content="$ sudo mkdir -p /tmp/chroot-test2/{proc,sys,dev,run}
$ sudo mount -t proc proc /tmp/chroot-test2/proc
$ sudo mount -t sysfs sysfs /tmp/chroot-test2/sys
$ sudo mount --rbind /dev /tmp/chroot-test2/dev
$ sudo mount --rbind /run /tmp/chroot-test2/run" title="подготовка · Ubuntu-подобная среда" fontSize="0.43rem" />

</div>
<div>

<TerminalCapture content="$ sudo chroot /tmp/chroot-test2 /bin/bash
(chroot) # …работа в окружении…
(chroot) # exit
$ sudo umount -R /tmp/chroot-test2/proc
$ sudo umount -R /tmp/chroot-test2/sys
$ sudo umount -R /tmp/chroot-test2/run
$ sudo umount -R /tmp/chroot-test2/dev" title="завершение · рекурсивное отмонтирование" fontSize="0.43rem" />

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
<code>--rbind</code> реплицирует <b>поддерево монтирований</b>, поэтому очистка
должна учитывать вложенные точки. Не существует общего правила, что
<code>umount -l</code> или перезагрузка обязательны: сначала завершают процессы
и проверяют <code>findmnt</code>, затем корректно отмонтируют всё поддерево.
</div>

<Refs ids="arch-chroot man-mount-ns" />

<!--
Команда sysfs исправлена: источником является имя файловой системы sysfs,
а не путь /sys. Рекомендация конспекта «чаще всего без -l не получится,
поэтому перезагрузка» слишком сильна и заменена явной очисткой. Пример не
универсален: набор монтирований зависит от задачи; не следует без необходимости
предоставлять окружению всё /dev или /run.
-->

---
layout: section
---

# 1. Механизм chroot в Unix/Linux

<SectionTOC prefix="1" :current="4" :items="[
  'Краткий исторический обзор',
  'Назначение chroot',
  'Механизм работы chroot',
  'Практические примеры использования',
  'Заключение',
]" />

---

# Практическое применение chroot связано с подготовленным окружением

<div class="grid grid-cols-3 gap-3 mt-4 text-xs">
<InfoCard icon="terminal" head="Изоляция приложения" fill="blue">
Минимальное дерево содержит исполняемый файл, библиотеки и конфигурацию.
Механизм ограничивает обычное разрешение путей, но не заменяет песочницу.
</InfoCard>
<InfoCard icon="info" head="Восстановление системы" fill="tint">
После загрузки Live-среды администратор монтирует корень повреждённой ОС и
служебные псевдофайловые системы, затем выполняет команды внутри неё.
</InfoCard>
<InfoCard icon="warning" head="Тестирование библиотек" fill="amber">
Альтернативные <code>/lib</code> и <code>/etc</code> позволяют проверить
приложение с другим набором зависимостей без замены основной среды.
</InfoCard>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10">
Во всех трёх сценариях результат определяется <b>содержимым нового корня</b>.
Для сетевых служб дополнительно требуются снижение привилегий и ограничение
доступных операций; одного <code>chroot</code> недостаточно.
</div>

<Refs ids="man-chroot arch-chroot wiki-chroot" />

<!--
Три практических примера конспекта сведены по общему критерию: какое
окружение требуется задаче. Убрано безусловное обещание, что процесс «не будет
иметь доступ» к остальной файловой системе: это зависит от cwd, дескрипторов,
привилегий и монтирований.
-->

---

# Восстановление системы: chroot переключает работу на смонтированный корень

<TerminalCapture content="$ sudo mount /dev/sda2 /mnt
$ sudo mount --rbind /dev /mnt/dev
$ sudo mount -t proc proc /mnt/proc
$ sudo mount --rbind /sys /mnt/sys
$ sudo chroot /mnt /bin/bash
(chroot) # …пакеты, конфигурация, initramfs…
(chroot) # exit" title="учебный сценарий · LiveCD → установленная ОС" fontSize="0.52rem">
  <TCallout :line="1" :col="1" :span="33" :n="1" />
  <TCallout :line="2" :col="1" :rows="3" :span="43" :n="2" />
  <TCallout :line="5" :col="1" :span="32" :n="3" />
</TerminalCapture>

<div class="grid grid-cols-3 gap-3 mt-3 text-xs">
<div><span class="co-ball">1</span> корень целевой ОС монтируется в <code>/mnt</code></div>
<div><span class="co-ball">2</span> служебные деревья делаются доступными внутри нового корня</div>
<div><span class="co-ball">3</span> оболочка и последующие команды наследуют новый корень</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Устройство <code>/dev/sda2</code> и набор операций – примеры, а не универсальный
рецепт. Перед завершением необходимо корректно отмонтировать подготовленные
деревья в обратном порядке.
</div>

<Refs ids="arch-chroot man-chroot" />

<!--
Сохранён сценарий восстановления: LiveCD, монтирование, chroot, установка
пакетов или пересборка initramfs. Для /proc используется новый proc mount,
а для /dev и /sys – рекурсивное bind-монтирование; это согласовано с тем, что
эти каталоги могут содержать вложенные монтирования.
-->

---
layout: section
---

# 1. Механизм chroot в Unix/Linux

<SectionTOC prefix="1" :current="5" :items="[
  'Краткий исторический обзор',
  'Назначение chroot',
  'Механизм работы chroot',
  'Практические примеры использования',
  'Заключение',
]" />

---

# chroot полезен, но его возможности ограничены

<div class="grid grid-cols-2 gap-5 mt-4">
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>Подходит для:</b>
<ul>
<li>восстановления системы;</li>
<li>тестирования и сборки;</li>
<li>legacy-сценариев;</li>
<li>подготовленного альтернативного корня.</li>
</ul>
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>Не заменяет:</b>
<ul>
<li>пространства имён;</li>
<li>ограничение системных вызовов;</li>
<li>разграничение ресурсов;</li>
<li>мандатное управление доступом.</li>
</ul>
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10">
Современные контейнеры являются логическим развитием идей изоляции
<code>chroot</code>, но строятся на <b>совокупности различных механизмов</b>,
а не на одном расширенном вызове <code>chroot()</code>.
</div>

<Refs ids="man-chroot man-namespaces" />

<!--
Заключение раздела формирует мост к namespaces. Сохранены выводы конспекта:
механизм исторически важен, прост и ограничен. Добавлено важное разграничение:
контейнер не равен chroot и не сводится к mount namespace.
-->

---
layout: section
---

# 2. Механизм Linux namespaces

<SectionTOC prefix="2" :current="1" :items="[
  'Краткий исторический обзор',
  'Назначение механизма',
  'Основные типы пространств имён',
  'API, идентификация и время жизни',
]" />

---

# Linux namespaces развивались по типам изолируемых ресурсов

<Timeline class="mt-4" height="15em" size="0.86em" :items="[
  { year: '2002 · 2.4.19', head: 'Mount', text: 'CLONE_NEWNS' },
  { year: '2006 · 2.6.19', head: 'UTS, IPC', text: 'hostname, System V IPC' },
  { year: '2008 · 2.6.24', head: 'PID, Network', text: 'PID; сетевая реализация\nзавершалась позднее' },
  { year: '2013 · 3.8', head: 'User', text: 'создание без\nпривилегий', hot: true },
  { year: '2016 · 4.6', head: 'Cgroup', text: 'представление\nиерархии cgroup' },
  { year: '2020 · 5.6', head: 'Time', text: 'monotonic и\nboottime clocks' },
]" />

<div class="mt-3 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Пространства имён – фундамент контейнерных технологий (LXC, Docker, Podman).
Они обеспечивают изоляцию представлений ресурсов <b>без запуска отдельного
ядра</b>; Linux 3.8 не сделал непривилегированным создание всех типов сразу.
</div>

<Refs ids="man-namespaces man-clone man-time-ns" />

<!--
История уточнена по версиям флагов. Network появился в 2.6.24, но man clone
отмечает завершение реализации примерно к 2.6.29. User namespace в 3.8 можно
создавать без привилегий; остальные типы требуют CAP_SYS_ADMIN в соответствующем
user namespace. Cgroup и Time добавлены – исходный список конспекта устарел.
-->

---
layout: section
---

# 2. Механизм Linux namespaces

<SectionTOC prefix="2" :current="2" :items="[
  'Краткий исторический обзор',
  'Назначение механизма',
  'Основные типы пространств имён',
  'API, идентификация и время жизни',
]" />

---

# Namespace даёт группе процессов собственное представление ресурса

**Пространство имён** (*namespace*) оборачивает глобальный системный ресурс
так, что процессам внутри него представляется собственный изолированный
экземпляр этого ресурса.

<BlockFlow class="mt-5" size="0.85em" :blocks="[
  { head: 'Процессы', sub: 'члены одного namespace' },
  { head: 'Представление ресурса', fill: 'accent', q: 'собственный экземпляр', sub: 'PID, mounts, network, UID/GID…' },
  { head: 'Ядро Linux', fill: 'dark', sub: 'общее для всех\nпространств имён' },
]" :arrows="['обращаются к', 'реализует']" />

<div class="grid grid-cols-2 gap-3 mt-4 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
Изменение ресурса видно другим членам того же namespace, но обычно невидимо
процессам вне его. Иерархия и распространение могут задавать исключения.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
Namespaces разрешают конфликты PID, портов и имён хостов, поддерживают запуск
приложений с иным окружением и лёгкую виртуализацию.
</div>
</div>

<Refs ids="man-namespaces" />

<!--
Определение близко к namespaces(7). Слово «изолированный» не следует понимать
как абсолютную взаимную невидимость: PID namespaces иерархичны, а shared mounts
передают операции между namespace. Эти исключения будут разобраны отдельно.
-->

---
layout: section
---

# 2. Механизм Linux namespaces

<SectionTOC prefix="2" :current="3" :items="[
  'Краткий исторический обзор',
  'Назначение механизма',
  'Основные типы пространств имён',
  'API, идентификация и время жизни',
]" />

---

# Восемь типов namespaces изолируют разные ресурсы

<div class="t-table text-xs mt-3">
<table>
<thead><tr><th>Тип</th><th>Флаг</th><th>Что изолируется</th></tr></thead>
<tbody>
<tr><td>Mount</td><td><code>CLONE_NEWNS</code></td><td>список монтирований</td></tr>
<tr><td>PID</td><td><code>CLONE_NEWPID</code></td><td>идентификаторы процессов</td></tr>
<tr><td>Network</td><td><code>CLONE_NEWNET</code></td><td>устройства, стеки, маршруты, правила, порты</td></tr>
<tr><td>User</td><td><code>CLONE_NEWUSER</code></td><td>UID/GID, capabilities и связанные атрибуты</td></tr>
<tr><td>IPC</td><td><code>CLONE_NEWIPC</code></td><td>System V IPC и очереди сообщений POSIX</td></tr>
<tr><td>UTS</td><td><code>CLONE_NEWUTS</code></td><td><code>hostname</code> и доменное имя NIS</td></tr>
<tr><td>Cgroup</td><td><code>CLONE_NEWCGROUP</code></td><td>корень представления cgroup</td></tr>
<tr><td>Time</td><td><code>CLONE_NEWTIME</code></td><td><code>CLOCK_MONOTONIC</code>, <code>CLOCK_BOOTTIME</code></td></tr>
</tbody>
</table>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Cgroup namespace <b>не ограничивает потребление</b> ресурсов – этим занимается
cgroup. Time namespace не виртуализирует <code>CLOCK_REALTIME</code>.
</div>

<Refs ids="man-namespaces man-ipc-ns man-cgroup-ns man-time-ns" />

<!--
Таблица дополнена Cgroup и Time. Для User указаны не только UID/GID, но и
capabilities. Особо разведены представление cgroup и управление ресурсами:
namespace меняет видимые корни, а контроллеры cgroup назначают пределы.
-->

---

# Изоляция не означает одинаковую семантику у всех типов

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

**Иерархические:**

- PID и User namespaces образуют деревья;
- процесс виден в своём PID namespace и всех предках;
- capabilities действуют с учётом владельца non-user namespace.

</div>
<div>

**Особые правила:**

- Mount namespaces допускают распространение операций;
- PID и Time изменяются через `*_for_children` при `unshare`/`setns`;
- IPC и Network имеют собственные правила освобождения объектов.

</div>
</div>

<div class="mt-4 p-3 border-l-4 border-teal-500 bg-teal-500/10">
Общий API создания и присоединения <b>не стирает различий</b> между типами.
Корректное утверждение о namespace должно указывать ресурс, направление
видимости и правила его жизненного цикла.
</div>

<Refs ids="man-namespaces man-pid-ns man-user-ns man-mount-ns" />

<!--
Этот синтетический слайд предотвращает ложное обобщение «один namespace =
одно полностью изолированное дерево». Он связывает таблицу типов с последующими
разделами и заранее вводит необходимые различия.
-->

---
layout: section
---

# 2. Механизм Linux namespaces

<SectionTOC prefix="2" :current="4" :items="[
  'Краткий исторический обзор',
  'Назначение механизма',
  'Основные типы пространств имён',
  'API, идентификация и время жизни',
]" />

---

# clone, unshare и setns выполняют разные операции

<div class="t-table text-xs mt-3">
<table>
<thead><tr><th>Интерфейс</th><th>Действие</th><th>Существенное ограничение</th></tr></thead>
<tbody>
<tr><td><Man p="clone(2)" /></td><td>создаёт процесс в новых namespace, заданных <code>CLONE_NEW*</code></td><td>дочерний процесс сразу становится членом новых namespace</td></tr>
<tr><td><Man p="unshare(2)" /></td><td>отделяет контекст вызывающего процесса</td><td>для PID и Time меняется namespace <b>будущих детей</b></td></tr>
<tr><td><Man p="setns(2)" /></td><td>присоединяет поток к существующему namespace по дескриптору</td><td>проверки capabilities и правила зависят от типа</td></tr>
</tbody>
</table>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Создание большинства типов требует <code>CAP_SYS_ADMIN</code>. User namespace –
исключение с Linux 3.8; если <code>CLONE_NEWUSER</code> указан вместе с другими
флагами, ядро создаёт его первым, и процесс получает capabilities для управления
остальными новыми namespace.
</div>

<Refs ids="man-namespaces man-clone man-unshare man-setns man-user-ns" />

<!--
Это ключевое исправление конспекта: PID namespace можно подготовить не только
через clone, но и через unshare/setns; в этих двух случаях вызывающий процесс
не меняет собственное членство. Для clone семантика иная: новый процесс сразу
оказывается в новом namespace.
-->

---

# /proc идентифицирует namespace и позволяет удерживать его

<TerminalCapture content="$ ls -l /proc/$$/ns
mnt  -&gt; mnt:[4026531840]
pid  -&gt; pid:[4026531836]
pid_for_children -&gt; pid:[4026531836]
net  -&gt; net:[4026531969]
user -&gt; user:[4026531837]
uts  -&gt; uts:[4026531838]" title="учебный пример · дескрипторы namespace в procfs" fontSize="0.5rem">
  <TCallout :line="2" :col="1" :span="31" :n="1" />
  <TCallout :line="3" :col="1" :span="55" :n="2" />
</TerminalCapture>

<div class="grid grid-cols-2 gap-4 mt-3 text-xs">
<div><span class="co-ball">1</span> одинаковые device ID и inode у ссылки означают один и тот же namespace; <code>lsns</code> показывает их списком</div>
<div><span class="co-ball">2</span> <code>pid_for_children</code> может отличаться от <code>pid</code>: именно он определяет namespace будущих детей</div>
</div>

<div class="mt-3 p-3 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
Namespace обычно исчезает после ухода последнего процесса, <b>но</b> открытый
дескриптор или bind mount ссылки <code>/proc/&lt;PID&gt;/ns/*</code> удерживает
его. Дочерние иерархические namespace и связанные монтирования также влияют
на время жизни.
</div>

<Refs ids="man-namespaces man-pid-ns" />

<!--
Пример сокращён до шести записей, хотя современная система показывает также
cgroup, ipc, time и time_for_children. Не выдаём номера inode за постоянные.
Время жизни исправлено: «завершение последнего процесса» – лишь базовое правило,
а не исчерпывающее условие уничтожения.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="1" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# Mount namespace изолирует список монтирований

**Пространство имён монтирования** (*mount namespace*) – механизм создания
собственных представлений иерархии каталогов, видимых процессам.

При создании через <Man p="clone(2)" /> или <Man p="unshare(2)" /> с флагом
`CLONE_NEWNS` новый список монтирований инициализируется **копией** списка
вызывающего процесса. После этого операции <Man p="mount(2)" /> и
<Man p="umount(2)" /> по умолчанию не изменяют другой namespace.

<div class="grid grid-cols-2 gap-4 mt-4">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Один и тот же объект – разные представления</b><br/>
Процессы в разных namespace видят разные иерархии, поскольку над общими
каталогами могут быть выполнены разные монтирования.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>Изоляция не абсолютна</b><br/>
При использовании общих поддеревьев операции монтирования и размонтирования
могут распространяться между репликами в разных namespace.
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
Применения: пользовательские представления ФС, изоляция рабочих каталогов,
монтирование нового <code>/proc</code> для PID namespace и собственный корень
контейнера.
</div>

<Refs ids="man-mount-ns man-clone man-unshare" />

<!--
Исправлена формула «свой список, видимый только процессам»: сам mountinfo
может быть прочитан через другой процесс при соответствующих правах; смысл в
том, что каждый namespace имеет собственный mount list. Различие между
изоляцией списка и изоляцией содержимого файлов подчёркивается отдельно.
-->

---

# Mount namespace и chroot решают разные задачи

<div class="t-table text-xs mt-4">
<table>
<thead><tr><th>Критерий</th><th><code>chroot()</code></th><th>Mount namespace</th></tr></thead>
<tbody>
<tr><td>Объект изменения</td><td>корневой каталог процесса</td><td>список монтирований группы процессов</td></tr>
<tr><td>Область</td><td>вызывающий процесс и наследники</td><td>все члены namespace</td></tr>
<tr><td>Монтирования</td><td>не создаёт и не копирует</td><td>новый namespace получает копию mount list</td></tr>
<tr><td>Распространение</td><td>не определяет правил</td><td>зависит от propagation type каждого mount</td></tr>
<tr><td>Граница безопасности</td><td>не образует</td><td>сам по себе не образует полноценную песочницу</td></tr>
</tbody>
</table>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10">
Mount namespace <b>дополняет</b> <code>chroot</code> и <code>pivot_root</code>,
но не является их буквальным обобщением: он управляет набором монтирований,
тогда как они меняют корень процесса или корневое монтирование.
</div>

<Refs ids="man-chroot man-mount-ns man-pivot-root" />

<!--
Фраза конспекта «Mount namespace – обобщение и расширение chroot» полезна как
интуиция, но неточна как определение. Сравнение по одинаковым критериям
показывает независимые операции. Удалено также неопределённое «изолирует события
файловой системы»: механизм относится к mount/umount, а не ко всем событиям ФС.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="2" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# Bind mount создаёт реплику монтирования, а не жёсткую ссылку

**Точка монтирования** (*mount point*) – файл или каталог, на который
смонтирован объект. **Бинд-монтирование** (*bind mount*) делает существующее
поддерево доступным в другом месте через <code>mount --bind</code> или
<Man p="mount(2)" /> с <code>MS_BIND</code>.

<div class="t-table text-xs mt-4">
<table>
<thead><tr><th>Свойство</th><th>Жёсткая ссылка</th><th>Bind mount</th></tr></thead>
<tbody>
<tr><td>Каталоги</td><td>обычным пользователям не создаются</td><td>поддерживаются</td></tr>
<tr><td>Границы ФС</td><td>ссылка остаётся в одной ФС</td><td>монтирование может связывать разные ФС</td></tr>
<tr><td>Что изменяется</td><td>запись каталога и счётчик ссылок inode</td><td>mount list в памяти ядра</td></tr>
<tr><td>Что видно после отмонтирования</td><td>ссылка остаётся</td><td>реплика исчезает из целевой точки</td></tr>
</tbody>
</table>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Bind mount не копирует содержимое и не создаёт независимую ФС: обе точки
представляют одно поддерево, а права доступа продолжают действовать.
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Сравнение сохранено из конспекта, но формулировка «жёсткая ссылка на каталог»
уточнена: в Linux такие ссылки запрещены для обычных операций. Bind mount
может показывать дерево вне chroot, если оно создано до смены корня и остаётся
внутри доступного mount list; это не нарушение путевого разрешения, а другой mount.
-->

---

# Peer group объединяет реплики, которые распространяют операции

**Группа точек монтирования** (*peer group*) – набор монтирований, которые
передают друг другу операции монтирования и размонтирования.

<TerminalCapture content="MS_SHARED /mnt  ──┐
                 ├─ peer group 1
MS_SHARED /tmp  ──┘   (реплика после mount --bind /mnt /tmp)
монтирование под /mnt/a → реплика под /tmp/a" title="схема · реплики одной peer group" fontSize="0.52rem" />

<div class="grid grid-cols-2 gap-4 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
Новая реплика входит в peer group при создании mount namespace или при
bind-монтировании существующего shared mount.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
«Непосредственно под» означает операцию над непосредственным дочерним mount.
Тип родителя определяет распространение этой операции.
</div>
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Схема конспекта с A/B/C на разных устройствах могла внушить, что администратор
произвольно объединяет несвязанные точки в группу. Исправлено: peer group
образуют реплики shared mount, создаваемые при bind/clone namespace. Новые
дочерние монтирования получают собственную peer group, а не номер родителя.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="3" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# Shared subtrees делают изоляцию монтирований контролируемой

Полная изоляция оказалась не всегда удобной: чтобы новый оптический диск стал
виден во всех namespace, первоначально требовалось монтировать его отдельно
в каждом. В **Linux 2.6.15** добавлены **общие поддеревья** (*shared subtrees*).

<BlockFlow class="mt-5" size="0.82em" :blocks="[
  { head: 'Исходный namespace', sub: 'mount /dev/sr0 /mntS/a', fill: 'accent' },
  { head: 'Peer group', q: 'MS_SHARED', sub: 'контролируемое\nраспространение', fill: 'amber' },
  { head: 'Другой namespace', sub: 'реплика /mntS/a\nпоявляется автоматически', fill: 'green' },
]" :arrows="['операция', 'репликация']" />

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Механизм обеспечивает автоматическое и контролируемое распространение
операций <code>mount</code>/<code>umount</code> между членами peer group.
«Событие» здесь – концептуальный термин, а не сообщение в пользовательской очереди.
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Сохранён пример CD-ROM и версия 2.6.15. Вместо бытового «событие монтирования»
на слайде используется «операция», а английский propagation event пояснён в
заметках. Главный вывод: namespace и propagation – ортогональные свойства.
-->

---

# Четыре propagation type задают направление распространения

<div class="t-table text-xs mt-3">
<table>
<thead><tr><th>Тип</th><th>Получает операции</th><th>Передаёт операции</th><th>Дополнительно</th></tr></thead>
<tbody>
<tr><td><code>MS_SHARED</code></td><td>от своей peer group</td><td>своей peer group</td><td>двусторонняя репликация</td></tr>
<tr><td><code>MS_PRIVATE</code></td><td>нет</td><td>нет</td><td>peer group отсутствует</td></tr>
<tr><td><code>MS_SLAVE</code></td><td>от главной peer group</td><td>главной группе – нет</td><td>одновременно может быть shared</td></tr>
<tr><td><code>MS_UNBINDABLE</code></td><td>нет</td><td>нет</td><td>запрещён bind mount; реплики вырезаются при rbind</td></tr>
</tbody>
</table>
</div>

<div class="grid grid-cols-2 gap-3 mt-3 text-xs">
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
Тип – характеристика <b>монтирования</b>, а не namespace. В одном namespace
сосуществуют монтирования разных типов.
</div>
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
Решение принимается по <b>непосредственно родительскому</b> mount. Для операций
под новым дочерним mount учитывается уже его тип.
</div>
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Таблица исправляет слишком широкое «не передаёт события членам группы» для
slave: slave не передаёт master, но slave+shared может передавать своей peer
group и slaves. MS_UNBINDABLE не просто аналог private: запрещает bind и
предотвращает mount explosion при рекурсивной репликации.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="4" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# mountinfo связывает mount ID, родителя и propagation type

<TerminalCapture content="77 61 8:17 / /mntS rw,relatime shared:1 - ext4 /dev/sdb1 rw
83 61 8:15 / /mntP rw,relatime - ext4 /dev/sdb2 rw
168 167 8:22 / /mntY rw,relatime master:2 - ext4 /dev/sdb3 rw" title="учебный фрагмент · /proc/&lt;PID&gt;/mountinfo" fontSize="0.43rem">
  <TCallout :line="1" :col="1" :span="68" :n="1" />
  <TCallout :line="2" :col="1" :span="62" :n="2" />
  <TCallout :line="3" :col="1" :span="71" :n="3" />
</TerminalCapture>

<div class="grid grid-cols-3 gap-3 mt-3 text-xs">
<div><span class="co-ball">1</span> <code>shared:N</code> – shared mount и его peer group; ID могут использоваться повторно после исчезновения группы</div>
<div><span class="co-ball">2</span> отсутствие optional fields – private mount; <code>unbindable</code> обозначает соответствующий тип</div>
<div><span class="co-ball">3</span> <code>master:N</code> – slave главной группы <code>N</code>; возможен дополнительный <code>propagate_from:N</code></div>
</div>

<div class="mt-3 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Первые поля: <code>mount ID</code>, <code>parent ID</code>, <code>major:minor</code>,
корень в ФС и точка монтирования. Разделитель <code>-</code> отделяет optional
fields от типа ФС, источника и superblock options.
</div>

<Refs ids="man-mountinfo man-mount-ns" />

<!--
В отличие от конспекта, показан propagate_from и пояснено, что идентификаторы
peer group не являются вечными глобальными именами. mount ID и parent ID новых
реплик различаются, тогда как shared:N совпадает у членов одной peer group.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="5" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# При клонировании namespace сохраняется тип, но меняется mount ID

<TerminalCapture content="sh1# mount --make-shared /mntS
sh1# mount --make-private /mntP
sh1# grep /mnt /proc/self/mountinfo | sed 's/ - .*//'
77 61 8:17 / /mntS rw,relatime shared:1
83 61 8:15 / /mntP rw,relatime
sh2$ PS1='sh2# ' sudo unshare -m --propagation unchanged sh
sh2# grep /mnt /proc/self/mountinfo | sed 's/ - .*//'
222 145 8:17 / /mntS rw,relatime shared:1
225 145 8:15 / /mntP rw,relatime" title="пример mount_namespaces(7) · два namespace" fontSize="0.43rem">
  <TCallout :line="4" :col="1" :span="42" :n="1" />
  <TCallout :line="7" :col="1" :span="65" :n="2" />
  <TCallout :line="9" :col="1" :span="44" :n="3" />
</TerminalCapture>

<div class="mt-2 grid grid-cols-3 gap-3 text-xs">
<div><span class="co-ball">1</span> исходный shared mount входит в peer group 1</div>
<div><span class="co-ball">2</span> <code>--propagation unchanged</code> отменяет действие util-linux <code>--make-rprivate /</code></div>
<div><span class="co-ball">3</span> mount ID новый, propagation type и peer group сохранены</div>
</div>

<Refs ids="man-mount-ns man-unshare-cli" />

<!--
Этот самосогласованный пример заменяет вывод конспекта с противоречивым
«ID=216» при фактическом shared:261. Современный unshare(1) по умолчанию
делает mounts private, поэтому без unchanged демонстрация распространения не
получится. Системd обычно делает mounts shared при загрузке, но это не правило
для каждого нового mount в любой конфигурации.
-->

---

# MS_SHARED распространяет операции в обоих направлениях

<div class="grid grid-cols-2 gap-4 mt-2 items-start">
<div>

<TerminalCapture content="sh1# mkdir /mntS/a /mntP/b
sh1# mount -t tmpfs tmpfs /mntS/a
sh1# mount -t tmpfs tmpfs /mntP/b
sh1# grep /mnt /proc/self/mountinfo | sed 's/ - .*//'
77 61 8:17 / /mntS rw,relatime shared:1
83 61 8:15 / /mntP rw,relatime
178 77 0:55 / /mntS/a rw,relatime shared:2" title="исходный namespace · shared и private" fontSize="0.4rem" />

</div>
<div>

<TerminalCapture content="sh2# grep /mnt /proc/self/mountinfo | sed 's/ - .*//'
222 145 8:17 / /mntS rw,relatime shared:1
225 145 8:15 / /mntP rw,relatime
179 222 0:55 / /mntS/a rw,relatime shared:2
sh2# mkdir /mntS/c
sh2# mount -t tmpfs tmpfs /mntS/c
# реплика c появляется и в исходном namespace" title="операции в обе стороны" fontSize="0.4rem" />

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
Монтирование под <code>/mntP</code> не распространяется. Монтирование под
<code>/mntS</code> реплицируется; дочерние mounts получают <b>новую общую</b>
peer group (<code>shared:2</code>), а не peer group родителя (<code>shared:1</code>).
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Исправлены два объяснения конспекта: дочерний mount не просто «наследует тип»,
а получает новую peer group; распространение работает и из нового namespace в
исходный. В примечании к c в конспекте была неверная группа 64 вместо 444;
здесь использован один согласованный shared:2 для a и отдельная группа для c.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="6" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# MS_SLAVE принимает операции от master, но не возвращает их

<TerminalCapture content="sh1# mount --make-shared /mntY
sh1# grep /mntY /proc/self/mountinfo | sed 's/ - .*//'
133 83 8:22 / /mntY rw,relatime shared:2
sh2$ sudo unshare -m --propagation unchanged sh
sh2# mount --make-slave /mntY
sh2# grep /mntY /proc/self/mountinfo | sed 's/ - .*//'
169 167 8:22 / /mntY rw,relatime master:2" title="пример mount_namespaces(7) · shared → slave" fontSize="0.45rem">
  <TCallout :line="3" :col="1" :span="42" :n="1" />
  <TCallout :line="6" :col="1" :span="29" :n="2" />
  <TCallout :line="8" :col="1" :span="45" :n="3" />
</TerminalCapture>

<div class="grid grid-cols-3 gap-3 mt-3 text-xs">
<div><span class="co-ball">1</span> в исходном namespace mount shared в группе 2</div>
<div><span class="co-ball">2</span> реплика в новом namespace переводится в slave</div>
<div><span class="co-ball">3</span> <code>master:2</code> обозначает источник распространения, а не тип <code>MS_MASTER</code></div>
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Сохранена последовательность примера MS_SLAVE. Важно: make-slave применяется к
shared mount; если shared был единственным членом peer group, результатом может
быть private. Тег master:N не означает отдельный propagation type MS_MASTER.
-->

---

# Slave+shared передаёт операции дальше по своей peer group

<div class="grid grid-cols-2 gap-4 mt-3">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<b>master → slave</b><br/>
Операция под исходным shared mount появляется под slave mount. Новая реплика
становится slave соответствующей дочерней peer group.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<b>slave ↛ master</b><br/>
Операция, выполненная под slave, не возвращается в главную группу. Новый
дочерний mount под чистым slave по умолчанию private.
</div>
</div>

<BlockFlow class="mt-4" size="0.78em" :blocks="[
  { head: 'Master peer group', fill: 'accent', sub: 'MS_SHARED' },
  { head: 'Slave + shared', fill: 'amber', sub: 'получает от master\nимеет свою peer group' },
  { head: 'Своя peer group / slaves', fill: 'green', sub: 'получает операции\nот slave+shared' },
]" :arrows="['master → slave', 'shared → peers']" />

<div class="mt-4 p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
Утверждение «slave ничего никому не передаёт» неверно для состояния
<b>slave+shared</b>: такой mount получает от главной группы и распространяет
членам своей peer group и собственным slaves.
</div>

<Refs ids="man-mount-ns kernel-shared-subtree" />

<!--
Этот слайд исправляет возможное чрезмерное обобщение исходного определения
MS_SLAVE. Для практической изоляции контейнера обычно выбирают private или
slave рекурсивно, но результат зависит от владельца user namespace: менее
привилегированный mount namespace получает shared mounts как slave и locked mounts.
-->

---
layout: section
---

# 3. Пространство имён Mount

<SectionTOC prefix="3" :current="7" :items="[
  'Пространство имён монтирования',
  'Группы точек монтирования (peer groups)',
  'Общие поддеревья (shared subtrees)',
  'Файл <code>/proc/&lt;PID&gt;/mountinfo</code>',
  'Пример: MS_PRIVATE и MS_SHARED',
  'Пример: MS_SLAVE',
  'Пример: аналог chroot-jail',
]" />

---

# pivot_root переключает корневое монтирование внутри namespace

<TerminalCapture content="$ sudo unshare --mount /bin/bash
(mount ns) # mount --make-rprivate /
(mount ns) # mount -t tmpfs tmpfs /mnt
(mount ns) # mkdir -p /mnt/{bin,tmp}
(mount ns) # cp /bin/busybox /mnt/bin/
(mount ns) # ln -s busybox /mnt/bin/sh
(mount ns) # cd /mnt
(mount ns) # mkdir oldroot
(mount ns) # pivot_root . oldroot
(mount ns) # umount -l /oldroot
(mount ns) # rmdir /oldroot
(mount ns) # /bin/sh" title="учебный пример · новая корневая tmpfs" fontSize="0.43rem">
  <TCallout :line="2" :col="1" :span="38" :n="1" />
  <TCallout :line="3" :col="1" :span="39" :n="2" />
  <TCallout :line="9" :col="1" :span="35" :n="3" />
  <TCallout :line="10" :col="1" :span="31" :n="4" />
</TerminalCapture>

<div class="mt-2 grid grid-cols-4 gap-2 text-xs">
<div><span class="co-ball">1</span> запрещаем распространение</div>
<div><span class="co-ball">2</span> новый корень – отдельный mount</div>
<div><span class="co-ball">3</span> старый root перемещается под новый</div>
<div><span class="co-ball">4</span> старый root отсоединяется</div>
</div>

<Refs ids="man-pivot-root man-mount-ns man-unshare-cli" />

<!--
Сохранена схема аналога chroot-jail из конспекта. Добавлено условие: new_root
должен быть mount point, put_old находиться под ним, а соответствующие parent
mounts не должны быть shared. chdir('/') после pivot_root рекомендуется в общем
случае; здесь cd /mnt выполнен до pivot_root, поэтому cwd уже находится на new root.
-->

---

# Новый корень не скрывает общее ядро и не удаляет хостовые файлы

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

<TerminalCapture content="(mount ns) # touch /from-newns.txt
(mount ns) # /bin/mkdir -p /tmp/from-newns
(mount ns) # ls /
bin  from-newns.txt  tmp
(mount ns) # exit
$ ls /from-newns.txt /tmp/from-newns
ls: cannot access …: No such file or directory" title="результат · изменения остались в tmpfs нового namespace" fontSize="0.43rem" />

</div>
<div>

**Почему файлы не видны на хосте:**

- `/mnt` был новым `tmpfs`, а не bind mount хостового каталога;
- после `pivot_root` запись шла в этот `tmpfs`;
- после завершения последнего процесса namespace и его mounts исчезают, если их не удерживают ссылки.

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Если новый корень – bind mount <code>/container/root</code>, файлы остаются
видны на хосте по этому пути. <b>Mount namespace изолирует представление,
а не содержимое общего хранилища.</b> Для полноценного контейнера также нужны
PID, User, Network namespaces и другие ограничения.
</div>

<Refs ids="man-pivot-root man-mount-ns man-namespaces" />

<!--
Исправлено потенциально misleading противопоставление «изолированная ФС»:
в исходном примере недоступность файлов объясняется новым tmpfs, тогда как в
последующем домашнем контейнере тот же mount namespace намеренно оставляет
файл видимым через /container/root. Оба результата согласованы моделью.
-->

---
layout: section
---

# 4. Пространство имён PID

<SectionTOC prefix="4" :current="1" :items="[
  'Иерархия идентификаторов процессов',
  'Создание namespace и его init',
  'Пример создания PID namespace в коде',
  'Вложенные namespace и <code>/proc</code>',
]" />

---

# PID namespace нумерует процессы заново, начиная с PID 1

**PID namespace** изолирует пространство идентификаторов процессов: в разных
namespace одинаковый PID может обозначать разные процессы. В новом namespace
нумерация начинается с **1**.

<TerminalCapture content="Исходный PID namespace
└─ launcher                         PID 4633
   └─ child                         PID 4634 / PID 1 в дочернем NS
      └─ grandchild                 PID 4635 / PID 2 в дочернем NS
                                           / PID 1 во вложенном NS" title="схема · один процесс имеет PID на каждом видимом уровне" fontSize="0.52rem" />

<div class="grid grid-cols-2 gap-4 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
Процесс видим в собственном PID namespace и во <b>всех прямых предках</b>.
В каждом таком уровне у него свой PID.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
Процессы дочернего namespace не видят процессы родительского; обратное
утверждение неверно – предки видят потомков.
</div>
</div>

<Refs ids="man-pid-ns" />

<!--
Исправлена фраза о нескольких «полностью изолированных» деревьях: namespace
образуют иерархию с однонаправленной видимостью. Системные вызовы с PID
используют идентификатор, видимый в namespace вызывающего процесса. getpid
возвращает PID в namespace, где процесс был создан.
-->

---
layout: section
---

# 4. Пространство имён PID

<SectionTOC prefix="4" :current="2" :items="[
  'Иерархия идентификаторов процессов',
  'Создание namespace и его init',
  'Пример создания PID namespace в коде',
  'Вложенные namespace и <code>/proc</code>',
]" />

---

# CLONE_NEWPID действует на ребёнка, а не всегда на вызывающего процесс

<div class="t-table text-xs mt-3">
<table>
<thead><tr><th>Операция</th><th>Где оказывается первый процесс с PID 1</th></tr></thead>
<tbody>
<tr><td><code>clone(CLONE_NEWPID)</code></td><td>новый дочерний процесс немедленно входит в новый namespace</td></tr>
<tr><td><code>unshare(CLONE_NEWPID)</code></td><td>вызывающий остаётся на месте; первый последующий ребёнок входит в новый namespace</td></tr>
<tr><td><code>setns(fd, CLONE_NEWPID)</code></td><td>меняется namespace последующих детей; целью может быть текущий или descendant namespace</td></tr>
<tr><td><code>unshare --pid --fork</code></td><td>утилита создаёт ребёнка, поэтому запускаемая программа получает PID 1</td></tr>
</tbody>
</table>
</div>

<div class="mt-4 p-3 border-l-4 border-red-500 bg-red-500/10">
Членство процесса в PID namespace определяется при создании и впоследствии
<b>не изменяется</b>. <code>/proc/&lt;PID&gt;/ns/pid_for_children</code> может
меняться, а <code>/proc/&lt;PID&gt;/ns/pid</code> – нет.
</div>

<Refs ids="man-pid-ns man-clone man-unshare man-setns man-unshare-cli" />

<!--
Утверждение конспекта «только в момент порождения clone» неверно для способа
создания namespace, хотя членство конкретного процесса действительно назначается
при его создании. В таблице разведены эти два утверждения. Для CLI обязателен
--fork, иначе программа, заменяющая unshare через exec, останется в прежнем NS.
-->

---

# Namespace init отвечает за жизненный цикл потомков

Первый процесс нового PID namespace получает PID 1 и выполняет особую роль:

- становится предком осиротевших процессов этого namespace, если ближайший
  предок не назначен *child subreaper*;
- должен корректно обрабатывать сигналы и собирать zombie-потомков;
- защищён от случайных сигналов членов namespace без установленного обработчика;
- его завершение заставляет ядро завершить остальные процессы namespace через
  `SIGKILL`; дальнейшие попытки создать там процесс завершаются `ENOMEM`.

<div class="mt-4 p-3 border-l-4 border-amber-500 bg-amber-500/10">
PID 1 в namespace – не новый экземпляр системного <code>systemd</code>, а первый
процесс с особыми правилами ядра. Его родитель находится в предке namespace,
поэтому <code>getppid()</code> у PID 1 возвращает <b>0</b>.
</div>

<Refs ids="man-pid-ns" />

<!--
Фраза «при уничтожении namespace PID 1 должен собрать все zombie» заменена
полной семантикой. PID 1 нужен на протяжении жизни namespace; его смерть не
штатная очистка, а завершение всего namespace. Вопрос zombie относится к
функции init/reaper и корректной реализации контейнерного запуска.
-->

---
layout: section
---

# 4. Пространство имён PID

<SectionTOC prefix="4" :current="3" :items="[
  'Иерархия идентификаторов процессов',
  'Создание namespace и его init',
  'Пример создания PID namespace в коде',
  'Вложенные namespace и <code>/proc</code>',
]" />

---

# clone создаёт ребёнка с PID 1 в новом namespace

<CodeSnippet code="static int child_fn(void *arg) {
    printf(&quot;[child] PPID=%ld PID=%ld\n&quot;,
           (long)getppid(), (long)getpid());
    return 0;
}
int main(void) {
    static char child_stack[1048576];
    pid_t child_pid = clone(child_fn, child_stack + sizeof(child_stack),
                            CLONE_NEWPID | SIGCHLD, NULL);
    if (child_pid == -1) {
        perror(&quot;clone&quot;);
        return EXIT_FAILURE;
    }
    printf(&quot;[parent] child PID=%ld\n&quot;, (long)child_pid);
    waitpid(child_pid, NULL, 0);
    return 0;
}" title="01_isolation__pid_namespace.c · адаптированный фрагмент" :numbers="false" fontSize="0.47rem">
  <TCallout :line="8" :col="3" :span="67" :rows="2" :n="1" />
  <TCallout :line="14" :col="5" :span="34" :n="2" />
</CodeSnippet>

<div class="mt-2 p-2 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
<span class="co-ball">1</span> флаг <code>CLONE_NEWPID</code> помещает ребёнка
в новый namespace; <span class="co-ball">2</span> родитель получает PID ребёнка
в <b>своём</b> namespace и дожидается его завершения.
</div>

<Refs ids="man-clone man-pid-ns" />

<!--
Код конспекта сохранён по структуре, но добавлены сигнатура child_fn(void *),
проверка ошибки clone и перенос длинных строк. Без проверки ошибки вывод -1
можно ошибочно принять за обычный PID. Для создания namespace без user namespace
требуется CAP_SYS_ADMIN в текущем user namespace.
-->

---

# Один и тот же ребёнок имеет разные PID у родителя и внутри

<TerminalCapture content="$ sudo ./pid_namespace
[parent] parent PID=4298
[parent] child PID=4299
[child]  PPID=0 PID=1
$ ./pid_namespace
clone: Operation not permitted" title="учебный результат · PID зависят от точки наблюдения" fontSize="0.55rem">
  <TCallout :line="2" :col="1" :span="27" :n="1" />
  <TCallout :line="3" :col="1" :span="25" :n="2" />
  <TCallout :line="3" :col="1" :span="35" :n="3" />
  <TCallout :line="6" :col="1" :span="31" :n="4" />
</TerminalCapture>

<div class="grid grid-cols-4 gap-3 mt-4 text-xs">
<div><span class="co-ball">1</span> родитель виден под обычным PID исходного namespace</div>
<div><span class="co-ball">2</span> возврат <code>clone</code> – PID ребёнка в исходном namespace</div>
<div><span class="co-ball">3</span> внутри нового namespace ребёнок – PID 1, PPID 0</div>
<div><span class="co-ball">4</span> без необходимых привилегий вызов возвращает <code>EPERM</code></div>
</div>

<Refs ids="man-clone man-pid-ns" />

<!--
Вывод конспекта исправлен: строки про «new namespace» для варианта без
CLONE_NEWPID вводили в заблуждение. Здесь показан только вариант с новым NS и
отдельный отказ непривилегированного запуска. Конкретные PID иллюстративны.
-->

---
layout: section
---

# 4. Пространство имён PID

<SectionTOC prefix="4" :current="4" :items="[
  'Иерархия идентификаторов процессов',
  'Создание namespace и его init',
  'Пример создания PID namespace в коде',
  'Вложенные namespace и <code>/proc</code>',
]" />

---

# Вложенность создаёт цепочку PID для одного процесса

<TerminalCapture content="$ sudo ./nested_pid_namespace 180 &amp;
[parent]  parent PID=4633
[parent]  child PID=4634
[child 1] PPID=0 PID=1
[child 1] grandchild PID=2
[child 2] PPID=0 PID=1
$ sudo ps --forest -o pid,pidns,args -p 4633,4634,4635
  PID      PIDNS COMMAND
 4633 4026531836 ./nested_pid_namespace 180
 4634 4026532386  \_ ./nested_pid_namespace 180
 4635 4026532387      \_ ./nested_pid_namespace 180" title="учебный пример · два новых PID namespace" fontSize="0.46rem">
  <TCallout :line="4" :col="1" :span="25" :n="1" />
  <TCallout :line="5" :col="1" :span="30" :n="2" />
  <TCallout :line="6" :col="1" :span="24" :n="3" />
  <TCallout :line="12" :col="1" :span="50" :n="4" />
</TerminalCapture>

<div class="mt-2 grid grid-cols-4 gap-2 text-xs">
<div><span class="co-ball">1</span> первый ребёнок: PID 1 в первом новом NS</div>
<div><span class="co-ball">2</span> он же видит внука как PID 2</div>
<div><span class="co-ball">3</span> внук: PID 1 во втором новом NS</div>
<div><span class="co-ball">4</span> с хоста видны PID и inode namespace всех трёх процессов</div>
</div>

<Refs ids="man-pid-ns man-clone" />

<!--
Исправлена подпись child 2: в исходном коде первая строка фактически печатает
getppid, хотя называется Child's PID. Здесь имена соответствуют вызовам.
Максимальная глубина вложенности PID namespaces – 32 с Linux 3.7. pstree сам
по себе не показывает PIDNS; для этого используется ps -o pidns или lsns.
-->

---

# Для осмысленного ps внутри PID namespace нужен новый /proc

`/proc` показывает процессы, видимые в PID namespace **процесса, который
смонтировал этот экземпляр procfs**. Смена PID namespace сама по себе не
перестраивает уже смонтированный `/proc`.

<TerminalCapture content="$ sudo unshare --pid --fork --mount-proc sh
# readlink /proc/self
1
# ps -o pid,ppid,args
  PID  PPID COMMAND
    1     0 sh
    3     1 ps -o pid,ppid,args" title="пример unshare(1) · новый PID namespace и procfs" fontSize="0.5rem">
  <TCallout :line="1" :col="1" :span="45" :n="1" />
  <TCallout :line="2" :col="1" :span="23" :n="2" />
  <TCallout :line="4" :col="1" :span="27" :rows="2" :n="3" />
</TerminalCapture>

<div class="mt-3 grid grid-cols-3 gap-3 text-xs">
<div><span class="co-ball">1</span> <code>--fork</code> создаёт первого члена</div>
<div><span class="co-ball">2</span> <code>readlink /proc/self</code> сообщает PID 1</div>
<div><span class="co-ball">3</span> <code>ps</code> видит только новый namespace благодаря новому procfs</div>
</div>

<Refs ids="man-pid-ns man-unshare-cli" />

<!--
--mount-proc неявно создаёт mount namespace, чтобы не закрыть /proc других
программ. В коде домашнего контейнера аналогичная операция – mount proc после
создания Mount и PID namespaces. Существующий /proc может продолжать показывать
процессы хоста, поэтому один PID namespace не гарантирует ожидаемый вывод ps.
-->

---
layout: section
---

# 5. Сетевое пространство имён

<SectionTOC prefix="5" :current="1" :items="[
  'Изоляция сетевого стека и API',
  'Пример: loopback в новом namespace',
  'Пример: соединение с хостом через veth',
]" />

---

# Network namespace предоставляет отдельный сетевой стек

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

**Изолируются:**

- сетевые устройства и интерфейсы;
- IPv4/IPv6 protocol stacks;
- IP-адреса и таблицы маршрутизации;
- правила firewall;
- пространство портов и сокеты;
- `/proc/net`, `/sys/class/net`, часть `/proc/sys/net`;
- абстрактные сокеты Unix domain.

</div>
<div>

**Создание и присоединение:**

- <Man p="clone(2)" /> / <Man p="unshare(2)" /> с `CLONE_NEWNET`;
- <Man p="setns(2)" /> по дескриптору namespace;
- `ip netns add`, `ip netns exec` для именованных namespace;
- потомки наследуют network namespace родителя.

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Физическое устройство находится ровно в одном network namespace. Пара
<code>veth</code> образует pipe-like связь между namespace; при удалении
namespace содержащиеся в нём veth-устройства уничтожаются.
</div>

<Refs ids="man-network-ns man-ip-netns man-setns" />

<!--
Список дополнен абстрактными Unix sockets, которые легко ошибочно считать
глобальными. Сетевая изоляция не эквивалентна сетевой безопасности: маршрутизация,
firewall и capabilities определяют, какие соединения реально возможны.
-->

---

# Именованный network namespace удерживается bind mount

<BlockFlow class="mt-4" size="0.8em" :blocks="[
  { head: 'ip netns add ns1', mono: true, sub: 'создание network namespace' },
  { head: '/run/netns/ns1', mono: true, fill: 'accent', sub: 'именованный объект\n(через /var/run → /run)' },
  { head: 'setns(2) / nsenter', mono: true, sub: 'присоединение по\nфайловому дескриптору' },
]" :arrows="['bind mount', 'open']" />

<div class="grid grid-cols-2 gap-4 mt-4 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
Открытый дескриптор <code>/run/netns/ns1</code> удерживает namespace.
<code>ip netns delete</code> удаляет имя, но namespace может продолжать
существовать, пока есть процессы или другие пользователи.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
Это <b>не обычный файл с конфигурацией</b>, а точка bind mount ссылки на
namespace. <code>ip netns exec</code> дополнительно управляет mount namespace
и файлами из <code>/etc/netns/NAME/</code>.
</div>
</div>

<Refs ids="man-ip-netns man-namespaces man-setns" />

<!--
Исправлено «ip создаёт файл, достаточно открыть»: формально ip-netns создаёт
именованный объект через bind mount. Различие важно при удалении: unlink имени
и уничтожение namespace не совпадают, если его ещё используют.
-->

---
layout: section
---

# 5. Сетевое пространство имён

<SectionTOC prefix="5" :current="2" :items="[
  'Изоляция сетевого стека и API',
  'Пример: loopback в новом namespace',
  'Пример: соединение с хостом через veth',
]" />

---

# Новый network namespace имеет собственный выключенный loopback

<TerminalCapture content="$ sudo ip netns add ns1
$ sudo ip netns exec ns1 ip addr show lo
1: lo: &lt;LOOPBACK&gt; mtu 65536 qdisc noop state DOWN
$ sudo ip netns exec ns1 ping -c 1 127.0.0.1
ping: connect: Network is unreachable
$ sudo ip netns exec ns1 ip link set lo up
$ sudo ip netns exec ns1 ping -c 1 127.0.0.1
64 bytes from 127.0.0.1: icmp_seq=1 ttl=64 time=0.029 ms
$ sudo ip netns delete ns1" title="учебный пример · ip netns и lo" fontSize="0.46rem">
  <TCallout :line="3" :col="1" :span="55" :n="1" />
  <TCallout :line="5" :col="1" :span="37" :n="2" />
  <TCallout :line="6" :col="1" :span="48" :n="3" />
  <TCallout :line="8" :col="1" :span="65" :n="4" />
</TerminalCapture>

<div class="grid grid-cols-4 gap-3 mt-3 text-xs">
<div><span class="co-ball">1</span> начально доступен <code>lo</code> в состоянии DOWN</div>
<div><span class="co-ball">2</span> без активного <code>lo</code> loopback-трафик не проходит</div>
<div><span class="co-ball">3</span> подъём интерфейса меняет только новый namespace</div>
<div><span class="co-ball">4</span> собственный <code>127.0.0.1</code> отвечает локально</div>
</div>

<Refs ids="man-ip-netns man-network-ns" />

<!--
Сохранён пример конспекта, ping ограничен одним пакетом для детерминированного
транскрипта. Loopback нового namespace отделён от loopback хоста. Создание
namespace не настраивает маршруты наружу и не даёт доступа в Интернет.
-->

---
layout: section
---

# 5. Сетевое пространство имён

<SectionTOC prefix="5" :current="3" :items="[
  'Изоляция сетевого стека и API',
  'Пример: loopback в новом namespace',
  'Пример: соединение с хостом через veth',
]" />

---

# Пара veth соединяет сетевые namespace через два конца

<TerminalCapture content="$ sudo ip netns add ns2
$ sudo ip link add veth0 type veth peer name veth1
$ sudo ip link set veth1 netns ns2
$ sudo ip addr add 10.0.0.1/24 dev veth0
$ sudo ip link set veth0 up
$ sudo ip netns exec ns2 ip addr add 10.0.0.2/24 dev veth1
$ sudo ip netns exec ns2 ip link set veth1 up
$ sudo ip netns exec ns2 ip route add default via 10.0.0.1
$ sudo ip netns exec ns2 ping -c 1 10.0.0.1
64 bytes from 10.0.0.1: icmp_seq=1 ttl=64 time=0.035 ms" title="учебный пример · veth между хостом и ns2" fontSize="0.43rem">
  <TCallout :line="2" :col="1" :span="56" :n="1" />
  <TCallout :line="3" :col="1" :span="38" :n="2" />
  <TCallout :line="4" :col="1" :rows="4" :span="69" :n="3" />
  <TCallout :line="8" :col="1" :span="70" :n="4" />
</TerminalCapture>

<div class="grid grid-cols-4 gap-3 mt-2 text-xs">
<div><span class="co-ball">1</span> создана связанная пара</div>
<div><span class="co-ball">2</span> один конец перенесён в ns2</div>
<div><span class="co-ball">3</span> назначены адреса и подняты оба конца</div>
<div><span class="co-ball">4</span> default route ведёт через хост</div>
</div>

<Refs ids="man-network-ns man-ip-netns" />

<!--
Исправлена опечатка venth1 и пояснение: default gateway относится к ns2,
адрес 10.0.0.1 принадлежит хостовому концу veth0. Перенос интерфейса удаляет его
из списка исходного namespace, но не разрывает связь пары.
-->

---

# Доступ наружу требует маршрутизации и NAT на хосте

<BlockFlow class="mt-4" size="0.76em" :blocks="[
  { head: 'ns2 · 10.0.0.2', mono: true, sub: 'default via 10.0.0.1' },
  { head: 'veth · 10.0.0.0/24', mono: true, fill: 'accent', sub: 'канал между namespace' },
  { head: 'Хост', sub: 'IP forwarding\n+ FORWARD policy', fill: 'amber' },
  { head: 'Внешняя сеть', sub: 'source NAT\nна enp0s3', fill: 'green' },
]" :arrows="['пакет', 'маршрут', 'MASQUERADE']" />

<TerminalCapture content="$ sudo sysctl -w net.ipv4.ip_forward=1
$ sudo iptables -t nat -A POSTROUTING -s 10.0.0.0/24 -o enp0s3 -j MASQUERADE
$ sudo iptables -A FORWARD -i veth0 -o enp0s3 -j ACCEPT
$ sudo iptables -A FORWARD -i enp0s3 -o veth0 \
    -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT" title="хост · пример правил для исходящих соединений" fontSize="0.43rem" />

<div class="mt-2 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
Это конфигурация <b>хоста</b>, а не свойство network namespace. Имя внешнего
интерфейса, firewall и policy зависят от системы; без этих шагов пинг своего
<code>10.0.0.1</code> может работать, а внешний адрес – нет.
</div>

<Refs ids="man-network-ns man-ip-netns" />

<!--
В конспекте маскарадинг ошибочно описан как настройка «для veth0»: NAT
выполняется на исходящем внешнем интерфейсе enp0s3. Добавлен FORWARD, поскольку
одного NAT недостаточно при запрещающей политике. Правила являются примером,
а не универсальной безопасной конфигурацией.
-->

---
layout: section
---

# 6. Пространство имён UTS

<SectionTOC prefix="6" :current="1" :items="[
  'Имя хоста и доменное имя NIS',
]" />

---

# UTS namespace изолирует hostname и NIS domainname

UTS namespace изолирует два системных идентификатора: имя хоста (`hostname`)
и доменное имя NIS (`domainname`). Новые значения видны всем процессам в том
же namespace и не видны процессам в других.

<TerminalCapture content="$ hostname
vm
$ sudo unshare --uts /bin/bash
# hostname container1
# hostname
container1
# exit
$ hostname
vm" title="учебный пример · независимые hostname" fontSize="0.52rem">
  <TCallout :line="3" :col="1" :span="30" :n="1" />
  <TCallout :line="4" :col="1" :rows="2" :span="19" :n="2" />
  <TCallout :line="7" :col="1" :rows="2" :span="10" :n="3" />
</TerminalCapture>

<div class="grid grid-cols-3 gap-3 mt-4 text-xs">
<div><span class="co-ball">1</span> создан UTS namespace</div>
<div><span class="co-ball">2</span> изменение видно его членам</div>
<div><span class="co-ball">3</span> исходное имя хоста не изменилось</div>
</div>

<Refs ids="man-uts-ns man-unshare-cli" />

<!--
Исправлены внутренние противоречия конспекта container1/container/vm и
«UTC». Внутри новой оболочки не требуется повторный sudo для hostname: процесс
уже имеет нужные привилегии. При создании UTS namespace hostname и domainname
копируются из предыдущего namespace.
-->

---

# UTS меняет идентификатор, но не DNS и не изоляцию процессов

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

**Системные интерфейсы:**

- <Man p="sethostname(2)" /> и <Man p="setdomainname(2)" /> изменяют значения;
- <Man p="uname(2)" />, <Man p="gethostname(2)" /> и
  <Man p="getdomainname(2)" /> возвращают их;
- для изменения требуется `CAP_SYS_ADMIN` в user namespace, владеющем UTS namespace.

</div>
<div>

**Чего не происходит автоматически:**

- записи `/etc/hosts` и DNS не обновляются;
- сетевые интерфейсы и адреса не меняются;
- PID, mounts и UID/GID остаются в прежних namespace;
- имя хоста не является механизмом разграничения доступа.

</div>
</div>

<div class="mt-4 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Предупреждение <code>sudo: unable to resolve host …</code> связано с разрешением
нового имени через конфигурацию имён, а не с ошибкой UTS namespace. В примере
оно устранено концептуально: UTS и DNS рассматриваются раздельно.
</div>

<Refs ids="man-uts-ns man-user-ns" />

<!--
Этот слайд устраняет смешение уровней в исходном выводе. UTS namespace
предоставляет изоляцию двух идентификаторов, а не полноценную сетевую
идентичность. Ссылки на пять системных вызовов оформлены через Man.
-->

---
layout: section
---

# 7. Пространство имён пользователей

<SectionTOC prefix="7" :current="1" :items="[
  'Виртуализация привилегий',
  'Создание User namespace и capabilities',
  'Отображение UID/GID',
  'Правила записи uid_map, gid_map и setgroups',
  'Пример отображения UID и GID',
  'Ограничения механизма',
]" />

---

# UID 0 внутри User namespace не означает UID 0 на хосте

**Пространство имён пользователей** (*user namespace*) изолирует
идентификаторы пользователей и групп (UID/GID), capabilities и связанные
атрибуты. У процесса могут быть разные UID/GID внутри и вне namespace.

<BlockFlow class="mt-5" size="0.86em" :blocks="[
  { head: 'Внутри user namespace', q: 'UID 0 · полный набор capabilities', sub: 'привилегии над ресурсами,\nуправляемыми namespace', fill: 'accent' },
  { head: 'Отображение UID/GID', q: '0 ↔ 1000', mono: true, sub: 'запись в uid_map/gid_map', fill: 'amber' },
  { head: 'В родительском namespace', q: 'UID 1000', sub: 'нет capabilities\nв родительском namespace', fill: 'tint' },
]" :arrows="['преобразование', 'внешняя проверка']" />

<div class="mt-4 p-3 border-l-4 border-teal-500 bg-teal-500/10">
Такое отображение позволяет выполнять привилегированные операции над ресурсами,
принадлежащими новому namespace, <b>не предоставляя процессу полномочий
суперпользователя в исходной системе</b>.
</div>

<Refs ids="man-user-ns man-capabilities" />

<!--
Сохранена ключевая идея конспекта «root внутри, обычный пользователь снаружи».
Важно говорить о capabilities относительно конкретного user namespace: UID 0
сам по себе не является универсальным пропуском. Проверки при доступе к файлам
приводят credentials к исходному user namespace и применяют обычные правила.
-->

---
layout: section
---

# 7. Пространство имён пользователей

<SectionTOC prefix="7" :current="2" :items="[
  'Виртуализация привилегий',
  'Создание User namespace и capabilities',
  'Отображение UID/GID',
  'Правила записи uid_map, gid_map и setgroups',
  'Пример отображения UID и GID',
  'Ограничения механизма',
]" />

---

# User namespace создаётся без привилегий и владеет новыми ресурсами

С Linux 3.8 создание user namespace через <Man p="clone(2)" /> или
<Man p="unshare(2)" /> с `CLONE_NEWUSER` не требует capabilities. Первый
процесс получает полный набор capabilities **в новом namespace**.

<div class="grid grid-cols-2 gap-4 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Порядок при совместном создании</b><br/>
Если <code>CLONE_NEWUSER</code> указан вместе с другими <code>CLONE_NEW*</code>,
ядро создаёт user namespace первым. Поэтому непривилегированный процесс может
создать и остальные namespace в том же вызове.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>Владелец non-user namespace</b><br/>
Ядро связывает новый Mount, Network, UTS и другой namespace с user namespace
создателя. Привилегированные операции проверяются в этом владельце.
</div>
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
В исходном разделе конспекта опечатка: непривилегированное создание относится
к <b>User</b> namespace. Создание Network namespace отдельно обычно требует
<code>CAP_SYS_ADMIN</code>; в сочетании с новым User namespace проверка проходит
в новом владельце.
</div>

<Refs ids="man-user-ns man-unshare man-namespaces" />

<!--
Добавлено необходимое понятие owner user namespace. Без него нельзя объяснить,
почему root в user namespace может поднять lo в принадлежащем ему network
namespace, но не настроить интерфейс хоста. Многопоточность и отсутствие mapping
у вызывающего процесса могут запретить CLONE_NEWUSER; детали относятся к unshare(2).
-->

---

# Capabilities при execve пересчитываются, а не всегда сбрасываются

Новый процесс получает capabilities в новом user namespace, но **не получает
capabilities в родительском**, даже если namespace создал процесс с UID 0.

<div class="grid grid-cols-2 gap-4 mt-3">
<div class="p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
<b>Когда capabilities теряются</b><br/>
После <Man p="execve(2)" /> наборы пересчитываются по обычным правилам. Если
UID процесса внутри namespace ненулевой и у файла нет соответствующих
inheritable/file capabilities, процесс может потерять все capabilities.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
<b>Когда они сохраняются</b><br/>
Если эффективный UID процесса отображён на 0 внутри namespace, применяются
правила исполнения для UID 0; дополнительно влияют file/inheritable capabilities,
securebits и <code>no_new_privs</code>.
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Поэтому синхронизация важна: родитель обычно записывает UID/GID maps
<b>до</b> <code>execve()</code> ребёнка. Утилита <code>unshare --map-root-user</code>
выполняет это за пользователя; <code>--keep-caps</code> относится к сохранению
capabilities в дочернем процессе при соответствующем сценарии.
</div>

<Refs ids="man-user-ns man-capabilities man-unshare-cli" />

<!--
Прямое исправление конспекта: первый exec не обязан сбрасывать все capabilities.
user_namespaces(7) описывает пересчёт и условие UID 0. Не утверждаем, что root
сохраняет их при любой конфигурации: bounding set, no_new_privs, file capabilities
и securebits остаются частью правил.
-->

---
layout: section
---

# 7. Пространство имён пользователей

<SectionTOC prefix="7" :current="3" :items="[
  'Виртуализация привилегий',
  'Создание User namespace и capabilities',
  'Отображение UID/GID',
  'Правила записи uid_map, gid_map и setgroups',
  'Пример отображения UID и GID',
  'Ограничения механизма',
]" />

---

# uid_map и gid_map задают отображение диапазонов

Соответствие идентификаторов задаётся через <code>/proc/&lt;PID&gt;/uid_map</code> и
<code>/proc/&lt;PID&gt;/gid_map</code>. Новый namespace начинается с **пустого отображения**.

<FieldRecord class="mt-4" sep=" " :fields="[
  'ID-inside-ns', 'ID-outside-ns', 'length'
]" :legend="[
  'начальный ID внутри namespace целевого процесса',
  'начальный соответствующий ID в другом namespace',
  'число последовательных отображаемых ID',
]" :cols="3" size="0.85em" legendSize="0.7rem" />

<div class="grid grid-cols-2 gap-4 mt-4 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<code>0 1000 1</code><br/>
UID 0 внутри ↔ UID 1000 в родительском namespace – типичная запись при чтении
и записи из родителя.
</div>
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<code>0 1000 5</code><br/>
UID 0…4 внутри ↔ UID 1000…1004 снаружи; оба диапазона имеют длину пять.
</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Интерпретация второго поля зависит от того, какой процесс открыл файл: обычно
это namespace открывшего; при просмотре <code>/proc/self/uid_map</code> изнутри –
родительский namespace. Поэтому утверждение «всегда родительский» слишком общее.
</div>

<Refs ids="man-user-ns" />

<!--
Формат и примеры конспекта сохранены. Добавлена точная зависимость представления
от процесса, открывшего map-файл. Не следует путать /proc/PID/uid_map ребёнка,
открытый родителем, и /proc/self/uid_map, прочитанный внутри namespace.
-->

---

# До настройки mapping несопоставленные ID показываются как overflow-ID

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

**Пустые map-файлы означают:**

- UID/GID не имеют заданного соответствия между namespace;
- системные вызовы смены UID/GID завершаются ошибкой;
- возвращаемые наружу несопоставленные ID обычно преобразуются в overflow-ID;
- по умолчанию overflow UID/GID – `65534`.

</div>
<div>

<TerminalCapture content="$ unshare --user sh
$ id
uid=65534(nobody) gid=65534(nogroup) groups=65534(nogroup)
$ cat /proc/self/uid_map
$ cat /proc/self/gid_map" title="учебный пример · mapping ещё не задан" fontSize="0.45rem" />

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
<code>65534</code> – представление <b>несопоставленного</b> ID, а не доказательство,
что процесс стал пользователем <code>nobody</code> на хосте. Существуют отдельные
случаи отображения <code>-1</code> в самих map-файлах; детали определяет
<Man p="user_namespaces(7)" />.
</div>

<Refs ids="man-user-ns" />

<!--
Пример повторяет конспект, но без лишнего python: id и пустые map-файлы прямо
показывают состояние. Не каждый ID «превращается в nobody» как реальный субъект;
это overflow representation. Точные имена nobody/nogroup зависят от базы NSS.
-->

---
layout: section
---

# 7. Пространство имён пользователей

<SectionTOC prefix="7" :current="4" :items="[
  'Виртуализация привилегий',
  'Создание User namespace и capabilities',
  'Отображение UID/GID',
  'Правила записи uid_map, gid_map и setgroups',
  'Пример отображения UID и GID',
  'Ограничения механизма',
]" />

---

# Mapping записывается один раз и проверяется в двух namespace

<div class="grid grid-cols-2 gap-4 mt-3 text-xs">
<div>

**Кто пишет:**

- находится в user namespace целевого процесса или в его родителе;
- имеет `CAP_SETUID` / `CAP_SETGID` в namespace целевого процесса;
- открывает <code>/proc/&lt;PID&gt;/*_map</code> с учётом DAC и dumpability процесса.

</div>
<div>

**Что разрешено без привилегий в родителе:**

- одна строка;
- отображение собственного effective UID/GID писателя;
- тот же effective UID, что у создателя user namespace;
- для `gid_map` предварительно `setgroups=deny`.

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
С <code>CAP_SETUID</code>/<code>CAP_SETGID</code> в <b>родительском</b> namespace
можно задавать произвольные допустимые диапазоны. Запись в каждый map-файл
разрешена один раз; строки не должны пересекаться, должны помещаться в страницу,
а с Linux 4.16 допускается не более 340 строк.
</div>

<div class="mt-3 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
Универсальное требование <code>CAP_DAC_OVERRIDE</code> для открытия map-файлов
неверно: доступ зависит от владения <code>/proc/&lt;PID&gt;</code>, dumpability и
обычных проверок. С Linux 5.12 для mapping родительского UID 0 действует
дополнительное правило <code>CAP_SETFCAP</code>.
</div>

<Refs ids="man-user-ns man-capabilities" />

<!--
Исправлены права записи из конспекта. Первый процесс действительно не может сам
создать произвольное mapping без capabilities в родителе. Однако родитель без
CAP_SETUID тоже может записать одну строку своего ID при прочих условиях. Для
сложных диапазонов применяют привилегированный родительский процесс или helpers
newuidmap/newgidmap с subordinate IDs.
-->

---

# setgroups=deny закрывает обход через удаление групп

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

<TerminalCapture content="$ ls -l file
-rwx---rwx 1 user dev 16448 … file
# процесс user2 входит в dev → применяется групповой триплет ---
# удалить dev из списка групп → применяется other rwx" title="negative group · удаление группы расширяет доступ" fontSize="0.43rem" />

</div>
<div>

**Правила <code>/proc/&lt;PID&gt;/setgroups</code>:**

- `allow` – `setgroups()` разрешён при прочих условиях;
- `deny` – вызов запрещён;
- перед записью `gid_map` непривилегированный процесс обязан установить `deny`;
- `deny` необратим для namespace и наследуется его потомками;
- после установки `gid_map` запретить вызов уже нельзя.

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Группа может <b>уменьшать</b> права доступа, потому что классическая проверка
выбирает первый подходящий триплет. Удаление такой группы повышает привилегии;
механизм <code>setgroups</code> добавлен в Linux 3.19 для закрытия этого пути
в непривилегированных user namespaces.
</div>

<Refs ids="man-user-ns lwn-groups lwn-setgroups" />

<!--
Сохранён пример rwx---rwx и вывод о неочевидном повышении прав. Уточнены порядок
и необратимость deny. Вызов setgroups также запрещён до создания gid_map независимо
от allow/deny; после map действуют capabilities и состояние setgroups.
-->

---
layout: section
---

# 7. Пространство имён пользователей

<SectionTOC prefix="7" :current="5" :items="[
  'Виртуализация привилегий',
  'Создание User namespace и capabilities',
  'Отображение UID/GID',
  'Правила записи uid_map, gid_map и setgroups',
  'Пример отображения UID и GID',
  'Ограничения механизма',
]" />

---

# --map-root-user автоматизирует типичное отображение 0 ↔ текущий ID

<TerminalCapture content="$ id -u; id -g
1000
1000
$ unshare --user --map-root-user sh
# whoami
root
# cat /proc/self/uid_map /proc/self/gid_map
         0       1000          1
         0       1000          1
# grep -E '^(Uid|Gid|CapEff)' /proc/self/status
Uid:    0    0    0    0
Gid:    0    0    0    0
CapEff: 000001ffffffffff" title="пример unshare(1) · root только внутри нового user namespace" fontSize="0.46rem">
  <TCallout :line="4" :col="1" :span="34" :n="1" />
  <TCallout :line="6" :col="1" :span="40" :n="2" />
  <TCallout :line="7" :col="1" :rows="2" :span="36" :n="3" />
  <TCallout :line="12" :col="1" :span="33" :n="4" />
</TerminalCapture>

<div class="grid grid-cols-4 gap-3 mt-2 text-xs">
<div><span class="co-ball">1</span> создаются User namespace и mapping</div>
<div><span class="co-ball">2</span> внутри процесс видит имя root</div>
<div><span class="co-ball">3</span> обе записи означают <code>0 1000 1</code></div>
<div><span class="co-ball">4</span> capabilities действуют внутри namespace</div>
</div>

<Refs ids="man-unshare-cli man-user-ns man-capabilities" />

<!--
Это пример из unshare(1), а не новый запуск на машине сборки. CapEff приведён
схематично: ширина маски зависит от версии ядра и набора capabilities. Опция
--map-root-user подразумевает --user и --setgroups=deny; она не отображает весь
диапазон UID/GID и не даёт root в исходном namespace.
-->

---

# Внешний владелец файла соответствует исходному UID, а не root

<BlockFlow class="mt-4" size="0.84em" :blocks="[
  { head: 'Процесс в user namespace', q: 'UID 0', sub: 'создаёт файл в\nобщем bind-mounted каталоге' },
  { head: 'Исходный user namespace', q: 'UID 1000', sub: 'ядро записывает\nсопоставленного владельца', fill: 'accent' },
  { head: 'Просмотр на хосте', q: 'user, не root', sub: 'stat возвращает ID\nв представлении хоста', fill: 'green' },
]" :arrows="['write', 'stat']" />

<div class="grid grid-cols-2 gap-4 mt-4 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
При проверке доступа UID/GID процесса и файла отображаются в исходный user
namespace. Поэтому namespace-root не обходит права на произвольные файлы хоста.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
Capabilities вроде <code>CAP_DAC_OVERRIDE</code> внутри namespace действуют на
файл только при выполнении условий mapping его UID/GID и других проверок.
</div>
</div>

<Refs ids="man-user-ns" />

<!--
Этот слайд связывает пример с домашним контейнером: файл, созданный контейнерным
root, на хосте принадлежит пользователю x. Важна общая ФС: без общего каталога
самого файла на хосте не появится. User namespace не меняет UID существующих
процессов хоста и не переписывает владельцев файлов глобально.
-->

---
layout: section
---

# 7. Пространство имён пользователей

<SectionTOC prefix="7" :current="6" :items="[
  'Виртуализация привилегий',
  'Создание User namespace и capabilities',
  'Отображение UID/GID',
  'Правила записи uid_map, gid_map и setgroups',
  'Пример отображения UID и GID',
  'Ограничения механизма',
]" />

---

# User namespace снижает внешние привилегии, но расширяет поверхность ядра

<div class="grid grid-cols-2 gap-4 mt-3">
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10 text-xs">
<b>Защитный эффект</b>
<ul>
<li>привилегии ограничены ресурсами, управляемыми namespace;</li>
<li>rootless-контейнеры не требуют UID 0 в исходном namespace;</li>
<li>создание нескольких namespace может выполняться без внешнего root.</li>
</ul>
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
<b>Ограничения и риски</b>
<ul>
<li>уязвимость ядра может затронуть все namespace;</li>
<li>не все привилегированные операции namespaced;</li>
<li>LSM, sysctl и политика дистрибутива могут ограничивать создание;</li>
<li>сложные mappings и capabilities требуют проверки конфигурации.</li>
</ul>
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Историческое замечание о неподдерживаемых основных ФС устарело: поддержка
основных ФС была добавлена к Linux 3.12. Современная оценка должна касаться
конкретной версии ядра, ФС, LSM-политики и модели угроз, а не предполагать,
что механизм по определению небезопасен или безопасен.
</div>

<Refs ids="man-user-ns man-namespaces man-capabilities" />

<!--
Сохранён вывод о сложности механизма, но удалено расплывчатое «ошибки, возможно,
ещё не найдены» как самостоятельный аргумент. User namespace открывает ранее
привилегированные пути ядра непривилегированным пользователям, поэтому вопрос
безопасности решается обновлениями ядра и политикой системы в целом.
-->

---
layout: section
---

# 8. Linux namespaces и безопасность

<SectionTOC prefix="8" :current="1" :items="[
  'Границы изоляции и сопутствующие механизмы',
]" />

---

# Namespaces ограничивают видимость, но не образуют sandbox по умолчанию

<div class="grid grid-cols-2 gap-4 mt-3">
<div class="p-3 border-l-4 border-teal-500 bg-teal-500/10">
<b>Что дают пространства имён</b>
<ul>
<li>ограничение видимости ресурсов;</li>
<li>раздельные настройки сети, mounts, hostname и PID;</li>
<li>снижение последствий компрометации при корректной конфигурации;</li>
<li>rootless-изоляция через user namespace.</li>
</ul>
</div>
<div class="p-3 border-l-4 border-red-500 bg-red-500/10">
<b>Что остаётся общим или доступным</b>
<ul>
<li>одно ядро и его поверхность атаки;</li>
<li>общие файлы и bind mounts;</li>
<li>разрешённые сетевые соединения;</li>
<li>capabilities и неразделённые глобальные ресурсы.</li>
</ul>
</div>
</div>

<div class="mt-4 p-3 border-l-4 border-amber-500 bg-amber-500/10">
«Изоляция сетевых атак и sniffing» не следует из одного Network namespace:
процесс может иметь настроенный выход наружу, общие сокеты или привилегии.
Уязвимость общего ядра создаёт риск для всех контейнеров на хосте.
</div>

<Refs ids="man-namespaces man-network-ns man-user-ns" />

<!--
Оценка безопасности привязана к модели угроз: от какого процесса, каких
capabilities и каких общих ресурсов требуется защита. Namespace может уменьшить
видимость и привилегии, но не доказывает невозможность побега или атаки на ядро.
-->

---

# Контейнерная защита строится сочетанием механизмов

<div class="t-table text-xs mt-3">
<table>
<thead><tr><th>Механизм</th><th>Функция</th><th>Чего он не делает</th></tr></thead>
<tbody>
<tr><td>Namespaces</td><td>отдельные представления ресурсов</td><td>не ограничивают суммарное потребление</td></tr>
<tr><td>User namespace + capabilities</td><td>локализация и минимизация привилегий</td><td>не устраняют уязвимости ядра</td></tr>
<tr><td><code>cgroup2</code></td><td>учёт и ограничение CPU, памяти, PID и других ресурсов</td><td>не скрывает глобальные объекты</td></tr>
<tr><td>Seccomp</td><td>фильтрация системных вызовов</td><td>не заменяет проверки доступа к объектам</td></tr>
<tr><td>LSM: SELinux / AppArmor</td><td>мандатные правила доступа и ограничения операций</td><td>эффект зависит от политики</td></tr>
</tbody>
</table>
</div>

<div class="mt-3 p-3 border-l-4 border-sky-500 bg-sky-500/10 text-xs">
Рекомендация не «всегда максимально изолировать», а <b>минимизировать общие
ресурсы и привилегии</b>: убрать лишние capabilities, назначить ресурсные пределы,
применять seccomp и LSM-профиль, обновлять ядро и проверять mounts и сетевые правила.
</div>

<Refs ids="man-namespaces kernel-cgroup-v2 man-seccomp docker-seccomp" />

<!--
Смягчено «всегда комбинировать с cgroups» до ресурсно обоснованной практики:
для защиты доступности пределы нужны, но конкретная конфигурация зависит от
задачи. Seccomp ограничивает syscall interface, а LSM реализует дополнительную
политику. Ни один механизм не представлен самостоятельной гарантией.
-->

---
layout: section
---

# 9. Домашний контейнер

<SectionTOC prefix="9" :current="1" :items="[
  'Разбор кода лаунчера',
  'Эксперимент',
  'То же с помощью Docker',
]" />

---

# Лаунчер создаёт процесс сразу в пяти namespace

<CodeSnippet code="int flags = CLONE_NEWNS  | CLONE_NEWUSER | CLONE_NEWPID |
            CLONE_NEWUTS | CLONE_NEWNET  | SIGCHLD;
pid_t child_pid = clone(child, stack + STACK_SIZE, flags, &args);
if (child_pid == -1) {
    perror(&quot;clone&quot;);
    exit(EXIT_FAILURE);
}" title="04_container.c · фрагмент из конспекта" :numbers="false" fontSize="0.52rem">
  <TCallout :line="1" :col="1" :rows="2" :span="65" :n="1" />
  <TCallout :line="4" :col="1" :span="72" :n="2" />
</CodeSnippet>

<div class="grid grid-cols-2 gap-4 mt-4 text-xs">
<div><span class="co-ball">1</span> User namespace создаётся первым; новый процесс получает capabilities для управления остальными новыми namespace</div>
<div><span class="co-ball">2</span> дочерний процесс входит в новые Mount, User, PID, UTS и Network namespaces; родитель остаётся в исходных</div>
</div>

<div class="mt-4 p-3 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Флагов недостаточно: родитель должен настроить mappings и сеть, ребёнок –
mounts, hostname и seccomp. Для управления ресурсами отдельно настраивается cgroup.
</div>

<Refs ids="man-clone man-user-ns man-namespaces" />

<!--
Сохранён первый этап домашнего контейнера. Проверка clone исправлена на -1:
это и есть возвращаемый признак ошибки; отрицательное значение в принципе
совпадает здесь, но явная форма соответствует API. SIGCHLD – сигнал завершения
ребёнка, не флаг namespace.
-->

---

# Родитель настраивает mappings до exec ребёнка

<CodeSnippet code="snprintf(path, sizeof(path), &quot;/proc/%jd/uid_map&quot;,
         (intmax_t)child_pid);
snprintf(mapping, sizeof(mapping), &quot;0 %jd 1&quot;, (intmax_t)getuid());
write_file(path, mapping);
snprintf(path, sizeof(path), &quot;/proc/%jd/setgroups&quot;,
         (intmax_t)child_pid);
write_file(path, &quot;deny&quot;);
snprintf(path, sizeof(path), &quot;/proc/%jd/gid_map&quot;,
         (intmax_t)child_pid);
snprintf(mapping, sizeof(mapping), &quot;0 %jd 1&quot;, (intmax_t)getgid());
write_file(path, mapping);" title="04_container.c · setup_user_namespace" :numbers="false" fontSize="0.45rem">
  <TCallout :line="1" :col="1" :rows="3" :span="62" :n="1" />
  <TCallout :line="5" :col="1" :rows="3" :span="28" :n="2" />
  <TCallout :line="9" :col="1" :rows="4" :span="62" :n="3" />
</CodeSnippet>

<div class="mt-2 grid grid-cols-3 gap-3 text-xs">
<div><span class="co-ball">1</span> реальный UID родителя отображается на UID 0 ребёнка</div>
<div><span class="co-ball">2</span> <code>deny</code> предшествует записи GID map</div>
<div><span class="co-ball">3</span> реальный GID отображается на GID 0</div>
</div>

<Refs ids="man-user-ns lwn-setgroups" />

<!--
Это однострочные mappings собственных UID/GID, не произвольные диапазоны.
Родитель должен иметь право открыть proc-файлы ребёнка; при проблемах проверяют
dumpability и LSM. Настройка должна быть завершена до exec, чтобы UID 0 был уже
отображён и capabilities пересчитаны ожидаемым образом. Проверки ошибок write_file
обязательны в рабочем коде.
-->

---

# Mount setup делает дерево private и заменяет корень через pivot_root

<CodeSnippet code="mount(NULL, &quot;/&quot;, NULL, MS_REC | MS_PRIVATE, NULL);
mount(HOST_NEW_ROOT, HOST_NEW_ROOT, NULL, MS_BIND | MS_REC, NULL);
mkdir(HOST_OLD_ROOT, 0777);
syscall(SYS_pivot_root, HOST_NEW_ROOT, HOST_OLD_ROOT);
chdir(&quot;/&quot;);
umount2(CONT_OLD_ROOT, MNT_DETACH);
rmdir(CONT_OLD_ROOT);
mount(&quot;proc&quot;, &quot;/proc&quot;, &quot;proc&quot;, 0, NULL);" title="04_container.c · setup_mount_namespace" :numbers="false" fontSize="0.48rem">
  <TCallout :line="1" :col="1" :span="61" :n="1" />
  <TCallout :line="3" :col="1" :span="76" :n="2" />
  <TCallout :line="5" :col="1" :span="65" :n="3" />
  <TCallout :line="10" :col="1" :span="48" :n="4" />
</CodeSnippet>

<div class="mt-2 grid grid-cols-4 gap-3 text-xs">
<div><span class="co-ball">1</span> прекращено распространение</div>
<div><span class="co-ball">2</span> новый root стал mount point</div>
<div><span class="co-ball">3</span> корневое mount заменено</div>
<div><span class="co-ball">4</span> procfs соответствует PID namespace</div>
</div>

<Refs ids="man-mount-ns man-pivot-root man-pid-ns" />

<!--
Исправлен аргумент filesystemtype при bind: NULL вместо строки bind. В учебном
фрагменте опущены проверки mkdir EEXIST и ошибок остальных вызовов, но в рабочем
коде они обязательны. HOST_OLD_ROOT должен находиться внутри HOST_NEW_ROOT.
MS_REC|MS_PRIVATE рекурсивно делает mounts private, а не меняет только корень.
-->

---

# Cgroup и seccomp ограничивают ресурсы и системные вызовы отдельно

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

**Cgroup**

<CodeSnippet code="FILE *f = fopen(
    &quot;/sys/fs/cgroup/mycontainer/cgroup.procs&quot;, &quot;w&quot;);
fprintf(f, &quot;%jd\n&quot;, (intmax_t)child_pid);
fclose(f);" title="присоединение к cgroup" :numbers="false" fontSize="0.43rem" />

Пределы `cpu.max`, `cpuset.cpus` и другие задаются заранее на хосте. Запись в
`cgroup.procs` требует привилегий или корректного делегирования.

</div>
<div>

**Seccomp**

<CodeSnippet code="scmp_filter_ctx ctx = seccomp_init(SCMP_ACT_ALLOW);
seccomp_rule_add(ctx, SCMP_ACT_KILL, SCMP_SYS(clone), 0);
seccomp_rule_add(ctx, SCMP_ACT_KILL, SCMP_SYS(clone3), 0);
seccomp_load(ctx);" title="упрощённый deny-list из конспекта" :numbers="false" fontSize="0.43rem" />

Действие `SCMP_ACT_KILL` завершает вызвавший поток с `SIGSYS`. Это учебный
deny-list, а не рекомендуемый универсальный профиль; man seccomp рекомендует
по возможности allow-list.

</div>
</div>

<div class="mt-2 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Namespace отвечает на вопрос <b>«что видит процесс»</b>, cgroup –
<b>«сколько ресурсов доступно»</b>, seccomp – <b>«какие системные вызовы
разрешены»</b>. Их роли не взаимозаменяемы.
</div>

<Refs ids="kernel-cgroup-v2 man-seccomp" />

<!--
Исправлено представление seccomp: фильтр не «настраивает права файлов» и не
возвращает всегда одну реакцию. SCMP_ACT_KILL соответствует KILL_THREAD. Для
многопоточного процесса это опасно; для production используют осмысленные действия
ERRNO/KILL_PROCESS и полный профиль. Код примера не является готовой песочницей.
-->

---
layout: section
---

# 9. Домашний контейнер

<SectionTOC prefix="9" :current="2" :items="[
  'Разбор кода лаунчера',
  'Эксперимент',
  'То же с помощью Docker',
]" />

---

# Эксперимент начинается с подготовки rootfs и политики хоста

<div class="grid grid-cols-2 gap-4 mt-3">
<div>

<TerminalCapture content="$ sudo mkdir -p /container/root
$ wget https://dl-cdn.alpinelinux.org/alpine/v3.23/releases/x86_64/\
alpine-minirootfs-3.23.2-x86_64.tar.gz
$ sudo tar xzf alpine-minirootfs-3.23.2-x86_64.tar.gz \
    -C /container/root
$ gcc -O2 -Wall 04_container.c -o container \
    -lcap -lseccomp $(pkg-config --cflags --libs libnl-3.0 libnl-route-3.0)" title="подготовка · Alpine rootfs и лаунчер" fontSize="0.4rem" />

</div>
<div>

**Дополнительная настройка:**

1. скомпоновать `libcap`, `libseccomp`, `libnl`;
2. создать и делегировать cgroup, назначить `cpu.max` и cpuset;
3. настроить `veth`, IP forwarding, FORWARD и source NAT;
4. учесть LSM-политику: AppArmor/SELinux могут ограничивать создание user namespace,
   монтирования и capabilities.

</div>
</div>

<div class="mt-3 p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
Не отключайте LSM ради запуска примера. Профиль <code>unconfined</code> из
конспекта устраняет ограничение ценой защиты; корректный путь – разобраться в
конкретном отказе и написать минимально необходимую политику.
</div>

<Refs ids="man-user-ns man-seccomp kernel-cgroup-v2" />

<!--
Версия Alpine оставлена 3.23.2 как в исходном эксперименте, а не представлена
текущей. Подготовительные команды требуют сети и привилегий и здесь не
выполнялись. Утверждение «AppArmor сбрасывает все capabilities» нельзя
обобщать на Debian-based системы: результат зависит от профиля и версии LSM.
-->

---

# Один запуск подтверждает независимость представлений, но не общих файлов

<TerminalCapture content="/ # id
uid=0(root) gid=0(root)
/ # hostname
container
/ # ip -brief addr show eth0
eth0    UP    172.16.42.2/24
/ # cat /etc/os-release | grep '^ID='
ID=alpine
/ # echo 'Hello, container!' &gt; /1.txt
/ # exit
$ cat /container/root/1.txt
Hello, container!
$ ls -ln /container/root/1.txt
-rw-r--r-- 1 1001 1001 … /container/root/1.txt" title="учебный результат · домашний контейнер" fontSize="0.46rem">
  <TCallout :line="1" :col="1" :rows="2" :span="29" :n="1" />
  <TCallout :line="3" :col="1" :rows="2" :span="10" :n="2" />
  <TCallout :line="5" :col="1" :rows="2" :span="37" :n="3" />
  <TCallout :line="7" :col="1" :rows="2" :span="19" :n="4" />
  <TCallout :line="10" :col="1" :rows="5" :span="55" :n="5" />
</TerminalCapture>

<div class="grid grid-cols-5 gap-2 mt-2 text-xs">
<div><span class="co-ball">1</span> User</div>
<div><span class="co-ball">2</span> UTS</div>
<div><span class="co-ball">3</span> Network</div>
<div><span class="co-ball">4</span> Mount + rootfs</div>
<div><span class="co-ball">5</span> общий rootfs; на хосте UID 1001</div>
</div>

<Refs ids="man-user-ns man-mount-ns man-network-ns man-uts-ns" />

<!--
Результат воспроизводит логику исходного эксперимента. Отсутствие файла в корне
хоста не означает его исчезновения: файл находится по пути /container/root/1.txt.
Владелец 1001 подтверждает mapping, а не запись от глобального root. Для PID
изоляции отдельно проверяют ps в новом procfs.
-->

---

# Лимит CPU и фильтр syscall проверяются разными наблюдениями

<div class="grid grid-cols-2 gap-4 mt-3 text-xs">
<div class="p-3 border-l-4 border-sky-500 bg-sky-500/10">
<b>Cgroup: CPU</b><br/>
Если <code>cpu.max = 70000 100000</code>, группа получает не более 70% одного CPU
за период при достаточном спросе. <code>cpuset.cpus=0</code> отдельно ограничивает
допустимый процессор. Сумму наблюдают по процессам группы, а не по одному PID.
</div>
<div class="p-3 border-l-4 border-amber-500 bg-amber-500/10">
<b>Seccomp: отказ syscall</b><br/>
Результат определяется действием фильтра: <code>ERRNO</code> возвращает ошибку,
<code>KILL</code> завершает поток, <code>KILL_PROCESS</code> – процесс.
«Зависание ping» не является общим следствием запрета сетевых вызовов.
</div>
</div>

<TerminalCapture content="audit: type=1326 … pid=28362 comm=&quot;container&quot; sig=31
arch=c000003e syscall=32 …
# sig=31 → SIGSYS; syscall=32 → dup на x86-64 в данном примере" title="пример audit · отказ seccomp" fontSize="0.47rem" />

<div class="mt-3 p-2 border-l-4 border-red-500 bg-red-500/10 text-xs">
Номер системного вызова зависит от архитектуры и ABI; профиль должен учитывать
x32 и другие варианты. Сообщение аудита подтверждает конкретный отказ, но не
доказывает полноту всей политики безопасности.
</div>

<Refs ids="kernel-cgroup-v2 man-seccomp" />

<!--
Исправлены две неточности: 70% одного CPU не равны 70% всей машины; запрет
syscall не обязан приводить к зависанию. Сохранён пример syscall=32=dup для
x86-64. seccomp(2) подчёркивает необходимость проверки arch и x32 bit.
-->

---
layout: section
---

# 9. Домашний контейнер

<SectionTOC prefix="9" :current="3" :items="[
  'Разбор кода лаунчера',
  'Эксперимент',
  'То же с помощью Docker',
]" />

---

# Docker собирает контейнер из тех же раздельных механизмов

<TerminalCapture content="$ docker run -it --rm \
  --cpuset-cpus=0 \
  --cpus=0.7 \
  --cap-drop=ALL \
  --security-opt seccomp=04_seccomp_shell.json \
  alpine:3.23 /bin/sh" title="пример · запуск Alpine с ресурсными и syscall-ограничениями" fontSize="0.5rem">
  <TCallout :line="2" :col="1" :rows="2" :span="21" :n="1" />
  <TCallout :line="4" :col="1" :span="19" :n="2" />
  <TCallout :line="5" :col="1" :span="56" :n="3" />
</TerminalCapture>

<div class="grid grid-cols-3 gap-3 mt-4 text-xs">
<div><span class="co-ball">1</span> cgroup: cpuset и CPU quota</div>
<div><span class="co-ball">2</span> удаление capabilities; какие именно нужны приложению – отдельный анализ</div>
<div><span class="co-ball">3</span> явный seccomp-профиль вместо учебного deny-list</div>
</div>

<div class="mt-3 p-2 border-l-4 border-amber-500 bg-amber-500/10 text-xs">
Docker настраивает namespaces и другие механизмы через runtime. Однако обычный
<code>root</code> в контейнере не обязан находиться в отдельном user namespace:
это зависит от rootless mode и <code>userns-remap</code>.
</div>

<Refs ids="docker-run docker-seccomp man-namespaces" />

<!--
Добавлен cap-drop=ALL, потому что исходная команда сама по себе не демонстрировала
минимизацию capabilities. Пинг может потребовать дополнительных условий в
зависимости от образа и ping implementation; команда является структурным примером.
Docker автоматизирует конфигурацию, но не меняет смысл составляющих механизмов.
-->

---

# Изменения остановленного контейнера сохраняются без --rm

<TerminalCapture content="$ docker run -it --name container alpine:3.23 /bin/sh
/ # echo 'Hello' &gt; /root/file-in-container.txt
/ # exit
$ docker start -i container
/ # cat /root/file-in-container.txt
Hello" title="пример · writable layer остановленного контейнера" fontSize="0.52rem">
  <TCallout :line="1" :col="1" :span="58" :n="1" />
  <TCallout :line="2" :col="1" :span="49" :n="2" />
  <TCallout :line="4" :col="1" :span="29" :n="3" />
</TerminalCapture>

<div class="grid grid-cols-3 gap-3 mt-3 text-xs">
<div><span class="co-ball">1</span> без <code>--rm</code> контейнер сохраняется после остановки</div>
<div><span class="co-ball">2</span> запись попадает в его writable layer</div>
<div><span class="co-ball">3</span> <code>docker start</code> запускает тот же контейнер с прежними изменениями</div>
</div>

<div class="mt-3 p-3 border-l-4 border-red-500 bg-red-500/10 text-xs">
Путь в <code>/var/lib/docker</code> или containerd зависит от storage driver.
Не редактируйте эти внутренние каталоги напрямую: для обмена файлами применяют
<code>docker cp</code>, volumes и поддерживаемые интерфейсы Docker.
</div>

<Refs ids="docker-run docker-storage" />

<!--
Сохранён сценарий persistence, но удалён непереносимый путь snapshot 5 как
способ работы. Документация Docker прямо предостерегает от ручного изменения
/var/lib/docker. При --rm writable layer удаляется вместе с контейнером; volumes
имеют отдельный жизненный цикл.
-->

---

# Итог: контейнер – композиция ограничений вокруг общего ядра

<div class="t-table text-xs mt-3">
<table>
<thead><tr><th>Вопрос</th><th>Механизм</th><th>Пример из лекции</th></tr></thead>
<tbody>
<tr><td>Какой корень и mounts видны?</td><td>Mount namespace + <code>pivot_root</code></td><td>Alpine rootfs вместо корня хоста</td></tr>
<tr><td>Какие процессы видны?</td><td>PID namespace + новый <code>/proc</code></td><td>первый процесс имеет PID 1</td></tr>
<tr><td>Какая сеть доступна?</td><td>Network namespace + veth/NAT</td><td><code>172.16.42.2</code> в контейнере</td></tr>
<tr><td>Чему равны UID/GID и capabilities?</td><td>User namespace + mappings</td><td>UID 0 внутри ↔ UID 1001 снаружи</td></tr>
<tr><td>Сколько ресурсов можно занять?</td><td><code>cgroup2</code></td><td><code>cpu.max</code>, cpuset</td></tr>
<tr><td>Какие операции разрешены?</td><td>capabilities + seccomp + LSM</td><td>профиль системных вызовов и политика</td></tr>
</tbody>
</table>
</div>

<div class="mt-3 p-3 border-l-4 border-teal-500 bg-teal-500/10">
<code>chroot</code> меняет корневой каталог; namespaces разделяют представления
ресурсов; надёжность контейнера определяется <b>всей конфигурацией и общим ядром</b>.
Namespace сам по себе не является песочницей и не заменяет виртуальную машину
при требовании отдельного ядра.
</div>

<Refs ids="man-namespaces man-user-ns kernel-cgroup-v2 man-seccomp" />

<!--
Финальный синтез отвечает на сквозной вопрос плана. Docker отличается от домашнего
примера автоматизацией и зрелостью конфигурации, но не принципом: это сочетание
механизмов Linux. Виртуальная машина добавляет отдельное ядро и другую границу,
но имеет собственные издержки и модель угроз.
-->

---
layout: section
---

# Источники

---
routeAlias: refs
refsFrom: 1
---

# Источники

<SourcesList class="mt-3" :from="1" :to="14" />

<div class="text-xs opacity-70 mt-3">
Нумерация сквозная; ссылки «[n]» внизу слайдов ведут на соответствующую позицию
и подсвечивают её. Основа проверки – man-pages 6.19 и документация ядра Linux.
</div>

<!--
Первая часть библиографии: chroot, общий API, Mount, PID и Network.
-->

---
routeAlias: refs2
refsFrom: 15
---

# Источники · продолжение

<SourcesList class="mt-3" :from="15" :to="28" />

<div class="text-xs opacity-70 mt-3">
Учебные транскрипты адаптированы из конспекта и документации; они не являются
новыми записями с тестовой ВМ. Конкретные PID, inode и ID групп иллюстративны.
</div>

<!--
Вторая часть: UTS, IPC, Cgroup, Time, User, capabilities, cgroups, seccomp и
Docker. refsFrom позволяет Refs выбирать страницу, где действительно находится
источник.
-->
