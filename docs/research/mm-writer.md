# podoc and mm: what a `-t mm` writer would take, for poroff and groff

Research done 2026-12-22. The question is what podoc needs in order to
write the memorandum macros (`-mm`) as an output format, and to make
PDF from them through poroff (heirloom's troff in Oberon-2) and through
groff.

Sources:

- heirloom's mm as poroff ships it, `data/tmac/mmt` and `mmn` (UNIX
  Memorandum Macros 16.29, CDDL), read in part, at poroff a7b44f8; and
  the reference build of heirloom's troff.
- groff 1.23.0, 1.24.2 and 1.25.0: `m.tmac`, `groff_mm(7)` (1.25.0's).
- podoc at c4ca80b: `PdMs`, `PdMom`, `PdRoff`, `PdOptions`, `PdPdf`.
- pandoc 3.14's list of output formats.

"Tested" below means set through poroff (`potroff -mg -mpdf -mm |
podpdf`) and groff 1.25.0 (`groff -k -mm -Tpdf`), and the PDF's text
read back. Sections 3 to 5 list what was tested. The experiments ran in
a scratch directory, since removed.

## 1. Summary

- **It is practical, and one writer can serve both.** The two packages
  share a common core (`.H`, `.HU`, `.P`, `.BL`, `.AL`, `.VL`, `.LB`,
  `.LI`, `.LE`, `.FS`, `.TB`, `.FG`, `.TC`), and a sample document
  using it came out nearly the same from each. The engine matters only
  where it already does for ms: strikeout, images, and the PDF macros.
- **pandoc has no mm writer,** so, as with mom, there is nothing to
  compare with. Tests can check podoc's own expected output, that both
  troffs take it without messages, and that the text is in the PDF.
- **heirloom's mm is strict where groff's is lenient.** Its displays
  don't nest, a footnote can't be inside one, lists stop at six deep,
  and each of these ends troff with an error, giving no usable PDF. The
  writer has to avoid them (section 4).
- **The title is best set by hand.** mm's own title macros make a
  memorandum, with "subject:", "from:" and the like, and heirloom's
  `.MT` prints parts of itself under `-mg`, which podoc's output needs.
- **Bookmarks, links and the contents after the title page work in
  both,** with the `.pdfhref` and `.pdfswitchtopage` podoc already uses.
- **The work** is a writer about the size of `PdMs` (932 lines) or
  `PdMom` (743), sharing `PdRoff`, with a template and small changes to
  the options, PDF and filter modules. poroff needs at most a one-line
  fix.
- **What it would give over ms:** numbered lists that number
  themselves, captions numbered by the macros with lists of figures and
  tables, and a contents table made by the macros. It gives nothing
  ms can't show, and has fewer PDF features than mom.

## 2. The two packages

| | heirloom's mm (poroff) | groff's mm |
|---|---|---|
| Heading levels | 7 | 14 |
| List depth | 6, then an error | more (8 tested) |
| Displays inside displays | an error | allowed (`DS`) |
| Footnotes inside displays | an error | allowed |
| Displays longer than a page | split | begun on a new page |
| `.TC` | then no `.H`, `.DS`, `.FS` and others: they are removed | ends the document in practice |
| Macros of its own | | `COVER`, `MC`, `APP`, `PIC`, `BVL`, `INITR` and others |

An error is heirloom's `.)D`: a message set in the document, troff
stopping with status 1.

pandoc's markdown has six heading levels, so seven is enough.
podoc's writer should use only names both have. groff's `COVER` and
`BVL`, for instance, have no counterpart in heirloom's.

`.mm` is also FreeMind's extension, so inferring `mm` from `-o x.mm`
is a choice (section 8). podoc now warns about `.mm` and writes HTML,
and refuses `-t mm` with status 22.

## 3. The mapping

All of this was tested in both, except where it says otherwise.

| podoc's document | mm |
|---|---|
| Heading, numbered (`-N`) | `.H n "text"` |
| Heading, not numbered | `.nr Hu n`, then `.HU "text"` |
| Paragraph | `.P` |
| Bullet list; tight | `.BL`; `.BL "" 1` |
| Numbered list from 1 | `.AL`, `.AL a`, `.AL i` and so on, or `.LB` for `(1)` and `1)` |
| Numbered list from another number | `.VL`, each item `.LI "3."` with its own mark: neither package can start elsewhere without setting its registers |
| Definition list | `.VL 10`, `.LI "Term"` |
| Footnote | `\*F` in the text, then `.FS` ... `.FE` |
| Block quote, code block | macros of podoc's own, not displays (section 4) |
| Table | tbl, `.TS H` and `.TH` for a repeated heading row |
| Table's caption, figure's caption | `.TB "text"`, `.FG "text"`, or plain centred text (section 8) |
| Emphasis, strong, code | `\f[I]`, `\f[B]`, `\f[CR]`, as in ms |
| Superscript, subscript | escapes or strings defined in the template: mm has no `\*{` |
| Strikeout | as in ms, by engine (not tested here) |
| Horizontal rule | `\l'\n(.lu'` (tested in poroff only) |
| Image | `.BP` for poroff, `.PDFPIC` for groff, as in ms |
| Table of contents | `.TC` |
| Two columns | `.2C` (that both take it; the layout was not checked) |

Details:

- **Heading registers.** By default headings below level 2 run into the
  text, and the contents list only the first two levels. The template
  sets `.nr Hb 7`, `.nr Hs 7` and `.nr Cl` from `--toc-depth`, and the
  fonts with `.ds HF`.
- **Quotes in arguments.** `""` for a quote is lost in heirloom's `.HU`,
  which passes its text on to `.H`. `\(dq`, which podoc already writes,
  works.
- **Bold, italic and code in a heading** work, and so do accents,
  written directly or as `\[u00E9]`.
- **A paragraph in a list item** is a plain `.P`: it keeps the item's
  indent. A paragraph after a list inside a quote needs its own `.P`
  for the space.
- **A definition's term wider than the indent** runs into its text, and
  groff warns. The indent should come from the longest term, or the
  definition start on a new line.
- **Equations.** podoc writes TeX math as text for roff, so no eqn is
  needed. By hand, eqn worked in both, but a labelled `.EQ` inside a
  `.DS CB` came out garbled in poroff, as in the reference, with or without
  `-mg`: it is heirloom's fault.

## 4. Avoiding displays

`.DS` and `.DE` are mm's way to set code and quotations, but in
heirloom's:

- a quote in a quote, or code in a quote, is `DS:missing DE`;
- a footnote in a quote is `FS:missing DE`;
- code in groff's display is kept whole, so a long listing leaves the
  page before it partly blank.

Markdown has all three. Instead the writer can use macros of its own
that indent and restore, for example:

    .de pdQS
    .br
    .SP .5
    .in +5n
    .ll -5n
    ..

with matching ones for the end and for code (`.nf`, the code font). A
quote in a quote, a list in a quote, code in a list item and a footnote
in a quote all worked in both, from the same file. The definitions
have to be in a document's template; a fragment (without `-s`) would
need the requests written out instead.

Lists deeper than six need the same treatment: beyond the sixth, indent
with `.in` and write the mark as text. A seventh level made so set
correctly in poroff.

## 5. Title, contents and PDF

**Title.** `.TL`, `.AU`, `.AS` and `.MT` were tried with four types of
memorandum:

- Types 0 and 1 and the empty type print "subject:", "date:" and
  "from:". Type 1 also prints a caption: "TECHNICAL MEMORANDUM" in
  groff, "MEMORANDUM FOR FILE" in heirloom's.
- Type 4, "released paper", is the closest to a plain title, but
  heirloom's adds "Company Name".
- Under `-mg`, heirloom's `.MT` 0 and 1 also print lines of their own
  source, such as `.ds >8 ++++++++`, in the reference as in poroff.
  Without `-mg` they don't, but podoc's escapes and `-mpdf` need it.

A title set with ordinary requests (`.ce`, `.S +4`, `.B`) is the same in
both. A memorandum could be offered later as a template variable, for
groff at first.

**Page numbers.** `.PH ""` and `.PF "''\\\\nP''"` move mm's `- 1 -` from
the top of the page to the foot, as podoc's ms has it.

**Contents.** `.TC` makes the contents from the headings, with page
numbers, and numbers its own pages in roman. With `.pdfpagename` on the
title page and `.pdfswitchtopage after title` before `.TC`, both put the
contents after the title page. `.TC` also adds lists of the figures and
tables captioned with `.FG` and `.TB`; the registers `Lf` and `Lt`, set
to 0, turn those off.

**A fault in heirloom's `.TC`.** Each entry of the first levels is set
with a visible `\f3` before its row of dots and `\fP` after it. The
reference does the same, with or without `-mg`. The cause is one line of
`mmt` (788 in poroff's copy) with a backslash too many; with it removed
in a copy, the entry came out right. poroff could fix its copy as a
listed difference.

**Bookmarks and links.** `.pdfhref O`, `M`, `L` and `W` after a `.H` or
in a paragraph work in both. In poroff a link written inside the
heading's text (`\T`) carries into the contents, so its entries can be
clicked. No way was found to do that in groff's, whose contents would
be plain text; the bookmarks still work.

**groff's versions.** Two of the test documents gave the same text, with
no messages, under 1.23.0, 1.24.2 and 1.25.0.

## 6. What changes in podoc

| Where | What |
|---|---|
| `PdMm` (new) | the writer, on `PdRoff` (escapes, fonts, code, tables) and `PdLayout`, as `PdMs` is |
| `data/templates/default.mm` (new) | the registers, podoc's macros, title, contents and PDF settings; one file with `$if$` for the engine, since most of it is common |
| `PdOptions` | `mm` as an output format; `mm` paired with `poroff` and `groff`, poroff the default as for ms (decision 137) |
| `PdPdf` | `-mm` for `-ms` in troff's and groff's arguments, by the writer |
| `podoc.Mod` | the writer and template chosen; image conversion as for ms |
| `PdFilters`, `PdPic`, `PdMermaid`, `PdEq` | `mm` where they name `ms`; the box and keep filters need mm forms, without displays for poroff |
| Raw blocks | `{=mm}`; whether `{=ms}` raw is taken too is a choice, but its macros mostly don't exist in mm |
| Tests | cases with expected `.mm`; both troffs over every case, failing on any message or missing word, as `tools/runporoff` does for ms |

Some of `PdMs` could be shared rather than copied: `PdfText`, the
`.pdfhref` lines, `.BP`'s size, and landscape paper are the same in
both, and would go in `PdRoff`.

`--pdf-engine=poroff` with no `-t` should go on meaning ms.

In poroff: the `.TC` line above, and nothing else found.

## 7. Risks

- **An error in heirloom's mm loses the document.** Anything the writer
  gets wrong about nesting costs the whole PDF, not one block. The
  tests need every nesting markdown allows: quotes, lists, code,
  tables and footnotes inside each other.
- **mm keeps state in many registers,** some with one-letter names
  (`P`, `N`, `C`), which raw blocks or a user's template can upset.
- **No oracle.** Every choice of appearance is podoc's.
- **Two engines to keep equal.** A fix for one can change the other, so
  each case has to be set by both.
- **Not tested:** tables inside quotes and lists, footnotes inside
  tables, table cells with several blocks, wide tables, `pdfroff`, and
  nroff.

## 8. Questions for the user

Answered 2026-12-22: #1a #2a #3a #4a #5b (PLAN.md, decision 139). The
writer is Phase 38, which also records what was found by building it,
the points this document left untested among them.

1. The title.
   - #1a: A plain title set by hand, the same in both engines.
   - #1b: As #1a, with a variable for a real memorandum (`-V mt=1`),
     groff only until poroff's `.MT` works under `-mg`.
2. Captions.
   - #2a: `.FG` and `.TB`, numbered by mm, with lists of figures and
     tables after the contents.
   - #2b: Plain centred text, unnumbered, as podoc's ms has them.
3. heirloom's stray `\f3` in the contents.
   - #3a: Fix the line in poroff's `mmt`, listed as a difference.
   - #3b: Leave it, and have podoc's template redefine the macro.
4. `-o x.mm` with no `-t`.
   - #4a: Take it as mm.
   - #4b: Keep the warning, so `-t mm` is needed.
5. When.
   - #5a: After the two releases.
   - #5b: Before them.

Preferred: #1a #2b #3a #4a #5a
