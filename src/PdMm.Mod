MODULE PdMm;
(* PdMm: the mm writer (decision 139). pandoc has none; this one
   writes the memorandum macros, -mm, for poroff's troff (heirloom's
   mm) and for groff's, with what it shares with the ms writer in
   PdRoff.

   It keeps to the macros both have (.H, .P, .BL, .AL, .LI, .FS, .TB,
   .FG and so on). heirloom's mm stops troff at an error, and three
   things are errors there that a document may well hold: a display in
   a display, a footnote in one, and a list deeper than six. So quotes
   and code are not mm's displays (.DS) but macros of the template's
   own, whose names begin with pd, and so are lists beyond the sixth
   level and what general.lua's box and keep classes ask for.

   Headings and captions are arguments, on one line: a link in one is
   its text, a line break a space, and a heading's notes are marked
   after it, in .H's second argument, so the contents do not show
   them. *)

IMPORT Ropes, A := PdAst, L := PdLayout, T := PdTemplate,
  C := PdTemplateContext, Sh := PdShared, Ro := PdRoff, PdIO, PdCode, PdCodeAlign;

CONST
  MaxLists = 6; (* the deepest list heirloom's mm has *)
  MaxTerm = 160; (* the widest term set beside its definition, in tenths of an en *)

TYPE
  Rope = Ropes.Rope;

VAR
  (* options *)
  numberSections, preserve, wantToc: BOOLEAN;
  tocDepth: INTEGER;
  width: LONGINT; (* the width lines are wrapped at, 0 for none *)
  hasEngine: BOOLEAN; (* the variable pdf-engine is set *)
  poroff: BOOLEAN; (* the engine is poroff, not groff *)

  (* the writer's state *)
  start: BOOLEAN; (* the next paragraph begins an item, a note or a
    cell, whose macro has made its space: it has no .P *)
  smallCaps, inHeader: BOOLEAN;
  inArg: BOOLEAN; (* writing a macro's argument: nothing may begin a line *)
  lists: INTEGER; (* how many of mm's lists what is being written is in *)
  cells: INTEGER; (* how many tables' cells it is in *)
  keeps: INTEGER; (* how many of general.lua's boxes and keeps it is in *)
  inNote: BOOLEAN;
  fonts: Ro.Fonts;
  notes: A.BlockList; (* the notes waiting to be written, newest first *)

(* Ropes *)

PROCEDURE R(s: ARRAY OF CHAR): Rope;
BEGIN
  RETURN Ropes.FromString(s)
END R;

PROCEDURE Cat(a, b: Rope): Rope;
BEGIN
  RETURN Ropes.Cat(a, b)
END Cat;

PROCEDURE CatC(a: Rope; ch: CHAR): Rope;
BEGIN
  RETURN Ropes.Cat(a, Ropes.FromChar(ch))
END CatC;

PROCEDURE Len(r: Rope): LONGINT;
BEGIN
  RETURN Ropes.Length(r)
END Len;

PROCEDURE Eq(r: Rope; s: ARRAY OF CHAR): BOOLEAN;
BEGIN
  RETURN Ropes.EqualString(r, s)
END Eq;

PROCEDURE StartsWithChar(r: Rope; ch: CHAR): BOOLEAN;
BEGIN
  RETURN (Len(r) > 0) & (Ropes.Fetch(r, 0) = ch)
END StartsWithChar;

(* Docs *)

PROCEDURE Lit(s: ARRAY OF CHAR): L.Doc;
BEGIN
  RETURN L.Text(s)
END Lit;

PROCEDURE Above(a, b: L.Doc): L.Doc;
BEGIN
  RETURN L.Above(a, b)
END Above;

PROCEDURE Above3(a, b, c: L.Doc): L.Doc;
BEGIN
  RETURN L.Above(L.Above(a, b), c)
END Above3;

(* doubleQuotes d *)
PROCEDURE DQ(d: L.Doc): L.Doc;
BEGIN
  RETURN L.Cat3(L.Char(22X), d, L.Char(22X))
END DQ;

(* s, a title or an author, for the PDF's information *)
PROCEDURE MetaText(s: Rope): Rope;
BEGIN
  IF poroff THEN RETURN Ro.PdfText(s, 4) END;
  RETURN Ro.EscapeStr(s)
END MetaText;

(* Inlines *)

PROCEDURE^ Inlines(i: A.Inline): L.Doc;
PROCEDURE^ InlinesP(i: A.Inline): L.Doc;
PROCEDURE^ Blocks(b: A.Block): L.Doc;
PROCEDURE^ Block(b: A.Block): L.Doc;

(* The inlines i with the font feature c turned on, or off. A heading's
   text is set again in the contents, in roman, so there the font goes
   back to the one before, \fP: that needs one change at a time, so
   strong text, which is in bold already, and any inside italic have
   none. *)
PROCEDURE WithFont(c: CHAR; i: A.Inline): L.Doc;
  VAR begin, end, d: L.Doc;
BEGIN
  IF inHeader & ((c = "B") OR fonts.i) THEN RETURN Inlines(i) END;
  Ro.Toggle(fonts, c); begin := Ro.FontChange(fonts, inHeader);
  d := Inlines(i);
  Ro.Toggle(fonts, c);
  IF inHeader THEN end := Lit("\fP") ELSE end := Ro.FontChange(fonts, FALSE) END;
  RETURN L.Cat3(begin, d, end)
END WithFont;

(* The blocks b as an item's, a note's or a cell's: the first
   paragraph with no .P *)
PROCEDURE Contents(b: A.Block): L.Doc;
  VAR d: L.Doc;
BEGIN
  start := TRUE; d := Blocks(b); start := FALSE;
  RETURN d
END Contents;

(* The notes waiting, each between .FS and .FE, or fallback if there
   are none. .FS numbers its note by the last mark set, so if there are
   several, set one after another, .pdFN moves mm's count of the marks
   back to the first and then on again. In a box, a keep or a table
   they wait for its end: mm, setting a note while text is diverted,
   takes the place in the diversion for the place on the page, and
   may put the notes above the text already there. *)
PROCEDURE HandleNotes(fallback: L.Doc): L.Doc;
  VAR l, r, n: A.BlockList; d, x: L.Doc; count: LONGINT; saved, startSaved: BOOLEAN;
BEGIN
  IF (notes = NIL) OR inArg OR (cells > 0) OR (keeps > 0) THEN RETURN fallback END;
  (* oldest first *)
  r := NIL; count := 0;
  WHILE notes # NIL DO n := notes; notes := n.next; n.next := r; r := n; INC(count) END;
  saved := inHeader; inHeader := FALSE; startSaved := start; inNote := TRUE;
  d := NIL;
  IF count > 1 THEN d := L.Literal(Cat(R(".pdFN -"), Ropes.FromInt(count - 1))) END;
  l := r;
  WHILE l # NIL DO
    x := Contents(l.blocks);
    d := Above(d, Above3(Lit(".FS"), x, Lit(".FE")));
    l := l.next;
    IF l # NIL THEN d := Above(d, Lit(".pdFN +1")) END
  END;
  inHeader := saved; start := startSaved; inNote := FALSE;
  RETURN L.Cat3(L.Cr(), d, L.Cr())
END HandleNotes;

(* The inlines i, then the notes in them *)
PROCEDURE InlinesP(i: A.Inline): L.Doc;
  VAR x: L.Doc;
BEGIN
  x := Inlines(i);
  RETURN L.Cat(x, HandleNotes(NIL))
END InlinesP;

(* The inlines i as a macro's argument; the notes in them wait *)
PROCEDURE Arg(i: A.Inline): L.Doc;
  VAR d: L.Doc; saved: BOOLEAN;
BEGIN
  saved := inArg; inArg := TRUE; d := Inlines(i); inArg := saved;
  RETURN L.NoWrap(d)
END Arg;

PROCEDURE StrDoc(s: Rope): L.Doc;
  VAR shim: L.Doc;
BEGIN
  shim := NIL;
  IF StartsWithChar(s, ".") THEN shim := L.AfterBreak("\&") END;
  IF smallCaps THEN RETURN L.Cat(shim, L.Literal(Ro.ToSmallCaps(s))) END;
  RETURN L.Cat(shim, L.Literal(Ro.EscapeStr(s)))
END StrDoc;

(* A link: in an argument its text alone *)
PROCEDURE Link(i: A.LinkInl): L.Doc;
  VAR contents: L.Doc;
BEGIN
  IF ~hasEngine OR inArg THEN RETURN Inlines(i.content) END;
  contents := Arg(i.content);
  IF StartsWithChar(i.url, "#") THEN
    RETURN Ro.PdfHref(".pdfhref L -D ", Ro.ToAscii(Ropes.Substring(i.url, 1, Len(i.url) - 1)), contents)
  END;
  RETURN Ro.PdfHref(".pdfhref W -D ", Ro.EscapeUri(i.url), contents)
END Link;

(* The picture i on a line of its own, or in its place a comment with
   its path, if the engine cannot show it *)
PROCEDURE Picture(i: A.LinkInl; VAR shown: BOOLEAN): L.Doc;
  VAR cmd: ARRAY 16 OF CHAR;
BEGIN
  Ro.PicCmd(i.url, cmd); shown := TRUE;
  IF poroff & Ro.ForBP(i.url, cmd) THEN RETURN Ro.BP(i.url, i.attr) END;
  IF poroff OR (cmd[0] = 0X) THEN COPY('\" .IMAGE', cmd); shown := FALSE END;
  RETURN L.NoWrap(L.Cat(L.Hsep(Lit(cmd), DQ(L.Literal(i.url))), Ro.SizeAttrs(i.attr)))
END Picture;

PROCEDURE Image(i: A.LinkInl): L.Doc;
  VAR d, alt: L.Doc; shown: BOOLEAN;
BEGIN
  alt := L.Cat3(Lit("[IMAGE: "), L.Literal(Ro.EscapeStr(Sh.Stringify(i.content))), L.Char("]"));
  IF inArg THEN RETURN alt END;
  d := Picture(i, shown);
  IF ~shown THEN d := L.NoWrap(L.Cat3(alt, L.Space(), d)) END;
  RETURN L.Cat3(L.Cr(), d, L.Cr())
END Image;

PROCEDURE Inline(i: A.Inline): L.Doc;
  VAR d: L.Doc; n: A.BlockList; m: A.MathInl;
BEGIN
  CASE i.kind OF
    A.Str: RETURN StrDoc(i(A.StrInl).text)
  | A.Emph, A.Underline: RETURN WithFont("I", i(A.ContInl).content)
  | A.Strong: RETURN WithFont("B", i(A.ContInl).content)
  | A.Strikeout:
    d := Inlines(i(A.ContInl).content);
    (* heirloom troff has no \m: dpost's colors (decision 126) *)
    IF poroff THEN
      RETURN L.Cat3(Lit("\X'SetColor:0.7 0.7 0.7 rgb'"), d, Lit("\X'SetColor:black'"))
    END;
    RETURN L.Cat3(Lit("\m[strikecolor]"), d, Lit("\m[]"))
  | A.Superscript:
    d := Inlines(i(A.ContInl).content);
    RETURN L.Cat3(Lit("\*[pdSU]"), d, Lit("\*[pdSX]"))
  | A.Subscript:
    d := Inlines(i(A.ContInl).content);
    RETURN L.Cat3(Lit("\*[pdSB]"), d, Lit("\*[pdSY]"))
  | A.SmallCaps:
    smallCaps := ~smallCaps;
    d := Inlines(i(A.ContInl).content);
    smallCaps := ~smallCaps;
    RETURN d
  | A.Quoted:
    d := Inlines(i(A.ContInl).content);
    IF i(A.QuotedInl).quote = A.SingleQuote THEN RETURN L.Cat3(L.Char("`"), d, L.Char("'")) END;
    RETURN L.Cat3(Lit("\(lq"), d, Lit("\(rq"))
  | A.Cite, A.Span: RETURN Inlines(i(A.ContInl).content)
  | A.Code:
    IF inHeader THEN
      d := L.Literal(Ro.EscapeStr(i(A.CodeInl).text));
      IF ~fonts.i THEN d := L.Cat3(Lit("\f[CB]"), d, Lit("\fP")) END;
      RETURN d
    END;
    RETURN Ro.InlineCode(fonts, inHeader, i(A.CodeInl).attr, i(A.CodeInl).text)
  | A.Space: RETURN HandleNotes(L.Space())
  | A.SoftBreak:
    IF ~inArg & preserve THEN RETURN HandleNotes(L.Cr()) END;
    RETURN HandleNotes(L.Space())
  | A.LineBreak:
    IF inArg THEN RETURN L.Space() END;
    d := HandleNotes(NIL);
    RETURN L.Cat(d, L.Cat3(L.Cr(), Lit(".br"), L.Cr()))
  | A.Math:
    m := i(A.MathInl);
    IF m.math = A.InlineMath THEN
      RETURN StrDoc(Ropes.AppendString(Cat(R("$"), m.text), "$"))
    END;
    d := StrDoc(Ropes.AppendString(Cat(R("$$"), m.text), "$$"));
    IF inArg THEN RETURN d END;
    RETURN L.Cat(Above3(L.Cat(L.Cr(), Lit(".pdQS")), d, Lit(".pdQE")), L.Cr())
  | A.RawInline:
    IF Eq(i(A.RawInl).format, "mm") THEN RETURN L.Literal(i(A.RawInl).text) END;
    RETURN NIL
  | A.Link: RETURN Link(i(A.LinkInl))
  | A.Image: RETURN Image(i(A.LinkInl))
  | A.Note:
    NEW(n); n.blocks := i(A.NoteInl).blocks; n.next := notes; notes := n;
    IF inHeader THEN RETURN NIL END; (* Header marks it *)
    RETURN Lit("\*F")
  END
END Inline;

PROCEDURE Inlines(i: A.Inline): L.Doc;
  VAR d, x: L.Doc;
BEGIN
  d := NIL;
  WHILE i # NIL DO x := Inline(i); d := L.Cat(d, x); i := i.next END;
  RETURN d
END Inlines;

(* Blocks *)

PROCEDURE AttrId(a: A.Attr): Rope;
BEGIN
  IF a = NIL THEN RETURN NIL END;
  RETURN a.id
END AttrId;

(* The place id, for links, or NIL *)
PROCEDURE Place(id: Rope): L.Doc;
BEGIN
  IF ~hasEngine OR (Len(id) = 0) THEN RETURN NIL END;
  RETURN Ro.Anchor(id)
END Place;

PROCEDURE DivDoc(attr: A.Attr; bs: A.Block): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := Blocks(bs);
  RETURN Above(Place(AttrId(attr)), d)
END DivDoc;

(* The number mm gives a heading of the level, as registers: \n(H1.\n(H2 *)
PROCEDURE Number(level: INTEGER): Rope;
  VAR r: Rope; k: INTEGER;
BEGIN
  r := NIL;
  FOR k := 1 TO level DO
    IF k > 1 THEN r := CatC(r, ".") END;
    r := CatC(Ropes.AppendString(r, "\n(H"), CHR(ORD("0") + k))
  END;
  RETURN r
END Number;

(* Whether r holds a ', which would end \T's argument *)
PROCEDURE HasQuote(r: Rope): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO Len(r) - 1 DO
    IF Ropes.Fetch(r, i) = "'" THEN RETURN TRUE END
  END;
  RETURN FALSE
END HasQuote;

(* The bookmark and the place of the heading h, for a PDF *)
PROCEDURE Marks(h: A.HeaderBlk; level: INTEGER; numbered: BOOLEAN): L.Doc;
  VAR t: Rope; d: L.Doc;
BEGIN
  IF ~hasEngine THEN RETURN NIL END;
  IF numbered THEN t := Ropes.AppendString(Number(level), "  ") ELSE t := NIL END;
  IF poroff THEN t := Cat(t, Ro.PdfText(Ro.BookmarkText(h.inlines), 8))
  ELSE t := Cat(t, Ro.EscapeStr(Ro.BookmarkText(h.inlines)))
  END;
  d := L.Cat3(Lit(".pdfhref O "), L.Literal(CatC(Ropes.FromInt(h.level), " ")),
    L.NoWrap(DQ(L.Literal(t))));
  RETURN Above(d, Place(AttrId(h.attr)))
END Marks;

(* A heading: .H, numbered, or .HU, not, whose level is the register
   Hu; .HU counts all the same, so where others are numbered .pdHU
   keeps the counts and .pdHE gives them back. Then its notes, its
   bookmark and its place. In poroff's contents its entry is a link to
   it, by heirloom troff's \T, which groff has nothing like.
   In a list neither will do, as mm ends every list at a heading, nor
   in a note, where heirloom's makes it an error, nor in a table: the
   heading is set as text, in bold, .pdHN counting it if it is
   numbered, and is not in the contents. *)
PROCEDURE Header(h: A.HeaderBlk): L.Doc;
  VAR d, text, marks: L.Doc; id: Rope; level: INTEGER; numbered, link: BOOLEAN; n: A.BlockList;
BEGIN
  level := h.level; IF level > 7 THEN level := 7 END;
  numbered := numberSections & ~A.HasClass(h.attr, "unnumbered");
  id := Ro.ToAscii(AttrId(h.attr));
  inHeader := TRUE; inArg := TRUE;
  text := Inlines(h.inlines);
  inHeader := FALSE; inArg := FALSE; start := FALSE;
  link := poroff & wantToc & (Len(id) > 0) & ~HasQuote(id);
  IF (lists > 0) OR inNote OR (cells > 0) THEN
    IF numbered THEN text := L.Cat3(L.Literal(Number(level)), Lit("\ \ "), text) END;
    d := Above(Lit(".pdHL"), L.Cat3(Lit("\f[B]"), text, Lit("\f[R]")));
    IF numbered THEN d := Above(L.Literal(Cat(R(".pdHN "), Ropes.FromInt(level))), d) END;
    n := notes;
    WHILE n # NIL DO d := L.Cat(d, Lit("\*F")); n := n.next END;
    d := Above(Above(d, HandleNotes(NIL)), Lit(".br"));
    RETURN Above(d, Marks(h, level, numbered))
  END;
  IF link THEN text := L.Cat3(L.Literal(CatC(Cat(R("\T'"), id), "'")), text, Lit("\T")) END;
  IF numbered THEN d := L.Literal(Cat(R(".H "), Ropes.FromInt(level)))
  ELSE d := Lit(".HU")
  END;
  d := L.Cat3(d, L.Space(), DQ(text));
  IF notes # NIL THEN
    marks := NIL; n := notes;
    WHILE n # NIL DO marks := L.Cat(marks, Lit("\*F")); n := n.next END;
    d := L.Cat3(d, L.Space(), DQ(marks))
  END;
  d := L.NoWrap(d);
  IF ~numbered THEN
    IF numberSections THEN
      d := Above3(L.Literal(Cat(R(".pdHU "), Ropes.FromInt(level))), d, Lit(".pdHE"))
    ELSE d := Above(L.Literal(Cat(R(".nr Hu "), Ropes.FromInt(level))), d)
    END
  END;
  RETURN Above3(d, HandleNotes(NIL), Marks(h, level, numbered))
END Header;

(* A code block, in the fonts and aligned as the ms writer has it
   (decisions 33, 35 and 36) *)
PROCEDURE CodeBlock(c: A.CodeBlk): L.Doc;
  VAR d: L.Doc; lang: PdCode.Language; style: INTEGER;
BEGIN
  start := FALSE;
  style := Sh.CodeStyle(c.attr, lang);
  IF style = Sh.CodeProportional THEN
    IF Sh.codeAlign = PdCodeAlign.None THEN
      d := L.Literal(Ro.Highlight(c.text, lang, TRUE, "\f[B]", "\f[I]", "\f[R]"))
    ELSE d := L.Literal(Ro.AlignedCode(c.text, lang, Sh.codeAlign, "\f[B]", "\f[I]", "\f[R]"))
    END;
    RETURN Above3(Lit(".pdCS"), d, Lit(".pdCE"))
  END;
  IF style = Sh.CodeNone THEN lang := NIL END;
  d := L.Literal(Ro.Highlight(c.text, lang, TRUE, "\f[CB]", "\f[CI]", "\f[CR]"));
  (* the fonts on the code's own lines: a line of its own for one is an
     empty line in heirloom's troff *)
  RETURN Above3(Lit(".pdCS"), L.Cat3(Lit("\f[CR]"), d, Lit("\f[R]")), Lit(".pdCE"))
END CodeBlock;

PROCEDURE Para(i: A.Inline): L.Doc;
  VAR c: L.Doc; first: BOOLEAN;
BEGIN
  first := start; start := FALSE;
  c := L.SplitSentences(InlinesP(i));
  IF first THEN RETURN c END;
  RETURN Above(Lit(".P"), c)
END Para;

(* Text with no space before it, as in a tight list's items *)
PROCEDURE Plain(i: A.Inline): L.Doc;
  VAR c: L.Doc; first: BOOLEAN;
BEGIN
  first := start; start := FALSE;
  c := L.SplitSentences(InlinesP(i));
  IF first THEN RETURN c END;
  RETURN Above(Lit(".br"), c)
END Plain;

PROCEDURE LineBlock(l: A.InlineList): L.Doc;
  VAR il: A.Inlines;
BEGIN
  A.InitInlines(il);
  Sh.JoinLines(il, l);
  RETURN Para(il.first)
END LineBlock;

(* Lists *)

(* Whether the items it are tight: a paragraph among them that is not
   Plain makes the space between them *)
PROCEDURE Tight(it: A.BlockList): BOOLEAN;
  VAR b: A.Block;
BEGIN
  WHILE it # NIL DO
    b := it.blocks;
    WHILE b # NIL DO
      IF b.kind = A.Para THEN RETURN FALSE END;
      b := b.next
    END;
    it := it.next
  END;
  RETURN TRUE
END Tight;

(* A list deeper than mm's lists go, with its marks written: bullets,
   or the ordered list o's *)
PROCEDURE DeepList(items: A.BlockList; o: A.OrderedBlk): L.Doc;
  VAR d, x: L.Doc; k: LONGINT; m: Rope; tight: BOOLEAN;
BEGIN
  tight := Tight(items);
  d := Lit(".pdLS"); k := 0;
  WHILE items # NIL DO
    IF o = NIL THEN m := R("\(bu") ELSE m := Ro.Marker(o, k) END;
    m := CatC(Cat(R('.pdLI "'), m), 22X);
    IF tight THEN m := Ropes.AppendString(m, " 1") END;
    x := Contents(items.blocks);
    d := Above(d, Above(L.Literal(m), x));
    INC(k); items := items.next
  END;
  RETURN Above(d, Lit(".pdLE"))
END DeepList;

(* The list begun by the macro begin, whose items mm marks, or, with o,
   are marked by .LI's argument *)
PROCEDURE List(begin: L.Doc; items: A.BlockList; o: A.OrderedBlk): L.Doc;
  VAR d, x, li: L.Doc; k: LONGINT;
BEGIN
  INC(lists);
  d := begin; k := 0;
  WHILE items # NIL DO
    li := Lit(".LI");
    IF o # NIL THEN li := L.Cat3(li, L.Space(), DQ(L.Literal(Ro.Marker(o, k)))) END;
    x := Contents(items.blocks);
    d := Above(d, Above(li, x));
    INC(k); items := items.next
  END;
  DEC(lists);
  start := FALSE;
  RETURN Above(d, Lit(".LE"))
END List;

(* The macro that begins a list whose items give their own marks,
   indented by indent ens: .VL, or for a tight one the .LB it stands
   for, as groff 1.25.0's .VL, given the third argument that asks for
   it, begins no list *)
PROCEDURE VarList(indent: LONGINT; tight: BOOLEAN): L.Doc;
BEGIN
  IF tight THEN RETURN L.Literal(Ropes.AppendString(Cat(R(".LB "), Ropes.FromInt(indent)), " 0 0 0 \& 0 1")) END;
  RETURN L.Literal(Cat(R(".VL "), Ropes.FromInt(indent)))
END VarList;

PROCEDURE BulletList(l: A.ListBlk): L.Doc;
BEGIN
  IF lists >= MaxLists THEN RETURN DeepList(l.items, NIL) END;
  IF Tight(l.items) THEN RETURN List(Lit('.BL "" 1'), l.items, NIL) END;
  RETURN List(Lit(".BL"), l.items, NIL)
END BulletList;

(* An ordered list: .AL where its marks are 1., a. and so on from the
   first; .LB for 1) and (1), from the first; and .VL, with its marks
   written, for one that begins elsewhere, which mm cannot count *)
PROCEDURE OrderedList(l: A.OrderedBlk): L.Doc;
  VAR it: A.BlockList; n, w, indent, k: LONGINT; type: CHAR; m: Rope; tight, letters: BOOLEAN;
BEGIN
  IF lists >= MaxLists THEN RETURN DeepList(l.items, l) END;
  tight := Tight(l.items);
  n := 0; w := 0; it := l.items;
  WHILE it # NIL DO
    k := Len(Ro.Marker(l, n)); IF k > w THEN w := k END;
    INC(n); it := it.next
  END;
  indent := w + 3; IF indent < 5 THEN indent := 5 END;
  letters := (l.style = A.LowerAlpha) OR (l.style = A.UpperAlpha);
  m := Ropes.FromInt(indent);
  IF (l.start # 1) OR letters & (n > 26) THEN
    RETURN List(VarList(indent, tight), l.items, l)
  END;
  CASE l.style OF
    A.LowerAlpha: type := "a"
  | A.UpperAlpha: type := "A"
  | A.LowerRoman: type := "i"
  | A.UpperRoman: type := "I"
  ELSE type := "1"
  END;
  IF (l.delim = A.OneParen) OR (l.delim = A.TwoParens) THEN
    m := Cat(R(".LB "), m);
    IF l.delim = A.OneParen THEN m := Ropes.AppendString(m, " 0 2 2 ")
    ELSE m := Ropes.AppendString(m, " 0 2 3 ")
    END;
    m := CatC(m, type);
    IF tight THEN m := Ropes.AppendString(m, " 0 1") END
  ELSE
    m := Cat(CatC(CatC(R(".AL "), type), " "), m);
    IF tight THEN m := Ropes.AppendString(m, " 1") END
  END;
  RETURN List(L.Literal(m), l.items, NIL)
END OrderedList;

(* How wide the term t is, roughly and rather over, in tenths of an en,
   in bold *)
PROCEDURE TermWidth(t: Rope): LONGINT;
  VAR i, w: LONGINT; ch: CHAR;
BEGIN
  w := 0;
  FOR i := 0 TO Len(t) - 1 DO
    ch := Ropes.Fetch(t, i);
    IF (ch >= "A") & (ch <= "Z") OR (ch = "m") OR (ch = "w") OR (ch >= 80X) THEN INC(w, 18)
    ELSE INC(w, 11)
    END
  END;
  RETURN w
END TermWidth;

PROCEDURE HasNote(i: A.Inline): BOOLEAN;
BEGIN
  WHILE i # NIL DO
    IF i.kind = A.Note THEN RETURN TRUE END;
    IF (i IS A.ContInl) & HasNote(i(A.ContInl).content) THEN RETURN TRUE END;
    i := i.next
  END;
  RETURN FALSE
END HasNote;

(* A definition list: .VL, the term the item's mark, if every term is
   short, each has a definition and there is room for a list; otherwise
   each term on a line of its own, with its definitions indented below *)
PROCEDURE DefList(l: A.DefListBlk): L.Doc;
  VAR it: A.DefItem; def: A.BlockList; d, x, term: L.Doc; w, max: LONGINT; beside, tight: BOOLEAN;
BEGIN
  beside := lists < MaxLists; max := 0; tight := TRUE; it := l.items;
  WHILE it # NIL DO
    w := TermWidth(Ro.PlainText(it.term)); IF w > max THEN max := w END;
    IF HasNote(it.term) OR (it.defs = NIL) THEN beside := FALSE END;
    IF ~Tight(it.defs) THEN tight := FALSE END;
    it := it.next
  END;
  beside := beside & (max <= MaxTerm);
  it := l.items;
  IF beside THEN
    d := VarList((max + 29) DIV 10, tight); INC(lists);
    WHILE it # NIL DO
      Ro.Toggle(fonts, "B");
      term := Arg(it.term);
      Ro.Toggle(fonts, "B");
      d := Above(d, L.NoWrap(L.Cat(Lit(".LI "), DQ(L.Cat3(Lit("\f[B]"), term, Lit("\f[R]"))))));
      def := it.defs;
      WHILE def # NIL DO
        IF def = it.defs THEN x := Contents(def.blocks) ELSE start := FALSE; x := Blocks(def.blocks) END;
        d := Above(d, x); def := def.next
      END;
      it := it.next
    END;
    DEC(lists); start := FALSE;
    RETURN Above(d, Lit(".LE"))
  END;
  d := NIL;
  WHILE it # NIL DO
    term := WithFont("B", it.term);
    term := L.Cat(term, HandleNotes(NIL));
    d := Above(d, Above3(Lit(".pdDT"), term, Lit(".pdDS")));
    def := it.defs;
    WHILE def # NIL DO
      IF def = it.defs THEN x := Contents(def.blocks) ELSE start := FALSE; x := Blocks(def.blocks) END;
      d := Above(d, x); def := def.next
    END;
    d := Above(d, Lit(".pdDE"));
    it := it.next
  END;
  start := FALSE;
  RETURN d
END DefList;

(* Tables *)

PROCEDURE Cell(b: A.Block): L.Doc;
  VAR d: L.Doc;
BEGIN
  INC(cells); d := Contents(b); DEC(cells);
  RETURN d
END Cell;

(* The rows of a table in another's cell or a note, each after .br: a row whose
   cells hold a line of text each as one line, two ens between them,
   and any other's cells one after another *)
PROCEDURE TextRows(row: Sh.LegacyRow; bold: BOOLEAN): L.Doc;
  VAR d, x, line: L.Doc; k: LONGINT; b: A.Block; lines, any: BOOLEAN;
BEGIN
  d := NIL;
  WHILE row # NIL DO
    lines := TRUE;
    FOR k := 0 TO row.n - 1 DO
      b := row.cells[k];
      IF (b # NIL) & ((b.next # NIL) OR (b.kind # A.Plain) & (b.kind # A.Para)) THEN lines := FALSE END
    END;
    line := NIL; any := FALSE;
    FOR k := 0 TO row.n - 1 DO
      b := row.cells[k];
      IF b # NIL THEN
        IF lines THEN
          start := FALSE;
          IF bold THEN x := WithFont("B", b(A.InlinesBlk).inlines)
          ELSE x := Inlines(b(A.InlinesBlk).inlines)
          END;
          IF any THEN line := L.Cat(line, Lit("\0\0")) END;
          line := L.Cat(line, x)
        ELSE x := Contents(b); line := Above3(line, Lit(".br"), x)
        END;
        any := TRUE
      END
    END;
    IF any THEN
      line := L.Cat(line, HandleNotes(NIL));
      IF lines THEN line := Above(Lit(".br"), line) END;
      d := Above(d, line)
    END;
    row := row.next
  END;
  RETURN d
END TextRows;

(* A table in another table's cell or in a note, as text, its caption
   and headings in italic and bold: tbl cannot nest its text blocks, and
   heirloom's troff may never end on what comes of trying; and
   heirloom's mm can lose a row of a table in a note that goes on to
   the next page *)
PROCEDURE InnerTable(t: A.TableBlk): L.Doc;
  VAR il: A.Inlines; head, rows: Sh.LegacyRow; d, x: L.Doc;
BEGIN
  start := FALSE; d := Lit(".pdFS");
  A.InitInlines(il);
  Sh.BlocksToInlines(il, t.caption.blocks);
  IF il.first # NIL THEN
    x := WithFont("I", il.first); d := Above(d, L.Cat(x, HandleNotes(NIL)))
  END;
  Sh.LegacyRows(t, head, rows);
  IF head # NIL THEN x := TextRows(head, TRUE); d := Above(d, x) END;
  x := TextRows(rows, FALSE);
  start := FALSE;
  RETURN Above3(d, x, Lit(".br"))
END InnerTable;

(* A table, by tbl, the parts of it PdRoff.TableParts makes; its
   caption, above it, .TB, which mm numbers; its heading row between
   .TS H and .TH, which mm repeats on each page *)
PROCEDURE Table(t: A.TableBlk): L.Doc;
  VAR il: A.Inlines; simple: BOOLEAN; caption, colheadings, body, d, desc: L.Doc;
BEGIN
  IF (cells > 0) OR inNote THEN RETURN InnerTable(t) END;
  A.InitInlines(il);
  Sh.BlocksToInlines(il, t.caption.blocks);
  caption := NIL;
  IF il.first # NIL THEN
    caption := L.Cat(Lit(".TB "), DQ(Arg(il.first)));
    caption := Above3(Lit(".pdNE 6v"), L.NoWrap(caption), HandleNotes(NIL))
  END;
  simple := Ro.TableParts(t, Cell, FALSE, desc, colheadings, body);
  start := FALSE;
  d := Above3(Place(AttrId(t.attr)), caption, Lit(".na"));
  IF colheadings # NIL THEN
    d := Above(d, Lit(".TS H")); colheadings := Above(colheadings, Lit(".TH"))
  ELSE d := Above(d, Lit(".TS"))
  END;
  d := Above3(Above3(d, Lit("delim(@@) tab(	);"), desc), colheadings, body);
  RETURN Above(Above3(d, Lit(".TE"), Lit(".ad")), HandleNotes(NIL))
END Table;

(* A figure: a picture alone with .FG, which mm numbers, below it *)
PROCEDURE Figure(f: A.FigureBlk): L.Doc;
  VAR b: A.Block; i: A.Inline; il: A.Inlines; d, capt: L.Doc; shown: BOOLEAN;
BEGIN
  b := f.blocks; i := NIL;
  A.InitInlines(il);
  Sh.BlocksToInlines(il, f.caption.blocks);
  capt := NIL;
  IF (b # NIL) & (b.next = NIL) & (b.kind = A.Plain) THEN i := b(A.InlinesBlk).inlines END;
  start := FALSE;
  IF (i # NIL) & (i.next = NIL) & (i.kind = A.Image) THEN
    d := Picture(i(A.LinkInl), shown);
    d := Above(Lit(".pdFS"), d)
  ELSE d := Blocks(b)
  END;
  IF il.first # NIL THEN
    capt := L.Cat(Lit(".FG "), DQ(Arg(il.first)));
    capt := Above(L.NoWrap(capt), HandleNotes(NIL))
  END;
  start := FALSE;
  RETURN Above3(Place(AttrId(f.attr)), d, capt)
END Figure;

(* An equation drawn by PdEq (decision 120) *)
PROCEDURE Equation(img: A.LinkInl): L.Doc;
  VAR shown: BOOLEAN; d: L.Doc;
BEGIN
  start := FALSE;
  d := Picture(img, shown);
  RETURN Above3(Lit(".P"), Place(AttrId(img.attr)), d)
END Equation;

PROCEDURE Block(b: A.Block): L.Doc;
  VAR d: L.Doc; img: A.LinkInl;
BEGIN
  CASE b.kind OF
    A.Plain: RETURN Plain(b(A.InlinesBlk).inlines)
  | A.Para: RETURN Para(b(A.InlinesBlk).inlines)
  | A.LineBlock: RETURN LineBlock(b(A.LineBlk).lines)
  | A.CodeBlock: RETURN CodeBlock(b(A.CodeBlk))
  | A.RawBlock:
    IF ~Eq(b(A.RawBlk).format, "mm") THEN RETURN NIL END;
    start := FALSE;
    (* general.lua's box and keep, from PdFilters *)
    IF Eq(b(A.RawBlk).text, ".pdBS") OR Eq(b(A.RawBlk).text, ".pdKS") THEN INC(keeps)
    ELSIF (keeps > 0) & (Eq(b(A.RawBlk).text, ".pdBE") OR Eq(b(A.RawBlk).text, ".pdKE")) THEN
      DEC(keeps);
      RETURN Above(L.Literal(b(A.RawBlk).text), HandleNotes(NIL))
    END;
    RETURN L.Literal(b(A.RawBlk).text)
  | A.BlockQuote:
    d := Contents(b(A.BlocksBlk).blocks);
    RETURN Above3(Lit(".pdQS"), d, Lit(".pdQE"))
  | A.OrderedList: RETURN OrderedList(b(A.OrderedBlk))
  | A.BulletList: RETURN BulletList(b(A.ListBlk))
  | A.DefinitionList: RETURN DefList(b(A.DefListBlk))
  | A.Header: RETURN Header(b(A.HeaderBlk))
  | A.HorizontalRule: start := FALSE; RETURN Lit(".pdHR")
  | A.Table: RETURN Table(b(A.TableBlk))
  | A.Figure: RETURN Figure(b(A.FigureBlk))
  | A.Div:
    img := Sh.EqImage(b);
    IF img # NIL THEN RETURN Equation(img) END;
    RETURN DivDoc(b(A.DivBlk).attr, b(A.DivBlk).blocks)
  END
END Block;

PROCEDURE Blocks(b: A.Block): L.Doc;
  VAR d, x: L.Doc;
BEGIN
  d := NIL;
  WHILE b # NIL DO x := Block(b); d := Above(d, x); b := b.next END;
  RETURN d
END Blocks;

(* The writer *)

(* The blocks b as mm, for the template's metadata *)
PROCEDURE BlockDoc*(b: A.Block): L.Doc;
BEGIN
  RETURN Blocks(b)
END BlockDoc;

(* The inlines i as mm, for the template's metadata *)
PROCEDURE InlineDoc*(i: A.Inline): L.Doc;
BEGIN
  RETURN L.Chomp(InlinesP(i))
END InlineDoc;

(* Sets the writer's options: whether sections are numbered (-N),
   whether soft breaks are kept as new lines (--wrap=preserve), and
   whether there is a table of contents (--toc); its depth is the
   template's *)
PROCEDURE SetOptions*(number, preserveBreaks, toc: BOOLEAN; depth: INTEGER);
BEGIN
  numberSections := number; preserve := preserveBreaks; wantToc := toc; tocDepth := depth
END SetOptions;

(* Sets the width lines are wrapped at (--columns under --wrap=auto),
   0 for none *)
PROCEDURE SetWidth*(w: LONGINT);
BEGIN
  width := w
END SetWidth;

PROCEDURE LitV(r: Rope): T.Value;
BEGIN
  RETURN T.NewSimple(L.Literal(r))
END LitV;

(* Writes the document doc as mm: its body, or, if tmpl is not NIL,
   the template filled in *)
PROCEDURE WriteDoc*(doc: A.Doc; tmpl: T.Template);
  VAR ctx, v: T.Value; title, main: L.Doc; meta: A.MetaMapV; authors: A.InlineList;
    s: Rope; b: A.Block; slot: T.Template;
BEGIN
  start := FALSE; smallCaps := FALSE; inHeader := FALSE;
  inArg := FALSE; lists := 0; cells := 0; keeps := 0; inNote := FALSE;
  Ro.ResetFonts(fonts); notes := NIL; Sh.SetCodeStyle(doc.meta);
  v := T.Get(C.variables, "pdf-engine");
  poroff := (v # NIL) & (v.kind = T.SimpleV) & Ro.EndsPoroff(L.Render(v.doc, 0));
  hasEngine := v # NIL;
  meta := doc.meta;
  IF tmpl = NIL THEN
    (* a block at a time, so the whole body is never built *)
    L.Open(width); b := doc.blocks;
    WHILE b # NIL DO L.PutAbove(Block(b)); b := b.next END;
    L.Close; PdIO.WriteLn;
    RETURN
  END;
  title := L.Chomp(InlinesP(Sh.DocMeta(meta, "title")));
  ctx := C.Build(meta, BlockDoc, InlineDoc);
  (* toc: true in the metadata, or -V toc, is --toc (decision 136) *)
  IF T.Holds(ctx, "toc") THEN wantToc := TRUE END;
  slot := NIL;
  IF ~T.Has(ctx, "body") THEN slot := T.Slot(tmpl, "body") END;
  IF slot = NIL THEN main := Blocks(doc.blocks) END;
  C.ResetField(ctx, "title", T.NewSimple(title));
  IF poroff THEN Ro.Landscape(ctx) END;
  s := NIL; authors := Sh.DocAuthors(meta);
  WHILE authors # NIL DO
    s := Cat(s, MetaText(Sh.Stringify(authors.inlines)));
    IF authors.next # NIL THEN s := Ropes.AppendString(s, "; ") END;
    authors := authors.next
  END;
  C.DefField(ctx, "author-meta", LitV(s));
  C.DefField(ctx, "title-meta", LitV(MetaText(Sh.Stringify(Sh.DocMeta(meta, "title")))));
  C.DefField(ctx, "toc", T.NewBool(wantToc));
  C.DefField(ctx, "toc-depth", LitV(Ropes.FromInt(tocDepth)));
  C.DefField(ctx, "hyphenate", T.NewBool(TRUE));
  C.ResetField(ctx, "poroff", T.NewBool(poroff));
  IF slot = NIL THEN
    C.DefField(ctx, "body", T.NewSimple(main));
    L.Write(T.Render(tmpl, ctx), width);
    RETURN
  END;
  (* the body a block at a time, between the template's parts before
     and after it *)
  L.OpenWhole(width, FALSE);
  L.Put(T.RenderBefore(tmpl, slot, ctx));
  L.BeginSlot; b := doc.blocks;
  WHILE b # NIL DO L.PutAbove(Block(b)); b := b.next END;
  L.EndSlot;
  L.Put(T.RenderAfter(slot, ctx));
  L.Close
END WriteDoc;

BEGIN
  numberSections := FALSE; preserve := FALSE; wantToc := FALSE; tocDepth := 3;
  width := 0; hasEngine := FALSE; poroff := FALSE; notes := NIL
END PdMm.
