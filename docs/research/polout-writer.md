# podoc and Lout: scope, possibilities and risks of a polout writer

Research done 2026-12-05. The question is whether podoc should write
Lout (`-t lout`) and make PDF from it with polout
(`--pdf-engine=polout`), always running polout with `-8`, so that it
reads its input as UTF-8. It covers what Lout and polout are, what a
writer would have to do, what it would give, and what could go
wrong.

Sources:

- polout at 0e766eb (version 0.1.0, Basser Lout 3.41), in
  `~/Repos/Oberon/polout`: its README.md, AGENTS.md,
  `docs/user/utf8.md`, `docs/user/differences.md`,
  `docs/user/programs.md`, `polout -u`, and lout's User's Guide in
  `manuals/user` (`typ_repo`, `typ_ordi`, `str_list`, `str_cros`,
  `bas_supe`, `bas_verb`, `bgr_incl`, `tbl_intr`, `tbl_mult`). These
  were only read.
- The installed polout (`~/.local/bin/polout`) and its library
  (`~/.local/lib/polout`: `include/doc`, `include/docf`,
  `include/dsf`, `maps/*.LCM`; for §5.7, `include/report`,
  `include/book`, `include/reportf` and `include/bookf`), and the
  installed C lout 3.41 (`/usr/bin/lout`), for one timing and E15's
  comparison.
- For E16, polout at 4736782, after two changes made the same day
  in answer to this note: acc0eda (polout bug 4, R12) and 4736782
  (Phase 14.7, polout's decision 42, R3). Their commits,
  `docs/developer/POLOUT-BUGS.md`, PLAN.md, NEWS.md and
  `docs/user/{utf8,programs,differences}.md` were read, and a clean
  copy (`git archive`) was built and installed in a scratch
  directory, since the installed polout predates both.
- pandoc 3.14, the program (`--list-output-formats`, `--help`), and
  its MANUAL.txt on `--top-level-division`.
- podoc at 3fdb5a6: `PdPdf`, `PdMs`, `PdMom`, `PdImages`, PLAN.md and
  `docs/research/pdfmom-backend.md`, whose shape this note follows.
- The user's three Lout files, found by name under `~/Repos` and
  `~/current`: `~/current/RPG/Tools/OVA/Fukiko-experiment.lout` and,
  under `~/current/RPG/Elric/old`, `Players/Summary/summary.lout` and
  `Scenarios/Akim/Lout/Akim.lout`. These were only read.

Section 4 lists the experiments. They were run in
`/usr/local/sw/tmp/claude-podoc-polout`, and E15 in
`/usr/local/sw/tmp/claude-podoc-loutfmt`; both have since been
removed. Section 5.7, on Lout's report and book formats, was added
the same day, and later E16, in
`/usr/local/sw/tmp/claude-podoc-polout2`, also removed, with what
polout's two changes of that afternoon settle (R3, R12).

**Decided** the same day: the user answered §9's questions with
polout 0.3.0 installed, and PLAN.md records the answers as
decisions 78 to 93 and the work as Phase 31. Where a decision
differs from this note (math as `@Eq` in `eq` code blocks, drawn
as images for other formats in a Phase 32, a book's leading text in
`@Introduction`, options for Lout's code packages and `@Figure`), the
decision holds.

## 1. Summary

- **pandoc has no Lout writer.** `pandoc --list-output-formats` lists
  none. Like mom (decision 27), a Lout writer would be podoc's own,
  with no oracle: every output choice is podoc's, and decision 3's
  "equivalent to pandoc's" cannot apply.
- **polout is the user's own port of Basser Lout 3.41 to Oberon-2**,
  built with poc, on the same systems as podoc (Linux and the three
  BSDs). It writes PostScript, PDF (`-PDF`) and plain text (`-p`).
  Beyond lout it reads UTF-8 under `-8`, reads OpenType and TrueType
  fonts, draws JPEG and PNG images and `@Graphic` PostScript in PDF,
  and makes PDF bookmarks. Under `-8` the document's files are UTF-8
  and the library's are bytes, and each character is set as its
  font's code (§2.3). The C lout has no `-8`, so a podoc that always
  passes `-8` can run only polout, not lout.
- **The user's writing builds do not use Lout.** The three Lout files
  the user has are hand-written (2023 and 2026), not pandoc builds:
  @Tbl and @Tab tables, tagged lists, footnotes, sections, `@Eq`. The
  case for the writer is that polout now exists and is the user's
  own, and that it makes PDF from a single program built with poc,
  with no groff, Perl, TeX or Ghostscript (§3).
- **The work is a writer about the size of `PdMom`** (733 lines, with
  `PdRoff`'s 729 shared with ms), a default template, and a fifth
  PDF engine in `PdPdf` that runs polout two or three times (§5,
  §6). Little of `PdRoff` carries over: Lout's escaping, font changes
  and tables are its own.
- **What the experiments found that a writer must handle** (§4):
  - Lout's special characters `" # & / @ \ ^ { | } ~` damage the text
    unless the word is quoted: `&` joins words, `#` starts a comment,
    `/` and `|` are operators.
  - Lout's fonts make ligatures of `--`, `---`, ` `` ` and `''`
    unless the word is quoted.
  - A word such as `cell@FootNote` is one word, not a word and a
    symbol: a symbol must be separated, as `cell{}@FootNote`.
  - Under Lout's default spacing, white space counts: indentation
    after a newline widens the gap. Paragraph text must not be
    indented.
  - `'` and `` ` `` are set as ’ and ‘ in every font, Courier too.
    polout 0.1.0 dropped `@Char quotesingle`, so code could not show
    a straight quote; since 4736782, under `-8`, `@Char quotesingle`
    and `@Char grave` set the font's straight quote and grave, and
    the writer writes them for `'` and `` ` `` (E16; §8, R3).
  - Only three heading levels exist (four in a book), they must nest
    without skipping, and `@Report` and `@Book` allow no text before
    their first section or chapter.
  - polout exits 0 after errors that drop text, such as an image too
    wide for the page, which it deletes (it exits 1 on a fatal
    error).
- **The main risks** (§8): no oracle; Lout's strict document
  structure against pandoc's free one; characters missing from the
  default PostScript fonts, set as spaces; straight quotes in code;
  cross references that take several runs; polout's exit status.
  Two risks found here were fixed in polout the same day: straight
  quotes (R3) and a book with four levels (R12). Both fixes are
  after polout 0.1.0, so podoc needs a later polout (R8).
- **Report and book** (§5.7): Lout's three document formats differ
  in the body the writer writes, not only in the setup the template
  writes, so one setting has to choose both. Templates for each are
  possible; pandoc's `--top-level-division` and `documentclass`
  give the setting.

## 2. Lout and polout

### 2.1 Lout

Lout is Jeffrey H. Kingston's document formatting system: a
functional language whose "galleys" flow text into pages, and a
library of packages written in it. A document includes a setup file
(`doc`, `report`, `book`, `slides`) and the packages it needs
(`tbl` for tables, `eq` for equations, `diag` for diagrams, `cprint`,
`python`, `oberon` and others for programs), then writes its text
with symbols:

    @SysInclude { tbl }
    @SysInclude { doc }
    @Doc @Text @Begin
    @LP
    Text with @I { italic }, a note.@FootNote { The note. }
    @BeginSections
    @Section @Title { One } @Tag { one } @Begin
    @PP
    See one @CrossLink { Section @NumberOf one }.
    @End @Section
    @EndSections
    @End @Text

What a pandoc document needs is all there:

| pandoc | Lout |
|---|---|
| Para | `@PP` (indented), `@LP` (not indented) |
| Header 1–3 | `@Section`, `@SubSection`, `@SubSubSection`, each `@Begin ... @End`, bracketed by `@BeginSections ... @EndSections` (and the sub- forms) |
| Header id, internal link | `@Tag { id }`, `id @CrossLink { text }` |
| external link | `"url" @ExternalLink { text }` |
| Emph, Strong, Code, SmallCaps, Underline | `@I`, `@B`, `@F`, `@S`, `@Underline` |
| Superscript, Subscript | `x{} @Sup { 2 }`, `H{} @Sub { 2 }` (infix) |
| Note | `@FootNote { ... }` (`@EndNote` exists too) |
| BulletList, OrderedList | `@BulletList`, `@NumberedList`, `@RomanList`, `@AlphaList` and their upper-case and parenthesised forms, `@ListItem`, `@EndList` |
| DefinitionList | `@TaggedList` (and wide forms) `@TagItem { term } { item }` |
| BlockQuote | `@QuotedDisplay` |
| CodeBlock | `@IndentedDisplay @F lines @Break { ... }`, or a program package |
| LineBlock | `lines @Break { ... }` |
| Table | `@Tbl` with `aformat`, `@Rowa`, spans, rules, page breaks between rows |
| Figure, Image | `@Figure @Caption { ... } @Begin ... @End @Figure`, `@IncludeGraphic file` |
| HorizontalRule | `@FullWidthRule` |
| table of contents | the setup's `@MakeContents { Yes }` and `@ContentsGoesHere` |
| language | `@InitialLanguage { English }`: hyphenation, quotes, "Section" |

Tables have at most 26 columns (cells are named `A` to `Z`;
`tbl_intr`). There are no sub-sub-subsections (`typ_ordi`).

### 2.2 polout

polout 0.1.0 is the port (README.md, AGENTS.md). Its output matches
lout's but for bugs it fixes, and it adds, after the port:

- PDF that draws what lout's leaves out: links, JPEG and PNG images,
  textures, and `@Graphic` PostScript through its own interpreter
  (so diagrams, graphs and equations draw in PDF), with `gs` for EPS
  it cannot run;
- OpenType and TrueType fonts, through `@FontDef`, embedded as
  subsets;
- UTF-8 input under `-8` (§2.3);
- PDF bookmarks for the headings;
- Ada and Oberon-2 for the program packages.

It needs only poc's runtime, libc and zlib, and builds and passes its
tests on atla and the six BSD VMs, as podoc does. The options a podoc
engine would use (`polout -u`): `-8`, `-PDF`, `-a` (messages as
`file:line:col: text`), `-r<n>` (n runs in one process, printing on
the last), `-S` (no `system()`), `-I`, `-D`, `-F`, `-C` (search
paths), `-o`, `-e`, `-z` (no compression) and `--option{value}` (set
a setup option, such as `--'@InitialFont{Times Base 10p}'`).

polout is GPL-3.0-or-later (it translates lout); podoc is BSD-3.
Running polout as a program keeps them apart. Linking polout's
modules into podoc (their `Lout*` names do not collide with `Pd*`)
would make the podoc binary GPL-3, and bring in zlib, pounix and
polibz; it is not considered further.

### 2.3 `-8`

Under `-8` (`docs/user/utf8.md`) the document's own files are read
as UTF-8 and the library's as bytes. A character is turned, when it
is set, into the code its font's `@Mapping` gives it. A character the
mapping lacks is set from the font's own glyph, if it has one; one
the font lacks is set as a space, with warning 37.80. Plain text,
messages and the cross-reference databases are UTF-8. A byte
sequence that is not UTF-8 is error 2.50.

Three things follow for podoc:

- podoc writes UTF-8 everywhere, so `-8` is right for every document,
  and podoc never needs to write `@Char` or `\ddd` for a character
  outside ASCII.
- A character below 128 is its own code in any font, and Lout's
  Latin-1 mapping (`LtLatin1.LCM`) gives code 39 to `quoteright` and
  96 to `quoteleft`. So `'` and `` ` `` are curly in every font (§8,
  R3).
- The default fonts are the PostScript base fonts' AFM metrics
  (Times, Helvetica, Courier). They have Latin-1 and some of Latin
  Extended-A (`Ł` was set), but no Greek, no `ő`, `ŵ`, `€` or emoji
  (§4, E1). Wider coverage needs OpenType fonts given by `@FontDef`.

## 3. What a Lout writer would give

- **PDF from one program built with poc.** podoc's PDF engines today
  need groff (with Perl for gropdf and pdfmom) or ConTeXt (with
  LuaTeX). polout needs neither, and builds where podoc builds: on a
  small system, `podoc -o x.pdf --pdf-engine=polout` would need only
  podoc and polout. That fits podoc's purpose ("to build wherever poc
  does").
- **What Lout typesets well:** paragraph breaking with hyphenation in
  many languages, footnotes, numbered sections with contents, cross
  references by tag, tables that break across pages, figures that
  float with numbered captions, and PDF links and bookmarks.
- **OpenType and TrueType fonts** in PDF, subset and embedded, which
  podoc's groff engines do only with font installation by hand.
- **Lout as an output in itself**, for a user who will edit it
  further: diagrams, graphs and equations can be added by hand to
  what podoc writes.
- **A second user for polout**, which tests it on documents it was
  not written for.

What it would not give over ms and mom: nothing the user's builds
need today. The user's PDF builds are ms; mom is there for the
typeset look.

## 4. Experiments

Each was a Lout file written by hand as a writer might write it, run
with `polout -8 -PDF` (or `-p`) two to four times, and read back with
`pdftotext -layout`, `pdfinfo` and `qpdf`.

- **E1. UTF-8 and the default fonts.** `café`, `naïve`, “quotes”,
  ‘single’, em and en dashes, `…` and `Ł` set in Times. `ŵ`, `α β γ`,
  `ő`, `€`, `♥`, an emoji and `漢字` were each set as a space, with
  "character U+... replaced by space (no code for it in font Times
  Base)". The run's exit status was 0.
- **E2. Special characters.** Unquoted `a/b`, `x|y` and `a&b` gave
  "/, | and & must be enclosed in double quotes"; `a&b` printed `ab`,
  and `Intro & Specials` in a title printed `IntroSpecials`. `a#b`
  dropped the rest of the line as a comment; `a{b` and `a}b` lost the
  brace; `a~b` and `a^b` lost the mark; `a\b` gave "character \
  outside quoted string"; `@foo` gave "symbol @foo unknown or
  misspelt" but printed. Quoted, each printed as typed: `"\""`,
  `"#"`, `"&"`, `"/"`, `"@"`, `"^"`, `"{"`, `"|"`, `"}"`, `"~"`,
  `"\\"`, `"@B"`, and a URL with `?`, `&` and `#`.
- **E3. Ligatures.** Unquoted, `---` became —, `--` –, ` `` ` and `''`
  “ and ”. Quoted (`"--"`, `"``"`), `--` stayed two hyphens and ` `` `
  became two ‘. `fi` and `ff` are ligatures, quoted or not, as they
  should be.
- **E4. Quotes in code.** In `@F` (Courier), in `@Verbatim` and in the
  `python` program package, `'x'` came out as `’x’` and `` `ls` `` as
  `‘ls‘`. `@Char grave` gave a grave; `@Char quotesingle` was dropped
  ("character "quotesingle" unknown in font Courier Base"):
  `LtLatin1.LCM` has no code for it, and `Std.LCM`, `LtLatin2.LCM` and
  `LtLatin3.LCM` do.
- **E5. Symbols glued to words.** `cell@FootNote { ... }` printed
  `cell@FootNote` and the note as text, in a table cell, a list item
  and a quotation alike. `cell{}@FootNote { ... }` made a note in each
  place.
- **E6. White space.** In a ragged paragraph, `a b`, `a` newline
  six spaces `b`, and `a    b` gave gaps of one, seven and four
  spaces: Lout's default `lout` spacing counts every space and the
  newline.
- **E7. Document structure.**
  - `@Report` with `@BeginSections` gave "symbol @BeginSections
    unknown" and a fatal error: a report's sections stand alone.
  - `@Report` with a paragraph before its first section: fatal, "no
    current font at word Before".
  - `@Doc` with text before `@BeginSections`: fine.
  - `@SubSubSection` directly inside `@Section`: "symbol
    @SubSubSection unknown", and the heading printed as text.
  - `@Report`'s default `@CoverSheet { Yes }` gives a page of its own
    for the title, then the title again on page 2.
  - A setup in the document, as a template would write it, in place
    of `@SysInclude { doc }`: `langdefs`, `bsf`, `dsf` and `docf`, the
    three `@Use` clauses with `@MakeContents { Yes }` and `@PageType
    { Letter }`, and `@SysDatabase @FontDef { fontdefs }`, worked
    (without the database line, a fatal "no font databases loaded"),
    and gave a letter-sized page with a contents list.
- **E8. Runs.** Cross references, contents and footnote numbers
  printed after the second run, and the messages did not change after
  it. polout writes `lout.li` and `<file>.ld` (`.lix` and `.ldx` on a
  fatal run) in the current directory. The PDF's bytes differ on every
  run (the creation date; polout does not read
  `SOURCE_DATE_EPOCH`), so "nothing changed" cannot be judged from the
  PDF. `-r3` ran three times in one process and printed each run's
  messages, after ": polout -r beginning run N:".
- **E9. Notes.** Footnotes worked in table cells, list items and
  quotations. A footnote in a section's title printed, but left
  "unresolved cross reference @NumberMarker&&..." after four runs
  (the title is copied into the contents).
- **E10. Too big.** A 3,000 by 200 pixel PNG in a paragraph: "108.034c
  object deleted (too wide for 15.989c paragraph)", and the image was
  gone, with exit status 0. A 100-character URL in quotes was scaled
  to 0.79 of its width. Long words in a six-column table were
  hyphenated to fit.
- **E11. Images.** `@IncludeGraphic` of a PNG and a JPEG drew in PDF
  at their pixel size; `4c @Wide @Scale @IncludeGraphic pic.jpg`
  scaled one. A missing file: "EPS file ignored (cannot open file)",
  exit status 0. (In PostScript output polout, like lout, takes only
  EPS: `differences.md`.)
- **E12. Links and the rest.** `@ExternalLink` gave a `/URI` with the
  URL's `&` and `#` intact; `@CrossLink` to a tag with `-`, `.` or
  `ü` worked. `@Tbl` with left, right and centred columns and a bold
  heading row, `@BulletList` with a nested `@NumberedList`,
  `@QuotedDisplay`, `@Figure` with a caption ("Figure 1. A PNG"),
  `@FullWidthRule` and the `oberon` package all came out as expected.
  `qpdf --check` passed.
- **E13. Errors.** An unmatched `{` was repaired with a message and
  exit status 0. A Latin-1 byte under `-8`: "invalid UTF-8 sequence
  \351 (replaced by ?)". Fatal errors (no font, a bad `@Use`) exited 1
  with an empty PDF.
- **E14. Time.** A synthetic `@Doc` of 446 KB (60 sections of 30
  paragraphs, each with a footnote; 180 pages): polout took 0.83 s and
  58 MB on the first run and 1.4 s and 60 MB on the next; the C lout
  0.31 s and 0.59 s, in 13 to 14 MB. `-r3` took 4.7 s. Each run
  warned 60 times "object too high for -0.0c space; will try
  elsewhere" (footnotes near a page's foot), which is Lout's normal
  chatter.
- **E15. Report and book.** Small documents in `@Report` and `@Book`,
  each run twice:
  - `@Book` with a paragraph before its first `@Chapter`: fatal, "no
    current font at word Before", as `@Report` (E7).
  - `@Book` with a `@Preface`, then a `@Chapter` with `@PartNumber {
    I } @PartTitle { First part }` holding `@BeginSections`, a
    `@Section`, a `@SubSection`, then a second `@Chapter`: the title
    page, "Preface", a part page ("I", "First part"), "Chapter 1. One"
    with 1.1 and 1.1.1, "Chapter 2. Two" and an index page. Only
    "unresolved cross reference @Runner&&following" remained after
    the second run.
  - The same book with a `@SubSubSection` inside the `@SubSection`
    (four levels): polout stopped on the first run with "fatal error:
    too many error messages" and exit status 1, the same with `-r3`,
    with `-a` or not and with `-8` or not. The C lout ran the same
    file with about 140 "unresolved cross reference" messages and
    exit status 0. polout holds at most 20 messages at once
    (`maxHeld` in `src/LoutDiag.Mod`) and makes the 21st fatal; the
    first run's cross references fill it (§8, R12). Fixed in polout
    since (E16).
  - `@Report` with `@CoverSheet { No }` and `@Abstract { ... }`, then
    a `@Section`: the title, the author, "Abstract" and its text, and
    "1. One", with unresolved cross references after the first run
    only.
- **E16. polout at 4736782**, built from a clean copy, after polout's
  fixes for R12 and R3:
  - E15's four-level book: exit status 0 on both runs, 158 messages
    on the first (unresolved cross references) and one on the second
    (`@Runner&&following`); the PDF has "1.1.1.1. SSS" after 1.1.1.
  - Code as the writer would write it, quoted words with `@Char`
    between them in an `@F lines @Break` display:
    `"char c = "{@Char quotesingle}"a"{@Char quotesingle}";  /*
    it"{@Char quotesingle}"s */"` and `"s := "{@Char grave}"b"{@Char
    grave}`, under `-8`, gave `char c = 'a';  /* it's */` and
    `` s := `b` ``, straight, in the PDF (pdftotext gave byte 39 and
    96, and the double space survived) and in plain text (`-p`). The
    PDF uses a second Courier resource, the page that holds the two
    glyphs. In Times, `don{@Char quotesingle}t` was straight and
    `don't` curly.
  - `@CP straightquotes { Yes }` with poprg2lout on `PATH`: `char c =
    '\'';   /* it's */`, straight. With `-S`, "safe execution
    prohibiting command: poprg2lout -r -lC -q ...", as for any
    program package.
  - polout still says "Version 0.1.0" (`-V`); NEWS.md lists both
    changes under "Unreleased".

## 5. The writer

### 5.1 Shape

A module `PdLout`, about the size of `PdMom`, on `PdLayout` and
`PdTemplateContext` as the other writers are. It shares little with
`PdRoff`: escaping, font changes, notes and tables are Lout's own.
It can share `PdShared`'s code-style settings and `PdCode` (§5.5).
Its parts:

- **Words.** Each `Str` is written as it is if it holds none of
  `" # & / @ \ ^ { | } ~`, no `--`, no ` `` ` or `''` and does not
  start with `@`; otherwise it is written as one quoted word, with `\"`
  and `\\` (E2, E3). A `'` or `` ` `` in a `Str` ends the quoted
  word and is written as `{@Char quotesingle}` or `{@Char grave}`
  with no space around it, so that it joins its neighbours (E16).
  pandoc's `smart` extension has already turned the text's quotes
  into `Quoted` or `’`, so a `'` left in a `Str` is one the other
  writers keep straight (§8, R3).
- **Spaces.** One space between words, a newline for `SoftBreak`, and
  no indentation inside a paragraph, under any `--wrap` (E6).
  `LineBreak` is a line break inside the paragraph (`//1vx`, or the
  paragraph as `lines @Break`; to be tried).
- **Symbols after words.** A symbol that follows a word with no space
  between, as `Note`, `Superscript` and `Subscript` do, is written
  after `{}` (E5).
- **Headings.** pandoc's flat list of headers becomes Lout's nested
  sections: `@BeginSections`, each section's `@Begin ... @End`, and
  `@EndSections`, by the headers' depth, not their level, so that a
  skipped level does not break the nesting (E7). A fourth level and
  below has no sectional symbol: a display with a bold heading
  (`@Heading`), unnumbered and not in the contents. `unnumbered` maps
  to Lout's unnumbered form, if it has one for each level (to be
  checked); a heading's id to `@Tag`. A note in a heading moves to
  after it, or is dropped with a warning (E9).
- **Blocks and inlines** as the table in §2.1.
- **Tables** with `@Tbl`: column alignment from `aformat`'s `indent`,
  relative widths as widths of the text width, a header row in bold
  (`bformat`), row and column spans with `@StartHSpan`, `@HSpan`,
  `@StartVSpan` and `@VSpan`, the caption as the `@Table` float's or
  a display's. A table of more than 26 columns cannot be written as
  one `@Tbl`; podoc warns and splits it or drops columns (to be
  decided).
- **Images**: `@IncludeGraphic` for PNG, JPEG and EPS, inside
  `{ W @Wide @Scale ... }` when the image has a width, and always
  limited to the text width, since Lout deletes what is too wide
  (E10). Other formats (SVG, GIF, PDF) are converted to PNG by
  `PdImages`, as it converts them to PDF for ms.
- **Figures**: `@Figure` with `@Caption`. Lout's figures float and are
  numbered; pandoc's ms and HTML do not. Placed where they are written
  by default, if `@Figure`'s `@Location` allows it (to be checked).
- **Math**: TeX, set in `@F` or as text, as podoc's ms writer does
  (`$x$`); Lout's `@Eq` would need a TeX-math-to-eq translation, a
  project of its own.
- **Raw**: `RawBlock` and `RawInline` in format `lout`, written
  unchanged; others dropped.
- **Div and Span**: their contents; the general filter's `box` and
  `keep` could map to `@Box` and to `@OneRow`, which keeps an object
  on one page (as decision 27's Q8 did for mom).

### 5.2 Metadata and the template

A template `data/templates/default.lout`, podoc's own (there is no
pandoc one). It writes the setup in the document, as E7 did, rather
than `@SysInclude { doc }`, so that the template's variables can set
the setup's options:

    @SysInclude { tbl }
    @SysInclude { langdefs }
    @SysInclude { bsf }
    @SysInclude { dsf }
    @SysInclude { docf }
    @Use { @BasicSetup @InitialLanguage { $lang$ } ... }
    @Use { @DocumentSetup $if(toc)$@MakeContents { Yes }$endif$
      @PageType { $papersize$ } ... }
    @Use { @OrdinarySetup }
    @SysDatabase @FontDef { fontdefs }
    @SysDatabase @RefStyle { refstyle }
    @Doc @Text @Begin
    $-- title, author and date as centred displays
    $if(toc)$@ContentsGoesHere$endif$
    $body$
    @End @Text

`@Doc` rather than `@Report`, since a pandoc document may have text
before its first heading and `@Report` forbids it (E7). `@Report`'s
title page and abstract can be imitated in the template. Variables:
`title`, `subtitle`, `author`, `date`, `abstract`, `lang` (BCP 47 to
Lout's language names), `papersize`, `fontsize`, `toc`,
`numbersections`, and later `mainfont`, `monofont` (§8, R4). A
`header-includes` variable gives `@SysInclude`s and definitions.

Lout's setup file includes `mydefs` from the current directory; a
template that writes its own setup can include it, or not (§9, Q3).

### 5.3 Tests

There is no oracle. As for mom (decision 27):

- case tests (`test/cases/*.lout`) hold podoc's own output, checked
  by hand when first made, and need no polout;
- a check, run where polout is installed, that every case's Lout
  runs under `polout -8 -PDF` with no error or warning but those
  expected, and that the text survives: `polout -8 -p` gives plain
  text with no PDF tools (E8 suggests two runs);
- a stand-in polout in `test/lout/bin` for the engine's own tests,
  as `test/pic/bin` has.

### 5.4 The built-in filters

The general filter's `for-format` would treat `lout`. `subs`,
`strip-comments`, `toc-columns` and `combine-docs` need nothing.
`toc-columns` assumes LaTeX or ConTeXt and would do nothing.

### 5.5 Code

Two ways, to be decided (§9, Q6):

- **podoc's own highlighting** (`PdCode`, decisions 30 to 47), written
  as `@F`, `@B`, `@I` and colours in a `lines @Break` display. Every
  language podoc knows, `--code-style` as in the other writers, no
  programs run.
- **Lout's program packages** (`cprint`, `python`, `oberon` and the
  rest), which run poprg2lout through `@Filter`: only the languages
  Lout has, poprg2lout must be on `PATH`, and polout must run without
  `-S`. Straight quotes need the packages' `straightquotes { Yes }`
  (polout's decision 42), which the template can set in each
  package's setup.

Either way code keeps straight quotes under `-8` (E16). With podoc's
own highlighting, each `'` and `` ` `` in a code token is written as
`{@Char quotesingle}` or `{@Char grave}` between the token's quoted
pieces, inside its font and colour.

### 5.6 Effort

- `PdLout`: about 700 to 900 lines (PdMom is 733, with PdRoff's
  escaping and tables beside it).
- `default.lout`: about 80 lines.
- `PdPdf`: one more engine, about 60 lines (§6).
- `PdOptions`: `-t lout`, `.lout` for `-o`, `--pdf-engine=polout`.
- Cases, the polout check, and `docs/user/podoc.md`'s section.

Something like the mom work (Phase 23: five steps).

### 5.7 Doc, report and book

Lout has three document formats, each a setup file: `doc`, `report`
and `book`. They share `langdefs`, `bsf` (`@BasicSetup`) and `dsf`
(`@DocumentSetup`), and differ in one file and one `@Use` clause:
`docf` and `@OrdinarySetup`, `reportf` and `@ReportSetup`, `bookf`
and `@BookSetup`. That much is the template's. The rest is the
body's, and so the writer's:

| | `@Doc` | `@Report` | `@Book` |
|---|---|---|---|
| Text before the first heading | allowed | fatal (E7) | fatal (E15) |
| The body | `@Doc @Text @Begin`, `@BeginSections` ... `@EndSections`, `@End @Text` | `@Report` with its options, `//`, then `@Section`s standing alone (`@BeginSections` is unknown) | `@Book` with its options, `//`, then `@Chapter`s, each holding its own `@BeginSections` |
| Levels | 3: section, subsection, subsubsection | 3, the same | 4: chapter, then the same 3 |
| The title | none: the template's displays | `@Title`, `@Author`, `@Institution`, `@DateLine`, `@Abstract`; a cover sheet unless `@CoverSheet { No }` | `@Title`, `@Author`, `@Edition`, `@Publisher` on a title page, or the template's `@OnTitlePage` |
| Other divisions | `@Appendix` | `@Appendix` | `@Preface`, `@Abbreviations`, `@Introduction`, `@Appendix`, `@Colophon`; parts |

What this means for the writer:

- **The headers' mapping depends on the format.** In a doc or a
  report a level-1 header is a `@Section`; in a book it is a
  `@Chapter`, and a fourth level is a `@SubSubSection`, so §5.1's
  heading past the last level starts one level deeper. pandoc's
  `--top-level-division=default|section|chapter|part` says what a
  level-1 header is, in LaTeX, ConTeXt, DocBook and TEI, and by
  default takes `chapter` when the `documentclass` variable is
  `report`, `book` or `memoir`. podoc has no
  `--top-level-division` yet; ConTeXt would take it too.
- **Text before the first header** has to go somewhere in a report
  or a book. In a book, a `@Preface` worked (E15); `@Introduction` is
  the other choice, not tried. A report has no such division; an
  unnumbered `@Section` with an empty title might do, not tried.
  Or the writer refuses, with a message, as Lout does.
- **Parts are not divisions** in Lout: a part is `@PartNumber`,
  `@PartTitle` and `@PartText` on the chapter that follows it (E15).
  Under `--top-level-division=part` the writer would fold each
  level-1 header, and any text under it, into its first chapter; a
  part with no chapter has nowhere to go.
- **Metadata** maps to options in a report or a book: `title`,
  `author`, `date` to `@DateLine`, `institute` to `@Institution`,
  `abstract` to `@Abstract`; for a book, two variables of podoc's own,
  `edition` and `publisher`. In a doc, the template makes the title
  (§5.2).
- **Unnumbered headers** (`-` and `unnumbered`) and pandoc's classes
  could pick a book's front matter: a level-1 `{.preface}`,
  `{.introduction}` or `{.appendix}` header as `@Preface`,
  `@Introduction` or `@Appendix`. pandoc has no such classes; this
  would be podoc's own, if wanted.

**Templates.** One `default.lout` with the three setups behind
template conditionals, or three templates. podoc's templates, like
doctemplates, test whether a variable is set, not what it holds, so
the writer, which reads the setting, sets one variable for each
format (`lout-report`, `lout-book`, or plain `report` and `book`)
for the template to test. Then the body and the setup cannot
disagree. A user's own `--template` must still use the same format
as the setting; a doc body in a book's setup is a fatal error.

The setting itself (§9, Q13): pandoc's `-V documentclass=book`, as
for LaTeX, with `--top-level-division` defaulting from it; or a
variable of podoc's own; or `-t lout`, `-t lout-report` and
`-t lout-book` as output formats, which pandoc's names for formats do
not allow (`-` takes an extension away).

## 6. PDF through polout

- **The command:** `polout -8 -a -PDF -o output.pdf input.lout`, run
  in podoc's temporary directory (as for ConTeXt), so that `lout.li`
  and the `.ld` files go there and are removed with it, with the
  document's images copied in by `PdPdf.Fetch`, and `-I` the
  directory of the input for `mydefs` and `@Include`s.
- **Runs:** cross references and contents need two runs (E8); a
  footnote in a heading never settles (E9). Either a fixed `-r2` or
  `-r3`, or runs until the run's messages stop changing, up to a
  limit (pdflatex-style). The PDF cannot be compared between runs
  (E8).
- **Failure:** polout exits 1 only on a fatal error, with an empty
  PDF (E13); then podoc stops with exit status 43 and polout's
  messages. Errors it repairs, and warnings, leave status 0 (E1, E10,
  E13). podoc passes the last run's messages on (or only those that
  lose text: "replaced by space", "object deleted", "EPS file
  ignored"; §9, Q9), since E14's "object too high" chatter would
  otherwise fill the terminal.
- **Not found:** `polout` not on `PATH` is exit status 47, as for the
  other engines.
- **`-S`:** safe execution, so that raw `lout` cannot run programs
  through `@Filter` or `@Pipe`; unless Lout's program packages are
  used (§5.5). Whether `-S` also stops polout's `gs` for EPS (it may
  go through `system()`) was not checked.
- **Only polout:** `--pdf-engine=lout` (the C lout) has no `-8`, and
  would misread every UTF-8 document as Latin-1. podoc refuses it
  (exit 6), or runs it without `-8` on documents that are ASCII (not
  recommended).

## 7. The user's Lout files

Three files, none built by pandoc:

- `Fukiko-experiment.lout` (2026-05, 1.6 KB): an OVA character sheet,
  nested `@Tbl`s with `@HSpan`, `@CurveBox`, `@FullWidthRule`,
  `@Sym`. Beside it are Scheme tools for the same data in rST.
- `summary.lout` (2023, 3 KB): a table of player characters with the
  old `@Tab` package, and a `@TaggedList` with `@DropTagItem`.
- `Akim.lout` (2023, 17 KB): a scenario, `@Doc` with an `@Include`d
  `mydoc`, sections to `@SubSubSection`, `@FootNote`, `@Eq`, and a
  contents list placed by `@ContentsGoesHere`, with a title made of
  `@CenteredDisplay`s, as §5.2's template would make it.

They show the user writes Lout by hand for game material, and that
§5.2's `@Doc` with a hand-made title is the shape they used.

## 8. Risks

- **R1. No oracle.** As for mom: every choice is podoc's, the expected
  files are podoc's own, and tests can check only that polout accepts
  the output and that the text survives. Mistakes in escaping (E2,
  E3, E5) lose text silently.
- **R2. Lout's structure is strict.** Three section levels (four in
  a book), nested, not skipped; `@Report` and `@Book` with nothing
  before their sections or chapters (E7, E15); a section's
  text all before its subsections (pandoc's AST gives this). The
  writer has to rebuild the tree from a flat list and decide what to
  do with deeper or skipped levels (E7). A mistake is a fatal error,
  not a bad page.
- **R3. Straight quotes** (settled in polout, 2026-12-05). `'` and
  `` ` `` come out curly in every font under `LtLatin1.LCM`, code
  included, and polout 0.1.0 drops `@Char quotesingle` (E4). The
  polout session proposed that, under `-8`, `@Char` reach any glyph
  the font has by name; the user chose it as polout's decision 42,
  and polout's Phase 14.7 (4736782) made it, with poprg2lout's `-q`
  and the program packages' `straightquotes` option. Without `-8`
  nothing changes, so polout's comparisons with lout still hold; podoc
  always passes `-8`. E16 checked it: the writer writes `{@Char
  quotesingle}` and `{@Char grave}` for `'` and `` ` `` in code, and
  for a `'` left in text (§5.1), between quoted words. This rules out
  `@Verbatim` for code blocks, whose body is not read as Lout; code
  in a `lines @Break` display of quoted words, as §5.5 has it, is
  fine. What is left: the fix is after polout 0.1.0 (R8), and a font
  with no `quotesingle` glyph drops it with warning 8.32 (the base
  fonts have one; an OpenType font of Q12 might not). The other ways
  out, a mapping of podoc's own or code in a `Std.LCM` font, are no
  longer needed.
- **R4. Characters the fonts lack** are set as spaces, with a warning
  and status 0 (E1). Times, Helvetica and Courier cover Latin-1 and a
  little more; Greek, Cyrillic, `€` and most of Latin Extended need
  OpenType fonts, which need `@FontDef`s naming font files. A
  `mainfont` variable would have to write those, with the font file's
  path; a first version can do without, and warn.
- **R5. Silent loss.** polout's exit status is 0 when it deletes an
  image too wide for the page, drops a missing image, or sets a
  character as a space (E10, E11, E1). podoc must read polout's
  messages, not its status, to report them, and must scale images
  to fit.
- **R6. Runs.** Two runs at least, more for some documents, and a
  case that never settles (E9). At 1.4 s a run for 180 pages (E14),
  three runs are a few seconds. groff and ConTeXt were not timed on
  the same document.
- **R7. Memory.** About 60 MB for 180 pages (E14), four times the C
  lout's; `-r3` peaked at 83 MB. Not a problem on the user's hosts;
  the 32-bit BSD VMs were not tried.
- **R8. polout is young.** 0.1.0, finished 2026-12-03, with UTF-8
  input from 2026-12-04. A podoc writer would find polout's bugs; they
  are fixed in polout, not worked around in podoc (as for poc). This
  note found two, fixed the same day (R3, R12), so the writer needs a
  polout after 0.1.0: at least 4736782, which still calls itself
  0.1.0 (E16). podoc cannot tell the two apart by `polout -V`; a
  polout release after these fixes, named in podoc's documentation as
  the least it needs, would settle it (§9, Q16).
- **R9. Raw Lout and programs.** Raw `lout` can run commands through
  `@Filter` unless polout runs with `-S`; and `@Filter` is how Lout's
  program packages work (§5.5, §6).
- **R10. PostScript.** `-t lout` output run by the user through
  `polout -8` (no `-PDF`) would lose PNG and JPEG images, which only
  polout's PDF draws (E11). podoc's documentation would say so.
- **R11. Reproducible PDF.** polout writes the date into each PDF and
  reads no `SOURCE_DATE_EPOCH` (E8), so PDF tests must ignore it.
- **R12. polout's message limit** (fixed in polout, 2026-12-05). A
  small book with four levels stopped polout's first run with "fatal
  error: too many error messages" and exit status 1, where the C lout
  ran to the end (E15). The cause was polout's own: `@Bookmark`
  (polout's decision 39) set each heading's title again inside an
  error block that holds at most twenty messages, and a
  sub-subsection's number gave more than twenty unresolved cross
  references on a first run. polout bug 4, fixed in acc0eda: those
  messages are now dropped, not held, so no limit applies. E16 ran
  the book to the end. Like R3's fix, it is after polout 0.1.0 (R8).

## 9. Questions for the user

Answered 2026-12-05: Q1 to Q16 are PLAN.md's decisions 78 to 93,
in order; Q8's, decision 85, was replaced by decisions 94 to 97.

- **Q1. Schedule it?** A Lout writer is, like mom, podoc's own output
  with no pandoc counterpart and no use in the user's builds today.
  Options: schedule it as Phase 31; leave it in "Later"; drop it.
- **Q2. Names.** `-t lout` (and `.lout` for `-o`), and
  `--pdf-engine=polout`, the default for lout, always with `-8`.
  `-o x.pdf` with no `-t` stays ms. `--pdf-engine=lout` refused with
  status 6. Recommended as stated.
- **Q3. The template.** `@Doc` by default, with the setup written in
  the document and a title made of displays (recommended; E7, §7),
  with report and book as Q13 to Q15 choose? And include the user's
  `mydefs`, from the input's directory, or not?
- **Q4. Headings past three levels.** A bold run-in or display
  heading, unnumbered and not in the contents (recommended); or a
  warning and the level clamped to three?
- **Q5. Straight quotes (R3).** Settled in polout (its decision 42,
  2026-12-05): under `-8`, `@Char quotesingle` and `@Char grave`. Left
  for podoc: write them in code and for a `'` left in text (§5.1,
  recommended), or in code only?
- **Q6. Code.** podoc's own highlighting (`PdCode`; recommended), or
  Lout's program packages through poprg2lout (§5.5)? With the
  packages, straight quotes need their `straightquotes { Yes }`
  (R3).
  With podoc's own, podoc never runs poprg2lout.
- **Q7. Figures.** Placed where they are written (recommended, as
  ms), or Lout's floating `@Figure`?
- **Q8. Math.** TeX as text, as ms (recommended), or `@Eq` later?
- **Q9. polout's messages.** All of the last run's; only those that
  lose text (recommended); or none without `--verbose`?
- **Q10. Runs.** A fixed `-r3` (simple), or runs until the messages
  stop changing, at most four (recommended)?
- **Q11. `-S`.** Always (recommended, with Q6's first answer), or
  only when the document has raw `lout`?
- **Q12. Fonts (R4).** `mainfont` and `monofont` for OpenType fonts
  in the first version, or later?
- **Q13. Report and book (§5.7).** Offer them, in the first version
  or later? Chosen by `-V documentclass=doc|report|book`, as pandoc's
  LaTeX (recommended), by a variable of podoc's own, or by output
  formats of their own? With `--top-level-division` implemented in
  podoc, for Lout (and ConTeXt), defaulting from `documentclass`?
  One template with conditionals (recommended) or three?
- **Q14. Text before the first header** in a report or a book: a
  book's `@Preface` (recommended) or `@Introduction`; for a report, an
  unnumbered section with no title, if it works; or an error?
- **Q15. A book's divisions.** Parts (`--top-level-division=part`)
  folded into their first chapter, as Lout has them? Classes of
  podoc's own (`.preface`, `.introduction`, `.appendix`) for a book's
  front and back matter, or not?
- **Q16. The polout podoc needs (R8).** The first polout release
  after 0.1.0, which has both of E16's fixes, named as the least
  podoc's writer needs (recommended); or no stated version, with
  `docs/user/podoc.md` naming the fixes?
