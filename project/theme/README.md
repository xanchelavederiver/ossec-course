# Course design system

Put course-wide CSS, reusable Vue components, layouts, and assets here. Every lecture imports `styles/index.css` in its front matter, so changes apply across the collection.

For a new visual identity, begin with the CSS variables in `styles/index.css`. Keep lecture-specific exceptions next to that lecture rather than changing the shared system.

## Components

- **LecturerDetails** — optional lecturer name, email, and lecture date for a
  title slide. Values come from `LECTURER_NAME`, `LECTURER_EMAIL`, and
  `LECTURE_DATE` through the lecture launcher; empty or unset fields render
  nothing.
- **TerminalCapture** + **TCallout** — captured demo transcript with positioned
  annotations. Plain transcripts are coloured like a standard bash session
  (green `$ ` / red `# ` prompt, bold command, muted trailing `# …` comment);
  lines with their own ANSI SGR codes are rendered as recorded. Disable the
  heuristic with `:colorize="false"`. `src` is resolved by suffix, preferring
  the running deck's own `assets/captures/` — the same file name may exist in
  several decks (e.g. a capture migrated from a deck's `_old` version). `<TCallout :n="1" …>` renders a numbered
  callout instead of a marker box — with `:span` it is a step callout
  (screenshot-annotation convention: a rounded rectangle localizing the region,
  the number badge on its corner), without `:span` a plain asciidoctor-style
  ball. The badge sits on the top-right corner and flips to the bottom-right
  automatically when a numbered box on the line directly above is in the way;
  `badge="tr|br|tl|bl"` pins it to a corner by hand (e.g. move it to the left
  when the right side is crowded). Pair either with a legend that repeats the
  numbers inline: `<span class="co-ball">1</span>`.
- **CodeSnippet** — source-code excerpt (kernel, libc, demo sources) with
  C/C++ highlighting, a file-path title bar and controllable line numbering:
  sequential from 1, hidden (`:numbers="false"`), or original file numbers.
  Snippet files live in the deck's `assets/snippets/` (resolved by suffix,
  deck-local first, like captures) and hold verbatim excerpts; a marker line
  `@@ <n>` renumbers the following lines (at the top of the file it only sets
  the start; elsewhere it also renders a dim `⋯` skip row), a bare `@@` renders
  a skip row without renumbering. Keep excerpts verbatim — extract with
  `sed -n 'a,bp'` from the pinned source tree (see the deck's
  `assets/snippets/README.md`). Tabs are expanded (`:tab-size`, default 8) so
  TCallout cell coordinates hold; callouts work exactly as in TerminalCapture,
  with rows counted over the shown excerpt (skip rows count). Set arbitrary
  folded ranges with `collapse="4-7,12-15"` (the same 1-based excerpt rows as
  callouts and `highlight`). Ranges start collapsed whenever the slide opens;
  click their `...` row or gutter chevron to expand one, the chevron on an
  expanded range's first row to collapse it, or the upper-left unfold/fold icon
  to toggle all ranges. Callouts whose first row is hidden reappear when that
  range expands. Use `maxHeight` to bound the snippet body; expanded content
  then gets a vertical scrollbar as needed. In-code TCallout markers are not
  interactive. To scroll an overflowing snippet from its explanation column,
  give it `calloutId="acl"` and place `<CodeCallout target="acl" :line="22"
  :n="1" />` beside it; use the corresponding TCallout's excerpt row and number.
  Clicking an external bubble centres its target where possible and does nothing
  when the snippet fits vertically. Other props: `lang` (`c`/`cpp`; anything else
  renders unhighlighted), `title`, `tag` (muted right side of the title bar,
  e.g. "Linux v7.3"), `plain`, `highlight`, `maxHeight`, `fontSize`,
  `padBottom`.
- **BlockFlow** — horizontal scheme of blocks connected by arrows (subject →
  reference monitor → object, KDF pipelines). Blocks take `head`/`q`/`sub`,
  fills `tint|dark|accent|amber|green|red`; arrows take optional labels and colours.
- **FieldRecord** — a colon-separated record (`/etc/passwd`, `/etc/shadow` lines,
  hash strings) split into numbered field boxes with a column-wise legend;
  `hot` highlights a field, `label` captions a box (use `sep=""` for hash parts).
  Legend text supports `` `code` ``, `**bold**`, `*italic*`.
- **Timeline** — horizontal timeline with entries alternating above and below
  the axis; `hot` highlights a point.
- **HistoryNote** — the one style for historical asides («Исторический экскурс»).
- **Refs** + **SourcesList** — per-slide references footer «Источники: [n]» and
  the numbered list on the references slide. Both read the deck's `sources.json`
  (ordered `{ id, text, url? }` next to `slides.md`; order = numbering). A click
  on `[n]` jumps to the slide with `routeAlias: refs` and highlights the entry.
  A long list may be split across slides: continuation slides carry
  `routeAlias: refs2` (`refs3`, …) plus `refsFrom: <n>` in the frontmatter and
  `<SourcesList :from="n" />` (`:to` on the earlier slides); a click on `[n]`
  lands on the slide that actually shows `[n]`. Demo slides simply omit `<Refs>`.
- **Man** — a man-page mention that links to man7.org:
  `<Man p="capabilities(7)" />`; `href` overrides the URL for pages hosted
  elsewhere (e.g. sudoers).
- **Rfc** — an RFC mention that links to the RFC Editor:
  `<Rfc n="4511" />`; `href` overrides the URL (e.g. OSF RFC 86.0).
- **Cve** — a CVE identifier that links to the CVE Program record:
  `<Cve c="CVE-2015-0235" />`; `href` overrides the URL (e.g. a vendor
  advisory).
- **SectionTOC** — subsection list on a section title slide; `current` is
  highlighted, the rest are greyed out. Repeat the slide before each
  subsection with `current` advanced.
- **InfoCard** — dpo-style tinted card with a round dark icon badge and inline
  heading; icons: `user | users | id-card | info | warning | terminal`,
  fills `tint | amber | blue`; body is the default slot (markdown).

Markdown tables get no styling from the default theme; wrap one in
`<div class="t-table">…</div>` for the course look — full borders, a dark header
row, zebra striping (defined in `styles/index.css`; size with `text-xs`/`text-sm`
on the wrapper).

`global-bottom.vue` prints the slide number in the lower right corner of every
slide. The references footer sits bottom-left (as in the dpo decks); Slidev's
invisible hover nav controls, which would swallow clicks there, are moved to
the upper right corner by a rule in `styles/index.css` — they still appear on
hover only.

`setup/shortcuts.ts` adds ЙЦУКЕН mirrors of Slidev's letter shortcuts, so they
keep working when the Russian keyboard layout is active: `в` = `d` (dark),
`щ` = `o` and `ё` = `` ` `` (overview), `п` = `g` (goto dialog).

Each component's props are documented in its header comment in `components/`.
