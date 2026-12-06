MODULE PdLout;
(* PdLout: the Lout writer (decisions 78 to 97). pandoc has none; this
   one writes Lout for polout 0.3.0 and later, run with -8, which reads
   its input as UTF-8. The research, with the experiments that settled
   what is written here, is docs/research/polout-writer.md.

   Words. A Str is written as it is when Lout reads it as one word, and
   as a quoted word otherwise, with \" and \\ in it: when it holds one
   of " # & / @ \ ^ { | } ~ or "--". A ' or ` in it is written as
   {@Char quotesingle} or {@Char grave}, joined to its neighbours, so
   that it stays straight (decision 82). A symbol that follows a word
   with no space between is written after {}, since Lout would read it
   as part of the word.

   Spaces. Every space counts in Lout, and a new line is one space:
   one space between words, a new line for a SoftBreak under
   --wrap=preserve, and no indentation. A LineBreak is @LLP on a line
   of its own.

   Blocks. A paragraph starts with @PP, a Plain with @LP, except the
   first in a container (a list item, a note, a quote, a definition,
   or what follows a raw lout block that ends with "{"), which has
   none, since a paragraph symbol there indents it.

   Headings. At the top level, headings become Lout's sections, by
   their depth, not their level: @BeginSections, @Section, @Begin ...
   @End @Section and @EndSections, and the SubSection and SubSubSection
   forms below them. A deeper heading, or one inside a container, is a
   display heading, in bold italic, bold, italic or small caps
   (decision 81). A note in a heading, and a block's id, are held and
   written at the start of the next paragraph.

   Tables (Phase 31.2) are @Tbl, which the template's
   @SysInclude { tbl } provides: each row with its own format, so that
   spans can be written as they are, an empty last column so that the
   table is no wider than it needs, the head in bold with a rule below
   it, and the caption as a paragraph before it, as ms writes it. @Tbl
   names a row's cells A to Z, so a table of more than 26 columns loses
   the rest, with a warning (decision 109). Images are @IncludeGraphic,
   scaled to an absolute width when they have one; relative widths
   wait for polout (decision 108). A figure of one image is a centred
   display with its caption centred below it, or with
   lout-figure-location polout's @Figure there (decision 84). A code
   block of the class eq is @Eq notation, in a centred display
   (decision 94).

   Code (Phase 31.3) is highlighted as in the other writers, in lines
   @Break displays: @F for the styles none and mono, the body's font
   for proportional, reserved words in @B and comments in @I.
   Proportional code is aligned with tab gaps, each line in @OneRow;
   Lout cannot measure text, so the elastic and hybrid alignments are
   written as fixed, as in HTML. Under lout-code: packages a code
   block in a language Lout's program packages know is that package's
   symbol (decision 83). *)

IMPORT Ropes, A := PdAst, L := PdLayout, T := PdTemplate,
  C := PdTemplateContext, Sh := PdShared, Ro := PdRoff, PdCode, PdCodeAlign,
  PdDiagram, PdRun, PdIO;

CONST
  MaxDepth = 8; (* more than the heading levels *)
  MaxCols = 26; (* @Tbl's cells, A to Z *)

TYPE
  Rope = Ropes.Rope;
  Name = ARRAY 24 OF CHAR;
  Spans = RECORD
    (* for each column, how many rows below are still spanned by a
       cell above, and whether it is a spanned column after the
       spanning cell's first (a blank position under @StartHVSpan) *)
    rows: ARRAY MaxCols OF LONGINT;
    after: ARRAY MaxCols OF BOOLEAN
  END;


VAR
  (* options *)
  preserve: BOOLEAN;
  width: LONGINT; (* the width lines are wrapped at, 0 for none *)

  (* the writer's state *)
  afterWord: BOOLEAN; (* whether what was written last ends in a word *)
  first: BOOLEAN; (* whether the next block is a container's first *)
  inTitle: BOOLEAN; (* whether a section's title is being written *)
  inLines: BOOLEAN; (* whether a line block's lines are being written *)
  held: L.Doc; (* notes and marks for the next paragraph's start *)
  depth: INTEGER; (* how many sections are open *)
  levels: ARRAY MaxDepth OF INTEGER; (* the level of each open one *)
  listOpen: ARRAY MaxDepth OF BOOLEAN; (* whether @Begin..Sections was *)
  figLoc: Name; (* lout-figure-location, or "" for figures in place *)
  packages: BOOLEAN; (* lout-code: packages, Lout's program packages *)
  codeColumn, codeGap: LONGINT; (* code-column and code-gap, in
    thousandths of the font's size, f *)
  ldq, rdq, lsq, rsq: ARRAY 4 OF CHAR; (* curly quotes in UTF-8 *)

(* Ropes *)

PROCEDURE R(s: ARRAY OF CHAR): Rope;
BEGIN
  RETURN Ropes.FromString(s)
END R;

PROCEDURE CatS(a: Rope; s: ARRAY OF CHAR): Rope;
BEGIN
  RETURN Ropes.Cat(a, Ropes.FromString(s))
END CatS;

PROCEDURE Len(r: Rope): LONGINT;
BEGIN
  RETURN Ropes.Length(r)
END Len;

PROCEDURE Eq(r: Rope; s: ARRAY OF CHAR): BOOLEAN;
BEGIN
  RETURN Ropes.EqualString(r, s)
END Eq;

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

(* Words *)

(* Whether Lout reads the character ch as other than a word's *)
PROCEDURE Special(ch: CHAR): BOOLEAN;
BEGIN
  RETURN (ch = 22X) OR (ch = "#") OR (ch = "&") OR (ch = "/") OR (ch = "@")
    OR (ch = "\") OR (ch = "^") OR (ch = "{") OR (ch = "|") OR (ch = "}")
    OR (ch = "~")
END Special;

(* s[from .. to-1], holding no ' or `, as one Lout word: as it is, or
   quoted *)
PROCEDURE Piece(s: Rope; from, to: LONGINT): Rope;
  VAR k, start: LONGINT; ch, prev: CHAR; quote: BOOLEAN; r: Rope;
BEGIN
  quote := FALSE; prev := 0X; k := from;
  WHILE ~quote & (k < to) DO
    ch := Ropes.Fetch(s, k);
    quote := Special(ch) OR (ch = "-") & (prev = "-");
    prev := ch; INC(k)
  END;
  IF ~quote THEN RETURN Ropes.Substring(s, from, to - from) END;
  r := Ropes.FromChar(22X); start := from;
  FOR k := from TO to - 1 DO
    ch := Ropes.Fetch(s, k);
    IF (ch = 22X) OR (ch = "\") THEN
      r := Ropes.Cat(r, Ropes.Substring(s, start, k - start));
      r := Ropes.AppendChar(r, "\"); start := k
    END
  END;
  r := Ropes.Cat(r, Ropes.Substring(s, start, to - start));
  RETURN Ropes.AppendChar(r, 22X)
END Piece;

(* s[from .. to-1], holding no space, as Lout: its pieces between the
   ' and ` in it as words, and those as @Char, with nothing between *)
PROCEDURE Word(s: Rope; from, to: LONGINT): Rope;
  VAR r: Rope; k, start: LONGINT; ch: CHAR;
BEGIN
  r := NIL; start := from;
  FOR k := from TO to - 1 DO
    ch := Ropes.Fetch(s, k);
    IF (ch = "'") OR (ch = "`") THEN
      IF k > start THEN r := Ropes.Cat(r, Piece(s, start, k)) END;
      IF ch = "'" THEN r := CatS(r, "{@Char quotesingle}")
      ELSE r := CatS(r, "{@Char grave}")
      END;
      start := k + 1
    END
  END;
  IF to > start THEN r := Ropes.Cat(r, Piece(s, start, to)) END;
  RETURN r
END Word;

(* The text s as Lout, its spaces and line ends kept, each word as
   Word writes it, and each no-break space as ~, Lout's unbreakable space, or in a line
   block as a space, which lines @Break keeps *)
PROCEDURE Words(s: Rope): Rope;
  VAR r: Rope; k, start, n: LONGINT; ch: CHAR; word: BOOLEAN;
BEGIN
  r := NIL; n := Len(s); start := 0; k := 0;
  word := FALSE; (* whether r ends in a word *)
  WHILE k < n DO
    ch := Ropes.Fetch(s, k);
    IF (ch = " ") OR (ch = 0AX) THEN
      IF k > start THEN r := Ropes.Cat(r, Word(s, start, k)) END;
      r := Ropes.AppendChar(r, ch); word := FALSE; INC(k); start := k
    ELSIF (ch = 0C2X) & (k + 1 < n) & (Ropes.Fetch(s, k + 1) = 0A0X) THEN
      IF k > start THEN r := Ropes.Cat(r, Word(s, start, k)); word := TRUE END;
      IF inLines THEN r := Ropes.AppendChar(r, " ")
      ELSIF word THEN r := Ropes.AppendChar(r, "~")
      ELSE r := CatS(r, "{}~") (* ~ needs an object on its left *)
      END;
      word := FALSE; INC(k, 2); start := k
    ELSE INC(k)
    END
  END;
  IF n > start THEN r := Ropes.Cat(r, Word(s, start, n)) END;
  RETURN r
END Words;

(* A word: the text s *)
PROCEDURE StrDoc(s: Rope): L.Doc;
BEGIN
  IF Len(s) = 0 THEN RETURN NIL END;
  afterWord := TRUE;
  RETURN L.Literal(Words(s))
END StrDoc;

(* The symbol name, after {} if it follows a word *)
PROCEDURE Sym(name: ARRAY OF CHAR): L.Doc;
  VAR d: L.Doc;
BEGIN
  IF afterWord THEN d := L.Cat(Lit("{}"), Lit(name)) ELSE d := Lit(name) END;
  afterWord := FALSE;
  RETURN d
END Sym;

(* An identifier as a Lout tag: a quoted word *)
PROCEDURE Tag(id: Rope): L.Doc;
  VAR r: Rope; k, start, n: LONGINT; ch: CHAR;
BEGIN
  r := Ropes.FromChar(22X); start := 0; n := Len(id);
  FOR k := 0 TO n - 1 DO
    ch := Ropes.Fetch(id, k);
    IF (ch = 22X) OR (ch = "\") THEN
      r := Ropes.Cat(r, Ropes.Substring(id, start, k - start));
      r := Ropes.AppendChar(r, "\"); start := k
    END
  END;
  r := Ropes.Cat(r, Ropes.Substring(id, start, n - start));
  RETURN L.Literal(Ropes.AppendChar(r, 22X))
END Tag;

(* The tag as a target, @PageMark *)
PROCEDURE Mark(id: Rope): L.Doc;
BEGIN
  RETURN L.Cat3(Lit("@PageMark { "), Tag(id), Lit(" }"))
END Mark;

PROCEDURE AttrId(a: A.Attr): Rope;
BEGIN
  IF a = NIL THEN RETURN NIL END;
  RETURN a.id
END AttrId;

(* Adds d to what is held for the next paragraph's start *)
PROCEDURE Hold(d: L.Doc);
BEGIN
  IF held = NIL THEN held := d ELSE held := L.Cat(held, d) END
END Hold;

(* Holds a target for the id, if there is one *)
PROCEDURE HoldId(id: Rope);
BEGIN
  IF Len(id) > 0 THEN Hold(Mark(id)) END
END HoldId;

(* Inlines *)

PROCEDURE^ Inlines(i: A.Inline): L.Doc;
PROCEDURE^ Blocks(b: A.Block): L.Doc;

(* The symbol name with the inlines i as its argument *)
PROCEDURE WithSym(name: ARRAY OF CHAR; i: A.Inline): L.Doc;
  VAR s, d: L.Doc;
BEGIN
  s := L.Cat(Sym(name), Lit(" { "));
  d := Inlines(i);
  afterWord := FALSE;
  RETURN L.Cat3(s, d, Lit(" }"))
END WithSym;

(* A superscript or subscript: the infix symbol name, with an empty
   left operand *)
PROCEDURE Script(name: ARRAY OF CHAR; i: A.Inline): L.Doc;
  VAR d: L.Doc;
BEGIN
  afterWord := FALSE;
  d := Inlines(i);
  afterWord := FALSE;
  RETURN L.Cat3(L.Cat3(Lit("{} "), Lit(name), Lit(" { ")), d, Lit(" }"))
END Script;

(* Text in quotes, open and close *)
PROCEDURE Quoted(open, close: ARRAY OF CHAR; i: A.Inline): L.Doc;
  VAR d: L.Doc;
BEGIN
  afterWord := TRUE;
  d := Inlines(i);
  afterWord := TRUE;
  RETURN L.Cat3(Lit(open), d, Lit(close))
END Quoted;

(* Code (Phase 31.3; decisions 82 and 83) *)

(* Appends to out the length th thousandths of the unit unit, as
   Lout writes a length: 4ft, 0.5f *)
PROCEDURE Length(out: Rope; th: LONGINT; unit: ARRAY OF CHAR): Rope;
  VAR frac, d: LONGINT;
BEGIN
  out := Ropes.Cat(out, Sh.IntRope(th DIV 1000));
  frac := th MOD 1000;
  IF frac # 0 THEN
    out := Ropes.AppendChar(out, "."); d := 100;
    WHILE frac # 0 DO
      out := Ropes.AppendChar(out, CHR(ORD("0") + frac DIV d));
      frac := frac MOD d; d := d DIV 10
    END
  END;
  RETURN CatS(out, unit)
END Length;

(* Appends to out the code text t, of PdCode's kind kind, quoted as
   Words quotes it: a reserved word in @B, a comment in @I, each line
   of it on its own and its spaces outside, so that lines @Break sees
   every line end and every space *)
PROCEDURE CodePiece(out, t: Rope; kind: INTEGER): Rope;
  VAR k, n, a, b: LONGINT; open: ARRAY 8 OF CHAR;
BEGIN
  IF kind = PdCode.Reserved THEN open := "{@B {"
  ELSIF kind = PdCode.Comment THEN open := "{@I {"
  ELSE RETURN Ropes.Cat(out, Words(t))
  END;
  n := Len(t); k := 0;
  WHILE k < n DO
    a := k;
    WHILE (k < n) & (Ropes.Fetch(t, k) # 0AX) DO INC(k) END;
    (* the line t[a .. k-1]: its text t[a .. b-1] after its spaces *)
    WHILE (a < k) & (Ropes.Fetch(t, a) = " ") DO out := Ropes.AppendChar(out, " "); INC(a) END;
    b := k;
    WHILE (b > a) & (Ropes.Fetch(t, b - 1) = " ") DO DEC(b) END;
    IF b > a THEN
      out := Ropes.Cat(CatS(out, open), Words(Ropes.Substring(t, a, b - a)));
      out := CatS(out, "}}")
    END;
    WHILE b < k DO out := Ropes.AppendChar(out, " "); INC(b) END;
    IF k < n THEN out := Ropes.AppendChar(out, 0AX); INC(k) END
  END;
  RETURN out
END CodePiece;

(* The code text as Lout, with its reserved words in bold and its
   comments in italic as lang's scanner finds them; all plain if lang
   is NIL *)
PROCEDURE Highlight(text: Rope; lang: PdCode.Language): Rope;
  VAR sp: PdCode.Span; out: Rope;
BEGIN
  IF lang = NIL THEN RETURN Words(text) END;
  sp := PdCode.Scan(lang, text); out := NIL;
  WHILE sp # NIL DO
    out := CodePiece(out, Ropes.Substring(text, sp.start, sp.len), sp.kind);
    sp := sp.next
  END;
  RETURN out
END Highlight;

(* The code text aligned in the proportional style:
   each line in @OneRow, each segment at its column times
   code-column with a tab gap, |Nft, and at least code-gap after the
   text before it, |Gf {} before the tab; a line's first segment, its
   indentation, at its column. Lout cannot measure text for a later
   gap, so the elastic and hybrid alignments are written as fixed, as
   in HTML. *)
PROCEDURE AlignedCode(text: Rope; lang: PdCode.Language): Rope;
  VAR b: PdCodeAlign.Block; sp: PdCode.Span; out: Rope; l: PdCodeAlign.Line;
    s: PdCodeAlign.Segment; p: PdCodeAlign.Piece;
BEGIN
  IF lang = NIL THEN sp := NIL ELSE sp := PdCode.Scan(lang, text) END;
  b := PdCodeAlign.Layout(text, sp);
  out := NIL; l := b.lines;
  WHILE l # NIL DO
    IF out # NIL THEN out := Ropes.AppendChar(out, 0AX) END;
    IF l.segs # NIL THEN
      out := CatS(out, "@OneRow { "); s := l.segs;
      WHILE s # NIL DO
        IF s # l.segs THEN out := CatS(Length(CatS(out, " |"), codeGap, "f"), " {}")
        ELSIF s.col > 0 THEN out := CatS(out, "{}")
        END;
        IF s.col > 0 THEN out := CatS(Length(CatS(out, " |"), s.col * codeColumn, "ft"), " ") END;
        p := s.pieces;
        WHILE p # NIL DO out := CodePiece(out, p.text, p.kind); p := p.next END;
        s := s.next
      END;
      out := CatS(out, " }")
    END;
    l := l.next
  END;
  RETURN out
END AlignedCode;

(* Inline code: in @F, its spaces kept, not wrapped; with a language
   class and a code style other than none, its reserved words in bold
   and its comments in italic, in @F still (decision 38) *)
PROCEDURE Code(attr: A.Attr; text: Rope): L.Doc;
  VAR s: L.Doc; lang: PdCode.Language;
BEGIN
  IF Sh.CodeStyle(attr, lang) = Sh.CodeNone THEN lang := NIL END;
  s := Sym("@F");
  RETURN L.Cat3(s, Lit(" { "), L.Cat(L.Literal(Highlight(text, lang)), Lit(" }")))
END Code;

(* A link: to a target in the document, @CrossLink; to a URL,
   @ExternalLink; in braces, so that the words around it join it *)
PROCEDURE Link(l: A.LinkInl): L.Doc;
  VAR d, contents: L.Doc;
BEGIN
  afterWord := FALSE;
  contents := Inlines(l.content);
  afterWord := FALSE;
  IF inTitle THEN RETURN contents END;
  IF (Len(l.url) > 1) & (Ropes.Fetch(l.url, 0) = "#") THEN
    d := L.Cat(Tag(Ropes.Substring(l.url, 1, Len(l.url) - 1)), Lit(" @CrossLink { "))
  ELSE
    d := L.Cat(Tag(l.url), Lit(" @ExternalLink { "))
  END;
  RETURN L.Cat3(L.Cat(Lit("{"), d), contents, Lit(" }}"))
END Link;

(* A note: @FootNote, its blocks in it; in a section's title, held for
   the first paragraph of the section *)
PROCEDURE Note(n: A.NoteInl): L.Doc;
  VAR s, contents: L.Doc; wasFirst, wasTitle, wasAfter: BOOLEAN; wasHeld: L.Doc;
BEGIN
  wasFirst := first; wasTitle := inTitle; wasHeld := held; wasAfter := afterWord;
  first := TRUE; inTitle := FALSE; held := NIL;
  contents := Blocks(n.blocks);
  IF held # NIL THEN contents := Above(contents, held) END;
  first := wasFirst; inTitle := wasTitle; held := wasHeld;
  IF inTitle THEN
    Hold(Above(L.Cat(Lit("@FootNote {"), L.Cr()), L.Cat3(contents, L.Cr(), Lit("}"))));
    afterWord := wasAfter;
    RETURN NIL
  END;
  s := Sym("@FootNote");
  RETURN L.Cat3(L.Cat3(s, Lit(" {"), L.Cr()), contents, L.Cat(L.Cr(), Lit("}")))
END Note;

(* A span: its content, after a target for its id *)
PROCEDURE Span(s: A.SpanInl): L.Doc;
  VAR id: Rope; d: L.Doc;
BEGIN
  id := AttrId(s.attr); d := NIL;
  IF ~inTitle & (Len(id) > 0) THEN d := L.Cat(Sym(""), Mark(id)) END;
  RETURN L.Cat(d, Inlines(s.content))
END Span;

(* An image: @IncludeGraphic, scaled to its width if it has an
   absolute one (in points); a relative width, or a height, is not
   written (decision 108). In braces, so that it joins the words
   around it as an image does. *)
PROCEDURE Image(l: A.LinkInl): L.Doc;
  VAR d: L.Doc; p: LONGREAL;
BEGIN
  afterWord := FALSE;
  d := L.Cat(Lit("@IncludeGraphic "), Tag(l.url));
  IF Ro.Points(l.attr, "width", p) & (p > 0) THEN
    d := L.Cat(L.Literal(CatS(Sh.Fixed(p, 1), "p @Wide @Scale ")), d)
  END;
  RETURN L.Cat3(Lit("{"), d, Lit("}"))
END Image;

PROCEDURE Inline(i: A.Inline): L.Doc;
  VAR m: A.MathInl;
BEGIN
  CASE i.kind OF
    A.Str: RETURN StrDoc(i(A.StrInl).text)
  | A.Emph: RETURN WithSym("@I", i(A.ContInl).content)
  | A.Underline: RETURN WithSym("@Underline", i(A.ContInl).content)
  | A.Strong: RETURN WithSym("@B", i(A.ContInl).content)
  | A.Strikeout: RETURN Inlines(i(A.ContInl).content) (* Lout has none *)
  | A.Superscript: RETURN Script("@Sup", i(A.ContInl).content)
  | A.Subscript: RETURN Script("@Sub", i(A.ContInl).content)
  | A.SmallCaps: RETURN WithSym("@S", i(A.ContInl).content)
  | A.Quoted:
    IF i(A.QuotedInl).quote = A.SingleQuote THEN
      RETURN Quoted(lsq, rsq, i(A.ContInl).content)
    END;
    RETURN Quoted(ldq, rdq, i(A.ContInl).content)
  | A.Cite: RETURN Inlines(i(A.ContInl).content)
  | A.Span: RETURN Span(i(A.SpanInl))
  | A.Code: RETURN Code(i(A.CodeInl).attr, i(A.CodeInl).text)
  | A.Space: afterWord := FALSE; RETURN L.Space()
  | A.SoftBreak:
    afterWord := FALSE;
    IF ~inTitle & preserve THEN RETURN L.Cr() END;
    RETURN L.Space()
  | A.LineBreak:
    afterWord := FALSE;
    IF inTitle THEN RETURN L.Space() END;
    RETURN L.Cat3(L.Cr(), Lit("@LLP"), L.Cr())
  | A.Math: (* as text, as the ms writer writes it (decision 94) *)
    m := i(A.MathInl);
    IF m.math = A.InlineMath THEN RETURN StrDoc(CatS(Ropes.Cat(R("$"), m.text), "$")) END;
    RETURN StrDoc(CatS(Ropes.Cat(R("$$"), m.text), "$$"))
  | A.RawInline:
    IF Eq(i(A.RawInl).format, "lout") THEN
      afterWord := TRUE;
      RETURN L.Literal(i(A.RawInl).text)
    END;
    RETURN NIL
  | A.Link: RETURN Link(i(A.LinkInl))
  | A.Image: RETURN Image(i(A.LinkInl))
  | A.Note: RETURN Note(i(A.NoteInl))
  END
END Inline;

PROCEDURE Inlines(i: A.Inline): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := NIL;
  WHILE i # NIL DO d := L.Cat(d, Inline(i)); i := i.next END;
  RETURN d
END Inlines;

(* Blocks *)

(* The paragraph symbol sep, unless the block is a container's first *)
PROCEDURE Sep(sep: ARRAY OF CHAR): L.Doc;
BEGIN
  IF first THEN first := FALSE; RETURN NIL END;
  RETURN Lit(sep)
END Sep;

(* What is held, before a block that is not a paragraph: on a line of
   its own, so at the end of what comes before it; @PageMark takes no
   room, and a note's number follows the text before it *)
PROCEDURE Flush(): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := held; held := NIL;
  RETURN d
END Flush;

(* A paragraph of the inlines i, after the symbol sep, with what is
   held at its start *)
PROCEDURE Para(sep: ARRAY OF CHAR; i: A.Inline): L.Doc;
  VAR pre, d: L.Doc;
BEGIN
  pre := Sep(sep);
  afterWord := FALSE; d := NIL;
  IF held # NIL THEN d := held; held := NIL END;
  RETURN Above(pre, L.Cat(d, Inlines(i)))
END Para;

(* A display: what the symbol name, one of Lout's raw displays, which
   have no gaps of their own, begins, after @DP unless it is a
   container's first *)
PROCEDURE Display(name: ARRAY OF CHAR): L.Doc;
BEGIN
  RETURN Above(Sep("@DP"), Lit(name))
END Display;

(* The blocks bs as a container's, with the container's symbol open
   before and close after, all of them on lines of their own when
   apart *)
PROCEDURE Container(open: L.Doc; bs: A.Block; close: ARRAY OF CHAR): L.Doc;
  VAR d: L.Doc; wasFirst: BOOLEAN; wasHeld: L.Doc;
BEGIN
  wasFirst := first; wasHeld := held;
  first := TRUE; held := NIL;
  d := Blocks(bs);
  IF held # NIL THEN d := Above(d, held) END;
  first := wasFirst; held := wasHeld;
  afterWord := FALSE;
  IF d = NIL THEN RETURN L.Cat(open, Lit(close)) END;
  RETURN L.Cat3(open, d, Lit(close))
END Container;

(* The style of a display heading at the depth n, from 1 *)
PROCEDURE HeadingSym(n: INTEGER; VAR name: ARRAY OF CHAR);
BEGIN
  CASE n OF
    1: COPY("@BI", name)
  | 2: COPY("@B", name)
  | 3: COPY("@I", name)
  ELSE COPY("@S", name)
  END
END HeadingSym;

(* A display heading with the inlines i, in the style of the depth n,
   from 1, with a target for the id *)
PROCEDURE DisplayHeading(n: INTEGER; id: Rope; i: A.Inline): L.Doc;
  VAR d: L.Doc; name: Name; was: BOOLEAN;
BEGIN
  HeadingSym(n, name);
  d := Sep("@DP");
  was := inTitle; inTitle := TRUE;
  afterWord := FALSE;
  d := Above(d, WithSym(name, i));
  inTitle := was;
  IF Len(id) > 0 THEN d := L.Cat3(d, L.Space(), Mark(id)) END;
  RETURN d
END DisplayHeading;

(* A line block: its lines, each kept, in a display *)
PROCEDURE LineBlock(l: A.InlineList): L.Doc;
  VAR d, line: L.Doc;
BEGIN
  d := Above(Flush(), Display("@RawLeftDisplay lines @Break {"));
  WHILE l # NIL DO
    afterWord := FALSE;
    inLines := TRUE;
    line := L.NoWrap(Inlines(l.inlines));
    inLines := FALSE;
    IF line = NIL THEN line := L.BlankLine() END;
    d := Above(d, line); l := l.next
  END;
  afterWord := FALSE;
  RETURN Above(d, Lit("}"))
END LineBlock;

(* A code block: its lines in @F, kept, in an indented display, until
   Phase 31.3; of the class eq, @Eq notation, written as it is, in a
   centred display (decision 94) *)
(* The symbol of Lout's program package for the classes of attr, the
   first that names one, in sym; "" if none does *)
PROCEDURE Package(attr: A.Attr; VAR sym: ARRAY OF CHAR);
  VAR p: A.StrList; s: ARRAY 16 OF CHAR;
BEGIN
  sym[0] := 0X;
  IF attr # NIL THEN p := attr.classes ELSE p := NIL END;
  WHILE (p # NIL) & (sym[0] = 0X) DO
    IF Len(p.s) < LEN(s) THEN
      Ropes.ToString(p.s, s);
      IF (s = "c") OR (s = "cpp") THEN COPY("@CP", sym)
      ELSIF s = "eiffel" THEN COPY("@Eiffel", sym)
      ELSIF s = "blue" THEN COPY("@Blue", sym)
      ELSIF s = "python" THEN COPY("@Python", sym)
      ELSIF s = "perl" THEN COPY("@Perl", sym)
      ELSIF s = "java" THEN COPY("@Java", sym)
      ELSIF (s = "javascript") OR (s = "js") THEN COPY("@JavaScript", sym)
      ELSIF s = "haskell" THEN COPY("@Haskell", sym)
      ELSIF s = "tcl" THEN COPY("@Tcl", sym)
      ELSIF s = "rsl" THEN COPY("@RSL", sym)
      ELSIF s = "ruby" THEN COPY("@Ruby", sym)
      ELSIF s = "ada" THEN COPY("@Ada", sym)
      ELSIF (s = "oberon") OR (s = "oberon2") THEN COPY("@Oberon", sym)
      END
    END;
    p := p.next
  END
END Package;

(* Whether the text t holds "@End", which would end a package's
   @Begin ... @End too soon *)
PROCEDURE HasEnd(t: Rope): BOOLEAN;
  VAR k, n: LONGINT;
BEGIN
  n := Len(t) - 3; k := 0;
  WHILE (k < n) & ~((Ropes.Fetch(t, k) = "@") & (Ropes.Fetch(t, k + 1) = "E")
      & (Ropes.Fetch(t, k + 2) = "n") & (Ropes.Fetch(t, k + 3) = "d")) DO
    INC(k)
  END;
  RETURN k < n
END HasEnd;

(* A code block, in an indented display: a block of the class eq as
   @Eq (decision 94); under lout-code: packages, in a style other than
   none, and with a class Lout's program packages know, that package's
   symbol, style fixed for mono and varying for proportional, with
   straight quotes (decision 83); otherwise in lines @Break, in @F for
   the styles none and mono, or in the body's font for proportional,
   aligned as --code-align says, with podoc's own highlighting *)
PROCEDURE CodeBlock(c: A.CodeBlk): L.Doc;
  VAR d: L.Doc; text, body: Rope; n: LONGINT; lang: PdCode.Language; style: INTEGER;
    sym: Name; open: ARRAY 128 OF CHAR;
BEGIN
  HoldId(AttrId(c.attr));
  text := c.text; n := Len(text);
  IF (n > 0) & (Ropes.Fetch(text, n - 1) = 0AX) THEN text := Ropes.Substring(text, 0, n - 1) END;
  IF A.HasClass(c.attr, "eq") THEN
    d := Above(Flush(), Display("@RawCentredDisplay @Eq {"));
    RETURN Above3(d, L.Literal(text), Lit("}"))
  END;
  style := Sh.CodeStyle(c.attr, lang);
  IF style = Sh.CodeNone THEN lang := NIL END;
  sym := "";
  IF packages & (style # Sh.CodeNone) & ~HasEnd(text) THEN Package(c.attr, sym) END;
  IF sym # "" THEN
    open := "@RawIndentedDisplay "; PdRun.Append(open, sym);
    IF style = Sh.CodeMono THEN PdRun.Append(open, " style { fixed }")
    ELSE PdRun.Append(open, " style { varying }")
    END;
    PdRun.Append(open, " straightquotes { Yes } @Begin");
    d := Above(Flush(), Display(open));
    open := "@End "; PdRun.Append(open, sym);
    RETURN Above3(d, L.Literal(text), Lit(open))
  END;
  IF style # Sh.CodeProportional THEN
    open := "@RawIndentedDisplay @F lines @Break {"; body := Highlight(text, lang)
  ELSE
    open := "@RawIndentedDisplay lines @Break {";
    IF Sh.codeAlign = PdCodeAlign.None THEN body := Highlight(text, lang)
    ELSE body := AlignedCode(text, lang)
    END
  END;
  d := Above(Flush(), Display(open));
  RETURN Above3(d, L.Literal(body), Lit("}"))
END CodeBlock;

(* Lists *)

(* A list's symbol, @name, or @Rawname, with no gap before it, when it
   is a container's first, where a gap would put it below the item's
   tag *)
PROCEDURE ListSym(name: ARRAY OF CHAR): Rope;
  VAR s: Rope;
BEGIN
  IF first THEN first := FALSE; s := R("@Raw") ELSE s := R("@") END;
  RETURN CatS(s, name)
END ListSym;

(* The items of a list, each its item symbol name and its blocks in
   braces, then @EndList *)
PROCEDURE Items(it: A.BlockList): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := NIL;
  WHILE it # NIL DO
    d := Above(d, Container(Lit("@ListItem { "), it.blocks, " }"));
    it := it.next
  END;
  RETURN Above(d, Lit("@RawEndList"))
END Items;

(* An ordered list: Lout's list of its style and delimiter, with its
   start *)
PROCEDURE OrderedList(l: A.OrderedBlk): L.Doc;
  VAR kind, type: Name; s: Rope; d: L.Doc;
BEGIN
  CASE l.style OF
    A.LowerAlpha: kind := "Alpha"; type := "@Alpha&&num"
  | A.UpperAlpha: kind := "UCAlpha"; type := "@UCAlpha&&num"
  | A.LowerRoman: kind := "Roman"; type := "@Roman&&num"
  | A.UpperRoman: kind := "UCRoman"; type := "@UCRoman&&num"
  ELSE kind := "Numbered"; type := ""
  END;
  IF l.delim = A.OneParen THEN
    s := ListSym("List");
    IF type # "" THEN s := CatS(CatS(CatS(s, " type { "), type), " }") END;
    s := CatS(s, " style { num) }")
  ELSE
    IF l.delim = A.TwoParens THEN s := ListSym("Paren") ELSE s := ListSym("") END;
    s := CatS(CatS(s, kind), "List")
  END;
  IF l.start # 1 THEN s := CatS(Ropes.Cat(CatS(s, " start { "), Sh.IntRope(l.start)), " }") END;
  RETURN Above3(Flush(), L.Literal(s), Items(l.items))
END OrderedList;

(* A definition list: @TaggedList, each term in bold, its definitions
   after it *)
PROCEDURE DefList(l: A.DefListBlk): L.Doc;
  VAR it: A.DefItem; def: A.BlockList; d, defs: L.Doc;
    wasFirst: BOOLEAN; wasHeld: L.Doc;
BEGIN
  d := Above(Flush(), L.Literal(ListSym("TaggedList")));
  it := l.items;
  WHILE it # NIL DO
    afterWord := FALSE;
    d := Above(d, L.Cat3(Lit("@DropTagItem { "), WithSym("@B", it.term),
      Lit(" } { ")));
    (* the definitions' blocks, as one container's *)
    wasFirst := first; wasHeld := held;
    first := TRUE; held := NIL; defs := NIL; def := it.defs;
    WHILE def # NIL DO
      defs := Above(defs, Blocks(def.blocks)); def := def.next
    END;
    IF held # NIL THEN defs := Above(defs, held) END;
    first := wasFirst; held := wasHeld; afterWord := FALSE;
    d := L.Cat3(d, defs, Lit(" }"));
    it := it.next
  END;
  RETURN Above(d, Lit("@RawEndList"))
END DefList;

(* Tables *)

(* The name of the cell in the column k, from 0: A to Z *)
PROCEDURE CellName(k: LONGINT): Rope;
BEGIN
  RETURN Ropes.FromChar(CHR(ORD("A") + k))
END CellName;

(* A table's row r, of n columns: @Row, in bold if head, with its
   format, then its cells' contents; the cells with a rule below them
   if rule. Each format ends with an empty column, so that the last
   does not stretch to the full width, unless there are 26. *)
PROCEDURE Row(r: A.Row; n: LONGINT; VAR aligns: ARRAY OF INTEGER;
  VAR sp: Spans; head, rule: BOOLEAN): L.Doc;
  VAR fmt: Rope; cells: L.Doc; c: A.Cell; k, j, cs, rs: LONGINT; align: INTEGER;
BEGIN
  IF head THEN fmt := R("@Row font { Bold } format { ") ELSE fmt := R("@Row format { ") END;
  cells := NIL; c := r.cells; k := 0;
  WHILE k < n DO
    IF k > 0 THEN fmt := CatS(fmt, " | ") END;
    IF sp.rows[k] > 0 THEN
      IF ~sp.after[k] THEN fmt := CatS(fmt, "@VSpan") END;
      DEC(sp.rows[k]); INC(k)
    ELSIF c = NIL THEN (* a row short of cells *)
      fmt := Ropes.Cat(CatS(fmt, "@Cell "), CellName(k)); INC(k)
    ELSE
      cs := c.colSpan; IF cs < 1 THEN cs := 1 END;
      IF cs > n - k THEN cs := n - k END;
      rs := c.rowSpan; IF rs < 1 THEN rs := 1 END;
      IF (cs > 1) & (rs > 1) THEN fmt := CatS(fmt, "@StartHVSpan ")
      ELSIF cs > 1 THEN fmt := CatS(fmt, "@StartHSpan ")
      ELSIF rs > 1 THEN fmt := CatS(fmt, "@StartVSpan ")
      END;
      align := c.align;
      IF align = A.AlignDefault THEN align := aligns[k] END;
      CASE align OF
        A.AlignRight: fmt := CatS(fmt, "@Cell indent { right } ")
      | A.AlignCenter: fmt := CatS(fmt, "@Cell indent { ctr } ")
      ELSE fmt := CatS(fmt, "@Cell ")
      END;
      IF rule THEN fmt := CatS(fmt, "rulebelow { yes } ") END;
      fmt := Ropes.Cat(fmt, CellName(k));
      IF c.blocks # NIL THEN
        cells := Above(cells, Container(L.Literal(CatS(CellName(k), " { ")), c.blocks, " }"))
      END;
      FOR j := 0 TO cs - 1 DO
        IF j > 0 THEN fmt := CatS(fmt, " | @HSpan") END;
        sp.rows[k + j] := rs - 1; sp.after[k + j] := j > 0
      END;
      INC(k, cs); c := c.next
    END
  END;
  IF n < MaxCols THEN fmt := Ropes.Cat(CatS(fmt, " | @Cell "), CellName(n)) END;
  RETURN Above(L.Literal(CatS(fmt, " }")), cells)
END Row;

(* The rows r, as Row writes them; the last with a rule below if rule *)
PROCEDURE Rows(r: A.Row; n: LONGINT; VAR aligns: ARRAY OF INTEGER;
  VAR sp: Spans; head, rule: BOOLEAN): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := NIL;
  WHILE r # NIL DO
    d := Above(d, Row(r, n, aligns, sp, head, rule & (r.next = NIL)));
    r := r.next
  END;
  RETURN d
END Rows;

(* Whether the rows r have a cell with something in it *)
PROCEDURE Filled(r: A.Row): BOOLEAN;
  VAR c: A.Cell;
BEGIN
  WHILE r # NIL DO
    c := r.cells;
    WHILE c # NIL DO
      IF c.blocks # NIL THEN RETURN TRUE END;
      c := c.next
    END;
    r := r.next
  END;
  RETURN FALSE
END Filled;

(* A table: its caption as a paragraph, then @Tbl after @DP; its head,
   unless it is empty, and each body's head in bold, the head with a
   rule below it; its first 26 columns (decision 109) *)
PROCEDURE Table(t: A.TableBlk): L.Doc;
  VAR il: A.Inlines; d, rows: L.Doc; cs: A.ColSpec; b: A.TableBody;
    n, k: LONGINT; aligns: ARRAY MaxCols OF INTEGER; sp: Spans;
BEGIN
  n := 0; cs := t.colSpecs;
  WHILE cs # NIL DO
    IF n < MaxCols THEN aligns[n] := cs.align END;
    INC(n); cs := cs.next
  END;
  IF n > MaxCols THEN
    PdIO.Warn("lout: a table of more than 26 columns: those after the 26th are left out");
    n := MaxCols
  END;
  FOR k := 0 TO MaxCols - 1 DO sp.rows[k] := 0; sp.after[k] := FALSE END;
  HoldId(AttrId(t.attr));
  A.InitInlines(il);
  Sh.BlocksToInlines(il, t.caption.blocks);
  IF il.first # NIL THEN d := Para("@PP", il.first) ELSE d := Flush() END;
  IF n = 0 THEN RETURN d END;
  d := Above(d, Display("@Tbl {"));
  rows := NIL;
  IF Filled(t.head.rows) THEN
    rows := Rows(t.head.rows, n, aligns, sp, TRUE, TRUE)
  END;
  b := t.bodies;
  WHILE b # NIL DO
    rows := Above(rows, Rows(b.head, n, aligns, sp, TRUE, FALSE));
    rows := Above(rows, Rows(b.body, n, aligns, sp, FALSE, FALSE));
    b := b.next
  END;
  rows := Above(rows, Rows(t.foot.rows, n, aligns, sp, FALSE, FALSE));
  afterWord := FALSE;
  RETURN Above3(d, rows, Lit("}"))
END Table;

(* Figures *)

(* A figure: if it is one image, as ms writes it, a centred display of
   the image with its caption centred below it, or with
   lout-figure-location polout's @Figure at that @Location, numbered
   (decision 84); otherwise its blocks *)
PROCEDURE Figure(f: A.FigureBlk): L.Doc;
  VAR b: A.Block; i: A.Inline; il: A.Inlines; id: Rope; d, capt: L.Doc;
BEGIN
  b := f.blocks; i := NIL; id := AttrId(f.attr);
  IF (b # NIL) & (b.next = NIL) & ((b.kind = A.Plain) OR (b.kind = A.Para)) THEN
    i := b(A.InlinesBlk).inlines
  END;
  IF (i = NIL) OR (i.next # NIL) OR (i.kind # A.Image) THEN
    HoldId(id);
    RETURN Blocks(b)
  END;
  A.InitInlines(il);
  Sh.BlocksToInlines(il, f.caption.blocks);
  afterWord := FALSE; capt := Inlines(il.first); afterWord := FALSE;
  d := Flush();
  IF figLoc # "" THEN
    d := Above(d, Lit("@Figure"));
    d := Above(d, L.Cat3(Lit("  @Location { "), Lit(figLoc), Lit(" }")));
    IF Len(id) > 0 THEN d := Above(d, L.Cat3(Lit("  @Tag { "), Tag(id), Lit(" }"))) END;
    IF capt # NIL THEN d := Above(d, L.Cat3(Lit("  @Caption { "), capt, Lit(" }"))) END;
    RETURN Above3(d, Lit("@Begin"), Above(Image(i(A.LinkInl)), Lit("@End @Figure")))
  END;
  d := Above(d, L.Cat3(Display("@RawCentredDisplay"), L.Space(), Image(i(A.LinkInl))));
  IF Len(id) > 0 THEN capt := L.Cat3(Mark(id), L.Space(), capt) END;
  IF capt # NIL THEN
    d := Above(d, Display("@RawCentredDisplay { cragged nohyphen } @Break {"));
    d := Above3(d, capt, Lit("}"))
  END;
  afterWord := FALSE;
  RETURN d
END Figure;

(* Whether the blocks b hold a heading, not in a container *)
PROCEDURE HasHeading(b: A.Block): BOOLEAN;
BEGIN
  WHILE b # NIL DO
    IF b.kind = A.Header THEN RETURN TRUE END;
    IF (b.kind = A.Div) & HasHeading(b(A.DivBlk).blocks) THEN RETURN TRUE END;
    b := b.next
  END;
  RETURN FALSE
END HasHeading;

PROCEDURE Block(b: A.Block): L.Doc;
  VAR h: A.HeaderBlk; r: A.RawBlk; n: LONGINT; d: L.Doc;
BEGIN
  CASE b.kind OF
    A.Plain: RETURN Para("@LP", b(A.InlinesBlk).inlines)
  | A.Para: RETURN Para("@PP", b(A.InlinesBlk).inlines)
  | A.LineBlock: RETURN LineBlock(b(A.LineBlk).lines)
  | A.CodeBlock: RETURN CodeBlock(b(A.CodeBlk))
  | A.RawBlock:
    r := b(A.RawBlk);
    IF ~Eq(r.format, "lout") THEN RETURN NIL END;
    d := Above(Flush(), L.Literal(r.text));
    (* what follows a raw block that opens a brace is the first in it *)
    n := Len(r.text);
    WHILE (n > 0) & (Ropes.Fetch(r.text, n - 1) <= " ") DO DEC(n) END;
    first := (n > 0) & (Ropes.Fetch(r.text, n - 1) = "{");
    afterWord := FALSE;
    RETURN d
  | A.BlockQuote:
    d := Above(Flush(), Display("@RawQuotedDisplay"));
    RETURN L.Cat(d, Container(Lit(" { "), b(A.BlocksBlk).blocks, " }"))
  | A.OrderedList: RETURN OrderedList(b(A.OrderedBlk))
  | A.BulletList:
    d := Above(Flush(), L.Literal(ListSym("BulletList")));
    RETURN Above(d, Items(b(A.ListBlk).items))
  | A.DefinitionList: RETURN DefList(b(A.DefListBlk))
  | A.Header:
    h := b(A.HeaderBlk);
    IF h.level > 3 THEN n := h.level - 3 ELSE n := 1 END;
    RETURN DisplayHeading(SHORT(n), AttrId(h.attr), h.inlines)
  | A.HorizontalRule: RETURN Above(Flush(), Display("@FullWidthRule"))
  | A.Table: RETURN Table(b(A.TableBlk))
  | A.Figure: RETURN Figure(b(A.FigureBlk))
  | A.Div:
    HoldId(AttrId(b(A.DivBlk).attr));
    RETURN Blocks(b(A.DivBlk).blocks)
  END
END Block;

PROCEDURE Blocks(b: A.Block): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := NIL;
  WHILE b # NIL DO d := Above(d, Block(b)); b := b.next END;
  RETURN d
END Blocks;

(* Sections *)

(* The names of the sections at the depth n: the list's begin, the
   section's, and the list's end *)
PROCEDURE SectionNames(n: INTEGER; VAR begin, section, end: ARRAY OF CHAR);
BEGIN
  CASE n OF
    1: COPY("@BeginSections", begin); COPY("@Section", section); COPY("@EndSections", end)
  | 2: COPY("@BeginSubSections", begin); COPY("@SubSection", section); COPY("@EndSubSections", end)
  | 3: COPY("@BeginSubSubSections", begin); COPY("@SubSubSection", section); COPY("@EndSubSubSections", end)
  END
END SectionNames;

(* Closes the innermost open section, and the list of sections inside
   it, if one is open *)
PROCEDURE CloseSection(): L.Doc;
  VAR d: L.Doc; begin, section, end: Name;
BEGIN
  d := NIL;
  IF (depth < 3) & listOpen[depth + 1] THEN
    SectionNames(depth + 1, begin, section, end);
    d := Lit(end); listOpen[depth + 1] := FALSE
  END;
  IF depth <= 3 THEN
    SectionNames(depth, begin, section, end);
    d := Above(d, L.Cat(Lit("@End "), Lit(section)))
  END;
  DEC(depth);
  RETURN d
END CloseSection;

(* A heading at the top level: the sections it ends closed, and a
   section opened at its depth; deeper than the third, a display
   heading *)
PROCEDURE Heading(h: A.HeaderBlk): L.Doc;
  VAR d, title: L.Doc; begin, section, end: Name; id: Rope;
BEGIN
  d := NIL;
  WHILE (depth > 0) & (levels[depth] >= h.level) DO d := Above(d, CloseSection()) END;
  IF depth < MaxDepth - 1 THEN INC(depth) END;
  levels[depth] := h.level;
  id := AttrId(h.attr);
  IF depth > 3 THEN RETURN Above(d, DisplayHeading(depth - 3, id, h.inlines)) END;
  SectionNames(depth, begin, section, end);
  IF ~listOpen[depth] THEN d := Above(d, Lit(begin)); listOpen[depth] := TRUE END;
  inTitle := TRUE; afterWord := FALSE;
  title := Inlines(h.inlines);
  inTitle := FALSE; afterWord := FALSE;
  d := Above3(d, Lit(section), L.Cat3(Lit("@Title { "), title, Lit(" }")));
  IF Len(id) > 0 THEN d := Above(d, L.Cat3(Lit("@Tag { "), Tag(id), Lit(" }"))) END;
  IF A.HasClass(h.attr, "unnumbered") THEN d := Above(d, Lit("@BypassNumber {}")) END;
  first := FALSE;
  RETURN Above(d, Lit("@Begin"))
END Heading;

(* A block at the top level: a heading as a section, and a Div with
   headings in it, but not a box or a keep, as its blocks at the top
   level *)
PROCEDURE TopBlock(b: A.Block): L.Doc;
  VAR a: A.Attr; d: L.Doc;
BEGIN
  IF b.kind = A.Header THEN RETURN Heading(b(A.HeaderBlk)) END;
  IF b.kind = A.Div THEN
    a := b(A.DivBlk).attr;
    IF ~A.HasClass(a, "box") & ~A.HasClass(a, "keep") & HasHeading(b(A.DivBlk).blocks) THEN
      HoldId(AttrId(a));
      d := NIL; b := b(A.DivBlk).blocks;
      WHILE b # NIL DO d := Above(d, TopBlock(b)); b := b.next END;
      RETURN d
    END
  END;
  RETURN Block(b)
END TopBlock;

(* What is held, and the sections still open, closed, at the end *)
PROCEDURE CloseAll(): L.Doc;
  VAR d: L.Doc;
BEGIN
  d := Flush();
  WHILE depth > 0 DO d := Above(d, CloseSection()) END;
  IF listOpen[1] THEN d := Above(d, Lit("@EndSections")); listOpen[1] := FALSE END;
  RETURN d
END CloseAll;

(* The writer *)

PROCEDURE Reset;
  VAR k: INTEGER;
BEGIN
  afterWord := FALSE; first := FALSE; inTitle := FALSE; inLines := FALSE;
  held := NIL;
  depth := 0; figLoc := ""; packages := FALSE; codeColumn := 500; codeGap := 1000;
  FOR k := 0 TO MaxDepth - 1 DO levels[k] := 0; listOpen[k] := FALSE END
END Reset;

(* The blocks b as Lout, for the template's metadata *)
PROCEDURE BlockDoc*(b: A.Block): L.Doc;
  VAR d: L.Doc; wasFirst: BOOLEAN; wasHeld: L.Doc;
BEGIN
  wasFirst := first; wasHeld := held;
  first := TRUE; held := NIL;
  d := Blocks(b);
  IF held # NIL THEN d := Above(d, held) END;
  first := wasFirst; held := wasHeld;
  RETURN d
END BlockDoc;

(* The inlines i as Lout, for the template's metadata *)
PROCEDURE InlineDoc*(i: A.Inline): L.Doc;
BEGIN
  afterWord := FALSE;
  RETURN L.Chomp(Inlines(i))
END InlineDoc;

(* Sets the writer's options: whether soft breaks are kept as new lines
   (--wrap=preserve) *)
PROCEDURE SetOptions*(preserveBreaks: BOOLEAN);
BEGIN
  preserve := preserveBreaks
END SetOptions;

(* Sets the width lines are wrapped at (--columns under --wrap=auto),
   0 for none *)
PROCEDURE SetWidth*(w: LONGINT);
BEGIN
  width := w
END SetWidth;

(* Sets figLoc from the setting lout-figure-location of the document
   doc, the variable or the metadata field: one of @Figure's locations,
   or "" for figures in place; another value is warned about *)
PROCEDURE FigureLocation(doc: A.Doc);
  VAR s: ARRAY 64 OF CHAR; m: ARRAY 160 OF CHAR;
BEGIN
  PdDiagram.Setting(doc, "lout-figure-location", s);
  IF (s = "PageTop") OR (s = "EvenPageTop") OR (s = "FullPage") OR (s = "EvenFullPage")
     OR (s = "PageFoot") OR (s = "ColTop") OR (s = "ColFoot") OR (s = "ColEnd")
     OR (s = "Display") OR (s = "AfterLine") OR (s = "TryAfterLine") OR (s = "Raw") THEN
    COPY(s, figLoc)
  ELSE
    figLoc := "";
    IF s # "" THEN
      m := "lout-figure-location: "; PdRun.Append(m, s);
      PdRun.Append(m, " is not a location of @Figure; figures are written in place");
      PdIO.Warn(m)
    END
  END
END FigureLocation;

(* The setting key of the document doc, a plain number, in thousandths;
   default if it is not set, or, with a warning, not a number *)
PROCEDURE Measure(doc: A.Doc; key: ARRAY OF CHAR; default: LONGINT): LONGINT;
  VAR s: ARRAY 32 OF CHAR; m: ARRAY 160 OF CHAR; k, v, d: LONGINT; ok, point: BOOLEAN;
BEGIN
  PdDiagram.Setting(doc, key, s);
  IF s = "" THEN RETURN default END;
  v := 0; d := 1000; k := 0; point := FALSE; ok := TRUE;
  WHILE ok & (k < LEN(s)) & (s[k] # 0X) DO
    IF (s[k] >= "0") & (s[k] <= "9") THEN
      IF ~point THEN ok := v < 1000000; v := v * 10 + 1000 * (ORD(s[k]) - ORD("0"))
      ELSE d := d DIV 10; v := v + d * (ORD(s[k]) - ORD("0"))
      END
    ELSIF (s[k] = ".") & ~point THEN point := TRUE
    ELSE ok := FALSE
    END;
    INC(k)
  END;
  IF ok & ((k > 1) OR ~point) THEN RETURN v END;
  COPY(key, m); PdRun.Append(m, ": "); PdRun.Append(m, s);
  PdRun.Append(m, " is not a number; ignored");
  PdIO.Warn(m);
  RETURN default
END Measure;

(* Sets packages, codeColumn and codeGap from the settings lout-code,
   code-column and code-gap of the document doc, the variables or the
   metadata fields *)
PROCEDURE CodeSettings(doc: A.Doc);
  VAR s: ARRAY 64 OF CHAR; m: ARRAY 160 OF CHAR;
BEGIN
  PdDiagram.Setting(doc, "lout-code", s);
  packages := s = "packages";
  IF ~packages & (s # "") THEN
    m := "lout-code: "; PdRun.Append(m, s);
    PdRun.Append(m, " is not packages; podoc's own highlighting is used");
    PdIO.Warn(m)
  END;
  codeColumn := Measure(doc, "code-column", 500);
  codeGap := Measure(doc, "code-gap", 1000)
END CodeSettings;

(* Writes the document doc as Lout: its body, or, if tmpl is not NIL,
   the template filled in. The body is written a block at a time,
   unless the template uses it more than once. *)
PROCEDURE WriteDoc*(doc: A.Doc; tmpl: T.Template);
  VAR ctx: T.Value; main: L.Doc; b: A.Block; slot: T.Template;
BEGIN
  Reset;
  FigureLocation(doc); CodeSettings(doc); Sh.SetCodeStyle(doc.meta);
  IF tmpl = NIL THEN
    L.Open(width); b := doc.blocks;
    WHILE b # NIL DO L.PutAbove(TopBlock(b)); b := b.next END;
    L.PutAbove(CloseAll());
    L.Close; PdIO.WriteLn;
    RETURN
  END;
  ctx := C.Build(doc.meta, BlockDoc, InlineDoc);
  slot := NIL;
  IF ~T.Has(ctx, "body") THEN slot := T.Slot(tmpl, "body") END;
  IF slot = NIL THEN
    main := NIL; b := doc.blocks;
    WHILE b # NIL DO main := Above(main, TopBlock(b)); b := b.next END;
    main := Above(main, CloseAll());
    C.DefField(ctx, "body", T.NewSimple(main));
    L.Write(T.Render(tmpl, ctx), width);
    RETURN
  END;
  L.OpenWhole(width, FALSE);
  L.Put(T.RenderBefore(tmpl, slot, ctx));
  L.BeginSlot; b := doc.blocks;
  WHILE b # NIL DO L.PutAbove(TopBlock(b)); b := b.next END;
  L.PutAbove(CloseAll());
  L.EndSlot;
  L.Put(T.RenderAfter(slot, ctx));
  L.Close
END WriteDoc;

BEGIN
  preserve := FALSE; width := 0;
  ldq[0] := 0E2X; ldq[1] := 80X; ldq[2] := 9CX; ldq[3] := 0X;
  rdq[0] := 0E2X; rdq[1] := 80X; rdq[2] := 9DX; rdq[3] := 0X;
  lsq[0] := 0E2X; lsq[1] := 80X; lsq[2] := 98X; lsq[3] := 0X;
  rsq[0] := 0E2X; rsq[1] := 80X; rsq[2] := 99X; rsq[3] := 0X;
  Reset
END PdLout.
