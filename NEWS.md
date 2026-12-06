# podoc's news

Each release, newest first. The details are in PLAN.md's State, and
how to use what is new in docs/user/podoc.md.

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
