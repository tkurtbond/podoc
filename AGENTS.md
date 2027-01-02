# AGENTS.md

Notes for agents (and people) working in this repository.

## What this is

podoc is a proof of concept: an Oberon-2 program, built with the
Peaseblossom Oberon Compiler (`poc`), that replaces the parts of pandoc
the user's writing builds need. It reads pandoc markdown with YAML
metadata blocks and writes HTML, groff `ms`, ConTeXt, markdown and groff
`mom` (podoc's own), and it runs `pdfroff`, `groff -Tpdf`, `context`
or `pdfmom` to make PDFs. The user's Lua
filters and `pandoc-include` are built in as Oberon code. pandoc is
too big to install on small and less common systems; podoc is meant
to build wherever poc does.

Read `docs/research/podoc-scope.md` before writing code: it records how
the user uses pandoc, what podoc must do, and why. The plan, phase by
phase, is `PLAN.md`; each phase's state is recorded there.

The user's decisions on the research's open questions are in
`PLAN.md`'s "Decisions" (2026-11-20). Do not settle a new question
silently. Raise it with the user, then record the decision, dated,
there.

## Status

As of 2026-11-20, Phases 1 to 15 are done and the proof of concept
is finished:

- the reader, `PdMarkdown`, and YAML metadata, `PdYaml`;
- the writers: JSON, HTML (`PdHtml`), ms (`PdMs`), mm (`PdMm`), mom (`PdMom`), ConTeXt
  (`PdConTeXt`), markdown and plain text (`PdMdWriter`), with templates
  (`PdTemplate`);
- the command line, `PdOptions`;
- includes, `PdInclude`, with globs in `PdGlob`;
- the built-in filters, `PdFilters`;
- PDF output, `PdRun` and `PdPdf`;
- builds and tests on FreeBSD, NetBSD and OpenBSD, `make install`, and
  docs/user/podoc.md.

Phases 16 (plain text, grid and pipe tables), 17 and 18 (wrapping)
are done too: 16.1 (`-t plain`), 16.2 (grid tables in the reader,
`PdGridTable`; character widths from doclayout's table, `PdWidth`),
16.3 (grid and pipe tables in the markdown and plain writers), 16.4
(`-t plain+gutenberg`), 17.1 (`--wrap=auto` and `--columns` for
plain), 17.2 (wrapping for markdown), 18.1 (wrapping for ms), 18.2
(wrapping for ConTeXt) and 18.3 (emoji sequences in `PdWidth`, as
doclayout counts them). Phase 21 (images in ms output, decision 23)
is done: `PdImages` copies images for `--extract-media` and converts
them to PDF for ms, with `PdSha1` for pandoc's SHA-1 names; its tests
are `tools/runimages`. Further work is in PLAN.md's "Later".

A reStructuredText reader, all of pandoc's `-f rst`, came into scope
on 2026-11-20 (PLAN.md's decisions 18 to 22), planned as Phase 19.
Phase 19 is done: 19.1 (blocks, with references and footnotes), 19.2
(roles, substitutions and the directive framework), 19.3 (every
directive, with `include`), 19.4 (grid and simple tables and the table
directives) and 19.5 (`-s`'s title and docinfo, `--verbose` and
podoc's `--unknown=warn|error`; the user's 73 rST files match pandoc):
`PdRst` and `PdRstInline`. Read `docs/research/rst-implementation.md`
first.
Phase 20 (the `%` title block, `pandoc_title_block`) is done too, and
Phase 22 (EPS images converted with Ghostscript for `groff -Tpdf`,
decision 26).
Phase 23, a mom writer and pdfmom (decision 27), is podoc's own, as
pandoc has none: 23.1 (`PdRoff`, the roff writers' shared code, from
`PdMs`), 23.2 and 23.3 (`PdMom`: blocks, inlines, tables, figures and
images), 23.4 (`data/templates/default.mom`, podoc's own, and the
example `data/examples/statement.mom`) and 23.5 (`--pdf-engine=pdfmom`
in `PdPdf`). Read `docs/research/pdfmom-backend.md` first.
Phase 24, podoc's own code highlighting (decisions 30 to 47), is
done: `PdCode` (the scanner and the languages' reserved words),
`PdCodeAlign` (the layout of aligned code), `PdKeywords` (users'
lists, `--code-keywords`), and `--code-style` and `--code-align` in
the HTML, ms, mom and ConTeXt writers. Read
`docs/research/syntax-highlighting-small.md` first.
Phase 25, mermaid diagrams (decisions 48 to 54), is done: `PdMermaid`
runs pomermaid (`../pomermaid`) for `-F
pandoc-mermaid-selenium-filter` or `-F pomermaid`; its tests are
`tools/runmermaid`, with a stand-in pomermaid in `test/mermaid/bin`.
An Org mode reader, `-f org` (decisions 55 to 59), was planned as
Phases 26 to 28, and is done; 26.1 (blocks of text), 26.2 (lists), 26.3 (blocks),
26.4 (tables) and 26.5 (the headline tree) are done, and Phase 27:
27.1 (text, emphasis and verbatim), 27.2 (links, images and targets),
27.3 (notes, citations, macros, snippets and inline source) and 27.4
(math, Org entities and LaTeX commands): `PdOrg`, `PdOrgInline` and
`PdOrgMeta`. Phase 28: 28.1 (metadata), 28.2 (`#+INCLUDE`), 28.3
(reporting, `--unknown`) and 28.4 (the corpus, `tools/bench org`
and the documentation) are done. `tools/orgcorpus` compares podoc
with pandoc on every `.org` file in the user's directories
(663 files on 2026-11-26), with `tools/orglatex` to tell decision 57's
differences from others. Read `docs/research/org-mode-reader.md`
first.
Phase 29, pic diagrams through mppic (decisions 62 to 66), is done:
29.1, 29.2 and 29.3 (the documentation, in `docs/user/podoc.md`'s
pic diagrams, and `make test` on the BSDs). `PdPic`, for `-F mppic`, gives ms and
mom a raw block, between `.PS` and `.PE` where it has no `.PS` line,
and ConTeXt what mppic (`../mppic`) writes; `PdDiagram`
holds what it shares with `PdMermaid` (the settings' lookup, decision
52). Its tests are `tools/runpic`, from `test/pic` against
`test/pic-expected`, with a stand-in mppic in `test/pic/bin`, and PDFs
made with the real mppic and ConTeXt where they are installed.
Phase 30, pic diagrams as SVG or PNG images in HTML output
(decisions 70 to 77), is done: 30.1 (SVG, through groff, gs and
pdftocairo, with stand-ins for them in `test/pic/bin`), 30.2 (PNG,
the settings `format` and `dpi`, and blocks that read a file drawn
every time) and 30.3 (the documentation, in `docs/user/podoc.md`'s
"Images for HTML", and `make test` on the BSDs).
Phase 31, a Lout writer and PDF through polout (decisions 78 to
97, 98 to 107, and 108 and 109), is done: 31.1 (blocks and
inlines, `PdLout`, `-t lout`) and 31.2 (tables, images, figures and
`eq` blocks; images converted to PNG by `PdImages`) and 31.3 (code:
podoc's highlighting, aligned as `fixed`, and `lout-code: packages`)
and 31.4 (`default.lout`, `documentclass` doc, report or book,
`--top-level-division`, parts, leading text) and 31.5 (`mainfont`
and `monofont` as font files, `PdLoutFonts`, its tests
`tools/runfonts` with stand-in fonts from `tools/mktestfonts`) and
31.6 (`--pdf-engine=polout`, `PdPdf`; its tests `tools/runlout`,
with a stand-in polout in `test/lout/bin`) and 31.7 (the
documentation, in `docs/user/podoc.md`'s "Lout", and `make test` on
the BSDs) are done. Phase 32, `@Eq` blocks as images for the other formats
(`-F polout-eq`, decisions 94 to 97 and 120 to 123), is done:
32.1 (`PdEq`, PDF for ms, mom and ConTeXt, set as a centred
display; its tests `tools/runeq`, with stand-ins for polout,
pdfinfo and pdftocairo in `test/eq/bin`), 32.2 (SVG and PNG for
HTML, through pdftocairo) and 32.3 (the documentation, in
`docs/user/podoc.md`'s "Equations", and `make test` on the BSDs).
`--pdf-engine=polout` is always `-8`; polout 0.4.0 or later,
`~/.local/bin`. Read
`docs/research/polout-writer.md` first. Phase 33,
`--pdf-engine=poroff` (decisions 125 to 128), is done
(2026-12-15; tested on the BSDs 2026-12-17): ms through poroff's tools and `ps2pdf`, its tests
`tools/runporoff` with stand-ins in `test/poroff/bin`. Phase 35
(decisions 132 and 133, 2026-12-18) makes the PDF with poroff's
`dpdf` instead, `-V poroff-pdf=ps2pdf` keeping `dpost` and `ps2pdf`,
and gives dpdf PDF, PNG, JPEG and SVG images as they are.
Phase 34, ConTeXt's `--top-level-division` and
`context-figure-location` (decision 130), is done (2026-12-17).
Phase 35 too (2026-12-18). Phase 36, poroff's commands looked for as
`potroff` and so on before `troff` (decision 134), is done
(2026-12-22). Phase 37, bookmarks, links and the contents after the
title page through poroff's `-mpdf` (decision 135), is done
(2026-12-22).
Phase 38, the mm writer for poroff and groff (`PdMm`, decision 139),
is done (2026-12-22); `tools/runmm` sets `test/mm` with the real ones.
See PLAN.md's State.
Phase 40, cross-references (`-F podoc-xref`, `PdXref`, decision 142),
is done (2027-01-01): number, title and page in ConTeXt, number and
title in HTML, and a link with the title in the other formats. Its PDF
tests are `tools/runxref`, from `test/xref`, with the real ConTeXt and
polout where they are installed.
Phase 41, cross-references in Lout (decision 143), is done (2027-01-01):
41.1 (the filter and the writer, `PdLout.MakePlan`), 41.1a (every link in
Lout a link for each word, decision 144) and 41.2 (the documentation, and
`make test` on the BSDs).
Phase 42, mermaid diagrams as SVG images in ms and mm for poroff
(decision 145), is done (2027-01-01).
Phase 39, the page in mm and in ms for poroff (`PdPaper`, decision
140), is done: paper sizes by name or by width and height, and margins.

## Reference material

| What | Where |
|---|---|
| pandoc's source, 3.14 (the installed binary since 2026-11-22), 3.10 and 3.1.11.1, and doctemplates' | `AGENTS.local.md`, untracked, says where they and the user's documents below are |
| The markdown reader | `src/Text/Pandoc/Readers/Markdown.hs`, `Parsing/` |
| The writers | `src/Text/Pandoc/Writers/{HTML,Ms,Roff,ConTeXt,Shared}.hs` |
| PDF engines | `src/Text/Pandoc/PDF.hs` |
| Default templates | `data/templates/` (GPL-2.0-or-later or BSD-3-Clause) |
| Test fixtures | `test/testsuite.txt`, `test/writer.*`, `test/tables.*`, `test/command/*.md` |
| Installed pandoc (the oracle) | `~/.cabal/bin/pandoc`, 3.14 (was 3.10 until 2026-11-22), with Lua 5.4 |
| `pandoc-include` | `~/.local/lib/python3.14/site-packages/pandoc_include/main.py` |
| mppic, pic for MetaPost (`-F mppic`) | `../mppic`: `mppic(1)`, `docs/user/mppic.md`, `docs/dialect-notes.md`; installed in `~/.local/bin` |
| polout, Lout in Oberon-2 (`-t lout`, `--pdf-engine=polout`) | `../polout` (reference only): `README.md`, `docs/user/`, Lout's manuals in `manuals/`; 0.4.0 or later (decision 124), installed in `~/.local/bin` |
| The user's filters and templates | `~/.pandoc/filters`, `~/.pandoc/templates` |
| Markdown projects using pandoc | `Lost-Worlds`, `Galactic-Bounty-Hunters` |
| reStructuredText projects (templates, variables) | `Red-Planet-Blue-Helmets/2ER`, `RPG/Campaigns/Alusia/Return/Scenarios/005-merchant/rst-version` |
| The largest reStructuredText files, for tests and benchmarks | `RPG/Mini-Six/SRD/minimal-opend6-srd.rst` (179 KB: grid and simple tables, `table` with `:widths:`, `raw:: ms` and `raw:: context`, line blocks, comments, `container`, hyperlink references), `RPG/Campaigns/Alusia/Return/Scenarios/005-merchant/rst-version/return-005-merchant.rst` (47 KB) |

The user's projects and `~/.pandoc` are read only: never change them.
Read the specific files you need; do not list `~/.pandoc` or other
private directories wholesale.

## The compiler

- **Use the installed `poc`**: `/usr/bin/poc`, version 0.23.0 (cac3b615)
  as of 2027-01-01. Its libraries are in `/usr/lib/poc`, and libraries
  installed by the user in `~/.local/lib/poc/<triple>/{O2,OC}`. Check
  what the compiler accepts by running it, not by reading its source.
- **`../Peaseblossom` is reference only.** Read its
  `doc/users-guide.md`, `doc/developer/language-extensions.md`, its
  runtime (`rtl/`) and its `AGENTS.md` for conventions, but never
  modify, build or commit anything there. A poc bug found here is
  reported to the user, who records it in Peaseblossom's `PLAN.md`; do
  not work around it silently.
- **Target:** LLVM, `x86_64-redhat-linux-gnu` by default; Linux and
  the BSDs. Not VAX/VMS (decision 1). Keep the core free of C where
  there is a choice; optional C (libfyaml) goes behind a build option.
- **Size models:** under `-O2`, the default, `INTEGER` and `LONGINT` are
  16 and 32 bits; under `-OC` they are 32 and 64. Every module must
  compile and pass its tests under both. Text lengths and file sizes
  can exceed 32,767, so index text with `LONGINT` where it can.
- **A `NEW` that finds no memory** stops podoc with "heap exhausted"
  (trap 11), never leaving NIL: always since poc 0.16.0, which removed
  `-trap-heap-exhausted`.
- **Functions cannot return records or arrays** in poc; they come back
  through a `VAR` parameter.
- **C**, when an optional feature needs it, is called with
  `PROCEDURE ["C", "name"]` and a module's C part `<Module>.c`; see
  pofltk for callbacks from C into Oberon. No C `longjmp` may cross an
  Oberon frame.
- **C parts:** `src/PdGlob.c` (`opendir`, `readdir`, `stat`; POSIX,
  no library) is podoc's only one.
- **Module names** must not collide with poc's runtime modules or
  other libraries: Oberon has one global module namespace. podoc's
  modules are prefixed `Pd`.

## Libraries

| Library | Use | Notes |
|---|---|---|
| pounicode (`Utf8`, `Unicode`, `Utf8Strings`, `Utf8Files`) | identifiers, delimiter rules, reference keys | needs `Utf8Strings.UpperRunes` and the rest (2026-12-10) |
| ArgParser | the command line: `--opt=val`, `--opt val`, `-ovalue`, `-o value`, clustered short options | |
| Ropes | AST strings and all output (scope §12.1) | byte-oriented |
| RopesUtf8 (library `ropesutf8`, from the Ropes repo) | case mapping: `UpperFull`, `LowerFull`, as pandoc's `T.toUpper`, `T.toLower` | built against pounicode |
| pounix (`UnixProcesses`, `UnixFiles`) | not used: built for `-OC` only; PDF engines run through `Platform.System` | Unix only |
| poDateTime | dates, if needed | |
| polibfyaml | full YAML, a later build option | needs libfyaml; installed for `-OC` only |

ArgParser, Ropes and pounicode must be installed under both models in
`~/.local/lib/poc` (`POCLIBDIR`), with Ropes' `ropesutf8`. A missing
one is installed from its checkout beside this one: `make
install` in `pounicode` first, then `make -f pocGNUmakefile install`
in `ArgParser` and `Ropes` (Ropes builds `ropesutf8` against the
installed pounicode). A library
records the poc that built it, and another poc refuses it: rebuild and
reinstall after upgrading poc.

## Building and testing

- `make` builds `podoc` under `-O2` and `-OC` in `build/O2` and
  `build/OC`.
- `make test` runs the unit tests (`test/<Name>Test.Mod`, printing
  `ok   - ` and `FAIL - ` lines, compared with `<Name>Test.expected`)
  and the case tests (`tools/runcases`: `test/cases/<name>.md` with
  optional `<name>.args`, against each expected `<name>.<format>`
  beside it), the image tests (`tools/runimages`, from
  `test/images` against `test/images-expected`), the mermaid
  tests (`tools/runmermaid`, from `test/mermaid` against
  `test/mermaid-expected`, and with the real pomermaid and poroff where
  they are installed), the pic tests (`tools/runpic`, from
  `test/pic` against `test/pic-expected`), the eq tests
  (`tools/runeq`, from `test/eq` against `test/eq-expected`), and the
  font tests
  (`tools/runfonts`, from `test/fonts` against `test/fonts-expected`),
the cross-reference tests (`tools/runxref`, from `test/xref`, with the
real ConTeXt and polout where they are installed), and the Lout PDF tests (`tools/runlout`, from `test/lout` against
`test/lout-expected`, and with the real polout where it is
installed), and the mm tests (`tools/runmm`, `test/mm` through the
real poroff and groff, where they are installed), under both models.
  It must not need pandoc. Expected JSON
  is pandoc 3.10's (not yet re-checked against 3.14); the writers' expected files start as pandoc's
  `--wrap=none` output and may be replaced by podoc's equivalent
  output, each difference recorded in `docs/user/differences.md`
  (decision 3).
- `make compare` runs pandoc and podoc side by side, where pandoc is
  installed.
- `tools/bench` times podoc, under both models, against pandoc. It
  reports wall and CPU time and peak RSS for conversions, the
  Lost-Worlds builds, PDFs, reStructuredText (`rst`) and Org (`org`); run it under a `systemd-run` memory
  cap. Its results, the method and the changes made for performance
  are in `docs/developer/performance.md`. The layout writers' memory
  use, its fixes and what is left are in
  `docs/developer/memory-use-problem.md`.
- `make install` installs the `-OC` podoc and `subs2yaml` (`PREFIX`,
  `~/.local` by default; `MODEL`, `DESTDIR`); `make uninstall`.
- Tested on Fedora and, in VMs on Fedora, FreeBSD 15.1 (amd64 and arm64), NetBSD 11.0 (amd64 and i386)
  and OpenBSD 7.9 (amd64 and i386). Earlier runs, in
  PLAN.md, also used two others. On the
  VMs, copy clean checkouts (`git archive`) of podoc and its libraries
  to a scratch directory, `gmake`, and remove it afterwards.
- The reader is checked against `pandoc -f markdown -t json`, byte for
  byte; the writers against `pandoc --wrap=none -t html|ms|context`,
  for equivalence; the markdown writer by the round trip (its output
  read again gives the same JSON).

## Making a release

A release is a signed tag, `vx.y.z`, on `main`, and a GitHub release
with the source tarball, `podoc-x.y.z.tar.gz` (HEAD's tracked files
and `COMMIT`), `SHA256SUMS` (its SHA-256 sum) and `SHA256SUMS.asc`
(that file signed with gpg by the user). The version is
`PdOptions.Version`; `NEWS.md` has a section for each release,
`## x.y.z (yyyy-mm-dd)`, newest first. On the model of polout's. To
release:

1. Write the version's section in `NEWS.md` (`git log v<last>..`),
   headed `## x.y.z (unreleased)`; the user reviews it. Then `make
   set-version NEW=x.y.z`, which dates it.
2. `make test` on Fedora and the BSD VMs.
3. Commit ("podoc x.y.z") on `devel`, push, and bring `main` up to
   `devel` (a fast-forward) and push it. Ask the user first.
4. `make distcheck` on `main`: it makes the tarball, then builds,
   tests, installs and uninstalls it unpacked. `make dist` refuses a
   working tree that differs from HEAD, a `NEWS.md` without the
   version's section, and a tag `vx.y.z` on another commit. Each run
   writes a new tarball, so sign and publish the one `distcheck`
   checked.
5. The user signs: `GPG_TTY=$(tty) make dist-sign`, then
   `git tag -s vx.y.z -m "podoc x.y.z" main` and
   `git push origin vx.y.z`. Check with `git tag -v vx.y.z`.
6. Publish, when the user agrees: `gh release create vx.y.z
   build/dist/{podoc-x.y.z.tar.gz,SHA256SUMS,SHA256SUMS.asc}
   --title "podoc x.y.z" --notes-file <notes>`, the notes being
   `NEWS.md`'s section, without its decision, phase and bug numbers and
   test names, and how to verify (README.md's "Releases").

`GPG_KEY` names a key other than the default for `make dist-sign`.
v0.1.0 and v0.2.0 are tags only, with no GitHub release.

## Exit statuses and halt codes

Errors the user can cause end podoc with pandoc's exit status for that
error (`Text.Pandoc.Error`), through `PdIO.Fail` or `PdIO.Exit`: 1
input or output, 4 application error (PDF output podoc cannot make),
5 template error, 6 option error, 21 unknown input format, 22 unknown
output format, 23 unsupported extension, 43 PDF error, 47 PDF program
not found, 64 parse error, 83 filter error, 97 data file not found, 98 metadata file not found, 99
resource not found. ArgParser ends
with 2 on a bad option (pandoc: 6).

`HALT` and `ASSERT` are for what should never happen. podoc's codes
for them start at 100; none is assigned yet. The codes poc's traps,
its runtime and the po* libraries use, how `HALT` and `ASSERT` report
them, and podoc's own, are in `docs/developer/halt-codes.md`. List
each new code there.

## Conventions

- **Claim only what has been verified.** Say in PLAN.md's State what
  was run and what passed, with the date.
- **Commit only when asked.** Each phase ends with a commit, made when
  the user asks.
- **Commit on `devel`**, not `main`. Before committing, check the
  branch and bring `devel` up to date with `main`.
- **Temporary files** go in a directory for the session, outside the
  repository, deleted when done.
- **Nothing tracked names a person's machine**: no home directories or
  other local paths, no host names. `git grep` for them before a commit.
  A machine is called by its system; what is particular is in
  `AGENTS.local.md`, untracked (read it, if it is there), and a tool
  takes other trees from its arguments or the environment. Large runs (whole-corpus comparisons, ConTeXt) are capped with
  `systemd-run --user --scope -q -p MemoryMax=... -p MemorySwapMax=0`.
- **Portable:** Linux and the BSDs. GNU make is the build tool; shell
  scripts are POSIX `sh`.
- **Match pandoc**, not a reading of its manual: when unsure, run
  the installed pandoc (3.14) and do what it does. Known, deliberate differences are
  listed in the user documentation.
- **Scope:** add a feature when the user's documents or filters need
  it, or the plan schedules it. Everything else goes to PLAN.md's
  "Later".
- **No file names that differ only in case.** macOS's default file
  system ignores case, so two such files cannot both be checked out
  there. This holds for module names too, since a module's file is
  named after it. `git ls-files | sort -f | uniq -di` lists any.
- **Style:** as the other Oberon projects: one
  module per file, `src/<Module>.Mod`, exported procedures commented.
