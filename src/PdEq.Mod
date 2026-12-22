MODULE PdEq;
(* PdEq: the document's eq code blocks (Phase 32, decisions 94 to 97,
   120 and 121), drawn by polout when the filter polout-eq is given
   with --filter (-F). Without it they stay code blocks; the Lout
   writer sets them itself, with or without the filter (decision 94).

   Each CodeBlock with the class eq holds Lout's @Eq notation. For the
   writers ms, mom, context and html it becomes a Div with the class
   eq, holding a paragraph of an image, eq-images/SHA1.EXT, with the
   block's identifier and attributes but its settings format and dpi;
   ms, mom and ConTeXt set such a Div as a centred display (decision
   120), and for HTML it has the style text-align: center (decision
   122). The image is made unless it is there already. For the other
   writers the block stays as it is.

   For ms, mom and ConTeXt the image is a PDF, and SHA1 the SHA-1 of the
   block's text. For HTML it is SVG, or PNG with the setting format
   png, at dpi dots per inch (192 by default), looked up as the pic
   blocks' are (PdDiagram, decision 96); a PNG's name is the SHA-1 of
   the text and its settings, and it gets a width in px that shows it
   at the equation's size, unless the block gives a width or a height.
   pdftocairo makes either from polout's PDF. HTML's image has the
   block's text, its lines joined, as its description (decision 123).

   The PDF is made by polout -8 -a -S -PDF, run in a temporary
   directory, on a file of

     @SysInclude { eq }
     @SysInclude { picture }
     @Illustration { @Eq {
     the block's text
     } }

   which makes a page the size of the equation (decision 96). polout's
   messages are passed on as warnings, with the line numbers made the
   block's own and the block's identifier, if it has one (decision
   121). polout ends with status 0 even for an error in the text, so a
   block becomes an image unless polout fails or makes no PDF, or an
   empty one; then it stays a code block, with a warning.

   polout, and pdftocairo for HTML, are looked for once; if one is not
   found, there is a warning, and the blocks stay code blocks. *)

IMPORT Ropes, PdIO, R := PdRun, A := PdAst, D := PdDiagram;

CONST
  Program = "polout";
  ImageDir = "eq-images";
  Before = 3; (* the lines of the file before the block's text *)
  Input = "eq.lout"; (* the file polout reads, in the temporary directory *)
  Own = "format dpi"; (* the settings not copied to the image *)

TYPE
  Rope = Ropes.Rope;

  Walker = POINTER TO WalkerDesc;
  WalkerDesc = RECORD (A.WalkerDesc)
    doc: A.Doc;
    html: BOOLEAN; (* whether the image is for HTML *)
    checked, found: BOOLEAN; (* whether the programs were looked for, and found *)
    dir: R.Path (* the temporary directory, "" until it is made *)
  END;

(* Whether polout, and pdftocairo for HTML, can be run, looking for
   them the first time; warns once for each that cannot *)
PROCEDURE Found(w: Walker): BOOLEAN;

  PROCEDURE Look(prog: ARRAY OF CHAR);
    VAR m: ARRAY 100 OF CHAR;
  BEGIN
    IF ~R.Found(prog) THEN
      w.found := FALSE;
      m := "Could not convert eq blocks: check that "; R.Append(m, prog);
      R.Append(m, " is in path."); PdIO.Warn(m)
    END
  END Look;

BEGIN
  IF ~w.checked THEN
    w.checked := TRUE; w.found := TRUE;
    Look(Program);
    IF w.html THEN Look("pdftocairo") END
  END;
  RETURN w.found
END Found;

(* Whether s[0 ..] starts with p *)
PROCEDURE Starts(VAR s: ARRAY OF CHAR; p: ARRAY OF CHAR): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (p[i] # 0X) & (s[i] = p[i]) DO INC(i) END;
  RETURN p[i] = 0X
END Starts;

(* Reads a whole number from s[i ..]; returns whether there was one *)
PROCEDURE Number(VAR s: ARRAY OF CHAR; VAR i: INTEGER; VAR n: LONGINT): BOOLEAN;
  VAR j: INTEGER;
BEGIN
  j := i; n := 0;
  WHILE (s[i] >= "0") & (s[i] <= "9") & (n < 10000000) DO
    n := n * 10 + ORD(s[i]) - ORD("0"); INC(i)
  END;
  RETURN i > j
END Number;

(* Passes on polout's message m, a line of its output, as a warning: a
   message "eq.lout:LINE:COLUMN: TEXT" as "eq block[ #ID], line N,
   column COLUMN: TEXT", with N the block's own line; any other as it
   is *)
PROCEDURE Message(b: A.CodeBlk; VAR m: ARRAY OF CHAR);
  VAR i, k: INTEGER; line, col: LONGINT; s: ARRAY 4200 OF CHAR;
    id: ARRAY 64 OF CHAR;
BEGIN
  i := 8; (* after "eq.lout:" *)
  IF Starts(m, "eq.lout:") & Number(m, i, line) & (m[i] = ":") THEN
    INC(i);
    IF Number(m, i, col) & (m[i] = ":") THEN
      INC(i);
      WHILE m[i] = " " DO INC(i) END;
      s := "eq block";
      IF (b.attr # NIL) & ~Ropes.IsEmpty(b.attr.id)
          & (Ropes.Length(b.attr.id) < LEN(id)) THEN
        Ropes.ToString(b.attr.id, id); R.Append(s, " #"); R.Append(s, id)
      END;
      R.Append(s, ", line ");
      IF line > Before THEN R.AppendInt(s, line - Before) ELSE R.AppendInt(s, 1) END;
      R.Append(s, ", column "); R.AppendInt(s, col); R.Append(s, ": ");
      k := 0;
      WHILE s[k] # 0X DO INC(k) END;
      WHILE (m[i] # 0X) & (k < LEN(s) - 1) DO s[k] := m[i]; INC(k); INC(i) END;
      s[k] := 0X;
      PdIO.Warn(s);
      RETURN
    END
  END;
  PdIO.Warn(m)
END Message;

(* Passes on the lines of the file log, polout's messages about b, as
   warnings *)
PROCEDURE Messages(b: A.CodeBlk; VAR log: ARRAY OF CHAR);
  VAR t: PdIO.Text; len, i, k: LONGINT; m: ARRAY 4096 OF CHAR;
BEGIN
  IF ~PdIO.Exists(log) THEN RETURN END;
  PdIO.ReadFile(log, t, len);
  i := 0;
  WHILE i < len DO
    k := 0;
    WHILE (i < len) & (t[i] # 0AX) DO
      IF k < LEN(m) - 1 THEN m[k] := t[i]; INC(k) END;
      INC(i)
    END;
    m[k] := 0X; INC(i);
    IF k > 0 THEN Message(b, m) END
  END
END Messages;

(* Whether the file path is there and holds something *)
PROCEDURE NotEmpty(VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR t: PdIO.Text; len: LONGINT;
BEGIN
  IF ~PdIO.Exists(path) THEN RETURN FALSE END;
  PdIO.ReadFile(path, t, len);
  RETURN len > 0
END NotEmpty;

(* Sets polout on b's text, into the file out of w's temporary
   directory, which it makes the first time; returns whether it made a
   PDF, with warnings if not *)
PROCEDURE Run(w: Walker; b: A.CodeBlk; VAR out: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command; in, log: R.Path; ok: BOOLEAN; st: INTEGER; r: Rope;
    m: ARRAY 200 OF CHAR;
BEGIN
  IF w.dir = "" THEN
    R.MakeTempDir(w.dir, ok);
    IF ~ok THEN
      w.dir := "";
      PdIO.Warn("Could not convert eq block: no temporary directory");
      RETURN FALSE
    END
  END;
  COPY(w.dir, in); R.Append(in, "/"); R.Append(in, Input);
  COPY(w.dir, log); R.Append(log, "/errors");
  COPY(w.dir, out); R.Append(out, "/eq.pdf");
  r := A.S("@SysInclude { eq }"); r := Ropes.AppendChar(r, 0AX);
  r := Ropes.Cat(r, A.S("@SysInclude { picture }")); r := Ropes.AppendChar(r, 0AX);
  r := Ropes.Cat(r, A.S("@Illustration { @Eq {")); r := Ropes.AppendChar(r, 0AX);
  r := Ropes.Cat(r, b.text);
  IF (Ropes.Length(b.text) > 0)
      & (Ropes.Fetch(b.text, Ropes.Length(b.text) - 1) # 0AX) THEN
    r := Ropes.AppendChar(r, 0AX)
  END;
  r := Ropes.Cat(r, A.S("} }"));
  IF ~D.WriteFile(in, r) THEN
    PdIO.Warn("Could not convert eq block: cannot write it for polout");
    RETURN FALSE
  END;
  c := R.New(); R.AddText(c, "cd"); R.Add(c, w.dir); R.AddText(c, " && rm -f eq.pdf && ");
  R.Add(c, Program); R.Add(c, "-8"); R.Add(c, "-a"); R.Add(c, "-S"); R.Add(c, "-PDF");
  R.Add(c, "-o"); R.Add(c, "eq.pdf"); R.Add(c, Input);
  R.AddText(c, " </dev/null >"); R.Add(c, log); R.AddText(c, " 2>&1");
  st := R.Run(c);
  Messages(b, log);
  IF st # 0 THEN
    m := "Could not convert eq block: polout ended with status ";
    R.AppendInt(m, st); R.Append(m, "; it stays a code block");
    PdIO.Warn(m);
    RETURN FALSE
  ELSIF ~NotEmpty(out) THEN
    PdIO.Warn("Could not convert eq block: polout set nothing; it stays a code block");
    RETURN FALSE
  END;
  RETURN TRUE
END Run;

(* Makes the PDF out, in w's temporary directory, an image for HTML, as
   PNG at dpi dots per inch if dpi > 0 and else as SVG; sets out to the
   image; returns whether it did, with warnings if not *)
PROCEDURE Convert(w: Walker; dpi: LONGINT; VAR out: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command; base, err: R.Path; st: INTEGER; s: ARRAY 100 OF CHAR;
BEGIN
  COPY(w.dir, base); R.Append(base, "/eq");
  COPY(w.dir, err); R.Append(err, "/errors");
  c := R.New(); R.Add(c, "pdftocairo");
  IF dpi > 0 THEN
    (* pdftocairo adds .png to base *)
    R.Add(c, "-png"); R.Add(c, "-singlefile"); R.Add(c, "-transp");
    R.Add(c, "-r"); s := ""; R.AppendInt(s, dpi); R.Add(c, s);
    R.Add(c, out); R.Add(c, base);
    COPY(base, out); R.Append(out, ".png")
  ELSE
    R.Add(c, "-svg"); R.Add(c, out);
    COPY(base, out); R.Append(out, ".svg"); R.Add(c, out)
  END;
  R.AddText(c, " </dev/null >"); R.Add(c, err); R.AddText(c, " 2>&1");
  st := R.Run(c);
  IF st # 0 THEN
    D.PassOn(err);
    s := "Could not convert eq block: pdftocairo ended with status ";
    R.AppendInt(s, st); R.Append(s, "; it stays a code block");
    PdIO.Warn(s);
    RETURN FALSE
  END;
  IF dpi <= 0 THEN D.SvgPoints(out) END;
  RETURN TRUE
END Convert;

(* r's text with its lines, tabs and runs of blanks made single
   spaces, and none at either end: an equation's description *)
PROCEDURE OneLine(r: Rope): Rope;
  VAR t: PdIO.Text; len, i, k: LONGINT; c: CHAR;
BEGIN
  len := Ropes.Length(r);
  NEW(t, len + 1); Ropes.Blit(r, 0, t^, 0, len);
  i := 0; k := 0;
  WHILE i < len DO
    c := t[i];
    IF (c = 0AX) OR (c = 0DX) OR (c = 09X) THEN c := " " END;
    IF (c # " ") OR (k > 0) & (t[k - 1] # " ") THEN t[k] := c; INC(k) END;
    INC(i)
  END;
  IF (k > 0) & (t[k - 1] = " ") THEN DEC(k) END;
  RETURN Ropes.FromSubchars(t^, 0, k)
END OneLine;

(* b drawn as an image, in eq-images, in a Div with the class eq, or b
   if it cannot be *)
PROCEDURE ImageBlock(w: Walker; b: A.CodeBlk): A.Block;
  VAR path, out: R.Path; attr: A.Attr; dpi: LONGINT; r: Rope; found: BOOLEAN;
    p: A.Block; s: ARRAY 64 OF CHAR; width: ARRAY 32 OF CHAR;
BEGIN
  dpi := 0;
  IF ~w.html THEN D.ImageName(b.text, ImageDir, "pdf", path)
  ELSIF D.PngSetting(w.doc, b, "eq") THEN
    dpi := D.DpiSetting(w.doc, b, "eq");
    (* the settings are part of the name *)
    s := "format png dpi "; R.AppendInt(s, dpi);
    D.ImageName(Ropes.Cat(Ropes.AppendChar(b.text, 0AX), A.S(s)), ImageDir, "png", path)
  ELSE D.ImageName(b.text, ImageDir, "svg", path)
  END;
  IF ~PdIO.Exists(path) THEN
    IF ~Found(w) OR ~Run(w, b, out) OR w.html & ~Convert(w, dpi, out)
        OR ~D.Place(out, path, ImageDir, "eq") THEN
      RETURN b
    END
  END;
  width := "";
  IF dpi > 0 THEN
    r := A.GetKeyVal(b.attr, "width", found);
    IF ~found THEN r := A.GetKeyVal(b.attr, "height", found) END;
    IF ~found THEN D.PngWidth(path, dpi, width) END
  END;
  p := D.ImagePara(b, path, Own, width);
  attr := A.NewAttr(NIL); A.AddClass(attr, A.S("eq"));
  IF w.html THEN
    p(A.InlinesBlk).inlines(A.LinkInl).content := A.NewStr(OneLine(b.text));
    A.AddKeyVal(attr, A.S("style"), A.S("text-align: center"))
  END;
  RETURN A.NewDiv(attr, p)
END ImageBlock;

PROCEDURE (w: Walker) Block*(b: A.Block): A.Block;
BEGIN
  IF (b.kind = A.CodeBlock) & A.HasClass(b(A.CodeBlk).attr, "eq") THEN
    RETURN ImageBlock(w, b(A.CodeBlk))
  END;
  RETURN b
END Block;

(* Draws the eq code blocks of d for the writer to (ms, mm, mom, context
   and html; the others keep them as code blocks) *)
PROCEDURE Draw*(d: A.Doc; to: ARRAY OF CHAR);
  VAR w: Walker;
BEGIN
  IF (to = "ms") OR (to = "mm") OR (to = "mom") OR (to = "context") OR (to = "html") THEN
    NEW(w); w.doc := d; w.html := to = "html";
    w.checked := FALSE; w.found := FALSE; w.dir := "";
    A.WalkDoc(w, d);
    IF w.dir # "" THEN R.RemoveDir(w.dir) END
  END
END Draw;

END PdEq.
