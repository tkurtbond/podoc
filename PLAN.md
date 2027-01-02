# Plan

podoc is a proof of concept: an Oberon-2 program, built with `poc`,
that does what the user's writing builds need from pandoc. It reads
pandoc markdown with YAML metadata and writes HTML, groff `ms`,
ConTeXt and markdown, and drives `pdfroff`, `groff -Tpdf` and `context`
to make PDFs. The user's Lua filters and `pandoc-include` are built in.

The research behind this plan, and the reasons for its choices, are in
[docs/research/podoc-scope.md](docs/research/podoc-scope.md). Section
numbers below (§n) refer to it. The user's decisions on its open
questions are recorded under "Decisions" below.

Each phase ends with its tests passing under `-O2` and `-OC` and a
commit. A phase is marked `[done]` in its heading when it is, and the
State section at the end records what was verified.

## Goal and scope

- Input: pandoc markdown (§3.1), with YAML metadata blocks (§9).
- Output: HTML5, `ms`, ConTeXt, markdown, plain text (decision 10),
  and JSON (pandoc's AST, as the test oracle) (§3.2).
- PDF through `pdfroff`, `groff` or `context` (§7).
- The command-line options the user's GNUmakefiles pass to pandoc, so
  that `make PANDOC=podoc` works (§2, §4).
- Built-in equivalents of `subs.lua`, `strip-comments.lua`,
  `general.lua`, `toc-columns.lua`, `combine-docs.lua` and
  `pandoc-include` (§4, §5).
- Output equivalent to pandoc 3.10's (decision 3): the same AST, and
  writer output that gives the same PDF or rendered HTML.

Not in scope: other input formats (reStructuredText came into scope
on 2026-11-20, decisions 18 to 22, Phase 19);
citations; Lua filters (decision 6); VAX/VMS
(decision 1). Plain text output, grid tables (reader and writers) and
output wrapping came into scope on 2026-11-20 (decisions 10 to 15,
Phases 16 and 17). mermaid diagrams came into scope on 2026-11-23,
drawn by pomermaid (decisions 48 to 51, Phase 25). Emacs Org mode
input came into scope on 2026-11-26 (decisions 55 to 59, Phases 26
to 28).

## Decisions

Made by the user on 2026-11-20, on the questions of §15.

1. **No VAX/VMS.** podoc is for LLVM targets: Linux and the BSDs. C
   parts are acceptable where they earn their place, and pounicode is
   usable everywhere podoc is.
2. **YAML: start with the small Oberon reader** (§9). polibfyaml stays
   available as an alternative: libfyaml is not a hard prerequisite to
   meet, so a `make YAML=libfyaml` build is a reasonable later step if
   the subset falls short.
3. **Equivalent output is enough.** The reader's JSON must match
   pandoc's exactly (that is what makes it a usable oracle); the
   writers' output must be equivalent, with known differences listed
   in the user documentation.
4. **No mermaid.** `--filter pandoc-mermaid-selenium-filter` is
   accepted with a warning and does nothing, leaving mermaid blocks as
   code blocks. *Replaced by decision 48 (2026-11-23).*
5. **Substitutions may use a new format.** The table moves from
   `substitutions.lua` to YAML metadata (Phase 13.2).
6. **No Lua for now.** Embedded Lua stays a later possibility, if a
   need appears; it is not scheduled.
7. **A full markdown writer** for the `-whole.md` targets (Phase 10),
   not a textual expansion of the includes.
8. **The name `podoc` and pandoc's command line.**
9. **`.br` after a heading's text in ms, before its `.pdfhref`
   lines** (2026-11-20), when a PDF engine is set. pandoc writes none;
   without it groff 1.25's `.SH` and `.NH` box the `.pdfhref` lines
   with the heading, print them, and make no bookmarks. Listed in
   docs/user/differences.md.
10. **Plain text output, with grid tables and wrapping**
    (2026-11-20). `-t plain` is added (Phase 16), and grid tables in
    the writer and output wrapping at `--columns`, which it needs to
    match pandoc's default output, come into scope with it.
11. **Wrapping for markdown too** (2026-11-20). `--wrap=auto` and
    `--columns` apply to `-t markdown` as well as to `-t plain`
    (Phase 17.2).
12. **The `gutenberg` extension** (2026-11-20): `-t plain+gutenberg`
    is supported (Phase 16.4).
13. **Grid tables in the reader** (2026-11-20), as pandoc's markdown
    reader reads them (Phase 16.2).
14. **The markdown writer writes grid tables where pandoc does**
    (2026-11-20), instead of HTML (Phase 16.3).
15. **The markdown writer writes pipe tables where pandoc does**
    (2026-11-20), instead of HTML (Phase 16.3).
16. **Wrapping for ms and ConTeXt** (2026-11-20). `--wrap=auto` and
    `--columns` apply to `-t ms` and `-t context` as well (Phase 18),
    so that their default output is pandoc's, byte for byte. HTML
    stays unwrapped (in "Later"): `PdHtml` writes ropes, not
    `PdLayout` Docs, and wrapping it as pandoc does would mean
    restructuring the writer for output a browser shows the same.
17. **Emoji widths as doclayout's** (2026-11-20). `PdWidth` joins
    emoji sequences as doclayout's `realLength` does, from emojis
    0.1.5's base emoji (Phase 18.3), so that a line or table holding
    `🏛️` (U+1F3DB U+FE0F) and the like is laid out as pandoc lays
    it out.
18. **A reStructuredText reader** (2026-11-20). podoc reads rST as
    pandoc 3.10's `-f rst` does, its JSON matching pandoc's byte for
    byte (docs/research/rst-implementation.md). This reverses "Not in
    scope: reStructuredText" in the goal above.
19. **No rST writer for now** (2026-11-20). `-t rst` goes to "Later":
    no build writes rST with pandoc.
20. **All of pandoc's rST reader** (2026-11-20), not only what the
    user's pandoc-built files use: every directive and role
    `Readers/RST.hs` handles, held to pandoc's `test/rst-reader.rst`,
    `test/tables.rst` and the command tests that read rST, as well as
    to the user's files.
21. **The rST of the docutils and Nikola projects too** (2026-11-20).
    podoc must read the standard rST in the `.rst` files the user
    builds with docutils (`current/RPG/Campaigns/Possible`,
    `current/RPG/WVHTCF`, ...) and with Nikola
    (`tkurtbond.github.io`), as pandoc reads them. podoc does
    not take over those tools' output: not docutils' LaTeX writer,
    not Nikola's templates, blog pages or its own directives and
    roles. Those come out as pandoc gives them: an unknown directive
    as a `Div` with its name as a class, an unknown role as `Code`
    with the class `interpreted-text`.
22. **Reporting what the rST reader drops** (2026-11-20). By default
    podoc is silent, as pandoc is; `--verbose` prints pandoc's
    `[INFO] Skipped ...` lines. A podoc option, proposed as
    `--unknown=warn|error` (the name can change when it is built),
    reports, with file, line and column, every unknown directive and
    role and anything else pandoc drops or skips: as a warning, or as
    an error ending podoc with status 64. podoc's own addition, to be
    listed in docs/user/differences.md.

23. **Images in ms output** (2026-11-20). pandoc's ms writer writes
    `.PDFPIC` only for `.pdf` files and `.PSPIC` for `.ps` and `.eps`;
    any other image (SVG, PNG, JPEG) becomes a groff comment and is
    missing from the PDF, and pandoc converts images only for its TeX
    engines. podoc will convert such images to PDF and write
    `.PDFPIC`, both for PDF output and for `-t ms`. A deliberate
    difference from pandoc, to be listed in docs/user/differences.md.
    Planned as Phase 21. Decided on 2026-11-20 too:
    - **Converters:** bitmaps are converted with the first of
      `img2pdf`, `magick` (or ImageMagick 6's `convert`) and `gm
      convert` found (img2pdf keeps JPEGs unchanged and keeps
      transparency; gm loses transparency).
      **Changed 2026-11-21, during Phase 21; confirmed by the user the
      same day:** `gm` is not used. GraphicsMagick 1.3.45's PDFs hold a malformed
      object (`<< >> endstream` with no `stream`), and gropdf fails on
      them in groff 1.23.0, 1.24.2 and 1.25.0. The chain is `img2pdf`,
      then `magick` (or `convert`). And for groff, `rsvg-convert` is
      asked for PDF 1.4 (`-f pdf1.4`): gropdf in groff 1.23.0 and
      1.24.2 rejects the PDF 1.5 and later cairo writes by default
      (1.25.0 reads both).
    - **`--extract-media=DIR`**, pandoc's option: podoc copies local
      images into `DIR`, as pandoc does, and converts them there too.
    - **Without it,** `-o out.ms` puts the converted images in
      `out-media/` beside `out.ms`. groff finds `.PDFPIC` files from
      the directory it runs in, not the `.ms` file's, so the paths
      written work with groff run in the output's directory. (This
      replaces the user's first idea, one temporary directory for
      the `.ms` and the PDFs.)
    - **To standard output,** without `--extract-media`, the images
      keep pandoc's output and podoc warns, suggesting
      `--extract-media`.
    - **Names:** the image's name with `.pdf` (`map.png` gives
      `map.pdf`); a number is added when two would clash.
    - **Resolution:** the converter is given 96 dpi, pandoc's default
      `--dpi`, for an image with none of its own, so an image's size
      does not depend on which converter is installed.
    - **Case:** `.pdf`, `.ps` and `.eps` are matched exactly, as
      pandoc does; the extensions to convert ignore case.

24. **The heap limit** (2026-11-20). podoc keeps poc's default heap
    limit, 1 GB, which inputs above about 35 MB reach; the environment
    variable `PODOC_HEAP_LIMIT`, a number of megabytes, changes it
    (`GarbageCollectedHeap.SetHeapLimit`). A value that is not a
    positive number ends podoc with status 6; one too big for the
    machine's addresses is taken as the most they allow. Chosen over a
    bigger default (4 GB on 64-bit systems, 2 GB on 32-bit) and over no
    limit, which would let a runaway reach the OOM killer.
25. **Links in rST footnotes are resolved** (2026-11-21). pandoc's
    rST reader leaves named hyperlink references (`` `name`_ ``),
    anonymous ones and substitutions in a footnote's text unresolved,
    with its placeholder URLs (`##REF##name`, `##SUBST##|name|`); podoc
    resolves them, after the rest of the document, so that the main
    text and its anonymous references stay pandoc's. A footnote
    reference inside a footnote stays as pandoc leaves it
    (`##NOTE##2`): resolving it would nest one note in another, which
    no writer, pandoc's or podoc's, renders properly. None of the
    user's 73 rST files is affected.

26. **EPS images in PDF made with groff** (2026-11-21). pandoc's ms
    writer writes `.PSPIC` for `.eps` and `.ps` images, which
    `groff -Tpdf` (gropdf) ignores, so with `--pdf-engine=groff`, the
    default for ms, they are missing from the PDF; `pdfroff` showed
    them, but groff 1.24 and later do not include `pdfroff`. Asked for
    by the user after the 005-merchant scenario's figures (`for-format
    ms`, `.gen.eps`) went missing under groff 1.25.0: for PDF made with
    `groff`, podoc converts local `.eps` and `.ps` images (matched
    exactly, as pandoc matches them) to PDF with Ghostscript (`gs
    -sDEVICE=pdfwrite -dEPSCrop -dCompatibilityLevel=1.4`, PDF 1.4 for
    gropdf before 1.25) and writes `.PDFPIC`. `pdfroff` and `-t ms`
    output keep `.PSPIC`, which `groff -Tps` shows. Planned and done
    as Phase 22.

27. **mom output and PDF through pdfmom** (2026-11-21), on the
    questions of docs/research/pdfmom-backend.md §9. Scheduled as
    Phase 23 (Q1). Its acceptance target is the 005-merchant
    scenario (`return-005-merchant.rst`), made as close as mom allows
    to its statement-sized ConTeXt PDF: the contents at the start, a
    statement page (5.5 by 8.5 in), and the figures. The pages need
    not break in the same places.
    - **Names** (Q2): `-t mom`, `.mom` for `-o`, and
      `--pdf-engine=pdfmom`, the default for mom. `-o x.pdf` with no
      `-t` stays ms.
    - **groff** (Q3): 1.23 and later, `-Tpdf` only (no `pdfroff`, no
      `-Tps`).
    - **Image sizes** (Q4, option a): from the image's `width` and
      `height`; a percentage width is of the line length, so
      `:width: 100%` is the line length. Without them, from `pdfinfo`
      on the PDF podoc made, scaled down to the line length when
      wider; without a size, podoc warns and leaves the image out.
      `PDF_IMAGE` always gets its size, so groff 1.23 (mom 2.5_d)
      works and pdfmom needs no `-U`.
    - **The default template** (Q5): mom's own design (`TYPESET`,
      mom's defaults), with the variables `columns`, `printstyle`,
      `doctype`, `linkcolor` and covers. podoc also ships an example
      template like the user's `statement.ms` (statement page,
      Optima, the contents first), which the user may copy; podoc
      never writes to `~/.pandoc`.
    - **Notes** (Q6): footnotes, or endnotes with
      `--reference-location=document` (settled by the user the same
      day).
    - **Raw formats** (Q7): raw `mom` blocks and inlines are passed to
      mom unchanged, so they may hold anything mom accepts, roff
      requests and escapes included. Other raw formats, `ms` and
      `context` among them, are dropped. The scenario's page break
      before "Map" is the user's to add, as a `raw:: mom` with
      `.NEWPAGE`.
    - **The built-in filters** (Q8): `for-format` gets a `mom` class,
      kept only by the mom writer; mom does not take the `ms` or
      `context` blocks. The general filter gives mom a box for `box`
      (`.BOX`, or a drawn frame if mom 2.5_d has none) and a keep for
      `keep`, going past the user's `general.lua`.

28. **No LaTeX backend** (2026-11-22). After the research in
    docs/research/latex-backend.md, the user decided that podoc will
    not write LaTeX or make PDF through TeX engines: podoc makes PDF
    with groff (ms and mom) and ConTeXt. The plan that was proposed,
    numbered L1, is kept in that document's §10.

29. **No port of skylighting** (2026-11-22). After the research in
    docs/research/syntax-highlighting-big.md, the user decided that
    highlighting through a port of skylighting (its regex engine,
    tokenizer and 164 syntax files, for ms, mom and ConTeXt) is too
    big, and will not be done. podoc keeps writing code plain. A
    smaller form of highlighting, or accepting pandoc's highlighting
    options, is a separate question, not settled here.

30. **Comments in italic in the proportional style** (2026-11-22).
    After the research in docs/research/vgrind.md (its question V1),
    the user decided that the proportional style of the small
    highlighting design (docs/research/syntax-highlighting-small.md)
    sets comments in italic, as vgrind does, as well as reserved words
    in bold.

31. **Reserved-word lists in podoc's own format only** (2026-11-22).
    On vgrind.md's question V3, the user decided that podoc reads
    users' reserved-word lists in its own format only, not in
    vgrindefs format.

32. **Column width and gap for aligned code** (2026-11-22). On
    vgrind.md's question V4, part 2: if the proportional style aligns
    columns (vgrind.md §8), the defaults are 0.5 em per source column
    (*W*) and a least gap of 1 em (*G*), and the user must be able to
    change both. The form of alignment (V4 part 1) is decision 33.

    How they are changed (decided the same day): through template
    variables, `code-column` and `code-gap`, set with `-V` or in the
    metadata like podoc's other variables. Each value is a plain
    number of ems (`code-column: 0.4`), so one setting serves every
    format; each template adds its own unit (`m` in ms and mom, `em`
    in ConTeXt) and holds the default:

    ```
    .nr PdCodeCol $if(code-column)$$code-column$$else$0.5$endif$m
    .nr PdCodeGap $if(code-gap)$$code-gap$$else$1$endif$m
    ```

    ```
    \newdimen\PdColumn \PdColumn=$if(code-column)$$code-column$$else$0.5$endif$em
    \def\PdGap{$if(code-gap)$$code-gap$$else$1$endif$em}
    ```

    The writer writes source column numbers, not lengths
    (`\h'|28*\n[PdCodeCol]u'`, `\PdSeg{28}{...}`), so its output does
    not depend on the widths and no command-line option is needed.
    Not yet verified: the experiment wrote lengths directly. Ems are
    fixed at the body size where the template sets them.

33. **The form of alignment is a choice** (2026-11-22). On vgrind.md's
    question V4, part 1: the user chooses the form with podoc's own
    option `--code-align=none|fixed|elastic|hybrid`, or with
    `code-align` in the document's metadata. The default is `hybrid`.
    - `none`: the proportional style with spaces kept as they are;
    - `fixed`, `elastic`, `hybrid`: as in vgrind.md §8.1.

    The option changes what the writer writes (fixed writes no
    measuring lines), so it is read by the writer, not only by the
    template. When both are given, the command line wins, as pandoc's
    `-M` wins over a document's metadata. Being podoc's own, it goes
    in docs/user/differences.md when it is implemented.

34. **mom code blocks at the left margin** (2026-11-22). `PdMom`
    writes code blocks as mom's `.QUOTE` with `.CODE`, as mom's
    documentation advises, and `.QUOTE` indented them by about an inch
    (75 pt). The user preferred them at the margin, with the indent a
    template variable: `default.mom` and `statement.mom` set
    `.QUOTE_INDENT $if(code-indent)$$code-indent$$else$0$endif$`.
    `code-indent` takes mom's own argument, as the other mom variables
    do (`2m`, `1P`, or a whole number of paragraph indents). `PdMom`
    uses `.QUOTE` only for code blocks. Its `.CODE OFF` before
    `.QUOTE OFF`, which mom's documentation calls unneeded, was kept:
    removing it moved nothing, on one page or across eight.

35. **The code style option** (2026-11-22). On
    syntax-highlighting-small.md's Q1: the option is
    `--code-style=none|mono|proportional`, and `code-style` in the
    metadata sets it too. The default is `none`. A single code block
    overrides it with a class: `.mono`, `.proportional` or `.plain`
    (for `none`), as ```` ```{.oberon .proportional} ```` in markdown
    or `:class: proportional` in rST. The block's class wins, then the
    command line, then the metadata.

36. **The ms code font** (2026-11-22). On the study's Q6: ms code
    blocks are written with `\f[CR]`, not `\f[C]`, which groff 1.25
    cannot open; a change of its own (Phase 24.2), and a difference
    from pandoc for docs/user/differences.md.

37. **mom's proportional code in roman** (2026-11-22). On the
    study's Q7: the proportional style keeps `.QUOTE`, set in roman
    with `.QUOTE_FONT R` before the block.

38. **Inline code is highlighted, in the code font** (2026-11-22). On
    the study's Q2: inline code with a language class gets its
    reserved words in bold, in either style, and stays in the code
    font even in the proportional style, since in the text font it
    would be hard to tell from the running text.

39. **Pascal: a list per mode** (2026-11-22). On the study's Q4: each
    FreePascal mode has its own list, chosen by the class (`objfpc`,
    `delphi`, `fpc`, `tp`, `macpas`, `iso`; study §5.4). Plain
    `pascal` means `fpc`, FreePascal's default mode (decided
    2026-11-22).

40. **Users' lists from files and metadata** (2026-11-22). On the
    study's Q5: both `--keywords=pascal:words.txt` and the metadata
    field `keywords` (study §6). A list adds to the built-in one
    unless it says otherwise; both forms are accepted (decided
    2026-11-22):
    - in a file, a first line `#!replace` makes the file replace the
      built-in list, and a line `-word` removes that word from it;
    - in the metadata, a plain list adds, and
      `keywords: {pascal: {replace: true, words: [...]}}` replaces;
      `-word` in a list removes.

41. **Oberon variants** (2026-11-22). On the study's Q8: the built-in
    lists know original Oberon, Oberon-2, Oberon-07 and Component
    Pascal, each as a class; `oberon` means Oberon-2. The classes
    (decided 2026-11-22): `oberon` and `oberon2` for Oberon-2,
    `oberon1` and `oberon87` for the original, `oberon07` for
    Oberon-07, `cp` and `componentpascal` for Component Pascal.

42. **Code with no known language** (2026-11-22). On the study's Q9:
    in the proportional style, a code block with no class or an
    unknown one is still set in the text font and aligned, with
    nothing in bold.

43. **Comments in italic in mono too** (2026-11-22). On the study's
    Q10: the mono style sets comments in italic monospace, as the
    proportional style does (decision 30).

44. **Strings are left whole** (2026-11-22). On the study's Q11: a run
    of two or more spaces inside a string literal does not start an
    alignment segment; the spaces are part of the string's value, not
    layout.

45. **Built-in lists hold reserved words only** (2026-11-22). On the
    study's Q3: words a language reserves, and nothing else. Oberon's
    predeclared identifiers, FreePascal's modifiers, C++'s contextual
    words, C's preprocessor names and sh's builtins can all be names,
    so bolding them would sometimes be wrong; a user who wants them
    adds them with a list (decision 40).

46. **HTML output too** (2026-11-22). The study left HTML out (its
    §2); the user added it, as Phase 24.5. The scanner and the lists
    are shared; only the writing differs:
    - *mono*: reserved words in `<b>`, comments in `<i>`, inside the
      `<pre><code>` written now;
    - *proportional*: `pre` in the body font, and only the `fixed`
      alignment: each segment a `<span>` placed at `left:` its
      column times `code-column`, in a line that is
      `position:relative`. `elastic` and `hybrid` need the text
      measured, which HTML cannot do without JavaScript; with HTML
      they fall back to `fixed`.
    - The CSS goes in the template inside `$if(...)$`, so the output
      with the style `none` stays byte for byte as it is now.
    - The text inside `<pre>` is unchanged, so copying it from a
      browser gives the code exactly.

47. **`code-keywords`, not `keywords`** (2026-11-22). Decision 40's
    metadata field `keywords` is pandoc's field for the document's own
    keywords: it goes into HTML's `<meta name="keywords">` and
    ConTeXt's PDF `keyword=`. Given a map, pandoc 3.14 writes
    `content="true"`. The user decided that the metadata field is
    `code-keywords` and the option `--code-keywords=lang:file`,
    beside `code-style` and `code-align`. Decision 40's forms are
    otherwise unchanged.
48. **mermaid diagrams through pomermaid** (2026-11-23). pomermaid,
    the user's Oberon mermaid renderer (`../pomermaid`),
    draws mermaid code blocks. `--filter pandoc-mermaid-selenium-filter`
    (`-F`), the name the user's makefiles give, runs it instead of
    being ignored, and `--filter pomermaid` does the same; without
    either, mermaid blocks stay code blocks. Given to `--lua-filter`,
    the names are files, as in pandoc (83). Replaces decision 4.
49. **SVG files and images for the other formats** (2026-11-23). ms
    and mom get pomermaid's pic as a raw block, ConTeXt its MetaPost;
    every other format gets `mermaid-images/<sha1>.svg`, the SHA-1 of
    the block's text as the user's Python filter names its PNGs, made
    only if it is not there, and the block becomes a paragraph with
    that image, keeping the block's identifier and attributes.
50. **On failure, warn and keep the code** (2026-11-23). If pomermaid
    is not found (one warning) or ends with an error (its messages
    and a warning), the block stays a code block and podoc goes on,
    as the Python filter does.
51. **Fonts from the document** (2026-11-23). For ms and mom,
    pomermaid draws in the `fontfamily` variable or metadata field
    (with `R` added, `TR` by default) at `pointsize` (`10` for ms,
    `12.5` for mom, their templates' sizes; a `p` or `pt` is
    dropped); a value that is not a groff family or a number of
    points is warned about and the default used. ConTeXt gets
    pomermaid's own fonts.
52. **Each diagram's settings** (2026-11-23). The user asked for a
    layout that does not stack subgraphs and a way to make diagrams
    smaller in ConTeXt and groff, then for a way to give pomermaid
    options for particular diagrams in YAML metadata, a block or a
    file; the user accepted this design. A diagram is named by its
    block's identifier. Its settings `size`, `subgraphs`, `width` and
    `font` come from, first to last: the block's attributes (not
    `width`, which stays the image's width in HTML, as with the
    Python filter); `mermaid.diagrams.<id>` in the metadata; the
    variables `mermaid-size` and so on, or metadata fields of those
    names; the metadata map `mermaid`; then decision 51's. They are
    pomermaid's `--size`, `--subgraphs` (stack or side, pomermaid's
    decision 71; pomermaid's default, stack, is kept), `--width` and,
    for ms and mom only, `--font`. A value podoc cannot use is warned
    about and the next place looked at.
53. **ConTeXt sizes** (2026-11-23). With a size, the ConTeXt raw
    block is wrapped in `\start\switchtobodyfont[<size>pt]` ...
    `\par\stop`: pomermaid's MetaPost takes its em from the body
    font, so this scales the text, boxes and spacing (seen in a PDF).
    `--size` is passed too.
54. **SVG names with settings** (2026-11-23). An SVG drawn with
    settings is named by the SHA-1 of its text, a new line and its
    options (` --size 7 --subgraphs side`), so that changed settings
    make a new file; without settings the name is decision 49's. The
    attributes `size`, `subgraphs` and `font` are not copied to the
    image.
    - It does not imitate pandoc's skylighting markup (a `<span>`
      per token, numbered lines, colour).
55. **An Org mode reader** (2026-11-26). After the research in
    docs/research/org-mode-reader.md, the user asked for one: podoc
    reads Org as pandoc 3.14's `-f org` does, its JSON matching
    pandoc's byte for byte, except as decision 57 says. pandoc 3.14
    is the oracle and its source, unpacked from the tarball cabal
    built the installed pandoc from, is in
    `pandoc-3.14`; the Org
    reader's expected files are made with 3.14, not 3.10.
56. **All of pandoc's Org reader** (2026-11-26), not only what the
    user's 663 `.org` files use: everything `Readers/Org/` handles,
    held to pandoc 3.14's `test/Tests/Readers/Org/` cases, the 36
    `test/command/*.md` files that read Org, `test/org-select-tags.org`,
    and the user's files. The user's files are compared by a local
    script only; nothing from them is copied into the repository.
57. **LaTeX commands kept raw; Org entities read** (2026-11-26,
    revised the same day). Org entities are read as pandoc reads
    them: a `\name`, with any trailing `{}` dropped, found in
    texmath's MathML entity table (texmath 0.13.3.5's
    `Readers/MathML/EntityMap.hs`) is a `Str` of its character
    (`\alpha` gives `α`, `\nbsp` U+00A0), looked up first, before
    LaTeX. texmath's table has the same 2,125
    names as the HTML5 table `PdEntities` holds for the markdown
    reader, and the same characters for all but six, which the Org
    reader takes from texmath: `epsilon` (U+03F5) and `varepsilon`
    (U+03B5), swapped, and `DotDot`, `TripleDot`, `tdot` and
    `DownBreve`, each a space before its combining mark (checked with
    pandoc 3.14 on 2026-11-26). With `e:nil` it is the text
    `\name` itself; `tex:nil` and `tex:verbatim` do not change it.
    Where pandoc's reader turns any other LaTeX command into inlines
    through texmath (`\textbf{x}` becomes `Strong`), podoc keeps the
    command as `RawInline (Format "latex")`. Where a command ends is
    podoc's general raw TeX rule (`PdMdInline.RawTeX`), not pandoc's
    LaTeX reader. What needs no texmath stays as pandoc has it:
    `$...$`, `\(...\)` and the other math, LaTeX environments as raw
    blocks, and the `tex:nil` (commands dropped) and `tex:verbatim`
    (commands as text) settings. The commands kept raw are listed in
    docs/user/differences.md.
58. **Reporting what the Org reader drops** (2026-11-26), as decision
    22 for rST. podoc gives pandoc's warnings (`Ignoring unknown Org
    export option`, a missing include) as pandoc does, and whatever
    `[INFO]` lines pandoc gives under `--verbose`.
    `--unknown=warn|error` reports, with file, line and column, what
    the reader keeps unread or drops without the author asking:
    keywords it does not know (kept as `RawBlock org`), `#+BEGIN_`
    blocks it does not know (made `Div`s), unknown macros, and the
    LaTeX commands decision 57 keeps raw. Not reported: what the
    author asked to drop (`COMMENT` trees, `noexport` and excluded
    tags, comment blocks and lines, `:nil` settings); `ARCHIVE` trees,
    which `arch:` governs; and drawers and planning lines, which
    pandoc's defaults drop but which are normal in files written for
    Emacs, so that reporting them would be noise (the user's choice,
    2026-11-26; `d:` and `p:` keep them).
59. **No Org writer for now** (2026-11-26). `-t org` goes to "Later",
    as the rST writer did (decision 19): no build writes Org.
60. **Org table widths that add up to 0** (2026-11-26). When every
    column of an Org table has width 0 (`| <0> |`), pandoc divides 0
    by 0 and writes the widths as NaN, `null` in JSON. podoc gives
    those columns `ColWidthDefault` instead, the user's choice, and
    lists it in `docs/user/differences.md`.
61. **Plain-text math in HTML** (2026-11-26). pandoc 3.14's HTML
    writer converts TeX math to MathML by default (3.10's wrote it as
    plain text). podoc keeps plain-text math, the user's choice, so
    `-s` HTML keeps the style sheet's `.display.math` rule; it is
    listed in `docs/user/differences.md`. MathML goes to "Later".

62. **pic diagrams through mppic** (2026-11-28). mppic, the user's
    GNU pic for MetaPost (`../mppic`, version 0.1.0),
    draws code blocks with the class `pic`, as pomermaid draws
    mermaid blocks (decision 48). `--filter mppic` (`-F`) switches it
    on for every format; without it pic blocks stay code blocks, as
    in pandoc, which has no pic filter. Given to `--lua-filter`, the
    name is a file, as in pandoc (83).
63. **ms, mom and ConTeXt only** (2026-11-28). ms and mom get the
    block's pic as a raw block, with a `.PS` line before it and a
    `.PE` line after it unless it has a `.PS` line already; they need
    no program, since groff's `-p` draws it. ConTeXt gets mppic's
    MetaFun as a raw block. Every other format keeps the code block;
    SVG goes to "Later".
64. **troff's text by default** (2026-11-28). A pic block shared by ms
    and ConTeXt has troff's escapes (`\fB`, `\(em`) in its strings, so
    podoc runs mppic with `--troff-text`; a setting `text`, `troff`
    (the default) or `tex`, given as decision 52's settings are (the
    block's attribute, `pic.diagrams.<id>`, the variable or field
    `pic-text`, the map `pic`), sends strings written in TeX as they
    are.
65. **x11 colours for ConTeXt** (2026-11-28). pic's colours are X11's,
    which mppic's MetaFun writes by name and ConTeXt knows only after
    `\usecolors[x11]`; podoc writes that once, in the raw output
    before the first pic block drawn, so no template need change.
66. **A `figname` graphic is placed where its block is** (2026-11-28).
    A block that sets `figname = name` makes mppic define a graphic,
    `\startuseMPgraphic{name}`, and draw nothing; troff ignores
    `figname` and draws the picture in place. So that the block draws
    in every format, podoc writes `\useMPgraphic{name}` after each
    graphic mppic defines. The name stays defined, so a raw ConTeXt
    block can place it again; a later block with the same name
    replaces it, after the earlier one is drawn.
67. **pic pictures are centred in ConTeXt** (2026-11-28). In groff the
    macro package's `.PS`, not pic, centres a picture, and podoc's
    ConTeXt output plays the macro package's part, so podoc centres
    it, not mppic, whose output is drawn where it is: the raw block is
    between `\startalignment[middle]`, `\dontleavehmode` and
    `\stopalignment` (without `\dontleavehmode` the graphic is a box
    of its own, which the alignment does not move). An option in mppic
    could come later.
68. **`.LP` before a pic block right after a heading, in ms**
    (2026-11-28). ms's `.SH` leaves its bold font on until a paragraph
    macro, so a picture right after a heading had bold text. podoc
    writes `.LP` before a pic block that follows a heading in the same
    list of blocks (the document's, or a block quote's, div's or
    figure's). mom needs nothing: its `.HEADING` leaves no font on.
69. **pic text at 10 points in mom** (2026-11-28). A picture's boxes
    are sized in inches, its text in the document's point size: 10 in
    podoc's ms, 12.5 in mom's `TYPESET`, where text drawn for ms runs
    out of its boxes. In mom podoc puts the block between `.ps 10` and
    `.ps`, so that a picture looks the same in both, and the text
    after it is back at mom's size.
70. **pic diagrams as images in HTML only** (2026-12-02). With
    `-F mppic`, HTML output gets a pic block as an image, as mermaid
    blocks get one (decision 49), in SVG or PNG. Markdown and every
    other format but ms, mom and ConTeXt keep the block as it is, a
    code block (decision 63), unlike mermaid blocks. Replaces the
    "Later" entry of decision 63's SVG for HTML.
71. **The user chooses SVG or PNG** (2026-12-02). A setting `format`,
    `svg` or `png`, looked up as decision 52's settings are: the
    block's attribute `format`, `pic.diagrams.<id>.format`, the
    variable or metadata field `pic-format`, the map `pic`. A value
    other than `svg` or `png` is warned about and the next place
    looked at.

72. **Drawn by groff, not mppic** (2026-12-02). The picture is drawn as
    ms's PDF draws it, so it looks the same in both and its troff
    text (decision 64) means the same: `groff -p -Tpdf` on `.PS` ...
    `.PE` (decision 63's form); Ghostscript's `bbox` device finds the
    picture, and `gs -sDEVICE=pdfwrite` with `-dFIXEDMEDIA` and a
    `PageOffset` crops the page to it, with 4 points of margin;
    `pdftocairo -svg` or `-png -transp` makes the image. Tried on
    Fedora, 2026-12-02 (groff 1.25.0): both crop cleanly.
    `pdftocairo`'s own `-x -y -W -H` crop PNG but not SVG or PDF, so
    the crop is Ghostscript's. mppic's `--mpost` and MetaPost's SVG
    stay in "Later": its text would be TeX's or troff's translated,
    and it needs MetaPost.
73. **SVG by default** (2026-12-02). It scales, and is what mermaid
    blocks get. pdftocairo draws text as outlines, so the SVG needs
    no fonts but its text cannot be selected.
74. **PNG resolution** (2026-12-02). A setting `dpi`, looked up as
    `format` (`pic-dpi`, ...), 192 by default (twice CSS's 96, sharp
    on high-density screens). So that the PNG shows at the
    picture's size, the image gets a `width` attribute in `px`,
    its width in points times 96/72, unless the block gives `width`
    (as decision 52 keeps it for the image) or `height` (2026-12-02:
    a width beside the block's height would distort the picture). A
    `dpi` is a whole number from 1 to 2400 (2026-12-02), so that a
    mistyped one does not ask for a PNG too large to draw.
75. **File names** (2026-12-02). `pic-images/<sha1>.svg` or `.png`
    beside the document, named as decisions 49 and 54 name mermaid's:
    the SHA-1 of the block's text, and of its settings when it has
    any (`format` and `dpi` among them); a file already there is used
    as it is. The block becomes a paragraph with the image, keeping
    its identifier and its attributes but pic's own settings: `text`,
    `format` and `dpi` (`text`, decision 64's, since 2026-12-02: it
    means nothing to groff, and mermaid's image drops mermaid's
    settings likewise).
76. **Programs and failure** (2026-12-02). Needs groff, Ghostscript
    (`gs`) and pdftocairo, looked for once (`command -v`). One
    missing: one warning naming it, and the blocks stay code blocks;
    a program that fails: its messages, a warning, and that block
    stays a code block (decision 50). Only HTML needs
    them; ms, mom and ConTeXt need none, as now.
77. **A block that may read a file is drawn every time** (2026-12-02).
    Its name is the SHA-1 of its own text (decision 75), which does
    not change when a file it reads does, so a file already there
    could be a stale picture. A block with a `.PS <` line, the word
    `copy` (pic's `copy "file"`) or a line starting `.so` is drawn on
    every run, its image written over the one of that name. The test
    is a plain search, not a parse: a block it takes by mistake is
    only drawn again. Other blocks reuse their file as decision 75
    says. Putting the file's contents into the name would cover
    `.PS <file` only; leaving it to the user (removing `pic-images`)
    gives no warning of a stale picture.
78. **A Lout writer, as Phase 31** (2026-12-05). podoc's own output,
    as mom is (decision 27): pandoc has none, so there is no oracle.
    The research, its experiments (E1 to E16) and risks (R1 to R12)
    are in `docs/research/polout-writer.md`; decisions 78 to 93 are
    the user's answers to its questions Q1 to Q16. polout is GPL-3:
    podoc runs it as a program and never links it.
79. **Names** (2026-12-05). `-t lout`, and `.lout` for `-o`;
    `--pdf-engine=polout`, the default for `-t lout` with `-o x.pdf`,
    always run with `-8` (UTF-8 input). `-o x.pdf` with no `-t` stays
    ms. `--pdf-engine=lout`, the C lout, has no `-8` and would read
    UTF-8 as Latin-1, so podoc refuses it with status 6.
80. **`@Doc` by default** (2026-12-05). The template writes the setup
    in the document (`@SysInclude`s of `bsf`, `dsf` and the format's
    file, and its own `@Use` clauses), so that its variables can set
    the setup's options, and makes a doc's title of centred displays.
    It does not include the user's `mydefs`; a user's template can.
81. **Headings past Lout's levels** (2026-12-05). A heading deeper
    than the format's last sectional level becomes a display heading,
    unnumbered and not in the contents, each level in its own style:
    bold italic, then bold, italic and small caps. A doc or a report
    has three levels, so pandoc's levels 4 to 6 take the first three
    styles; a book has four, so levels 5 and 6 take the first two.
82. **Straight quotes in code and in text** (2026-12-05). A `'` or
    `` ` `` is written as `{@Char quotesingle}` or `{@Char grave}`,
    joined to its neighbours (E16, polout's decision 42), in code and
    wherever one is left in a `Str` (where the other writers keep it
    straight).
83. **Code: podoc's own highlighting by default** (2026-12-05).
    `PdCode`, with `--code-style` and `--code-align` as in the other
    writers, and no program run. A setting `lout-code`, the variable
    or the metadata field: `packages` uses Lout's program packages
    (`cprint`, `python`, `oberon` and the rest, run by polout through
    poprg2lout) for the languages they cover, with `straightquotes {
    Yes }` in each package's setup, and podoc's own highlighting for
    the others.
84. **Figures as in ms, `@Figure` by choice** (2026-12-05). By
    default a figure is a centred display with its caption centred
    below it, where it is written, with no number, as podoc's ms
    writes it. A setting `lout-figure-location`, the variable or the
    metadata field, makes every figure polout's `@Figure`, numbered,
    with `@Location` set to it: `PageTop`, `EvenPageTop`, `FullPage`,
    `EvenFullPage`, `PageFoot`, `ColTop`, `ColFoot`, `ColEnd`,
    `Display`, `AfterLine`, `TryAfterLine` or `Raw`. Another value is
    warned about and the default used. A figure's own `location`
    attribute goes to "Later".
85. **Math is Lout's `@Eq`** (2026-12-05). For now a math element's
    text is taken to be `@Eq` notation, and written unchanged: inline
    `@Eq { ... }`, display `@CenteredDisplay @Eq { ... }`, and
    `@SysInclude { eq }` in the setup. TeX in it gives polout's
    warnings and garbled output, not a failure (tried, 2026-12-05).
    Translating TeX math to `@Eq` goes to "Later". *Replaced by
    decision 94 (2026-12-05).*
86. **polout's messages: only text lost** (2026-12-05). podoc passes
    on, as warnings, the last run's messages that mean text was lost
    (such as "replaced by space", "object deleted", "EPS file
    ignored"); all of them with `--verbose`.
87. **Runs until the messages settle** (2026-12-05). polout is run
    again while its messages change from one run to the next, at most
    four times; a setting `lout-runs`, the variable or the metadata
    field, sets the most runs instead.
88. **`-S` unless `lout-code: packages`** (2026-12-05). polout runs
    in safe mode, so raw `lout` cannot run programs through `@Filter`
    or `@Pipe`, except when decision 83's packages need poprg2lout.
89. **OpenType and TrueType fonts in Phase 31** (2026-12-05).
    `mainfont` and `monofont` name font files, defined for polout
    through `@FontDef` in the template.
90. **Report and book by `documentclass`** (2026-12-05).
    `-V documentclass=doc|report|book`, as pandoc's LaTeX; `doc` is
    the default. podoc gains `--top-level-division=default|section|
    chapter|part`, with `default` meaning `chapter` for a book and
    `section` otherwise. One `default.lout`, its three setups behind
    conditionals on variables the writer sets for the format it
    writes, so that the body and the setup agree.
91. **Text before the first heading** (2026-12-05). In a book it goes
    in `@Introduction`, or in `@Preface` with `lout-leading: preface`
    (the variable or the metadata field). In a report it goes in
    `@Abstract` with no title (`@AbstractTitle {}`), after the
    `abstract` if there is one. (An untitled `@Section` still took a
    number, 2026-12-05.)
92. **A book's divisions** (2026-12-05). Under
    `--top-level-division=part` each level-1 heading, and any text
    under it, becomes `@PartNumber`, `@PartTitle` and `@PartText` on
    its first chapter, as Lout has parts. And classes of podoc's own
    on a level-1 heading of a book: `.preface`, `.introduction` and
    `.appendix` make it `@Preface`, `@Introduction` or `@Appendix`.
93. **polout 0.3.0 or later** (2026-12-05). It has straight quotes
    (0.2.0), the four-level book (polout bug 4, 0.2.0) and overflowing
    objects too high for a page instead of losing the rest of the
    document (0.3.0). docs/user/podoc.md names it as the least podoc
    needs.
94. **`@Eq` math in `eq` code blocks** (2026-12-05; replaces decision
    85). `@Eq` notation inside `$...$` would be misread by every other
    writer (HTML gives it to MathJax as TeX). Instead, a code block
    with the class `eq` holds `@Eq` notation: the Lout writer writes
    it as `@CenteredDisplay @Eq { ... }`, with `@SysInclude { eq }`
    in the setup, with or without decision 95's filter. TeX math
    (`Math`) in the Lout writer is written as text, as podoc's ms
    writes it; translating it to `@Eq` stays in "Later".
95. **Other formats through a filter, `-F polout-eq`** (2026-12-05),
    as pic and mermaid have theirs. With it, ms, mom and ConTeXt get
    an `eq` block as a PDF image, and HTML as an SVG or PNG image;
    markdown and the other formats keep the code block. Without it,
    every format but Lout keeps the code block.
96. **Drawn by polout** (2026-12-05). The block is set alone, as
    `@SysInclude { eq }`, `@SysInclude { picture }` and
    `@Illustration { @Eq { ... } }`, by `polout -8 -S -PDF`, which
    makes a PDF the size of the equation (tried with polout 0.3.0,
    2026-12-05: 66 by 31 points, no crop needed); `pdftocairo -svg`
    or `-png -transp` makes HTML's image. The settings `format`
    (`svg`, the default, or `png`) and `dpi` (192 by default) are
    looked up as decision 52's (`eq-format`, `eq-dpi`, the map `eq`,
    the block's attributes), through `PdDiagram`; the images are
    `eq-images/<sha1>.pdf`, `.svg` or `.png` beside the document,
    named and reused as decision 75's. A program missing or failing:
    a warning, and the block stays a code block (decision 76).
97. **Blocks only, at first** (2026-12-05). Inline `@Eq` (inline code
    with `{.eq}`) goes to "Later": as an image in another format it
    would sit on the baseline and look wrong.
98. **Strikeout as plain text in Lout** (2026-12-05), as Lout has no
    strikeout.
99. **`LineBreak` as `@LLP`** in Lout (2026-12-05).
100. **Unnumbered sections with `@BypassNumber {}`** (2026-12-05),
     though their subsections then number from "1." rather than
     "N.1".
101. **Held notes and ids go to the next paragraph** (2026-12-05):
     a note or id before a display waits for the next paragraph, even
     one in the next section.
102. **Raw displays and lists, so gaps are not doubled** (2026-12-05).
     Displays are Lout's raw forms after `@DP`, lists end with
     `@RawEndList` (and start raw when first in a container), and the
     next `@PP` gives the gap; so adjacent lists show no extra gap.
103. **No-break spaces as `~`** (2026-12-05): `{}~` when not after a
     word, a space in a line block, as Times Base has no U+00A0.
104. **Tables and images wait for Phase 31.2** (2026-12-05): until
     then a table is left out with a warning, and an image is its
     description, so a figure's caption shows twice.
105. **The general filter in Lout** (2026-12-05): `box` shrinks to its
     content, not the full width; its Span classes report
     "unimplemented" for lout, as for an unknown format.
106. **Task-list boxes are a font matter** (2026-12-05): ☐ and ☒
     (U+2610, U+2612) are missing from Times; left to Phase 31.5's
     fonts.
107. **Footnotes need three polout runs** (2026-12-05), which decision
     87's runs until the messages settle must allow for in Phase 31.5.
108. **Ask polout for widths** (2026-12-05). polout 0.3.0 scales an
     `@IncludeGraphic` too wide for its place horizontally only, which
     distorts it, or leaves it out ("deleted (too wide)"), and Lout
     has no length that is a fraction of the available width. The
     user relays two requests to the polout session: a too-wide
     image scaled evenly in both directions to fit, at any factor,
     and a length given as a fraction of the available width. Until
     polout has them, Phase 31.2 writes images at their natural size
     (or an absolute width or height given), and leaves out relative
     widths: tables' relative column widths and `width=N%`. Recorded
     in docs/user/differences.md.
109. **More than 26 columns: warn, drop the rest** (2026-12-05).
     Lout's `@Tbl` names at most 26 cells, A to Z; a wider table is
     written with its first 26 columns and a warning that the others
     are left out.
110. **Lout's `elastic` and `hybrid` are written as `fixed`**
     (2026-12-05). Lout cannot measure text into a length, so
     `--code-align=elastic` and `hybrid` give `fixed`'s layout, as in
     HTML; an invisible copy of the text (`white @Colour`) was
     rejected, since it breaks copy and paste and grows the file
     quickly. Under `lout-code: packages`, `--code-style=mono` gives
     the packages' `style { fixed }`, plain Courier by default.
111. **Lout's headings numbered as pandoc's** (2026-12-05). Unnumbered
     unless `-N` or `numbersections`: otherwise `default.lout` sets
     the setup's `@ChapterNumbers`, `@SectionNumbers` and the rest to
     `None`.
112. **Divisions a format lacks: warn, use the default** (2026-12-05).
     `--top-level-division=chapter` or `part` with a doc or a report,
     and `section` with a book, are warned about, and the format's
     default division is used: `section` for a doc or a report,
     `chapter` for a book.
113. **A report's leading text needs a template** (2026-12-05).
     Without `-s` the text before a report's first heading, which
     decision 91 puts in `@Report`'s `@Abstract`, is left out with a
     warning.
114. **No cover sheet in a report** (2026-12-05). `default.lout`
     writes `@CoverSheet { No }`; the variable `lout-coversheet`
     gives Lout's cover sheet.
115. **A book has one preface and one introduction** (2026-12-05).
     Lout's `@PrefacePlace` and `@IntroductionPlace` take one galley
     each, and drop another without a message; a second `.preface`
     or `.introduction` is warned about and written as a chapter.
116. **Lout's fonts in a database beside the output** (2026-12-05).
     polout takes `@FontDef` only from a database file (`.ld`), not
     from the document ("@Use symbol out of place"), so decision
     89's definitions are not in the template: with `mainfont` or
     `monofont`, podoc writes them to `<stem>-fonts.ld` beside `-o
     <stem>.lout`, or to `podoc-fonts.ld` in the current directory,
     with a warning, when the output is standard output; under PDF
     output (31.6) in its temporary directory. The template names it
     by its quoted absolute path, `@Database @FontDef { "..." }`.
117. **A font's faces from its options, then its name**
     (2026-12-05). Bold, italic and bold italic come from
     `mainfontoptions` and `monofontoptions` (`BoldFont=`,
     `ItalicFont=`, `BoldItalicFont=`, as fontspec's options); a
     face not given is looked for as the file's name with `Regular`
     replaced by `Bold`, `Italic` or `BoldItalic`; failing that the
     regular file is used for it, with a warning.
118. **podoc finds the font files** (2026-12-05). A name with a
     directory as given; otherwise in the current directory, the
     input's directory (and, for the other faces, the regular
     face's), then `~/.fonts`, `~/.local/share/fonts`,
     `/usr/share/fonts` and `/usr/local/share/fonts` and their
     subdirectories, as polout's demo does; written as quoted
     absolute paths. A file not found is warned about, and Times or
     Courier kept.
119. **`@Name` from the font's own name** (2026-12-05). podoc reads
     the PostScript name (name ID 6) from the font file's `name`
     table, so that polout does not warn (37.31) that they differ.
120. **An equation is a centred display** (2026-12-05, for Phase
     32.1; adds to decision 96). A paragraph of the image alone is
     placed as each writer places a lone image: ms centres it, mom
     sets it at the left margin, ConTeXt inline, tight under the line
     before (tried with polout 0.3.0's PDF). So `PdEq` puts the image
     paragraph in a Div with the class `eq`, and ms, mom and ConTeXt
     set such a Div holding one image as a centred display. The image
     stays an `Image`, so that PDF output and `--extract-media` copy
     it, as a raw block's file would not be; other writers see a Div.
121. **polout's messages give the block's own lines** (2026-12-05).
     polout reports against the Lout file podoc writes for the block;
     its line numbers are made the block's own, as pic blocks' groff
     messages are (decision 76's `.lf`), naming the block's
     identifier when it has one. polout's status is 0 even for an
     error, so a block becomes an image unless polout fails or its PDF
     is empty.
122. **An equation in HTML is centred by its own style** (2026-12-06,
     for Phase 32.2; adds to decision 120). For HTML the Div with the
     class `eq` gets `style="text-align: center"`, so the image is
     centred with or without `-s` and whatever the stylesheet; ms,
     mom and ConTeXt centre the Div themselves and ignore the style.
     A rule in the default template's styles was the alternative.
123. **An equation's image in HTML has its text as `alt`**
     (2026-12-06). The block's `@Eq` text, its lines joined by
     spaces, is the image's description, so that a screen reader or a
     browser without images gets something readable; pic and mermaid
     images keep none.
124. **polout 0.4.0 or later** (2026-12-06; replaces decision 93's
     least version). polout 0.4.0 no longer stops ("assertion failed
     (105)") on an `@HSpan` or `@VSpan` out of place, as in a `-t
     lout` fragment with a table run through polout by hand, without
     `@SysInclude { tbl }`; it also adds `SOURCE_DATE_EPOCH`,
     `--help` and `--version`. README.md, docs/user/podoc.md and
     NEWS.md name it. The comments in `PdLout` and `default.lout`
     still say 0.3.0: standalone output, which includes `tbl`, is set
     by either.
125. **`--pdf-engine=poroff`** (2026-12-15, the user's #1a). poroff,
     the Heirloom tools ported to Oberon-2, is an engine for ms, as
     groff is. Standalone ms for it uses podoc's own template,
     `default.poroff.ms`, unless `--template` names another: groff's
     `default.ms` uses `.pdfhref`, `.pdfinfo`, `.defcolor`, `.fam`
     and sizes in units, which heirloom troff and its ms lack.
126. **What poroff's ms writes** (2026-12-15, #2a). A link is its
     text alone, with no `.pdf*` request; links between documents and
     PDF bookmarks, through heirloom troff's own requests, are for
     later. Strikeout is grey text through `\X'SetColor:...'`. The
     template mounts `CBI` from devps's `CX` (Courier-BoldOblique),
     which heirloom lacks under that name, so code in bold italic
     sets.
127. **Images for poroff are EPS, written as `.BP`** (2026-12-15,
     #3a). `PdImages` converts each image that isn't PostScript to EPS
     (through PDF and `pdftops -eps`), and the writer sets it with
     `-mpictures`'s `.BP`, its height from the image's size or its
     `%%BoundingBox`, scaled down to the line's length.
128. **poroff's commands** (2026-12-15, #4a). podoc runs `tbl`, `pic`
     (only when the document has `.PS`), `eqn`, `troff -mg -ms`
     (with `-mpictures` when there is a `.BP`), `dpost` and `ps2pdf`,
     each named by the environment's `TBL`, `PIC`, `EQN`, `TROFF`,
     `DPOST` and `PS2PDF`, defaulting to the bare name; each is
     checked for first (status 47 if missing), and a failure is
     status 43 with its messages. `--pdf-engine-opt` goes to troff.
     `-V papersize` was to be dpost's `-p`, but that is the
     orientation: the template's `.mediasize $papersize$` sets the
     page for troff, dpost and ps2pdf (A4 checked as 595x842).
     A size ending in `l` (`a4l`, but not `legal`) is landscape, as
     pandoc's groff takes it (the user's #1b): PdMs passes the size's
     name and `landscape`, and the template sets the page again with
     its width and height swapped. dpost's `-pl` is not used: it turns
     the PostScript, but troff still lays the page out upright, and
     the text runs off its foot. Options for dpost go in `DPOST`
     (`DPOST='dpost -x'`), as each command's do.
129. **Warnings about images** (2026-12-17, the user's #2a). A warning
     that an image could not be converted names it as the document
     does, not its copy in the temporary directory or `DIR`. For Lout
     text output podoc warns of a local image not found from the
     current directory, where polout would look for it, and leaves its
     path as it is. One beside the output file is not warned of, as
     polout run there finds it, unless it needed converting. For `ms`,
     `context` and HTML text podoc says nothing, as pandoc 3.14 says
     nothing: it warns only where it reads the image (PDF, docx,
     `--extract-media`).
130. **ConTeXt: divisions and figures' places** (2026-12-17, the
     user's #2a and #3b). `--top-level-division` works for ConTeXt as
     in pandoc 3.14: `section`, `chapter` and `part` shift the levels
     to `\startsection`, `\startchapter` and `\startpart` (`title` and
     `subject` for unlisted headings), and the placelist of `--toc`
     loses a level for `chapter` and `part`; by default each heading is
     a `\startsectionlevel`. The setting `context-figure-location`, a
     variable or metadata (a variable first, decision 52), podoc's own,
     takes ConTeXt's names, `top`, `bottom`, `page`, `here` or `force`,
     and writes it on each figure as `location={top,nonumber}`: on the
     figure, so that it reaches the user's own templates, each with its
     own `\setupfloat`. Figures stay unnumbered, as the default
     template has them; numbering would be a setting of its own
     ("Later"). Another value is warned about and ignored. Without the
     setting the output is pandoc's.
131. **SVG sizes in points with any poppler** (2026-12-17, the user's
     #1a). `pdftocairo -svg` from poppler 26 writes the svg element's
     `width` and `height` in points (`612pt`); poppler 25 (Debian 13)
     writes them with no unit, which browsers take as px, so the image
     shows a quarter smaller. After `pdftocairo -svg`, `PdPic` and
     `PdEq` give a width or height with no unit the unit `pt`
     (`PdDiagram.SvgPoints`), so the image has the same size with
     either. An SVG already in `pic-images` or `eq-images`, kept
     because its text has not changed (decision 75), is not rewritten.
132. **poroff's PDF through dpdf** (2026-12-18, the user's #1b, for
     poroff's #10a). poroff's `dpdf` reads troff's output and writes
     the PDF itself, with the URW fonts embedded, so `--pdf-engine=
     poroff` runs `tbl`, `pic`, `eqn`, `troff` and `dpdf` (`DPDF`,
     by default `dpdf`) in place of `dpost` and `ps2pdf`. The setting
     `poroff-pdf`, a variable or metadata (a variable first, decision
     52), podoc's own, chooses: `dpdf`, the default, or `ps2pdf`, the
     pipeline of decision 128, which is kept. Another value is warned
     about, and dpdf used. There is no automatic fallback: a missing
     `dpdf` is status 47, as any missing command is.
133. **Images for dpdf** (2026-12-18, the user's #2b). dpdf draws PDF,
     EPS, PostScript, JPEG, PNG and SVG pictures itself (`gs` for
     PostScript, `rsvg-convert` for SVG), so through dpdf those go to
     `.BP` as they are, and only others are converted, to PDF, as
     "Images in ms" (decision 23) converts them; an image at a URL is
     `[IMAGE: ...]`, as dpdf cannot fetch it. `.BP`'s frame is the
     image's size (`PdImages.PictureSize`): a PDF's first page
     (`pdfinfo`), a PNG's or JPEG's pixels at its own resolution or 96
     dots per inch, as img2pdf takes them, and an SVG's `width` and
     `height` (px, no unit, at 96 per inch) or `viewBox`. Through
     ps2pdf, images are EPS, as decision 127 has them. The same
     applies to `-t ms --pdf-engine=poroff`.
134. **poroff's commands by their `po` names** (2026-12-22, the
     user's, with poroff's Phase 17.13). poroff's `make install` now
     names its commands `potroff`, `potbl` and so on, so that they do
     not contend with groff's and heirloom's. podoc looks for each of
     them on the `PATH` with `po` first, then by its bare name, as an
     install without the prefix, or poroff's build tree, has it;
     `TBL`, `TROFF` and the rest still win over both, and `ps2pdf`,
     Ghostscript's, keeps its name. With neither there, the message
     names the `po` one.
135. **Bookmarks, links and the contents first, through poroff**
     (2026-12-22, the user's #1a #2b #3b #4a; replaces what decisions
     125 and 126 say of `.pdfhref`). podoc's ms for poroff has
     `.pdfhref` and `.pdfinfo` as groff's has, read by poroff's
     `-mpdf` (its Phase 17.15), and troff runs with `-mg -mpdf -ms`.
     With `--toc` the title has a page of its own, unnumbered, the
     contents follow it, numbered in roman, and the body starts at 1;
     with no title the contents come first. dpdf moves the pages
     (`.pdfswitchtopage`), so through `ps2pdf` the contents stay last.
     A bookmark, a title and an author are plain text, a backslash
     doubled for each time troff reads it (`PdfText`). A link in a
     heading is its text alone in the contents, whose entry is a link
     already: heirloom troff has no link inside another, and the inner
     one put every later link wrong. groff's output is unchanged.
136. **`toc: true` in the metadata, for poroff, is `--toc`**
     (2026-12-22, the user's #1a). The template makes the contents'
     page when `toc` is set, by the metadata or `-V toc` as well, but
     pandoc writes the entries only for `--toc`, so the page was
     empty. For poroff the entries are written whenever the template
     would make the page (`PdTemplate.Holds`); groff's ms stays as
     pandoc's. `toc: false` alone makes neither.
137. **poroff is the engine for ms when none is named** (2026-12-22,
     the user's). `-t ms -o x.pdf` runs poroff, where pandoc runs
     groff; `--pdf-engine=groff` asks for groff. If poroff's commands
     are missing podoc stops with status 47, naming `potbl`; it does
     not fall back on groff, whose PDF differs.
138. **ms as text, and PDF with nothing named, are poroff's too**
     (2026-12-22, the user's #1b #2b). `-t ms` or `-o x.ms` with no
     `--pdf-engine` writes ms for poroff, its template and pictures as
     decisions 126, 133 and 135 have them, where pandoc writes it for
     groff; `--pdf-engine=groff` gives pandoc's. `-o x.pdf` alone uses
     ms and poroff, where pandoc uses LaTeX. `-V pdf-engine=...` counts
     as naming one for the text. The ms cases, checked against
     pandoc's, now run with `--pdf-engine=groff`, so they have its
     `.pdfhref` lines; `tools/compare` gives both the option. Its
     only new differences are the `.br` podoc writes after each
     heading.

139. **mm, for poroff and groff** (2026-12-22, the user's #1a #2a #3a
     #4a #5b, from `docs/research/mm-writer.md`). `-t mm`, or `-o x.mm`,
     writes the memorandum macros, which pandoc does not. One writer
     and one template serve both engines, by the names both have. The
     title is set by hand, not as a memorandum (#1a). Captions are
     mm's, numbered, with lists of figures and tables after the
     contents (#2a). poroff's `-mm` is mended where its contents
     printed `\f3` (#3a, its Phase 17.16). It comes before the releases
     (#5b). poroff is the engine unless groff is named, as for ms.
140. **The page in mm, and in ms for poroff** (2026-12-22, the user's
     #1a #2a). `papersize` takes a name, `statement` among them, or any
     width and height, and mom's names for the margins (`margin-left`
     and so on) work in both, the same through poroff and groff. The
     line is what the margins leave: mm's ran to 0.125 inches from the
     edge of statement paper, and ms's off the edge of it and of A5.
     Default side margins shrink with the page below 7 inches. ms keeps
     pandoc's 5.5-inch line on letter and legal, so those documents do
     not change. ms for groff stays as pandoc's.
141. **Nothing tracked names a person's machine** (2026-12-22, the
     user's choice, as for poroff before its first release). The tracked
     files, this plan and AGENTS.md included, have no local paths or
     host names: each machine is called by its system. What is
     particular is in `AGENTS.local.md`, untracked. The documents `make
     compare` reads besides the cases are listed in
     `test/compare.local.txt`, untracked, in place of
     `test/compare.txt`; `tools/bench`, `tools/sizes` and
     `tools/orgcorpus` take their directories from the environment or
     their arguments, with no defaults. Commits before this one still
     have the names.

142. **Cross-references with number, title and page, `-F podoc-xref`**
     (2027-01-01, the user's #1b #2b #3b #4a #5a). podoc's own; pandoc
     has nothing like it, so nothing happens without the option (#5a).
     A span of class `xref`, or the rST role `xref`, becomes one link
     such as: section 2.8, “Name”, on p. 23. The wording is a default
     which the metadata map `xref-styles` can change or add to, each
     entry defining a class and role `xref-<entry>` (#1b). A target is
     an identifier or, failing that, a heading's exact text (#2b).
     ConTeXt comes first, then HTML with number and title but no page;
     ms, mom, mm and Lout get an ordinary link until a later phase
     (#3b). A missing target is a warning and `??` (#4a).

143. **Cross-references in Lout too** (2027-01-01, the user's #1b #2a).
     `-F podoc-xref` gives Lout output the number, title and page, as
     for ConTeXt, through Lout's own `@NumberOf` and `@PageOf`. Each
     word of a reference is a link of its own, since Lout does not
     break a `@CrossLink` across lines (#1b). polout gets no symbol for
     documents written in Lout by hand (#2a).

144. **Every link in Lout output is a link for each word** (the user,
     2027-01-01, "#1b #2a", at Phase 41.1): Lout does not break a line in
     a link, so a long one ran into the margin. Done as Phase 41.1a,
     before 41.2.

145. **mermaid diagrams as SVG for poroff** (2027-01-01, the user's
     #1a). pomermaid's pic uses groff's extensions (`outlined`,
     `shaded`, `thickness`, `\m[...]`), which poroff's pic does not
     read. For ms and mm when the engine is poroff, each diagram is an
     SVG in `mermaid-images`, as for HTML (decision 49), in the
     document's font and size (decision 51), its width and height in
     points (as decision 131), so that it is as large as through groff.
     Its labels are outlines (`--svg-text outline`): `rsvg-convert`, which
     makes the PDF or EPS of it, does not place text as `mutool` writes
     it, and the columns of an entity's attributes ran together. Lout's are
     outlines too, for the same reason.
     It works with `dpdf` and with `ps2pdf`. The cost: pomermaid draws an
     SVG with groff, so poroff alone is not enough. Not done: a pic for
     poroff in pomermaid, or groff's extensions in poroff's pic; either
     would do without groff. HTML's SVGs keep their sizes with no unit.

The user also accepted the other recommendations of §8.4 and §15:
native filters, a pure-Oberon core where there is a choice, and the
JSON AST compared byte for byte.

## Design

- **Pure Oberon where there is a choice.** The core has no C, so it
  builds wherever poc does. Optional C (libfyaml through polibfyaml)
  stays behind a build option.
- **Pipeline:** read (markdown and YAML) → AST → includes → filters →
  writer → template → (PDF engine). Each stage is a module, and the
  AST is the only thing they share.
- **The AST mirrors pandoc's** (pandoc-types 1.23): the same block and
  inline constructors, `Attr` as identifier, classes and key-value
  pairs, and `Meta` as a map of `MetaValue`s. Mirroring it is what
  makes the JSON oracle possible and the filters easy to port.
- **Text is held in Ropes** (§12.1) in the
  AST: every string field is a `Ropes.Rope`, NIL being the empty
  string. The reader works on the input as one flat `ARRAY OF CHAR`,
  for speed, and makes Ropes only for the text it keeps. **Writers
  write straight to `PdIO`'s buffered output**, and build a Rope only
  where output must be held and spliced (a template's body, a table
  of contents); a Rope is written leaf by leaf (`PdIO.WriteRope`,
  through `Ropes.IterateChunks`), never flattened. Measured in Phase
  2.1 (2026-11-20), on 774 KB of input (the Lost-Worlds and
  Galactic-Bounty-Hunters sources, twice over; 122,960 Str nodes):
  making the nodes took 22 ms (`-O2`) and 19 ms (`-OC`); writing
  JSON-like output of 4.7 MB built as one Rope by `Cat` (depth 40)
  took 89 and 85 ms, and written directly through `PdIO`, 10 and 12
  ms; the whole run 0.12 s and about 75 MB. Both are fast enough;
  writing directly is about 8 times faster and uses less memory.
- **Writers build `PdLayout` Docs** (2026-11-20), doclayout's `Doc`
  ported to Oberon: templates interpolate Docs, indent them and wrap
  them, which flat output cannot do. A writer builds a Doc for the
  body and each metadata value, `PdTemplate` renders the template
  around them, and `PdLayout.Render` makes the Rope that `PdIO`
  writes. Writing straight to `PdIO` stays the way for output with no
  template (`-t json`).
- **Modules** (names prefixed `Pd` to stay clear of the runtime's
  global module namespace):
  - `PdIO`: reading input whole, buffered output, messages and exit.
  - `PdSource`: the inputs prepared and joined as pandoc does.
  - `PdAst`: the AST, constructors, a generic walk.
  - `PdJson`: the JSON writer.
  - `PdYaml`: the YAML subset.
  - `PdMdBlocks`, `PdMdInlines`, `PdMarkdown`: the reader.
  - `PdIdent`: automatic identifiers.
  - `PdLayout`: doclayout's `Doc`, rendered at a width.
  - `PdTemplate`: the doctemplates language.
  - `PdTemplateContext`: a template's context, the variables, and finding
    templates; `PdDefaults`, written by `tools/mktemplates`, holds
    the built-in templates.
  - `PdHtml`, `PdMs`, `PdConTeXt`, `PdMdWriter`: the writers, with
    shared helpers in `PdWrite`.
  - `PdInclude`: `!include`.
  - `PdFilters`: the native filters.
  - `PdPdf`, `PdRun`: temporary directories and running engines.
  - `PdOptions`: the pandoc-compatible command line.
  - `podoc`: the main module.
- **Errors** the user can cause (a missing file, a bad option, a
  syntax error) are reported as `podoc: ...`, with the file name and
  line where there is one, and end the program with pandoc's exit
  status for that error (`Text.Pandoc.Error`: 1 for input and output,
  6 for options, 22 for an unknown output format, and so on), so that
  a build sees what it would from pandoc. HALT, with a code in
  podoc's own range (below), is kept for what should never happen.

## Halt codes

podoc is an application, so its codes start at 100, as in the other
Oberon projects: the runtime uses 10..20 and the po* libraries 61..99.
The table is kept in AGENTS.md as codes are assigned.

## Testing

- `make test` builds and runs `test/<Name>Test.Mod` unit tests, which
  print `ok   - ` and `FAIL - ` lines, compared with
  `test/<Name>Test.expected`, and the case tests (`tools/runcases`):
  each `test/cases/<name>.md` is converted by podoc, with the extra
  arguments in `<name>.args` if there is one, and compared with the
  committed `<name>.json`, `<name>.html`, `<name>.ms`,
  `<name>.context`, `<name>.markdown` and `<name>.source` that exist
  beside it; standard error with `<name>.errors`, or nothing. Both
  run under `-O2` and `-OC`. `make test` does not need pandoc.
- The expected `.json` files are pandoc 3.10's, unchanged. The writers'
  expected files start as pandoc 3.10's `--wrap=none` output; where
  podoc's output differs but is equivalent (decision 3), the file is
  replaced by podoc's, after checking, and the difference is recorded
  in `docs/user/differences.md`.
- `make compare` (only where pandoc is installed) runs pandoc and
  podoc side by side over a list of inputs and shows the differences:
  the user's documents and the pandoc fixtures listed in
  `test/pandoc-cases.txt`. For PDFs it compares `pdftotext` output.
- `tools/mkcase` makes a case's expected files with pandoc.

## Phase 1: The repository and the skeleton [done]

### Phase 1.1: Repository files and the build [done]

- `README.md`, `LICENSE` (BSD 3-Clause, as the other Oberon projects),
  `.gitattributes`, `.gitignore`.
- `GNUmakefile`: `make` builds `podoc` under `-O2` and `-OC` in
  `build/O2` and `build/OC`; `make test`; `make clean`.
- Check that each dependency (ArgParser, pounicode, Ropes) is installed
  for both size models, and record in AGENTS.md how to install a
  missing one.

### Phase 1.2: A program that runs [done]

- `podoc` reads files named on the command line (or standard input),
  joins them as pandoc does, and writes them unchanged to `-o` or
  standard output (`-t source`). pandoc's joining
  (`App/Input.hs`, `Sources.hs`): each input has a UTF-8 BOM dropped
  and its CRs removed, its tabs expanded to `--tab-stop` (4) counted in
  characters, and a final new line ensured (none of this with
  `--preserve-tabs`), and then a new line appended.
- `--version` and `--help`.
- A first case test, to prove the harness.

## Phase 2: The AST and the JSON writer [done]

### Phase 2.1: `PdAst` [done]

- Types for every block and inline constructor of pandoc-types 1.23
  that §3.1 needs, plus the rest as stubs that the JSON writer can
  still print.
- `Attr`, `Meta`, `MetaValue`; lists of blocks and inlines.
- A walk with callbacks for blocks and inlines, in pandoc's order, to
  serve the filters.
- Settle the use of Ropes (Design): measure building and writing a
  document the size of the largest Lost-Worlds build; record the
  result here. Done: see Design, "Text is held in Ropes".

### Phase 2.2: `PdJson` writer [done]

- Write `-t json` exactly as pandoc does: compact, field order, the
  `pandoc-api-version`, string escapes (pandoc escapes only what JSON
  requires), and numbers.
- Unit test by building small ASTs by hand and comparing with
  pandoc's JSON for the same documents.
- `-t json` on podoc's command line comes with the reader, Phase 3.

## Phase 3: The markdown reader, blocks [done]

### Phase 3.1: Lines and the block structure [done]

- Read UTF-8 text into lines, tabs expanded to four columns as pandoc
  does, and keep line numbers for messages.
- Paragraphs, ATX headers, setext headers, horizontal rules, block
  quotes (with laziness), indented and fenced code blocks (with
  attributes and info strings), blank lines.

### Phase 3.2: Lists [done]

- Bullet and ordered lists, with pandoc's rules: the four-space rule
  for continuation, lazy continuation, tight and loose lists, list
  styles and delimiters (`1.`, `1)`, `(1)`, `#.`, `a.`, `i.`), starting
  numbers, nesting. Inside a list item or definition a new ordered list
  must start at 1, or its marker is text (`* a\n  (12) b` is two Plain
  blocks, not a nested list), as pandoc does.
- Cases for each rule, taken from pandoc's `testsuite.txt` and the
  user's `Includes/` stat blocks.

### Phase 3.3: Raw blocks, HTML blocks and line blocks [done]

- ```` ```{=format} ```` raw blocks.
- HTML blocks kept as `RawBlock "html"`.
- Line blocks (`| `).
- Brought forward from Phase 4.6, because the block structure needs
  them: fenced and HTML divs, definition lists, header attributes and
  identifiers (ASCII letters only so far), and task list items.
- Left for Phase 4: Unicode letters in identifiers and words, the full
  table of named entities (only `&amp;`, `&lt;`, `&gt;`, `&quot;`,
  `&apos;` and numeric references so far), entities in HTML attribute
  values, raw inline HTML and TeX (an HTML comment on a list item's
  continuation line is read as a block, not as pandoc's `RawInline`),
  emphasis, links, smart punctuation, implicit figures, tables, notes,
  reference keys, abbreviations, raw TeX blocks, the title block and
  YAML (Phase 5).

## Phase 4: The markdown reader, inlines [done]

### Phase 4.1: Text, escapes and code [done]

- `Str`, `Space`, `SoftBreak`, `LineBreak` (two spaces and backslash
  newline), backslash escapes, entities, inline code with attributes,
  raw inlines `` `x`{=ms} ``.

### Phase 4.2: Emphasis [done]

- `*` and `_` emphasis and strong emphasis, with pandoc's rules for
  intraword underscores and for nesting, and `~~` strikeout, `^`
  superscript and `~` subscript.

### Phase 4.3: Links and images [done]

- Inline links and images, reference links and images (definitions
  collected in a first pass over the whole document), autolinks,
  `{width=...}` attributes, implicit header references.
- An image alone in a paragraph becomes a `Figure`, as pandoc 3 does.

### Phase 4.4: Smart punctuation [done]

- Curly single and double quotes (`Quoted`), apostrophes, `--`, `---`,
  `...`, with pandoc's rules for contractions and for quotes next to
  punctuation. `test/command/smart.md` is the reference.

### Phase 4.5: Identifiers [done]

- pandoc's `auto_identifiers` with Unicode letters (using pounicode),
  duplicates numbered `-1`, `-2`, and explicit `{#id}` header
  attributes. Written in `PdMdInline`, not a module of its own.

### Phase 4.6: The rest of the extensions [done]

- Pipe tables, with alignment, captions and inline content in cells.
- Simple and multiline tables, brought forward from Later on
  2026-11-20: the acceptance needs them, for one multiline table in
  Galactic-Bounty-Hunters and for YAML front matter, which pandoc
  reads as a simple table when metadata blocks are off.
- Raw TeX inlines, in the general form of pandoc's LaTeX reader.
- Footnotes, inline and by reference.
- Fenced divs (`:::`) and bracketed spans (`[text]{.class}`), with
  attributes, nesting, and the setext and fenced-div interaction
  (`test/command/setext-fenced-div.md`).
- Definition lists.
- Header attributes (`{#id .class key=val}`).
- TeX math passed through as `Math` (no parsing of its content).
- Acceptance: every markdown file of Lost-Worlds and
  Galactic-Bounty-Hunters gives the same JSON as pandoc. The five
  files that start with YAML metadata are accepted on their blocks
  (the same as pandoc's with `-yaml_metadata_block`); their metadata
  is Phase 5's acceptance.

## Phase 5: YAML metadata [done]

### Phase 5.1: `PdYaml` [done]

- The subset of §9: block maps and sequences, flow collections of
  scalars, plain, quoted and block scalars, comments. Anything else is
  an error naming the construct and the line, and suggesting the
  libfyaml build once it exists.
- Unit tests against cases from `yaml-metadata-blocks.md` and the
  user's metadata.

### Phase 5.2: Metadata in the document [done]

- YAML blocks anywhere pandoc accepts them, merged in order.
- String values parsed as markdown (`MetaInlines` or `MetaBlocks`),
  booleans as `MetaBool`, as pandoc does.
- `-M key=value` (repeatable, building lists) and `--metadata-file`.

## Phase 6: Templates [done]

### Phase 6.1: `PdTemplate` [done]

- The language of §6: variables and fields, conditionals, loops with
  separators, comments, `$$`, partials, the pipes needed, and
  indentation of multi-line values.
- Unit tests from doctemplates' own test cases, where they fit.

### Phase 6.2: Template lookup and variables [done]

- The default templates bundled in `data/templates` (`default.html5`,
  `styles.html`, `default.ms`, `default.context`, `default.markdown`),
  copied from pandoc 3.10 under their BSD licence and built into the
  program.
- `--template=name`: the name as given, then with the format's
  extension, then in `~/.pandoc/templates`.
- `-V`, metadata as variables, and the writer's own variables
  (`body`, `toc`, `header-includes`, `include-before`,
  `include-after`, `pagetitle`, `lang`, ...).
- `-H`/`--include-in-header`, `-B`, `-A`.

The writer's own variables (`body`, `toc`, `pagetitle`, `lang`, ...)
are set by each writer, through `PdTemplateContext.DefField` and
`ResetField`, in Phases 7 to 10. Templates are looked for in pandoc's
user data directory (`$XDG_DATA_HOME/pandoc`, or `~/.pandoc` when only
that exists), which on the user's machine is `~/.pandoc`.

## Phase 7: The HTML writer [done]

### Phase 7.1: Blocks and inlines [done]

- Every element of §3.3, escaping, attributes, figures, tables with
  alignment, footnotes at the end.
- Raw `html` passed through; other raw formats dropped.

### Phase 7.2: Standalone HTML [done]

- `-s` with the default template and `--css`; `--toc` (and
  `--toc-depth`); `--number-sections`.
- Acceptance: the user's HTML targets are equivalent to pandoc's.

## Phase 8: The ms writer [done]

### Phase 8.1: Blocks and inlines [done]

- Every element of §3.3: escapes (`\&` before `.` and `'`, `\e`), the
  special characters, smart quotes and dashes, font changes, lists,
  block quotes, rules, line blocks, footnotes, images.
- Tables through `tbl`.

### Phase 8.2: Standalone ms [done]

- The default template and the user's `tkb.ms` and `statement.ms`.
- The title block, authors, abstract, date; `--toc` (`.TC`);
  `--number-sections` (`.NH`).
- Acceptance: the ms for the user's documents is equivalent to
  pandoc's.

## Phase 9: The ConTeXt writer [done]

### Phase 9.1: Blocks and inlines [done]

- Every element of §3.3: escapes, sections, lists, tables
  (`xtable`), block quotes, line blocks, images, footnotes, links.

### Phase 9.2: Standalone ConTeXt [done]

- The default template and the user's `tkb.context` and
  `statement.context`, with their variables.
- Acceptance: the ConTeXt for the user's documents is equivalent to
  pandoc's.

## Phase 10: The markdown writer [done]

pandoc's is 1,928 lines of Haskell (`Writers/Markdown.hs` and
`Writers/Markdown/`); podoc's should be 1,200 to 1,500 lines of
Oberon (decision 7).

### Phase 10.1: Blocks and inlines [done]

- `PdMdWriter`: every element the reader produces, written as pandoc
  markdown, unwrapped: headers (ATX), lists with pandoc's indentation,
  block quotes, code blocks (fenced when they have attributes), pipe
  tables, raw blocks and inlines, fenced divs and bracketed spans,
  footnotes (collected at the end), line blocks, definition lists,
  figures, links and images with attributes.
- Escaping: the characters that would otherwise start markdown
  syntax, in the places they would (a `#` or `1.` at the start of a
  line, `*`, `_`, `` ` ``, `[`, `<`, `\`, `|` in tables, `$`), as
  pandoc does; smart quotes and dashes written back as their ASCII
  forms.

### Phase 10.2: Standalone markdown and the round trip [done]

- `-s` writes the metadata as a YAML block (so `PdYaml` gains a
  writer), with the default markdown template.
- The round-trip test: for every case and every user document, the
  JSON of podoc's markdown, read again, equals the JSON of the
  original, both by podoc and by pandoc.
- Acceptance: the `-whole.md` targets of Lost-Worlds and
  Galactic-Bounty-Hunters (after Phase 12) read back to the same AST
  as pandoc's `-whole.md`.
- As done: pandoc's own round trip is not exact (consecutive lists,
  simple tables' alignments, raw HTML blocks, numbers in metadata:
  docs/user/differences.md), so the round-trip test is run on the
  cases that round-trip, listed in `test/roundtrip.txt`, among them
  `roundtrip`, made for it; elsewhere podoc's markdown must read back
  as pandoc's does. The `-whole.md` acceptance moves to Phase 12,
  which builds those targets.

## Phase 11: The command line [done]

### Phase 11.1: `PdOptions` [done]

- pandoc's options in pandoc's forms, both `--opt=val` and `--opt val`:
  `-s`, `-f`/`-r`, `-t`/`-w`, `-o`, `-V`, `-M`, `--metadata-file`,
  `--template`, `-H`, `-B`, `-A`, `--css`, `--toc`, `--toc-depth`,
  `--number-sections`, `--pdf-engine`, `--pdf-engine-opt`,
  `--lua-filter`, `-F`/`--filter`, `--wrap=none`, `--version`,
  `--help`.
- The output format inferred from `-o`'s extension when `-t` is
  absent, as pandoc does (`.html`, `.ms`, `.tex`/`.context`, `.md`,
  `.pdf`).
- Unknown options and unsupported formats are errors naming the
  option.
- Use ArgParser if it handles these forms; otherwise a small parser of
  podoc's own. Record which.

As done: ArgParser handles every form (`--opt=val`, `--opt val`,
`-ovalue`, `-o value`, clustered short options), so `PdOptions` uses
it. Its errors (an unknown option, a missing argument) exit with 2,
not pandoc's 6. Until Phase 14, PDF output ends podoc with status 43
once the writer and engine are chosen; until Phases 12 and 13, the
user's filters end it with status 83.

## Phase 12: Includes [done]

### Phase 12.1: `PdInclude` [done]

- `!include path` and `` !include`incrementSection=n` path ``, as §5:
  globs in sorted order, recursion, paths relative to the including
  file, metadata merged with the outer keys winning, header levels
  shifted, relative image paths rewritten, cycles detected.
- The other `pandoc-include` keys rejected with a message.
- Run when `-F pandoc-include` (or `--filter pandoc-include`) is given,
  so that output without it still matches pandoc's.
- Acceptance: the user's `-whole.md` targets (Phase 10.2).

As done: globs are Python's (`PdGlob`: `glob.glob` with
`recursive=True`, `fnmatch` sets, natsort's order), as pandoc-include
finds files. Reading directories needs `opendir`, so `PdGlob` has a
small POSIX C part, `PdGlob.c` (decision 1: C where it earns its
place); it needs no library. A cycle, which pandoc-include follows
forever, ends podoc with status 83, and `tools/compare` stops pandoc
after 10 seconds where `timeout` is installed. The include line is
rendered as pandoc-include sees it, `markdown_strict` with `\*` and
`\_` unescaped, for the escapes that matter to paths (`[` and `]`).
Headers shifted below level 1 are written as paragraphs in HTML, as
pandoc writes them.

## Phase 13: Native filters [done]

### Phase 13.1: The filter mechanism [done]

- `--lua-filter` and `-F` options become a list of passes, run in
  command-line order; a pass is chosen by the filter's base name.
  `pandoc-mermaid-selenium-filter` warns and does nothing
  (decision 4). Any other filter is an error naming it.

As done: `PdFilters` holds the passes, run by `podoc` in command-line
order. A filter is known by its base name and the option that gives
it, as pandoc would find it: `pandoc-include` with `-F`, the Lua
filters with `-L` (added as `--lua-filter`'s short form, as pandoc);
the other way round ends podoc with pandoc's message and status 83.
Lua's `FORMAT` is the writer's name as given (`html5`, and `ms` for
PDF made through ms), kept as `PdOptions.filterFormat`. A filter's
messages go through `PdIO.Note`, without "podoc: ".

### Phase 13.2: `subs` and `strip-comments` [done]

- The new substitutions format (decision 5): a metadata map,
  `substitutions`, usually kept in its own file and given with
  `--metadata-file=substitutions.yaml`:

  ```yaml
  substitutions:
    "|SCA|": Seltroti
    "|PKA|": Bayhang Avirang
  ```

  The keys are literal text; the values are taken as plain text
  (stringified). Being metadata, the table also works with pandoc, if
  `subs.lua` is changed to read `meta.substitutions` (a few lines,
  offered to the user, not done unasked). A script converts
  `substitutions.lua` once.
- Literal substitution in every `Str`.
- `strip-comments`, recursively.

As done: `tools/subs2yaml` converts `substitutions.lua`. With no
`substitutions` map, `subs` ends podoc with status 83 and a message
naming the map and `--metadata-file`. Keys are applied in key order
(metadata maps are kept sorted), each over every `Str`, left to right
without rescanning.

### Phase 13.3: `general` [done]

- The Div and Span rules of §4.3 for HTML, ms and ConTeXt, written as
  raw blocks and inlines, with the same warnings on standard error.
  For the markdown writer, Divs and Spans are left alone.

As done: for the markdown writer too, `general` does what general.lua
does there (pandoc runs it for every writer): `for-format` Divs
without `markdown` are dropped, and the Span messages are printed.
All its messages go to standard error, the Spans' first
(docs/user/differences.md).

### Phase 13.4: `toc-columns` and `combine-docs` [done]

- `toc-columns`: the raw ConTeXt block, placed as §2.1 says.
- `combine-docs`: the digest of §2.1, reading each file with the
  reader.
- Acceptance: the Lost-Worlds GNUmakefile's targets, run with
  `PANDOC=podoc`, produce intermediate HTML, ms and ConTeXt equivalent
  to pandoc's.

As done: `combine-docs` reads each file with `PdMarkdown`, takes its
title from its metadata, a lone first level-1 header (removed) or its
file name, shifts its headers so the highest is level 2, prefixes its
identifiers with the file's stem, and puts a ConTeXt `\page` between
files. `tools/compare` takes `FILTERDIR`, a directory of the user's Lua
filters, so that pandoc finds them.

## Phase 14: PDF output [done]

### Phase 14.1: `PdRun` [done]

- Make and remove a temporary directory under `TMPDIR`.
- Run a program with arguments, standard input from a file or buffer,
  standard output to a file; report its exit status. Through
  `Platform.System`, with every argument in POSIX single quotes: pounix
  is built for `-OC` only, and podoc must build under both models
  (2026-11-20). pounix stays a possible `-OC` refinement.

As done: `PdRun` builds a command as text for `/bin/sh`, each argument
in single quotes, and runs it with `Platform.System`; a signal gives
128 and its number, as the shell reports it. The temporary directory
is `podoc<pid>-<n>` under `TMPDIR` or `/tmp`, made with `mkdir -m 700`
and removed with `rm -rf`; images are copied with `cp`. Standard input
and output are redirections in the command, not buffers.

### Phase 14.2: The engines [done]

- `pdfroff`, `groff` and `context` with the arguments of §7, plus
  `--pdf-engine-opt` and `papersize`.
- For ConTeXt: images copied into the temporary directory, SVGs
  converted with `rsvg-convert` when it is present.
- Engine errors shown with the engine's log.
- Acceptance: every PDF target of Lost-Worlds and
  Galactic-Bounty-Hunters builds with `PANDOC=podoc`, and its
  `pdftotext` matches that of pandoc's PDF.

As done: `PdPdf` chooses the engine by the program's base name, as
pandoc does, and runs it with pandoc's arguments: pdfroff and groff
read the ms from standard input (`-U` when it has `.PDFPIC`), context
runs on `input.tex` in the temporary directory with `--batchmode`.
For every engine, an image that is not there is replaced by its
description with pandoc's warning; for context, images are copied into
the temporary directory as `img<n>` and SVGs converted with
`rsvg-convert`, and smart ligatures (`---`, `--`, `'`) are off, as
pandoc's TeX output for PDF. Errors and statuses are pandoc's: 43 with
the engine's output (context: its first `tex error` line), 47 for an
engine not found, 4 for PDF to a terminal. The differences (images
found from the working directory only, URLs not fetched, `img<n>`
names, no `--verbose` log) are in docs/user/differences.md.

## Phase 15: The proof of concept, finished [done]

### Phase 15.1: Portability [done]

- Build and test on at least one BSD.
- Record what a minimal system needs: poc, the libraries, groff
  and/or ConTeXt.

As done: built and tested on the VMs FreeBSD 15.1, amd64 and
NetBSD 11.0, amd64, with poc 0.15.0, after installing
ArgParser, Ropes and pounicode there in `~/.local/lib/poc`. What a
minimal system needs is in docs/user/podoc.md: poc, those libraries,
GNU make and `/bin/sh` to build and run; for PDF, `mkdir`, `cp`, `rm`
and the engine. NetBSD's base groff, 1.19.2, has neither `-k` nor
`gropdf`, so ms PDF there needs a newer groff (1.23.0 works); podoc
reports the engine's failure as pandoc would (43; 47 for a missing
`pdfroff`).

### Phase 15.2: Installing and documenting [done]

- `make install` (`PREFIX`, as the other projects), and
  `docs/user/podoc.md`: the supported subset, the options, the
  substitutions format, and `docs/user/differences.md`.
- README and AGENTS.md updated.

As done: `make install` installs `build/$(MODEL)/podoc` (`-OC` by
default) and `tools/subs2yaml` in `BINDIR`, and README, LICENSE, the
user documentation and the templates' licence (`templates-LICENSE`,
which a binary distribution must carry) in `DOCDIR`; `PREFIX`
defaults to `~/.local`, and `DESTDIR` is honoured. `POCLIBDIR` no
longer follows `PREFIX`. `make uninstall` removes what it installed.

## Phase 16: Plain text and grid tables [done]

Planned 2026-11-20 at the user's request; no build of the user's
uses `-t plain` so far. pandoc's `plain` writer is its markdown writer
run with `envVariant = PlainText` (`Writers/Markdown.hs`, `writePlain`),
which changes about 25 places in `Writers/Markdown.hs` and
`Writers/Markdown/Inline.hs`, and with `plainExtensions`
(`Extensions.hs`): table captions, implicit figures, simple,
multiline and grid tables, LaTeX macros, fancy lists, startnum,
definition lists, example lists, intraword underscores, blank before
block quote and header, strikeout. So the work is a variant of
`PdMdWriter` and `PdMdInline`, not a new writer.

Grid tables and wrapping come in with it (decision 10); wrapping
applies to markdown too (decision 11); `gutenberg` is supported
(decision 12); grid tables are read (decision 13) and written by the
markdown writer where pandoc writes them (decision 14), as are pipe
tables (decision 15). The grid
table reader comes before the writer: podoc reads only markdown, so
without it no table with block cells, spans or a footer can reach a
writer to test it.

### Phase 16.1: The variant, unwrapped [done]

- `-t plain` in `PdOptions` and `podoc`; output extensions stay as
  pandoc's (`.txt` deduces markdown, not plain). `-s` uses pandoc
  3.10's `default.plain`, added to `data/templates` and `PdDefaults`
  by `tools/mktemplates`.
- `PdMdWriter` and `PdMdInline` gain a plain variant, following each
  `PlainText` branch:
  - no escaping of `Str`; smart quotes and dashes left as they are
    (no `smart` extension), so curly quotes stay curly;
  - emphasis, strong, underline and spans: their contents only;
    small caps: their contents in capitals; strikeout `~~...~~` (the
    `strikeout` extension); code: its text without backticks;
  - subscripts and superscripts (no `subscript` or `superscript`
    extension): in Unicode where every character has a form
    (`toSubscriptInline`, `toSuperscriptInline`), else `_(...)` and
    `^(...)`. The markdown writer has no such fallback yet, so this
    is new code, with Unicode's sub- and superscript tables. pandoc's
    subscript fallback for rendered text calls `toSuperscript`;
    follow it and note it;
  - math: TeX math through texmath's `texMathToInlines`, made plainer
    (`makeMathPlainer`: emphasis to spans). Check how far podoc's
    math goes now and settle the subset with the user's documents;
  - links: their text, or the URL for an autolink; images:
    `[alt]`; notes: `[n]` in the text and `[n] text` at the end (no
    `footnotes` extension);
  - headings: the text and a blank line at every level, no `#` and
    no attributes; divs, fenced or not: their contents, separated
    from what follows by an empty Plain where markdown uses a
    comment;
  - code blocks: indented four spaces, never fenced; block quotes:
    indented two spaces (`blank_before_blockquote`, no `>`); line
    blocks: the lines, without `| `, empty ones blank;
  - raw blocks and inlines: kept only for format `plain`, else
    dropped, with pandoc's warning;
  - the title block: title, authors and date, each on its line, a
    blank line after (`plainTitleBlock`), instead of YAML;
  - horizontal rules: dashes to `--columns` (72 by default).
- Tests: cases with `<name>.plain` expected files, `tools/runcases`
  and `tools/mkcase` taught the extension; pandoc 3.10's
  `test/writer.plain`, regenerated with `--wrap=none`, as a case;
  both models.
- Acceptance: `-t plain --wrap=none` equals pandoc's, byte for byte,
  on every case without tables that need grid tables, or each
  difference listed in docs/user/differences.md.

### Phase 16.2: Grid tables in the reader [done]

- `PdMarkdown` reads grid tables as pandoc 3.10 does: its
  `Parsing/GridTable.hs` (308 lines) over the `gridtables` package
  (`Text.GridTable`, 0.1.x; the source is in
  `~/.cabal/packages/hackage.haskell.org/gridtables`, unpacked into
  the session's scratch directory to read). That means the table's
  outline, `=` header separators, `:` alignment markers, a footer
  below a final `=` separator, row and column spans, cells parsed as
  blocks (lists, paragraphs, code), column widths from the dashes
  relative to `--columns`, a caption before or after, and indented
  tables (`test/command/grid-table-indented.md`).
- Character widths: cells and borders are measured in columns, East
  Asian wide characters as 2, as for multiline tables; the known
  `realLength` approximation (Later) applies here too.
- The `grid_tables` extension: on by default for `markdown`, and
  turned off by `-f markdown-grid_tables`.
- Tests: cases from pandoc's `test/markdown-reader-more.txt` grid
  tables and the `test/command/*.md` that use them, JSON byte for
  byte, both models. Acceptance: also the Minimal OpenD6 SRD
  translated from reST with grid tables kept (`-w markdown` without
  `-grid_tables`) gives pandoc's JSON byte for byte.

### Phase 16.3: Grid and pipe tables in the writers [done]

- pandoc's `gridTable` (`Writers/Shared.hs`, about 40 lines and the
  helpers it calls) on `PdLayout`: cells as block lists rendered to a
  width, column widths from the relative widths or the content, row
  and column spans, header and footer separators, alignments in the
  `:` markers.
- The choice of table follows pandoc's order (`Writers/Markdown.hs`):
  simple, then multiline, then grid (when there are spans or a
  footer, or `--columns` is at least 8 times the number of columns;
  72 until Phase 17 adds `--columns`). For `plain` nothing comes
  after grid. For `markdown`, grid and pipe tables where pandoc
  writes them (decisions 14 and 15), and HTML only where pandoc falls
  back to it; the entries in docs/user/differences.md change to
  match.
- pandoc's `pipeTable` (`Writers/Markdown/Table.hs`, about 55 lines):
  the header row (empty when the table has none), the `|---|`
  separator with `:` for alignment, cells on one line. Cells are
  padded to the widest in the column (at least 3) only when those
  widths together fit in `--columns`. The separator's dashes follow
  the relative widths when the table has them and is wider than
  `--columns` (markdown only), else the padded widths, else 4 per
  column. `|` in cells is escaped (`Writers/Markdown/Inline.hs`,
  with `pipe_tables`). The approximate pipe table pandoc writes for
  spans when raw HTML is off (`-t markdown-raw_html`) went to Later:
  podoc takes no writer extensions, so nothing reaches it.
- Tests: pandoc's `test/tables.plain` and `test/tables.markdown`
  (regenerated with `--wrap=none`), cases with block cells, spans and
  footers read by 16.2, both models; the markdown round trip on them.
  Acceptance as 16.1.

### Phase 16.4: `gutenberg` [done]

- `-t plain+gutenberg` (Project Gutenberg's conventions), as pandoc's
  `Ext_gutenberg` branches: emphasis between underscores; strong in
  capitals; level-1 headings in capitals, with three blank lines
  before and two after; level-2 headings with two blank lines before.
  Capitals by pandoc's `capitalize` (`T.toUpper` on each `Str`), so
  a Unicode upper-case mapping: use pounicode's if it has one, else
  add one generated from UnicodeData.txt as `tools/mk*` do.
- `+gutenberg` as pandoc 3.10 takes it: for `plain`; for `markdown`,
  accepted and without effect; for `html`, `ms` and others, exit 23
  (checked 2026-11-20).
- Tests: cases with each convention, under both models; acceptance as
  16.1.

## Phase 17: Wrapping [done]

pandoc wraps `plain` at 72 columns by default (`--wrap=auto`,
`--columns`). `PdLayout` already wraps at a width as doclayout does
(`PdLayoutTest`), and `PdMdWriter` writes spaces as `L.Space()`;
every writer passes 0 (no wrapping) to `L.Render` and `L.Write`.

### Phase 17.1: `--wrap=auto` and `--columns` for plain [done]

- `--columns` in `PdOptions` (pandoc: 72 by default; 6 for a bad
  value); `--wrap=auto` passes it to `L.Write` for `plain`.
- Check every `NoWrap`, `Prefixed`, `Hang` and `Nest` in the writer
  against pandoc's, since none has been exercised with a width:
  headings, list markers, definition lists, block quotes, notes,
  table cells (which render at their column's width already),
  links' text.
- Tests: the `plain` cases again without `--wrap=none`, and
  `test/writer.plain` and `test/tables.plain` as pandoc ships them;
  long words, URLs and East Asian text at the margin.
- Acceptance: byte for byte with pandoc's default `plain` output, or
  differences listed.

### Phase 17.2: Wrapping for markdown [done]

- The same for `-t markdown` (decision 11), whose expected files are
  now `--wrap=none`: they keep `--wrap=none` in their `.args`, and
  new cases check wrapped output; the round trip must hold with
  wrapping on, and the `-whole.md` targets must still read back to
  pandoc's AST.
- Done otherwise in one respect: a case's `.args` serve all its
  formats, so `--wrap=none` there would unwrap its `plain` output too.
  The `markdown` expected files were instead replaced by the wrapped
  output, each checked against pandoc's first, as in 17.1.

## Phase 18: Wrapping for ms and ConTeXt [done]

pandoc wraps `ms` and `context` at `--columns` (72) by default too.
`PdMs` and `PdConTeXt` already build `PdLayout` Docs with breaking
spaces, as pandoc's writers do, and write them with no wrapping
(width 0). Each sub-phase passes the width through, finds what
pandoc keeps from wrapping (`nowrap`, `afterBreak`, literal spaces),
and is checked as 17.2 was: every case, pandoc's test files, a file
of edge cases at several widths, with and without `-s` and with
`--wrap=preserve`, and the user's 54 documents at 40, 72 and 100
columns under `-O2` and `-OC`. The cases' expected files become the
wrapped output, each checked against pandoc first, and `make compare`
must show no new differences.

### Phase 18.1: ms [done]

- `PdMs` renders at `--columns` under `--wrap=auto`. A line a wrap
  starts with `.` or `'` must not become a request: pandoc's
  `afterBreak "\\&"` (`Ms.hs`), which `PdLayout.AfterBreak` provides.
- PDF output through `pdfroff` and `groff -Tpdf` still works, checked
  on a wrapped document.

### Phase 18.2: ConTeXt [done]

- `PdConTeXt` renders at `--columns` under `--wrap=auto`.
- PDF output through `context` still works, checked on a wrapped
  document.

### Phase 18.3: Emoji widths [done]

doclayout's `realLength` counts an emoji sequence as one wide
character: a variation selector U+FE0F or a skin tone modifier
U+1F3FB..1F3FF after an emoji that takes it adds no width, and a
zero-width joiner U+200D after an emoji, U+FE0F or a skin tone
cancels the width of the one before it (`updateMatchStateNarrow`,
`emojiMap`, from emojis 0.1.5's `baseEmojis`). `PdWidth` counted
each character alone, so a heading starting `🏛️` in
galactic_bounty_hunters_one_shot.md wrapped one word later than
pandoc's at 40 columns.

- `tools/mkwidth` also reads emojis' `emojis.inc` and generates
  doclayout's `emojiMap` (the characters an emoji starts with, and
  whether a variation selector or skin tone may follow) and a
  `PdWidth.State` (`Start`, `Add`, `Total`), doclayout's
  `MatchState`.
- `realLength` is the State wherever pandoc uses it: `PdLayout`'s
  string widths, the reader's pipe and simple table widths
  (`PdMdInline.RealLength`) and the width of a grid table's character
  grid (gridtables' `toCharGrid`). `charWidth`, one character
  alone, stays where pandoc uses it (gridtables' cells, `chop`,
  `splitAtWidth`).
- Checked against pandoc 3.10, a unit test (`PdWidthTest`) and a case
  (`emoji-widths`).

## Phase 19: The reStructuredText reader [done]

podoc reads rST as pandoc 3.10's `-f rst` does, all of
`Readers/RST.hs` (decisions 18, 20 and 21;
docs/research/rst-implementation.md). The output is the same AST the
markdown reader builds, so the writers, templates, built-in filters
and PDF output need no change.

The modules are:

- `PdRst`: blocks, directives and the passes after parsing;
- `PdRstInline`: inline markup, roles, references and substitutions;
- `PdRstTable`, if `PdRst` grows too big: simple, list and CSV
  tables.

They reuse `PdMdBase`'s text buffer and character classes,
`PdMdInline.RealLength` and `CharWidth`, and `PdGridTable.Trace`.
The estimate is about 4,500 lines.

Each sub-phase is checked against `pandoc -f rst -t json`, byte for
byte, with and without `-s`:

- **case tests:** `test/cases/<name>.rst`, with expected JSON and,
  where a construct reaches a writer in a new way, ms, ConTeXt, HTML
  and markdown. `tools/runcases` learns `.rst` inputs.
- **pandoc's fixtures:** the parts of `test/rst-reader.rst` and
  `test/tables.rst` the sub-phase covers, and the command tests that
  read rST (61 in `test/command/*.md`).
- **the user's corpus:**
  - the 526 rST files of the 50 pandoc builds, each read from its own
    directory so that includes resolve;
  - the standard rST of the docutils projects and the Nikola site
    (decision 21);
  - `make compare` gains these comparisons, where pandoc is
    installed.

All of this runs under `-O2` and `-OC`, as every phase does.

### Phase 19.1: Blocks [done]

- `-f rst` and `-r rst`, and `.rst` inputs when there is no `-f`
  (today these exit with status 21; differences.md changes).
- Sections:
  - over- and underlined titles;
  - levels in the order their adornments first appear;
  - `auto_identifiers`, the one extension pandoc enables for rST,
    and `-f rst-auto_identifiers`.
- Paragraphs, transitions (`HorizontalRule`) and comments.
- Literal blocks: `::` and its expanded and partly minimized forms,
  quoted literal blocks, and doctest blocks.
- Block quotes, with attributions.
- Lists:
  - bullet lists;
  - enumerated lists, in every numbering style and with `#`;
  - definition lists, with classifiers;
  - field lists;
  - option lists.
- Line blocks, keeping their leading spaces as U+00A0.
- `rst+lhs` (literate Haskell, `lhsCodeBlock`), as pandoc gives it.

### Phase 19.2: Inlines [done]

- Emphasis, strong and inline literals. pandoc's recognition rules
  for where inline markup starts and ends (`notAfterString`, ...) are
  followed, not docutils'.
- Escapes, with `\ ` as nothing.
- Interpreted text, with every standard role pandoc handles:
  - `emphasis`, `strong`, `literal`, `code`;
  - `sup`/`superscript`, `sub`/`subscript`, `mark`;
  - `math`, `title-reference`/`title`/`t`, `span`, `raw`;
  - `rfc-reference`, `pep-reference`.

  A role can come before or after the text. `default-role` is also
  in this sub-phase.
- `.. role::`, with a base role (`ss(emphasis)`) and the options
  `class`, `language` and `format`. An unknown role becomes `Code`
  with the class `interpreted-text`.
- Hyperlinks:
  - named, anonymous and embedded references;
  - standalone URIs and e-mail addresses (the class `uri`);
  - internal targets, inline targets and indirect targets.
- Footnotes (numbered, `#`, `#label` and `*`) and citations, with
  pandoc's ordering of notes and its `citations` Div.
- Substitutions: `replace`, `unicode`, `date` and image
  substitutions, inline and as a whole paragraph
  (`resolveBlockSubstitutions`).
- The passes after parsing, which resolve references and
  substitutions over the whole document, including those defined
  after their use. pandoc's messages for a missing or circular
  reference are given too.

### Phase 19.3: Directives [done]

- Every directive pandoc handles:
  - `raw`, `container`, `class`, `compound`, `line-block`;
  - `pull-quote`, `epigraph`, `highlights`, `rubric`;
  - `admonition` and the named admonitions, `sidebar`, `topic`;
  - `image` and `figure`, with their options (`:align:` as an
    `align-` class, `:scale:`, `:width:`, `:height:`, ...);
  - `code`/`code-block`/`sourcecode`, `highlight`, `math`, `aafig`;
  - `bibliography`, `replace`, `date`, `unicode`, `role`,
    `default-role`.
- `include`, relative to the including file:
  - the options `start-line`, `end-line`, `literal` and `code`
    (pandoc ignores `tab-width` and `encoding`);
  - read in the includer's state, sharing its roles, substitutions
    and targets;
  - guarded against recursion;
  - pandoc's errors and exit statuses for a missing file.
- An unknown directive becomes a `Div` with its name as a class and
  its options as attributes (pandoc's `SkippedContent`).

### Phase 19.4: Tables [done]

- Grid tables through `PdGridTable`, the same `gridTableWith` the
  markdown reader uses. The tracer reads from `PdMdBase`'s buffer;
  the rST reader shares that buffer, or the tracer takes its text as
  a parameter.
- Simple tables:
  - column boundaries from the `=` borders;
  - continuation lines;
  - column spans marked by `-` underlines;
  - several header rows.
- The `table` directive (caption, `:widths:`),
  `list-table` (`:header-rows:`, `:stub-columns:`, `:widths:`) and
  `csv-table` (inline, `:file:`, `:delim:`, `:quote:`, `:escape:`,
  `:header:`, `:header-rows:`).

### Phase 19.5: Standalone, reporting, the corpus [done]

- Under `-s`:
  - `titleTransform`: a lone top section, and a subtitle under it,
    become `title` and `subtitle`;
  - docinfo field lists become metadata (`author`, `authors`,
    `date`, ...).

  The reader takes `-s` from `PdOptions`, since the AST depends on
  it.
- Reporting what the reader drops (decision 22):
  - `--verbose` prints pandoc's `[INFO]` lines (`Skipped ...`,
    reference not found, ...);
  - a podoc option, proposed as `--unknown=warn|error`, reports every
    unknown directive and role and anything else pandoc skips, with
    file, line and column, as a warning or as an error with status
    64.

  Listed in docs/user/differences.md and documented in
  docs/user/podoc.md.
- The whole corpus:
  - all of the user's pandoc-built rST files match pandoc's JSON;
  - PDFs from a few rST builds (Mini-Six SRD, Red-Planet-Blue-Helmets
    2ER, an Alusia scenario) are compared with pandoc's, as in Phase
    15;
  - podoc builds and passes its tests on the BSDs.
- docs/user/podoc.md: the translation advice for rST is replaced by
  `-f rst`.

## Phase 20: The `%` title block [done]

pandoc markdown's `pandoc_title_block` extension, on by default:
up to three lines starting with `%` at the top of a document give
the title, the authors and the date (`pandocTitleBlock`,
`Readers/Markdown.hs`). The user's documents use YAML instead, but
pandoc's `test/testsuite.txt` starts with one. It was one of two
differences left between podoc's and pandoc's reading of the test
inputs; the other, the raw TeX block (`\begin{tabular}`), remains. This phase does not depend on Phase 19 and can be done
before it.

- **The lines** (`rawTitleBlockLine`):
  - `%`, spaces, then the rest of the line;
  - continuation lines, which start with a space and are not blank,
    joined to it;
  - the whole trimmed.
- **What each line gives:**
  - the first line is the title, read as inlines and trimmed;
  - the second gives the authors, split on `;` (and spaces after it)
    and on line ends, each one read as inlines and trimmed;
  - the third is the date.
- **Empty fields:** each line is optional in turn, and an empty one
  sets nothing. For example, `%` and then `% Only Author` give only
  an `author`.
- **What follows:** blank lines after the block are skipped. The
  block must be at the very start of the input.
- **Metadata:** the result is `title`, `author` (a `MetaList`) and
  `date`. A YAML metadata block in the same document wins over the
  title block for the same key (pandoc 3.10, checked 2026-11-20:
  `% Block Title` and YAML `title: YAML Title` give `YAML Title`).
- **The extension:** `-f markdown-pandoc_title_block` turns it off,
  and the `%` lines are read as a paragraph. Today any reader
  extension but `grid_tables` exits with status 23.
- **Tests:**
  - case tests with expected JSON from pandoc for:
    - all three lines;
    - empty lines;
    - several authors;
    - continuation lines;
    - inline markup in the lines;
    - a title block with a YAML block;
    - the extension off;
    - `-s` and the `ms`, ConTeXt, HTML and markdown writers through
      the templates' `title`, `author` and `date`;
  - `testsuite.txt`'s metadata reading as pandoc reads it (its raw
    TeX block still differs), and `make compare` no worse.
- **Not part of this phase:** writing a `%` title block. pandoc's
  markdown writer does that only under
  `-t markdown-yaml_metadata_block`, a writer extension, already in
  "Later".

## Phase 21: Images in ms output [done]

Decision 23. Today podoc writes what pandoc writes: `.PDFPIC` for
`.pdf`, `.PSPIC` for `.ps` and `.eps`, and for any other image, in a
figure `\" .IMAGE "src" size`, inline `[IMAGE: alt] \" "src" size`
(`Writers/Ms.hs`, checked identical 2026-11-20). `PdPdf.Fetch` copies
images into the temporary directory but converts SVG only for
ConTeXt.

- **Which images:** local files, in a figure or inline, whose
  extension is one to convert: `.svg`, `.png`, `.jpg` and the like,
  ignoring case (`MAP.PNG` is converted). `.pdf`, `.ps` and `.eps`
  are matched exactly, as pandoc does: `fig.PDF` keeps pandoc's
  comment. URLs and `data:` URIs
  keep pandoc's output.
- **Conversion:**
  - SVG with `rsvg-convert -f pdf`, as ConTeXt PDFs do already
    (`PdPdf.ConvertSvg`); `-f pdf1.4` for groff (done so, 2026-11-21);
  - bitmaps (PNG, JPEG, GIF, TIFF and the like) with the first
    converter found, in this order: `img2pdf`, `magick` (or
    ImageMagick 6's `convert`), then `gm convert` (done without `gm`,
    2026-11-21: see decision 23);
  - 96 dpi, pandoc's default `--dpi`, given to the converter for an
    image with no resolution of its own (img2pdf assumes 96, magick
    and gm 72);
  - when no converter is found or a conversion fails, a warning, and
    the image keeps pandoc's output.
- **The ms written:** `.PDFPIC "path.pdf"` with the image's size
  attributes, in place of the comment, in a figure and inline (the
  `[IMAGE: alt]` text goes). `-U` is passed to groff, as it is now
  when the source has `.PDFPIC`. With no width, groff (checked
  2026-11-20, `groff -Tpdf`) scales an image wider than the line
  down to the line's width and prints a narrower one at its PDF
  page size; check `pdfroff` too.
- **Names:** the image's name with `.pdf` (`map.png` gives
  `map.pdf`); a number added when two images would get the same
  name (`map.png` and `map.jpg`, or two `logo.png` from different
  directories).
- **PDF output** (`--pdf-engine=pdfroff` or `groff`): the converted
  files go in podoc's temporary directory, beside the copies it
  makes now, and are removed with it.
- **`--extract-media=DIR`**, a new option, pandoc's: local images
  are copied into `DIR` and the output refers to the copies, as
  pandoc does (checked 2026-11-20 with `-t ms`: `"media/big.png"`);
  for ms, podoc also converts them there and writes `.PDFPIC`. Check
  what pandoc does with it for the other writers and match it.
- **`-t ms` without `--extract-media`:**
  - with `-o out.ms`, the converted images go in `out-media/` beside
    `out.ms`, and the paths written are relative to the output's
    directory: groff finds `.PDFPIC` files from the directory it
    runs in, not the `.ms` file's (checked 2026-11-20);
  - to standard output, the images keep pandoc's output, and podoc
    warns, suggesting `--extract-media`.
- **The converters compared** (2026-11-20, on Fedora; a JPEG photo, a
  PNG with transparency, a plain PNG):
  - `img2pdf` 0.6.3: embeds the JPEG unchanged (lossless); keeps the
    PNG's transparency as a soft mask; sizes the page from the
    image's resolution (96 dpi when it has none: 800 pixels give
    600 points). Python; bitmaps only.
  - `magick` 7.1.2: re-encodes the JPEG (a small loss); keeps the
    transparency; 72 dpi pages (800 pixels give 800 points). Reads
    nearly every format.
  - `gm` 1.3.45: re-encodes the JPEG; drops the transparency (no
    soft mask); 72 dpi pages.
  - Still to check: which of them the BSDs' packages provide.
- **Tests:** case tests for the ms written with each kind of image
  (they must not need the converters: the conversion is checked by
  a test that is skipped when the tool is missing); a PDF built with
  an SVG, a PNG and a JPEG, each image found in it (`pdfimages
  -list`).

## Phase 22: EPS images in PDF made with groff [done]

Decision 26. `PdImages.PostScript` tells `.eps` and `.ps` images;
`PdImages.Convert` converts them with `gs`; `PdPdf.Fetch` does so when
the engine is not `pdfroff` or `context`. The writer then sees a
`.pdf` and writes `.PDFPIC`, and `PdPdf.Roff` adds `-U`. Without `gs`
or when it fails, podoc warns and the image keeps `.PSPIC`. Tested by
`tools/runimages`' `pdf-eps`: a PDF made with groff from an EPS that
draws the text `EPSMARK`, found in it with `pdftotext`; skipped
without groff, gs and pdftotext.

## Phase 23: mom output and PDF through pdfmom [done]

Scheduled 2026-11-21 by decision 27, which settles the research's
questions (docs/research/pdfmom-backend.md §9). The acceptance
target is the 005-merchant scenario: `-t mom` with `--toc`, the
example statement template and `for-format mom` figures gives a PDF
close to its statement-sized ConTeXt one, with the contents first
and both figures.

pandoc has no mom writer, so there is no oracle. Expected files are
podoc's own, checked by hand and in groff. The checks are:

- groff accepts the output without warnings: `groff -mom -z -ww`;
- the PDF holds the text, the pages, the outline and the links;
- the PDF's text matches the ms PDF made from the same input.

Each subphase passes `make test` under `-O2` and `-OC`.

### Phase 23.1: Shared roff code [done]

- **Change:** move from `PdMs` into a new `PdRoff`:
  - escaping;
  - the font state (`\f[...]` with the font to return to);
  - the tbl table writer;
  - the line breaks that macros need;
  - wrapping at `--columns`.
- **Check:** ms output does not change, and every ms case test
  passes byte for byte.

### Phase 23.2: The mom writer, blocks and inlines [done]

`PdMom`, with `-t mom`, and `.mom` for `-o`. Without `-s` it writes
the body.

- **Blocks:**
  - `.HEADING n NAMED id`;
  - `.PP`;
  - `.LIST`/`.ITEM`/`.LIST OFF` for bullet and ordered lists, nested,
    with their numbering styles and start numbers;
  - definition lists, indented;
  - `.BLOCKQUOTE`;
  - code blocks and line blocks in no-fill;
  - rules;
  - `.FOOTNOTE` notes, or endnotes with
    `--reference-location=document` (decision 27);
  - raw `mom`, passed unchanged; other raw formats dropped;
  - `.PDF_TARGET` for ids on divs and spans.
- **Inlines:**
  - emphasis, strong and code through `PdRoff`'s font state;
  - strikeout, underline and small caps as for ms;
  - `\*[SUP]`;
  - quotes;
  - `.BR`.
- **Links:** `.PDF_LINK` to `#id` and `.PDF_WWW_LINK` otherwise, with
  trailing punctuation as `SUFFIX`.
- **To try in groff first:** the elements marked "to check" in the
  research's §5.2 (code blocks, line blocks, list start numbers).
- **Tests:** case tests `test/cases/<name>.mom`. Each expected file
  is also checked once with `groff -mom -t -z` (mom itself warns
  under `-ww`, so with groff's default warnings), after a
  `.PRINTSTYLE TYPESET` and `.START`.

### Phase 23.3: Tables and figures [done]

- **Tables:** tbl through `PdRoff`, with mom's `.TS` arguments
  (`CAPTION`; `H` for a header row).
- **Figures:** `.PDF_IMAGE -C file w h CAPTION "..." TARGET id`, the
  size from the image's `width` and `height`; a percentage width is
  of the line length (decision 27).
- **Filters:** `for-format mom`; `box` and `keep` for mom in the
  general filter (check mom 2.5_d's `.BOX` first).
- **Inline images:** as the ms writer writes them.
- **Tests:** case tests.

### Phase 23.4: The default template and its variables [done]

- **The template:** podoc's own, under podoc's licence (pandoc has
  none).
- **Title block:**
  - `title`, `subtitle`, `author` and `date`;
  - `abstract` as a block quote.
- **Contents:** `toc` writes `.AUTO_RELOCATE_TOC TOP` before
  `.START` and `.TOC` last, and `toc-title`. `--toc-depth` limits
  the levels.
- **Page and type:**
  - `papersize` → `.PAPER`;
  - the four margins;
  - `fontfamily`, `pointsize` and `lineheight`.
- **mom's own:** `columns`, `printstyle`, `doctype`, `linkcolor`
  and covers (decision 27).
- **Example:** a statement template like the user's `statement.ms`
  (`.PAGE 5.5i 8.5i`, its margins, `fontfamily`, the contents first),
  shipped with podoc and installed beside the docs. Like
  `statement.ms` it has `.special S Symbola`, for ♀, ♂ and other
  symbols the text fonts lack; groff finds Symbola through `-F`,
  given with `--pdf-engine-opt` (checked by hand on 2026-11-21 with
  the scenario: no missing glyphs).
- **The usual three:** `header-includes`, `include-before` and
  `include-after`.
- **Options:** `--number-sections` as `HEADING_STYLE n NUMBER`, and
  `--template` for the user's own mom templates.
- **Tests:** case tests with `-s`.

### Phase 23.5: PDF through pdfmom [done]

- **Engine:** `--pdf-engine=pdfmom`, by base name, the default for
  mom (`PdOptions.PdfWriterAndEngine`).
- **Command:** `PdPdf` runs `pdfmom -t -k -KUTF-8`, with `-e` when
  eqn is used, plus the `--pdf-engine-opt` options, on the source in
  the temporary directory. No `-dpaper`: `.PAPER` sets the size.
- **Images:** converted to PDF as for groff (decisions 23 and 26).
  When the document gives no size, it comes from `pdfinfo`; without
  `pdfinfo`, podoc warns and leaves the image out.
- **Exit statuses:** 47 for no `pdfmom`, 43 for a failure.
- **Tests:** a PDF test in `tools/runimages` or a new
  `tools/runmom`. It checks the text, the page count, the outline and
  an image in the PDF. It skips without `pdfmom` and `pdftotext`.
- **Acceptance:** the 005-merchant scenario, in a copy with
  `for-format mom` figures and a `raw:: mom` `.NEWPAGE`, under groff
  1.23.0 with the user's Optima and Symbola site-fonts (`-F`): the
  contents on the first pages, statement pages, both figures.
- **By hand:** under groff 1.23.0 and 1.25.0, the user's mom
  experiments' features (columns, links, numbered headings, the
  contents first) from a markdown and an rST input.

### Phase 23.6: Documentation and other systems [done]

- **Docs:**
  - docs/user/podoc.md: the writer, the engine, the template's
    variables, and how to write a mom template;
  - docs/user/differences.md: an output pandoc does not have;
  - AGENTS.md and the module list.
- **Other systems:** `make test` on the six BSD VMs; the PDF tests
  skip where groff has no pdfmom.

## Phase 24: Small syntax highlighting [done]

Scheduled 2026-11-22 at the user's request: the small highlighting
of docs/research/syntax-highlighting-small.md, with vgrind's lessons
(its §12; docs/research/vgrind.md; decisions 30 to 34), for ms, mom
and ConTeXt, and for HTML (decision 46). Code blocks,
and inline code (decision 38), with a known language class get their
reserved words in bold, in two styles:

- *mono*: the monospaced font, reserved words in bold monospace;
- *proportional*: the text font, reserved words in bold, comments in
  italic (decision 30), columns aligned as `--code-align` says
  (decisions 32 and 33).

It is podoc's own: pandoc has nothing like it. With the style `none`,
the default, the output stays byte for byte as it is now.

**Before coding:** the study's questions Q1 to Q11 (§11 and §12.7)
are all decided, as decisions 35 to 45 (2026-11-22).

Each subphase passes `make test` under `-O2` and `-OC`.

### Phase 24.1: `PdCode`, the scanner [done]

- **Change:** a new module `PdCode` scans a code rope into spans:
  plain, reserved word, comment. Language records (case, comments and
  their nesting, line comments, strings and their escapes) with hooks
  (study §5.8, §8). The Oberon family (original, Oberon-2, Oberon-07,
  Component Pascal; decision 41), Modula-2 and C first; built-in
  lists of reserved words only (decision 45), compiled in.
- **Check:** `PdCodeTest`, with vgrind.md §6.2's mistakes as cases:
  nested comments, braces in strings, C's `//`, Modula-2's case rule.
- **Done** 2026-11-22: `src/PdCode.Mod`, `test/PdCodeTest.Mod` (49
  cases). Spans are plain, reserved, comment and string; strings are a
  kind of their own for 24.4 (decision 44). The rules a language needs
  beyond the record are flags for now (C's `#` lines, its digit
  separators, backslash-newline in `//`); hook procedures wait for
  the languages that need them (24.6, 24.7). The lists, from the
  languages' reports: original Oberon 32 words (the 1990/1992
  report), Oberon-07 33 (the 2016 revision: `TRUE` and `FALSE`
  reserved, no `EXIT`, `LOOP`, `WITH`), Component Pascal 40 (the
  2006 report, March 2001 with updates to October 2006); Oberon-2 34,
  Modula-2 46 and C 59 as the study verified. Nothing calls `PdCode`
  yet: the writers come in 24.3.

### Phase 24.2: The ms code font [done]

- **Change:** code blocks in ms written with `\f[CR]`, not `\f[C]`,
  which groff 1.25 cannot open (study §4.1; Q6). A change of its own,
  and a difference from pandoc.
- **Check:** ms case tests updated; `pdffonts` shows Courier.
- **Done** 2026-11-22: `PdMs.CodeBlock` writes `\f[CR]`; the 11 ms
  case tests that had `\f[C]` updated; docs/user/differences.md says
  why. A code block's PDF (`podoc -s -t ms -o x.pdf`, groff 1.25.0)
  now has Courier beside Times-Roman, and groff no longer warns.

### Phase 24.3: The writers, both styles, unaligned [done]

- **Change:** the style option (Q1) and its metadata form; ms, mom
  and ConTeXt in *mono* and *proportional* (study §4, §12.4), with
  alignment `none`; mom's proportional block in roman (Q7) and `"`
  as `\[dq]`; ConTeXt's escaping and `-\kern0pt`.
- **Check:** case tests per writer and style; PDFs from groff and
  ConTeXt looked at; the style `none` leaves every existing case
  test unchanged.
- **Done** 2026-11-22: `--code-style` and the metadata's
  `code-style` (`PdOptions`, `PdShared.SetCodeStyle` and `CodeStyle`;
  a bad value in the metadata is a warning and ignored, on the
  command line an option error, 6). The roff writers share
  `PdRoff.Highlight` and `InlineCode`: ms mono in `\f[CB]`/`\f[CI]`
  inside `\f[CR]`, proportional in `\f[B]`/`\f[I]`; mom with
  `\*[BD]`/`\*[IT]`/`\*[PREV]`, proportional as `.QUOTE` with the
  quote font saved, set to `R` and restored. `"` was already `\(dq`
  in every roff writer. ConTeXt mono as `\starttyping[escape=yes]`
  and `\type[escape=yes]`, proportional as `\startlines[space=on]`
  with `{\bf{}WORD}` (the `{}` because `space=on` makes the space
  after `\bf` count) and `\kern0pt` between any two characters that
  make a TeX ligature (`--`, `''`, ``` `` ```, `,,`, `<<` ...).
  - **A template change, under `$if(code-highlight)$`:** the
    default monospaced family, Latin Modern Typewriter, has no bold
    or italic, so in a PDF `\bf` and `\it` did nothing in code.
    The writer sets `code-highlight` when any code is highlighted,
    and `default.context` then adds Latin Modern Mono's
    `lmmonolt10-bold`, `lmmono10-italic` and `lmmonolt10-boldoblique`
    to the family, unless `monofont` is set. Output without
    highlighting is unchanged. The bold is the light one the study
    (§4.3) found weak, but it is visible.
  - **Left for 24.4:** ConTeXt's proportional style turns `'` into
    ’ (the font's `textcontrol`); only a font defined with a feature
    set without it avoided that in the experiment, which is template
    work. A user's own template gets no bold monospace unless its
    `tt` family has one.
  - **Checked:** 15 case tests (`test/cases/highlight-*`): each
    writer in each style, the metadata's style, a class over the
    command line over the metadata, inline code and a heading, the
    ConTeXt template's font line, and the bad values. PDFs of a
    sample with Oberon, C, no language and `.plain` blocks made with
    `groff -Tpdf` (ms), `pdfmom` and `context`, in both styles, and
    looked at: bold words, italic comments, indentation, `.` at a
    line's start, `--` and `\` as written. `make test` passes under
    `-O2` and `-OC`; no existing case test changed.

### Phase 24.4: Alignment [done]

- **Change:** a new module `PdCodeAlign` (study §12.3): lines into
  indentation and segments, groups, positions for `fixed`, `elastic`
  and `hybrid`. `--code-align` and `code-align` (decision 33). The
  writers write column numbers; the templates set `PdCodeCol` and
  `PdCodeGap` from `code-column` and `code-gap` (decision 32), and
  ConTeXt's template gets `\PdLine`, `\PdSeg` and `\PdMeasure`, all
  inside `$if(...)$` so that unused templates do not change (§12.5).
- **Check:** `PdCodeAlignTest`; the two samples of vgrind.md §8 as
  case tests, rendered in all three formats and compared with the
  experiment's PDFs; decision 32's template lines verified.
- **Done** 2026-11-22: `PdCodeAlign` cuts a block into lines,
  segments (at a run of two or more spaces; a single space stays,
  trailing spaces go, a string is never cut) and pieces of one kind,
  with columns in code points, and finds the groups: a later segment
  joins the group of the segment at its column on the line before,
  and a blank line or a line without that column ends it. Every later
  segment is in a group, a single line's included, so that no
  position is ever measured from `\n[.k]` inside `\w`. Groups are
  numbered in the order of their column, then of their first line,
  which is the order the writers place them in. `--code-align` and
  `code-align` (`PdOptions`, `PdShared.SetCodeStyle`): hybrid by
  default, the command line over the metadata, a bad value an option
  error (6) or, in the metadata, a warning and ignored. `none` keeps
  24.3's unaligned output.
  - **roff** (`PdRoff.AlignedCode`, for ms and mom): indentation as
    `\h'|N*\n[PdCodeCol]u'`; `fixed` as
    `\h'(N*\n[PdCodeCol]u-\n[.k]u)>?\n[PdCodeGap]u'`; `elastic` and
    `hybrid` with a number register per group, `PdG<k>`, set before
    the block to the column (`hybrid`) or 0 (`elastic`) and widened by
    each member's `\w'<text before it>'u+\n[PdCodeGap]u`, then
    `\h'|\n[PdG<k>]u'`. Every number in `\h` and `.nr` needs its `u`:
    without it groff scales it as ems and the lines vanished off the
    page. mom's aligned blocks use `\*[BD]`, `\*[IT]` and `\*[ROM]`.
  - **ConTeXt:** `\PdLine`, `\PdSeg{<position>}{<text>}` and
    `\PdMeasure{PdG<k>}{<text>}` (positions with `\setvalue` and
    `\getvalue`), in `\startlines[style=\PdCodeR]`; bold and italic in
    `PdCodeB` and `PdCodeI`. The fonts are `Serif*pdcode`, a feature
    set with `textcontrol=no`, which keeps `'` straight (24.3's
    leftover, now fixed, also for `none`).
  - **A change from the plan:** the macros and fonts are not in
    `default.context` but written by the writer once per document,
    before the first proportional block, inside `\ifdefined\PdSeg`,
    with `\PdColumn` and `\PdGap` defaulted inside `\ifdefined`; and
    each roff block starts with `.if !r PdCodeCol .nr PdCodeCol 0.5m`
    and the same for `PdCodeGap`. So a fragment without `-s`, and a
    user's own template, still work. The templates only set the
    values, when given: `default.ms` and `default.mom`
    `$if(code-column)$.nr PdCodeCol $code-column$m$endif$` (and
    `code-gap`, `PdCodeGap`), `default.context`
    `\newdimen\PdColumn \PdColumn=$code-column$em` and
    `\def\PdGap{$code-gap$em}`, after `\setupbodyfont`. Output that
    sets neither is unchanged. In ms and mom the `m` is the point size
    where the line is read, near the template's top; groff's default
    there is 10 points.
  - **Checked:** `PdCodeAlignTest`, 23 cases (cutting, kinds, groups,
    names). 19 new case tests (`test/cases/align-*`): vgrind.md §8's
    two samples (Oberon, with comments at column 28; C, with
    `#define`s, a wide one, a `struct` and a `switch`) in ms, mom and
    ConTeXt in each alignment, the metadata's `code-align`, the
    command line over it, the template lines with `-s`, and both bad
    values. The samples' PDFs, from `groff -ms -Tpdf`, `pdfmom` and
    `context`, in all four alignments, were looked at: hybrid groups
    move together, fixed's least gap pushes only the wide `#define`,
    elastic aligns only within groups, none keeps the source spaces,
    and ConTeXt matches groff, with straight `'`. With
    `-V code-column=0.4 -V code-gap=2` the columns narrowed and the
    gaps widened in all three. `groff -ww` warns only of ms's
    `pdfsync`; ConTeXt's logs have no overfull box, error or undefined
    control sequence. The 24.3 proportional cases
    (`highlight-proportional`, `highlight-meta`) changed, as the
    default is now `hybrid`; the mono and `none` cases did not.

### Phase 24.5: HTML [done]

- **Change:** `PdHtml` writes code with a style as decision 46 says:
  `<b>` and `<i>` for mono; for proportional, the lines and segments
  from `PdCodeAlign` as positioned `<span>`s, `fixed` only.
  `data/templates/styles.html`, the CSS partial, gets both styles, with
  `code-column`, inside `$if(...)$`; `tools/mktemplates` re-run.
- **Check:** case tests in both styles, inline code among them; the
  case tests without a style unchanged; the vgrind samples viewed in
  a browser, and their text copied out matching the source.
- **Done** (2026-11-22):
  - **Mono:** reserved words in `<b>`, comments in `<i>`, in code
    blocks and inline code with a language; a comment across lines is
    closed at each line's end and reopened. Without a style the output
    is as before.
  - **Proportional:** the `<pre>` gets the class `pd-proportional`
    (on `<pre>`, not `<code>`, so `font-family: inherit` reaches the
    body font), and its `<code>` the class `pd-aligned` unless the
    alignment is `none`, which keeps the source's spaces in the body
    font. `elastic` and `hybrid` give the same output as `fixed`.
  - **A change from decision 46:** segments are not placed at `left:`
    their column, which overlapped the wide `#define` of vgrind.md
    §8's C sample. A line's indentation, and each segment that has a
    next one, are `inline-block`s of `min-width` (the next column
    minus this one) times `code-column`, and a segment has
    `padding-right` `code-gap` with `box-sizing: border-box`: its
    width is the larger of the two, decision 32's least gap, as in
    ms. After a push, the line's later segments are placed after it,
    not back at their columns; groff's fixed returns to the column
    when it can. The widths are `--pd-w` in each span's `style`.
  - **Copying:** the source's spaces stay in the text, in
    `<span class="pd-gap">` of `font-size: 0`, so a copy gives the
    code exactly. `PdCodeAlign` now records them: a segment's `gap`
    (spaces before it, the indentation for the first) and a line's
    `trail` (after its last segment, or all of a blank line's).
  - **CSS:** in `styles.html` inside `$if(code-proportional)$`, a
    variable the writer sets when a proportional block was written,
    with `code-column` (0.5 by default) and `code-gap` (1).
  - **Checked:** `PdCodeAlignTest`, 4 new cases (gaps, indentation,
    trailing spaces, blank lines). 8 new case tests, `.html` beside
    `highlight-mono`, `highlight-proportional`, `highlight-meta`,
    `align-fixed`, `align-elastic`, `align-hybrid`, `align-none` and
    `align-template` (`-s`, the CSS with `code-column` 0.4 and
    `code-gap` 2); the other HTML cases did not change. vgrind.md §8's
    samples, with `-s`, in fixed and none and with
    `-V code-column=0.4 -V code-gap=2`, were rendered with headless
    Chromium and looked at: body font, the comments aligned, the
    wide `#define` pushed and not overlapped, none's spaces kept. The
    text selected over each `<pre>` (`Selection.toString`, through
    `--dump-dom`) equals the source of both blocks, in fixed and none.

### Phase 24.6: Pascal, Ada, C++ [done]

- **Change:** Pascal with a list per mode, plain `pascal` as `fpc`
  (decision 39), Ada's tick, C++'s raw
  strings and digit separators (study §5.3 to §5.6).
- **Check:** `PdCodeTest` cases from each language's corner cases.
- **Done** (2026-11-22):
  - **Pascal:** the classes `pascal` and `fpc` (59 words), `objfpc`
    (67), `delphi` (65), `tp` (54), `macpas` (56) and `iso` (36),
    computed from `compiler/tokens.pas` (a word is reserved in a mode
    when its set meets the mode's switches, as fpc's `is_keyword`
    does) and checked with the installed fpc 3.2.3: in each mode it
    rejects every word of the mode's list as a variable name and
    accepts the other words of the six lists. Two corrections to the
    study's §5.4: the source of Free Pascal
    is trunk (3.3.1), not 3.2.3; and its grouping left out `xor`
    (every mode) and `initialization` and `finalization` (fpc, objfpc,
    delphi). fpc 3.2.3 accepts `inline` as a name in tp, though its
    table gives it to tp, so tp's list leaves it out.
  - **Pascal's rules:** case ignored; `{ }` and `(* *)`, nested in fpc
    and objfpc, each kind in itself (checked with fpc), not in the
    other modes; in iso `{` and `(*` close each other's comments, as
    ISO 7185 and fpc's trunk do (fpc 3.2.3 closes `(*` with `}` but
    not `{` with `*)`); `//` in every mode (checked); strings in `'`
    with `''`; `&begin` a name.
  - **Ada:** `ada`, 74 words (GNAT accepts only `parallel`, as the
    study found); case ignored; `--`; strings in `"` with `""`; `'`
    after a name, `)` or `all` is the tick, and the word after it an
    attribute, never bold (`A'Range`); otherwise `'x'` (UTF-8 too) is a
    character literal; `Character'('a')` gives both.
  - **C++:** `cpp`, 92 words (g++ `-std=c++23` rejects all 92 and
    accepts `final`, `override`, `import`, `module`); C's rules, with
    raw strings `R"d(...)d"` and the prefixes `LR`, `uR`, `UR`,
    `u8R`, kept whole across lines; C's digit separators.
  - **An addition, for C and C++:** after `#include`, `#include_next`
    or `#import`, a header name `<...>` is a string, so `<new>` is not
    bold. No case test changed.
  - **Checked:** `PdCodeTest`, 106 cases, 52 of them new (each mode's
    every word, and the others plain; comments, strings, directives
    and `&` in Pascal; Ada's tick, literals and attributes; C++'s raw
    strings and words; header names). A case test,
    `highlight-languages` (ms and HTML, mono), with objfpc, Ada and
    C++ blocks and inline C++.

### Phase 24.7: sh and bash [done]

- **Change:** command position, here-documents, `case` (study §5.7).
- **Check:** `PdCodeTest` cases, with vgrind.md §6.2's sh mistake.
- **Done** (2026-11-22):
  - **Lists:** `sh`, POSIX's 16 reserved words; `bash`, the 22 of
    bash's `compgen -k` (sh's and `[[ ]] coproc function select
    time`). dash is not installed, so sh's rules were checked with
    bash in its POSIX reading.
  - **Command position:** a word is reserved only where a command
    starts (after a newline, `;`, `&`, `|`, `&&`, `||`, `(`, `{`, a
    reserved word that takes a command, `!`), and only when it is
    literal (no quotes, escapes or expansions). After an assignment
    (`x=1 if`) or a redirection (`>f if`) a word is not reserved:
    checked with bash. vgrind's mistake, keywords bold as arguments
    (`echo if then`), is a test case.
  - **`case`:** the word, `in`, patterns up to `)`, with reserved
    words plain in them; `esac` ends the case only at a pattern's
    start, so `a|esac)` and `(esac)` are patterns (checked with
    bash); `;;`, and bash's `;&` and `;;&`; nested cases.
  - **`for` and `select`:** the name is plain, `in` reserved after it,
    also on the next line; `for a do`.
  - **Here-documents:** `<<` and `<<-`, the delimiter quoted or
    escaped (a quoted one a string), several on a line, the bodies
    plain up to their delimiter lines (`<<-` strips tabs), inside a
    command substitution too; an unclosed one runs to the end.
  - **Words:** comments from `#` at a word's start; strings in `'`,
    `"`, `$'...'` and `$"..."`, across lines, ending at the end of the
    text if unclosed; `$(...)` and backquotes scanned as commands,
    `$((...))`, `${...}`, arrays and bash's extglob skipped; function
    definitions `name ()` and bash's `function name`; bash's `[[ ]]`
    (its operators plain), `((...))`, `<(` and `>(`, `<<<`, `&>`
    and `|&`.
  - **Checked:** `PdCodeTest`, 149 cases, 43 of them new; podoc's
    own 10 sh scripts in `tools/`, as sh and as bash blocks, under
    `-O2` and `-OC` (the same output, read by eye); 3,000 random
    blocks of shell tokens, under both models, without a failure,
    and with the same output.

### Phase 24.8: Users' lists [done]

- **Change:** reserved-word lists in podoc's own format (decision
  31), from `--code-keywords=lang:file` and the metadata
  `code-keywords` (decision 47):
  adding, replacing with `#!replace` or `replace: true`, removing
  with `-word` (decision 40).
- **Check:** case tests with a list of each kind; a missing file
  gives pandoc's exit status.
- **Done** (2026-11-22):
  - **The names:** `--code-keywords=LANG:FILE`, repeatable, and the
    metadata field `code-keywords`, not `keywords`, which is pandoc's
    field for the document's keywords (decision 47).
  - **A file** (`PdKeywords`): words separated by blanks; `#` at a
    word's start runs to the line's end; a first line `#!replace`
    replaces the built-in words; `-word` takes a word out. The files
    are read before the input, so a missing one stops podoc with exit
    status 1, as pandoc 3.14 does for a missing `--abbreviations` or
    `--syntax-definition` file (checked), not 98 or 99 as the study
    guessed. A spec without `:`, or with a language podoc does not
    know, is an option error (6).
  - **The metadata:** `code-keywords: {LANG: words}`, the words a list
    or a text of words separated by spaces, with `-word` to take one
    out; `{replace: true, words: ...}` replaces. An unknown language
    there is a warning, and its list is ignored.
  - **The order:** the built-in words, then the metadata's lists, then
    the files, in the order given. `PdShared.SetCodeStyle` applies
    them, after `PdCode.Reset`, each time a writer starts.
  - **`PdCode`:** `AddWord`, `RemoveWord`, `Clear`, `Reset` and
    `HasWord`. A change holds for every name of a language (`pascal`
    and `fpc`, `oberon` and `oberon2`); words compare without case in
    the languages that ignore it; a word of 32 bytes or more is
    refused with a warning. In sh and bash a word taken out stops
    shaping the scan too: without `case`, `case x in` is a command.
  - **Checked:** `PdCodeTest`, 161 cases, 12 of them new; 5 case tests:
    `highlight-keywords` (HTML and ms: a file that adds, one that
    replaces, one that removes a word the metadata added; metadata
    lists, a replacing map, a text of words, an unknown language),
    and a missing file, an unknown language and a spec without `:`,
    each with its exit status. The user documentation is left for
    Phase 24.9.

### Phase 24.9: Documentation and other systems [done]

- **Docs:** docs/user/podoc.md (the options, the variables, the
  languages); docs/user/differences.md (the code font, the styles,
  `--code-align`, HTML's `fixed` only); AGENTS.md and its module list.
- **Other systems:** `make test` on the six BSD VMs.
- **Done** 2026-11-22: docs/user/podoc.md has the three options and a
  section "Code highlighting" (styles and their precedence, the
  languages, the alignments, `code-column` and `code-gap`, users'
  lists, each writer's fonts); docs/user/differences.md a section of
  the same name, the HTML, ms and ConTeXt entries changed, the
  options not taken (`--syntax-highlighting`, `--highlight-style`),
  the templates' additions, and `pdfmom` among the engines; AGENTS.md
  the status with `PdCode`, `PdCodeAlign` and `PdKeywords`. `-t`'s
  help now names `mom` and `plain`. `make test` passes on the six BSD hosts under `-O2` and `-OC`
  (352 case tests, 23 round trips, the unit tests; the image tests
  that need converters skipped, as none are installed there).

## Phase 25: mermaid diagrams through pomermaid [done]

Scheduled 2026-11-23 at the user's request (decisions 48 to 51):
podoc runs pomermaid on `mermaid` code blocks, in `PdMermaid`.

- **`PdMermaid.Draw`**, run in the filter's place in the filter
  order. pomermaid is looked for once (`command -v`). Each diagram
  is written to a temporary directory (`PdRun.MakeTempDir`, removed
  afterwards) and drawn with `pomermaid -t pic|mp|svg [--font F]
  [--size S] -o FILE`; pomermaid's messages are passed on as
  warnings.
- **`PdPdf`** passes `-p` to `groff`, `pdfroff` and `pdfmom` when the
  roff has a `.PS` line, so the pic is drawn.
- **`PdOptions`**: the two names are kept as filters, not ignored.
- **Tests:** `tools/runmermaid`, with a stand-in pomermaid
  (`test/mermaid/bin`), so `make test` needs neither pomermaid nor
  its converters: ms, mom, ConTeXt, HTML and markdown, the SVG made
  once, fonts from metadata and `-V` and bad ones, a bad diagram,
  pomermaid missing, no filter, and `--lua-filter pomermaid`.
  `test/mermaid-expected/<test>.out` holds each test's output,
  warnings, status and files.
- **Done** 2026-11-23; see the State.

## The Org mode reader: Phases 26 to 28

podoc reads Org as pandoc 3.14's `-f org` does, all of
`Readers/Org/` (decisions 55 to 59;
docs/research/org-mode-reader.md, read first). The output is the
same AST the other readers build, so the writers, templates, filters
and PDF output need no change. pandoc's reader is 3,798 lines of
Haskell in 3.14; the estimate is 7,000 to 9,000 lines of Oberon, the
largest addition yet, so the work is three phases: the blocks and
the headline tree (26), the inlines (27), and metadata, includes,
reporting and the corpus (28).

The modules are:

- `PdOrg`: lines, blocks, the headline tree and the passes after
  parsing;
- `PdOrgInline`: inline markup, links, notes, citations and macros;
- `PdOrgMeta`: the keywords, `#+OPTIONS` (pandoc's
  `ExportSettings`) and the metadata.

They reuse `PdMdBase`'s text buffer and character classes,
`PdMdInline`'s text building and `RawTeX`, `PdShared`, the
identifier rules, and `PdGridTable` for table.el tables
(`gridTableWith`).

Two things in pandoc's design shape the Oberon one:

- **Settings take effect where they are read.** `#+OPTIONS`,
  `#+TODO`, `#+MACRO` and `#+LINK` change the parser's state from
  that line on (`a_b`, then `#+OPTIONS: ^:nil`, then `c_d` gives a
  subscript and then plain text). The reader keeps them in its state
  as it goes, as pandoc does, and does not scan for them first.
- **Some things are resolved at the end** (pandoc's `F`, a value
  computed from the final state): footnote definitions, anchors and
  `CUSTOM_ID`s for internal links, and link abbreviations. As the
  markdown reader does for references, the reader leaves marked nodes
  and a pass over the AST fills them in once the document is read.

Each sub-phase is checked against `pandoc -f org -t json` (3.14),
byte for byte, with and without `-s`:

- **case tests:** `test/cases/<name>.org`, with expected JSON and,
  where a construct reaches a writer in a new way (TODO and tag
  spans, admonition `Div`s, verse blocks), ms, mom, ConTeXt, HTML and
  markdown. `tools/runcases` learns `.org` inputs, as it learned
  `.rst`. The expected JSON is 3.14's (decision 55).
- **pandoc's fixtures:** the cases of `test/Tests/Readers/Org/` the
  sub-phase covers, their Org input taken into case files and their
  expected JSON made by running pandoc 3.14; the 36 command tests
  that read Org; `test/org-select-tags.org`; and `test/tables.org` and
  `test/writer.org` read as input.
- **the user's corpus:** the 663 `.org` files in the user's directories, by a local script (`tools/orgcorpus`) that reads the
  list of files from its arguments and keeps nothing; not part of
  `make test` (decision 56).

All of this runs under `-O2` and `-OC`. Org text is indexed with
`LONGINT`; the largest of the user's files is 490 KB.

## Phase 26: Org blocks and the headline tree

### Phase 26.1: The skeleton, paragraphs and settings

- `-f org` and `-r org`, and `.org` inputs when there is no `-f`
  (`PdOptions` already deduces `org`; today it ends with status 21,
  and differences.md changes).
- Org's extensions, with `+` and `-`: `auto_identifiers`,
  `citations`, `special_strings` and `task_lists` on;
  `ascii_identifiers`, `gfm_auto_identifiers`, `smart`,
  `smart_quotes`, `fancy_lists` and `east_asian_line_breaks` off.
  `smart` turns on smart quotes and special strings, as in
  `optionsToParserState`.
- The parser's lines (pandoc's `Org/Parsing.hs`): the input with
  two final new lines (`ensureFinalNewlines 2`), meta lines
  (`#+KEY:`), and `BlockStarts`, what ends a paragraph.
- Paragraphs and `Plain`, blank lines, horizontal rules (five or more
  `-`), comment lines (`# `) and fixed-width lines (`: `, a code
  block with no class: pandoc 3.14 gives `("",[],[])`).
- `PdOrgMeta`'s settings record, with `#+OPTIONS` read into it from
  where it appears. Each setting's effect comes with its construct,
  in the sub-phase that reads it; an unknown option gives pandoc's
  warning.
- Text only, for now: inline markup is Phase 27. Until then the
  case tests hold plain words.

### Phase 26.2: Lists

- Bullet lists (`-`, `+`, and `*` when indented), ordered lists
  (`1.`, `1)`; with `fancy_lists`, `a.` and `A.` too), the counter
  cookie `[@5]`.
- Definition lists (`- term :: definition`), and pandoc's rule for a
  list that mixes them with plain items.
- Checkboxes `[ ]`, `[X]`, `[-]` with `task_lists`, as ☐ and ☒.
- Indentation: list items' continuation lines and nested blocks,
  `listContinuation`, the blank lines between and after items as
  pandoc counts them, and `compactify`.

### Phase 26.3: Blocks

- Block attributes: `#+NAME`, `#+CAPTION` (short and long),
  `#+ATTR_HTML` and the other `#+ATTR_`, `#+LABEL`; figures from an
  image link with them (`figure`).
- `#+BEGIN_` ... `#+END_` blocks, case-insensitively:
  - `src`: the language, header arguments (`:exports`, `:results`,
    `:tangle`, ...) as attributes, and the switches (`-n` and `+n`,
    with a start, as line numbers; `-l "format"`; `-i`; any other
    `-x` or `+x`, as pandoc keeps it); `#+RESULTS` blocks after them and
    `:exports` (`code`, `results`, `both`, `none`); comma escaping
    as 3.14 has it (runs of commas before `*` and `#+`);
  - `example`, `quote`, and `verse` (a line block, each line's
    leading spaces as U+00A0);
  - `export`, `html`, `latex`, `ascii` as raw blocks, `comment`
    dropped;
  - the admonitions `note`, `warning`, `tip`, `caution`,
    `important`, with their title `Div`;
  - `abstract` into the metadata;
  - any other name (`center` among them), a `Div` with that name as
    a class and its parameters as attributes.
- Dynamic blocks (`#+BEGIN: name params` ... `#+END:`), a `Div` with
  the name as class; drawers, `:NAME:` ... `:END:`, kept or dropped
  by `d:`.
- Raw export lines (`#+HTML:`, `#+LATEX:`, `#+TEXINFO:`, `#+BEAMER:`),
  other keywords as `RawBlock org`, `#+print_bibliography:`.
- LaTeX environments, `\begin{name}` ... `\end{name}` at the start of
  a line, as raw LaTeX (`latexFragment`), except the math
  environments pandoc reads inline (`inlineEnvironmentNames`), with
  `tex:` (decision 57).
- Footnote definitions, `[fn:name] text` at the start of a line
  (`noteBlock`), kept for the pass that resolves them (Phase 27.3).

### Phase 26.4: Tables

- Org tables: rows, `|-` rules, the header (rows before the first
  rule), cells' inlines, short rows padded (`normalizeTable`).
- Column property rows: alignment cookies `<l>`, `<c>`, `<r>` and
  widths `<10>`, and pandoc's widths from them; the row is not
  output.
- `#+TBLFM` and `#+TBLNAME` lines; `|:nil` drops tables; a table not
  allowed on a list item's first line.
- table.el tables (`+-`) through `PdGridTable`.
- Captions and names from the block attributes; 3.14's linear table
  row parsing (a 32,000-row table in about a second in pandoc).

### Phase 26.5: The headline tree

- Headlines (`*` to any depth) and their identifiers (unique, with
  `auto_identifiers`).
- TODO keywords, from `#+TODO`, `#+SEQ_TODO` and `#+TYP_TODO`
  (`|` separating the done states), as `Span`s with the classes
  `todo` or `done` and the keyword; `todo:nil`.
- Priorities `[#A]`; tags `:a:b:` as `tag` `Span`s with `SmallCaps`
  and U+00A0 between; `tags:nil`.
- Property drawers (`propertiesToAttr`): `:CUSTOM_ID:` or `:ID:` as
  the identifier, `:CLASS:` as classes, `:UNNUMBERED:` as the class
  `unnumbered`, the other properties as attributes; planning lines
  (`SCHEDULED`, `DEADLINE`, `CLOSED`) dropped, or kept with `p:t`.
- `COMMENT` headlines and their trees dropped; `ARCHIVE` trees by
  `arch:` (`nil`, `t`, `headline`).
- `#+SELECT_TAGS` and `#+EXCLUDE_TAGS` (`noexport`), as
  `org-select-tags.org` tests.
- `H:` (and `#+OPTIONS: H:n`): headlines below the level become
  list items, as `headlineToBlocks` does.
- **Phase 26 done when** every block case of pandoc's Org tests
  passes, with inline markup left to Phase 27 where a case needs it.

## Phase 27: Org inlines

### Phase 27.1: Text, emphasis and verbatim

- `Str`, `Space`, `SoftBreak`, and `\\` at the end of a line as
  `LineBreak`; `\n:t` for hard breaks.
- Emphasis: `*bold*`, `/italic/`, `_underline_`, `+strike+`,
  `=verbatim=` (`Code` with the class `verbatim`), `~code~`, with
  pandoc's pre- and post-characters, forbidden border characters and
  the limit of one new line inside (`emphasisAllowedNewlines`); `*:nil`.
- Subscripts and superscripts, `a_b`, `a^{bc}`, with `^:` (`t`,
  `nil`, `{}`; 3.14's `^:nil` turning off both forms).
- Special strings (`--`, `---`, `...`, `\-`) and smart quotes, with
  `-:` and `':`; the bare backslash 3.14 reads as text.

### Phase 27.2: Links, images and targets

- `[[target][description]]` and `[[target]]`, plain links (pandoc's
  URI schemes) and angle links `<https://...>`.
- Images: a link to an image file (3.14 counts `.pdf` as one), and an
  image as a link's description.
- `file:` links, with search options; internal links to a headline
  (`*Heading`), a `CUSTOM_ID` (`#id`), and a target; `<<target>>`
  anchors; resolved at the end against the document's anchors
  (`orgStateAnchorIds`).
- `#+LINK` abbreviations, applied at the end: `%s` replaced by the
  rest of the link, `%h` by the same URL-encoded, and with neither,
  the rest appended.

### Phase 27.3: Notes, citations, macros, snippets and inline code

- Footnote references `[fn:name]`, inline notes `[fn::text]` and
  `[fn:name:text]` (3.14 allowing `-` and `_` in names), resolved
  against the definitions of Phase 26.3; `f:nil`.
- Citations with `citations`: org-cite `[cite/style:pre @key suf;
  ...]` and the org-ref forms (`cite:key`, `[[cite:key]]`), as pandoc's
  `Cite`s. (`#+BIBLIOGRAPHY` and `#+NOCITE` are metadata lines in
  pandoc's `Meta.hs`, so they moved to 28.1 on 2026-11-26.)
- `#+MACRO` definitions and `{{{name(arg, ...)}}}`, `$1` to `$9`,
  nested to pandoc's depth of 15; an unknown macro stays text.
- Export snippets `@@format:text@@`.
- Inline source `src_lang[args]{code}`, with `:exports`, as pandoc
  gives it (3.14 has no `call_` inline).

### Phase 27.4: Math and LaTeX

- `$x$`, `$$x$$`, `\(x\)`, `\[x\]`, with Org's border rules for `$`
  (`mathPostChars`, `mathForbiddenBorderChars`).
- Org entities, as pandoc reads them (decision 57): `\name` or
  `\name{}` looked up first, in `PdEntities` with texmath's six
  exceptions, as a `Str` of its character; `e:nil` leaves the text
  `\name`; `tex:nil` and `tex:verbatim` do not change them.
- Other LaTeX commands as `RawInline latex`, ending as
  `PdMdInline.RawTeX` ends them (decision 57); `tex:nil` drops them,
  `tex:verbatim` makes them text. The difference, commands pandoc
  turns into inlines through texmath, goes into
  docs/user/differences.md.
- **Phase 27 done when** every inline case of pandoc's Org tests
  passes, except those decision 57 changes, each listed.

## Phase 28: Org metadata, includes, reporting and the corpus

### Phase 28.1: Metadata

- `#+TITLE`, `#+SUBTITLE`, `#+AUTHOR`, `#+EMAIL`, `#+DATE`,
  `#+DESCRIPTION`, `#+KEYWORDS`, `#+LANGUAGE` (as `lang`),
  `#+INSTITUTE`, `#+CREATOR`, with `author:`, `email:`, `creator:`
  and `date:`; `#+BIBLIOGRAPHY` (a list) and `#+NOCITE` (inlines),
  moved from 27.3.
- The export keywords: `#+LATEX_CLASS` (`documentclass`),
  `#+LATEX_CLASS_OPTIONS` (`classoption`), `#+LATEX_HEADER` and
  `_EXTRA` (`header-includes`, raw LaTeX), `#+HTML_HEAD` and
  `_EXTRA`; `toc:` and `num:` as pandoc keeps or ignores them.
- `-s` and the templates: the metadata reaches every writer's
  template as rST's and markdown's does; checked with `-s` for each
  writer.

### Phase 28.2: `#+INCLUDE`

- `#+INCLUDE: "file"`, relative to the including file, parsed in the
  includer's state; `example`, `export`, `export FORMAT` and `src
  LANG`; `:lines "a-b"`; `:minlevel`, shifting headlines and making
  those that fall below 1 paragraphs.
- Included files that include others, guarded against recursion;
  pandoc's warning and exit status for a file that is not there, as
  `PdRst`'s `include` does.

### Phase 28.3: Reporting

- pandoc's warnings, given as pandoc gives them, and `--verbose`
  (decision 58).
- `--unknown=warn|error` for Org, with file, line and column, for
  the cases decision 58 lists; `error` ends with status 64. Listed in
  docs/user/differences.md and documented in docs/user/podoc.md.

### Phase 28.4: The corpus, documentation and other systems

- `tools/orgcorpus`: all of the user's 663 files match pandoc 3.14's
  JSON, apart from decision 57's differences, each kind counted.
- The 36 command tests and pandoc's fixtures, all run; the remaining
  differences listed.
- Speed and memory against pandoc in `tools/bench` (an `org` set),
  the largest file under a `systemd-run` cap; results in
  docs/developer/performance.md.
- docs/user/podoc.md (`-f org`, the extensions, `--unknown`),
  differences.md, AGENTS.md and the research document's status.
- `make test` on the BSDs.

## Phase 29: pic diagrams through mppic

Scheduled 2026-11-28 at the user's request (decisions 62 to 66):
podoc draws `pic` code blocks, as Phase 25 draws mermaid blocks, in a
module of its own, `PdPic`, beside `PdMermaid`. mppic is a program
of its own (`../mppic`; its guide is
`docs/user/mppic.md` there, its manual page `mppic(1)`), found in
the PATH.

### Phase 29.1: The filter and troff

- **`PdOptions`**: `mppic` is kept as a filter, not ignored, as
  `pomermaid` is; given to `--lua-filter` it is a file.
- **`PdPic.Draw(d, to)`**, run from `podoc.Mod` in the filter's place
  in the filter order, walks the document (as `PdMermaid`'s
  `Walker`) for each `CodeBlock` with the class `pic`.
- **ms and mom**: the block becomes a raw block of the writer's
  format: its text as it is if it has a `.PS` line (`.PS` at the
  start of a line, then the end of the line, a blank or `<`, as
  mppic and groff read it), and otherwise `.PS`, the text and `.PE`.
  No program is run, so ms and mom need no mppic. `PdPdf` already
  passes `-p` to `groff`, `pdfroff` and `pdfmom` when the roff has a
  `.PS` line (Phase 25); check that it sees these.
- **Other formats but ConTeXt** keep the code block, without a
  warning (decision 63).
- **Tests**: `tools/runpic`, modelled on `tools/runmermaid`, with
  `test/pic/*.md` and `test/pic-expected/<test>.out` (output,
  warnings, status): a block without `.PS`, one with `.PS` and a
  size (`.PS 2`), one with `.PS <file`, ms and mom, HTML and markdown
  left as code, no filter, and `--lua-filter mppic`.

### Phase 29.2: ConTeXt through mppic

- mppic is looked for once (`command -v`); if it is not found, one
  warning, "Could not convert pic diagrams: check that mppic is in
  path.", and the ConTeXt blocks stay code blocks (as decision 50).
- Each block is written to a temporary directory (`PdRun.MakeTempDir`,
  removed afterwards) as the troff form above, and drawn with `mppic
  -S --troff-text -o FILE` (no `--troff-text` under `text=tex`,
  decision 64). `-S`, mppic's default, is given all the same: podoc
  never runs a picture's `sh`. What mppic writes to standard error is
  passed on as warnings. Status 1 (an error in a picture) or more:
  the block stays a code block, with mppic's messages and a warning.
- The output becomes a raw `context` block; before the first one
  drawn, `\usecolors[x11]` (decision 65).
- The settings: `text`, from the block's attribute, `pic.diagrams.<id>`,
  `pic-text` (variable, then metadata field) and the map `pic`, as
  decision 52; a value other than `troff` or `tex` is warned about
  and the next place looked at. Share the lookup with `PdMermaid`
  if it can be done simply.
- After each graphic mppic defines (`\startuseMPgraphic{name}`, a
  block that sets `figname`), `\useMPgraphic{name}`, so that the
  block draws where it is (decision 66).
- **Tests**: a stand-in mppic in `test/pic/bin`, as
  `test/mermaid/bin`, so that `make test` needs neither mppic nor
  ConTeXt: the output, `\usecolors[x11]` once, `text=tex`, a bad
  setting, a picture with an error, mppic's warnings, mppic
  missing, and a block with `figname`. Where the real mppic and
  ConTeXt are installed, a check
  (skipped otherwise) that a document with pic blocks typesets with
  `--pdf-engine=context` without error, and that ms with `-p` draws
  them.

### Phase 29.3: Documentation and other systems

- docs/user/podoc.md: a "pic diagrams" section beside "mermaid
  diagrams" (the filter, the formats, `.PS` and `.PE`, `text`,
  colours, failures); the filter table; differences.md if anything
  differs from pandoc beyond the filter.
- AGENTS.md's Status and reference table (mppic).
- `make test` on the BSDs, where the stand-in serves.

## Phase 30: pic diagrams as SVG and PNG in HTML

Scheduled 2026-12-02 at the user's request (decisions 70 to 76; the
user accepted 72 to 76 as proposed): `PdPic` draws pic blocks for HTML output only as
SVG or PNG images, with groff, Ghostscript and pdftocairo, as
`PdMermaid` gives mermaid blocks SVG images. Markdown and the other
formats keep pic blocks as code blocks, as now (decision 70).

### Phase 30.1: SVG [done]

- **`PdPic`**: for HTML, each pic block is written to a temporary directory (`PdRun.MakeTempDir`,
  removed afterwards) in decision 63's troff form and drawn: `groff
  -p -Tpdf`; `gs -sDEVICE=bbox` (its `%%HiResBoundingBox`); `gs
  -sDEVICE=pdfwrite -dFIXEDMEDIA` with the box's size plus margins
  and `<</PageOffset [-x -y]>> setpagedevice`; `pdftocairo -svg`
  (decision 72). A picture with nothing drawn (no box) is warned
  about and stays a code block.
- The image goes to `pic-images/<sha1>.svg` (decision 75), and the
  block becomes a paragraph with it, as `PdMermaid` does. Share the
  file naming and the paragraph with `PdMermaid`, through
  `PdDiagram`, if it can be done simply.
- The programs are looked for once, and only for HTML; failures as
  decision 76.
- **Tests**: `tools/runpic`, with stand-ins for `groff`, `gs` and
  `pdftocairo` in `test/pic/bin`, as for mppic, so that `make test`
  needs none of them: HTML, markdown and plain left as code blocks
  with no program run or looked for, the file made once and
  reused, settings in the name, a program missing, one failing, an
  empty picture. Where the real programs are installed, a check
  (skipped otherwise) that the SVG's size is the picture's.

### Phase 30.2: PNG and the settings [done]

- The setting `format` (decision 71) and `dpi` (decision 74), with
  decision 52's lookup (`PdDiagram`), and bad values warned about.
- PNG: `pdftocairo -png -singlefile -transp -r <dpi>`; the image's
  `width` attribute in `px`, unless the block gives one.
- Blocks that may read a file drawn every time (decision 77).
- **Tests**: `format` from each place, a bad `format`, `dpi`, the
  width attribute, and the block's own `width`; a `.PS <file`,
  `copy` and `.so` block redrawn over an existing image, and an
  ordinary block's image reused.

### Phase 30.3: Documentation and other systems [done]

- docs/user/podoc.md's "pic diagrams": the formats, `format`, `dpi`,
  the programs and failures; the requirements list (groff, `gs`,
  pdftocairo for pic images).
- AGENTS.md's Status.
- `make test` on the BSDs, where the stand-ins serve; on one, with
  groff, Ghostscript and poppler installed, the real check.

## Phase 31: Lout output and PDF through polout

Scheduled 2026-12-05 at the user's request (decisions 78 to 93): a
writer `PdLout`, `-t lout`, about the size of `PdMom`, on `PdLayout`
and `PdTemplateContext` as the other writers are, a template
`data/templates/default.lout`, podoc's own, and `--pdf-engine=polout`
in `PdPdf`. Read `docs/research/polout-writer.md` first: §2's table
of Lout's symbols, §4's experiments, §5's shape and §6's engine.
Develop against the installed polout 0.3.0 (`~/.local/bin`). There
is no oracle: the case tests hold podoc's own output, checked by hand
when made, and a check, where polout is installed, that the output
runs under polout without unexpected messages.

### Phase 31.1: Blocks and inlines [done]

- **`PdOptions`**: `-t lout`, `.lout` for `-o`; `--pdf-engine=lout`
  refused with status 6 (decision 79).
- **Words**: a `Str` written as it is when Lout reads it as one word,
  otherwise as a quoted word with `\"` and `\\` (§5.1, E2, E3); `'`
  and `` ` `` as `{@Char quotesingle}` and `{@Char grave}`, joined
  to their neighbours (decision 82). `{}` before a symbol that
  follows a word with no space (E5).
- **Spaces**: one space, a newline for `SoftBreak`, no indentation in
  a paragraph under any `--wrap` (E6); `LineBreak` as tried (§5.1).
- **Inlines**: emphasis, strong, small caps, strikeout,
  superscript, subscript, inline code, quotes, links and
  `@Tag`ged targets, notes as `@FootNote` (moved out of a heading,
  E9), `Span`, `RawInline` in `lout`.
- **Blocks**: paragraphs, block quotes, lists (bullet, ordered with
  its style and start, definition), horizontal rules, line blocks,
  `Div` (`box` and `keep` from the general filter as `@Box` and
  `@OneRow`), `RawBlock` in `lout`; the general filter's
  `for-format` knows `lout`.
- **Headings**, in a doc: `@BeginSections`, sections by depth, not
  level (E7), ids as `@Tag`, `unnumbered` as Lout's unnumbered
  form where it has one; past the third level, display headings in
  bold italic, bold, italic and small caps (decision 81).
- **Tests**: `test/cases/*.lout`, needing no polout.

### Phase 31.2: Tables, images, figures and math [done]

- **Tables** with `@Tbl` (§5.1): alignment, the header row, spans,
  captions; relative widths left out until polout has a length that
  is a fraction of the available width (decision 108); more than 26
  columns warned about, and those after the 26th left out (decision
  109).
- **Images**: `@IncludeGraphic` for PNG, JPEG and EPS, at their
  natural size or scaled to an absolute width (decision 108); other
  formats converted to PNG by `PdImages`.
- **Figures** as ms writes them, and `lout-figure-location` making
  them `@Figure` at that `@Location` (decision 84), with a bad value
  warned about.
- **Math**: an `eq` code block as `@CenteredDisplay @Eq { ... }`,
  with `@SysInclude { eq }` (decision 94); TeX math as text, as the
  ms writer writes it.
- **Tests**: cases for each, and figures under each location's kind
  (in place, floating).

### Phase 31.3: Code [done]

- podoc's own highlighting: `PdCode`'s tokens in `@F`, `@B`, `@I`
  and colours in a `lines @Break` display, `--code-style` and
  `--code-align`, straight quotes inside a token (§5.5, decision 82).
- `lout-code: packages` (decision 83): Lout's packages for the
  languages they cover, with `straightquotes { Yes }`; podoc's own
  for the rest.
- **Tests**: cases for both, every language podoc knows, and a
  language Lout lacks under `packages`.

### Phase 31.4: The template, report and book [done]

- `data/templates/default.lout` (§5.2): the setup written in the
  document, no `mydefs` (decision 80), with `@SysInclude { tbl }` and
  `@SysInclude { eq }` for 31.2's tables and equations, and under
  `lout-code: packages` 31.3's program packages (`cprint`, `python`,
  `perl`, `java`, `javascript`, `haskell`, `ruby`, `tcl`, `eiffel`,
  `blue`, `rsl`, `ada`, `oberon`); `title`, `subtitle`,
  `author`, `date`, `abstract`, `lang` (BCP 47 to Lout's language
  names), `papersize`, `fontsize`, `toc`, `numbersections`,
  `header-includes`.
- `-V documentclass=doc|report|book` (decision 90), the writer
  setting a variable for the format it writes; the three setups
  behind conditionals.
- `--top-level-division` in `PdOptions`, defaulting from
  `documentclass` (decision 90); a book's chapters with their own
  `@BeginSections` and four levels (decision 81's styles from the
  fifth).
- A report's `@Title`, `@Author`, `@Institution` (`institute`),
  `@DateLine`, `@Abstract`; a book's `@Title`, `@Author`,
  `@Edition`, `@Publisher` (`edition`, `publisher`).
- Text before the first heading: `@Introduction`, or `@Preface`
  with `lout-leading: preface`, in a book; the untitled `@Abstract`
  in a report (decision 91).
- Parts folded into their first chapter, and the classes `.preface`,
  `.introduction` and `.appendix` (decision 92); a part with no
  chapter warned about.
- **Tests**: cases for each format, each division, leading text,
  parts, and a user's template.

### Phase 31.5: Fonts [done]

- `mainfont` and `monofont` as OpenType or TrueType files, through
  `@FontDef` (decision 89) in a database beside the output that the
  template names (decision 116): their families, faces (decision
  117) and the files' quoted absolute paths (decision 118), with
  `@Name` read from the font (decision 119), as polout reads them
  (§8, R4). `PdLoutFonts`.
- **Tests**: `tools/runfonts`, with stand-in fonts made by
  `tools/mktestfonts`, and, where polout is installed, a PDF that
  uses them (by hand: PDF through polout is 31.6's).

### Phase 31.6: PDF through polout [done]

- **`PdPdf`**: `polout -8 -a -PDF -o output.pdf input.lout` in
  podoc's temporary directory, the document's images fetched into
  it, `-I` the input's directory (§6); `-S` unless `lout-code:
  packages` (decision 88).
- **Runs** while the messages change, at most four, or `lout-runs`
  (decision 87).
- **Messages**: only those that mean text was lost, as warnings;
  all with `--verbose` (decision 86). Which of polout's messages
  those are is settled by trying, 0.3.0's "page will overflow"
  among them. Check the one ": undefined symbol in database file
  lout.li" seen once with `-r2 -PDF` (2026-12-05).
- **Failure**: polout's status 1 (a fatal error) gives status 43
  with its messages; polout not found, status 47.
- **Tests**: a stand-in polout in `test/lout/bin`, as
  `test/pic/bin`, so that `make test` needs no polout: the command,
  the runs, `lout-runs`, the messages kept and dropped, `--verbose`,
  `-S` and its absence, a failure, polout missing. Where polout is
  installed, a check (skipped otherwise) that every case's Lout runs
  under `polout -8 -PDF` with only the messages expected, and that
  its text survives (in the PDF's text, from pdftotext: `polout -8
  -p`, a single run with character widths, loses text the PDF has).

### Phase 31.7: Documentation and other systems [done]

- docs/user/podoc.md: a "Lout" section (the formats, the settings
  `lout-code`, `lout-figure-location`, `lout-leading` and
  `lout-runs`, headings, figures, `eq` blocks, fonts, the engine
  and its messages), polout 0.3.0 or later in the requirements
  (decision 93); `--top-level-division` among the options;
  docs/user/differences.md if anything differs from pandoc beyond
  the format being podoc's own.
- AGENTS.md's Status and reference table (polout).
- `make test` on the BSDs, where the stand-in serves; on one with
  polout built, the real check.

## Phase 32: `@Eq` blocks as images, `-F polout-eq` [done]

Scheduled 2026-12-05 at the user's request (decisions 94 to 97),
after Phase 31: `eq` code blocks drawn by polout, as Phases 29 and 30
draw pic blocks, in a module of its own, `PdEq`, beside `PdPic`,
sharing `PdDiagram`.

### Phase 32.1: The filter, PDF for ms, mom and ConTeXt [done]

- **`PdOptions`**: `polout-eq` kept as a filter, as `mppic` is.
- **`PdEq.Draw(d, to)`**, run from `podoc.Mod` in the filter's place
  in the filter order, walks the document for each `CodeBlock` with
  the class `eq`. Lout output is left to the writer (decision 94).
- For ms, mom and ConTeXt: polout looked for once; each block
  written to a temporary directory (`PdRun.MakeTempDir`, removed
  afterwards) as decision 96's document and set with `polout -8 -S
  -PDF`; the PDF to `eq-images/<sha1>.pdf`, and the block becomes a
  paragraph with the image, as `PdPic` does, through `PdDiagram`.
  Check that ms's and mom's images (Phase 21) and ConTeXt take the
  PDF as it is, and that the equation's size is kept.
- polout's messages passed on as warnings; status 1, or an empty
  PDF: the block stays a code block (decision 96).
- **Tests**: `tools/runeq`, modelled on `tools/runpic`, from
  `test/eq` against `test/eq-expected`, with a stand-in polout in
  `test/eq/bin` (or Phase 31.6's in `test/lout/bin`), so that `make
  test` needs no polout: each format, markdown and plain left as
  code blocks, no filter, the file made once and reused, polout
  missing, one failing. Where polout is installed, a check (skipped
  otherwise) that the PDF's page is the equation's size.

### Phase 32.2: SVG and PNG for HTML [done]

- pdftocairo for HTML: `-svg`, or `-png -singlefile -transp -r
  <dpi>` with the image's `width` in `px`, as decision 74.
- The settings `format` and `dpi` (decision 96), bad values warned
  about.
- **Tests**: as Phase 30's, with stand-ins for polout and
  pdftocairo.

### Phase 32.3: Documentation and other systems [done]

- docs/user/podoc.md: an "Equations" section beside "pic diagrams"
  (`eq` blocks, the filter, the formats, `format` and `dpi`, the
  programs and failures); the filter table.
- AGENTS.md's Status.
- `make test` on the BSDs, where the stand-ins serve; on one with
  polout built, the real check.

## Phase 33: PDF through poroff, `--pdf-engine=poroff` [done]

Scheduled 2026-12-15 for poroff's Phase 15.3 (decisions 125 to 128):
ms set by poroff (`tbl`, `pic`, `eqn`, `troff`, `dpost`) and made a
PDF by `ps2pdf`.

- **`PdOptions`**: `poroff` an ms engine; `Poroff()`.
- **`default.poroff.ms`** (`tools/mktemplates`, `PdDefaults`).
- **`PdMs`**: links as text, strikeout through `SetColor`, images
  and figures and equations as `.BP`, other images `[IMAGE: ...]`.
- **`PdImages`**: `ConvertToEps`, `EpsSize`.
- **`PdPdf`**: `Poroff`, the pipeline, its commands from the
  environment, checked first.
- **Tests**: `tools/runporoff`, from `test/poroff` against
  `test/poroff-expected`, with stand-ins in `test/poroff/bin`; where
  poroff is installed (`POROFF`, default `~/.local/poroff/bin`), a
  real check over the ms cases, each word of the text found in the
  PDF.
- **Documentation**: docs/user/podoc.md, "PDF through poroff".

## Phase 34: ConTeXt divisions and figures' places [done]

Scheduled 2026-12-17 from "Later" (decision 130).

- **`PdConTeXt`**: `SetTopLevel`, pandoc's semantic sections in
  `LevelText`, the placelist's depth; `FigureLocation`, read from
  `context-figure-location` through `PdDiagram.Setting`, and
  `location={...,nonumber}` on the outermost figure.
- **`podoc`**: `SetTopLevel(O.topLevelDivision)` for `-t context`.
- **Tests**: the cases `context-division-{section,chapter,part}`
  (`-s --toc --toc-depth=2`, pandoc 3.14's output),
  `context-figures-top` and `context-figures-bad` (its warning).
- **Documentation**: docs/user/podoc.md, "ConTeXt";
  docs/user/differences.md.

## Phase 35: poroff's PDF through dpdf [done]

Scheduled 2026-12-18 at poroff's request (its #10a; decisions 132
and 133).

- **`PdImages`**: `SetDpdf`, `Dpdf`, `ForDpdf`, `PictureSize` (with
  `PngSize`, `JpegSize` and `SvgSize`); through dpdf, `ForMs` and
  `Extract` convert to PDF only what dpdf cannot show.
- **`PdMs`**: `ForBP`; `BP` takes its size from `PictureSize`.
- **`PdPdf`**: `PoroffSetting` reads `poroff-pdf`; `Fetch` and
  `Poroff` run dpdf (`DPDF`) or dpost and ps2pdf.
- **`podoc`**: `PdPdf.PoroffSetting` for `--pdf-engine=poroff`.
- **Tests**: `tools/runporoff`, with a stand-in `dpdf`, its cases
  for dpdf and their `-ps2pdf` twins, `bad-setting` and `images-ms`;
  the real check runs `dpdf`.
- **Documentation**: docs/user/podoc.md, "PDF through poroff".

## Phase 36: poroff's commands by their `po` names [done]

Scheduled 2026-12-22 with poroff's Phase 17.13 (decision 134).

- **`PdPdf`**: `GetPo` in `Poroff`.
- **Tests**: `tools/runporoff`'s `po`, `po-ps2pdf` and
  `po-environment`, the stand-ins given `po` names; the real check
  takes either kind of name in `POROFF`, where it was skipped for an
  install with the prefix.
- **Documentation**: docs/user/podoc.md, "PDF through poroff".

## Phase 37: poroff's bookmarks, links and contents [done]

Scheduled 2026-12-22 with poroff's Phase 17.15 (decision 135).

- **`PdMs`**: `.pdfhref` for poroff, `PdfText`, `linkText`.
- **`PdPdf`**: `-mpdf` in troff's arguments.
- **`default.poroff.ms`**: the links' colour, `.pdfinfo`, the title's
  page and the contents moved after it.
- **Tests**: `tools/runporoff`'s `toc`, `toc-notitle`,
  `toc-numbered`, `toc-meta`, `toc-variable` and `toc-false`
  (decision 136); the real check also gives each page's first line for
  the first two. Its words are split with `LC_ALL=C tr`: FreeBSD's
  `tr` takes an accented letter for part of a word, GNU's doesn't.
- **Documentation**: docs/user/podoc.md, "PDF through poroff".

## Phase 38: The mm writer [done]

Scheduled 2026-12-22 (decision 139), from `docs/research/mm-writer.md`.

- **`PdMm`**, on `PdRoff`, where what it shares with `PdMs` was moved:
  `.pdfhref`, `.BP` and the other pictures, list markers, landscape
  paper, the engine's test. ms's output is unchanged but for the
  bookmark below.
- **`default.mm`**: one file, `$if(poroff)$` where the engines differ.
- **`PdOptions`**, **`PdPdf`** (`-mm`; groff's `-dpaper`),
  **`podoc.Mod`**, **`PdFilters`** (box and keep), **`PdPic`**,
  **`PdMermaid`**, **`PdEq`**.
- **What the troffs do**, found by setting documents with every
  container in every other through both, and what is done about it:
  - a `.ne` given before the first page begins makes heirloom's troff,
    under `-mm` and `-ms` alike, set the text up to the next page on no
    page, so it is lost (2026-12-22; groff's doesn't) (`.pdNE`);
  - `.HU` counts as a heading (`.pdHU`, `.pdHE`), and `.H` ends every
    list, in both, and is an error in a note in heirloom's: a heading
    there is text;
  - a note set while text is diverted (a box, a keep, tbl's cell) is
    placed by the diversion's position, so groff printed over the
    page's foot: such notes wait for the end (`.pdFN` keeps the
    numbers);
  - groff 1.24.2's and 1.25.0's `.FE` takes a note that just fits
    without counting the line that holds its mark, and then a line of
    the text after it is lost, in a file of the plainest mm; the template gives it
    less room. 1.23.0's does not lose it;
  - groff 1.25.0's `.VL` with three arguments begins no list: `.LB`;
  - groff's `.FG` and `.TB` take their page from `%`, not `P`: both
    are set to 1 after the title's page;
  - neither tbl nests text blocks, and heirloom's troff, the reference's too, may
    never end on what comes of it: an inner table is rows of text.
- **A bookmark** (`PdRoff.BookmarkText`) is on one line, without the
  heading's notes, for mm and for ms through poroff. pandoc 3.14's own
  prints them again under the heading; ms for groff is as pandoc's.
- **Tests**: the cases `mm-features`, `mm-standalone`, `mm-groff` and
  `filter-general-mm`; `tools/runporoff`'s `mm*`; and `tools/runmm`,
  which sets `test/mm`'s ten documents, containers in containers up to
  nine deep, through the real poroff and groff, and fails on an error,
  a word not in the PDF or one below the page's foot.
- **Documentation**: docs/user/podoc.md, "mm", and differences.md.

## Phase 39: The page in mm and ms [done]

Scheduled 2026-12-22 (decision 140).

- **`PdPaper`** works out the page in points and gives the templates
  `paper-width`, `paper-length`, `line-length` and the margins. Neither
  troff can give a template the paper's width: heirloom's `.mediasize`
  sets margins of its own, which the templates had misread, and groff
  has only the length. `PdPdf` gives groff's gropdf the size as
  `-P-p<length>,<width>`, since it knows no `statement`.
- `legal` is 14 inches long; heirloom's troff takes it for 992 points
  (13.8 inches), which podoc no longer uses.
- **mm's top and bottom**: `.TP`, the user's macro for a page's head in
  both mms, and groff's `.EOP`; in heirloom's mm the registers `:m`,
  `:M`, `:o` and `:r` and the traps `)n`, `)f` and `)b`. groff's are set
  before `.PGFORM`, which begins the first page.
- No `/Author` is written when there is none: `pdftotext -bbox` of
  poppler 26.04 stops on an empty one on FreeBSD and OpenBSD, which failed
  `tools/runmm` there.
- **Tests**: `tools/runporoff`'s `statement`, `mm-paper`,
  `mm-paper-groff` and `mm-paper-bad`.

## Phase 40: Cross-references, `-F podoc-xref` [done]

Scheduled 2027-01-01 (decision 142). Done, 2027-01-01.

What is written:

| | markdown | reStructuredText |
|---|---|---|
| full reference | `[names]{.xref}` | `` :xref:`names` `` |
| its own link text | `[the rules]{.xref to=names}` | `` :xref:`the rules <names>` `` |
| one part | `.xref-number`, `.xref-title`, `.xref-page` | `` :xref-number:`names` `` and so on |
| a style from `xref-styles` | `.xref-short` | `` :xref-short:`names` `` |

A style is text with `{number}`, `{title}` and `{page}`, as
`short: '§{number}, p. {page}'`. An rST role need not be declared: the
reader gives an undeclared one as `Code` with the attribute `role`, a
declared one as a `Span` with its name as a class; the filter takes both.

Found with ConTeXt LMTX 2026.12.16, by hand-written references:

- `\goto{section \ref[default][id], “...”, on p. \ref[page][id]}[id]`
  sets the whole reference as one link. The filter can make it as a
  `Link` holding raw inlines, with no change to `PdConTeXt`.
- `\about` of a plain `\reference` anchor stops ConTeXt with a Lua
  error (`strc-ref.lmt`), so titles come from the document, not from
  `\about`.
- `\in` of a heading with no number (no `-N`, or `.unnumbered`), of a
  figure or table under `default.context` (`nonumber`), and of a plain
  anchor gives nothing, leaving "section ,". The part is to be left out,
  with its words and punctuation.
- A plain anchor's page is right, at page breaks too (50 paragraphs,
  marked by a `Div` and by an empty `Span`).

**A paragraph or other plain anchor** has no number or title: the
reference gives those of the section it is in, and its own page, and
links to it. (Claude's default, 2027-01-01; the user may change it.)
Number and page then name different references inside one `\goto`,
which works.

### Phase 40.1: The filter and ConTeXt [done]

`PdXref`: a pass that collects the targets (headings, figures, tables,
spans, divs and the section each is in), then one that replaces the
references. An rST label on a figure or table is a `Div` around it, and
is to count as the figure's or table's own. Notes in a title are
dropped. Tests: cases for both readers, and a PDF's text and links with
the real ConTeXt where it is installed.

As built, and not foreseen above:

- **ConTeXt finds out whether there is a number**, since a template may
  number headings or figures whatever `-N` says: a part with a number
  is in `\PdXref{label}{with}{without}`, which measures
  `\ref[default][label]`. It is defined in a raw block at the document's
  start, so in headings and metadata, which a template may set before
  that, podoc decides, by `-N` and `unnumbered`.
- **A style's parts are what stands between ", "**; one whose number or
  title is not there is left out. `{kind}` gives `section`, `chapter`,
  `part`, `figure` or `table`. The entries `default`, `number`, `title`
  and `page` of `xref-styles` replace podoc's own.
- **An rST label on a figure or table is moved to it**, for ConTeXt: a
  `\reference` before a float gives the page it is written on, not the
  one it goes to.
- The ordinary link for the other formats is done here too.

### Phase 40.2: HTML, and the ordinary link elsewhere [done]

The number as the HTML writer gives it under `-N`; the page left out.
The ordinary link elsewhere came with 40.1. The numbers are those of
`PdShared.MakeSections`, which the HTML writer uses, run on a copy of the
document. A part of a style with `{page}` is left out, like one whose
number is not there.

### Phase 40.3: Documentation and other systems [done]

"Cross-references" in `docs/user/podoc.md` (written with 40.1 and 40.2)
read over, and `make test` on the BSDs.

## Phase 41: Cross-references in Lout [done]

Scheduled 2027-01-01 (decision 143). What is written in
the document, and `xref-styles`, are Phase 40's.

Found with polout 0.5.0 and podoc's `-t lout`, by references written by
hand, in a doc, a report and a book:

- The targets are there already: `PdLout` gives headings, and figures
  set as `@Figure`, a `@Tag`, and paragraphs, spans, tables and other
  figures a `@PageMark`.
- `@NumberOf` and `@PageOf` give the right numbers and pages, for a
  float at the page it goes to too. polout settled in three runs, of
  the four podoc allows.
- **A tag must be in braces**, `{@PageOf {"rules"}}`: punctuation right
  after a bare one is read as part of it, and the reference is `??`.
- **A missing number is `??`**, for a heading without `-N` and for a
  figure not set as `@Figure`; for an `unnumbered` heading it is empty.
  podoc knows all three, so it leaves the part out, as for HTML.
- **A `@CrossLink` is not broken across lines** (`@OneCol`, as the
  user's guide says): a whole reference as one link goes to the next
  line, leaving the one before it short. Word by word it wraps.
- `@TitleOf` has a title only for what has `@Title` or `@Caption`, so
  titles come from the document, as for ConTeXt.

### Phase 41.1: The filter and the writer [done]

`PdXref` for `lout`: a part with a number is kept when podoc knows there
is one (`-N` and not `unnumbered`; a figure when `lout-figure-location`
is set), so Lout needs no macro. The reference is a run of links, one for
each word, with the spaces between them outside. A word and the
punctuation or quotation mark beside it are one link, and so is a
no-break space's "p. 23". Formatting in a title goes around or inside
the links, whichever Lout takes. To settle then: whether a reference in
the user's own words is split too, and whether podoc's other links in
Lout output, which have the same limit, should be (ask the user).

Tests: cases for both readers, and in `tools/runlout`, with the real
polout where it is installed, a PDF's text: numbers, pages, a float
that moves, a doc, a report and a book, without `-N`, and a long
reference that wraps.

As done:

- `PdLout.MakePlan` says which headings will have a number, and what each
  is ("chapter", "appendix", ...), from the code that writes them. There
  is none for a preface or an introduction or a section under one, a
  part, a heading deeper than the division allows, or one in a box, a
  list or a quotation. A section under an `unnumbered` one has a number.
- A reference in the user's own words is split into words too.
  Emphasis of several words is emphasis of each. Code, a link and an
  image stay whole.
- The PDF tests went into `tools/runxref`, with ConTeXt's.
- Two bugs of `PdLout`'s found and fixed: a part's target was on the
  page of its first chapter, when the part had no text; and a span with
  an identifier lost the space before it ("withmarked"), since
  `@PageMark` ends in `@Null`. `{}` now comes before the mark.

### Phase 41.1a: Every link in Lout word by word [done]

Decision 144. The splitting moved from `PdXref` to `PdLout`'s `Link`, so
references and other links are split by the same code. A link with raw
Lout in it that opens a brace and does not close it stays whole.

Two more bugs found and fixed: a reference to a heading took away the
identifier of a span in that heading, in every format (Phase 40); and
Lout output had no target for a span in a section's title, which now
comes at the section's first paragraph.

### Phase 41.2: Documentation and other systems [done]

"Cross-references" and "Lout" in `docs/user/podoc.md`, `NEWS.md`, and
`make test` on the BSDs.

## Phase 42: mermaid diagrams through poroff [done]

Decision 145. `PdMermaid.Draw` is told whether the engine is poroff
(`PdOptions.Poroff`). `tools/runmermaid` has the same documents for
poroff and for groff, with the stand-in pomermaid, and, where pomermaid,
poroff and groff are installed, makes a PDF from ms and from mm with the
real ones and looks for the diagram's room in it, and for no text in
the SVG.

## Later, not scheduled

- The Lout writer: TeX math translated to `@Eq` (decision 94); a
  figure's own `location` attribute beside `lout-figure-location`
  (decision 84).
- Inline `@Eq`, inline code with `{.eq}`: `@Eq { ... }` in Lout, and
  an image set on the baseline elsewhere (decision 97).
- ConTeXt: numbered figures, a setting beside
  `context-figure-location` (decision 130).
- pic diagrams drawn through `mppic --mpost` and MetaPost's own SVG
  output (decision 72), instead of groff.
- An rST writer, `-t rst` (decision 19).
- An Org writer, `-t org` (decision 59).
- A BBCode writer, `-t bbcode` and pandoc's five other flavours
  (`bbcode_steam`, `_phpbb`, `_fluxbb`, `_hubzilla`, `_xenforo`),
  put here by the user on 2026-11-26: no current build needs it. The
  research, with its open questions (which flavours, whether to warn
  when content is dropped), is in `docs/research/bbcode-writer.md`.
- MathML for TeX math in HTML, pandoc 3.14's default, which needs a
  TeX-to-MathML converter like texmath (decision 61).
- Full YAML through polibfyaml, as `make YAML=libfyaml` (decision 2).
- Embedded Lua 5.4 and a `pandoc` module written in Lua (§8), if a
  filter appears that native code does not cover (decision 6).
- JSON filters: a JSON reader for the AST and `--filter prog` over
  standard input and output (§8.4).
- Output wrapping at `--columns` for the HTML writer (Phases 17 and
  18 cover plain, markdown, ms and ConTeXt; decision 16).
- The markdown reader, not needed by the user's documents so far:
  raw TeX blocks, environments, macros and the
  commands pandoc's LaTeX reader reads specially; citations and
  example references; wikilinks and base64 data URIs; table cells
  that hold blank lines.
- Known gaps in the markdown reader: a note referenced twice shares
  its blocks (only the JSON writer reads them so far, so nothing
  shows); compactify runs before implicit figures exist; the
  contents of Strikeout, Quoted and Link are not trimmed again after
  resolving.
- Citations, `--citeproc`.
- rST footnotes as docutils has them (the user's choice, 2026-11-21,
  over leaving them or approximating them; see decision 25). pandoc's
  AST puts a note's text where it is referenced, so its reader, and
  podoc's, copy a footnote referenced twice into two footnotes, drop
  a footnote nothing references, and leave a footnote reference inside
  a footnote (`[2]_`) as a link to `##NOTE##2`. docutils keeps the
  footnotes as one list, each printed once, linked to from each
  reference and back. Doing that would need footnotes held apart from
  the text and cross-references between them in every writer (HTML,
  ms with its `\**` numbering, ConTeXt, markdown, plain), going past
  matching pandoc; a phase of its own, if the user's documents come
  to need it. None of the 73 rST files does (2026-11-21).
- Writer extensions for `-t markdown` (`-raw_html`, `-pipe_tables`,
  ...), and with them the approximate pipe table pandoc writes for a
  table with spans when raw HTML is off.
- Image conversion for ConTeXt beyond SVG.
- Org identifiers with `+gfm_auto_identifiers` or
  `+ascii_identifiers`: an emoji replaced by its alias, from the
  emojis package's table, as pandoc does (found 2026-11-26, Phase
  26.5).
- Nested includes, Org `#+INCLUDE` and rST `include`: pandoc looks
  up a nested include relative to the including file's name as it
  was written in the include line, not the directory the file was
  actually found in; podoc copies this. Check later whether that is
  what pandoc means to do, or a pandoc bug to report and stop
  copying (found 2026-11-26, Phase 28.2).
- rST `include` of a missing file that is the last thing in the
  input: podoc's warning gives a line one less than pandoc's (4
  against 5), and pandoc's own line for the same text varies (5 or
  6) with the input's last new lines. With text after the directive
  the two agree (found 2026-11-26, Phase 28.4).
- Org `--unknown=warn` reports Emacs-only keywords (`#+STARTUP`,
  `#+TAGS`, `#+PROPERTY`, `#+COLUMNS`, `#+CATEGORY`) as unknown, as
  decision 58 says (the user's choice, 2026-11-26). In the user's
  files they are most of the unknown keywords reported. Check later
  whether reporting them is still reasonable, or whether they should
  be left out, as drawers and planning lines are.
- The ms writer: TeX math to `eqn` (texmath's `writeEqn`), and
  syntax highlighting.
- Templates: the pipes `left`, `right` and `center` (block layout);
  the `meta-json` variable; `--variable-json`; `--data-dir`; the
  "expecting ..." part of template error messages.
- Memory use (found 2026-11-20; the layout writers' part fixed the
  same day, see docs/developer/memory-use-problem.md). Left:
  - ConTeXt's sections are its top-level blocks, each built whole;
  - the AST itself: 30-45 times the input at 12 MB, for every writer;

## State

- 2026-11-19: Research done and recorded in
  `docs/research/podoc-scope.md`; this plan written. No code yet.
- 2026-11-20: The user decided the open questions (Decisions). The
  markdown writer became Phase 10, Lua went to "Later", and
  substitutions moved to YAML metadata. Ropes checked: installed for
  poc under `-O2` and `-OC`; a test program built on it ran under
  both (200,000 appends, 600,003 characters, depth 34, written with
  `WriteFile`, in 0.04 s). Phase 1 next.
- 2026-11-20: Phase 1 done. `PdIO`, `PdSource` and `podoc` (with
  ArgParser: `-o`, `-t`/`-w`, `--tab-stop`, `-p`/`--preserve-tabs`,
  `-v`, `-h`), the GNUmakefile, `tools/runcases`, README, LICENSE and
  `docs/user/differences.md`. ArgParser, Ropes and pounicode are
  installed for both models; pounix and polibfyaml for `-OC` only, so
  Phase 14.1 now plans `Platform.System` rather than pounix. `make
  test` passed under `-O2` and `-OC`: `PdSourceTest` (13 checks: BOM,
  CRs, tabs by characters, final new lines, joining) and the case
  `join.source`. By hand: errors and exit statuses (1 for a missing
  input or an output that cannot be created, 22 for an unknown
  format; 2, not pandoc's 6, for an unknown option, from ArgParser),
  `-ofile` and `-o file`, `-` for standard input, and pandoc 3.10's
  tab expansion (`printf '    \xc3\xa9\tb'` gives a code block of
  `é   b`). Phase 2 next.
- 2026-11-20: Phase 2 done. `PdAst` (every constructor of
  pandoc-types 1.23, with constructors, list building, a sorted
  metadata map and a `Walker` that visits inlines and then blocks,
  bottom up, splicing in what its methods return) and `PdJson`
  (`WriteDoc`; numbers as Haskell's `show` writes a Double, the
  shortest digits that read back, from `RealDigits` and
  `Strings.StrToLongReal`). `make test` passed under `-O2` and `-OC`:
  `PdJsonTest` writes eleven hand-built documents, nineteen numbers
  and a walked document; the documents' lines are pandoc 3.10's `-t
  json` output for the markdown in the test's comments and the
  numbers GHC's `show`, byte for byte, and the walk's line was
  checked by hand. Found on the way, for later phases: pandoc's YAML
  reads `y` in a flow list as `true` (YAML 1.1), a citation's
  `citationNoteNum` counts the notes before it, and `p. 3` in a
  citation suffix gets a no-break space. Ropes decided (Design).
  Phase 3 next.
- 2026-11-20: Phase 3 done. `PdMdBase` (the text, positions and the
  tests every block parser shares: lines, attributes, HTML tags, list
  starts, fences), `PdMdInline` (Str, Space, SoftBreak, LineBreak,
  escapes, numeric and the five XML entities, inline code with
  attributes and raw inlines, identifiers) and `PdMarkdown` (pandoc's
  `block` alternatives, in pandoc's order, with compactify, task
  lists and unique identifiers), and `podoc -t json`. `make test`
  passed under `-O2` and `-OC`, with six new cases (`blocks`,
  `lists`, `edges`, `inline-basic`, `empty`, `nonewline`), whose
  expected JSON is pandoc 3.10's, byte for byte. Differences found
  and left for Phase 4 are listed under Phase 3.3. Phase 4 next.
- 2026-11-20: Phase 4 done. `PdMdInline` reads pandoc's inlines:
  emphasis and strong emphasis, strikeout, superscript and subscript,
  inline and reference links and images, autolinks (pandoc's URI
  schemes, in `PdWords`), bracketed and HTML spans, inline and
  referenced notes, math, raw HTML and the general form of raw TeX,
  smart quotes, dashes and ellipses, the abbreviations after which a
  space is non-breaking (`PdWords`), every HTML5 named entity
  (`PdEntities`), and identifiers with Unicode letters. `PdMarkdown`
  adds reference keys, notes, implicit figures, pipe, simple and
  multiline tables (with captions), and resolves references and notes
  once the document is read; task list items are converted after
  that, as pandoc does. `tools/mkwords` and `tools/mkentities` write
  `PdWords` and `PdEntities`. `make test` passed under `-O2` and
  `-OC`, with three new cases (`links`, `inlines`, `tables`) whose
  expected JSON is pandoc 3.10's. Acceptance: of the 54 markdown files
  of Lost-Worlds and Galactic-Bounty-Hunters, 49 give pandoc's JSON
  byte for byte; the other five start with YAML metadata, and their
  blocks match pandoc's with `-yaml_metadata_block` byte for byte.
  Simple and multiline tables were brought forward from Later because
  the acceptance needs them (Phase 4.6); grid tables stay there. What
  the reader still lacks is listed in Later. Phase 5 next.
- 2026-11-20: Phase 5 done. `PdYaml` reads the YAML subset (block
  maps and sequences, flow collections, plain, quoted, literal and
  folded scalars with chomping and indentation indicators, comments,
  YAML 1.1 booleans and nulls, numbers as pandoc's YAML library reads
  them, duplicate-key warnings); anchors, aliases, tags, directives
  and complex keys are errors naming the construct. `PdMarkdown`
  reads YAML metadata blocks where pandoc's `yamlMetaBlock` does
  (after fenced code), later blocks winning key by key; strings are
  read as markdown and become `MetaBlocks` or, through
  `blocksToInlines`, `MetaInlines`; keys ending in `_` are dropped; a
  block that is not a mapping is read as other blocks. A parse error
  ends podoc with status 64, naming the file and line as pandoc does
  (inside a block quote, `f.md_chunk`); duplicate keys are warned of
  as pandoc does. `podoc` adds `-M`/`--metadata` (booleans as
  pandoc's `readMetaValue`, repeated keys as lists) and
  `--metadata-file` (missing: status 98; not a mapping: status 64);
  the metadata is the files', then the document's, then `-M`'s.
  `tools/runcases` checks `<name>.status`. `make test` passed under
  `-O2` and `-OC`: `PdYamlTest` (99 checks) and 21 new `meta-*` cases
  whose expected JSON is pandoc 3.10's, with expected standard error
  for the error and warning cases. Acceptance: all 54 markdown files
  of Lost-Worlds and Galactic-Bounty-Hunters give pandoc's JSON byte
  for byte, with nothing on standard error; 15 further YAML probes
  gave pandoc's JSON, and standard error and exit statuses matched
  pandoc's apart from the wording of YAML parse messages after their
  location line. Phase 6 next.
- 2026-11-20: Phase 6 done. `PdLayout` (doclayout's `Doc`: text,
  breaking spaces, new lines, blank lines, prefixes, nesting, hanging,
  `nowrap`, `chomp`, rendered at a width or unwrapped) and
  `PdTemplate` (the doctemplates language, parsed as doctemplates'
  Parsec parser does, with its error positions: variables, fields,
  conditionals with `elseif`, loops with separators, `it`, nesting
  with `$^$`, reflow with `$~$`, comments, partials and partials
  applied to values, and every pipe but `left`, `right` and `center`,
  which are compile errors). `PdTemplateContext`: `-V` as pandoc's
  `setVariable`, metadata in the context through a writer's block and
  inline procedures (a metadata string as `Builder.text` makes it),
  variables over metadata, `defField` and `resetField`, and templates
  and partials found as pandoc finds them (a file, the user data
  directory, then built in), with the format's extension tried for a
  name without one. `data/templates` holds pandoc 3.10's
  `default.html5`, `styles.html`, `styles.citations.html`,
  `default.ms`, `default.context` and `default.markdown`;
  `tools/mktemplates` builds them into `PdDefaults`. `podoc` adds
  `-s`, `--template`, `-V`, `-H`, `-B` and `-A`, and sets
  `sourcefile`, `outputfile`, `pandoc-version`, `include-before`,
  `include-after`, `header-includes` and `curdir` as pandoc's
  `outputSettings` does; no writer uses a template until Phase 7, so
  with `-t json` only a template's errors show. `make test` passed
  under `-O2` and `-OC`: `PdLayoutTest` (33 renderings, compared
  with the expected output), `PdTemplateTest` (doctemplates'
  21 golden tests that fit, pad.test left out and pipes.test adapted,
  and 12 more checks, among them error positions inside partials, as
  doctemplates gives them), `PdTemplateContextTest` (18 checks) and three
  cases for a missing template (97), a template that does not compile
  (5) and a missing `-H` file (99), with pandoc's messages but for its
  data directory path. Phase 7 next.
- 2026-11-20: Phase 7 done. `PdHtml` writes pandoc's HTML5: every
  block and inline, escaping, attributes (`data-` for unknown keys),
  section divs, task lists, ordered list types and starts, definition
  lists, figures, tables with column widths, alignment, `colgroup`,
  heads and feet, footnotes with back links, images with dimensions,
  `video`, `audio` and `embed` by media type (`PdMime`, from
  `data/mime-types.txt` through `tools/mkmime`), and raw `html`
  passed through. With `-s` it fills the default `html5` template:
  title, authors, date, keywords, `pagetitle` falling back to the
  input's name, `--css`, `--toc` and `--toc-depth`, `-N`. `podoc`
  adds `--wrap`, `--id-prefix`, `-N`, `--toc`, `--toc-depth` and
  `-c`/`--css`; `-s -t json` now ends without a new line, as
  pandoc's does. Reader fix: a paragraph followed by `: caption` and
  a table is no longer read as a definition list. `tools/compare`
  (`make compare`) runs pandoc and podoc side by side on the case
  inputs and the files in `test/compare.txt`. `make test` passed
  under `-O2` and `-OC`: 47 of 47 cases, among them 13 new `.html`
  expected files (pandoc's `--wrap=none --syntax-highlighting=none`
  output, except `inlines.html` and `tables.html`, which are podoc's
  because of TeX math). Acceptance: with `PANDOC=~/.cabal/bin/pandoc
  make compare`, 263 of 267 comparisons were the same; the four that
  differ are TeX math in the `inlines` and `tables` cases
  (docs/user/differences.md). All 49 markdown files of Lost-Worlds and
  Galactic-Bounty-Hunters gave pandoc's HTML byte for byte, without
  and with `-s`, and with `-s --toc -N`. Phase 8 next.
- 2026-11-20: Phase 8 done. `PdMs` writes pandoc's ms: escapes,
  fonts (`\f[...]` from the features on), small caps, smart
  punctuation, links and anchors as `.pdfhref` when `pdf-engine` is
  set, headings (`.SH`/`.NH`, PDF bookmarks, `.XS`/`.XE` entries for
  `--toc`), lists with pandoc's markers and indents, definition
  lists, block quotes, line blocks, code blocks, notes (`.FS`/`.FE`),
  images and figures (`.PSPIC`, `.PDFPIC`, sizes in points), CSL
  entries, and tables through `tbl`, as pandoc's `toLegacyTable` sees
  them, with column widths. `PdLayout` gains `SplitSentences`;
  `PdShared` takes `DocMeta`, `DocAuthors` and `NumUnit` from
  `PdHtml`; `PdAscii` (made by `tools/mkascii`) is pandoc's
  `toAsciiChar`. `podoc` adds `-t ms`, the default `ms` template
  under `-s`, and `--pdf-engine` (sets the variable, as pandoc does
  when the output is not PDF). `make test` passed under `-O2` and
  `-OC`: 126 checks, among them 16 new `.ms` expected files, three
  for the new cases `ms-features`, `ms-pdf` and `ms-standalone`
  (pandoc's output byte for byte); `blocks.ms`, `inline-basic.ms`,
  `inlines.ms` and `tables.ms` are podoc's, because of highlighting
  and TeX math (docs/user/differences.md), and the rest pandoc's.
  Acceptance: `tools/compare` with `ms` gave 168 of 178 the same, the
  ten that differ being highlighting and math; and all markdown files
  of Lost-Worlds, Galactic-Bounty-Hunters and the cases, each with
  `--pdf-engine=pdfroff`, `--pdf-engine=groff -N --toc`, `-s
  --template=tkb.ms -N --toc --pdf-engine=pdfroff`, `-s
  --template=statement.ms` and `-s --pdf-engine=groff -N --toc
  --toc-depth=2`, gave pandoc's ms byte for byte (330 runs), except
  the same highlighting and math. json and html still compare as
  after Phase 7. Phase 9 next.
- 2026-11-20: Phase 9 done. `PdConTeXt` writes pandoc's ConTeXt:
  escapes and ligatures, `toLabel` references, sections as
  `\startsectionlevel` (unnumbered, unlisted), emphasis and the other
  font commands, `\type` with pandoc's delimiter choice, math, raw
  `context` and `tex`, line breaks with struts, links (`\goto`) and
  autolinks (`\useURL`, numbered from the metadata on), images with
  their dimensions, notes (with `\startbuffer` when they hold code),
  spans and divs with `lang`, `dir` and ids, `refs`, block quotes,
  line blocks, itemize, enumerate (styles, start, stoppers, nesting),
  descriptions, rules, figures, and tables as `xtable`, with column
  spans clipped as pandoc annotates them. Standalone, the context
  fields: `toc`, `placelist`, `layout` from the margins, `context-lang`
  (`fromBCP47`), `papersize` (`a5` -> `A5`), `pdfa`, `context-dir` and
  the rest. `PdShared` takes `StripZeros`, `ShowFl` from `PdHtml`,
  `JoinLines`, `BlocksToInlines` from `PdMs`, `Fixed` (generalized
  from `Fixed1`) and `IsTightList`. `podoc` adds `-t context` and the
  default `context` template under `-s`; `tools/compare` runs every
  format but json also with `-s`, and `make compare` includes
  context. `make test` passed under `-O2` and `-OC`: 81 of 81 cases,
  among them 18 new `.context` expected files, two for the new cases
  `context-features` and `context-standalone`; all are pandoc's
  output byte for byte except `blocks.context`, podoc's because of
  highlighting (docs/user/differences.md). Acceptance: `make compare`
  gave 640 of 658 the same, the 18 that differ being math (html, ms)
  and highlighting (ms, context); and all markdown files of
  Lost-Worlds and Galactic-Bounty-Hunters, each with `-s -H cstyle.tex
  --include-in-header=header-includes.context`, `-s
  --template=tkb.context`, `-s --template=statement.context` and `-s
  --toc -N -V papersize=a4 -M lang=en-US`, gave pandoc's ConTeXt byte
  for byte (112 runs) except the four of `CLAUDE.md`, highlighting.
  The filters these builds use come in Phase 13. Phase 10 next.
- 2026-11-20: Phase 10 done. `PdMdWriter` writes pandoc's markdown
  (pandoc 3.10's default extensions, unwrapped, or with
  `--wrap=preserve` the input's line breaks): escapes where pandoc
  escapes, attributes, every inline (autolinks, reference-free links
  and images, notes, spans, code, math, raw), ATX headings with
  pandoc's identifier checks, fenced and indented code, fenced divs,
  block quotes, the lists with pandoc's markers, indents and
  `<!-- -->` separators, task lists, definition lists, line blocks,
  figures, simple and multiline tables (widths as doclayout's
  `realLength`), the HTML fallback for other tables, and notes at the
  end. Under `-s`: the metadata as a YAML block, the default markdown
  template, `--toc` and `-N`. Reader fixes: a paragraph that is only
  an indented HTML block no longer leaves an empty Plain; C1 controls
  and the soft hyphen have width 0 in tables, in the reader and in
  `PdLayout`. `tools/roundtrip` (in `make test`) writes each case
  named in `test/roundtrip.txt` with `-s --wrap=preserve -t markdown`
  and reads it again; the JSON must be the same. `make test` passed
  under `-O2` and `-OC`: 123 of 123 cases, among them 40 new
  `.markdown` expected files (pandoc's `--wrap=none -t markdown`
  output, byte for byte) and the new case `roundtrip`, and 23 of 23
  round trips. Acceptance: `make compare` gave 831 of 855 the same,
  json and markdown everywhere; the 24 that differ are math (html, ms)
  and highlighting (ms, context). pandoc's `testsuite.txt` and
  `tables.txt` give pandoc's markdown except where the reader does not
  read the `%` title block and raw TeX. On the user's 49 documents the
  round trip gives the same AST for 40; the other 9 read back exactly
  as pandoc's own round trip does (simple tables' alignments, curly
  quotes). For every case, podoc's markdown read back by podoc gives
  what pandoc gives for it, except for raw TeX blocks; where the
  round trip fails it fails in pandoc too
  (docs/user/differences.md). Phase 11 next.
- 2026-11-20: Phase 11 done. `PdOptions` holds the command line (with
  ArgParser) and works out the formats as pandoc 3.10's
  `OutputSettings` and `formatFromFilePaths` do: the input format from
  `-f`/`-r` or the inputs' extensions, the output format from `-t`/`-w`
  or `-o`'s extension (html by default), with pandoc's "Could not
  deduce format" warnings; PDF output from `-o *.pdf` or `-t pdf`, the
  writer and engine as `pdfWriterAndProg` chooses them, standalone,
  and the `pdf-engine` variable set after `pandoc-version`. New
  options: `-f`/`-r`, `--pdf-engine-opt`, `--lua-filter`,
  `-F`/`--filter`. `--wrap` and `--pdf-engine` errors now exit with 6,
  as pandoc's. `podoc.Mod` keeps only running. `make test` passed
  under `-O2` and `-OC`: the new `PdOptionsTest` (35 checks: file
  names, formats from names, PDF writers and engines), 131 of 131
  cases (8 new: errors for PDF from json, `-f rst`, `-f
  markdown+smart`, `--wrap=bad`, `--pdf-engine=xyz`, an unknown and a
  not yet built-in filter, and the mermaid filter ignored) and 23 of
  23 round trips. By hand, against pandoc: the same statuses and
  messages for format deduction (`.zz`, `/dev/null`, `-o x.zz`, `-o
  x.ms`), `markdown+foo` (23), PDF from json and context-with-html
  (4), `--wrap=bad` (6), `--pdf-engine=xyz` and a path (6, podoc
  listing only its engines) and unknown filters (83, podoc's second
  line). `make compare` gave 870 of 927 the same: the 24 differences
  of Phase 10, and 33 from the new cases where podoc deliberately
  differs (docs/user/differences.md). Phase 12 next.
- 2026-11-20: Phase 12 done. `PdInclude` runs for `-F pandoc-include`:
  `!include` and `$include` lines, `incrementSection`, globs (`PdGlob`,
  Python's `glob` and `fnmatch` with natsort's order; its C part,
  `PdGlob.c`, reads directories), recursion relative to the including
  file, the working directory as fallback, metadata merged with the
  outer keys winning, relative image paths rewritten, and cycles ended
  with status 83. The other keys end podoc with 83; unknown keys warn
  as pandoc-include does. `PdHtml` writes headers below level 1 as
  paragraphs, as pandoc. `make test` passed under `-O2` and `-OC`: the
  new `PdGlobTest` (23 matches against Python 3.14's `fnmatchcase`, 7
  orderings against natsort's), 146 of 146 cases (11 new `inc-*`
  cases) and 23 of 23 round trips. Against pandoc with
  pandoc-include 1.4.4: the JSON of the 5 user documents that include
  (Lost-Worlds' 001 and 002, Galactic-Bounty-Hunters' one-shot,
  pre-made characters and villains) is byte for byte pandoc's, and
  their markdown is `pandoc --wrap=none`'s (the `-whole.md`
  acceptance), both models. `inc-glob` (`*`, `**`, `?`, a hidden file,
  natural order, a bracket set) is byte for byte pandoc's. `make
  compare` gave 942 of 1017 the same: 48 of Phase 11's 57 (its
  other 9, `opt-filter-later`'s, now match pandoc), and 27 from `inc-cycle`, `inc-self` and
  `inc-option`, where podoc deliberately differs
  (docs/user/differences.md). Phase 13 next.
- 2026-11-20: Phase 13 done. `PdFilters` runs `subs`,
  `strip-comments`, `general`, `toc-columns` and `combine-docs` in
  place of the user's Lua filters; `-L` added; `tools/subs2yaml`
  converts `substitutions.lua`. `make test` passed under `-O2` and
  `-OC`: 166 of 166 case tests (20 new, from 13 new `filter-*` inputs;
  `opt-filter-later` renamed `filter-subs-missing`) and 23 of 23 round trips. The new
  cases' outputs and messages are pandoc 3.10's, byte for byte, run
  with copies of the user's filters (general's standard-output
  messages moved to standard error), and general's output and
  messages were the same as pandoc's for json, html, ms, context and
  markdown. Acceptance: the Lost-Worlds GNUmakefile's commands (gen.html,
  ms, ctx and digest-ctx for its 12 documents, and the combined
  digest), with the substitutions converted by `tools/subs2yaml`, gave
  49 of 49 outputs byte for byte pandoc's, with the same statuses, under
  both models; podoc wrote nothing on standard error. `FILTERDIR=...
  make compare` gave 1015 of 1134 the same: Phase 12's 75, and 44
  where podoc deliberately differs (`general`'s messages,
  `filter-subs-missing`; docs/user/differences.md). Phase 14 next.
- 2026-11-20: Phase 14 done. `PdRun` runs programs through
  `/bin/sh` and `Platform.System`; `PdPdf` makes PDF with pdfroff,
  groff and context. `make test` passed under `-O2` and `-OC`: the new
  `PdRunTest` (12 checks: quoting, exit statuses, signals, finding
  programs, the temporary directory), 168 of 168 case tests (new:
  `pdf-engine-missing`, `pdf-image-missing`, whose messages and
  statuses are pandoc's) and 23 of 23 round trips. By hand, against
  pandoc 3.10: the same `pdftotext` for pdfroff and groff (with
  `papersize=a4l` and a PDF image), and for context (Unicode dashes
  and quotes, a PNG, an SVG, a missing image); the same messages and
  statuses for a groff failure and a TeX error (43), a missing engine
  (47), and PDF to a terminal (4); `-t pdf -o -` to standard output.
  Acceptance, under both models: Lost-Worlds' 27 PDF targets (12 ctx,
  12 digest-ctx, 2 ms, the combined digest) and Galactic-Bounty-Hunters'
  6 (ctx, the one-shot with its JPEG and SVG maps) gave `pdftotext`
  output the same as pandoc's; podoc's standard error had only groff's
  own warnings, which pandoc's has too. No temporary directories were
  left. `FILTERDIR=... make compare` gave 1037 of 1152 the same.
  Phase 15 next.
- 2026-11-20: Phase 15 done; the proof of concept is finished. podoc
  built, and `make test` passed under `-O2` and `-OC` (the unit
  tests, 168 of 168 case tests, 23 of 23 round trips), on FreeBSD 15.1 and NetBSD 11.0, amd64, with poc 0.15.0, as on
  Fedora. On NetBSD, `--pdf-engine=groff` failed with the base
  groff 1.19.2 (`invalid option -- k`, status 43) and `pdfroff` was not
  found (47). `make install` and `make uninstall` checked with a
  `DESTDIR` and `PREFIX=/usr/local`. docs/user/podoc.md written; README
  and AGENTS.md updated.
- 2026-11-20: podoc on NetBSD 11.0, i386, the first 32-bit
  machine, with poc 0.15.0 and pkgsrc's groff 1.24.1 in
  `/usr/pkg/bin` (the base groff 1.19.2 in `/usr/bin` comes first on
  its PATH, so `/usr/pkg/bin` was put first). ArgParser, Ropes and
  pounicode installed there; podoc built, and `make test` passed under
  `-O2` and `-OC` (168 of 168 case tests, 23 of 23 round trips).
  `--pdf-engine=groff` made 14 PDFs (ms-features, ms-pdf,
  ms-standalone, inlines, lists and tables with `-s -N --toc`, and
  ms-features with `-V papersize=a4l`, under each model), all with
  status 0; `-O2` and `-OC` gave the same `pdftotext`, and its words
  were the same as those of podoc's PDFs made on Fedora with groff
  1.23.0. Only the layout differed: pkgsrc's groff defaults to A4,
  and 1.24 spaces table-of-contents leaders differently; it also warns
  that font `C` is deprecated and of an unbalanced `.RE`. pkgsrc's
  groff has no `pdfroff`, so `--pdf-engine=pdfroff` there ends with 47.
  Found on the way: display math that pandoc cannot convert to `eqn`
  is written as `.RS 3`, the TeX, then `.RE` with the following text
  on the same line, which groff drops; podoc, which never converts
  math, always writes this fallback, byte for byte pandoc's, so the
  text after display math is lost in ms PDF as in pandoc's. Left as
  pandoc does it; the user's documents use no display math.
- 2026-11-20: podoc on another NetBSD 11.0 host, amd64, and the first OpenBSD host
  (OpenBSD 7.9, i386, the first OpenBSD), after upgrading both to poc
  0.15.0 and rebuilding their installed libraries with it (on the first OpenBSD host,
  pofltk needs `FLTK_CONFIG=<FLTK 1.4.5's fltk-config>`,
  since the `fltk-config` on its PATH is OpenBSD's FLTK 1.3.9).
  pounicode installed on both; podoc built from a clean `git archive`,
  and `make test` passed under `-O2` and `-OC` on each (382 `ok`
  lines, no `FAIL`, 23 of 23 round trips). PDF output was not tried there.
- 2026-11-20: PDF output on the first OpenBSD host and the first NetBSD host. podoc built from a
  clean `git archive` under both models; each document of the ms test
  cases made with `--pdf-engine=pdfroff` and `--pdf-engine=groff`; the
  `-O2` and `-OC` PDFs were the same, and no temporary directories were
  left.
  - the first OpenBSD host, groff 1.22.4 (OpenBSD package): 26 of 26 runs ended with
    status 0. Against podoc's PDFs on Fedora (groff 1.23.0), 12 of 24
    have the same words; the other 12 (`-s -N --toc`) differ only in
    the contents page's number, "1" for 1.22.4, "i" for 1.23.0.
    Warnings: an unbalanced `RE` (the display-math fallback) and
    missing glyphs U+2610, U+2612 and U+2082. `-t context` ends with
    47: no ConTeXt there.
  - the first NetBSD host, base groff 1.19.2: `groff` ends with 43 (`invalid option
    -- k`), `pdfroff` and `context` with 47 (pkgsrc's tex-context has
    `mtxrun` but no `context`). Its groff 1.23.0 under
    that directory is broken: `preconv` cannot find
    `libiconv.so.2`; `groff` ends with 43 and `pdfroff` makes empty
    PDFs.
  - groff 1.25.0 on both (configure found Ghostscript, 10.08.0 on
    the first NetBSD host, 10.07.1 on the first OpenBSD host): `--pdf-engine=groff`, 14 of 14 runs
    ended with status 0 on each host, and `-V papersize=a4l` gives A4.
    inlines, lists and tables have Fedora's words. But in ms-features,
    ms-pdf and ms-standalone each heading is followed by a stray line,
    `.pdfbookmark "1" "Plain heading" Plain heading Plain heading`:
    1.25's `s.tmac` diverts the heading (`box @NHpdf`) and makes the
    bookmark itself, so the `.pdfhref O` pandoc and podoc put after
    the heading text runs inside the diversion and is printed. pandoc
    3.10's ms has the same `.pdfhref O`. Fixed by decision 9's `.br`,
    below.
  - groff 1.25.0 does not ship `pdfroff` or `pdfmark.tmac` (its NEWS:
    the pdfmark package is now maintained separately, as
    groff-pdfmark; 1.24.2, below, does not ship them either). The first NetBSD host: `pdfroff` ends with 47. The first OpenBSD host: 1.22.4's
    `/usr/local/bin/pdfroff` is found instead, cannot load `pdfmark`
    with 1.25's troff, exits 0 and leaves an empty PDF, which podoc
    cannot tell from a good one.
  - `groff -ms -Tutf8` on podoc's standalone ms-features ran over two
    minutes on the first NetBSD host without finishing; podoc does not use `-Tutf8`.
- 2026-11-20: groff 1.24.2 (its own `bin`
  first in the PATH) on Fedora, the first NetBSD host and the first OpenBSD host, with the same runs
  as for 1.25.0 (podoc from a clean `git archive`, both models).
  - `--pdf-engine=groff`: 14 of 14 runs ended with status 0 on each
    host. All 12 PDFs on each have the same words as podoc's on Fedora
    with groff 1.23.0, the contents page numbered "i"; no stray
    `.pdfbookmark` line, so that problem is new in 1.25. The bookmarks
    are made (checked with `mutool show ... outline` on Fedora's ms-pdf),
    and better than 1.23.0's: "H₂O" and the curly quotes are kept.
    `-O2` and `-OC` gave the same PDFs; `-V papersize=a4l` gives A4; no
    temporary directories left. Warnings as with 1.23.0: an unbalanced
    `.RE`, U+2610 and U+2612 undefined, font name `C` deprecated.
  - 1.24.2 has no `pdfroff` either: the pdfmark package left groff
    in 1.24, not 1.25. The first NetBSD host: `--pdf-engine=pdfroff` ends with 47.
    Fedora and the first OpenBSD host: an older `pdfroff` later in the PATH (1.23.0's,
    1.22.4's) cannot load `pdfmark` with 1.24.2's troff, exits 0 and
    leaves an empty 2.4 KB PDF (12 of 24 runs on each).
  - So the stray heading line is new in groff 1.25.
- 2026-11-20: the `.br` of decision 9. On Fedora, groff 1.25.0 by hand
  on ms-pdf's ms: without `-r PDFFEAT=1` (which podoc does not pass;
  1.25's NEWS calls ms's own PDF features opt-in for now), podoc's
  ms as it was gave no bookmarks at all and the stray lines; with the
  `.br`, podoc's bookmarks, correct titles, internal links and their
  targets, and no stray lines; with `-r PDFFEAT=1` each heading gets
  two bookmarks, ms's and podoc's. Moving the `.pdfhref` lines before
  `.SH` instead left a stray line and lost the second bookmark.
  `make test` passed under both models (382 `ok`, no `FAIL`, 23 of 23
  round trips; ms-pdf.ms and ms-standalone.ms gained their `.br`).
  Then the PDF runs (6 documents, `pdfroff` and `groff`, `-O2` and
  `-OC`) from the working tree on Fedora, the first NetBSD host and the first OpenBSD host, each with
  groff 1.23.0, 1.24.2 and 1.25.0 first in the PATH:
  - 1.23.0, both engines, all hosts: every run ended with status 0;
    all 12 `-OC` PDFs on the first NetBSD host and the first OpenBSD host have the same words as
    Fedora's, with bookmarks. (the first NetBSD host's 1.23.0 works now; it did not
    earlier today.)
  - `--pdf-engine=groff` with 1.24.2 and 1.25.0, all hosts: every run
    ended with status 0; no stray lines; ms-pdf and ms-standalone have
    their bookmarks (H₂O and curly quotes kept). 1.24.2 has 1.23.0's
    words; 1.25.0 differs only in ms-features, ms-pdf and ms-standalone,
    where a footnote mark in an `.IP` label is 3, where 1.23.0 and
    1.24.2 say 4 (1.25.0's is the right number).
  - `--pdf-engine=pdfroff` with 1.24.2 and 1.25.0: 47 on the first NetBSD host; on
    Fedora and the first OpenBSD host the older `pdfroff` exits 0 and leaves 6 empty
    PDFs of 12, as before.
  - `-O2` and `-OC` gave the same words everywhere; no temporary
    directories left.
- 2026-11-20: a reStructuredText document through markdown. The
  Minimal OpenD6 SRD (`RPG/Mini-Six/SRD`, 5,090 lines of
  reST, raw ms and ConTeXt blocks, grid and simple tables, line
  blocks) translated with `pandoc -s -r rst -w markdown-grid_tables
  --columns=110` (grid tables become multiline tables; the wider
  columns keep a 107-column grid table's proportions). podoc's JSON
  from it is byte for byte pandoc 3.10's. Its makefile's
  `.stmt.ms.pdf` options with `-r markdown` (template `statement`,
  `-L general.lua`, `--pdf-engine-opt=-P-p8.5i,5.5i`), with groff
  1.23.0 on Fedora, made 83 pages, as the existing PDF (pandoc from the
  reST, groff 1.23.0) has; `pdftotext` gives the same text but one
  quote (the source's `”Contributors”`, which the translation makes
  `“Contributors”`). At 50 dpi 75 pages are pixel-identical; 6 differ
  in a few table column widths (a multiline table's widths come from
  its dashes, and cannot hold reST's exact widths or `:widths:`), one
  in the quote, one (66) in a sentence space. pandoc's `--wrap=none`
  ms from the same markdown is byte for byte podoc's; its default
  wrapping ends a line after `Speck!”`, where groff adds sentence
  space, which is page 66's difference. The SRD's files were not
  changed.
- 2026-11-20: the SRD's markdown on the first OpenBSD host and the first NetBSD host, with groff
  1.25.0 first in the PATH, and on Fedora the same way: a clean archive
  of HEAD, `gmake build/OC/podoc`, then the `.stmt.ms.pdf` options.
  Every build and podoc run ended with status 0; each PDF has 83
  pages and 301 bookmarks and no stray lines, and the three give the
  same `pdftotext` text. Against Fedora's groff 1.23.0 PDF, 1.25.0
  repeats a word in each of three headings that wrap to a second
  line ("Minimal OpenD6 OpenD6 &", "Ideas? Ideas?", "from from").
  That is groff 1.25.0's ms: `.nr LL 3i`, an `.SH 1` (or `.NH 1`)
  with "Converting Between Minimal OpenD6 & Traditional OpenD6", and
  `.LP` give, with no podoc output and no template, a spaced-out
  first line and "Traditional Traditional OpenD6", under `-Tpdf` and
  `-Tps`; 1.23.0 and 1.24.2 set it correctly. Its `.SH` and `.NH`
  box the heading and end the box with a trap one line down
  (`dt 1v @NH-end`), which springs while the second line is being
  filled. pandoc's ms is hit the same way; podoc does nothing about
  it. The template's `.special S Symbola` fails under 1.25.0 on all
  three hosts (Symbola is installed only for Fedora's 1.23.0); it does
  no harm, as the 1.23.0 PDF uses only Palatino and Symbol. 1.25.0's
  tables are also a little narrower in places. Temporary directories
  removed on all three hosts.
- 2026-11-20: the same heading on Fedora under groff 1.25.0's terminal
  devices. `-Tascii`, `-Tutf8` and `-Tlatin1` all give "Converting
  Between Minimal", then a spaced-out "OpenD6 OpenD6 & Traditional",
  then "OpenD6" on a third line; 1.24.2 gives "Converting Between
  Minimal" and "OpenD6 & Traditional OpenD6". The wider characters
  break the first line sooner than under `-Tpdf`, so the repeated
  word is a different one, but it is again the word at the start of
  the second line. So the bug is in ms, not in a device.
- 2026-11-20: the SRD's markdown on Fedora, the first OpenBSD host and the first NetBSD host with
  groff 1.24.2 first in the PATH, built as for 1.25.0. Every build
  and podoc run ended with status 0; each PDF has 83 pages and 301
  bookmarks, and the three PDFs are the same. Against Fedora's groff
  1.23.0 PDF the words are the same (no repeated heading words), and
  every word but the page number is within 0.02 pt of its place
  (`pdftotext -bbox`), so lines and pages break the same. The page
  number sets 12 pt (one vee) higher on every page: 1.24's ms
  subtracts one vee from the footer trap that `FM` gives (its NEWS);
  `statement.ms` sets `FM` to 0.75i. 1.24.2's gropdf subsets the
  fonts (209 KB against 737 KB), so `pdftotext` splits "−5" into two
  words on seven pages and spaces the scale table's columns
  differently, though the glyphs have not moved. The Symbola error is
  as under 1.25.0. Temporary directories removed on all three hosts.
- 2026-11-20: Phase 16.1 done. `-t plain` and `-s` with pandoc
  3.10's `default.plain` (`PdOptions`, `podoc`, `PdDefaults` through
  `tools/mktemplates`). `PdMdWriter` has a plain mode (`SetPlain`)
  that follows each `PlainText` branch of pandoc's markdown writer:
  Str unescaped; emphasis, strong, underline and spans as their
  contents; small caps in capitals, notes inside them too; curly
  quotes; code as its text; superscripts and subscripts in Unicode
  where every inline converts, else the rendered text through
  `toSuperscript`, else `^(...)` or `_(...)`; links as their text or
  autolinks as the URL; images as `[alt]`; notes `[n]`; headings,
  divs and figures with attributes as their contents; code blocks
  indented; block quotes indented two spaces; line blocks as their
  lines; definitions indented two spaces; raw content kept only for
  `plain`; no task-list boxes; `Plain []` as the list separator; the
  title, authors and date as the title block; a final `refs` div
  kept. pandoc 3.10 gives no warning for dropped raw content (it is
  INFO), so podoc gives none. TeX math is written as texmath's
  fallback, `$...$` and `$$...$$`: none of the user's documents has
  math, so no subset of texmath was ported (docs/user/differences.md).
  Tables pandoc writes as grid tables are `[TABLE]` until 16.3.
  `make test` passed under `-O2` and `-OC`: 212 case tests (44 new
  `.plain` files: pandoc's `--wrap=none -t plain` output for the 41
  markdown-writer cases whose output is the same, podoc's for the
  three with TeX math; a new `plain-features` case, `-s`, the same
  as pandoc's; and `filter-general-plain`, whose body is pandoc's,
  its filter messages on standard error) and 23 round trips. `make
  compare` with `plain` (now in `COMPARE_FORMATS`): all 98
  comparisons of the user's documents the same; the case differences
  are TeX math and the known filter, include and option cases.
  pandoc's `test/testsuite.txt` by hand: the same but for the `%`
  title block and the raw TeX table, which podoc's reader does not
  read, and math; it was not added as a case. `--wrap=preserve` the
  same as pandoc's on `plain-features`. There is no `tools/mkcase`.
  Phase 16.2 next.
- 2026-11-20: Phase 16.2 done. `PdGridTable` follows the
  `gridtables` package (the character grid, `toCharGrid` with a
  zero-width character absorbing the next, the outline, `=` header
  and footer separators, `:` alignments, row and column spans) and
  `PdMarkdown` pandoc's `Parsing/GridTable.hs` (cells parsed as
  blocks, widths from the dashes against 72 columns, captions,
  indented tables). Character widths for all tables are now
  doclayout 0.5.0.3's (`PdWidth`, written by the new `tools/mkwidth`
  from doclayout's `unicodeWidth.inc` with `updateMatchStateNarrow`'s
  shortcut ranges laid over it: 797 ranges; the shortcuts differ from
  the table on 22 characters), with a combining character first in a
  cell counting 1 as in `realLength`. `grid_tables` is the one
  extension `-f markdown±grid_tables` turns on or off (`PdOptions`);
  every other one still ends podoc with 23. A table's lookahead
  (`TableAt`) now restores header identifiers and implicit header
  keys, which cells had registered twice. The ms writer now places
  spanned cells as pandoc's `toLegacyTable` does (`PdShared.LegacyRows`,
  `placeCutCells`), for 16.3's writers too. Two reader fixes from
  pandoc's `many1Till`, found through the SRD's tables: `$$$` is text,
  not math, and `"""`, `'''`, `""a"` and the like give pandoc's
  quotes. New cases: `grid-tables` (samples of its own and the grid tables of
  pandoc's `test/markdown-reader-more.txt`; `.json` pandoc's, `.html`,
  `.ms` and `.context` the same as pandoc's `--wrap=none`),
  `grid-tables-off`, `opt-from-ext2`, `math-dollars` and
  `quotes-empty`. `make test` passed under `-O2` and `-OC`: 220 case
  tests and 23 round trips. The 8 `test/command/*.md` with grid tables
  that podoc reads: JSON the same as pandoc's, byte for byte, both
  models. `make compare`: the same 193 differences as before the width
  change. Acceptance: `pandoc -r rst -w markdown` writes the Minimal
  OpenD6 SRD's tables as multiline tables at both 72 and 110 columns,
  so its JSON (the same as pandoc's on both models) has no grid
  tables; the SRD's 12 grid tables were taken from the reST into a
  markdown file instead, and give pandoc's JSON byte for byte on both
  models. Phase 16.3 next.
- 2026-11-20: Phase 16.3 done. `PdMdWriter` writes grid tables
  (pandoc's `gridTable`: `GridSection`, `AddDummies`, `RedoWidths`,
  `FormatBorder`, `FormatRow`) and pipe tables (`PipeTable`), choosing
  among simple, multiline, grid, pipe, HTML and `[TABLE]` in pandoc's
  order. A row of empty cells is now one line, as in doclayout, in
  multiline and simple tables too. Checked against `pandoc --wrap=none`,
  byte for byte, under both models, in markdown and plain:
  `test/cases/grid-tables.md`, a grid table with an empty row and a
  footer, pandoc's `test/tables.markdown`, and pipe-table input of 10
  columns (which pandoc writes as simple and multiline tables). The
  markdown round trip gives the same JSON as pandoc's own round trip on
  all of them; neither is exact (pipe tables' default alignments
  become left, column widths change). pandoc's markdown reader never
  gives a table whose writer output is a pipe table (a grid table's
  lone Paras become Plain, `plainify`, when every cell is empty or a
  lone Para (see 2026-11-23); other tables' cells are Plain), so `PipeTable` is unreachable from podoc's input; it was
  checked with a scratch build without `plainify`, against
  `pandoc -f json` on that build's JSON: alignments, a caption, `\|`
  in a cell, a headless table, dashes from relative widths past 72
  columns, both models, the same byte for byte. The approximate pipe
  table for spans without raw HTML went to Later. New cases:
  `pipe-tables`, `grid-tables-foot`; `grid-tables` gained `.markdown`
  and `.plain`. `make test` passed under `-O2` and `-OC`: 228 case
  tests and 23 round trips. `make compare`, run with the podoc of HEAD
  (a12d530) and with this one on the same inputs: 218 and 210
  differences of 1507; the 8 fewer are the grid tables in markdown and
  plain, and none is new. (The 193 recorded for 16.2 was counted
  before inputs added since.)
- 2026-11-20: Phase 16.4 done. `-t plain+gutenberg`: emphasis between
  underscores, strong and level-1 headings in capitals (the writer's
  existing upper-case mapping, as for small caps, walking into notes),
  level-1 headings with three blank lines before and two after,
  level-2 headings with two before. `PdOptions` splits `-t` into the
  format and its extensions: `plain` takes `gutenberg`, `markdown`
  takes it without effect, every other writer and every other writer
  extension ends podoc with 23 (pandoc's message for `gutenberg`,
  podoc's for others); `-f markdown+gutenberg` is accepted. Fixed a
  16.2 bug: an extension both enabled and disabled is on, whatever the
  order, as pandoc's `(default \ disabled) ∪ enabled` (it was the
  last one). Checked against pandoc 3.10, byte for byte, under both
  models: `plain+gutenberg` with and without `-s`,
  `markdown+gutenberg`, `plain-gutenberg`, `plain+gutenberg-gutenberg`
  and the reverse; exit statuses and messages for `html`, `html5`,
  `ms`, `context` and `json` `+gutenberg` (23), `foo+gutenberg` (22),
  `ms+gutenberg -o x.pdf` (23), `plain+gutenberg -o x.pdf` (4), and
  the three orders of `grid_tables`. New cases: `gutenberg`,
  `gutenberg-markdown`, `gutenberg-html`, `opt-from-ext3`. `make test`
  passed under `-O2` and `-OC`: 232 case tests and 23 round trips.
  Phase 17.1 next.
- 2026-11-20: Phase 17.1 done. `--columns` (`PdOptions`; 72 by
  default; exit 6 with pandoc's message for a value that is not a
  number greater than 0, spaces around it allowed). `-t plain` with
  `--wrap=auto` wraps at it. `--columns` is also the reader's
  `readerColumns`, as in pandoc: it sets the relative widths of
  multiline, simple, pipe and grid tables, so the JSON changes with it
  (checked against pandoc at 10, 30, 50 and 100 columns). In the
  writer: table widths from `--columns`; cells laid out as doclayout's
  `block` does (rendered at the column width, then chopped,
  `PdLayout.Chop`); multiline and simple tables' widths from the
  cells' minimal widths when wrapping (`PdLayout.Offset`, `MinOffset`)
  and grid tables' as `gridTable` (`RedoWidths`); pandoc's
  `avoidBadWraps` (`PdLayout.AvoidBadWraps`, with
  `isOrderedListMarker` in list items); attributes' parts separated
  by breaking spaces, as `attrsToMarkdown`'s `hsep`; a table row's
  missing lines not padded. Checked against pandoc 3.10, byte for
  byte, `-t plain` at 10, 20, 30, 72 and 100 columns, with
  `--wrap=none` and `--wrap=preserve`, and `plain+gutenberg` at 72 and
  30, on every case without format or wrap arguments and pandoc's
  `testsuite.txt` and `tables.markdown`: the same but for math (as
  recorded) and, in `testsuite.txt`, the `%` title block and raw TeX
  the reader does not read. On the user's 54 markdown documents, at
  40, 72 and 100 columns, under `-O2` and `-OC`: all the same. Long
  words, URLs, East Asian text, nested lists and quotes, definition
  lists, notes, pipe tables, line breaks and code at 72, 25 and 12
  columns: the same. `PdLayoutTest` gained `Offset`, `MinOffset`,
  `Chop` and `AvoidBadWraps` tests, their expected output computed
  with pandoc's `pandoc.layout` (doclayout). The 17 `plain` cases
  without `--wrap` now expect wrapped output, each checked against
  pandoc with its arguments first; new cases `plain-wrap`,
  `plain-columns` (12 columns) and `columns-error`. `-t markdown` is
  not wrapped yet. `make test` passed under `-O2` and `-OC`: 235
  case tests and 23 round trips. `tools/compare` now runs podoc with
  `--wrap=none` too, as it runs pandoc, now that wrapping is podoc's
  default. `make compare` (with an 8G memory cap: pandoc-include's
  endless recursion on `inc-cycle` passes 4G within its 10 seconds,
  and the scope is killed): 1374 of 1584 the same; with HEAD's podoc,
  1352, its 22 extra differences all `--columns` cases; no new
  difference. Phase 17.2 next.
- 2026-11-20: Phase 17.2 done, and with it Phase 17. `-t markdown`
  wraps at `--columns` under `--wrap=auto`, the default (`podoc.Mod`
  passes it to `PdMdWriter.SetWrapping`; the writer needed nothing
  more). Checked against pandoc 3.10, byte for byte: every case
  through `tools/compare` changed to wrap, at 72 and 40 columns (the
  same differences as unwrapped, all earlier ones: filters pandoc
  does not find, `-f` extensions); a file of markdown-only constructs
  (YAML metadata, heading, span, code, image and div attributes,
  notes, line blocks, quotes, definition lists, bad wraps, rules,
  reference links) at 12, 20, 30, 50, 72 and 100 columns, with and
  without `-s`, and with `--wrap=preserve`; pandoc's `tables.markdown`
  at 72 and 20; `testsuite.txt`, the same but for the `%` title block
  and raw TeX the reader does not read. On the user's 54 markdown
  documents at 40, 72 and 100 columns, with and without `-s`: 324
  runs each under `-O2` and `-OC`, all the same, so the `-whole.md`
  targets come out as pandoc writes them. The 18 `markdown` cases
  without `--wrap` now expect wrapped output, each checked against
  pandoc with its arguments first (`filter-general-markdown`: the same
  but for `general.lua`'s messages, as before); `plain-wrap` and
  `plain-columns` gained `markdown` expected files, the same as
  pandoc's. `tools/roundtrip` also writes each case wrapped at 20
  columns and checks that, read and written with `--wrap=none`, it is
  the case written with `--wrap=none`: all 23 pass; at 8 and 10
  columns, all but `roundtrip`, whose task list item's `[x]` wraps
  away from its marker and reads back as text, in pandoc too
  (recorded in docs/user/differences.md). `make test` passed
  under `-O2` and `-OC`: 237 case tests and 23 round trips.
- 2026-11-20: Phase 18.1 done. `-t ms` wraps at `--columns` under
  `--wrap=auto` (`PdMs.SetWidth`, set by `podoc.Mod`; the writer's
  `afterBreak "\\&"` and `nowrap`s were already pandoc's). Checked
  against pandoc 3.10: every case through `tools/compare` changed to
  wrap, at 72 and 30 columns: 236 of 288 the same, the same
  differences as unwrapped. A file of ms edge cases (lines that would
  start with `.` or `'`, title, authors and abstract, a heading,
  inlines, links, notes, a quote, lists, a definition list, a line
  block, a table, a figure, a hard break, a rule) at 10, 20, 30, 50, 72 and 100 columns, plain,
  with `-s`, with `--toc -N -s`, with `--wrap=preserve` and with
  `--pdf-engine=groff -s`: the same but for the documented `.br`
  after a heading. `tables.markdown` at 20 and 72, plain, `-s` and
  `--wrap=preserve`: the same; `testsuite.txt`: the known differences
  only (the `%` title block, now wrapped too; eqn math; raw TeX). The
  user's 54 documents at 40, 72 and 100 columns, with and without
  `-s`, under `-O2` and `-OC`: 648 runs, all the same but the 12 of
  Galactic-Bounty-Hunters' CLAUDE.md, whose difference is highlighted
  code, as unwrapped. The six `ms` cases whose expected files changed
  were checked against pandoc with their arguments first (the
  differences: highlighting, eqn math, the `.br`, `general.lua`'s
  messages); `plain-wrap` and `plain-columns` gained `ms` expected
  files, the same as pandoc's. A wrapped document (`plain-columns`,
  `--columns=20 -s --toc -N`) makes PDFs through `pdfroff` and
  `groff -Tpdf`, with the same words as unwrapped. Found on the way,
  as in pandoc: display math that is not converted to eqn ends with
  `.RE` and the next text on the same line (`.RE and more`), so groff
  drops that text; podoc does as pandoc does. `make test` passed under
  `-O2` and `-OC`: 239 case tests and 23 round trips. `make compare`:
  1374 of 1584 the same, as before; the `ms` differences are the
  unwrapped ones.
- 2026-11-20: Phase 18.2 done, and with it Phase 18. `-t context`
  wraps at `--columns` under `--wrap=auto` (`PdConTeXt.SetWidth`,
  set by `podoc.Mod`; pandoc's ConTeXt writer keeps nothing from
  wrapping). Checked against pandoc 3.10: the ms edge-case file of
  18.1 at 10, 20, 30, 50, 72 and 100 columns, plain, with `-s`, with
  `--toc -N -s` and with `--wrap=preserve`: all the same.
  `tables.markdown` at 20 and 72, plain, `-s` and `--wrap=preserve`:
  the same; `testsuite.txt`: the known differences only (the `%`
  title block and raw TeX, now wrapped). The user's 54 documents at
  40, 72 and 100 columns, with and without `-s`, under `-O2` and
  `-OC`: 648 runs, all the same but the 12 of Galactic-Bounty-Hunters'
  CLAUDE.md (highlighted code, as unwrapped) and 8 at 40 columns, of
  `galactic_bounty_hunters_one_shot.md` and its `-whole.md`: a
  heading starting `🏛️` (U+1F3DB U+FE0F) wraps one word later,
  because `PdWidth` counts the emoji and its variation selector as
  one column where doclayout counts two (the emoji-sequence entry in
  "Later"; recorded in docs/user/differences.md). The 16 `context`
  cases whose expected files changed were checked against pandoc with
  their arguments first: the same, but for `filter-general-context`
  (`general.lua`'s messages, as before) and `filter-combine`, whose
  filters pandoc does not find here; its wrapped output has the
  expected file's words. `plain-wrap` and `plain-columns` gained
  `context` expected files, the same as pandoc's. The edge file makes
  PDFs through `context` wrapped (`--columns=20 -s --toc -N`) and
  unwrapped, with the same words; as in pandoc, the wrapped line
  block's lines break in the PDF too, since `\startlines` keeps line
  breaks (the user's documents have no line blocks). `make test`
  passed under `-O2` and `-OC`: 241 case tests and 23 round trips.
  `make compare`: 1374 of 1584 the same, the same differences as
  before.
- 2026-11-20: Phase 18.3 done. `PdWidth` joins emoji sequences as
  doclayout's `realLength` does (`PdWidth.State`, generated by
  `tools/mkwidth` from doclayout 0.5.0.3 and emojis 0.1.5, the
  versions pandoc 3.10 was built with: 1438 emoji start characters,
  the keycap bases `#`, `*` and `0`..`9` among them), used for
  `PdLayout`'s widths, the reader's table widths and the grid table
  reader's grid width; the character ranges are unchanged. Checked
  against pandoc 3.10, under `-O2` and `-OC`: a file of 30 sequences
  (emoji with U+FE0F, skin tones, ZWJ sequences, keycaps, flags,
  each modifier alone, after a letter and at a line's start) in
  paragraphs, pipe and simple tables, as `json`, `context`,
  `markdown`, `plain` and `ms` at 20, 40 and 72 columns: all 30 runs
  the same; grid tables with sequences in their cells, in all five
  formats: the same (before, the grid of one was a column wider
  than pandoc's). The user's 54 documents as `context`, `ms`,
  `markdown` and `plain` at 40, 72 and 100 columns, with and without
  `-s`: 1296 runs per model, all the same but the 12 of
  Galactic-Bounty-Hunters' CLAUDE.md (highlighted code); the one-shot
  heading's difference is gone. New: `PdWidthTest` (19 widths, by
  doclayout's rules) and the case `emoji-widths` (`--columns=40`,
  expected files pandoc's, the same as podoc's). `make test` passed
  under `-O2` and `-OC`: 246 case tests and 23 round trips.
  `make compare`: 1385 of 1595 the same, the 11 new comparisons all
  the same and the differences as before.
- 2026-11-20: research on reading reStructuredText,
  docs/research/rst-implementation.md; the user's decisions 18 to 22.
  The JSON writer now writes U+0008 and U+000C as `\u0008` and
  `\u000c`, as pandoc's aeson does, where it wrote `\b` and `\f`
  (found by reading the user's rST, translated to markdown, in podoc
  and pandoc: two files with form feeds). New case `json-control-chars`
  (expected JSON pandoc's). `make test` passed under `-O2` and `-OC`:
  247 case tests and 23 round trips.
- 2026-11-20: performance fixes found by comparing podoc with pandoc
  on pandoc 3.10's `MANUAL.txt` repeated 1 to 40 times (300 KB to
  12 MB), on Fedora.
  - `PdLayout.Chomp` recursed once per part down a document's right
    spine and overflowed the 8 MB stack: `-t ms`, `context` and
    `markdown` crashed (SIGSEGV) from ×4 on. `Chomp` and
    `RemoveFinalNl` are now loops with an explicit stack, and
    `MapText`, `AllText` and `HasNewlines` work on `Unfold`'s parts.
    All five writers now run at ×10 under `-O2` and `-OC`.
  - The reader looked header identifiers and reference keys up in
    linear lists with `Ropes.Equal`, which allocates on every call:
    quadratic time, most of it in the collector. Now they go through
    hash tables (`Ropes.Hash`, 4096 buckets). The lists are kept, so
    that `TableAt` can still undo a table's identifiers, and the hash
    tables are undone with them. `-t json` at ×10 went from 2.41 s to
    0.30 s; ×40 takes 1.53 s; the collector's share is 45-52% from ×1
    to ×40, no longer growing.
  - What first looked like the collector slowing was this, not poc.
  - Output was the same before and after: JSON at ×1, ×4 and ×10;
    `ms`, `context` and `markdown` at ×1 and ×2 (the old build crashed
    at ×4); `plain` and `html` at ×4.
  - New in `PdLayoutTest`: right and left spines of 1,000,000 parts
    through `Chomp`, `RemoveFinalNl`, `MapText`, `AllText` and
    `HasNewlines`; the old `PdLayout` fails it with SIGSEGV.
  - `make test` passed under `-O2` and `-OC`, 23 round trips.
    `make compare`: 1396 of 1606 the same; 210 differ, as many as
    before.
- 2026-11-20: the layout writers' memory use fixed; see
  `docs/developer/memory-use-problem.md`.
  - `Chomp` and `RemoveFinalNl` keep the nodes they don't change;
    `Doc` nodes are smaller and the breaks shared; `PdLayout` renders
    as it walks the tree, with no flattened copy; `PdMs.EscapeStr` and
    `Literal` no longer copy words that need no change; without a
    template, ms, ConTeXt, markdown and plain lay the body out a block
    at a time (`PdLayout.Open`, `Put`, `PutAbove`, `Close`).
  - The markdown writer's header identifiers (`Used`, `Use`) are a
    hash table, not a linear list: markdown and plain at ×40 went
    from 15 s to 2.8 s.
  - MANUAL ×10, `-OC`: ms 453 to 140 MB peak RSS, ConTeXt 341 to
    142 MB, markdown 367 to 140 MB, plain 364 to 140 MB, each about
    twice as fast. At ×40 every writer finishes, within 550 MB; ms and
    markdown used to run out of the 1 GB heap.
  - Output unchanged: the build before these changes against the new
    one on 35,910 runs (test/cases, pandoc's testsuite, tables,
    `MANUAL.txt` and test/command, Lost-Worlds and
    Galactic-Bounty-Hunters; ms, context, markdown, plain, gfm and
    commonmark; `--wrap=none`, `auto`, `preserve`, `auto
    --columns=30` and `-s`), byte for byte: none differed.
  - `make test` passed under `-O2` and `-OC`: 540 ok, 0 FAIL, 23
    round trips. `tools/bench convert` rerun; its results are in
    `docs/developer/performance.md`.
- 2026-11-20: Phase 21, images in ms output (decision 23), planned.
  podoc's ms output for `.pdf`, `.svg` with a width, `.png` and
  `.eps` images was checked identical to pandoc 3.10's; neither
  converts images for ms. img2pdf, magick and gm compared on a JPEG
  and two PNGs (Phase 21).
- 2026-11-20: With a template (`-s`), the ms, ConTeXt, markdown and
  plain writers lay the body out a block at a time too.
  - `PdTemplate.Slot` finds a template's one top-level `$body$`. It
    must have no pipes, `body` must be used nowhere else, and nothing
    after it may nest. `RenderBefore` and `RenderAfter` render the
    parts either side of it.
  - `PdLayout.OpenWhole` writes what `Write` writes, unchomped.
    `BeginSlot` and `EndSlot` take the body's blocks as one value with
    its final new line removed.
  - Some fields depend on writing the body: ms `has-inline-math`, and
    ConTeXt `csl-refs` and `csl-hanging-indent`. The writer guesses
    them from a walk of the AST and holds the output in memory (text,
    not a `Doc`). If a guess proves wrong, the output is discarded and
    the body is built whole, as before: math in an image's alt text,
    for one, is not math the ms writer writes.
  - Any other case also builds the body whole, as before: no
    top-level `$body$`, or `body` set by `-V` or the metadata.
  - MANUAL ×10, `-s --wrap=none`, `-OC`, peak RSS from HEAD (1d71259)
    to now:
    - ms: 221 to 144 MB;
    - ConTeXt: 196 to 149 MB;
    - markdown: 255 to 140 MB;
    - plain: 194 to 140 MB.
    Each is also 0.1–0.2 s faster.
  - Output unchanged: 1d71259 against the new build on 186,960 runs,
    byte for byte (stdout, stderr and exit status); none differed.
    - Inputs: test/cases, pandoc's testsuite, tables, `MANUAL.txt`
      and test/command, Lost-Worlds and Galactic-Bounty-Hunters, and
      edge cases (an empty file, math in metadata or alt text, a
      `refs` Div, `body` in the metadata).
    - Formats: ms, context, markdown, plain, gfm and commonmark.
    - Templates: the default, at four wrap settings; nine edge-case
      templates (`$body$` first, inline, in a conditional, with a
      pipe, before a nested part, before and after blank lines, and
      around the guessed fields); `-V body=`; the user's ms and
      ConTeXt templates.
  - Both fallbacks were checked to run and to give the same output.
  - `make test` passed under `-O2` and `-OC`: 247 case tests and 23
    round trips under each.
  - `tools/bench convert build` and `pdf` were rerun, and
    docs/developer/performance.md updated from them. With `-s` on
    MANUAL, podoc now takes 18.8–23.3 MiB, at most 1.4 MiB more than
    without it. The Lost-Worlds ConTeXt build went from 12.5 to
    8.2 MiB, and the digest from 20.6 to 13.5 MiB.
- 2026-11-20: podoc is built with poc's `-trap-heap-exhausted`
  (`POCFLAGS` in the GNUmakefile), and docs/developer/memory-use-problem.md
  corrected: poc had the option all along.
  - The option is compiled into each `NEW`. A test program with a 4 MB
    heap limit (`GarbageCollectedHeap.SetHeapLimit`) gave "heap
    exhausted: NEW cannot allocate the block" for its own `NEW`, but
    "NIL pointer dereference" for a `NEW` in the installed Ropes;
    Ropes compiled from source with the option gave the message.
  - podoc with the option on MANUAL ×150 (45 MB, `-t json`, `-OC`):
    the message and exit status 11, after 6 min 15 s.
  - `make test` passed under `-O2` and `-OC` after `make clean`: 247
    case tests and 23 round trips under each.
  - Recorded for poc as Peaseblossom's "Ongoing implementation
    enhancements" 15 (2cdad0b): a program-wide form, a flag set in the program's entry
    point before any module body runs, so that `Allocate` itself traps
    and libraries built without the option are covered too. Superseded
    the same day by the decided form (see the entry after decision 24).
- 2026-11-20: Decision 24, `PODOC_HEAP_LIMIT`, done (podoc.Mod's
  `SetHeapLimit`), and documented in docs/user/podoc.md ("Memory",
  exit statuses).
  - MANUAL ×150 (45 MB), which stops at the default limit after
    6 minutes, finishes with `PODOC_HEAP_LIMIT=3072`: `-t json` in
    9.6 s (1.6 GB) under `-OC` and `-O2`, `-t ms` in 14.4–14.7 s
    (1.9–2.0 GB). pandoc: 34 s, 2.9 GiB (json); 46 s, 4.6 GiB (ms).
    With 4 GB, html, context and markdown took 14–18 s at 2.0 GB.
  - Checked under both models: `abc`, `12x`, `0`, `-5` and ` 64` end
    podoc with status 6 and a message; a 26-digit number is taken as
    the most; empty, unset and `1024` give the same output.
  - With 30–60 MB on MANUAL ×10, podoc stops with "heap exhausted" or,
    when a library's `NEW` fails, "NIL pointer dereference"
    (Peaseblossom's enhancement 15).
  - `make test` passed under `-O2` and `-OC`: 247 case tests and 23
    round trips under each.
- 2026-11-20: Peaseblossom's "Ongoing implementation enhancements" 15
  decided with the user (65c753c, pushed; settled in 245b86e),
  replacing the flag of 2cdad0b. Not yet implemented in poc; nothing
  changes in podoc until a poc release has it.
  - `GarbageCollectedHeap.Allocate` will trap 11 itself in every
    program when it finds no memory, so a `NEW` in Ropes, pounicode or
    ArgParser traps too, instead of leaving NIL.
  - `AddOutOfMemoryHook` and `RemoveOutOfMemoryHook` keep a list of
    hooks, called newest first before the trap; one answering TRUE has
    `Allocate` collect and retry. Hooks must not allocate.
  - The trap message will carry the failing `NEW`'s address, for
    `addr2line`; under `-g`, a breakpoint on the trap procedure gives
    the backtrace.
  - `-trap-heap-exhausted` goes away; poc will reject it. podoc then
    drops it from the GNUmakefile's `POCFLAGS` (and AGENTS.md's note)
    and adds a hook that writes "podoc: out of memory; set
    PODOC_HEAP_LIMIT (megabytes) higher" and exits 11, in one change.
- 2026-11-21: Phase 21 done (decision 23): images in ms output.
  - `PdImages` (new): the document's local images collected, copied
    for `--extract-media=DIR` (a new option, pandoc's), converted to
    PDF for ms and pointed at the copies and PDFs. `PdSha1` (new) for
    the names pandoc gives by SHA-1; `PdMime.Canonical`, from
    `data/mime-canonical.txt` (`tools/mkmimecanon`, from pandoc's
    MIME table and mime-types 0.1.2.2's), for their extensions.
    `PdPdf` uses `PdImages` and now converts every image groff cannot
    show for `pdfroff` and `groff`.
  - The converter chain is `rsvg-convert` (PDF 1.4 for groff), then
    `img2pdf`, then `magick` or `convert`; `gm` was dropped (decision
    23, changed, and confirmed by the user the same day). magick is given 96 dpi
    when `identify` reports no resolution: a 100x75 PNG gives a
    75x56.25 pt page, as with img2pdf.
  - Checked against pandoc 3.10: `--extract-media=media` with `-t
    json`, `html` and `markdown` gives pandoc's files and output (on a
    document with images in a subdirectory, a `../` path named by its
    SHA-1, a missing image, an SVG used twice and a PDF), apart from
    URLs, which pandoc fetches and podoc leaves (differences.md); for
    `-t ms`, only the `.PDFPIC` lines and the PDFs beside the copies
    differ.
  - PDFs from test/images's document with `--pdf-engine=groff` and
    `pdfroff` (groff 1.23.0) hold all four bitmaps (`pdfimages
    -list`), and the SVG; `-o out/doc.ms` then `groff -ms -Tpdf -U`
    in `out/` works too, apart from the `.pdf` image, whose path
    pandoc writes relative to the working directory. A width in
    percent gives `0p`, as pandoc writes, and groff skips the image
    (podoc.md).
  - `tools/runimages` (new, in `make test`): `--extract-media` with
    json, html and ms, ms to standard output and to a file, with a
    PATH holding no converters; and a conversion test, skipped
    without them.
  - `make test` passed under `-O2` and `-OC`: the unit tests with
    `PdSha1Test`, 247 case tests, 23 round trips and 6 image tests
    under each.
  - Still to check: which converters the BSDs' packages provide.
- 2026-11-21: Phase 19.1 done: the rST reader's blocks.
  - `PdRst` (new) reads `-f rst` (and `.rst` inputs with no `-f`):
    sections with their adornment levels and `auto_identifiers`
    (`-f rst-auto_identifiers` too), paragraphs, transitions,
    comments, literal blocks (`::` in its three forms, quoted, and
    indented), block quotes, bullet, enumerated (every style, `#`) and
    definition lists, field lists, option lists, line blocks, and
    `rst+lhs` (`literate_haskell`). Doctest blocks, attributions and
    classifiers stay text, as in pandoc. `PdRstInline` (new) holds the
    inline parser, which 19.2 completes.
  - Brought forward from 19.2: reference targets (named, anonymous,
    chained, multi-line names), internal targets before headers and
    other blocks, footnotes (`[1]`, `[#]`, `[*]`, `[#name]`), citations
    and their `citations` Div, and the pass after parsing that
    resolves them, with pandoc's "Reference not found" and "Circular
    reference" warnings at its position.
  - `PdOptions`: `rst` takes `auto_identifiers`, `literate_haskell`
    and `lhs`; any other extension (`+smart` too) ends podoc with 23.
    `opt-from-rst` became `opt-from-latex`.
  - `tools/runcases` reads `test/cases/*.rst`; ten rST cases (JSON
    from pandoc 3.10, warnings with podoc's prefix) are byte for byte
    pandoc's under both models.
  - `make test` passed under `-O2` and `-OC`: 257 case tests, 23
    round trips and 6 image tests under each.
  - Not yet: substitutions, roles and the rest of 19.2, directives
    (19.3), tables (19.4), `-s` (19.5); rST's `smart`,
    `ascii_identifiers`, `east_asian_line_breaks` and
    `gfm_auto_identifiers` extensions.
- 2026-11-21: Phase 19.2 done: rST roles, substitutions and the
  directive framework.
  - `PdRst`: directives are read as pandoc's `directive'` does (the
    label, the top lines, the field list, the body). `role` (with a
    base role and `format`, `language`, `class`), `default-role`,
    `highlight`, `replace`, `unicode`, `date` (a strftime subset, in
    UTC, from `SOURCE_DATE_EPOCH` or the clock; poDateTime is not
    used), `image` (`:alt:`, `:class:`, `:align:`, `:target:`) and
    `raw` are done; any other directive is, for now, a `Div` with its
    name as a class, as pandoc gives an unknown one.
  - Substitution definitions (`.. |name| directive::`), with image
    substitutions taking the name as `alt`, and their resolution
    after parsing: a paragraph that is only a substitution becomes its
    block (or a `Div` of its blocks), and an inline one becomes its
    inlines or a `Span`; a missing one warns "Reference not found",
    as pandoc does.
  - New cases `rst-roles` and `rst-directives` (JSON from pandoc
    3.10). `$T/r/d3.rst` (dates, every format letter) matched pandoc
    at five `SOURCE_DATE_EPOCH` values, including leap days, under
    both models.
  - `make test` passed under `-O2` and `-OC`: 259 case tests, 23
    round trips and the image tests under each.
  - Not yet: image `:width:`, `:height:` and `:scale:` and the other
    directives (19.3).
- 2026-11-21: Phase 19.3 done: every directive pandoc's rST reader
  handles.
  - `PdRst`: `image` with `:width:`, `:height:` and `:scale:` (pixels
    rounded as Haskell's `round`, other units with pandoc's
    `showFl`); `figure` (caption and legend); `container`, `compound`,
    `pull-quote`, `epigraph`, `highlights`, `rubric`, the admonitions
    and `admonition`, `sidebar`, `topic`, `code`/`code-block`/
    `sourcecode` (`:number-lines:`), `aafig`, `math` (an `aligned`
    environment for several lines), `bibliography`, `class` (on its
    body, or on the next block, merged into a lone header's
    attribute), `line-block`; any other directive is a `Div` with its
    name as a class and its fields as attributes.
  - `include`: relative to the including file's directory, as pandoc
    names nested files; `start-line`, `end-line` (negative from the
    end), `start-after`, `end-before`, `literal` and `code` (a
    `CodeBlock`, with pandoc's untrimmed attributes); parsed in the
    includer's state; a missing file warns "Could not load include
    file" and gives nothing; a loop ends podoc with "Include file loop
    at ..." and status 64, at pandoc's position. `raw` with `:file:`
    reads the file, or gives nothing if it is missing.
  - New cases `rst-directives2`, `rst-images`, `rst-figures`,
    `rst-include` (its files in `test/cases/rst-include`),
    `rst-include-loop` and `rst-raw-file`, with JSON from pandoc 3.10;
    each matched pandoc, with its warnings and status.
  - `make test` passed under `-O2` and `-OC`: 265 case tests, 23
    round trips and the 6 image tests under each.
  - Not yet: tables and the table directives (19.4). Not checked:
    `raw` with both `:file:` and an indented body.
- 2026-11-21: Phase 19.4 done: tables.
  - `PdRst`: grid tables through `PdGridTable` (`G.Trace` on the
    shared buffer; fractional widths from `--columns`, which
    `podoc` passes as `PdRst.columns`); simple tables (column
    boundaries from the `=` borders, continuation lines, spans marked
    by `-` underlines, several header rows, headless tables); the
    `table` directive (title caption; `:widths:` `auto`, `grid` or
    numbers divided by `columns` less the column count),
    `list-table` (`:header-rows:`, only the first row a header, as
    pandoc; `:widths:` normalised) and `csv-table` (inline,
    `:file:`/`:url:` relative to the working directory, `:delim:`,
    `:quote:`, `:escape:`, `:keepspace:`, `:header:`,
    `:header-rows:`, `:widths:`), parsing CSV as pandoc's
    `Text.Pandoc.CSV`, with its parse errors (status 64) and "File
    ... not found in resource path" (status 99). `:stub-columns:` is
    ignored, as in pandoc. `EmptyCell` and `PlaceRows` moved from
    `PdMarkdown` to `PdShared`.
  - Fixed: section titles register their reference keys (`` `Title`_
    `` links to the header's identifier), missed in 19.1; a lone `\`
    cell gives no `Plain`.
  - New cases `rst-grid-tables`, `rst-simple-tables`,
    `rst-table-directives` (with `test/cases/rst-tables/data.csv`),
    `rst-csv-error` and `rst-csv-missing`, with JSON, messages and
    statuses from pandoc 3.10; each matched pandoc.
  - The corpus files `minimal-opend6-srd.rst` and
    `return-005-merchant.rst` give pandoc's JSON byte for byte, under
    `-O2` and `-OC`.
  - `make test` passed under `-O2` and `-OC`: 270 case tests, 23
    round trips and the 6 image tests under each.
  - Differences: `csv-table`'s single-character options are ASCII
    only, `:url:` is a local file, and some CSV error messages differ
    (docs/user/differences.md).
- 2026-11-21: Phase 19.5 done: standalone rST, reporting, the corpus.
  Phase 19 is finished.
  - `PdRst`, under `-s` (`PdRst.standalone`): pandoc's
    `titleTransform` (a lone top section to `title`, a lone
    subsection under it to `subtitle`, the rest promoted) and the
    first field list as metadata (`author` and `authors` split on
    `;` or `,` as pandoc does, `authors` winning; the first of a
    repeated key wins; one paragraph is `MetaInlines`, anything else
    `MetaBlocks`). Checked against pandoc on five small files.
  - Reporting (decision 22): `--verbose` (`PdIO.verbose`,
    `PdIO.Info`) prints pandoc's `[INFO] Skipped ...` lines for
    unknown directives, substitution definitions with an unknown
    directive, table directives with no table, and the role options
    pandoc skips (`:format:`/`:language:` with the wrong parent,
    unknown options, options after the first). The name
    `--unknown=warn|error` was kept: it reports these, and unknown
    roles, at their start, as warnings or as a parse error (status
    64) at the first; a bad value gives status 6. Positions are
    found through origins recorded for each nested parse
    (`PdRstInline.SetOrigin`): exact in directive bodies and
    included files, the enclosing block's start elsewhere.
  - New cases `rst-standalone`, `rst-standalone-authors`,
    `rst-verbose`, `rst-unknown-warn` and `rst-unknown-error`; JSON
    and `[INFO]` lines are pandoc 3.10's.
  - The corpus: all 73 `.rst` files under Red-Planet-Blue-Helmets,
    Alusia's 005-merchant `rst-version` and Mini-Six's SRD give
    pandoc's JSON and messages byte for byte, with and without `-s`,
    under `-OC`; the six largest also under `-O2`.
  - Builds, with the projects' own options (`-s`, `general.lua`,
    `--template=statement` or `tkb`): the ms for
    `minimal-opend6-srd.rst`, `red-planet-blue-helmets.rst` and
    `return-005-merchant.rst` is byte-identical to pandoc's, and so is
    the ConTeXt; their groff PDFs (81, 12 and 26 pages) have the same
    text but for the names of the temporary image directories, which
    groff prints for EPS images it cannot place. The HTML is the
    same with `--wrap=none` (podoc does not wrap HTML).
  - `make test` passed under `-O2` and `-OC` on Fedora (275 case
    tests, 23 round trips, 6 image tests) and on FreeBSD
    15.1 and NetBSD 11.0, amd64, where the conversion image
    test is skipped for want of converters. The first NetBSD host and the first OpenBSD host
    were not reachable.
  - Differences listed in docs/user/differences.md: `--unknown`,
    `--verbose` reporting what pandoc loses in list items,
    substitution definitions and notes, the positions in nested text,
    and an anonymous reference with no target (a warning; pandoc
    fails with status 64). docs/user/podoc.md documents `-f rst`,
    `--verbose` and `--unknown`, and the translation advice is gone.
- 2026-11-21: Phase 20 done: the `%` title block.
  - `PdMarkdown.TitleBlock` reads the block at the very start of the
    input: the title, the authors (split on a top-level `;` and the
    white space after it, or on a line end, empty ones kept as pandoc
    keeps them) and the date, with continuation lines; a YAML block
    wins over it. `-f markdown-pandoc_title_block` turns it off
    (`PdOptions`; `gutenberg` names it as well as `grid_tables`).
  - Checked against pandoc 3.10 on 27 inputs (empty lines, `%` alone,
    `A;;B;`, continuations, markup, YAML, the extension off and on
    and off together), JSON byte for byte under `-O2` and `-OC`;
    `testsuite.txt`'s metadata is now pandoc's, and only its raw TeX
    block differs.
  - The HTML writer's `dcterms.date` had missed every date in
    October, November and December (the month table was misaligned)
    and dates with smart typing's no-break space (`Dec. 3, 2026`):
    both fixed in `PdHtml`, and checked against pandoc on ten date
    forms.
  - New cases `title-block`, `title-block-empty`, `title-block-yaml`,
    `title-block-off`, `title-block-standalone` (`-s` with the html,
    ms, context, markdown and plain writers) and `html-date-abbrev`,
    pandoc's output.
  - `make test` passed under `-O2` and `-OC` on Fedora (285 case tests,
    23 round trips, 6 image tests). `make compare`: 1462 of 1672 the
    same; the 210 that differ are those of 2026-11-21's earlier
    entry. Not run on the BSDs: the change is portable Oberon only.
  - docs/user/podoc.md and differences.md no longer list the title
    block as unread, and name `pandoc_title_block`.
- 2026-11-21: Decision 25: hyperlink references and substitutions in
  rST footnotes are resolved, where pandoc leaves its placeholders.
  - `PdRst.Resolve` walks each footnote's text after the rest of the
    document, so the main text, with its anonymous references, stays
    pandoc's; a footnote reference inside a footnote is left as pandoc
    leaves it.
  - New case `rst-note-links` (podoc's output, differing from
    pandoc's only in the three resolved references);
    `rst-references2.json` now has the note's link resolved.
  - The user's 73 rST files still give pandoc's JSON byte for byte
    (`-OC`). `make test` passed under `-O2` and `-OC` on Fedora (286
    case tests, 23 round trips, 6 image tests). Recorded in
    docs/user/differences.md.
- 2026-11-21: Three approximations in the rST reader replaced by
  pandoc's rules (the user's request; no decision needed, since each
  now matches pandoc).
  - Option lists: `PdRst.IsAlnumAt` is Haskell's `isAlphaNum` (it took
    every non-ASCII byte as a letter), `optArg` starts with `isAlpha`,
    and the option parser steps by character, not byte, so `-日` is an
    option and `-→` is not.
  - The "Reference not found" warning prints the name as pandoc's
    `tshow` does (`'"caf\233"'`), with `PdRst.CatShow`.
  - The `date` directive's format and the image and figure `:width:`
    and `:height:` drop Haskell's `isSpace` characters (U+00A0,
    U+3000 and the rest; not U+2028), with `PdRst.SpaceLen` and
    `StripBuf`.
  - Checked against pandoc 3.10 under `-O2` and `-OC`: eleven option
    lists, five substitution names, four date formats and five
    widths and heights. New cases `rst-unicode` and `rst-subst-show`
    (pandoc's output and warning). The user's 73 rST files still give
    pandoc's JSON byte for byte (`-OC`). `make test` passed under
    `-O2` and `-OC` on Fedora (288 case tests, 23 round trips, 6 image
    tests).
- 2026-11-21: The user confirmed decision 23's change: `gm` stays out
  of the image converter chain (`img2pdf`, then `magick` or
  `convert`), since gropdf cannot read GraphicsMagick 1.3.45's PDFs.
  The code already did without it; only PLAN.md changed.
- 2026-11-21: All six BSD VMs on Fedora (FreeBSD 15.1 amd64 and arm64,
  NetBSD 11.0 amd64 and i386, OpenBSD 7.9 amd64 and i386) built
  5e2f6e4 and passed `make test` under `-O2` and `-OC`: 288 case
  tests, 23 round trips, the image tests (conversions skipped where
  no converter is installed). First runs on arm64 and
  OpenBSD amd64.
- 2026-11-21: reStructuredText in the performance tests (the user's
  request). `tools/bench rst` times pandoc's `rst-reader.rst` and
  `tables.rst`, the Mini Six SRD, the SRD ×10, the merchant scenario
  and five generated stress inputs of 12,000 items; results in
  docs/developer/performance.md, "reStructuredText".
  - Found and fixed: anonymous references, substitutions, footnotes
    and citations were quadratic in PdRst and PdRstInline, and
    repeated section titles cubic (12,000 took 397.73 s). Now a heap
    for the anonymous keys, hash tables, citations merge-sorted once,
    and identifier suffixes resumed from the last tried. The markdown
    reader's suffixes are resumed too (cleared when `TableAt` takes
    identifiers out). Both readers stop at `-60000` as pandoc's
    `uniqueIdent` does. Every hash table has 4,093 buckets, a prime,
    since `Ropes.Hash` modulo 4,096 left most buckets empty.
  - A bug fixed: past 9,999 anonymous targets, the keys (`_` and the
    count modulo 10,000) collided; they are pandoc's `_%04d` now.
  - podoc is 3.2–28× faster than pandoc on every rST input, in 3–26×
    less memory; the stress inputs are 4.8–17× faster.
  - Checked: the stress inputs, a duplicate-citation and repeated-title
    case and 60,005 identical titles (rST and markdown) give pandoc's
    JSON under `-O2` and `-OC`; the user's 73 rST files give pandoc's
    JSON and messages byte for byte, with and without `-s`, under both
    models (292 runs); `make test` passed under `-O2` and `-OC` on
    Fedora (288 case tests, 23 round trips, 6 image tests).
  - The six BSD VMs then built 3a97233 and passed `make test` under
    `-O2` and `-OC`, as at 5e2f6e4 (288 case tests, 23 round trips,
    5 image tests; the conversion test skipped, with no converters
    installed).
- 2026-11-21: Phase 22 done (decision 26): EPS and PostScript images
  converted to PDF with Ghostscript for PDF made with `groff`.
  - Checked on Fedora: the 005-merchant scenario's statement PDF, built
    from its directory with its Makefile's arguments and
    `--pdf-engine=groff`, under groff 1.25.0 and 1.23.0 and podoc
    `-O2` and `-OC`: 26 pages of 5.5×8.5 in, both figures in it, on
    pages 8 and 26 at the resolution of the `pdfroff` PDF (115 and
    200 ppi), the lizardman figure matching it by eye; 452 KB with
    1.25.0 (whose gropdf subsets fonts), 4.3 MB with 1.23.0. Before
    the change neither figure was in it.
  - By hand: `pdfroff` still shows the EPS through `.PSPIC`; with no
    `gs` on the PATH, podoc warns ("check that gs is in path") and
    the PDF is made without the image.
  - `make test` passed under `-O2` and `-OC` (288 case tests, 23
    round trips, 7 image tests with the new `pdf-eps`).
  - The six BSD VMs then built b2a0751 and passed `make test` under
    `-O2` and `-OC` (288 case tests, 23 round trips, 5 image tests;
    `convert` and `pdf-eps` skipped: no converters, and no
    `pdftotext` on any of them).
- 2026-11-21: Research on a mom writer and PDF through `pdfmom`,
  recorded in `docs/research/pdfmom-backend.md`; Phase 23 proposed,
  waiting on the user's answers to its §9. Checked on Fedora: a small
  mom document (title, `NAMED` heading, footnote, `PDF_LINK`, list,
  tbl table, `.TOC`) builds with `pdfmom -t` under groff 1.23.0 and
  1.25.0, with an outline and links in both; `.AUTO_RELOCATE_TOC TOP`
  moves the contents to page 1 only when it comes before `.START`.
- 2026-11-21: The user answered the research's questions: decision
  27 schedules Phase 23 [planned], with the 005-merchant scenario's
  statement-sized PDF as its acceptance target. Nothing implemented
  yet.
- 2026-11-21: Phase 23.1 done: `PdRoff` holds what the roff writers
  share, moved from `PdMs`: the escapes (`EscapeStr`, `ToSmallCaps`,
  `ToAscii`, `EscapePDFString`, `EscapeUri`), the font state
  (`Fonts`, `Toggle`, `FontChange`), the plain text for bookmarks,
  `Points`, `Roman`, `Extension`, `Height`, and the tbl table's parts
  (`TableParts`, with the writer's `Blocks` for the cells). Wrapping
  stays in `PdLayout`, which both writers use. `make test` passed
  under `-O2` and `-OC` (288 case tests, 23 round trips, 7 image
  tests), every ms case byte for byte; the 005-merchant scenario's
  `-s -t ms --toc` output is the same as the installed podoc's.
- 2026-11-21: Phase 23.2 done. `PdMom`, the mom writer, with `-t mom`
  (and `.mom` for `-o`) and `--reference-location`. What was tried in
  groff 1.23 first, and what came of it:
  - definition lists: mom's paragraph indent is saved in `pd:pi`, set
    to 0, and the definitions indented with `.IL 2m`;
  - a rule is `.DRH` then `.SP 1v`, since mom draws it at the next
    line's baseline;
  - block quotes do not nest in mom (the inner one's text is lost), so
    a quote directly in a quote ends the outer one and the outer one
    resumes after it; one further in is written as its blocks;
  - groff 1.23's tbl restores the hyphenation margin and space in ems
    that it saved in basic units, so mom's values grow with each table
    until the second gives "numeric overflow" (fixed in 1.24); the
    writer saves and restores them around each table;
  - `.ENDNOTES` then `.TOC` needs `.if \n[.vpt]=0 .vpt` between them on
    1.23 (for the template, 23.4);
  - subscripts are `\v'.3m'\s[-2]`...: mom 2.5_d has no SUB, and
    `\s-22` is size −22.
  `make test` passed under `-O2` and `-OC` (298 case tests, 10 of them
  `.mom`: the general blocks, edges, inlines, links, lists, tables and
  grid tables cases, and `mom-features` and `mom-endnotes`); each
  `.mom` file checked with `groff -mom -t -z` gives only missing-glyph
  and "cannot adjust line" warnings in narrow table cells, as ms
  does. `mom-features` with footnotes and with endnotes, and the
  merchant scenario on statement paper with a contents page, were made
  into PDFs with `pdfmom` and looked at.
- 2026-11-21: Phase 23.3 done. Tables are `.TS H` with `.TH` after
  the header rows when there is a header, and `CAPTION "..."` in place
  of the caption paragraph. Images are `.PDF_IMAGE`: a figure of one
  image `-C` with `CAPTION` and `TARGET`, an image in text `-L`; the
  size from `width`/`height` (a percentage width is
  `\n[.l]/100*N/100`) or else from `pdfinfo`'s page size
  (`PdImages.PageSize`), scaled to the line length when wider; a depth
  from a width is `W/1000*R`, as `W*h/w` overflows groff's
  arithmetic. Not-PDF images and images of unknown size are left out
  with a warning; the figure keeps its caption, the inline image its
  description. EPS and PostScript are converted for mom as for ms
  (`PdImages.ConvertPostScript`). Filters: `box` is `.BOX OUTLINED
  black INSET 4p` and `keep` is `.FLOAT FORCE` for mom, and the
  general filter's span escapes (small caps, colour and the rest) are
  written for mom as for ms: my extension, as mom takes roff escapes
  (the `.color` note stays ms's). Tried in groff 1.23: captions go
  below images only with `.CAPTION_AFTER_LABEL IMG` (for the template,
  23.4); a table that ends exactly at a page's foot leaves a stray
  header on the next page, in 1.23, 1.24 and 1.25 alike, so mom's
  doing; a caption is set no wider than its table. As for ms, a
  converted image's path is relative to the output's directory and an
  unconverted PDF's to the working directory, which differ when `-o`
  is elsewhere. `tools/runcases` now also takes `<name>.<ext>.errors`
  (links.md's image warnings are mom's alone). `make test` passed
  under `-O2` and `-OC` (300 case tests, with `mom-images` and
  `filter-general-mom` new; 9 image tests, with `mom-eps`, which
  renders its output with `pdfmom` when groff 1.23 or later is
  present). `mom-images` and `filter-general-mom`, rendered with
  `pdfmom -t` (1.23.0), gave only a "cannot break line" warning for a
  word in the narrow table's caption; figures, captions, percentage
  widths, inline images, repeated table headers, boxes and keeps were
  looked at in PDFs.
- 2026-11-21: Phase 23.4 done. `data/templates/default.mom`, podoc's
  own, is built into `PdDefaults` by `tools/mktemplates`; the example
  `data/examples/statement.mom` is installed in `$(DOCDIR)/examples`.
  Tried in groff 1.23.0 and settled in the template: `.PAPER` must
  come before `.PRINTSTYLE` (otherwise the contents page keeps letter
  width); `.AUTO_RELOCATE_TOC` with no argument relocates only when
  there are covers, so it is `TOP` without them; mom's docheader has
  no date, so `date` (`.MISC`) shows only on covers; `.COLUMNS`
  requires a gutter, so there is a new variable `column-gutter`, 1.5P
  by default; `title-meta`, the plain title, is `.PDF_TITLE`.
  `--toc-depth`: mom has no depth, so a heading below it is written
  with `HD_TO_TOC` redefined, for that heading only, to pop the
  environment `HEADING` pushed. An unnumbered heading under `-N` is
  written between `.rr #NUMBER_HEAD_n` and `.nr #NUMBER_HEAD_n 1`.
  Both use mom's internals. New case tests `mom-standalone` (title
  block, authors, abstract, `--toc`, `--toc-depth`, `-N` with an
  unnumbered heading, `columns`, `linkcolor`, `papersize`,
  `printstyle`) and `mom-covers` (`covers`, `doctype`, `toc-title`);
  both, and `mom-standalone` with `statement.mom`, rendered with
  `pdfmom -t` without warnings and looked at. The merchant scenario
  (a copy, its `for-format ms` containers given `mom` too), with
  `--lua-filter=general.lua`, `statement.mom`, `--toc` and
  `-V fontfamily=Optima`: 26 pages, contents first, images once, no
  groff warnings. `make test` passed under `-O2` and `-OC`.
- 2026-11-21: Phase 23.5 done. `--pdf-engine=pdfmom` (by base name;
  `PdOptions.PdfWriterAndEngine` pairs it with mom, and it is mom's
  default); `PdPdf.Mom` runs `pdfmom -t -k -KUTF-8` (`-e` when the
  source has `.EQ`) with `--pdf-engine-opt` on `input.mom` in the
  temporary directory, by its path, as pdfmom reads its input more
  than once. Images are converted as for groff, so the image path
  problem of 23.3 does not arise for PDF. Checked: 47 for a missing
  pdfmom, 43 when pdfmom fails (groff 1.25.0); pdfmom 1.23.0 exits 0
  when mom aborts, so podoc writes the PDF it made (recorded in
  differences.md). Tests: `PdOptionsTest` (five pairings),
  `pdf-engine-missing-mom`, `opt-engine-bad` with pdfmom, and
  `tools/runimages`' `mom-pdf` (contents first, two pages, an outline,
  the EPS's text, no files left beside the document; skipped without
  pdfmom of groff 1.23 or later, gs, pdfinfo or pdftotext).
  Acceptance: the merchant scenario (a copy, with `for-format ms mom`
  figures and a `raw:: mom` `.NEWPAGE` before the map), `-s -t mom
  --lua-filter=general.lua --template=statement.mom --toc -V
  fontfamily=Optima --pdf-engine-opt=-F<1.23.0's site-font>`: groff
  1.23.0, 26 pages, 1.25.0, 28 pages; statement pages, the contents
  first, both figures, the map on its own page, no groff warnings
  (1.25.0's site-font directory is empty here, so 1.23.0's was used).
  `mom-standalone` made into PDF under both. `make test` passed under
  `-O2` and `-OC` (303 case tests, 10 image tests).
- 2026-11-21: Phase 23.6 done, and with it Phase 23. docs/user/podoc.md
  has a "mom" section (the writer, `pdfmom`, the template's variables,
  how to write a mom template, `statement.mom`), and mom in its
  needs, options, templates, filters and PDF output; README.md and
  AGENTS.md name the mom writer and pdfmom. `make test` passed under
  `-O2` and `-OC` on FreeBSD 15.1, amd64 and
  arm64, NetBSD 11.0, amd64 and i386, OpenBSD 7.9, amd64 and i386: 303 case tests, 23 round
  trips, 5 image tests; `mom-eps` and `mom-pdf` skipped on all (only
  NetBSD i386 has groff 1.23 or later, 1.24.1 with pdfmom and gs, but no
  pdfinfo or pdftotext).
- 2026-11-22: Research on a LaTeX writer and PDF through TeX, in
  docs/research/latex-backend.md. Its findings:
  - pandoc 3.10's LaTeX writer is the oracle; it is 2,594 lines of
    Haskell.
  - The user's only pandoc LaTeX build, Breachworld `003-Arena`
    (xelatex, eisvogel), fails on Fedora for a missing
    `footnotebackref.sty`, in pandoc too.
  - Timings for the merchant scenario with `--toc`:
    - xelatex 3.2 s, lualatex 5.4 s, four runs each;
    - pdflatex stops on ♂;
    - podoc's ms takes 1.4 s.
  - None of the six BSD VMs has a TeX engine.

  The user decided the same day not to add a LaTeX backend
  (decision 28). The plan proposed for it, first written here as
  Phase 24, was moved to the research's §10, renumbered L1. No code.
- 2026-11-22: Research on syntax highlighting for ms, mom and
  ConTeXt, in docs/research/syntax-highlighting-big.md. Its findings:
  - The user's built documents have no code with a skylighting
    language.
  - pandoc 3.10's default ms output drops highlighted code (the
    token macros are never defined), and its default ConTeXt output
    stops `context` with an undefined control sequence. Both are 3.8
    regressions, reportedly fixed in 3.11 (#11829, unchecked).
  - Porting skylighting means a KDE regex engine, the tokenizer and
    164 syntax files, about 4,000 lines of Oberon plus megabytes of
    data, and 84 of the syntax files are GPL or LGPL.

  The user decided the same day that this port is too big and will
  not be done (decision 29). No code.
- 2026-11-22: Research on small syntax highlighting, written from
  scratch, in docs/research/syntax-highlighting-small.md: reserved words
  in bold, in a mono or a proportional style, for ms, mom and ConTeXt;
  sh, bash, Oberon-2, Modula-2, Ada, Pascal (FreePascal's modes), C and
  C++; user lists of reserved words. Its findings:
  - Both styles were rendered by hand in each writer. Problems found:
    mom's `.QUOTE` is italic, and ConTeXt's default mono bold is too
    light to see.
  - The reserved-word lists were checked against poc, gm2, GNAT, gcc,
    g++, bash and FreePascal's `tokens.pas`.
  - Estimated at 1,500 to 2,300 lines, mostly one new module.
  - A bug found on the way: under groff 1.25.0, ms code blocks are set
    in Times-Roman, because `\f[C]` is no longer a font. pandoc 3.14
    writes the same.
  - pandoc 3.14 no longer has the 3.10 highlighting regressions.

  Questions Q1 to Q8 are open for the user. No code.
- 2026-11-22: Research on vgrind's highlighting, in
  docs/research/vgrind.md. vgrind 5.7 (the 4.4BSD sources, from the
  user's stored Debian package) was built and run on Oberon and C
  samples and rendered with groff 1.25.0. Its findings:
  - It sets code in roman, reserved words in bold and comments in
    italic, and puts tabs at absolute positions (`\h'|Nn'`) so that
    columns align in a proportional font.
  - Its languages are a 1980s termcap-style database, with no Ada or
    Oberon and dated, partly wrong entries.
  - It cannot be used from podoc: it has its own page layout, its
    filter mode does not work with ms, and it has no ConTeXt form.
  - NetBSD 11.0 ships it; FreeBSD 15.1 and OpenBSD 7.9 do not.

  It supports the small design's proportional style, and suggests
  absolute positions for runs of spaces. Questions V1 to V3 are open.
  No code.
- 2026-11-22: The user decided vgrind.md's V1 (comments in italic in
  the proportional style, decision 30) and V3 (reserved-word lists in
  podoc's own format only, decision 31). For V2, the alignment
  experiment is in vgrind.md §8: a throwaway awk script wrote ms, mom
  and ConTeXt for an Oberon and a C sample, in four forms (mono,
  fixed, elastic, hybrid), rendered with groff 1.25.0 (`-ms`,
  `pdfmom`) and ConTeXt LMTX and looked at. All forms worked in all
  three formats; ConTeXt needs three macros. Recommended: hybrid,
  0.5 em per column, 1 em gap (question V4, open). No podoc code.
- 2026-11-22: The user decided V4's part 2 (decision 32): 0.5 em per
  column and a 1 em gap by default, both changeable. V4's part 1, the
  form of alignment, is open.
- 2026-11-22: Decision 32 extended: the widths are template variables,
  `code-column` and `code-gap`, in ems, and the writer writes column
  numbers. V4's part 1 remains open.
- 2026-11-22: Decision 33: `--code-align=none|fixed|elastic|hybrid`
  or `code-align` in the metadata, default `hybrid`. V4 is settled;
  vgrind.md's questions are all answered. No podoc code.
- 2026-11-22: Decision 34: `.QUOTE_INDENT`, from the new mom
  template variable `code-indent` (0 by default), in `default.mom` and
  `statement.mom`; `src/PdDefaults.Mod` regenerated with
  tools/mktemplates; expected `mom-covers.mom` and `mom-standalone.mom`
  updated (two lines each). Checked: code at the margin by default and
  at 2m with `-V code-indent=2m`, through `--pdf-engine=pdfmom`, and
  with statement.mom; `make test` passes under -O2 and -OC.
- 2026-11-22: Phase 24 planned at the user's request: the small
  syntax highlighting with vgrind's lessons, recorded as
  docs/research/syntax-highlighting-small.md §12 (three steps: scan,
  lay out, write; templates unchanged unless used) and as Phases 24.1
  to 24.8 above. Three new questions, Q9 to Q11, join Q1 to Q8; all
  are open. No code.
- 2026-11-22: Decisions 35 to 37, on the small highlighting study's
  Q1 (in part: `--code-style` and `code-style`), Q6 (`\f[CR]` for ms
  code) and Q7 (mom's `.QUOTE_FONT R`). No code.
- 2026-11-22: Decision 35 completed (default `none`, a class overrides
  it per block) and decisions 38 to 44, on the small highlighting
  study's Q2, Q4, Q5 (in part), Q8, Q9, Q10 and Q11. Open: Q3, plain
  `pascal`'s mode, replace or add for users' lists, the Oberon class
  names. No code.
- 2026-11-22: Decision 45 (Q3: reserved words only), and the open
  points of 39 to 41 settled: plain `pascal` is `fpc`; users' lists
  add, or replace with `#!replace`, and `-word` removes; the Oberon
  classes. All of the study's questions are decided. No code.
- 2026-11-22: Decision 46, HTML output for the small highlighting,
  scheduled as Phase 24.5; the later subphases renumbered 24.6 to
  24.9. No code.
- 2026-11-22: Phase 24.1 done: `PdCode`, the scanner, with the Oberon
  family, Modula-2 and C. `make test` passes under `-O2` and `-OC`
  (the unit tests with `PdCodeTest`'s 49 cases, 303 case tests, 23
  round trips, 10 image tests).
- 2026-11-22: Phase 24.2 done: ms code blocks in `\f[CR]`. `make
  test` passes under `-O2` and `-OC` (303 case tests, 23 round trips,
  10 image tests, the unit tests). A `make -j4 test` failed once in
  clang (an assertion in its `.ll` lexer, building PdLayoutTest under
  `-O2`) and passed when run again without `-j`: the unit tests share
  `build/<model>/test/` and its module files, so parallel builds may
  race. Not yet looked into.
- 2026-11-22: Phase 24.3 done: `--code-style` and `code-style`, ms,
  mom and ConTeXt in the mono and proportional styles, and
  `default.context`'s monospaced bold and italic under
  `$if(code-highlight)$`. `make test` passes under `-O2` and `-OC`
  (318 case tests, 15 of them new, the round trips, the image tests,
  the unit tests). ConTeXt's `'` as ’ in the proportional style is
  left for 24.4.
- 2026-11-22: Phase 24.4 done: `PdCodeAlign`, `--code-align` and
  `code-align`, aligned proportional code in ms, mom and ConTeXt
  (fixed, elastic, hybrid), and `code-column` and `code-gap` in the
  templates. `make test` passes under `-O2` and `-OC` (337 case
  tests, 19 of them new, 23 round trips, 10 image tests, the unit
  tests with `PdCodeAlignTest`'s 23 cases). The writer, not the
  template, holds ConTeXt's macros (24.4's Done says why).
- 2026-11-22: Phase 24.5 done: highlighted code in HTML, mono with
  `<b>` and `<i>`, proportional in the body font with fixed alignment
  by `min-width` inline-blocks (a change from decision 46's `left:`,
  in 24.5's Done), the CSS in `styles.html` inside
  `$if(code-proportional)$`. `make test` passes under `-O2` and
  `-OC` (345 case tests, 8 of them new, the round trips, the image
  tests, the unit tests with `PdCodeAlignTest`'s 27 cases).
- 2026-11-22: Phase 24.6 done: Pascal's six FreePascal modes, Ada and
  C++ in `PdCode`, the lists checked with fpc 3.2.3, GNAT and g++.
  `make test` passes under `-O2` and `-OC` (347 case tests, 2 of them
  new, the round trips, the image tests, the unit tests with
  `PdCodeTest`'s 106 cases).
- 2026-11-22: Phase 24.7 done: sh and bash in `PdCode`, reserved
  words only in command position, `case`, `for`, here-documents and
  substitutions. `make test` passes under `-O2` and `-OC` (347 case
  tests, the round trips, the image tests, the unit tests with
  `PdCodeTest`'s 149 cases).
- 2026-11-22: Phase 24.8 done: users' reserved-word lists from
  `--code-keywords=LANG:FILE` and the metadata field `code-keywords`
  (decision 47), in `PdKeywords` and `PdCode`. `make test` passes
  under `-O2` and `-OC` (352 case tests, 5 of them new, the round
  trips, the image tests, the unit tests with `PdCodeTest`'s 161
  cases).
- 2026-11-22: Phase 24.9 done, and with it Phase 24: the user
  documentation for code highlighting, AGENTS.md's status. `make
  test` passes under `-O2` and `-OC` on Fedora and the six BSD VMs
  (352 case tests, the round trips, the unit tests; on the VMs the
  image tests that need converters skipped).
- 2026-11-23: Three reader differences from pandoc fixed, found by
  building the user's repositories' PDFs with podoc and with pandoc
  and comparing their ms sources (the user's request).
  - Plainify is all or nothing, as in pandoc: a lone Para in a cell
    becomes Plain only when every cell is empty or a lone Para. Grid
    tables (markdown and rST) decide over the whole table, head,
    bodies and foot (`PdShared.PlainifyTable`); rST CSV tables over
    every row, the header included; rST simple tables over the body
    rows, whose head cells are always Plain (`PdShared.PlainifyRows`).
    podoc had decided cell by cell.
  - rST option lists: an option with no description, neither on its
    line after two spaces nor indented on the next line, is not an
    option list item, so `-clash`, `-1D` and `-end-` alone are
    paragraphs, as in pandoc.
  - rST: a paragraph that is only `\ ` (empty inlines) no longer
    halts podoc with a NIL dereference in `PdRst.Para`.
  - The cases `grid-tables` and `rst-grid-tables` and
    `rst-simple-tables` had expected podoc's per-cell rule; they now
    hold pandoc 3.14's output. New cases `rst-table-plainify` and
    `rst-option-desc` (pandoc's JSON). The user's 674 markdown and
    rST files: 10 more give pandoc's JSON (637 of 665 that pandoc
    reads), none fewer. `make test` passed under `-O2` and `-OC` on
    Fedora (355 case tests, 23 round trips, 10 image tests).
- 2026-11-23: The rest of the rST reader differences from pandoc
  fixed by porting pandoc 3.14's changes to `Readers/RST.hs` (podoc
  had followed 3.10's source; 3.14 is the installed pandoc).
  - canPrecedeOpener also takes `: / ' " <`, so markup may start
    after them: `<ben@example.org>`, `"ben@..."`, `x/http://...`
    autolink, `file:`a/b`` is Str and Code, `*a*/*b*` two Emphs,
    `S'mon__` an anonymous link (`PdRstInline.CanPrecedeOpener`).
  - quotedSymbol: a `*`, `` ` `` or `|` between an opener and its
    closer, as in `(*)` or `“*”`, is text (`PdRstInline.QuotedSymbol`).
  - many1Till's notFollowedBy' end: emphasis and strong content may
    not start with the closer, so `****` and `**a*` are text
    (`PdRstInline.Enclosed`).
  - pandoc-types' `Emph a <> Emph b` is `Emph (a ++ b)`: `A.Append`
    now concatenates the contents of adjacent mergeable inlines
    instead of melding them, so `*my **axe**!*` gives Str "my",
    Str "axe", Str "!" as pandoc does, not Str "myaxe!".
  - An unresolved substitution is a Span of its text inline and the
    bare text as a paragraph, not a `##SUBST##` link; a substitution
    whose text is one inline is resolved again (`|y|` for `|x|` for
    `foo_`), with "Circular reference" for a loop.
  - The code directives give no class for an empty language (pandoc
    had `[""]`).
  - indentedBlock strips the least indentation of its lines, not the
    first line's (pandoc #12071): definitions, block quotes and code
    keep their relative indentation.
  - The cases `rst-directives`, `rst-directives2`, `rst-include`,
    `rst-literal-lists`, `rst-subst-show`, `rst-verbose` and
    `rst-unknown-warn` updated (pandoc 3.14's JSON; podoc's for the
    last, whose option pandoc lacks). New cases `rst-start-strings`,
    `rst-subst-resolve` and `rst-indented-min` (pandoc's JSON). The
    user's 674 files: 661 give pandoc's JSON (up from 637), none
    fewer. The 4 left: 3 are links in rST notes, which podoc resolves
    and pandoc leaves as `##REF##` (decision 25), and one is markdown.
    `make test` passed under `-O2` and `-OC` (358 case tests, 23
    round trips, 10 image tests).
- 2026-11-23: Phase 25 done: mermaid diagrams through pomermaid
  (decisions 48 to 51). `make test` passed under `-O2` and `-OC` on
  Fedora (358 case tests, 23 round trips, 10 image tests, 16 mermaid
  tests). The case `opt-mermaid` no longer expects the "ignores the
  filter" warning. With the real pomermaid (installed in
  `~/.local/bin`) on a copy of Galactic-Bounty-Hunters' one-shot,
  which has two mermaid flowcharts, with `-F
  pandoc-mermaid-selenium-filter`: HTML wrote two SVGs in
  `mermaid-images` and `<img>` paragraphs; ms had two `.PS` blocks,
  ConTeXt two `\startMPcode` blocks. PDFs through `--pdf-engine=groff`,
  `context` and `pdfmom` ended with status 0, and their diagram pages,
  rendered at 50 dpi and looked at, show the flowchart whole, its
  boxes, text and arrows in place. The block texts' SHA-1s match the
  names of the PNGs the Python filter had made for that document.
  `--pdf-engine=pdfroff` (1.23.0's, with groff 1.25.0 first in the
  PATH) could not load `pdfmark` and left a 2.4 KB PDF with status 0,
  the problem recorded on 2026-11-20. `make test` passed under `-O2`
  and `-OC` on the six BSD hosts,
  16 of 16 mermaid tests on each, after `tools/runmermaid` linked
  `printf`, which OpenBSD's `sh` does not build in.
- 2026-11-23, decisions 52 to 54: each diagram's settings. PdMermaid
  looks up `size`, `subgraphs`, `width` and `font` per diagram
  (`Lookup`, `Get`, `GetSettings`), wraps ConTeXt's sized diagrams in
  `\switchtobodyfont`, and names SVGs with settings by their hash.
  Four new runmermaid tests (`settings-ms`, `-context`, `-html`,
  `-vars`, from `test/mermaid/settings.md`): the stand-in shows each
  layer's options, an invalid attribute falling back to the metadata,
  with warnings. `make test` passed under `-O2` and `-OC`: 358 case
  tests, 23 round trips, 10 image tests, 20 mermaid tests. With
  pomermaid 842db09 (`--subgraphs`, built, not installed) on a copy of
  Galactic-Bounty-Hunters' one-shot, its fences given the ids
  `overview` and `museum` and a metadata file with `mermaid.size: 8`
  and `mermaid.diagrams.museum.subgraphs: side`, the ConTeXt PDF
  (status 0; pages 3 and 9 rendered and looked at) shows both
  diagrams at 8 pt and the museum's three floors side by side, as
  Mermaid draws them. Not yet run on the BSDs.
- 2026-11-26: The Org mode reader researched
  (docs/research/org-mode-reader.md) and decided (decisions 55 to
  59); Phases 26 to 28 planned, their details checked against
  pandoc 3.14's `Readers/Org/`. The pandoc 3.14 source unpacked from
  the cabal cache's tarball into
  `pandoc-3.14`. No code yet;
  Phase 26.1 next.
- 2026-11-26, Phase 26.1: `-f org`. `PdOrg` (blocks and the
  headline tree), `PdOrgInline` (block starts, and text: Str, Space,
  SoftBreak, LineBreak) and `PdOrgMeta` (the export settings and
  `#+OPTIONS`, with pandoc's warning for an unknown option);
  PdOptions takes Org's ten extensions, any other ending podoc with
  status 23. Read: paragraphs and Plain, blank lines, rules,
  fixed-width lines, comment lines, raw export lines (`#+html:` and
  the like), `#+print_bibliography:`, unknown keywords as
  `RawBlock org`, and `\\` and `\n:t` line breaks. Provisional:
  known keywords other than `OPTIONS` are passed over (their
  metadata is 28.1), and headlines are bare Headers with their
  identifiers (26.5). Eleven case tests (`test/cases/org-*`, JSON
  from pandoc 3.14), and `tools/runcases` reads `*.org`. `make test`
  passed under `-O2` and `-OC`: 369 case tests, 23 round trips, 10
  image tests, 20 mermaid tests. 46 further edge cases matched
  pandoc under both models, or differed only by a later sub-phase's
  construct (special strings, emphasis, lists, tables, notes, source
  blocks, `#+title`, the empty headline's id). Not yet run on the
  BSDs.
- 2026-11-26, Phase 26.2: Org lists in `PdOrg`. Bullet lists, ordered
  lists (with `fancy_lists`, `a.`, `A)` and the rest), the counter
  cookie `[@n]` and `[@a]` (the first item's sets the start; a
  marker's number does not), definition lists, which a plain item
  ends, and checkboxes, ☐ and ☒, with `task_lists`. Each item's text
  is read as pandoc reads it, by `parseFromString` (`B.Enter`), with
  the item's context for `paraOrPlain`; `compactify` and
  `compactifyDL`; an item with no text is empty, as `B.plain` drops
  an empty Plain. Not yet: a table in an item (26.4) and a
  `#+BEGIN_` block whose lines are not indented (`blockLines`, 26.3).
  Six case tests (`org-lists-*`, JSON from pandoc 3.14). `make test`
  passed under `-O2` and `-OC`: 375 case tests, 23 round trips, 10
  image tests, 20 mermaid tests. 60 further cases, 30 of them the
  inputs of pandoc's `test/Tests/Readers/Org/Block/List.hs`, matched
  pandoc under both models, as `org`, `org+fancy_lists` and
  `org-task_lists`, but for a table in an item. Not yet run on the
  BSDs.
- 2026-11-26, Phase 26.3: Org blocks in `PdOrg`. Block attributes
  (`#+name`, `#+label`, `#+caption`, `#+attr_html`, `#+attr_latex`,
  `#+results`, any other keyword failing the block, as pandoc's
  guard does) and figures (`cleanLinkText`'s paths, an image's
  extension; a Figure with a caption, else a Para of the Image);
  `#+begin_` blocks: `src` (the language and `translateLang`,
  switches, header arguments, `jupyter-`, `#+RESULTS` and
  `:exports`, the caption's `captioned-content` Div), `example`,
  `quote`, `verse`, `export`, `html`, `latex`, `ascii`, `comment`,
  the admonitions, `abstract` into the metadata, and any other name
  as a Div with `blockParameters`; the content's indent, comma
  escaping and `-i`; dynamic blocks; drawers, with `d:`; LaTeX
  environments, with `tex:`; footnote definitions, kept in `notes`
  for 27.3; and `blockLines`, a block in a list item. Fourteen case
  tests (`org-blocks-*`, `org-drawers*`, `org-latex-env*`,
  `org-figures`, `org-notes`, `org-lists-blocks`; JSON from pandoc
  3.14). `make test` passed under `-O2` and `-OC`: 389 case tests,
  23 round trips, 10 image tests, 20 mermaid tests. About 80 further
  probes matched pandoc under both models, or differed only by
  Phase 27's inline markup (emphasis, links, inline LaTeX and the
  math environments) or `#+title` (28.1). Not yet checked one by
  one against pandoc's `test/Tests/Readers/Org/Block*.hs`. Not yet
  run on the BSDs.
- 2026-11-26, Phase 26.4: Org tables in `PdOrg`. Org tables
  (`orgTable`): content rows, each cell inlines up to `|` or the line's
  end, trimmed; `|-` rules, the one after the only content row making
  it the header, the others dropped; alignment rows (`<l>`, `<c>`,
  `<r>`, `<n>`, `<l10>`), the last one giving the alignments and the
  widths, n / the sum of the widths with 1 for each column without
  one; `normalizeTable`'s columns, the header's or the first row's,
  rows padded and clipped (`PdShared.PlaceRows`). table.el tables
  through `PdGridTable`, their cells read as Org blocks and their
  widths from `--columns` (`PdOrg.columns`). Block attributes for the
  name, caption and `#+attr_html` pairs; `compactifyTable`; `|:nil`
  reads the table and drops it. `#+TBLFM` and `#+TBLNAME` were
  already raw Org lines, as in pandoc. A table is refused where
  pandoc's `orgStateLastPreCharPos` is Nothing in a list item: at
  the start of a `parseFromString` (an item's, a block's) and after
  a list (`fresh`). Rows are read in one pass: a 32,000-row table
  takes 0.08 s under either model (pandoc 0.61 s), with the same
  JSON. Seven case tests (`org-tables*`, JSON from pandoc 3.14).
  `make test` passed under `-O2` and `-OC`: 396 case tests, 23
  round trips, 10 image tests, 20 mermaid tests. The 17 inputs of
  pandoc's `test/Tests/Readers/Org/Block/Table.hs` and 27 further
  probe files matched pandoc under both models, or differed only
  by Phase 27's inline markup, but for widths that add up to 0
  (pandoc's NaN, podoc's `ColWidthDefault`, decision 60;
  `docs/user/differences.md`).
  Notes in table cells (`compactifyTable`'s `fixNotes`) wait for
  27.3. Not yet run on the BSDs.
- 2026-11-26, Phase 27.1: Org text, emphasis and verbatim in
  `PdOrgInline`. `Str`, `Space`, `SoftBreak`, `\\` as `LineBreak`
  and `\n:t`; `*bold*`, `/italic/`, `_underline_`, `+strike+`,
  `=verbatim=` and `~code~`, with `*:nil`, the pre and post
  characters (and `#+pandoc-emphasis-pre`/`-post`), the forbidden
  border characters and `emphasisAllowedNewlines`; subscripts and
  superscripts, simple, braced and parenthesised, with `^:t`, `nil`
  and `{}`; `--`, `---`, `...` and `\-` with `-:`; smart quotes and
  apostrophes with `':` and `+smart`; the bare backslash as text.
  pandoc's state is modelled: the last pre character's, forbidden
  character's and `Str`'s positions (compared by text and offset,
  or by line and column across `parseFromString` chunks at the same
  depth), the emphasis stack, the new-line counter and the quote
  context. `PdOrg`'s blocks set it as pandoc's do (Org's
  `parseFromString` clearing the pre position, `newline`,
  `blanklines` and `anyLine` setting it, the generic
  `parseFromString'` of grid cells keeping the `Str` position), and
  `Block` restores it between alternatives. Nine case tests
  (`org-inline-*`, JSON from pandoc 3.14), among them inlines after
  and inside each kind of block. `make test` passed under `-O2` and
  `-OC`: 405 case tests, 23 round trips, 10 image tests, 20 mermaid
  tests. Of the 74 inputs of pandoc's
  `test/Tests/Readers/Org/Inline.hs`, the 33 within 27.1 match
  pandoc; the other 41 are math, notes, links, inline code, LaTeX
  and macros (27.2 to 27.4). The 8 of `Inline/Smart.hs` match under
  `-f org`, `org+smart` and `org-smart`. 44 further probe files
  match, but for two that need later phases: a headline's tags
  (26.5) and a property drawer before the first headline, which
  pandoc reads as metadata (28.1). The output of every probe is the
  same under `-O2` and `-OC`. Not yet run on the BSDs.
- 2026-11-26, a correction to 27.1: `#+pandoc-emphasis-pre`/`-post`
  were not read then (the case test passed because an empty value
  means the defaults). They are now: `PdOrgInline.EmphChars` reads
  the value as Haskell reads a `String`, escapes and gaps included,
  and a value that does not read gives the defaults. Case test
  `org-inline-emphasis-set` (JSON from pandoc 3.14); `make test`
  passed under `-O2` and `-OC`, 406 case tests. Committed as
  e4f18df.
- 2026-11-26, Phase 27.2: Org links in `PdOrgInline`: explicit
  links `[[target][description]]` (a description over two lines, an
  image file as the description), self links `[[target]]`, plain
  links (`PdMdInline.Uri`), angle links and `<<anchor>>` targets
  (ids solidified as pandoc does, the raw id recorded). Images: a
  self link to an image file (`.pdf` too, any case). As pandoc
  resolves links in its `F` monad, after parsing, a link is read as
  a placeholder Span and `Resolve` replaces it at the end: `#+LINK`
  formats (`%s`; `%h`, percent encoding every byte but letters,
  digits and `-_.~`, a space as `%20`; neither, appended), the last
  definition winning and applying to links before it; a target that
  is not a URL nor a file is a link to `#target` if an anchor has
  that id, else a `spurious-link` Span of the description in
  `Emph`. In 3.14 `[[*Heading]]` and `[[#cid]]` (with no anchor) are
  spurious too. `WinAbs`, `Schema`, `CleanLink` and `IsImage` moved
  from `PdOrg` to `PdOrgInline`. Five case tests (`org-inline-images`,
  `-links`, `-link-formats`, `-anchors`, `-link-misc`; JSON from
  pandoc 3.14). `make test` passed under `-O2` and `-OC`: 411 case
  tests, 23 round trips, 10 image tests, 20 mermaid tests. The link,
  image and anchor inputs of pandoc's `Inline.hs` and the `#+link`,
  anchor and search link inputs of `Meta.hs`, with 9 more probes,
  match pandoc 3.14 byte for byte under both models, except
  `#+title` with links, which waits for metadata (28.1); a
  headline's `CUSTOM_ID` waits for 26.5. Org citations (`[[cite:..]]`)
  and footnote references, which pandoc tries before links, are
  27.3. Not yet run on the BSDs.
- 2026-11-26, 26.3 checked against pandoc's tests: the 48 inputs of
  pandoc 3.14's `test/Tests/Readers/Org/Block.hs`,
  `Block/CodeBlock.hs` and `Block/Figure.hs` (25, 16 and 7), taken
  from the Haskell by a script, were run through pandoc and podoc.
  46 give the same JSON under `-O2` and `-OC`; the other 2 are the
  math environments read inline (`\begin{equation}`), Phase 27.4.
  Nothing in 26.3 needed changing.
- 2026-11-26, Phase 26.5: the headline tree in `PdOrg`, as pandoc's
  `DocumentTree`: headlines with TODO keywords (`#+todo`,
  `#+seq_todo`, `#+typ_todo`; with no `|` the last keyword is done;
  the first sequence replaces TODO/DONE), priorities, tags, planning
  lines (`p:`; text after the last timestamp makes them a paragraph)
  and property drawers (`CUSTOM_ID`, `ID`, `CLASS`, `UNNUMBERED`, the
  other keys lowercased; a key needs a space after its colon, and one
  bad line fails the drawer); the root drawer's properties are kept
  for metadata, the first of a key winning. `COMMENT` trees,
  `arch:`, `#+select_tags` and `#+exclude_tags` (the first use
  replacing `export` / `noexport`), `todo:`, `tags:` and `H:` (list
  items below the level). Identifiers are unique across the
  document, the root header included; `PdMdInline.IdentifierExt`
  makes them with `+gfm_auto_identifiers` and `+ascii_identifiers`.
  Ten case tests (`org-headlines-todo`, `-sequences`, `-attrs`,
  `-planning`, `-select`, `-exclude`, `-options`, `-ids`, `-gfm-ids`,
  `-ascii-ids`; JSON from pandoc 3.14). `make test` passed under
  `-O2` and `-OC`: 421 case tests. pandoc 3.14's
  `Block/Header.hs` (27 inputs) matches byte for byte under both
  models, with 22 earlier probes and 9 new ones. Of `Directive.hs`
  and `Meta.hs` (34 and 38), 45 match; the other 27 are `f:` and
  `tex:` (27.3, 27.4) and document metadata (28.1). Not matched:
  an emoji's alias in an identifier (docs/user/differences.md,
  "Later"); a `#+title` that has the same identifier as a headline
  (`intro-1`) waits for 28.1. Not yet run on the BSDs.
- 2026-11-26, Phase 27.3: notes, citations, macros, export snippets
  and inline source in `PdOrgInline`. Footnote references
  `[fn:name]` and `[1]`, inline notes `[fn::text]` and
  `[fn:name:text]`, resolved at the end against the definitions
  (`PdOrg`'s note blocks now go to `I.AddNote`); a missing note is
  the text `[fn:name]`, merged with the `Str`s around it (`Resolve`
  walks with `A.mergeWalk`); `f:nil`. Citations, with `citations`:
  org-cite `[cite/style/variants:prefix; @key suffix; ...]`, the
  styles that change a citation (`text`, `noauthor`), the global
  prefix and suffix, the affixes' balanced brackets; org-ref
  `mode:key,key` and `[[mode:key][pre::suf]]`; the `Cite`'s content
  is the raw text as pandoc's `B.text` makes it. `#+MACRO`
  definitions and `{{{name(args)}}}`: `$N` placeholders (below 1 as
  1), a missing argument shifting the rest as pandoc's
  `alternate` does, `\,` and `\\` in arguments, depth 15, an unknown
  macro left as text. Export snippets `@@format:text@@` (over lines
  and paragraphs) as `RawInline`. Inline source
  `src_lang[options]{code}`: options as pandoc's `blockOption`s, a
  bad one failing the whole, the first `:exports` deciding,
  `org-language` when the language is translated. `#+BIBLIOGRAPHY`
  and `#+NOCITE` set only metadata, so they moved to 28.1; the body
  around them already matches. Seven case tests
  (`org-inline-notes`, `-notes-nil`, `-snippets`, `-src`, `-macros`,
  `-citations`, `-citations-off`; JSON from pandoc 3.14). `make test`
  passed under `-O2` and `-OC`: 428 case tests, 23 round trips, 10
  image tests, 20 mermaid tests. 306 probes (pandoc 3.14's
  `Inline.hs` inputs, 125, with its note, header, directive and meta
  inputs and 51 of my own) give the same results under both models:
  260 match pandoc byte for byte; the other 46 are math and LaTeX
  (27.4: `\cite`, `$x$`, and `\c` in a macro's expansion, which is a
  LaTeX command) and metadata (28.1: `#+title`, `tex:`). Not yet run
  on the BSDs.
- 2026-11-26, Phase 27.4: math and LaTeX in `PdOrgInline`, so Phase
  27 is done. `$x$` (`math1CharBetween`) and `$text$`
  (`mathTextBetween`, at most two new lines) with Org's border and
  post characters, `$$x$$`, `\(x\)` and `\[x\]`, in pandoc's order
  after the line break. Org entities, `\name` with trailing braces
  dropped, from `PdEntities` with texmath's six exceptions; `e:nil`
  leaves the text. The 24 math environments of pandoc's
  `LaTeX/Math.hs` (`\begin{equation}`, to the first `\end{name}`) as
  raw LaTeX, any other `\begin`, `\end` and `\and` as text. Every
  other command as `RawInline latex`, ending where
  `PdMdInline.RawTeXEnd` (split from `RawTeX`, which is unchanged)
  ends it; `tex:nil` drops it, `tex:verbatim` makes it a `Str`
  (decision 57). The commands kept raw where pandoc uses texmath are
  listed in docs/user/differences.md, with two `%` cases of the
  markdown reader found on the way. Six case tests
  (`org-inline-math`, `-entities`, `-entities-nil`, `-latex`,
  `-latex-nil`, `-latex-verbatim`; JSON from pandoc 3.14). `make
  test` passed under `-O2` and `-OC`: 434 case tests, 23 round trips,
  10 image tests, 20 mermaid tests. 440 probes give the same results
  under both models; 409 match pandoc byte for byte. Of the other
  31, 21 are metadata (28.1: `#+title`, `#+bibliography`, `tex:` in
  metadata) and 10 decision 57 (`\dots`, `\textit{...}`, `\c` in two
  macro expansions, `\alpha{x}` and the like, `\begin {equation}`, an
  unclosed `\bar{`, `%` in braces). **Phase 27's done-when**: of the
  125 inputs of pandoc 3.14's `test/Tests/Readers/Org/Inline.hs`,
  123 match; the 2 others are decision
  57's `\dots` and `\textit{Emphasised}`. Not yet run on the BSDs.
- 2026-11-26, Phases 26 and 27 on the BSDs: commit 19c15b0, from a
  `git archive`, built with `gmake` and tested with `gmake test`
  under `-O2` and `-OC` on FreeBSD 15.1 (amd64 and arm64), NetBSD 11.0 (amd64 and i386) and OpenBSD 7.9
  (amd64 and i386). Every host passed under both
  models: 434 case tests, 23 round trips, 20 mermaid tests, and the
  image tests its converters allow (9 on FreeBSD and NetBSD, 7 on
  OpenBSD; the rest skipped).
- 2026-11-26, Phase 28.1: Org metadata in `PdOrg`, as pandoc 3.14's
  `Meta.hs` reads it. `#+TITLE`, `#+SUBTITLE`, `#+AUTHOR`,
  `#+DESCRIPTION`, `#+KEYWORDS`, `#+INSTITUTE`, `#+NOCITE` and
  `#+HEADER-INCLUDES` are lines of inlines (`lineOfInlines`, read in
  place, so emphasis or math may run on to the next line), each
  added to the key's inlines after a SoftBreak (`collectLines`);
  `#+DATE` replaces. `#+EMAIL`, `#+CREATOR`, `#+LANGUAGE` (`lang`),
  `#+LATEX_CLASS` (`documentclass`) and `#+LATEX_CLASS_OPTIONS`
  (`classoption`, without `[` and `]`) are strings, the last one
  winning. `#+BIBLIOGRAPHY` strings, `#+LATEX_HEADER` and `_EXTRA`
  (raw LaTeX) and `#+HTML_HEAD` and `_EXTRA` (raw HTML) go into a
  list (`collectAsList`; `header-includes` mixes both ways as pandoc
  does). `author:nil`, `email:nil` and `creator:nil` drop their key at
  the end (`metaExport`), the root property drawer's keys too;
  `date:`, `title:`, `toc:` and `num:` are ignored, as by pandoc.
  pandoc joins the lines with Haskell's `++`, which merges nothing,
  while the walk that resolves links merges inlines as the Inlines
  monoid does: the SoftBreaks between lines are held as marked Spans
  until the links are resolved (an empty `#+title:` line gives two
  SoftBreaks, as in pandoc). Links, notes, macros and anchors in
  metadata resolve as in the text. Nine case tests:
  `org-meta`, `-lines`, `-export`, `-headers`, `-properties`,
  `-resolve` (JSON from pandoc 3.14) and `org-meta-standalone`
  (`-s`, its markdown, plain and ConTeXt output byte for byte as
  pandoc 3.14's). With `-s`, the HTML and ms output differ from
  pandoc 3.14's only where podoc's templates are pandoc 3.10's (the
  version line and the HTML style sheet). `make test` passed under
  `-O2` and `-OC`: 443 case tests, 23 round trips, 10 image tests,
  20 mermaid tests. 492 probes give the same results under both
  models; all match pandoc but the 10 decision-57 ones of Phase
  27.4. The 21 metadata probes that differed before now match, as do
  46 new ones. Not yet run on the BSDs.
- 2026-11-26, pandoc 3.14's templates: of the templates podoc
  carries, only `styles.html` differs between 3.10 and 3.14 (dark
  colours with `light-dark()` and their variables, no `@media print`,
  `currentColor` rules). `data/templates/styles.html` is now 3.14's
  with podoc's `code-proportional` block kept before `hr`;
  `src/PdDefaults.Mod` rewritten by `tools/mktemplates`;
  `PandocVersion` (`pandoc-version`) is `3.14`. pandoc 3.14 also
  truncates an HTML table's width (3.10 rounded it): `PdHtml.Table`
  does too. The 12 `-s` expected files and 5 with table widths were
  rewritten and compared with pandoc 3.14: the same but for the known
  differences (ms's `\f[CR]` and `.br` before bookmarks, podoc's
  aligned code) and math: pandoc 3.14's HTML writer defaults to
  MathML (3.10's to plain math), so podoc's `-s` HTML keeps the
  `.display.math` rule. That is recorded in differences.md; the user
  chose to keep plain-text math (decision 61), MathML is in "Later".
  `make test` passed under `-O2` and `-OC`: 443 case tests, 23 round
  trips, 10 image tests, 20 mermaid tests.
- 2026-11-26, Phase 28.2: Org `#+INCLUDE` in `PdOrg.Include`, as
  pandoc 3.14's `include` and `insertIncludedFile` do. The line is
  `#+INCLUDE:`, a quoted name (no tab or new line), alphanumeric
  words and `:key value` pairs; a line that is not all of these
  is a `RawBlock org`. `example` (with anything after it) gives a
  CodeBlock, `export` nothing, `export FORMAT` a RawBlock, `src` a
  CodeBlock, classed only with exactly one word after it; anything
  else (`EXAMPLE`, unknown words) reads the file's blocks with the
  headline tree, in the includer's state (identifiers, macros, notes,
  tags, metadata from the root's property drawer), its root dropped,
  with no new lines added at its end, so that a last paragraph is
  Plain. They are resolved when included, as `runF` does: a note
  defined after the include in the including file stays `[fn:1]`.
  `:minlevel N` shifts the headers after `H:` has made list items of
  deep headlines; those at level 0 or less become Para; N that is not
  a number shifts nothing. `:lines "a-b"` drops the value's first and
  last characters and reads lines a to b-1 (`"3"` gives nothing,
  `"-2"` the first line, `"3-"` the third to the end, `"1-2" junk`
  every line). The BOM and CRs are removed, tabs kept. The name is
  looked for in the directory of the including source's name, which
  for an included file is the name as its line gave it (so
  `sub/a.org`, included as `sub/a.org`, finds `sub/b.org`, but
  included from there as `a.org`, looks for `./b.org`), as pandoc
  does. A missing file warns `Could not load include file F at NAME
  line N column 1`, the place after the line, and reads nothing; in
  a list item or other text read with `parseFromString`, NAME gets
  `_chunk` and N counts from that text's start, as in pandoc. A file
  already being included ends podoc with `Include file loop at
  "NAME" (line N, column 1)`, status 64. Four case tests,
  `org-include`, `-args`, `-missing` and `-loop`, with their files in
  `test/cases/org-include`; their JSON is pandoc 3.14's and the
  messages pandoc's after `podoc: `. 24 probes (`:lines`, export,
  `src`, notes, links, `:minlevel` with `H:`, emphasis at the start
  of an included file and after it, standard input, several inputs)
  give the same JSON and status as pandoc under both models. `make
  test` passed under `-O2` and `-OC`: 447 case tests, 23 round trips,
  10 image tests, 20 mermaid tests. Not yet run on the BSDs.
- 2026-11-26, Phase 28.3: reporting for the Org reader (decision 58).
  pandoc 3.14's Org reader gives two warnings, an unknown export
  option and a missing include file; podoc already gave both, and
  the probe (`--verbose`, org to JSON) showed pandoc's reader adds
  no `[INFO]` lines. With `-t html|ms|context|plain`, pandoc's
  writers add "Not rendering" lines, which no podoc writer gives for
  any reader, and its LaTeX reader `Skipped '\foo' at chunk line 1`
  lines for commands decision 57 keeps raw; both are listed in
  differences.md. `--unknown=warn|error` (`PdOrgInline.Unknown`)
  reports unknown keywords (`RawOrgLine`), unknown `#+BEGIN_` blocks
  (the generic `Div`), undefined macros (`MacroCall`) and the LaTeX
  commands kept raw (`InlineLaTeX`), each once, at its start, with
  the file, line and column in characters; `error` stops at the
  first with status 64. Positions in nested texts follow an origin
  stack that `PdOrgInline.Push` (under `Enter`) records for each
  text: exact in list and definition items, block and drawer
  contents, verse lines, link descriptions, citation affixes,
  `charsInBalanced`, table cells and included files (their names
  without a leading `./`); a macro's expansion reports the call, and
  a second `#+CAPTION:` the first; other texts the place the reader
  had reached in the enclosing one. Two case tests,
  `org-unknown-warn` (with `test/cases/org-unknown/inc.org`) and
  `org-unknown-error` (status 64). `--unknown=warn` over the 759
  `.org` files in the user's directories (the 663 and podoc's
  own tests) ended only the two include loop tests (64), with the
  same 301 lines under both models: 135 unknown keywords (`#+STARTUP`
  29, `#+TAGS` 14, `#+PROPERTY` 13, `#+COLUMNS` 7, `#+TITLE` with no
  colon, ...), 138 LaTeX commands, 14 blocks, 6 macros. Also: the
  nested include directory question went to "Later". `make test`
  passed under `-O2` and `-OC`: 449 case tests, 23 round trips, 10
  image tests, 20 mermaid tests. Not yet run on the BSDs.
- 2026-11-26, Phase 28.4: the corpus. `tools/orgcorpus` reads every
  `.org` file in the user's directories but podoc's own (663),
  each in its own directory, with pandoc 3.14 and podoc, `-f org -t
  json`, and compares output, warnings and status; `tools/orglatex`
  tells a file that differs only by decision 57 (podoc's raw LaTeX
  where pandoc has texmath's inlines, the text around it the same)
  from others. Three bugs it found, fixed:
  - emphasis: an end character right after the start
    (`////`, `**` runs, `__ ... c_`) does not close, as pandoc's
    `many1Till` checks `notFollowedBy' end` first; inside emphasis the
    enclosing character counts as a post character there;
  - headline identifiers come from the title resolved against the
    notes (`PdOrgInline.ResolvedCopy`), as pandoc's `runF` runs first:
    an undefined `[10]` is text in the identifier, a defined one a
    Note, skipped;
  - raw TeX after a command (`\tape0.`): `PdMdInline.TeXDimen` reads
    a dimension as pandoc's `dimenarg` does (a word starting with a
    digit, then `.` and a word only if a word follows), so the `.` is
    not taken. This was the markdown reader's too; case test
    `raw-tex-dimen`, and `tools/compare json` gives the same 150 of
    182 as before.
  `tools/bench org`'s generated inputs found two quadratic searches,
  fixed: notes and anchors were linear lists, searched for each
  reference (12,000 notes 4.57 s, 12,000 targets 3.82 s, under
  `-OC`). Notes are in a 4,093-bucket table now, the newest
  definition first as before; anchors, which backtracking can take
  back, are indexed when a link is resolved, from the list's head to
  the head last indexed, and indexed again if that is gone (0.11 s
  each). Case tests `org-inline-emphasis-runs`,
  `org-headlines-ids-resolved` and `org-notes-anchors-defined` (notes
  defined twice, an anchor in emphasis that fails), with pandoc
  3.14's JSON. After the fixes, under `-O2` and `-OC`: 663 files,
  662 the same, 1 differing only by decision 57 (`\exp`, which
  texmath reads as a function name); no other difference in output,
  warnings or status. pandoc's 36 command tests that read Org hold 58
  conversions: all 58 give pandoc's output, warnings and status
  under both models (two need their include files beside them). The
  fixtures `test/org-select-tags.org`, `tables.org` and `writer.org`
  give pandoc's JSON. The 289 inputs of pandoc 3.14's
  `test/Tests/Readers/Org/*.hs`: 283 give pandoc's JSON and warnings,
  4 differ only by `podoc: ` before the warning, 2 by decision 57
  (`Inline.hs`'s `\dots` and `\textit`). docs/user/podoc.md describes
  `-f org`; AGENTS.md and the research document say the reader is
  done. A missing rST `include` at the end of a file is reported a
  line early (found on the way), now in "Later". `make test` passed
  under `-O2` and `-OC`: 453 case tests, 23 round trips, 10 image
  tests, 20 mermaid tests.
  The ms and ConTeXt writers were slow on headline-heavy Org input
  (the largest file ×10: ms 7.0 s, ConTeXt 3.9 s, against 1.3 s for
  json), nearly all of it collection of ropes built a character at a
  time. `PdRoff.EscapePDFString` and `PdRoff.ToAscii`, and
  `PdConTeXt.ToLabel` and `EscUrl`, now fill a buffer and make one
  rope; `PdMs.Header` makes the bookmark only when a PDF engine is
  set and the backlink only for the table of contents, where each is
  written. ms went to 2.8 s and ConTeXt to 2.6 s; the output is the
  same, byte for byte, as HEAD's on that input, pandoc's
  `testsuite.txt` and `writer.markdown` and non-ASCII headings, for
  ms (`-s --toc`, `-V pdf-engine=pdfroff` and `=groff`,
  `--number-sections`), mom and ConTeXt, under both models. 2026-11-26:
  `make test` passed under `-O2` and `-OC` on Fedora and on
  the six BSDs, FreeBSD 15.1, NetBSD 11.0 and OpenBSD 7.9, from the working tree
  with all of the above: 453 case tests, 23 round trips, 20 mermaid
  tests, and 9 image tests (7 on OpenBSD, which lacks pdfmom 1.23;
  the conversions skip without rsvg-convert, img2pdf or magick). This
  covers 28.1, the 3.14 templates, 28.2 and 28.3 as well.
  `tools/bench org` (2026-11-26, after the fixes, under a 12G cap):
  podoc `-OC` was 5.2× pandoc's speed to 55× on pandoc's `writer.org`,
  3.1–3.5× on `tables.org`, 3.2–5.0× on the largest Org file and
  2.3–3.5× on it ×10, in 4–50% of the memory, and
  6–13× on the 12,000-item inputs; `-O2` as fast or faster. Results
  in docs/developer/performance.md's "Org mode", and change 9.
- 2026-11-28: Phase 29, pic diagrams through mppic, planned at the
  user's request (decisions 62 to 65): `-F mppic`; ms and mom get the
  pic, wrapped in `.PS` and `.PE` where it has none; ConTeXt gets
  mppic's MetaFun, with `--troff-text` by default and
  `\usecolors[x11]` once; other formats keep the code block. One
  question is left for the phase's start: placing a `figname`
  graphic. Nothing is built yet.
- 2026-11-28: the user chose to place a `figname` graphic where its
  block is (decision 66), settling Phase 29's open question.
- 2026-11-28: Phase 29.1 done. `PdPic.Draw`, run for `-F mppic`
  (`PdOptions` keeps it; given to `--lua-filter` it is a file, status
  83), makes each `pic` code block a raw ms or mom block: its text as
  it is when a line is `.PS` followed by the end of the line, a blank
  or `<`, and otherwise between `.PS` and `.PE`. Other formats keep
  the code block (ConTeXt until 29.2). `PdPdf.HasPic` now also finds
  `.PS` followed by a blank or `<`, so `.PS 2` gets groff's `-p`;
  checked by hand: `-t ms` and `-t mom` with `-o x.pdf` draw a block
  without `.PS`, one with `.PS 2`, and one with `.PS <file` (groff
  reads the file in the line's place, so the file holds its own `.PS`
  and `.PE`). `tools/runpic`: 6 tests (ms, mom, html, markdown, no
  filter, `--lua-filter mppic`) from `test/pic`. `make test` passes
  under `-O2` and `-OC`: 453 case tests, 23 round trips, 10 image
  tests, 20 mermaid tests and 6 pic tests.
- 2026-11-28: Phase 29.2 done. For `-t context`, `PdPic` runs `mppic
  -S --troff-text -o FILE` (no `--troff-text` under `text=tex`) in
  podoc's directory, so that `.PS <file` finds its file as groff does,
  with the block's text on standard input as it is: mppic reads a text
  with no `.PS` line as one picture, so its messages give the block's
  own line numbers (the plan had the troff form, with `.PS` and `.PE`
  added; the drawing is the same). mppic's standard error is passed on
  as warnings; a status other than 0 leaves the code block, with a
  warning; mppic missing gives one warning. The raw `context` block
  starts with `\usecolors[x11]` in the first one drawn, and has
  `\useMPgraphic{NAME}` after each `\stopuseMPgraphic`. The setting
  `text` is looked up as decision 52 says, by a new module,
  `PdDiagram`, which now also serves `PdMermaid` (its lookup, warnings,
  `PassOn` and `WriteFile` moved there; `podoc ignores mermaid ...`
  is unchanged). Tests: a stand-in mppic in `test/pic/bin`, and 7 more
  runs in `tools/runpic` (context, no filter, the settings, a bad
  `-V pic-text`, ms ignoring the settings, mppic missing); and,
  where the real mppic, `context`, `groff` and `pdftotext` are found,
  PDFs made with ConTeXt and from ms whose text has the pictures'
  labels and not their pic (skipped otherwise; checked both ways).
  Checked by hand: a document with a coloured box, `\fB` text, a
  `text=tex` block and a `figname` block typesets with ConTeXt, and
  the page looks right. `make test` passes under `-O2` and `-OC`, with
  ConTeXt in the PATH: 453 case tests, 23 round trips, 10 image
  tests, 20 mermaid tests and 15 pic tests.
- 2026-11-28: Phase 29.3 done, and with it Phase 29.
  `docs/user/podoc.md` has a "pic diagrams" section after "mermaid
  diagrams" (the formats, `.PS` lines and `.PS <file`, `-S`, colours,
  `\usecolors[x11]` and `figname`, the setting `text` and its lookup,
  failures) and a `-F mppic` row in the filter table;
  `differences.md`'s filters item names `mppic`, which has no pandoc
  filter beside it; AGENTS.md's Status says Phase 29 is done, and its
  reference table lists mppic. Checked: pandoc renders the new section
  as intended; groff's pic(1) says pic is in safer mode by default.
  `make test` (from a `git archive` of 7d593a3, whose code and tests
  are this phase's) passes under `-O2` and `-OC` on FreeBSD amd64 and arm64, NetBSD amd64 and i386, and OpenBSD amd64 and i386: 453 case
  tests, 23 round trips, 20 mermaid tests and 14 pic tests on each
  (pic pdf-context skipped: no mppic or context there; pdf-ms ran),
  with 9 image tests (7 on the OpenBSDs, as before).
- 2026-11-28: version 0.1.0. `--version` says `podoc 0.1.0` (it said
  `0.1`); `main` is tagged `v0.1.0`, signed. `make test` passes under
  `-O2` and `-OC`: 453 case tests, 23 round trips, 10 image tests, 20
  mermaid tests and 15 pic tests.
- 2026-11-28: decisions 67 to 69, after drawing the pictures of a
  role-playing scenario (a scratch copy) in ms, mom and ConTeXt: pic
  pictures centred in ConTeXt, `.LP` before a pic block after a
  heading in ms, and pic text at 10 points in mom (`PdPic`;
  `test/pic/doc.md` has a block after a heading, and one after a
  heading in a block quote). Checked by hand: ConTeXt centres both
  `\startMPcode` and `\useMPgraphic` with the wrapper, and pdfmom
  draws a picture's text at 10 points and the next paragraph at
  mom's size. `make test` passes under `-O2` and `-OC`: 453 case
  tests, 23 round trips, 10 image tests, 20 mermaid tests and 15 pic
  tests.
- 2026-12-01: `PdContext` renamed `PdTemplateContext` (with its test,
  `PdTemplateContextTest`), as its file differed from `PdConTeXt`'s
  only in case, which macOS's default file system cannot hold.
  AGENTS.md's Conventions now forbid file names that differ only in
  case; `git ls-files | sort -f | uniq -di` lists none. `make test`
  passes under `-O2` and `-OC` (after `make clean`): the unit tests,
  453 case tests, 23 round trips, 10 image tests, 20 mermaid tests
  and 15 pic tests.
  `make test` (from a `git archive` of e66d8f2) passes under `-O2`
  and `-OC` on FreeBSD amd64 and arm64, NetBSD
  amd64 and i386, and OpenBSD amd64 and
  i386: the unit tests, 453 case tests, 23 round trips, 20
  mermaid tests and 14 pic tests on each, with 9 image tests (7 on
  the OpenBSDs).
- 2026-12-02: Phase 30, pic diagrams as SVG and PNG in HTML, planned
  at the user's request (decisions 70 to 76): with `-F mppic`, HTML
  output gets each pic block as an image, drawn by `groff -p -Tpdf`,
  cropped with Ghostscript and made SVG (the default) or PNG by
  pdftocairo, chosen with the setting `format`; markdown and the
  other formats keep the code block. The pipeline was tried by hand
  on Fedora (groff 1.25.0): both formats crop cleanly. Nothing built
  yet.
- 2026-12-02: Phase 30.1 done. For `-t html`, `PdPic` draws each pic
  block as `pic-images/<sha1>.svg`: `groff -p -Tpdf -P-p100i,100i`,
  with `.pl 100i` (so that a tall or wide picture is not cut off by
  the page) and `.lf` (so that pic's messages give the block's own
  line numbers, as `<standard input>`) before the block's troff form,
  on its standard input; `gs -sDEVICE=bbox`; `gs -sDEVICE=pdfwrite
  -dFIXEDMEDIA` with a `PageOffset`, 4 points of margin; `pdftocairo
  -svg`. gs's standard output and error both go to one file, since
  its errors are on the first. The image keeps the block's
  identifier and attributes but `text`, `format` and `dpi`. A missing
  program: a warning naming each; a failing one, its messages and a
  warning; a picture with no bounding box, a warning; each block
  stays a code block. `PdDiagram` now holds what `PdMermaid` and
  `PdPic` share for images (`ImageName`, `Place`, `ImagePara`).
  Tests: stand-in `groff`, `gs` and `pdftocairo` in `test/pic/bin`;
  `tools/runpic` shows the images' contents and adds `html` (now
  images), `html-cached`, `html-fail` (`test/pic/html.md`: kept
  attributes, groff's warning and error, an empty picture, gs and
  pdftocairo failing), `html-missing`, `html-no-gs`,
  `html-no-filter` and `plain`; `markdown` and `plain` run with no
  programs in the PATH. Where the real programs are installed,
  `svg-real` checks a 2 by 1 inch box comes out 154 by 82 points
  (±2). Tried by hand with the real programs on `test/pic/doc.md`:
  every picture drawn and cropped, `.PS 2` and `.PS <fig.pic`
  included; a 20-inch picture whole; errors as warnings. `make test`
  passes under `-O2` and `-OC` on Fedora: the unit tests, 453 case
  tests, 23 round trips, 10 image tests, 20 mermaid tests and 22 pic
  tests. The user documentation is Phase 30.3's.
- 2026-12-02: Phase 30.2 done. `PdPic` looks up `format` (`svg`, the
  default, or `png`; decision 71) and, for PNG only, `dpi` (192 by
  default; decision 74) as decision 52 says, warning of a bad value
  and taking the next place. A `dpi` must be a whole number from 1 to
  2400, against a PNG too large to draw (decision 74, accepted by
  the user). A PNG is `pic-images/<sha1>.png`,
  the SHA-1 of the block's text, a new line and `format png dpi N`
  (so the same picture at another resolution is another file), drawn
  with `pdftocairo -png -singlefile -transp -r N`. Its `width`, in
  px, is read from the PNG's header (pixels × 96 / dpi, rounded), so
  that an image found from an earlier run gets it too; the HTML
  writer writes `width="205"`, as pandoc writes a `px` width. No
  width is added when the block gives `width` or `height` (decision
  74, accepted by the user, so that a height alone does not distort
  the picture).
  `PdDiagram.ImagePara` takes the width (`""` for none; `PdMermaid`
  passes none). Decision 77: a block with a `.PS` line holding `<`,
  the word `copy` or a line starting `.so` is drawn on every run,
  written over its image. Tests: the stand-in `pdftocairo` writes a
  PNG header, 410 by 200 pixels, for `-png`; `tools/runpic` shows a
  PNG's first 24 bytes in hexadecimal and adds `png`
  (`test/pic/png.md`: the map `pic`, `pic.diagrams.<id>`, the
  block's `width` and `height`, a bad `format`, three bad `dpi`s,
  `dpi` ignored for SVG), `png-cached` (widths from the files, no
  program), `png-vars` (`-V pic-format=png -V pic-dpi=96`), `redraw`
  and `redraw-again` (`test/pic/redraw.md`: the images of a second
  run made stale; only the ordinary block's is kept, and `.PS
  <file`, `copy "file"`, `.so` and a string with "copy" are drawn
  again); `html-cached` now shows `.PS <fig.pic` drawn again, which
  without the programs stays a code block, with their warnings.
  `png-real`, where groff, gs and pdftocairo are installed, checks a
  2 by 1 inch box: 206 px shown, about 411 pixels (it passed). Tried
  by hand with the real programs under both models: each setting's
  place, the warnings, PNGs at 96 and 192 dpi with the right sizes
  and widths, the temporary directory left empty. `make test` passes
  under `-O2` and `-OC` on Fedora: the unit tests, 453 case tests, 23
  round trips, 10 image tests, 20 mermaid tests and 28 pic tests.
- 2026-12-02: Phase 30.3 done, and with it Phase 30. docs/user/podoc.md:
  the requirements list names groff with `gropdf`, Ghostscript and
  `pdftocairo` for pic diagrams in HTML; "pic diagrams" gains HTML
  among the formats and a section "Images for HTML" (the programs,
  `format` and `dpi` with a table and an example, the width, the
  images' names and their reuse, decision 77's blocks drawn again,
  the settings dropped from the image, the failures);
  docs/user/differences.md's mppic entry says HTML gets SVG or PNG
  images. AGENTS.md's Status says Phase 30 is done. `tools/runpic`
  now squeezes `od`'s blanks, since FreeBSD's and OpenBSD's `od` pad
  its columns differently from GNU's. `make test` passes under `-O2`
  and `-OC` on FreeBSD 15.1, amd64 and arm64,
  NetBSD 11.0, amd64 and i386 and OpenBSD 7.9, amd64 and i386: the unit tests, 453 case
  tests, 23 round trips, 9 image tests (7 on the OpenBSDs, with no
  pdfmom of groff 1.23 or later), 20 mermaid tests and 27 pic tests
  (`pdf-context` skipped: no ConTeXt). `svg-real` and `png-real`
  ran and passed on all six, with their groff, Ghostscript and
  poppler. On the NetBSDs, `/usr/pkg/bin` must come before
  `/usr/bin` in the PATH: base groff 1.19.2 has no `-k`, and a first
  run with it failed the image test `pdf-eps` with status 43.
- 2026-12-02: version 0.2.0, after Phase 30. `--version` says `podoc
  0.2.0`. `make test` passes under `-O2` and `-OC` on Fedora: 453 case
  tests, 23 round trips, 10 image tests, 20 mermaid tests and 28 pic
  tests.
- 2026-12-05: A Lout writer researched (`docs/research/polout-writer.md`)
  and its questions decided by the user (decisions 78 to 93); Phase
  31 planned. Tried with polout 0.3.0 while deciding: a four-level
  `@Book` exits 0; `{@Char quotesingle}` sets a straight quote between
  quoted words; `@Figure @Location { Display }` stays in place,
  `PageTop` floats; `@Eq` notation sets, TeX inside `@Eq` warns and
  is garbled but exits 0; a book's `@Introduction` works; a report's
  untitled `@Section` with `@BypassNumber {}` still takes a number,
  and `@Abstract` with `@AbstractTitle {}` holds leading text. No
  code yet. Later the same day the user replaced decision 85 (math as
  `@Eq` in `$...$`) with `eq` code blocks, drawn as images for the
  other formats by `-F polout-eq` (decisions 94 to 97), planned as
  Phase 32. Tried with polout 0.3.0: `@Illustration { @Eq { ... } }`
  under `polout -8 -S -PDF` gives a PDF the equation's size (66 by
  31 points), which `pdftocairo` makes into a clean SVG and PNG; a
  lone `@Eq` with only `bsf`'s setup fails ("initial font must have
  family, face and size").
- 2026-12-05: Phase 31.1 done. `PdLout` writes `-t lout` (no
  template until 31.4, so `-s -t lout` ends with status 97);
  `PdOptions` takes `.lout` for `-o` and refuses
  `--pdf-engine=lout` with status 6; the general filter's `box` and
  `keep` are `@DP @RawLeftDisplay @Box` and `@OneRow` for lout, and
  its `for-format` knows lout. Displays are written raw
  (`@RawIndentedDisplay`, `@RawLeftDisplay`, `@RawQuotedDisplay`)
  after `@DP`, and lists end with `@RawEndList` (and start raw when
  first in a container), so that no gap is doubled by the next
  `@PP`; a no-break space is `~` (`{}~` when not after a word, a
  space in a line block), as Times Base has no U+00A0; ids and links
  are quoted tags, `@PageMark` and `@CrossLink`. Tables (warned
  about) and images (their description) wait for 31.2. `make test`
  passes under `-O2` and `-OC` on Fedora: 463 case tests (new: the
  `.lout` of inlines, blocks, lists, links and edges, and
  lout-words, lout-headings, lout-blocks, lout-wrap and
  filter-general-lout), the round trips, 10 image tests, 20 mermaid
  tests and 28 pic tests. Every `.lout` case was set by polout 0.3.0
  (`-8 -PDF`, three runs, inside `@Doc @Text`) and looked at: no
  warnings except the task-list boxes (U+2610, U+2612), which Times
  lacks (fonts are 31.5's). The user accepted
  the writer's choices as decisions 98 to 107.
- 2026-12-05: Phase 31.2 done, with the user's decisions 108 (ask
  polout for widths; images at their natural size or an absolute
  width meanwhile) and 109 (26 columns). Tables are `@Tbl`, a format
  per row, so that spans (`@StartHSpan`, `@StartVSpan`,
  `@StartHVSpan`) are written as they are, rules on the head's cells
  and an empty last column, so that a table is no wider than its
  contents. Images are `@IncludeGraphic`, `Np @Wide @Scale` for a
  width. `PdImages.ConvertToPng` converts local images other than
  PNG and JPEG for `-t lout`: SVG through `rsvg-convert` and
  `pdftocairo -r 192`, PDF through `pdftocairo`, others through
  `magick` (polout draws a PNG at the density it records). Figures of
  one image are written as ms writes them, or as `@Figure` with
  `lout-figure-location` (decision 84); an `eq` code block is `@Eq`
  in a centred display. `make test` passes under `-O2` and `-OC` on
  Fedora: 470 case tests (new: lout-tables, lout-wide-table,
  lout-images, lout-eq, and lout-figures-pagetop, -display and -bad;
  links and filter-general-lout now with their image and table), the
  round trips, 13 image tests (new: lout-stdout, lout-file and
  lout-convert), 20 mermaid tests and 28 pic tests. The tables,
  images, figures (in place and `PageTop`) and the equation were set
  by polout 0.3.0 (`-8 -PDF`, three runs, with `tbl` and `eq`
  included) and looked at. Found while checking: dsf centres a figure
  within its own width, so a `PageTop` figure with a short caption
  sits at the left margin, in C Lout 3.40 as in polout; polout ends
  with "assertion failed (105)" and status 10 on `@Tbl`'s spans
  (`@StartHSpan`, `@VSpan` and the rest) without `@SysInclude { tbl
  }`, as C Lout 3.40 does ("assert failed in FAPO HSPAN/VSPAN",
  status 1); without spans the symbols are only unknown, status 0
  (corrected later that day: status 1 had been pdftoppm's).
- 2026-12-05: Phase 31.3 done. `PdLout` highlights code as the other
  writers do (`PdCode`, `Sh.CodeStyle`): a block in `lines @Break`,
  in `@F` for `none` and `mono` and in the body's font for
  `proportional`, reserved words `{@B {...}}` and comments
  `{@I {...}}` a line at a time; inline code in `@F`, highlighted
  with a language. Proportional blocks are aligned by `PdCodeAlign`,
  each line in `@OneRow`, each piece at a tab gap `|Nft` (its column
  times `code-column`) after `|Gf {}` (`code-gap`), both read as
  numbers from the variable or metadata field. Lout cannot measure
  text into a length, so `elastic` and `hybrid` are written as
  `fixed`, as HTML does (tried: tab gaps and `/` column marks; an
  invisible copy of the text would need `white @Colour`); decision
  110. `lout-code: packages` (decision 83) writes a block whose
  first class Lout's packages know as `@CP`, `@Python` and the rest,
  `style { fixed }` or `{ varying }` by the code style, with
  `straightquotes { Yes }`, between `@Begin` and `@End`; Pascal
  and Modula-2 (whose packages are not filters), other languages,
  inline code, `none`, and text holding `@End` keep podoc's own.
  Fixed on the way: `Words` now splits at line ends as at spaces, so
  that a quoted word no longer runs across a code block's line end.
  `make test` passes under `-O2` and `-OC` on Fedora: 482 case tests
  (new: the `.lout` of align-fixed, -elastic, -hybrid and -none and
  of highlight-languages, -mono, -proportional, -cmd and -meta;
  lout-code-packages, lout-code-measures and lout-code-bad), the
  round trips, 13 image tests, 20 mermaid tests and 28 pic tests.
  Every new `.lout` was set by polout 0.3.0 (`-8 -PDF`, `-S` but for
  the packages, whose setups were included by hand) with status 0
  and looked at: alignment, faces and straight quotes as intended.
  The polout session reports assertion 105 fixed in its working tree
  (its bugs 84 and 85), not yet released.
- 2026-12-05: Phase 31.4 done. `data/templates/default.lout`,
  podoc's own (in `PdDefaults` through `tools/mktemplates`), writes
  the setup in the document with `@SysInclude { docf }`, `reportf`
  or `bookf` by the format, which the writer gives as `lout-doc`,
  `lout-report` or `lout-book` from `documentclass` (decision 90),
  with `lout-lang` (BCP 47 to Lout's names; `nb` and `nn` give
  Norwegian, codes Lout lacks are warned about), `lout-pagetype`
  from `papersize`, `lout-fontsize` from `fontsize`, `toc` and
  `numbersections` (decision 111). `--top-level-division` (decision
  112's warnings for divisions a format lacks); a book's chapters
  each with `@BeginSections` and four levels; `.preface`,
  `.introduction` and `.appendix` (decision 92) with their own
  depths; parts as `@PartNumber`, `@PartTitle` and `@PartText` on
  the next chapter or appendix, a part with none written as a
  chapter with a warning. Leading text (decision 91): a report's in
  `@Abstract` (decision 113 without `-s`), a book's as
  `@Introduction` or, with `lout-leading: preface`, `@Preface`.
  Found while checking: Lout keeps one preface and one introduction
  (`@PrefacePlace` takes one galley; another is lost without a
  message), so a second is warned about and written as a chapter
  (decision 115). `make test` passes under `-O2`
  and `-OC` on Fedora: 495 case tests (new: lout-doc-standalone,
  lout-doc-numbered, lout-report, lout-report-leading,
  lout-report-bare, lout-book, lout-book-preface, lout-parts,
  lout-division-bad, -book and -invalid, lout-setup-bad and
  lout-template, a user's template), the round trips, 13 image
  tests, 20 mermaid tests and 28 pic tests. polout 0.3.0 (`-8
  -PDF`, four runs, each document in its own directory for its
  `lout.li`) set the doc, report and book cases, the report with
  contents and cover sheet, the unnumbered book, the parts and the
  preface with status 0 and no messages, and they were looked at:
  contents, introduction and preface, part pages with Roman
  numerals, no numbers without `-N`, the abstract with the leading
  text, the cover sheet.
- 2026-12-05: Phase 31.5 done. `PdLoutFonts` writes `mainfont`'s
  and `monofont`'s `@FontDef`s, families `PdMain` and `PdMono`, to
  `<stem>-fonts.ld` beside the output, or `podoc-fonts.ld` with a
  warning for standard output (decision 116), and sets
  `lout-fontdb`, `lout-mainfont` and `lout-monofont`, which
  `default.lout` uses for `@Database @FontDef`, `@InitialFont` and
  `@FixedWidthFont`; only with a template. Faces from
  `mainfontoptions` and `monofontoptions` (a string or a list),
  then from the name (`Regular` replaced, or `-Bold` and the like
  added; Italic then Oblique), else the regular face with a warning
  (decision 117); files found as decision 118 says, a file not
  found, not `.otf` or `.ttf`, or not readable (a collection, no
  PostScript name) warned about and Lout's font kept; `@Name` the
  name table's name ID 6, Windows Unicode English first (decision
  119). Found while checking: Lout's `@I` sets the face `Slope`,
  undoing `@B`, so strong inside emphasis and emphasis inside strong
  are now written `@BI` (eight case tests' expected `.lout` changed,
  with `default.lout`'s comment). `make test` passes under `-O2` and
  `-OC` on Fedora: 495 case tests, the round trips, 13 image tests, 20
  mermaid tests, 28 pic tests and 6 new font tests
  (`tools/runfonts`: from the metadata, run in the fonts'
  directory, from variables with standard output, and missing,
  unreadable and nameless fonts, and no template). polout 0.3.0
  (`-8 -PDF -S`) set a document with `mainfont:
  NotoSerif-Regular.ttf` and `monofont: DejaVuSansMono.ttf`, found
  in `~/.fonts`, with status 0 and no messages; pdffonts showed
  NotoSerif, -Bold, -Italic, -BoldItalic and DejaVuSansMono
  embedded, and the page was looked at. Lout's Times gave
  Times-BoldItalic for `@BI`. With `mainfont: DejaVuSans.ttf` the
  task-list boxes ☐ and ☒ show (decision 106).
- 2026-12-05: Phase 31.6 done. `-t lout -o x.pdf`, or
  `--pdf-engine=polout`, runs `polout -8 -a -PDF [-S] -I <the
  input's directory> [--pdf-engine-opt ...] -o output.pdf input.lout`
  in podoc's temporary directory (`PdPdf`), with the fonts' database
  written there too (decision 116), and images other than PNG and
  JPEG converted to PNG (`PdImages.ConvertPng`); `-S` unless
  `lout-code: packages`. It runs again while the messages differ
  from the previous run's (before the first, none), at most 4 times
  or `lout-runs` (1 to 99; anything else warned about and 4 used).
  Tried with polout 0.3.0: a document with contents and a note took
  3 runs (run 2's messages repeat in run 3, and the contents appear
  in run 3); `lout-parts`' book gave messages in run 1, none in run
  2, messages again in run 3, and none in run 4, so stopping at the
  first silent run would stop too early. The last run's messages are
  passed on: those that mean text was lost as warnings (" deleted
  (", " deleted from here", "replaced by space", "replacing with
  empty object", "EPS file ignored", "page will overflow", "so has
  no ink"), the others under `--verbose` (among them "unresolved
  cross reference", "@Scale inserted", "cannot open file"). polout's
  status 1 gives "Error producing PDF.", its messages and status 43;
  polout missing, status 47. The ": undefined symbol in database file
  lout.li" message comes from a lout.li left by another document
  with other packages (a doc's, read by a book): podoc's fresh
  temporary directory cannot give it. Tests: `tools/runlout`, 16 with
  a stand-in polout (`test/lout/bin/polout`) that prints the messages
  the input's raw Lout asks for and records each run's arguments:
  the runs settling, `--verbose`, `--pdf-engine=polout` with
  `--pdf-engine-opt`, a silent first run, at most 4 runs,
  `lout-runs` 1, 6, 0 and `two`, the messages kept and dropped, `-S`'s
  absence with `lout-code: packages`, images, the fonts' database in
  the temporary directory, a failure and polout missing; and one with
  the real polout and pdftotext: every case with a `.lout` (status
  0) made into a PDF, its polout warnings and the plain text's words
  missing from the PDF's text compared with
  `test/lout-expected/real.out`. Only `lists` (☐ and ☒ have no
  glyph in Times, decision 106) and `lout-wide-table` (its narrow
  columns' paragraphs deleted) give warnings; the words missing are
  `lout-eq`'s equations' source, `lout-tables`' `{#tbl:aligned}`,
  `lout-template`'s template text and the wide table's deleted
  columns. `opt-engine-bad`'s list of engines now has polout. `make
  test` passes under `-O2` and `-OC` on Fedora: 495 case tests, the
  round trips, 13 image tests, 20 mermaid tests, 28 pic tests, 6
  font tests and 17 Lout tests.
- 2026-12-05: Phase 31.7 done, and with it Phase 31.
  docs/user/podoc.md has a "Lout" section (the formats and headings,
  parts, leading text, tables, images, figures, `eq` blocks, code, the
  template's variables, the settings `lout-code`,
  `lout-figure-location`, `lout-leading` and `lout-runs`, fonts, and
  PDF through polout with its messages), polout 0.3.0 or later in the
  requirements, `-t lout` and `--top-level-division` among the
  options, and `--extract-media`'s place for converted images checked
  by running podoc. docs/user/differences.md gains PDF through polout.
  AGENTS.md's reference table names polout. The real check in
  `tools/runlout` now sorts and compares its words in the C locale:
  FreeBSD's collation ordered `doc` and `Doc` differently from
  Fedora's, the only difference it found; `test/lout-expected/real.out`
  is updated to match. `make test` passed on Fedora under `-O2` and
  `-OC` (495 cases, 23 round trips, 13 image, 20 mermaid, 28 pic, 6
  font and 17 Lout tests, the real check with polout 0.3.0 among
  them), and on the six BSD VMs, from a tar of the working tree:
  the six BSD hosts, each 495 cases,
  23 round trips, 20 mermaid, 27 pic, 6 font and 16 Lout tests (the
  real check skipped: no polout), with 11 image tests (9 on the
  OpenBSDs). On FreeBSD amd64, polout 0.3.0 (`git archive v0.3.0`) built into
  a scratch prefix, and with it the real check passed, 17 of 17 Lout
  tests. FreeBSD arm64 took about an hour to build podoc under the two
  models (about 13 minutes for everything on 2026-11-26); its tests
  then took about 8 minutes. Phase 32 next.
- 2026-12-05: Phase 32.1 done. `PdEq` (`-F polout-eq`, run in the
  filter order from `podoc.Mod`; `PdOptions` takes the name as it
  takes `mppic`) sets each `eq` code block, for ms, mom and ConTeXt,
  with `polout -8 -a -S -PDF` in a temporary directory, on decision
  96's `@Illustration { @Eq { ... } }`, into `eq-images/<sha1>.pdf`,
  made only if it is not there, and makes the block a Div with the
  class `eq` holding a paragraph of the image (decision 120).
  `PdShared.EqImage` finds such a Div, and the writers set it as a
  centred display: ms `.LP` and `.PDFPIC`, with `.pdfhref M` for an
  identifier when there is a PDF engine; mom `.PDF_IMAGE -C`, with
  `TARGET`; ConTeXt `\startalignment[middle]` around
  `\dontleavehmode{\externalfigure[...]}` (without
  `\dontleavehmode` the figure stayed in vertical mode and was not
  centred), with `\reference` for an identifier. polout's `-a`
  messages are rewritten to the block's own line, with its `#id`
  (decision 121); status not 0, or a missing or empty PDF, leaves a
  code block with a warning; polout missing, one warning. Checked by
  hand, with polout 0.3.0: PDFs from ms (groff), mom (pdfmom) and
  ConTeXt show both equations of a test document centred, at their
  natural size, between paragraphs; `--extract-media` copies
  `eq-images/` under its directory and the output names the copies.
  `tools/runeq`, with stand-ins for polout and (for mom's image size)
  pdfinfo in `test/eq/bin`, from `test/eq` against
  `test/eq-expected`: ms, mom, ConTeXt, the images found again with
  no polout (the blocks that failed still look for it, so one
  warning), `--extract-media`, markdown, plain, HTML and Lout keeping
  the blocks, no filter and polout missing; and, where polout and
  pdfinfo are installed, that x² + y² = r² is a page between 50 and
  60 by 9 and 15 points. `make test` passed on Fedora under `-O2` and
  `-OC` (495 cases, 23 round trips, 13 image, 20 mermaid, 28 pic, 12
  eq, 6 font and 17 Lout tests; the real eq check among them). Phase
  32.2 next.
- 2026-12-06: Phase 32.2 done. `PdEq` now sets `eq` blocks for HTML
  too: polout's PDF goes through pdftocairo, `-svg` or `-png
  -singlefile -transp -r <dpi>`, into `eq-images/<sha1>.svg` or
  `.png` (a PNG's name hashes the text with its format and dpi, as
  pic's), with a PNG's `width` in px from its header unless the block
  gives a width or height (decision 74). The Div gets `style="text-align:
  center"` (decision 122) and the image's alt is the block's text on
  one line (decision 123). The settings `format` (svg, png) and `dpi`
  (1 to 2400, 192 by default), as an attribute, `eq.diagrams.ID`,
  `-V eq-format` or the `eq` map (decision 96), bad values warned
  about and ignored; ms, mom and ConTeXt drop them. pdftocairo
  missing, one warning, and the blocks stay; its failure, its message
  passed on and the block stays. `PngSetting`, `DpiSetting` and
  `PngWidth` moved from `PdPic` to `PdDiagram`, shared by both.
  Checked by hand: headless Chromium shows the equations of a
  standalone page centred between paragraphs. `tools/runeq` gains a
  stand-in pdftocairo and the tests html (SVG), html-cached,
  html-png (`-V eq-format=png -V eq-dpi=96`), html-settings
  (`test/eq/html.md`: attributes, a bad format and dpi, a width,
  pdftocairo failing), html-missing (no pdftocairo) and
  html-no-polout; and, where polout and pdftocairo are installed,
  real-svg: x² + y² = r² is an SVG between 50 and 60 by 9 and 15
  points (55 by 12). `make test` passed on Fedora under `-O2` and
  `-OC` (495 cases, 23 round trips, 13 image, 20 mermaid, 28 pic,
  17 eq, 6 font and 17 Lout tests; the real checks among them;
  real-svg added and run after, 18 of 18 under both). Phase 32.3
  next.
- 2026-12-06: Phase 32.3 done, and with it Phase 32.
  docs/user/podoc.md has an "Equations" section after "pic diagrams"
  (`eq` blocks, what each format gets, the identifier, polout's input
  and options, `format` and `dpi`, the images' names and
  `--extract-media`, messages and failures), `-F polout-eq` in the
  filter table, polout and pdftocairo among the optional programs,
  and the Lout section says it sets `eq` blocks with or without the
  filter; podoc reads both changed documents without a warning.
  docs/user/differences.md names `polout-eq` among podoc's own
  filters. polout 0.4.0 was released on 2026-12-06 and installed in
  `~/.local/bin`; with it `make test`'s eq tests (18 of 18) and Lout
  tests (17 of 17, the real check among them) passed on Fedora under
  `-O2` and `-OC`. On the six BSD VMs, from a tar of the working
  tree, `make test` passed under `-O2` and `-OC`, first with no
  polout: the five x86 BSD hosts, each 495
  cases, 23 round trips, 20 mermaid, 27 pic, 16 eq, 6 font and 16
  Lout tests (the real checks skipped), with 11 image tests (9 on the
  OpenBSDs); FreeBSD arm64 the same, with 11
  image tests, in 81 minutes. Then polout 0.4.0 (`git archive v0.4.0`)
  was installed in `~/.local/bin` on those five, and with it
  `make test` passed again on each, now 18 eq tests (real and
  real-svg) and 17 Lout tests (real).
- 2026-12-10: Rope helpers moved into Ropes (Ropes' PLAN.md, Phase
  E1.4), with the Ropes poc library from Ropes commit 49d7cb3
  installed for both models. The writers' private `CatS` gave way to
  `Ropes.AppendString`, their `ToBuf` to `Ropes.ToChars` (their `Buf`
  is now `Ropes.Chars`, and `PdWords.Scheme` takes an open array), and
  `PdShared.IntRope` and `StartsWith` to `Ropes.FromInt` and
  `HasPrefix`. `PdMdWriter` uses `Make`, `LongestRun`, `Lines` and
  `TrimSet` (with every character up to the space, as before);
  `PdFilters`' subs use `ReplaceAll`, so an empty key no longer loops
  for ever; `PdMdBase.PutRope` (new, behind `PdMdInline.PutRope`),
  `PdInclude.PutRope` and `PdRst.CatRope` copy with `Blit` instead of
  a `Fetch` per character; `PdRst` uses `HasPrefix` and `HasSuffix`,
  `PdInclude` `HasPrefix`, `PdLout.HasEnd` `ContainsPattern`,
  `PdHtml.Pad` `PadLeft`, `PdRoff.Extension` `RIndexSet`,
  `PdMdBase` and `PdOrg` `LowercaseAscii`, and PdOrg's two class
  splitters one `AddClasses` on `FindToken`. The template tests use
  `Ropes.Write`, `MatchAt` and `ContainsPattern`. Kept:
  `PdMs`/`PdMom.StartsWithChar` and the last-character checks in
  `PdEq` and `PdPic` (one `Fetch` each); `PdEq.OneLine`, which, unlike
  `CollapseBlanks`, keeps a form feed; `PdRst.Trim` and `TrimR`, whose
  white space differs from Ropes'; the UTF-8 `LowerRope`s of `PdRst`
  and `PdOrg`. `make test` passed on Fedora under `-O2` and `-OC`, as
  before the change: 1240 `ok` lines, 495 of 495 cases, 23 round
  trips, 13 image, 20 mermaid, 28 pic, 18 eq, 6 font and 17 Lout
  tests. Not run on the BSD VMs.
- 2026-12-10: Case mapping is now pandoc's. Data.Text's `toUpper` and
  `toLower` are full mappings without context: ß gives SS, İ gives i
  and U+0307, and Σ always gives σ. pounicode now exports that as
  `Utf8Strings.UpperRunes` and `LowerRunes` (SpecialCasing's entries
  with no language and no condition), and the Ropes library
  `ropesutf8` adds `RopesUtf8.UpperFull` and `LowerFull` over them.
  The template's `uppercase` and `lowercase`, the markdown writer's
  capitals, `PdRoff`'s small caps and `MapCase`, `PdRst`'s and
  `PdOrg`'s `LowerRope`s, and `PdMdInline`'s reference keys and
  identifiers use them; the private `Upper` and `Lower` procedures
  are gone. That fixes three differences from pandoc: `ΟΔΟΣ` lowered
  to `οδος` (pandoc `οδοσ`), small caps of `Straße` were `S\s-2TRAßE\s0`
  (pandoc `S\s-2TRASSE\s0`), and `[x][İSTANBUL]` matched
  `[istanbul]`, which pandoc's key does not. The case `unicode-case`
  (`.html` and `.ms`, from pandoc 3.14) covers all three, and fails
  on each with the previous commit's podoc. The note in
  `differences.md` that small caps use the simple mapping is gone.
  `make test` passed on Fedora under `-O2` and `-OC`: 497 of 497
  cases, 23 round trips.
- 2026-12-11: The hash tables keyed by ropes are now the Ropes
  library's `RopeTables` (its PLAN.md's E3), which grow from 13
  buckets in place of a fixed 4093. `PdMarkdown`'s identifiers and
  headers, `PdMdWriter`'s identifiers, `PdOrg`'s identifiers,
  `PdOrgInline`'s notes (`Add`, a newer definition shadowing an older)
  and anchors, `PdRst`'s identifiers, substitutions, citations and
  notes, and `PdRstInline`'s reference keys use it; each module's
  `Bucket` and table size are gone. `PdRst`'s notes keep document
  order with one entry per ref holding its queue, from which a `[#]`
  or `[*]` reference takes the first. The new case `rst-note-auto`
  (`.json`, the same as pandoc 3.14's) covers that queue, which no
  case reached: it fails with the queue's head left in place. `make
  test` passed on Fedora under `-O2` and `-OC`, as before the change,
  with 498 of 498 cases.
- 2026-12-11: version 0.3.2, after the move to `RopeTables`: a patch
  release, since building needs a newer Ropes and output is unchanged.
  `make test` and `make distcheck` passed on Fedora under `-O2` and
  `-OC`. On the six BSD VMs, from `git archive`s of pounicode, Ropes
  and podoc, pounicode and Ropes (with `ropesutf8` and `RopeTables`)
  were installed, which the VMs had lacked since 0.3.1, and Ropes'
  `test-poc` passed. Then `make test` passed under `-O2` and `-OC` on
  each: 498 cases, 23 round trips, 20 mermaid, 27 pic and 6 font
  tests, with 11 image tests (9 on the OpenBSDs). Over ssh,
  `~/.local/bin` is not on the PATH, so polout was not found and the
  eq and Lout tests ran 16 and 16. Run again with it on the PATH, they
  ran 18 and 17 on the five x86 BSD hosts. FreeBSD arm64
  has no polout, so 16 and 16 are its full set; it took 141 minutes.
  Released as a signed tag, `v0.3.2`, with a GitHub release.
- 2026-12-15: Phase 33, PDF through poroff (decisions 125 to 128).
  `make test POROFF=../poroff/build/bin` passed on Fedora
  under `-O2` and `-OC`, with 498 cases, 23 round trips and 13 of 13
  poroff tests under each; without poroff, 12 of 12, the real check
  skipped. A document with a table,
  an image, sub- and superscripts, strikeout, a pic diagram and an
  `eq` block, set by poroff on A4, looked right; `a4l` and `letterl`
  give landscape pages (842x595, 792x612) filled by troff. The ms
  writer put the text after display math's `.RE` on the `.RE` line,
  where troff takes it as an argument and loses it, as pandoc 3.14's
  fallback does: it now starts a line of its own (the user's #2a; case
  `inlines`, docs/user/differences.md).
- 2026-12-17: The two image items of `000-todo.org` (decision 129).
  Warnings about an image that could not be converted name it as the
  document does, and `-t lout` warns of a local image it does not
  find. Only warnings changed, so only expected `.err` and `.errors`
  files did; `tools/runimages` has a new test, `lout-elsewhere`. The
  version is 0.4.0. `make test` passed on Fedora under `-O2` and
  `-OC`, with the real poroff and polout: 498 of 498 cases, 23 round
  trips, 14 image, 20 mermaid, 28 pic, 18 eq, 6 font, 17 Lout and 13
  poroff tests. On the BSD VMs, the first runs of Phase 33 there, poc
  0.21.0 refused the libraries poc 0.20.0 had built, so pounicode,
  ArgParser and Ropes were rebuilt and installed on all six. Then
  `make test` passed under both models on the five x86 BSD hosts: 498 cases, 23 round trips, 20 mermaid, 27 pic,
  18 eq, 6 font, 17 Lout and 12 poroff tests (the real poroff is not
  on the VMs), with 12 image tests (10 on the OpenBSDs). On FreeBSD arm64
  (arm64, no polout) it passed too, with 16 eq and 16 Lout tests: 40
  minutes for `-O2` and 93 for `-OC`, side by side. Then polout
  (its HEAD, 43477ba, version 0.4.0: v0.4.0 itself no longer builds
  against the installed pofonts) was installed on FreeBSD arm64, after
  rebuilding polibz (built by poc 0.19.0) there, and `make test`
  passed again under both models with the same counts as FreeBSD amd64's,
  18 eq and 17 Lout tests: 41 minutes for `-O2` and 103 for `-OC`.
- 2026-12-17: Phase 34 done (decision 130): ConTeXt's
  `--top-level-division` and `context-figure-location`. The output
  for `default`, `section`, `chapter` and `part`, each with no
  options, `-s --toc`, `--toc-depth=1 -N` and `--toc-depth=6`, is
  byte for byte pandoc 3.14's under both models. PDFs made through
  `--pdf-engine=context` put figures at the top, at the bottom, on a
  page of their own, here and forced, all unnumbered, and `-N --toc`
  works with each division. `make test` passed on Fedora under both
  models: 503 cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18
  eq, 6 font, 17 Lout and 13 poroff tests, and the unit tests. The
  same day, at 0be7653, it passed under both models on the six BSD
  VMs, all with polout now: 503 cases, 23 round trips, 20 mermaid, 27
  pic, 18 eq, 6 font, 17 Lout and 12 poroff tests, with 12 image tests
  (10 on the OpenBSDs). On Debian arm64 (a Raspberry Pi; its
  ArgParser and Ropes rebuilt for poc 0.21.0 first) the cases, round
  trips, mermaid, font, poroff and unit tests passed, and 16 eq and
  16 Lout tests (no polout). Four failed, images `pdf-eps` and pic
  `pdf-ms`, `png-real` and `svg-real`: Debian's `groff-base` has no
  `-Tpdf` device. A first run of the unit tests with `make -j2`
  failed, two test programs compiling `PdCode` in `build/O2/test` at
  once; without `-j` they passed.
- 2026-12-17: Debian arm64 again, with groff 1.25.0 built from its release
  tarball in a directory of its own (as on Fedora) first
  in the PATH, and polout (HEAD, 01fad3c): under both models the unit
  tests, 503 cases, 23 round trips, 12 image, 20 mermaid, 6 font, 17
  Lout and 12 poroff tests passed, 26 of 27 pic and 17 of 18 eq tests;
  `pic svg-real` and `eq real-svg` failed, its poppler 25.03's
  `pdftocairo` writing the SVG's size with no unit. Fixed by decision
  131: `PdDiagram.SvgPoints`; the stand-in `pdftocairo`s in
  `test/pic/bin` and `test/eq/bin` now write a size with no unit.
- 2026-12-18: decision 131 tested. `make test` passed on Fedora under
  both models: 503 cases, 23 round trips, 14 image, 20 mermaid, 28
  pic, 18 eq, 6 font, 17 Lout and 13 poroff tests (with `POROFF`), and
  the unit tests. On Debian arm64, with its poppler 25.03, the pic and eq
  tests passed under both models, `pic svg-real` and `eq real-svg`
  with them: 27 pic (no mppic or context: `pdf-context` skipped) and
  18 eq tests.
- 2026-12-18: Phase 35 done (decisions 132 and 133, poroff's #10a):
  `--pdf-engine=poroff` makes the PDF with poroff's `dpdf`, or with
  `-V poroff-pdf=ps2pdf` with `dpost` and `ps2pdf` as before. `make
  test` passed on Fedora under both models: 503 cases, 23 round trips,
  14 image, 20 mermaid, 28 pic, 18 eq, 6 font, 17 Lout and 20 poroff
  tests (`poroff real` with `POROFF` at poroff's build tree, 1cf2c7a,
  through `dpdf`: the same messages and words as through `dpost` and
  `ps2pdf`), and the unit tests. By hand, the real `dpdf` drew a PNG
  at 200 dpi, a JPEG, an SVG and a PDF given to `.BP` as they are,
  and a GIF converted to PDF, each at the size `PictureSize` gave.
  The same day, at f36559a, `make test` on the six BSD hosts, under both models: 503 cases, 23 round trips,
  20 mermaid, 27 pic, 18 eq, 6 font, 17 Lout and 19 poroff tests
  (`poroff real` skipped: no poroff) and the unit tests passed, and 12
  of 13 image tests (10 of 11 on the OpenBSDs). `images lout-convert`,
  run now that the VMs have `rsvg-convert` and `pdftocairo`, failed
  in the test itself: the file lists were sorted in the locale's
  order (fixed: `LC_ALL=C sort` in every tools/run* script, and
  `lout-convert.files` in bytewise order), and OpenBSD's `head` has
  no `-c` (fixed: `dd`). With both fixes the image tests passed on
  Fedora and the six hosts (`-O2`): 14, 13 and, on the OpenBSDs, 11.
- 2026-12-22: Phase 36 done (decision 134): poroff's commands are
  looked for as `potroff` and so on, then by their bare names. On
  Fedora, under both models, 503 cases, 23 round trips, 14 image, 20
  mermaid, 28 pic, 18 eq, 6 font, 17 Lout and 23 poroff tests passed,
  and the unit tests, `poroff real` with the `po` commands installed
  on 2026-12-18. poroff was then installed again, at f3b548f, whose
  troff warns of each character no font has (its Phase 17.12), and
  `real.out` made again: 121 such warnings and a line of their trace
  more, and nothing else changed; the 23 poroff tests pass with it
  under both models, so `poroff real` needs a poroff of 110837a or
  later. Not run on the BSDs.
- 2026-12-22: Phase 36 on the BSDs, at ff62056 with poroff f3b548f:
  `make test` passes on the five x86 BSD hosts
  (FreeBSD arm64 not finished). `poroff real` with poroff installed there
  passes on all but FreeBSD amd64, which failed it over Arabic and CJK words:
  FreeBSD's `tr` keeps letters outside ASCII where GNU's splits at
  them. With `LC_ALL=C` it splits as GNU's does (tried there); the
  test with that change (Phase 37) is not yet run there.
- 2026-12-22: Phase 37 done (decision 135). On Fedora, under both
  models, 503 cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18
  eq, 6 font, 17 Lout and 26 poroff tests passed, and the unit tests,
  `poroff real` with poroff's build tree at its Phase 17.15,
  committed as 8c27526; an older poroff has no `-mpdf`, and its troff stops. Not
  run on the BSDs.
- 2026-12-22: decision 136 done. On Fedora, under both models, the same
  tests passed, 29 of them poroff's. Not run on the BSDs.
- 2026-12-22: decisions 137 and 138 done. On Fedora, under both models,
  the same tests passed, 34 of them poroff's. Not run on the BSDs.
- 2026-12-22: Phase 38 done (decision 139). On Fedora, under both
  models, 507 cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18
  eq, 6 font, 17 Lout, 39 poroff and 20 mm tests passed, and the unit
  tests, with poroff's build tree at its Phase 17.16 and groff 1.25.0.
  240 documents made as the ten kept were (which are among them), and the 41 cases
  with ms output that make a document, were set through both engines
  with no error and no word lost but those ms loses too and words
  hyphenated in a table's cell. With `.DS` put back in the template and
  its `.FE` left as groff's, 9 of the 20 mm tests fail. Not run on the BSDs.
- 2026-12-22: Phase 39 done (decision 140). On Fedora, under both
  models, 507 cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18
  eq, 6 font, 17 Lout, 43 poroff and 20 mm tests passed, and the unit
  tests, with poroff's build tree at 28f96e2 and groff 1.25.0. The ten
  documents of `test/mm` on statement paper with margins of 0.5 to 0.75
  inches, through both engines, and through ms, had every word on the
  page. Not run on the BSDs, but for `pdftotext -bbox` on one PDF.
- 2026-12-22: Phase 39 at 28f0309, with poroff 68cd99b, passes on the
  five x86 BSD hosts. Not run on FreeBSD arm64.
- 2026-12-31: a bug fixed in `default.mm`, for poroff only (found in
  Lost-Worlds' digest PDFs). mm ends a page's text at one trap, `)n`,
  `:m` above the paper's end, and sets its foot at another, `)b`, at
  `:r`. A last line may stop as much as a line past the first. With
  `margin-bottom`, the template put them as little as one unit apart, so
  a line could pass both, and the page lost its number; and the text ran
  into the margin. Now `:m` is a line above the margin and always more
  than a line from `:r`, with or without `margin-bottom` (type of 14
  points lost numbers without it), and both are set after `.S`, at the
  body's line height. groff's mm had neither fault. `tools/runmm` has
  new tests, `foot`, of page numbers and the margin, on pages of three
  heights: the four through poroff fail with podoc 0.5.0. On Fedora,
  under both models, 507 cases, 23 round trips, 14 image, 20 mermaid,
  28 pic, 18 eq, 6 font, 17 Lout, 43 poroff and 28 mm tests passed, and
  the unit tests. Not run on the BSDs.
- 2027-01-01: Phase 40 planned (decision 142), from trials with podoc
  0.5.0's ConTeXt output and ConTeXt LMTX 2026.12.16. No code yet.
- 2027-01-01: Phase 40.1 done: `PdXref`, the cases `xref*`,
  `tools/runxref` (`test/xref` set by the real ConTeXt with and without
  `-N`, and with chapters, contents and numbered figures; one figure
  goes to the page after the one it is written on) and
  "Cross-references" in `docs/user/podoc.md`. On Fedora, under both
  models, 513 cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18
  eq, 6 font, 3 xref, 17 Lout, 43 poroff and 28 mm tests passed, and the
  unit tests. Not run on the BSDs. 40.2 next.
- 2027-01-01: Phase 40.2 done: numbers and titles in HTML, with the cases
  `xref-html` (divs, unnumbered, hand-numbered, quoted and listed
  headings), `xref` and `xref-rst`. On Fedora, under both models, 515
  cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18 eq, 6 font, 3
  xref, 17 Lout, 43 poroff and 28 mm tests passed, and the unit tests.
  Not run on the BSDs. 40.3 next.
- 2027-01-01: Phase 40.3 done: "Cross-references" read over, and `make
  test` at a53cd6d, with poc 0.23.0, passed on the five x86 BSD hosts,
  under both models: 515 cases, and 1420 checks in all on FreeBSD amd64
  and NetBSD, 1388 on OpenBSD. The PDF tests of `tools/runxref` were
  skipped there, as they have no ConTeXt. Not run on FreeBSD arm64.
- 2027-01-01: Phase 40 at 5dfcae6 passes on FreeBSD arm64 too, with poc
  0.23.0, under both models: 515 cases and 1420 checks in all, in 18
  minutes. The PDF tests of `tools/runxref` were skipped (no ConTeXt).
- 2027-01-01: Phase 41 planned (decision 143), from trials with podoc's
  Lout output and polout 0.5.0. No code yet.
- 2027-01-01: Phase 41.1 done: `PdXref` for Lout, `PdLout.MakePlan`, the
  cases `xref*.lout` and `lout-marks`, and six PDFs made by polout 0.5.0
  in `tools/runxref` (a doc, without `-N`, a report, floating figures,
  a book, and a book with parts). On Fedora, under both models, 521
  cases, 23 round trips, 14 image, 20 mermaid, 28 pic, 18 eq, 6 font, 9
  xref, 17 Lout, 43 poroff and 28 mm tests passed, and the unit tests.
  Not run on the BSDs.
- 2027-01-01: Phase 41.1a done: links in Lout word by word (decision
  144), with the cases `lout-links` and `xref-title`, and a long link in
  `tools/runxref`'s book. On Fedora, under both models, 525 cases, and
  the other tests as for 41.1. Not run on the BSDs. 41.2 next.
- 2027-01-01: Phase 41.2 done: "In Lout" in `docs/user/podoc.md`'s
  "Cross-references", links in its "Lout", `differences.md` and
  `NEWS.md`. `make test` at e90db26, with poc 0.23.0, passed on the five
  x86 BSD hosts under both models: 525 cases, and 1462 checks in all on
  each, none failed or skipped, now that all have ConTeXt, mppic, img2pdf
  and a groff new enough. Not run on FreeBSD arm64.
- 2027-01-01: `make test` at 26515af passes on all six BSD hosts, FreeBSD
  arm64 among them, under both models, with poc 0.23.0 and polout's
  `main` at f5ad886 (0.5.0 and 9 commits): 525 cases, and 1462 checks in
  all on each, none failed or skipped. It took 2 to 3.5 minutes on the
  five x86 hosts and 23 on arm64. On Fedora, with the same polout, the
  Lout, cross-reference, equation and font tests pass again.
- 2027-01-01: Phase 42 done: mermaid diagrams in ms and mm through
  poroff (decision 145). `make test` passed on Fedora under both models:
  525 cases, 23 round trips, 14 image, 29 mermaid, 28 pic, 18 eq, 6
  font, 9 xref, 17 Lout, 43 poroff and 28 mm tests, and the unit tests.
  PDFs of three diagrams, from ms and mm, through `dpdf`, `ps2pdf` and
  groff, were looked at: the diagrams are the same size in each. Not run
  on the BSDs.
- 2027-01-01: Phase 42 corrected: an SVG's labels are outlines for ms and
  mm through poroff, and for Lout, where `rsvg-convert` ran the columns
  of an entity's attributes together in an SVG made with `mutool`.
  `tools/runmermaid`'s checks with the real programs no longer look for
  the diagram's words, which `pdftocairo`'s SVGs never had as text.
  `make test` passed on Fedora and on the five x86 BSD hosts under both
  models: 30 mermaid tests, the others as before, and 1482 checks in all
  on each, none failed or skipped.
- 2027-01-01: Phase 42 on FreeBSD arm64: `make test` passed under both
  models just before the change for Lout, 1480 checks, none failed or
  skipped, in 16 minutes; at 2b5e247, with it, the 30 mermaid tests
  passed under both models.
- 2027-01-01: mm through groff 1.23 fixed: its mm has no line between
  the text and the foot, as 1.24's has (`pg*below-text-gap`), so with
  `margin-bottom` a page's last line could be in the margin;
  `default.mm` adds the line where that register is not there. The mm
  tests passed with groff 1.23.0, 1.24.2 and 1.25.0 on Fedora, and with
  1.23.0 (Debian 13's) and 1.25.0 on Debian arm64, under both models.
  `make test` passed on Fedora under both, 741 checks each. Not run on
  the BSDs.
- 2027-01-01: `make test` at 208236b, with mermaid diagrams through
  poroff and Lout (Phase 42) and the fix for mm with groff 1.23, passes
  on all six BSD hosts under both models: 1482 checks in all on each,
  none failed or skipped. It took 2 to 5.5 minutes on the five x86 hosts
  and 22 on FreeBSD arm64.
- 2027-01-01: 0.6.1 released: the signed tag `v0.6.1` on d35d163, and a
  GitHub release with the tarball, `SHA256SUMS` and its signature. It
  has Phase 42, outlined labels in Lout's mermaid diagrams, and the fix
  for mm with groff 1.23. `make test` passed on Fedora under both
  models, 741 checks each, and so did `make distcheck` on `main`. The
  BSD hosts' run is the one at 208236b, above: after it only PLAN.md,
  NEWS.md's heading and the version changed.
- 2027-01-01: `make test` from 0.6.1's tarball passes on Debian arm64
  under both models, with groff 1.25.0: 1482 checks in all, none failed
  or skipped, in 5 minutes.
