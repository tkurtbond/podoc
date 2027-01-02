# podoc's news

Each release, newest first. The details are in PLAN.md's State, and
how to use what is new in docs/user/podoc.md.

## 0.6.1 (2027-01-01)

- **mermaid diagrams in ms and mm through poroff** (Phase 42, decision
  145). Since 0.5.0 made poroff the default, `-F pomermaid` ended with
  “no such variable as outlined”, and no PDF: pomermaid's pic is groff's
  own. For poroff a diagram is now an SVG image, in `mermaid-images`, at
  the size and in the font it has through groff, its labels outlines.
  pomermaid needs groff to draw it. With `--pdf-engine=groff`, and in
  mom, nothing changes.
- **mermaid diagrams in Lout: the columns of an entity's attributes no
  longer run together**, where pomermaid makes its SVG with `mutool`. The
  labels are outlines, as for poroff.
- **mm through groff 1.23: the text ends above `margin-bottom`**, as it
  does with groff 1.24 and later. A page's last line could be in the
  margin.

## 0.6.0 (2027-01-01)

- **Cross-references**, `-F podoc-xref` (Phases 40 and 41, decisions 142
  and 143): with ConTeXt or Lout, `[combat]{.xref}` in markdown or
  `` :xref:`combat` `` in reStructuredText gives “section 2.8, “Combat”,
  on p. 23” as a link, to a heading, figure, table or paragraph. The
  numbers need `-N`; without it a reference gives the title and the page.
  The metadata map `xref-styles` defines other wordings. HTML gets the
  number and the title, and other formats a link with the title. See
  "Cross-references" in docs/user/podoc.md.
- **mm through poroff: every page has its number**, and the text ends
  above `margin-bottom`. With a `margin-bottom` below about an inch, or
  with large type, some pages lost theirs, and the text could run most
  of a line into the margin. Pages set with `margin-bottom` hold up to a
  line less.
- **Lout: the space before a marked span is kept.** `with [these
  words]{#here}` was set as “withthese words”.
- **Lout: long links wrap.** Each word is a link, as Lout does not break
  a line in one (decision 144).
- **Lout: links that went to the wrong place, or nowhere.** A link to a
  part with no text of its own goes to the part's page, not to that of
  its first chapter, and a marked span in a heading can be linked to; its
  identifier was left out.

## 0.5.0 (2026-12-23)

- **poroff makes the PDF from ms unless you name another engine**, where
  groff did (decision 137), and ms written as text (`-t ms`,
  `-o book.ms`) is for poroff's troff. **If you use groff, give
  `--pdf-engine=groff`.** `-o book.pdf` alone, which was an error, now
  makes the PDF with ms and poroff (decision 138). This needs
  [poroff](https://github.com/tkurtbond/poroff) 0.1.0 or later, whose
  commands podoc looks for as `potroff`, `potbl` and so on, and then by
  their bare names (decision 134).
- **An mm writer**, `-t mm` or `-o book.mm` (Phase 38, decision 139):
  the memorandum macros, for poroff or for groff 1.23 or later.
  Captions are numbered, with lists of figures and tables after the
  contents.
- **PDF bookmarks and links through poroff**, and, with `--toc`, the
  contents after the title page, with roman page numbers (Phase 37,
  decision 135). `toc: true` in the metadata does the same (decision
  136).
- **poroff's PDF is made by its `dpdf`**, with the fonts embedded and no
  Ghostscript but for EPS and PostScript images (Phase 35, decisions 132
  and 133). `-V poroff-pdf=ps2pdf` gives `dpost` and `ps2pdf`, as before.
  PDF, PNG, JPEG and SVG images go to `dpdf` as they are.
- **The page, in mm and in ms through poroff** (Phase 39, decision 140):
  `papersize` takes a name, `statement` and `executive` among them, or
  any width and height (`5.5in 8.5in`), and `margin-left`,
  `margin-right`, `margin-top` and `margin-bottom` set the margins. The
  line is as long as they leave.
- **ConTeXt**: `--top-level-division` works, as in pandoc 3.14, and the
  setting `context-figure-location` says where figures go (Phase 34,
  decision 130).
- SVG images made from diagrams and equations are the right size with
  any version of poppler; with 25 and older they showed a quarter
  smaller (decision 131).
- The README and the guide name the version of each library podoc needs;
  all of them have releases.

## 0.4.0 (2026-12-17)

- **PDF through poroff**, `--pdf-engine=poroff` (Phase 33, decisions
  125 to 128): ms set by poroff's `tbl`, `pic`, `eqn`, `troff` and
  `dpost`, the Heirloom documentation tools in Oberon-2, and made a
  PDF by Ghostscript's `ps2pdf`. It has its own template,
  `default.poroff.ms`. The environment's `TBL`, `PIC`, `EQN`,
  `TROFF`, `DPOST` and `PS2PDF` name the commands, and
  `--pdf-engine-opt` goes to troff. Images are converted to EPS. A
  paper size ending in `l` (`a4l`) is landscape.
- **Warnings about images name the image as the document does**, not
  its copy in the temporary directory or in `--extract-media`'s
  (decision 129).
- **Lout: a warning for an image that is not there.** `-t lout` wrote
  a local image not found from the current directory with no word of
  it. It still writes it, and now warns, unless the image is beside
  the output file and needs no converting.
- Fixed: ms output lost the text after display math in a paragraph.
  It was written on the `.RE` line, as pandoc writes it, where troff
  ignores it; it now starts a line of its own.

## 0.3.2 (2026-12-11)

- **Building podoc needs a newer Ropes**: one with `RopeTables`, the
  Ropes repository's hash tables keyed by ropes (2026-12-11 or
  later). Install it with `make -f pocGNUmakefile install`, after
  pounicode, as before.
- podoc's tables of identifiers, reference keys, notes, anchors,
  citations and substitutions are now `RopeTables`, which grow with
  what they hold, in place of podoc's own tables of a fixed size.
  Output is unchanged.
- A new case test covers reStructuredText's auto-numbered footnotes
  (`[#]_`, `[*]_`) referenced more than once, which no test reached
  before.

## 0.3.1 (2026-12-10)

- **Building podoc needs newer libraries**: a pounicode with
  `Utf8Strings.UpperRunes` and the rest, and the Ropes repository's
  second library, `ropesutf8`. Install pounicode first, then Ropes
  (`make -f pocGNUmakefile install`), which builds `ropesutf8`
  against it.
- **Case mapping is pandoc's**: Unicode's full mappings without
  context, as Haskell's `Data.Text` gives them. Fixed, where podoc
  differed from pandoc:
  - the template pipe `lowercase` turned `ΟΔΟΣ` into `οδος`; pandoc
    gives `οδοσ`, always lowering Σ to σ;
  - small caps in ms and mom wrote `Straße` as `S\s-2TRAßE\s0`; pandoc
    writes `S\s-2TRASSE\s0`;
  - a reference `[x][İSTANBUL]` matched a link defined as
    `[istanbul]`, which pandoc's reference key, `i` and U+0307 for
    `İ`, does not.

  The same mapping is used for the markdown writer's capitals, heading
  identifiers, and the rST and Org readers' lowercasing.
- Inside podoc, rope code now uses the Ropes library's helpers in
  place of its own copies. Output is unchanged.

## 0.3.0 (2026-12-06)

- **A Lout writer**, `-t lout` (Phase 31, decisions 78 to 109): blocks
  and inlines; tables, as Lout's `@Tbl`; images, converted to PNG
  where Lout cannot read them; figures, centred or, with
  `lout-figure-location`, floating `@Figure`s; code, with podoc's
  highlighting, or Lout's own program packages with `lout-code:
  packages`; and `eq` code blocks, Lout's `@Eq`, set as centred
  equations.
- **Its template**, `default.lout`: `documentclass` doc, report or
  book, `--top-level-division`, parts, leading text, and the settings
  `lout-leading` and `lout-runs`. `mainfont` and `monofont` name font
  files (`.otf`, `.ttf`).
- **PDF through polout**, `--pdf-engine=polout`, which `-t lout`
  implies for PDF output. It needs polout 0.4.0 or later.
- **Equations for the other formats**, `-F polout-eq` (Phase 32,
  decisions 94 to 97 and 120 to 123): `eq` blocks drawn by polout,
  set as centred displays, as PDF in ms, mom and ConTeXt and as SVG
  or PNG, through `pdftocairo`, in HTML, with the settings `format`
  and `dpi`.
- `-trap-heap-exhausted` is gone from the build: poc 0.16.0 removed
  it, and a `NEW` that finds no memory always stops podoc now.

## 0.2.0 (2026-12-02)

- **pic diagrams in HTML** (Phase 30, decisions 70 to 77): `-F mppic`
  draws `pic` blocks as SVG or PNG images for HTML, through groff,
  Ghostscript and `pdftocairo`, with the settings `format` and `dpi`.
  A block that reads a file is drawn again on every run.
- pic diagrams elsewhere (decisions 67 to 69): centred in ConTeXt;
  `.LP` before a picture right after a heading in ms; text in mom
  set at 10 points, as in ms.
- The module `PdContext` is now `PdTemplateContext`, so that no two
  file names differ only in case (`PdConTeXt`).

## 0.1.0 (2026-11-28)

The proof of concept is finished: podoc reads pandoc's markdown, with
YAML metadata, reStructuredText and Org mode, and writes HTML, groff
`ms` and `mom`, ConTeXt, markdown, plain text and JSON, with templates;
it makes PDF with `pdfroff`, `groff -Tpdf`, `pdfmom` or `context`. The
filters and `pandoc-include` that the user's writing builds use are
built in, with podoc's own code highlighting, mermaid diagrams through
pomermaid and pic diagrams through groff and mppic.
