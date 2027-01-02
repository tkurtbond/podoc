# podoc

podoc is a small subset of [pandoc](https://pandoc.org) 3.10, written
in Oberon-2 and built with the Peaseblossom Oberon Compiler (`poc`).
It reads pandoc markdown with YAML metadata, reStructuredText and
Emacs Org mode. It writes HTML, groff
`ms`, ConTeXt, markdown, plain text and pandoc's JSON, and the `mm` and `mom`
macros and Lout, which pandoc does not, and it makes PDF with `pdfroff`,
`groff`, poroff, ConTeXt, `pdfmom` or polout. It is for systems where pandoc is too
big to install or will not build, and it runs only the parts of pandoc
that a set of writing builds use. Where it does those things, its
output is pandoc's, or equivalent to it. Where it knowingly differs,
[differences.md](differences.md) says how.

## What it needs

- To build: `poc` and the poc libraries ArgParser 0.2.0, Ropes 0.1.0
  and pounicode 0.1.0, or later versions, installed under both size models (`-O2` and `-OC`) in
  `~/.local/lib/poc`, and GNU make. podoc has one small C part, for
  globs (`opendir`, `readdir`, `stat`), and needs no other C library.
- To run: a POSIX `/bin/sh`. For PDF output, it also needs `mkdir`,
  `cp` and `rm`, plus the engine:
  - for `ms`: poroff 0.1.0 or later, the default (see "PDF through poroff"); or, with
    `--pdf-engine=groff`, groff with `gropdf` and `-k` (`preconv`). groff 1.23.0
    and 1.22.4 work (1.22.4 numbers the contents page "1", not "i");
    1.19.2, as in NetBSD's base system, does not. groff 1.24.2 and
    1.25.0 work with `--pdf-engine=groff` (with pandoc's ms output,
    1.25.0 prints a stray `.pdfbookmark` line after each heading and
    makes no bookmarks; see differences.md). groff 1.25.0 itself
    repeats a word, and spaces out a line, in an `.SH` or `.NH`
    heading that wraps to a second line, under `-Tpdf` and `-Tps`
    and under `-Tascii`, `-Tutf8` and `-Tlatin1` alike; 1.24.2 and
    1.23.0 do not. From 1.24 on, ms sets the page footer one line
    higher than 1.23.0 did, which moves nothing else. Since groff 1.24,
    `pdfroff` is not part of groff: with the pdfmark macros, it is now
    the separate groff-pdfmark package. An older `pdfroff` left on the
    PATH may then make an empty PDF without reporting an error;
  - for `ms` and `mm` through poroff (`--pdf-engine=poroff`): poroff's `tbl`,
    `eqn`, `troff` and `dpdf`, and `pic` for pictures, or `dpost` and
    Ghostscript's `ps2pdf` in place of `dpdf`, poroff's under the
    names it installs them by, `potroff` and so on, or these (see
    "PDF through poroff");
  - for `mm` through groff: groff 1.23 or later;
  - for `context`: ConTeXt LMTX;
  - for `mom`: groff 1.23 or later, with `pdfmom`, and `pdfinfo`
    (poppler) for the sizes of images that give none (see "mom");
  - for `lout`: polout 0.4.0 or later (0.3.0 stops on an `@HSpan` or
    `@VSpan` out of place; an older polout lacks straight quotes, the
    book's four levels of sections, and sets the rest of the document
    aside after an object too high for a page);
  - for SVG images in ConTeXt: `rsvg-convert` (optional).
- For images in ms output (see "Images in ms"), optionally:
  `rsvg-convert` for SVG, and `img2pdf` or ImageMagick (`magick`, or
  version 6's `convert` and `identify`) for PNG, JPEG, GIF and other
  bitmaps. groff before 1.25 reads only PDF 1.4, which podoc asks
  `rsvg-convert` for.
- For EPS and PostScript images in PDF made with `groff`, and in mom
  output: Ghostscript (`gs`), optionally.
- For images in Lout output other than PNG, JPEG and EPS, optionally:
  `rsvg-convert` and `pdftocairo` (poppler) for SVG, `pdftocairo` for
  PDF, and ImageMagick for other bitmaps (see "Lout").
- For pic diagrams in HTML (`-F mppic`), optionally: groff, with
  `gropdf`, Ghostscript (`gs`) and `pdftocairo` (poppler).
- For equations (`-F polout-eq`), optionally: polout 0.4.0 or later,
  and for HTML `pdftocairo`.

podoc is built and tested on Linux (Fedora), FreeBSD, NetBSD and
OpenBSD.

## Building and installing

    make                 # build/O2/podoc and build/OC/podoc
    make test            # the tests, under both size models
    make install         # podoc and subs2yaml in ~/.local/bin

`make install` installs the `-OC` build. `PREFIX` (default `~/.local`),
`BINDIR`, `DOCDIR` and `DESTDIR` choose where it goes. `MODEL=O2`
installs the `-O2` build instead. `make uninstall` removes what
`make install` installed.

## Using it

The command line is pandoc's:

    podoc [OPTIONS] [FILES]

podoc joins its input files, as pandoc does, or reads standard input
when no files are named. `podoc --help` lists the options:

| Option | Meaning |
|---|---|
| `-f`, `-r`, `--from`, `--read` | the input format: `markdown`, `rst` or `org` |
| `-t`, `-w`, `--to`, `--write` | `html` (`html5`), `ms`, `mm`, `mom`, `lout`, `context`, `markdown`, `plain`, `json` or `pdf`; `plain+gutenberg` for Project Gutenberg's conventions |
| `-o FILE` | the output file; with no `-t`, its extension names the format |
| `-s`, `--standalone` | a whole document, through a template |
| `--template FILE` | the template (implies `-s`) |
| `-V KEY[=VALUE]` | a template variable |
| `-M KEY[=VALUE]`, `--metadata-file FILE` | metadata |
| `-H`, `-B`, `-A FILE` | text for the header, before the body, after the body |
| `--toc`, `--toc-depth N`, `-N` | a table of contents; numbered sections |
| `--top-level-division default\|section\|chapter\|part` | what a level-1 heading is, for `context` (see "ConTeXt") and `lout` (see "Lout") |
| `-c URL`, `--id-prefix STRING` | a style sheet and an identifier prefix, for HTML |
| `--pdf-engine PROGRAM`, `--pdf-engine-opt STRING` | how PDF is made |
| `--extract-media DIR` | copy the local images into `DIR` and refer to the copies |
| `-F PROGRAM`, `-L FILE` | the built-in filters (see below) |
| `--code-style none\|mono\|proportional` | how code is highlighted (podoc's own; see "Code highlighting") |
| `--code-align none\|fixed\|elastic\|hybrid` | how proportional code is aligned (podoc's own) |
| `--code-keywords LANG:FILE` | change a language's reserved words (podoc's own) |
| `--wrap auto\|none\|preserve` | wrapping: for `plain`, `markdown`, `ms` and `context`, `auto` (the default) wraps at `--columns`; HTML is not wrapped |
| `--columns N` | the line length, 72 by default; it also sets table column widths, as in pandoc |
| `--tab-stop N`, `-p` | tabs |
| `--verbose` | informative messages: for `rst`, pandoc's `[INFO]` lines for what the reader skips; for polout, its runs and all its messages |
| `--unknown warn\|error` | for `rst`, report unknown directives and roles, and options the reader skips; for `org`, unknown keywords, blocks and macros, and LaTeX commands kept raw; as warnings, or stop at the first with status 64 (podoc's own) |

The formats are inferred from the file names as pandoc infers them:
`-o book.html` writes HTML, and `-o book.pdf` makes PDF. For PDF,
`--pdf-engine` chooses the engine (`pdfroff`, `groff` or `poroff`,
which take ms, the last two mm as well, `context`, `pdfmom`, which takes mom, or `polout`, which takes
Lout), and the engine implies the writer; `-t ms` alone uses `poroff`,
where pandoc uses `groff`, `-t mm` alone uses `poroff` too, `-t context` alone uses `context`, `-t mom` alone
uses `pdfmom`, and `-t lout` alone uses `polout`.
With none of these named, `podoc -o book.pdf book.md` uses ms and
`poroff`; pandoc's default, LaTeX, is not available.

ms written as text (`-t ms`, `-o book.ms`) is for poroff too, through
`potroff -mg -mpdf -ms`, unless `--pdf-engine=groff` or `pdfroff` is
given, for ms as pandoc writes it. Give that option for a document
or a `--template` with groff's own requests in it.

### Memory

podoc's heap may grow to 1 GB, enough for an input of about 35 MB.
For a larger one, set `PODOC_HEAP_LIMIT` to the limit in megabytes:

    PODOC_HEAP_LIMIT=4096 podoc -o big.html big.md

When the heap is full, podoc stops with "heap exhausted: NEW cannot
allocate the block" and status 11, or, if it ran out inside one of
its libraries, with "NIL pointer dereference". Close to the limit it
can run for minutes before it stops.

### Examples

    podoc -s --toc -o book.html book.md
    podoc -t ms --pdf-engine=pdfroff -V papersize=letter -o book.pdf book.md
    podoc -t context --pdf-engine=context -o book.pdf book.md
    podoc -t mm --toc -N -o book.pdf book.md
    podoc -t mom --toc -V papersize=a4 -o book.pdf book.md
    podoc -t lout --toc -V documentclass=book -o book.pdf book.md
    podoc -F pandoc-include -L subs.lua \
      --metadata-file=substitutions.yaml -o whole.md -t markdown book.md

## The markdown it reads

podoc reads pandoc's markdown with its default extensions, among them:

- paragraphs, ATX and setext headers, block quotes, lists, code
  blocks, horizontal rules, line blocks and definition lists;
- emphasis, links, images with attributes, footnotes, strikeout,
  superscript, subscript, and smart punctuation;
- YAML metadata blocks, pipe, simple, multiline and grid tables
  (with row and column spans), raw blocks
  and inlines, raw HTML, fenced divs, bracketed spans, and automatic
  header identifiers.

The `%` title block at the top of a document gives the title, the
authors (separated by `;` or line ends) and the date, as in pandoc;
a YAML metadata block wins over it. Raw TeX blocks and citations are
not read. Of the extensions, only `grid_tables` and
`pandoc_title_block` can be turned off, with `-f markdown-grid_tables`
or `-f markdown-pandoc_title_block`; as in pandoc, an extension both turned on
and off (`-f markdown-grid_tables+grid_tables`, in either order) is
on. The full list of what is not read is in
[differences.md](differences.md).

podoc's reStructuredText reader, `-f rst` (and `.rst` inputs), reads
what pandoc's does: sections, every kind of block, inline markup and
roles, substitutions, references, footnotes and citations, every
directive pandoc knows (with `include`), grid and simple tables and
the table directives, and `-f rst+lhs`. With `-s` it promotes a lone
top section to the title, and a lone subsection to the subtitle, and
takes the document's first field list as metadata, as pandoc does. On
the user's 73 reStructuredText files its output was pandoc's, byte for
byte, with and without `-s` (2026-11-21).

pandoc passes over unknown directives and some role options in
silence, or reports them only with `--verbose`. podoc's
`--unknown=warn` reports each as a warning, with its position, and
`--unknown=error` stops at the first with status 64, so a document
can be checked for what neither program will render.

podoc's Org mode reader, `-f org` (and `.org` inputs), reads what
pandoc 3.14's does: the headline tree, with tags, `TODO` keywords,
priorities, property drawers and the export settings (`#+OPTIONS:`,
`#+SELECT_TAGS:`, `#+EXCLUDE_TAGS:`, `#+TODO:`, ...); lists, blocks,
drawers, tables and figures; emphasis, links, targets, footnotes,
citations, macros, export snippets, inline source, math and Org
entities; the document keywords as metadata (`#+TITLE:`, `#+AUTHOR:`,
`#+DATE:`, `#+LATEX_HEADER:`, ...); and `#+INCLUDE:`. Its extensions
are pandoc's ten: `auto_identifiers`, `ascii_identifiers`,
`gfm_auto_identifiers`, `citations`, `special_strings`, `task_lists`,
`smart`, `smart_quotes`, `fancy_lists` and `east_asian_line_breaks`,
turned on and off as in pandoc (`-f org-citations`). LaTeX commands
other than Org entities are kept as raw LaTeX, where pandoc turns
those it knows into text (see [differences.md](differences.md)). On
the user's 663 Org files its JSON was pandoc's, byte for byte, but for
one file with such a command (2026-11-26).

The Org reader's `--unknown=warn` reports, with file, line and
column, what it keeps unread or makes into something no writer may
render: a keyword it does not know (`#+FOO: x`, kept as raw Org), a
`#+BEGIN_` block it does not know (`#+BEGIN_center`, made a `Div`),
a macro never defined (`{{{name}}}`, left as text) and a LaTeX command
kept raw (`\textsc{x}`). What the author asked to drop is not
reported: `COMMENT` trees, `noexport` and excluded tags, comment
blocks and lines, `:nil` settings, `ARCHIVE` trees, and drawers and
planning lines. `--unknown=error` stops at the first with status 64.

## Templates

podoc carries pandoc 3.14's default templates for `html5`, `ms`,
`context`, `markdown` and `plain`, and its own for `mom` (see "mom"). `--template NAME` looks for the name as
given, then with the format's extension added, then in pandoc's user
data directory (`$XDG_DATA_HOME/pandoc/templates`, or
`~/.pandoc/templates`). Templates use pandoc's template language, with
its variables, conditionals, loops, partials and pipes. The `left`,
`right` and `center` pipes are not supported.

## Filters

podoc runs no external filters. In their place it has built-in code,
chosen by the filter's file name (in any directory). Each name must be
given with the option pandoc uses for that filter:

| Given as | What podoc does |
|---|---|
| `-F pandoc-include` | `!include` lines, with globs, `incrementSection`, and image paths rewritten |
| `-L subs.lua` | replaces text using the `substitutions` map in the metadata |
| `-L strip-comments.lua` | removes every paragraph that starts with `%` |
| `-L general.lua` | the Div and Span classes, for each output format; for mm and mom, as for ms, with `for-format mm` and `for-format mom` |
| `-L toc-columns.lua` | a two-column table of contents, for ConTeXt |
| `-L combine-docs.lua` | the files listed in `combine` metadata, combined as one digest |
| `-F pandoc-mermaid-selenium-filter` or `-F pomermaid` | draws the `mermaid` code blocks with pomermaid (see mermaid diagrams) |
| `-F mppic` | draws the `pic` code blocks, with groff's pic or mppic, or as images for HTML (see pic diagrams) |
| `-F polout-eq` | sets the `eq` code blocks, Lout's `@Eq`, as images drawn by polout (see Equations) |
| `-F podoc-xref` | makes references to sections, figures, tables and paragraphs by number, title and page (see Cross-references) |

Any other filter ends podoc with status 83.

### mermaid diagrams

With `-F pandoc-mermaid-selenium-filter` or `-F pomermaid`, each
code block with the class `mermaid` is drawn by pomermaid, which must
be in the PATH:

- **ms and mm for poroff**, the default engine: an SVG image, in
  `mermaid-images` as for the formats below, since poroff's pic does
  not read the groff pic that pomermaid writes. pomermaid draws it with
  groff, so groff must be installed as well as poroff. Its labels are
  outlines, so they cannot be searched or copied in the PDF. The image stays
  after the PDF is made, and ms or mm written as text needs it there.
- **mom, and ms and mm for groff** (`--pdf-engine=groff` or
  `pdfroff`): pomermaid's pic, as a raw block. groff draws it
  with `-p`, which podoc passes when it makes the PDF; to run groff
  on podoc's ms, mm or mom yourself, give `-p` too.

  In ms, mm and mom, with either, the diagram's text is
  in the `fontfamily` variable or metadata field, with `R` added (`TR`
  by default), at `pointsize` (10 points for ms and mm, 12.5 for mom).
- **ConTeXt**: pomermaid's MetaPost, in `\startMPcode`, in
  pomermaid's own fonts.
- **Every other format** (HTML, markdown, ...): an SVG,
  `mermaid-images/<sha1>.svg` beside the document, named by the
  SHA-1 of the block's text, and a paragraph with that image in the
  block's place, with the block's identifier and attributes. An SVG
  that is already there is used as it is. pomermaid needs groff, and
  `mutool` or `pdftocairo`, to make SVG. For Lout its labels are
  outlines, as for poroff.

Each diagram can have its own settings, given (the first that is
there is used):

1. as the block's attributes `size`, `subgraphs` and `font`:
   ```` ``` {#museum .mermaid size=7} ````;
2. under `mermaid.diagrams.<id>` in the metadata, a YAML block or
   `--metadata-file`, where `<id>` is the block's identifier;
3. as the variables `mermaid-size`, `mermaid-subgraphs`,
   `mermaid-width` and `mermaid-font` (`-V mermaid-size=8`), or the
   metadata fields of those names;
4. under `mermaid` in the metadata, for every diagram.

```yaml
mermaid:
  size: 8
  subgraphs: side
  diagrams:
    museum:
      size: 7
      subgraphs: stack
      width: 4i
```

| Setting | Meaning |
|---|---|
| `size` | the text's size in points (`p` or `pt` may follow), pomermaid's `--size`. In ConTeXt, podoc also sets the diagram in that body font (`\switchtobodyfont`), which scales its text, boxes and spacing: a smaller size, a smaller diagram. For ms, mm and mom it replaces `pointsize`. |
| `subgraphs` | `stack`, pomermaid's default, each subgraph a band below those it has edges from; or `side`, the nodes ranked by the edges alone, so that subgraphs stand side by side, as in Mermaid. pomermaid's `--subgraphs`. |
| `width` | the widest the diagram may be, a number with `i`, `c` or `p` (`0`, no limit), pomermaid's `--width`. Not a block attribute: there, as with the Python filter, `width` is the image's width in HTML. |
| `font` | for ms, mm and mom, the groff font of the text (`HR`), pomermaid's `--font`; it replaces `fontfamily`. |

A setting podoc cannot use is warned about, and the next place is
looked at. An SVG drawn with settings is named by the SHA-1 of its
text and its settings, so that changing them makes a new one; the
attributes `size`, `subgraphs` and `font` are not copied to the image.

If pomermaid is not found, or a diagram has an error, podoc warns,
passing on pomermaid's messages, and the block stays a code block.
Without the filter, mermaid blocks are code blocks.

### pic diagrams

With `-F mppic`, each code block with the class `pic` is drawn as a
picture in the pic language, as GNU pic in groff reads it:

````markdown
``` pic
box "A"; arrow; circle "B"
```
````

- **ms, mm and mom**: a raw block, for groff's pic. A block with no
  `.PS` line is put between `.PS` and `.PE`; one that has a `.PS`
  line (`.PS`, `.PS 3 2`, `.PS <file`) is passed as it is, so it may
  hold several pictures, or set the picture's size. groff draws it
  with `-p`, which podoc passes when it makes the PDF; to run groff on
  podoc's ms or mom yourself, give `-p` too. No other program is
  needed. In ms, a block right after a heading has `.LP` before it,
  so that the heading's bold does not carry into the picture. In mom,
  the block is between `.ps 10` and `.ps`: a picture's boxes are
  sized in inches, but its text is set in the document's size, and
  mom's 12.5 points would run out of boxes drawn for ms's 10.
- **ConTeXt**: what mppic writes, MetaFun, as a raw block; mppic must
  be in the PATH. Before the first picture podoc writes
  `\usecolors[x11]`, so that pic's colours (`"red"`, `"grey50"`) are
  ConTeXt's. A picture that sets `figname` is a graphic that mppic
  defines but does not draw; podoc places it where its block is, with
  `\useMPgraphic{<figname>}`. The picture is centred, as groff's
  `.PS` centres it.
- **HTML**: an image, SVG by default or PNG, in `pic-images` beside
  the document, and a paragraph with that image in the block's
  place, with the block's identifier and attributes (see "Images for
  HTML" below).
- **Every other format** (markdown, plain text, ...): the code block,
  as it is.

`.PS <file` reads the file in that line's place, as groff does: the
file holds its own `.PS` and `.PE`, and a relative name is found from
the directory podoc is run in. mppic is run with `-S`, so a picture's
`sh` commands are never run, as groff's pic runs them only with `-U`.
As in groff, a box given a colour with `colour` is filled with it.

In ConTeXt, a picture's text is troff's by default, as for groff: its
escapes (`\fB`, `\s+2`, `\(em`) are translated, and TeX's special
characters are printed (mppic's `--troff-text`). With the setting
`text` set to `tex`, the text is TeX, passed as it is (`"$x^2$"`). It
is given, as mermaid's settings are, in the first of:

1. the block's attribute `text`: ```` ``` {#flow .pic text=tex} ````;
2. `pic.diagrams.<id>.text` in the metadata, where `<id>` is the
   block's identifier;
3. the variable `pic-text` (`-V pic-text=tex`), or the metadata field
   of that name;
4. `text` under `pic` in the metadata, for every picture.

```yaml
pic:
  text: tex
  diagrams:
    flow:
      text: troff
```

A value other than `troff` or `tex` is warned about, and the next
place is looked at. The setting is for ConTeXt only: groff's pic
always reads troff's text, so in ms, mom and HTML a picture's TeX
(`"$x^2$"`) is printed as it is.

#### Images for HTML

For HTML, groff draws the picture, as for ms's PDF, so it looks the
same and its troff text means the same: `groff -p -Tpdf` on the
block's text, in the form given to ms, on a page large enough for
any picture; Ghostscript (`gs`) finds the picture and crops the page
to it, with 4 points around it; `pdftocairo` makes the image. An
SVG's width and height are in points: where an older poppler writes
them with no unit, which a browser takes as pixels, podoc adds `pt`.
groff, `gs` and `pdftocairo` must be in the PATH; for the other
formats podoc needs none of them.

Two settings, given in the same places as `text` (the block's
attribute, `pic.diagrams.<id>`, the variable or metadata field
`pic-format` or `pic-dpi`, and the map `pic`), choose the image:

| Setting | Meaning |
|---|---|
| `format` | `svg`, the default, or `png`. An SVG scales; its text is drawn as outlines, so it needs no fonts, but cannot be selected. |
| `dpi` | a PNG's resolution, in dots per inch, a whole number from 1 to 2400: 192 by default, twice CSS's 96, sharp on high-density screens. Not looked at for SVG. |

```yaml
pic:
  format: png
  diagrams:
    flow:
      dpi: 288
```

A value podoc cannot use is warned about, and the next place is
looked at. So that a PNG shows at the picture's size, the image gets
a `width` in px, its width in pixels times 96 over its `dpi`, unless
the block gives `width` or `height`.

The image is `pic-images/<sha1>.svg` or `.png`, named by the SHA-1
of the block's text, and for a PNG of its `dpi` too, so that a
changed picture or resolution makes a new file. A file that is
already there is used as it is, and not drawn again, except for a
block that may read a file, whose picture can change when its text
does not: one with a `.PS <file` line, the word `copy` (pic's `copy
"file"`) or a line that starts with `.so`. Such a block is drawn on
every run, and its image replaced. The attributes `text`, `format`
and `dpi` are not copied to the image; the others are, `width`
among them.

If mppic is not found, podoc warns once, and the blocks stay code
blocks. mppic's messages are passed on as warnings, with the line
numbers of the block's text; a picture mppic cannot draw stays a code
block, with a warning. groff's own messages, for ms and mom, come when
groff runs. For HTML, if groff, `gs` or `pdftocairo` is not found,
podoc warns once, naming it, and the blocks stay code blocks; groff's
messages are passed on as warnings, with the line numbers of the
block's text, and a picture a program fails on, or that draws
nothing, stays a code block, with a warning. Without the filter, pic
blocks are code blocks.

### Equations

A code block with the class `eq` holds an equation in Lout's `@Eq`
notation (see Lout's user's guide, in polout's `manuals/`):

````markdown
``` {.eq #circle}
x sup 2 + y sup 2 = r sup 2
```
````

The Lout writer sets it itself, as a centred equation (see "Lout").
For the other formats, `-F polout-eq` has polout draw it, as an
image the equation's size, set as a centred display:

- **ms**: a PDF, with `.PDFPIC`, after `.LP`;
- **mom**: a PDF, with `.PDF_IMAGE -C`;
- **ConTeXt**: a PDF, with `\externalfigure`, between
  `\startalignment[middle]` and `\stopalignment`;
- **HTML**: an image, SVG by default or PNG, in a paragraph inside a
  Div with the class `eq` and the style `text-align: center`. Its
  `alt` is the block's text, its lines joined.
- **Every other format** (markdown, plain text, ...): the code
  block, as it is.

The block's identifier is kept: a target for links (`.pdfhref M` in
ms with a PDF engine, `TARGET` in mom, `\reference` in ConTeXt), the
image's `id` in HTML. Its other attributes go to the image, as for
any image: `width` and `height` among them.

The PDF is made by `polout -8 -a -S -PDF` in a temporary directory,
from a file of

```
@SysInclude { eq }
@SysInclude { picture }
@Illustration { @Eq {
the block's text
} }
```

which gives a page the equation's size. For HTML, `pdftocairo` makes
the SVG (its size in points) or PNG from it. The settings `format`
and `dpi` choose the image, as for pic diagrams (see "Images for
HTML"), and are looked for in the same places, with `eq` for `pic`:
the block's attribute, `eq.diagrams.<id>`, the variable or metadata
field `eq-format` or `eq-dpi`, and the map `eq`:

```yaml
eq:
  format: png
  dpi: 288
```

They are for HTML only, and are not copied to the image. A PNG gets a
`width` in px that shows it at the equation's size, unless the block
gives `width` or `height`.

The image is `eq-images/<sha1>.pdf`, `.svg` or `.png`, named by the
SHA-1 of the block's text, and for a PNG of its `dpi` too. A file
that is already there is used as it is, and polout is not run again.
With `--extract-media=DIR`, ms, mom and ConTeXt name copies in
`DIR/eq-images`.

polout's messages are passed on as warnings, with the line and
column in the block's text, and the block's identifier if it has one:

```
podoc: [WARNING] eq block #bad, line 2, column 3: symbol @Foo unknown or misspelt
```

polout ends with status 0 even after such an error, so the equation
is set as polout set it. If polout fails, or makes no PDF, or an
empty one, the block stays a code block, with a warning. If polout,
or for HTML `pdftocairo`, is not found, podoc warns once, naming it,
and the blocks stay code blocks; so do they if `pdftocairo` fails,
its messages passed on. Without the filter, `eq` blocks are code
blocks.

### Cross-references

With `-F podoc-xref`, a document can refer to its own sections, figures,
tables and paragraphs by number, title and page, each reference a link:

> See section 2.8, “Combat”, on p. 23.

ConTeXt and Lout supply the numbers and pages, so they are right in the
PDF:

    podoc -t context -N -F podoc-xref -o book.pdf book.md
    podoc -t lout -N -F podoc-xref -o book.pdf book.md

HTML has the numbers and titles, but no pages, and the other formats only
links with the title (see "Other formats" below). The numbers need `-N`,
or in ConTeXt a template that numbers the headings. Give
`-F podoc-xref` after filters that bring in text, such as
`pandoc-include` and `combine-docs.lua`.

The filter is podoc's own. pandoc has none like it, and without `-F
podoc-xref` the references below are only text.

#### Naming a place

Anything with an identifier can be referred to:

| | markdown | reStructuredText |
|---|---|---|
| a heading | `## Combat {#combat}` | `.. _combat:` on a line before it |
| a paragraph | `::: {#surprise}` and `:::` on lines around it, or `[]{#surprise}` at its start | `.. _surprise:` on a line before it |
| words | `[morale checks]{#morale}` | `` _`morale checks` ``, whose identifier is `morale-checks` |
| a figure | `![A map](map.png){#fig:map}` | `.. _map:` before `.. figure::` |
| a table | `: The odds {#tbl:odds}`, its caption | `.. _odds:` before `.. table::` |

In reStructuredText, leave a blank line after a `.. _name:` line. A
heading without an identifier of its own gets one from its text, as
always (`## Hit Points` is `hit-points`). A code block's own identifier,
or that of an image within a line of text, cannot be referred to: put the
block in a `:::` Div, or `[]{#name}` beside the image.

#### Referring to it

| | markdown | reStructuredText |
|---|---|---|
| in full | `[combat]{.xref}` | `` :xref:`combat` `` |
| only the number | `[combat]{.xref-number}` | `` :xref-number:`combat` `` |
| only the title | `[combat]{.xref-title}` | `` :xref-title:`combat` `` |
| only the page | `[combat]{.xref-page}` | `` :xref-page:`combat` `` |
| in your own words | `[the rules]{.xref to=combat}` | `` :xref:`the rules <combat>` `` |

The roles need no `.. role::` in the document, though one does no harm
(but not one based on another role, as `xref(emphasis)`, which loses the
name). `--unknown=warn` and `--unknown=error` report a role that is not
declared, so declare the roles if you use those.

A heading can also be named by its text, exactly as it is written but
for its formatting: `[Hit Points]{.xref}`, `` :xref:`Hit Points` ``. An
identifier is looked for first. If several headings have the text, the
first is taken, with a warning.

A paragraph or words have no number or title, so a reference to them
gives those of the section they are in, with their own page:
`[surprise]{.xref}` may give “section 2.8, “Combat”, on p. 24” where
section 2.8 starts on page 23. The link goes to the paragraph.

What is not there is left out. A heading with no number (without `-N`,
or `.unnumbered`) gives “Combat”, on p. 23. Figures and tables have no
number in podoc's ConTeXt template, and give their caption and page;
where a template or `header-includes` numbers them, as
`\setupfloat[figure][default={here}]` does, they give “figure 3, “A
map”, on p. 9”. In the title, other metadata and headings, podoc goes by
`-N` and `.unnumbered` alone. For Lout see "In Lout" below.

If nothing has the name, podoc warns and writes `??`, or for a reference
in your own words those words, without a link.

With `-s`, which PDF output implies, a reStructuredText document's lone
top heading becomes its title, and can no longer be referred to.

#### Styles

The metadata map `xref-styles` defines more ways to word a reference. Each
entry `NAME` gives a class and a role `xref-NAME`:

```yaml
xref-styles:
  short: '§{number}, p. {page}'
  see: 'see *{title}* (p. {page})'
```

`[combat]{.xref-short}`, or `` :xref-short:`combat` ``, then gives “§2.8,
p. 23”. For reStructuredText, keep the map in a YAML file:

    podoc -t context -N -F podoc-xref --metadata-file=styles.yaml \
      -o book.pdf book.rst

Put the text in quotes, since YAML takes a brace at its
start for a map. It is read as markdown, and may hold:

| | Gives |
|---|---|
| `{number}` | the number |
| `{title}` | the title, or a figure's or table's caption |
| `{page}` | the page number |
| `{kind}` | `section`, `figure` or `table`, or `chapter` or `part` for a heading that `--top-level-division` makes one; in a Lout book also `appendix`, `preface` or `introduction` |

A comma and a space divide a style into parts. A part whose number or title
is not there is left out whole, so `short` gives “p. 23” for a heading
with no number. If no part is left, the reference gives the title, or
without one the page.

The entries `default`, `number`, `title` and `page` change podoc's own
styles. `default` is the style of `.xref`, for instance in German:

```yaml
xref-styles:
  default: 'Abschnitt {number}, „{title}“, S. {page}'
```

#### In Lout

References are as in ConTeXt, in a doc, a report or a book (see "Lout"):
chapter 3, “Combat”, on p. 23; appendix A, “Tables”, on p. 60. What has a
number in the PDF has it in the reference, and the number is left out for
the rest:

- a book's preface, its introduction and the sections in them, and its
  parts;
- a heading deeper than Lout's sections go, or one in a list, a
  quotation, or a Div of the class `box` or `keep`;
- a table, and a figure unless `lout-figure-location` is set. With it, a
  figure gives “figure 3, “A map”, on p. 9”, with the page it floats to.

polout needs two or three runs to find the numbers and pages, which podoc
gives it. If you run polout yourself, or set `lout-runs` too low, a
number is `??` and a page blank until it has had them.

#### Other formats

In HTML a reference has the number, with `-N`, and the title, but no
page: section 2.8, “Combat”. Any part of a style with `{page}` is left
out, so `short` gives “§2.8”, and `see`, which is all one part, and
`.xref-page` give the title. For a style meant for both, put the page
after a comma: `'see *{title}*, p. {page}'`. Figures and tables give
their caption, as HTML has no numbers for them.

In every other format a reference is an ordinary link, its text the title
or your own words.

### Substitutions

`subs.lua` keeps its table in a Lua file. podoc reads the table from
metadata instead, usually kept in its own YAML file:

```yaml
substitutions:
  "|SCA|": Seltroti
  "|PKA|": Bayhang Avirang
```

Give it with `--metadata-file=substitutions.yaml`. Each key is replaced
in the text by its value. The keys are literal text. The values are
metadata, so they are read as markdown and taken as plain text: put a
backslash before `*`, `_` or a backquote, and before an apostrophe
that should stay straight. `subs2yaml` converts a `substitutions.lua`
file:

    subs2yaml substitutions.lua > substitutions.yaml

## Code highlighting

pandoc highlights code with its skylighting library. podoc has a small
highlighter of its own, for the HTML, ms, mom, ConTeXt and Lout writers:
reserved words are bold and comments italic; strings and everything
else are left as they are. It is off by default, and then podoc writes
what `pandoc --syntax-highlighting=none` writes.

`--code-style`, or the metadata field `code-style`, chooses it:

- `none`, the default: no highlighting.
- `mono`: code in the monospaced font, highlighted.
- `proportional`: code blocks in the text font, highlighted and
  aligned (see below). Inline code stays in the monospaced font.

A code block or inline code with the class `.plain`, `.mono` or
`.proportional` takes that style, whatever the document's. Otherwise
the command line wins over the metadata.

The language is the first class that names one: ```` ```oberon ````
or `` `x`{.c} ``. Code with no language, or one podoc does not know,
is not highlighted, but in the proportional style it is still aligned.
The languages, with their names:

| Names | Language |
|---|---|
| `oberon`, `oberon2` | Oberon-2 |
| `oberon1`, `oberon87` | the original Oberon (the 1990 report) |
| `oberon07` | Oberon-07 (the 2016 revision) |
| `cp`, `componentpascal` | Component Pascal |
| `modula2` | Modula-2 |
| `pascal`, `fpc` | Free Pascal's default mode |
| `objfpc`, `delphi`, `tp`, `macpas`, `iso` | Free Pascal's other modes |
| `ada` | Ada 2022 |
| `c`, `cpp` | C and C++ |
| `sh`, `bash` | the POSIX shell and bash |

Names are lower case. A language that ignores case (Pascal, Ada) finds
its reserved words in any case.

### Alignment

In the proportional style the text font's letters have different
widths, so the source's spaces cannot line columns up. podoc cuts each
line at every run of two or more spaces, and places the pieces by
their columns in the source. `--code-align`, or the metadata field
`code-align`, chooses how:

- `hybrid`, the default: pieces that start in the same column on
  consecutive lines form a group, placed at its column or, if the text
  before any of them is wider, after the widest; the whole group moves
  together.
- `fixed`: each piece at its column, or after the text before it if
  that is wider.
- `elastic`: each group just after its widest preceding text, ignoring
  the columns.
- `none`: the source's spaces, unaligned.

A line's indentation is always placed by its column. HTML and Lout
have only `fixed`: `elastic` and `hybrid` give `fixed` there, since
neither can measure text to place what follows it. Copying code from
an HTML page gives the source's text, spaces and all.

Two template variables, plain numbers of ems, set the measures:
`code-column`, the width of a column (0.5 by default), and `code-gap`,
the least space between two pieces (1). For example, `-V
code-column=0.4 -V code-gap=2`. In ms and mom the em is that of the
point size where the template sets them, near its top. In Lout they
are multiples of the font's size, `f`, and the metadata fields
`code-column` and `code-gap` set them too; a value that is not a
number is warned about and the default used.

In Lout, the setting `lout-code` (a variable or metadata) set to
`packages` writes code blocks in Lout's own program packages, for the
languages they cover: `c` and `cpp` (`@CP`), `python`, `perl`,
`java`, `javascript` or `js`, `haskell`, `ruby`, `tcl`, `eiffel`,
`blue`, `rsl`, `ada`, and `oberon` or `oberon2` (`@Oberon`). The
style `mono` is the packages' `style { fixed }` and `proportional`
their `style { varying }`, with `straightquotes { Yes }`; the faces
are the packages' own, set in their setup (`@PythonSetup` and the
rest), so `fixed` is plain Courier unless the setup makes it bold or
italic. Other languages, inline code, the style `none`, and a block
whose text holds `@End` keep podoc's own highlighting. polout runs the
packages' filter, poprg2lout, so the document must include their setup
files and polout must run without `-S`. Another value of `lout-code`
is warned about.

### Reserved words

Each language has a built-in list of its reserved words, from its
report or standard. `--code-keywords=LANG:FILE` changes it with the
words in `FILE`, separated by spaces or line ends; `#` at the start of
a word starts a comment that runs to the end of the line. A word is
added to the list, and `-word` takes `word` out of it. If the file's
first line is `#!replace`, its words replace the list:

    #!replace
    # Only these words are reserved.
    MODULE PROCEDURE BEGIN END

The metadata field `code-keywords` does the same, a map from
languages to words, as a list or a string of words separated by
spaces:

    code-keywords:
      c: [widget, gadget, -int]
      sh: -case
      ada:
        replace: true
        words: [procedure, begin, end]

A language's names share one list: a change to `pascal` changes
`fpc`. The built-in lists are changed first by the metadata, then by
each `--code-keywords` file in turn. An unknown language or a missing
`:` on the command line ends podoc with status 6, and a file that
cannot be read with status 1; in the metadata, an unknown language is
a warning.

### In each format

- **HTML:** reserved words in `<b>`, comments in `<i>`. Proportional
  code blocks have the class `pd-proportional`; with `-s`,
  `styles.html` styles them and their alignment.
- **ms:** code in `\f[CR]` (Courier), reserved words in `\f[CB]` and
  comments in `\f[CI]`; proportional code in `\f[R]`, `\f[B]` and
  `\f[I]`.
- **mom:** `\*[BD]` and `\*[IT]`; proportional code blocks are
  `.QUOTE`s in roman. `code-indent` sets their indent.
- **ConTeXt:** monospaced code in `\starttyping[escape=yes]`;
  proportional code in `\startlines`, with macros podoc writes before
  the first such block. With `-s` and no `monofont`, the default
  template adds Latin Modern Mono's bold and italic, which Latin
  Modern Typewriter lacks.

The markdown, plain and JSON writers ignore the style.

## mm

`-t mm`, or `-o book.mm`, writes the memorandum macros, for poroff or
groff (1.23 or later); pandoc has no mm writer. poroff makes the PDF
unless `--pdf-engine=groff` is given:

    podoc -t mm --toc -N -o book.pdf book.md
    podoc -t mm --toc -N --pdf-engine=groff -o book.pdf book.md

Text written with `-s` is for the same engine as the PDF would be. To
set it yourself:

    podoc -t mm -s -o book.mm book.md
    potbl book.mm | potroff -mg -mpdf -mm | podpdf > book.pdf

    podoc -t mm -s --pdf-engine=groff -o book.mm book.md
    groff -t -k -mm -Tpdf book.mm > book.pdf

With pictures, add `-mpictures` to `potroff`. With a `papersize`, give
groff the page's length and width, in that order: `-P-p8.5i,5.5i`.

- Figures and tables with captions are numbered. With `--toc` a list
  of the figures and a list of the tables follow the contents, each
  where there are any. `--toc` puts all three after the title, which
  then has a page of its own; `--toc-depth` limits the contents, and
  `-N` numbers the headings.
- The title, authors and date are set as a plain heading. mm's own
  title macros (`.TL`, `.AU`, `.MT`), which make a memorandum, are not
  used.
- Raw blocks and inlines for `mm` are passed through as they are, so
  they may hold any mm macro or troff request (`.SK`, a new page; `.2C`,
  two columns).

The default template has these variables:

| Variable | Gives |
|---|---|
| `title`, `subtitle`, `author`, `date`, `abstract` | the title; `author` may be a list |
| `papersize`, `margin-left`, `margin-right`, `margin-top`, `margin-bottom` | the page: see "The page in mm and ms" |
| `pointsize`, `lineheight` | in points; 10 and 12 by default, and 1.2 times the size given |
| `fontfamily` | groff's font family; poroff has none |
| `adjusting`, `hyphenate` | `.ad`'s argument, `l` for a ragged right; `false` for no hyphenation |
| `code-column`, `code-gap` | see "Code highlighting" |
| `header-includes`, `include-before`, `include-after` | as in pandoc's templates |

To write your own, start from the default, `data/templates/default.mm`
in podoc's source, and keep its macros that begin with `pd`, which the
body uses. `$if(poroff)$` is true when the engine is poroff.

### The page in mm and ms

For mm, and for ms through poroff, these set the page, as metadata or
with `-V`:

    ---
    title: A Small Book
    papersize: statement
    margin-left: .75in
    margin-right: .5in
    margin-top: .6in
    margin-bottom: .75in
    ---

- `papersize` is a name, in any case: `letter` (the default), `legal`,
  `statement` (or `halfletter` or `digest`, 5.5 by 8.5 inches),
  `executive`, `tabloid`, `ledger`, `a0` to `a7`, `b0` to `b7` and `c3`
  to `c6`. An `l` after it (`a4l`) turns it to landscape. Or it is a
  width and a height: `5.5in 8.5in`, `5.5in,8.5in` or `140mm x 216mm`.
- A length is a number and `in` or `i`, `cm` or `c`, `mm`, `pt` or `p`,
  or `pc` or `P` (picas). One podoc cannot read is ignored, with a
  warning.
- The line is as long as the margins leave. The side margins are 1.25
  inches if not given, or less in proportion on a page narrower than 7
  inches (0.81 on statement). ms has the same margins at the top and
  bottom, and keeps pandoc's line of 5.5 inches on letter and legal
  paper if no side margin is given.
- mm has its own space at the top and bottom, 7 and about 5 lines,
  unless `margin-top` or `margin-bottom` is given. The header (`.PH`)
  or the page number is then set in the middle of the margin. The text
  ends above `margin-bottom`, through poroff as through groff; where a
  small margin or large type leaves the page number too little room,
  it ends a little higher.

mm's registers `W`, `L` and `O`, which mm reads as it is loaded, are set
by podoc's template, so `-rW4i` in `--pdf-engine-opt` has no effect. Use
the settings above.

## mom

`-t mom`, or `-o book.mom`, writes groff's mom macros, for groff 1.23
and later; pandoc has no mom writer. `pdfmom` makes the PDF:

    podoc -t mom -s --toc -o book.mom book.md
    pdfmom -t -KUTF-8 book.mom > book.pdf
    podoc -t mom --toc -o book.pdf book.md

Run `pdfmom` in the output's directory, as converted images' paths
are relative to it (see "Images in ms").

- Notes are footnotes, or endnotes after the body with
  `--reference-location=document`.
- `--toc` puts the contents at the start; `--toc-depth` limits them,
  and `-N` numbers the headings, leaving out those with the class
  `unnumbered`.
- Raw blocks and inlines for `mom` are passed through as they are, so
  they may hold any mom macro or groff request or escape (`.NEWPAGE`,
  say); other raw formats are dropped.
- mom shows only PDF images. EPS and PostScript are converted to PDF
  with Ghostscript, and for PDF output other images are too, as for
  ms. An image's size is its `width` and `height` (a percentage width
  is of the line length), or else its PDF's page size from `pdfinfo`,
  scaled down to the line length when wider; an image with neither is
  left out, with a warning. A figure's caption goes below it.

The default template uses mom's own defaults (TYPESET, letter paper),
with these variables:

| Variable | Gives |
|---|---|
| `title`, `subtitle`, `author`, `date` | `TITLE`, `SUBTITLE`, `AUTHOR` (one or more), `MISC`; mom shows the date only on covers |
| `abstract` | a block quote after the title |
| `toc-title` | the contents' heading |
| `papersize` | `PAPER`: `letter`, `a4`, `statement`, ... |
| `margin-left`, `margin-right`, `margin-top`, `margin-bottom` | the margins (`1i`, `2c`, ...) |
| `fontfamily`, `pointsize`, `lineheight` | `FAMILY`, `PT_SIZE`, `LS` |
| `columns`, `column-gutter` | `COLUMNS`, the gutter 1.5P by default |
| `code-indent` | `QUOTE_INDENT`, code blocks' indent: 0 (the left margin) by default; a length (`2m`, `1P`) or a whole number of paragraph indents |
| `printstyle` | `TYPESET` (the default) or `TYPEWRITE` |
| `doctype` | `DOCTYPE`: `DEFAULT`, `CHAPTER`, `NAMED "..."`, `LETTER` |
| `linkcolor` | `PDF_LINK_COLOR`: a colour name, `#rrggbb` or three numbers |
| `covers` | a cover page with the title, subtitle, authors and date |
| `header-includes`, `include-before`, `include-after` | as in pandoc's templates |

To write your own, start from the default, `data/templates/default.mom`
in podoc's source, and pass it with `--template`. The setup macros
must stay in mom's order:
the reference macros (`TITLE` ...), `DOCTYPE`, `PAPER` before
`PRINTSTYLE`, then the margins, fonts and `COLUMNS`, then `START`. The
body is `$body$`; with `--toc`, keep `AUTO_RELOCATE_TOC` before
`START` (with `TOP` when there are no covers) and `.TOC` at the end.
The template defines the colour `strikecolor`, which strikeout uses.

`statement.mom`, installed in `$(DOCDIR)/examples`, is an example: a
statement-sized (5.5 by 8.5 inch) document with narrow margins,
Palatino, no running headers, unindented paragraphs and the contents
first. It marks Symbola as a special font, for symbols the text fonts
lack; tell groff where Symbola is with `--pdf-engine-opt`:

    podoc -t mom --template=statement.mom --toc \
      --pdf-engine-opt=-F/usr/local/share/groff/site-font -o book.pdf book.rst

## ConTeXt

- With `--top-level-division=section`, `chapter` or `part`, a level-1
  heading is that division (`\startchapter`, ...) and the levels below
  follow it, as in pandoc. By default each heading is a
  `\startsectionlevel`, numbered by its depth alone.
- A figure is a float (`\startplacefigure`), which the default
  template puts `here`: where it is written, or if it does not fit, at
  the next place it does, the text after it filling the page. The
  setting `context-figure-location`, a variable or metadata (a
  variable first), puts every figure elsewhere:

  | Value | A figure goes |
  |---|---|
  | `top`, `bottom` | at the top or the bottom of a page |
  | `page` | on a page of its own |
  | `here` | as by default |
  | `force` | exactly where it is written |

  Figures stay unnumbered, whatever the template says, in references too
  (see "Cross-references"). Another value
  is warned about, and leaves the places to the template.

## Lout

`-t lout`, or `-o book.lout`, writes Lout, for Lout 3.40 and
[polout](https://github.com/tkurtbond/polout), the Oberon port of
Lout; pandoc has no Lout writer. polout makes the PDF:

    podoc -t lout -s --toc -o book.lout book.md
    polout -8 -PDF -o book.pdf book.lout   # two or three times
    podoc -t lout --toc -o book.pdf book.md

Run polout with `-8`, since podoc writes UTF-8; C Lout reads its input
as Latin-1, and `--pdf-engine=lout` is refused for that reason. Run it
in the output's directory, as converted images' paths are relative to
it.

- `documentclass` (a variable or metadata) chooses Lout's format: a
  doc (the default), a `report` or a `book`. A book's level-1
  headings are chapters, holding four levels of sections; the
  classes `preface`, `introduction` and `appendix` on one make it
  Lout's `@Preface`, `@Introduction` or `@Appendix`. In a doc or a
  report, sections hold three levels. Deeper headings are display
  headings: bold italic, bold, italic, then small caps.
- `--top-level-division=part` makes a book's level-1 headings parts:
  each part's title and text go on the chapter that follows. The
  default, `chapter` for a book and `section` otherwise, is the only
  other choice a format takes; another is warned about.
- The text before the first heading is a book's introduction (or
  with `lout-leading: preface` its preface), and a report's abstract.
- Headings are numbered only with `-N`, and `--toc` puts the contents
  where Lout's format puts them.
- Links are `@CrossLink`, or `@ExternalLink` to a URL. Lout does not break
  a line inside one, so each word of a link is a link of its own, and a
  long link wraps. Code, an image, or raw Lout that opens a brace in one
  place and closes it in another, is not divided.
- `-F podoc-xref` makes references with numbers, titles and pages (see
  "Cross-references").
- Notes are footnotes. Raw blocks and inlines for `lout` are passed
  through as they are; other raw formats are dropped.
- Tables are `@Tbl`, at most 26 columns (those after the 26th are left
  out, with a warning), each as wide as its contents.
- Images are `@IncludeGraphic`, at their natural size or an absolute
  `width`. polout shows PNG, JPEG and EPS; other local images are
  converted to PNG (SVG through `rsvg-convert` and `pdftocairo`, PDF
  through `pdftocairo`, at 192 dpi;
  others through ImageMagick), in `out-media/` beside `out.lout`, in
  `DIR` with `--extract-media=DIR`, or for PDF in the temporary
  directory. Writing Lout text, podoc warns of a local image it does
  not find from the current directory, and leaves its path as it is;
  one beside the output file, which polout run there finds, is warned
  of only if it needed converting.
- A figure of one image is centred, with its caption below it; with
  `lout-figure-location` set to one of `@Figure`'s locations
  (`PageTop`, `Display`, ...), it is a numbered, floating `@Figure`.
- A code block of the class `eq` holds Lout's `@Eq` notation, set as
  a centred equation, with or without `-F polout-eq`. TeX math is
  written as its TeX.
- Code is highlighted as "Code highlighting" says, or with
  `lout-code: packages` by Lout's own program packages.
- `mainfont` and `monofont` name font files (`.otf` or `.ttf`), not
  font names: see below.

The default template, `data/templates/default.lout` in podoc's
source, takes these variables:

| Variable | Gives |
|---|---|
| `title`, `subtitle`, `author`, `date` | the title; a report's `@DateLine`, a book's `@Edition` |
| `abstract` | a doc's or a report's abstract |
| `institute` | a report's `@Institution` |
| `edition`, `publisher` | a book's `@Edition` and `@Publisher` |
| `documentclass` | `doc`, `report` or `book` |
| `lang` | `@InitialLanguage`, from a BCP 47 tag (`en-GB`, `de`) |
| `papersize` | `@PageType`: `Letter`, `A4`, ... in any case |
| `fontsize` | the font size (`11pt`) |
| `mainfont`, `monofont` | the text's and code's fonts, as files |
| `mainfontoptions`, `monofontoptions` | their faces: `BoldFont=`, `ItalicFont=`, `BoldItalicFont=` |
| `toc`, `numbersections` | as `--toc` and `-N` |
| `lout-coversheet` | a report's cover sheet |
| `header-includes`, `include-before`, `include-after` | as in pandoc's templates |

podoc's settings for Lout, as variables or metadata (a variable
first):

| Setting | Gives |
|---|---|
| `lout-code` | `packages`: code in Lout's program packages, which polout runs only without `-S` |
| `lout-figure-location` | figures as `@Figure`s at this location |
| `lout-leading` | `preface`: a book's leading text is its preface |
| `lout-runs` | the most polout runs for PDF, 1 to 99 (4 by default) |

### Fonts

`mainfont` and `monofont` name OpenType or TrueType font files. podoc
looks for each in the current directory, the input's directory and
the usual font directories (`~/.fonts`, `~/.local/share/fonts`,
`/usr/share/fonts`, `/usr/local/share/fonts`, ...), reads its
PostScript name, and writes Lout's font definitions for it to
`book-fonts.ld` beside `book.lout`, which the template reads. Its
bold, italic and bold italic faces come from `mainfontoptions` or
`monofontoptions`, or else from the file's name (`Font-Regular.ttf`
giving `Font-Bold.ttf`, `Font-Italic.ttf` or `Font-Oblique.ttf`, and
`Font-BoldItalic.ttf`); a face not found is the regular one, with a
warning. A font not found is warned about, and Lout's Times or Courier
kept.

    podoc -t lout -V mainfont=NotoSerif-Regular.ttf \
      -V monofont=DejaVuSansMono.ttf -o book.pdf book.md

### PDF through polout

For PDF, podoc runs `polout -8 -a -PDF -S -I DIR` in its temporary
directory, with `DIR` the input's directory, for `@Include` and
`@IncludeGraphic` paths relative to it. `-S`, polout's safe mode,
which lets no filter run, is left out with `lout-code: packages`.
Lout resolves cross references and the contents over several runs:
podoc runs polout again while its messages change, at most four
times, or `lout-runs` times.

polout's messages after the last run name the source as `input.lout`,
the file in the temporary directory. Those that mean text was lost
(a word or paragraph deleted, a character with no glyph replaced by a
space, an EPS file ignored, a page overflowing) are passed on as
warnings; the others, such as unresolved cross references, only with
`--verbose`. To see a message's place in the source, write it with
`-t lout -s -o book.lout` and run polout on that.

## PDF output

podoc writes the ms, mom, Lout or ConTeXt source into a temporary directory under
`TMPDIR` (or `/tmp`) and runs the engine there, with pandoc's
arguments.

- `-V papersize=a4` (or `letter`, and so on) sets the paper size for
  ms; add an `l` (`a4l`) for landscape. For mom the template sets it,
  and for poroff too (see "PDF through poroff").
- For mom, podoc runs `pdfmom -t -k -KUTF-8` on the source's path.
- For Lout, podoc runs polout as "PDF through polout" says.
- `--pdf-engine-opt` passes an option to the engine.
- An image that cannot be found is replaced by its description, with a
  warning. Images are copied into the temporary directory. For
  ConTeXt, SVG images are converted to PDF with `rsvg-convert`; for
  ms, every image groff cannot show is converted to PDF (see "Images
  in ms"); for Lout, every image polout cannot show is converted to
  PNG.
- When the engine fails, podoc shows its output, or for ConTeXt the
  first `tex error` line of its log, and ends with status 43.

### PDF through poroff

[poroff](https://github.com/tkurtbond/poroff) is the Heirloom
Documentation Tools in Oberon-2: its `troff` is not groff's, and its
ms is the classic one. With `--pdf-engine=poroff`, or `-t ms` and no
`--pdf-engine`, podoc writes ms
for it and runs, in the temporary directory, `tbl`, `pic` if the
source has a `.PS` picture, `eqn`, `troff -mg -mpdf -ms` (with
`-mpictures` if there are images, and the options of
`--pdf-engine-opt`) and `dpdf`, each on the one before's output.
`dpdf` writes the PDF itself, with the URW fonts embedded; it finds
them in `URWFONTDIRS`, runs `gs` from the `PATH` for PostScript
pictures and `rsvg-convert` (`RSVG_CONVERT`) for SVG, and honours
`SOURCE_DATE_EPOCH` (see its manual page, `dpdf(1)`). With `-V
poroff-pdf=ps2pdf` (or `poroff-pdf: ps2pdf` in the metadata), podoc
runs `dpost` and `ps2pdf` in place of `dpdf`, as before poroff had
`dpdf`; `poroff-pdf: dpdf` is the default, and another value is
warned about. The environment variables `TBL`, `PIC`, `EQN`,
`TROFF`, `DPDF`, `DPOST` and `PS2PDF` name the commands, with any options, split at
spaces (`TROFF="/opt/poroff/bin/potroff -rS1"`). By default each of
poroff's is looked for on the `PATH` with `po` before its name,
`potroff`, as poroff installs it, and then by its bare name, `troff`,
which may be groff's or heirloom's if poroff's is not there. podoc checks for each before it
starts, and stops with status 47 if one is missing. A command's
messages are passed on; one that fails ends podoc with status 43.

- The template is `default.poroff.ms`, podoc's own (`--template`
  names another; `--pdf-engine=groff` uses `default.ms`). It is
  `default.ms` without what heirloom's troff lacks: no `.fam`
  (`fontfamily` is not used) and no colours but the links'. `pointsize` and `lineheight` are points,
  as heirloom's ms takes them (`11`, or `11p`).
- `papersize` and the four margins set the page and the line length:
  see "The page in mm and ms".
- Options for dpdf, dpost or ps2pdf go in `DPDF`, `DPOST` or
  `PS2PDF` (`DPDF="dpdf -d"`); `--pdf-engine-opt` goes to troff.
- Headings are PDF bookmarks, links are links, and the title and
  authors are in the PDF's information, through poroff's `-mpdf`. A link to a span or another place that
  is not a heading, a `Div` or an equation is left out, with dpdf's
  warning.
- With `--toc`, or `toc: true` in the metadata or `-V toc` (which for
  the other ms engines give an empty contents page), the title has a page of its own, then the table of
  contents, its entries links, its pages numbered in roman, then the
  text, from page 1. With no title the contents come first. Through
  `ps2pdf`, which can't move pages, the contents come last.
- Struck-out text is grey, as with groff, through dpost's colours.
- Images are written as `-mpictures`' `.BP`, at the image's width
  and height, or else its own size, no wider than the line. Through
  `dpdf`, PDF, EPS, PostScript, PNG, JPEG and SVG images are given
  to it as they are, and any other is converted to PDF as "Images in
  ms" says. A PNG's or JPEG's own size is its pixels at the
  resolution it records, or at 96 per inch if it records none; an
  SVG's is its `width` and `height` (a number with no unit is px, 96
  to the inch), or its `viewBox`; a PDF's is its first page's. An
  image at a URL is replaced by its description, as `dpdf` does not
  fetch it. Through `ps2pdf`, images are converted to EPS (a PDF with
  `pdftops -eps`, its first page; any other image to PDF first) and
  sized by their bounding boxes. With `-t ms -o out.ms`, the converted files go in `out-media/` as the PDFs do for
  groff.
- Code set in bold italic uses `CX`, heirloom's Courier Bold
  Oblique, which the template mounts as groff's `CBI`.

## Images

`--extract-media=DIR` copies each local image into `DIR`, as pandoc
does, and points the image at the copy: `img/map.png` is copied to
`DIR/img/map.png`. An image whose path is absolute or holds `..` or
`%` is named by the SHA-1 of its contents instead, with the extension
of its media type. An image that cannot be read is replaced by its
description, with a warning. URLs and `data:` URIs are left as they
are.

### Images in ms

groff's ms shows only PDF images (`.PDFPIC`), and pandoc writes a
comment in place of any other image, which is then missing from the
PDF. podoc converts such images, local files with the extension of
an image type (`.svg`, `.png`, `.jpg`, `.gif`, ...), to PDF and writes
`.PDFPIC` for them:

- SVG with `rsvg-convert`; other images with the first of `img2pdf`
  and ImageMagick that is found and succeeds. An image with no
  resolution of its own is taken as 96 dpi, pandoc's default.
- The PDF is named for the image, `map.png` giving `map.pdf`, with a
  number added when two would clash (`map-2.pdf`).
- For PDF output, the PDFs go in the temporary directory.
- With `--extract-media=DIR`, they go in `DIR` beside the copies.
- With `-o out.ms`, they go in `out-media/` beside `out.ms`, and the
  paths written are relative to the output's directory: run groff
  there (`cd` to it first), since groff looks for `.PDFPIC` files from
  the directory it runs in. A `.pdf` image keeps the path written in
  the document, relative to podoc's directory, as pandoc writes it.
- Written to standard output, the images are not converted, and podoc
  warns.
- When no converter is found or a conversion fails, podoc warns and
  writes pandoc's comment.
- A width given as a percentage (`{width=50%}`) is written as `0p`,
  as pandoc writes it for a `.pdf` image, and groff then skips the
  image.

EPS and PostScript images (`.eps` and `.ps`, in lower case, as pandoc
matches them) are written as `.PSPIC`, which `groff -Tps` and
`pdfroff` show and `groff -Tpdf` ignores. So for PDF made with
`--pdf-engine=groff`, podoc converts them to PDF
with Ghostscript (`gs`), cropped to their bounding box, and writes
`.PDFPIC`. Without `gs`, or if the conversion fails, podoc warns and
the image is left out, as before. `-t ms` output and `pdfroff` keep
`.PSPIC`.

## Exit statuses

podoc ends with pandoc's exit status for each error:

| Status | Error |
|---|---|
| 1 | a file that cannot be read or written |
| 2 | an unknown option or a missing argument (pandoc: 6) |
| 4 | PDF output podoc cannot make, or PDF to a terminal |
| 5 | a template error |
| 6 | a bad option value, or a `PODOC_HEAP_LIMIT` that is not a positive number |
| 21, 22, 23 | an unknown input format, output format, or extension |
| 43 | a PDF engine that fails |
| 47 | a PDF engine that is not there |
| 64 | a parse error (YAML, reStructuredText), or `--unknown=error` |
| 83 | a filter error |
| 97, 98, 99 | a data file, metadata file, or resource not found |
| 11 | the heap is full (see "Memory") |

## Differences from pandoc

[differences.md](differences.md) lists each known difference.
