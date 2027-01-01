MODULE PdXref;
(* PdXref: cross-references with a number, a title and a page (Phase
   40, decision 142), for the filter podoc-xref given with --filter
   (-F). podoc's own: pandoc has nothing like it.

   A reference is a Span with the class xref or xref-STYLE, or an rST
   role of that name, which the reader gives as such a Span if the
   document declares it and else as a Code with the attribute role. It
   names its target in the attribute to, or else in its text: all of it,
   or "text <target>". With to and a text, or with "text <target>",
   the reference is a link with that text; otherwise its style words it.

   A target is the identifier of a heading, a figure, a table, a Div or
   a Span, or, failing that, the exact text of a heading. A Div or a
   Span has no number or title, so it takes those of the section it is
   in, and keeps its own page; one that holds only a figure or a table,
   or starts with a heading, takes that one's. A missing target is a
   warning, and "??".

   A style is text with {kind}, {number}, {title} and {page} in it. The
   metadata map xref-styles adds styles and changes podoc's own:
   default (the class xref), number, title and page. A style's parts,
   between ", ", are left out when what they need is not there. A
   reference with no part left gives the title, or without one the
   page.

   For ConTeXt the reference is a Link that holds raw \ref commands, so
   PdConTeXt knows nothing of it. Whether a heading or a figure has a
   number is for the template to say, so ConTeXt finds out: a part with
   a number is in \PdXref{label}{with}{without}, defined in a raw block
   at the document's start. In a heading and in the metadata, which the
   template may set before that, podoc decides, by -N and the class
   unnumbered. \about is not used: for a Span's or a Div's \reference
   it stops ConTeXt with a Lua error.

   For HTML podoc knows the numbers: with -N, those PdHtml gives the
   headings, from the same MakeSections. There are no pages, so a part
   with {page} is left out.

   For Lout, PdLout says which headings and figures will have a number
   (MakePlan), and a part whose number is not there is left out. The
   number and the page are raw @NumberOf and @PageOf.

   For the other writers a reference is a link with the title as its
   text, or the reference's own text. *)

IMPORT Ropes, PdIO, R := PdRun, A := PdAst, Sh := PdShared, C := PdConTeXt, Lo := PdLout;

CONST
  MaxParts = 32; (* a style's parts; those after are left out *)

TYPE
  Rope = Ropes.Rope;

  Target = POINTER TO TargetDesc;
  TargetDesc = RECORD
    id: Rope; (* its identifier *)
    number, page: Rope; (* the ConTeXt references, or Lout tags, its number and page are from; NIL for no number *)
    kind: Rope; (* "section", "figure", ...; NIL if it is in no section *)
    title: A.Inline; (* a copy; NIL if it has none *)
    unnumbered: BOOLEAN; (* whether podoc takes it to have no number *)
    shown: Rope; (* for HTML, its number; NIL for none *)
    top: BOOLEAN; (* whether it is a heading that starts a section *)
    block: A.Block; (* the heading, figure or table it is, or NIL *)
    next: Target
  END;

  Style = POINTER TO StyleDesc;
  StyleDesc = RECORD
    name: Rope;
    text: A.Inline;
    next: Style
  END;

  Walker = POINTER TO WalkerDesc;
  WalkerDesc = RECORD (A.WalkerDesc) END;

VAR
  targets, lastTarget: Target;
  section: Target; (* Collect: the section being walked, or NIL *)
  numbers, lastNumber: A.StrList; (* for HTML, the numbers of the sections still to collect *)
  styles: Style;
  context: BOOLEAN; (* whether the writer is ConTeXt *)
  html: BOOLEAN; (* whether it is HTML *)
  lout: BOOLEAN; (* whether it is Lout *)
  plans: Lo.Plan; (* for Lout, what it makes of the headings still to collect *)
  numbered: BOOLEAN; (* -N *)
  topLevel: ARRAY 32 OF CHAR; (* --top-level-division *)
  early: BOOLEAN; (* whether \PdXref may not be defined yet *)
  macro: BOOLEAN; (* whether \PdXref was used *)

(* Warns with a, r and b *)
PROCEDURE Warn(a: ARRAY OF CHAR; r: Rope; b: ARRAY OF CHAR);
  VAR m: ARRAY 1024 OF CHAR; s: ARRAY 512 OF CHAR;
BEGIN
  COPY(a, m);
  IF Ropes.Length(r) >= LEN(s) THEN r := Ropes.Substring(r, 0, LEN(s) - 1) END;
  Ropes.ToString(r, s);
  R.Append(m, s); R.Append(m, b);
  PdIO.Warn(m)
END Warn;

(* r with its runs of blanks made one space, and none at its ends *)
PROCEDURE Squeeze(r: Rope): Rope;
BEGIN
  RETURN Ropes.Trim(Ropes.CollapseBlanks(r))
END Squeeze;

(* The words of r, as Strs and Spaces *)
PROCEDURE Words(r: Rope): A.Inline;
  VAR l: A.Inlines; i, n, start: LONGINT;
BEGIN
  A.InitInlines(l);
  r := Squeeze(r); n := Ropes.Length(r); start := 0;
  FOR i := 0 TO n DO
    IF (i = n) OR (Ropes.Fetch(r, i) = " ") THEN
      IF i > start THEN A.AddInline(l, A.NewStr(Ropes.Substring(r, start, i - start))) END;
      IF i < n THEN A.AddInline(l, A.NewSimple(A.Space)) END;
      start := i + 1
    END
  END;
  RETURN l.first
END Words;

(* The attributes of the span or code i, or NIL *)
PROCEDURE AttrOf(i: A.Inline): A.Attr;
BEGIN
  IF i.kind = A.Span THEN RETURN i(A.SpanInl).attr
  ELSIF i.kind = A.Code THEN RETURN i(A.CodeInl).attr
  END;
  RETURN NIL
END AttrOf;

(* Whether i is a reference, and its style: "default" for xref, what
   follows xref- for the others *)
PROCEDURE IsXref(i: A.Inline; VAR style: Rope): BOOLEAN;
  VAR a: A.Attr; c: A.StrList; found: BOOLEAN; r: Rope;

  PROCEDURE Named(s: Rope): BOOLEAN;
  BEGIN
    IF Ropes.EqualString(s, "xref") THEN style := A.S("default"); RETURN TRUE
    ELSIF Ropes.HasPrefix(s, "xref-") THEN
      style := Ropes.Substring(s, 5, Ropes.Length(s) - 5); RETURN TRUE
    END;
    RETURN FALSE
  END Named;

BEGIN
  a := AttrOf(i);
  IF a = NIL THEN RETURN FALSE END;
  IF i.kind = A.Code THEN
    r := A.GetKeyVal(a, "role", found);
    RETURN found & Named(r)
  END;
  c := a.classes;
  WHILE c # NIL DO
    IF Named(c.s) THEN RETURN TRUE END;
    c := c.next
  END;
  RETURN FALSE
END IsXref;

(* What the reference i names, and its own text, NIL if it has none *)
PROCEDURE Parse(i: A.Inline; VAR name: Rope; VAR own: A.Inline);
  VAR r: Rope; found: BOOLEAN; n, k: LONGINT;
BEGIN
  own := NIL;
  IF i.kind = A.Code THEN r := i(A.CodeInl).text
  ELSE r := Sh.Stringify(i(A.SpanInl).content)
  END;
  name := A.GetKeyVal(AttrOf(i), "to", found);
  IF found THEN
    IF Ropes.HasPrefix(name, "#") THEN name := Ropes.Substring(name, 1, Ropes.Length(name) - 1) END;
    IF ~Ropes.IsEmpty(Squeeze(r)) THEN
      IF i.kind = A.Code THEN own := Words(r) ELSE own := i(A.SpanInl).content END
    END
  ELSE
    name := Squeeze(r); n := Ropes.Length(name);
    IF (n > 2) & (Ropes.Fetch(name, n - 1) = ">") THEN
      k := Ropes.RIndexChar(name, "<", n);
      IF (k = 0) OR (k > 0) & (Ropes.Fetch(name, k - 1) = " ") THEN
        own := Words(Ropes.Substring(name, 0, k));
        name := Squeeze(Ropes.Substring(name, k + 1, n - k - 2))
      END
    END
  END
END Parse;

(* Targets *)

(* The writer's label for the identifier id *)
PROCEDURE Label(id: Rope): Rope;
BEGIN
  IF lout THEN RETURN id END;
  RETURN C.ToLabel(id)
END Label;

(* A new target of the identifier id, its number and page its own *)
PROCEDURE NewTarget(id: Rope; block: A.Block): Target;
  VAR t: Target;
BEGIN
  NEW(t); t.id := id; t.number := Label(id); t.page := t.number;
  t.kind := NIL; t.title := NIL; t.unnumbered := FALSE; t.block := block; t.next := NIL;
  t.shown := NIL; t.top := FALSE;
  IF targets = NIL THEN targets := t ELSE lastTarget.next := t END;
  lastTarget := t;
  RETURN t
END NewTarget;

(* Gives t what o has but for its identifier and page; nothing if o is
   NIL *)
PROCEDURE Take(t, o: Target);
BEGIN
  IF o = NIL THEN t.number := NIL; t.kind := NIL; t.title := NIL; t.unnumbered := TRUE; t.shown := NIL
  ELSE
    t.number := o.number; t.kind := o.kind; t.title := o.title; t.unnumbered := o.unnumbered;
    t.shown := o.shown
  END
END Take;

(* The target of the identifier name, or else the first heading whose
   text is name, or else NIL; with say, warns if another heading has
   the same text *)
PROCEDURE Lookup(name: Rope; say: BOOLEAN): Target;
  VAR t, found: Target;
BEGIN
  IF Ropes.IsEmpty(name) THEN RETURN NIL END;
  t := targets;
  WHILE t # NIL DO
    IF Ropes.Equal(t.id, name) THEN RETURN t END;
    t := t.next
  END;
  found := NIL; name := Squeeze(name); t := targets;
  WHILE t # NIL DO
    IF (t.block # NIL) & (t.block.kind = A.Header) & ~Ropes.IsEmpty(t.id)
        & Ropes.Equal(Squeeze(Sh.Stringify(t.title)), name) THEN
      IF found = NIL THEN found := t
      ELSE
        IF say THEN
          Warn("xref: more than one heading is '", name, "'; the first is taken")
        END;
        RETURN found
      END
    END;
    t := t.next
  END;
  RETURN found
END Lookup;

(* The last target made for the block b, or NIL *)
PROCEDURE OfBlock(b: A.Block): Target;
  VAR t, found: Target;
BEGIN
  t := targets; found := NIL;
  WHILE t # NIL DO IF t.block = b THEN found := t END; t := t.next END;
  RETURN found
END OfBlock;

(* Appends to numbers those of the sections in b, as MakeSections made
   them, in the order of their headings; NIL for one with none *)
PROCEDURE Number(b: A.Block);
  VAR s: A.StrList; found: BOOLEAN; r: Rope;
BEGIN
  WHILE b # NIL DO
    IF b.kind = A.Div THEN
      (* a Div of the document's may have the class section; only a
         heading is counted *)
      IF (b(A.DivBlk).blocks # NIL) & (b(A.DivBlk).blocks.kind = A.Header) THEN
        r := A.GetKeyVal(b(A.DivBlk).attr, "number", found);
        NEW(s); s.next := NIL; s.s := NIL;
        IF found & ~A.HasClass(b(A.DivBlk).attr, "unnumbered") THEN s.s := r END;
        IF numbers = NIL THEN numbers := s ELSE lastNumber.next := s END;
        lastNumber := s
      END;
      Number(b(A.DivBlk).blocks)
    END;
    b := b.next
  END
END Number;

(* Takes the first of numbers *)
PROCEDURE NextNumber(): Rope;
  VAR r: Rope;
BEGIN
  IF numbers = NIL THEN RETURN NIL END;
  r := numbers.s; numbers := numbers.next;
  RETURN r
END NextNumber;

PROCEDURE^ Collect(b: A.Block; top: BOOLEAN);

PROCEDURE CollectInlines(i: A.Inline);
  VAR t: Target; style: Rope;
BEGIN
  WHILE i # NIL DO
    IF (i.kind = A.Span) & (i(A.SpanInl).attr # NIL)
        & ~Ropes.IsEmpty(i(A.SpanInl).attr.id) & ~IsXref(i, style) THEN
      t := NewTarget(i(A.SpanInl).attr.id, NIL);
      t.page := t.id; (* as PdConTeXt writes a Span's \reference *)
      Take(t, section)
    END;
    IF i IS A.ContInl THEN CollectInlines(i(A.ContInl).content)
    ELSIF i IS A.NoteInl THEN Collect(i(A.NoteInl).blocks, FALSE)
    END;
    i := i.next
  END
END CollectInlines;

PROCEDURE CollectRows(r: A.Row);
  VAR c: A.Cell;
BEGIN
  WHILE r # NIL DO
    c := r.cells;
    WHILE c # NIL DO Collect(c.blocks, FALSE); c := c.next END;
    r := r.next
  END
END CollectRows;

PROCEDURE CollectList(l: A.BlockList);
BEGIN
  WHILE l # NIL DO Collect(l.blocks, FALSE); l := l.next END
END CollectList;

(* The word for a heading of level: what --top-level-division makes it *)
PROCEDURE HeadingKind(level: INTEGER): Rope;
BEGIN
  IF topLevel = "part" THEN DEC(level) ELSIF topLevel # "chapter" THEN INC(level) END;
  IF level = 0 THEN RETURN A.S("part")
  ELSIF level = 1 THEN RETURN A.S("chapter")
  END;
  RETURN A.S("section")
END HeadingKind;

(* A figure's or a table's target, with its caption *)
PROCEDURE Captioned(b: A.Block; attr: A.Attr; VAR c: A.Caption; kind: ARRAY OF CHAR);
  VAR t: Target; l: A.Inlines;
BEGIN
  IF attr = NIL THEN t := NewTarget(NIL, b) ELSE t := NewTarget(attr.id, b) END;
  t.kind := A.S(kind);
  (* as podoc's ConTeXt template has them, and Lout tables *)
  t.unnumbered := ~(lout & (b.kind = A.Figure) & Lo.NumbersFigure(b(A.FigureBlk)));
  A.InitInlines(l);
  Sh.BlocksToInlines(l, A.DeepCopyBlocks(c.blocks));
  t.title := l.first;
  Collect(c.blocks, FALSE)
END Captioned;

(* The target of the Div d, whose contents are collected, and outer the
   section it is in *)
PROCEDURE DivTarget(d: A.DivBlk; outer: Target);
  VAR t, o: Target; b: A.Block;
BEGIN
  IF (d.attr = NIL) OR Ropes.IsEmpty(d.attr.id) THEN RETURN END;
  b := d.blocks;
  WHILE (b # NIL) & (b.kind = A.Div) & (b.next = NIL) DO b := b(A.DivBlk).blocks END;
  o := outer;
  IF (b # NIL) & ((b.kind = A.Header)
      OR ((b.kind = A.Figure) OR (b.kind = A.Table)) & (b.next = NIL)) THEN
    o := OfBlock(b)
  END;
  IF (o # NIL) & (o.block = b) & (b # NIL) & (b.kind # A.Header) & Ropes.IsEmpty(o.id) THEN
    (* rST's label on a figure: made its own, since a float may move
       away from a \reference before it, and has a number only if it
       has a reference *)
    o.id := d.attr.id; o.number := Label(o.id); o.page := o.number;
    IF context OR lout THEN
      IF b.kind = A.Figure THEN
        IF b(A.FigureBlk).attr = NIL THEN b(A.FigureBlk).attr := A.NewAttr(NIL) END;
        b(A.FigureBlk).attr.id := o.id
      ELSE
        IF b(A.TableBlk).attr = NIL THEN b(A.TableBlk).attr := A.NewAttr(NIL) END;
        b(A.TableBlk).attr.id := o.id
      END;
      d.attr.id := NIL
    END;
    RETURN
  END;
  t := NewTarget(d.attr.id, NIL);
  Take(t, o);
  IF (o # NIL) & (b # NIL) & (o.block = b) & (b.kind # A.Header) THEN t.page := o.page END
END DivTarget;

(* Makes the targets of the blocks b; with top, they are where a heading
   starts a section *)
PROCEDURE Collect(b: A.Block; top: BOOLEAN);
  VAR t, outer: Target; l: A.InlineList; d: A.DefItem; tb: A.TableBody; img: A.LinkInl;
BEGIN
  WHILE b # NIL DO
    WITH
      b: A.HeaderBlk DO
        IF b.attr = NIL THEN t := NewTarget(NIL, b) ELSE t := NewTarget(b.attr.id, b) END;
        IF Ropes.IsEmpty(t.id) THEN t.number := NIL END;
        t.kind := HeadingKind(b.level);
        t.unnumbered := lout OR ~numbered OR A.HasClass(b.attr, "unnumbered");
        IF (plans # NIL) & (plans.heading = b) THEN
          t.kind := A.S(plans.kind); t.unnumbered := ~plans.numbered;
          plans := plans.next
        END;
        t.title := A.DeepCopyInlines(b.inlines);
        IF top THEN section := t; t.top := TRUE; t.shown := NextNumber() END;
        CollectInlines(b.inlines)
    | b: A.InlinesBlk DO CollectInlines(b.inlines)
    | b: A.LineBlk DO
        l := b.lines;
        WHILE l # NIL DO CollectInlines(l.inlines); l := l.next END
    | b: A.FigureBlk DO
        Captioned(b, b.attr, b.caption, "figure");
        Collect(b.blocks, FALSE)
    | b: A.DivBlk DO
        img := Sh.EqImage(b);
        IF (img # NIL) & (img.attr # NIL) & ~Ropes.IsEmpty(img.attr.id) THEN
          t := NewTarget(img.attr.id, NIL); Take(t, section)
        END;
        outer := section;
        Collect(b.blocks, top);
        DivTarget(b, outer)
    | b: A.BlocksBlk DO Collect(b.blocks, FALSE)
    | b: A.ListBlk DO CollectList(b.items)
    | b: A.DefListBlk DO
        d := b.items;
        WHILE d # NIL DO CollectInlines(d.term); CollectList(d.defs); d := d.next END
    | b: A.TableBlk DO
        Captioned(b, b.attr, b.caption, "table");
        CollectRows(b.head.rows);
        tb := b.bodies;
        WHILE tb # NIL DO CollectRows(tb.head); CollectRows(tb.body); tb := tb.next END;
        CollectRows(b.foot.rows)
    ELSE
    END;
    b := b.next
  END
END Collect;

(* i, a copy of a title, made fit for a link: without notes, without
   links, without the identifiers of spans, which would be there twice,
   and with its references as their targets' titles, unformatted *)
PROCEDURE Clean(i: A.Inline): A.Inline;
  VAR l: A.Inlines; next, own: A.Inline; t: Target; style, name: Rope;
BEGIN
  A.InitInlines(l);
  WHILE i # NIL DO
    next := i.next; i.next := NIL;
    IF i.kind = A.Note THEN
    ELSIF IsXref(i, style) THEN
      Parse(i, name, own);
      IF own = NIL THEN
        t := Lookup(name, FALSE);
        IF (t # NIL) & (t.title # NIL) THEN own := Words(Sh.Stringify(t.title))
        ELSE own := A.NewStr(A.S("??"))
        END
      END;
      A.AddInline(l, Clean(own))
    ELSIF i.kind = A.Link THEN A.AddInline(l, Clean(i(A.ContInl).content))
    ELSE
      IF i.kind = A.Span THEN i(A.SpanInl).attr := A.WithoutId(i(A.SpanInl).attr) END;
      IF i IS A.ContInl THEN i(A.ContInl).content := Clean(i(A.ContInl).content) END;
      A.AddInline(l, i)
    END;
    i := next
  END;
  RETURN l.first
END Clean;

(* A copy of t's title, or NIL *)
PROCEDURE Title(t: Target): A.Inline;
BEGIN
  RETURN Clean(A.DeepCopyInlines(t.title))
END Title;

(* Styles *)

(* Sets the style name to text *)
PROCEDURE SetStyle(name: Rope; text: A.Inline);
  VAR s: Style;
BEGIN
  s := styles;
  WHILE (s # NIL) & ~Ropes.Equal(s.name, name) DO s := s.next END;
  IF s = NIL THEN NEW(s); s.name := name; s.next := styles; styles := s END;
  s.text := text
END SetStyle;

(* podoc's styles, then those of the metadata map xref-styles. The
   spaces before a number and a page are no-break ones. *)
PROCEDURE ReadStyles(d: A.Doc);
  VAR v: A.MetaValue; e: A.MetaEntry; text: A.Inline; b: A.Block;
BEGIN
  styles := NIL;
  SetStyle(A.S("default"), Words(A.S("{kind} {number}, “{title}”, on p. {page}")));
  SetStyle(A.S("number"), Words(A.S("{number}")));
  SetStyle(A.S("title"), Words(A.S("{title}")));
  SetStyle(A.S("page"), Words(A.S("{page}")));
  v := A.GetMeta(d.meta, "xref-styles");
  IF v = NIL THEN RETURN END;
  IF ~(v IS A.MetaMapV) THEN
    PdIO.Warn("xref-styles is not a map from styles to their text; ignored");
    RETURN
  END;
  e := v(A.MetaMapV).entries;
  WHILE e # NIL DO
    text := NIL; v := e.value;
    WITH
      v: A.MetaInlinesV DO text := A.DeepCopyInlines(v.inlines)
    | v: A.MetaStringV DO text := Words(v.s)
    | v: A.MetaBlocksV DO
        b := v.blocks;
        IF (b # NIL) & (b.next = NIL) & ((b.kind = A.Para) OR (b.kind = A.Plain)) THEN
          text := A.DeepCopyInlines(b(A.InlinesBlk).inlines)
        END
    ELSE
    END;
    IF text = NIL THEN
      Warn("xref-styles: '", e.key, "' is not text (put quotes around it); ignored")
    ELSE SetStyle(e.key, text)
    END;
    e := e.next
  END
END ReadStyles;

(* The text of the style name; with a warning, the default's if there is
   none *)
PROCEDURE StyleText(name: Rope): A.Inline;
  VAR s, default: Style;
BEGIN
  s := styles; default := NIL;
  WHILE s # NIL DO
    IF Ropes.Equal(s.name, name) THEN RETURN s.text END;
    IF Ropes.EqualString(s.name, "default") THEN default := s END;
    s := s.next
  END;
  Warn("xref: no style '", name, "' in xref-styles; the default is used");
  RETURN default.text
END StyleText;

(* References *)

PROCEDURE Raw(a: ARRAY OF CHAR; r: Rope; b: ARRAY OF CHAR): A.Inline;
BEGIN
  RETURN A.NewRawInline(A.S("context"), Ropes.AppendString(Ropes.Cat(A.S(a), r), b))
END Raw;

(* Lout's symbol applied to the tag id, in braces, so that it may
   follow or come before text *)
PROCEDURE Of(symbol: ARRAY OF CHAR; id: Rope): A.Inline;
  VAR r: Rope;
BEGIN
  r := Ropes.AppendString(Ropes.AppendString(A.S("{"), symbol), " {");
  RETURN A.NewRawInline(A.S("lout"), Ropes.AppendString(Ropes.Cat(r, Lo.TagText(id)), "}}"))
END Of;

(* t's page, for ConTeXt or Lout *)
PROCEDURE Page(t: Target): A.Inline;
BEGIN
  IF lout THEN RETURN Of("@PageOf", t.page) END;
  RETURN Raw("\ref[page][", t.page, "]")
END Page;

(* The list i, a copy of a style's text, with what t gives for its
   {kind}, {number}, {title} and {page} *)
PROCEDURE Fill(i: A.Inline; t: Target): A.Inline;
  VAR l: A.Inlines; next: A.Inline;

  PROCEDURE Text(r: Rope);
    VAR k, n, start: LONGINT;

    PROCEDURE Field(name: ARRAY OF CHAR; len: LONGINT; i: A.Inline);
    BEGIN
      IF Ropes.MatchAt(r, k, name) THEN
        IF k > start THEN A.AddInline(l, A.NewStr(Ropes.Substring(r, start, k - start))) END;
        IF i # NIL THEN A.AddInline(l, i) END;
        k := k + len; start := k
      END
    END Field;

  BEGIN
    n := Ropes.Length(r); k := 0; start := 0;
    WHILE k < n DO
      IF Ropes.Fetch(r, k) # "{" THEN INC(k)
      ELSE
        IF Ropes.MatchAt(r, k, "{kind}") THEN
          IF t.kind = NIL THEN Field("{kind}", 6, NIL) ELSE Field("{kind}", 6, A.NewStr(t.kind)) END
        ELSIF Ropes.MatchAt(r, k, "{number}") THEN
          IF html THEN Field("{number}", 8, A.NewStr(t.shown))
          ELSIF lout THEN Field("{number}", 8, Of("@NumberOf", t.number))
          ELSE Field("{number}", 8, Raw("\ref[default][", t.number, "]"))
          END
        ELSIF Ropes.MatchAt(r, k, "{title}") THEN Field("{title}", 7, Title(t))
        ELSIF Ropes.MatchAt(r, k, "{page}") THEN Field("{page}", 6, Page(t))
        ELSE INC(k)
        END
      END
    END;
    IF n > start THEN A.AddInline(l, A.NewStr(Ropes.Substring(r, start, n - start))) END
  END Text;

BEGIN
  A.InitInlines(l);
  WHILE i # NIL DO
    next := i.next; i.next := NIL;
    IF i.kind = A.Str THEN Text(i(A.StrInl).text)
    ELSE
      IF i IS A.ContInl THEN i(A.ContInl).content := Fill(i(A.ContInl).content, t) END;
      A.AddInline(l, i)
    END;
    i := next
  END;
  RETURN l.first
END Fill;

(* What the style text says of t, for ConTeXt, HTML or Lout *)
PROCEDURE Worded(text: A.Inline; t: Target): A.Inline;
  VAR part: ARRAY MaxParts OF A.Inlines; num: ARRAY MaxParts OF BOOLEAN;
    n, k: INTEGER; i, next: A.Inline; out: A.Inlines; r: Rope; len: LONGINT;
    hasNumber, all, sep: BOOLEAN;

  (* Ends the part n: counted unless what it needs is not there *)
  PROCEDURE End;
    VAR s: Rope; keep: BOOLEAN;
  BEGIN
    IF n < MaxParts THEN
      s := Sh.Stringify(part[n].first);
      num[n] := Ropes.Find(s, "{number}", 0) >= 0;
      keep := (part[n].first # NIL) & ~((t.title = NIL) & (Ropes.Find(s, "{title}", 0) >= 0));
      IF html THEN
        keep := keep & ~(num[n] & (t.shown = NIL)) & (Ropes.Find(s, "{page}", 0) < 0)
      ELSE keep := keep & ~(num[n] & ((t.number = NIL) OR (early OR lout) & t.unnumbered))
      END;
      IF keep THEN INC(n) END;
      IF n < MaxParts THEN A.InitInlines(part[n]) END
    END
  END End;

  PROCEDURE Separate;
  BEGIN
    A.AddInline(out, A.NewStr(A.S(","))); A.AddInline(out, A.NewSimple(A.Space))
  END Separate;

  PROCEDURE Otherwise(): A.Inline;
  BEGIN
    IF t.title # NIL THEN RETURN Title(t)
    ELSIF html THEN RETURN Words(t.id)
    END;
    RETURN Page(t)
  END Otherwise;

BEGIN
  n := 0; A.InitInlines(part[0]);
  i := A.DeepCopyInlines(text);
  WHILE i # NIL DO
    next := i.next; i.next := NIL;
    IF (i.kind = A.Str) & (next # NIL) & ((next.kind = A.Space) OR (next.kind = A.SoftBreak))
        & Ropes.HasSuffix(i(A.StrInl).text, ",") THEN
      r := i(A.StrInl).text; len := Ropes.Length(r) - 1;
      IF (len > 0) & (n < MaxParts) THEN
        A.AddInline(part[n], A.NewStr(Ropes.Substring(r, 0, len)))
      END;
      End;
      next := next.next
    ELSIF n < MaxParts THEN A.AddInline(part[n], i)
    END;
    i := next
  END;
  End;
  IF n = 0 THEN RETURN Otherwise() END;
  all := TRUE;
  FOR k := 0 TO n - 1 DO
    hasNumber := num[k] & context & ~early; num[k] := hasNumber;
    IF ~hasNumber THEN all := FALSE END
  END;
  A.InitInlines(out);
  (* ", " goes inside \PdXref with the part that may not be there: after
     it while no part before it is sure to be, and else before it *)
  sep := FALSE;
  FOR k := 0 TO n - 1 DO
    IF num[k] THEN
      macro := TRUE;
      A.AddInline(out, Raw("\PdXref{", t.number, "}{"));
      IF sep THEN Separate END;
      A.AddInline(out, Fill(part[k].first, t));
      IF ~sep & (k < n - 1) THEN Separate END;
      A.AddInline(out, Raw("}{", NIL, ""));
      IF all & (k = 0) THEN A.AddInline(out, Otherwise()) END;
      A.AddInline(out, Raw("}", NIL, ""))
    ELSE
      IF sep THEN Separate END;
      A.AddInline(out, Fill(part[k].first, t));
      sep := TRUE
    END
  END;
  RETURN out.first
END Worded;

PROCEDURE (w: Walker) Inline*(i: A.Inline): A.Inline;
  VAR style, name: Rope; own, text: A.Inline; t: Target;
BEGIN
  IF ~IsXref(i, style) THEN RETURN i END;
  Parse(i, name, own);
  t := Lookup(name, TRUE);
  IF t = NIL THEN
    Warn("xref: nothing to refer to is called '", name, "'");
    IF own # NIL THEN RETURN own END;
    RETURN A.NewStr(A.S("??"))
  END;
  IF own # NIL THEN text := own
  ELSE
    text := StyleText(style);
    IF context OR html OR lout THEN text := Worded(text, t)
    ELSIF t.title # NIL THEN text := Title(t)
    ELSE text := Words(t.id)
    END
  END;
  RETURN A.NewLink(A.Link, NIL, text, Ropes.Cat(A.S("#"), t.id), NIL)
END Inline;

(* The definition of \PdXref{label}{with}{without}: with if the
   reference label has a number, and else without *)
PROCEDURE Macro(): A.Block;
  VAR r: Rope;
BEGIN
  r := A.S("\protected\def\PdXref#1%"); r := Ropes.AppendChar(r, 0AX);
  r := Ropes.AppendString(r, "  {\begingroup\setbox0\hbox{\ref[default][#1]}%"); r := Ropes.AppendChar(r, 0AX);
  r := Ropes.AppendString(r, "   \ifdim\wd0>0pt \endgroup\expandafter\firstoftwoarguments"); r := Ropes.AppendChar(r, 0AX);
  r := Ropes.AppendString(r, "   \else\endgroup\expandafter\secondoftwoarguments\fi}");
  RETURN A.NewRawBlock(A.S("context"), r)
END Macro;

(* Makes the references of d links, for the writer to; number is -N,
   and division --top-level-division *)
PROCEDURE Refer*(d: A.Doc; to: ARRAY OF CHAR; number: BOOLEAN; division: ARRAY OF CHAR);
  VAR w: Walker; t: Target; b: A.Block;
BEGIN
  context := to = "context"; html := to = "html"; lout := to = "lout"; numbered := number; COPY(division, topLevel);
  targets := NIL; lastTarget := NIL; section := NIL; macro := FALSE;
  ReadStyles(d);
  numbers := NIL; lastNumber := NIL;
  IF html & number THEN Number(Sh.MakeSections(TRUE, -1, A.DeepCopyBlocks(d.blocks))) END;
  plans := NIL;
  IF lout THEN plans := Lo.MakePlan(d, number, division) END;
  Collect(d.blocks, TRUE);
  plans := NIL;
  NEW(w);
  early := TRUE;
  A.WalkMetaValue(w, d.meta);
  t := targets;
  WHILE t # NIL DO
    IF (t.block # NIL) & (t.block.kind = A.Header) THEN
      t.block(A.HeaderBlk).inlines := A.WalkInlines(w, t.block(A.HeaderBlk).inlines)
    END;
    t := t.next
  END;
  early := FALSE;
  A.WalkDoc(w, d);
  IF macro THEN b := Macro(); b.next := d.blocks; d.blocks := b END;
  targets := NIL; lastTarget := NIL; section := NIL; styles := NIL
END Refer;

END PdXref.
