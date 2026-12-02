MODULE PdPic;
(* PdPic: the document's pic code blocks (Phase 29, decisions 62 to
   66, and 67 to 69; Phase 30, decisions 70 to 77), drawn when the filter mppic is given with --filter (-F). Without
   it they stay code blocks.

   Each CodeBlock with the class pic becomes, for the writer to:

   ms, mom   a raw block of the writer's format, for groff's pic: the
             block's text as it is if it has a .PS line, and otherwise
             .PS, the text and .PE. No program is run. The writer's
             source for a PDF runs groff with -p when it holds a .PS
             line (PdPdf). In ms, a block right after a heading has
             .LP before it, so that the heading's font does not carry
             into the picture (decision 68). In mom, the block is
             between .ps 10 and .ps, so that its text is ms's size,
             not mom's larger one, and fits boxes drawn for ms
             (decision 69).
   context   a raw context block of what mppic writes, MetaFun:
             mppic -S --troff-text -o FILE, with the block's text on
             its standard input (a text with no .PS line is one
             picture to mppic, so its messages give the block's own
             line numbers). Before the first drawn, \usecolors[x11],
             for pic's X11 colours (decision 65); after each graphic
             mppic defines (a picture that sets figname),
             \useMPgraphic{NAME}, so that it is drawn where its block
             is (decision 66). The whole is between
             \startalignment[middle], \dontleavehmode and
             \stopalignment, so that it is centred, as groff's .PS
             centres a picture (decision 67).
   html      a paragraph of an image, pic-images/SHA1.svg or .png,
             where SHA1 is the SHA-1 of the block's text, and for a PNG
             of "format png dpi N" after it, with the block's
             identifier and attributes but text, format and dpi
             (decisions 70 to 76). It is made unless it is there
             already, and made every time for a block that may read a
             file (decision 77): one with a .PS line with <, the word
             copy or a line that starts with .so. A PNG is given a
             width, in px, at which it shows at the picture's size,
             from its header, unless the block has a width or a
             height. The text, in the troff form above,
             is drawn by groff -p -Tpdf on a page 100 inches square, so
             that no picture is cut off; Ghostscript's bbox device
             finds the picture, and its pdfwrite device crops the page
             to it, with Margin points around it; pdftocairo -svg, or
             -png -singlefile -transp -r N, makes the image. groff is run in podoc's directory, so that
             a .PS <file line finds its file as in ms, with the text on
             its standard input and a .lf line before it, so that its
             messages give the block's own line numbers.
   others    the code block, unchanged (decisions 63 and 70).

   A .PS line is one that starts with .PS followed by the end of the
   line, a blank or <, as mppic and groff read it: ".PS", ".PS 2 1",
   ".PS <file". mppic is run in podoc's directory, so that a file is
   found as groff finds it.

   The setting text (decision 64), troff (--troff-text, the default) or
   tex (the text is TeX), comes from the first of the block's attribute
   text, pic.diagrams.ID.text, the variable or metadata field pic-text,
   and the field text of the map pic, as PdDiagram looks it up; a value
   that is neither is warned of, and the next is taken. The settings
   format, svg (the default) or png (decision 71), and dpi, for a PNG, a
   whole number from 1 to MaxDpi, DefaultDpi by default (decision 74),
   are looked up the same way.

   mppic is looked for once; if it is not found, there is one warning,
   and the blocks stay code blocks. What mppic writes to its standard
   error is passed on as warnings; a block it ends with a status other
   than 0 for stays a code block, with a warning. podoc never runs a
   picture's sh commands: mppic is given -S.

   For html, groff, gs and pdftocairo are looked for once, and if one is
   not found there is a warning naming it, and the blocks stay code
   blocks. What groff writes to its standard error is passed on as
   warnings; a block that a program fails on, or that draws nothing,
   stays a code block, with a warning (decision 76). *)

IMPORT Ropes, PdIO, R := PdRun, A := PdAst, D := PdDiagram;

CONST
  None = 0; Troff = 1; ConTeXt = 2; Html = 3; (* what the blocks become *)
  Program = "mppic";
  ImageDir = "pic-images";
  Own = "text format dpi"; (* the settings not copied to the image *)
  Margin = 4; (* points around a picture drawn for html *)
  DefaultDpi = 192; MaxDpi = 2400; (* a PNG's resolution *)
  Start = "\startuseMPgraphic{";
  Centre = "\startalignment[middle]";
  Uncentre = "\stopalignment";
  Stop = "\stopuseMPgraphic";

TYPE
  Rope = Ropes.Rope;

  Walker = POINTER TO WalkerDesc;
  (* A list of the blocks that follow a heading *)
  Mark = POINTER TO MarkDesc;
  MarkDesc = RECORD b: A.Block; next: Mark END;

  WalkerDesc = RECORD (A.WalkerDesc)
    form: INTEGER; (* None, Troff or ConTeXt *)
    raw: ARRAY 16 OF CHAR; (* the raw blocks' format *)
    doc: A.Doc;
    checked, found: BOOLEAN; (* whether mppic, or for Html groff, gs and
      pdftocairo, were looked for, and found *)
    coloured: BOOLEAN; (* whether \usecolors[x11] was written *)
    marks: Mark; (* the pic blocks right after a heading, for ms *)
    dir: R.Path (* the temporary directory, "" until it is made *)
  END;

(* troff *)

(* Whether the line of r that starts at i is a .PS line *)
PROCEDURE PsAt(r: Rope; i, len: LONGINT): BOOLEAN;
  VAR c: CHAR;
BEGIN
  IF (len - i < 3) OR (Ropes.Fetch(r, i) # ".") OR (Ropes.Fetch(r, i + 1) # "P")
      OR (Ropes.Fetch(r, i + 2) # "S") THEN
    RETURN FALSE
  END;
  IF len - i = 3 THEN RETURN TRUE END;
  c := Ropes.Fetch(r, i + 3);
  RETURN (c = 0AX) OR (c = " ") OR (c = 09X) OR (c = "<")
END PsAt;

(* Whether some line of r is a .PS line *)
PROCEDURE HasPs(r: Rope): BOOLEAN;
  VAR i, len: LONGINT;
BEGIN
  len := Ropes.Length(r); i := 0;
  WHILE i < len DO
    IF PsAt(r, i, len) THEN RETURN TRUE END;
    i := Ropes.IndexChar(r, 0AX, i);
    IF i < 0 THEN i := len ELSE INC(i) END
  END;
  RETURN FALSE
END HasPs;

(* The text of b as groff's pic reads it: between .PS and .PE unless it
   has a .PS line *)
PROCEDURE TroffText(b: A.CodeBlk): Rope;
  VAR r: Rope;
BEGIN
  r := b.text;
  IF ~HasPs(r) THEN
    r := Ropes.Cat(A.S(".PS"), Ropes.Cat(Ropes.FromChar(0AX), r));
    IF (Ropes.Length(b.text) > 0)
        & (Ropes.Fetch(b.text, Ropes.Length(b.text) - 1) # 0AX) THEN
      r := Ropes.AppendChar(r, 0AX)
    END;
    r := Ropes.Cat(r, A.S(".PE"))
  END;
  RETURN r
END TroffText;

(* Adds to w.marks each pic block of the list b that follows a heading,
   in it and in the blocks (block quotes, divs, figures) in it *)
PROCEDURE MarkHeads(w: Walker; b: A.Block);
  VAR m: Mark;
BEGIN
  WHILE b # NIL DO
    IF (b.kind = A.Header) & (b.next # NIL) & (b.next.kind = A.CodeBlock)
        & A.HasClass(b.next(A.CodeBlk).attr, "pic") THEN
      NEW(m); m.b := b.next; m.next := w.marks; w.marks := m
    ELSIF b IS A.BlocksBlk THEN MarkHeads(w, b(A.BlocksBlk).blocks)
    END;
    b := b.next
  END
END MarkHeads;

(* Whether b follows a heading *)
PROCEDURE Marked(w: Walker; b: A.Block): BOOLEAN;
  VAR m: Mark;
BEGIN
  m := w.marks;
  WHILE (m # NIL) & (m.b # b) DO m := m.next END;
  RETURN m # NIL
END Marked;

(* The raw troff block of b: in ms, with .LP before it after a heading;
   in mom, between .ps 10 and .ps *)
PROCEDURE TroffBlock(w: Walker; b: A.CodeBlk): A.Block;
  VAR r: Rope;
BEGIN
  r := TroffText(b);
  IF w.raw = "mom" THEN
    r := Ropes.Cat(Ropes.AppendChar(A.S(".ps 10"), 0AX), r);
    r := Ropes.Cat(Ropes.AppendChar(r, 0AX), A.S(".ps"))
  ELSIF Marked(w, b) THEN
    r := Ropes.Cat(Ropes.AppendChar(A.S(".LP"), 0AX), r)
  END;
  RETURN A.NewRawBlock(A.S(w.raw), r)
END TroffBlock;

(* ConTeXt *)

(* Whether b's text is troff's: its setting text, the first good one;
   warns of each one that is not, and takes the next *)
PROCEDURE TroffSetting(w: Walker; b: A.CodeBlk): BOOLEAN;
  VAR level: INTEGER; s: ARRAY 64 OF CHAR;
BEGIN
  level := 0;
  LOOP
    D.Lookup(w.doc, b, "pic", "text", TRUE, level, s);
    IF (s = "") OR (s = "troff") THEN RETURN TRUE
    ELSIF s = "tex" THEN RETURN FALSE
    END;
    D.Ignore("pic", "text", s, "troff or tex")
  END
END TroffSetting;

(* Whether mppic can be run, looking for it the first time; warns once
   if it cannot *)
PROCEDURE Found(w: Walker): BOOLEAN;
BEGIN
  IF ~w.checked THEN
    w.checked := TRUE; w.found := R.Found(Program);
    IF ~w.found THEN
      PdIO.Warn("Could not convert pic diagrams: check that mppic is in path.")
    END
  END;
  RETURN w.found
END Found;

(* Runs mppic on the text of b into the file out of w's temporary
   directory, which it makes the first time; returns whether it drew
   it. *)
PROCEDURE Run(w: Walker; b: A.CodeBlk; VAR out: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command; in, err: R.Path; ok: BOOLEAN; st: INTEGER;
    m: ARRAY 200 OF CHAR;
BEGIN
  IF w.dir = "" THEN
    R.MakeTempDir(w.dir, ok);
    IF ~ok THEN
      w.dir := "";
      PdIO.Warn("Could not convert pic diagram: no temporary directory");
      RETURN FALSE
    END
  END;
  COPY(w.dir, in); R.Append(in, "/picture.pic");
  COPY(w.dir, err); R.Append(err, "/errors");
  COPY(w.dir, out); R.Append(out, "/picture.tex");
  IF ~D.WriteFile(in, b.text) THEN
    PdIO.Warn("Could not convert pic diagram: cannot write it for mppic");
    RETURN FALSE
  END;
  c := R.New(); R.Add(c, Program); R.Add(c, "-S");
  IF TroffSetting(w, b) THEN R.Add(c, "--troff-text") END;
  R.Add(c, "-o"); R.Add(c, out);
  R.AddText(c, " <"); R.Add(c, in); R.AddText(c, " 2>"); R.Add(c, err);
  st := R.Run(c);
  D.PassOn(err);
  IF st # 0 THEN
    m := "Could not convert pic diagram: mppic ended with status ";
    R.AppendInt(m, st); R.Append(m, "; it stays a code block");
    PdIO.Warn(m)
  END;
  RETURN st = 0
END Run;

(* Whether t[i ..] starts with s *)
PROCEDURE At(t: PdIO.Text; i, len: LONGINT; s: ARRAY OF CHAR): BOOLEAN;
  VAR j: LONGINT;
BEGIN
  j := 0;
  WHILE (s[j] # 0X) & (i + j < len) & (t[i + j] = s[j]) DO INC(j) END;
  RETURN s[j] = 0X
END At;

(* The raw context block of the file out, without its last new line:
   after each graphic it defines, \useMPgraphic{NAME}; the whole
   centred; before it, \usecolors[x11] if this is the first block
   drawn *)
PROCEDURE RawBlock(w: Walker; VAR out: ARRAY OF CHAR): A.Block;
  VAR t: PdIO.Text; len, i, j, n0, n1: LONGINT; r: Rope;
BEGIN
  PdIO.ReadFile(out, t, len);
  IF (len > 0) & (t[len - 1] = 0AX) THEN DEC(len) END;
  IF w.coloured THEN r := NIL
  ELSE r := Ropes.AppendChar(A.S("\usecolors[x11]"), 0AX); w.coloured := TRUE
  END;
  r := Ropes.AppendChar(Ropes.Cat(r, A.S(Centre)), 0AX);
  r := Ropes.AppendChar(Ropes.Cat(r, A.S("\dontleavehmode")), 0AX);
  n0 := 0; n1 := 0; i := 0;
  WHILE i < len DO (* each line, t[i .. j-1] *)
    j := i;
    WHILE (j < len) & (t[j] # 0AX) DO INC(j) END;
    r := Ropes.Cat(r, Ropes.FromSubchars(t^, i, j - i));
    IF At(t, i, len, Start) THEN (* the name, t[n0 .. n1-1] *)
      n0 := i + LEN(Start) - 1; n1 := n0;
      WHILE (n1 < j) & (t[n1] # "}") DO INC(n1) END
    ELSIF At(t, i, len, Stop) & (n1 > n0) THEN
      r := Ropes.Cat(Ropes.AppendChar(r, 0AX), A.S("\useMPgraphic{"));
      r := Ropes.AppendChar(Ropes.Cat(r, Ropes.FromSubchars(t^, n0, n1 - n0)), "}");
      n0 := 0; n1 := 0
    END;
    IF j < len THEN r := Ropes.AppendChar(r, 0AX) END;
    i := j + 1
  END;
  r := Ropes.Cat(Ropes.AppendChar(r, 0AX), A.S(Uncentre));
  RETURN A.NewRawBlock(A.S(w.raw), r)
END RawBlock;

(* HTML *)

(* Whether groff, gs and pdftocairo can be run, looking for them the
   first time; warns once for each that cannot *)
PROCEDURE FoundImage(w: Walker): BOOLEAN;

  PROCEDURE Look(prog: ARRAY OF CHAR);
    VAR m: ARRAY 100 OF CHAR;
  BEGIN
    IF ~R.Found(prog) THEN
      w.found := FALSE;
      m := "Could not convert pic diagrams: check that "; R.Append(m, prog);
      R.Append(m, " is in path."); PdIO.Warn(m)
    END
  END Look;

BEGIN
  IF ~w.checked THEN
    w.checked := TRUE; w.found := TRUE;
    Look("groff"); Look("gs"); Look("pdftocairo")
  END;
  RETURN w.found
END FoundImage;

(* Whether w's temporary directory is there, making it the first time;
   warns if it cannot be made *)
PROCEDURE TempDir(w: Walker): BOOLEAN;
  VAR ok: BOOLEAN;
BEGIN
  IF w.dir = "" THEN
    R.MakeTempDir(w.dir, ok);
    IF ~ok THEN
      w.dir := "";
      PdIO.Warn("Could not convert pic diagram: no temporary directory");
      RETURN FALSE
    END
  END;
  RETURN TRUE
END TempDir;

(* Sets p to w's temporary directory and the file name *)
PROCEDURE TempFile(w: Walker; name: ARRAY OF CHAR; VAR p: ARRAY OF CHAR);
BEGIN
  COPY(w.dir, p); R.Append(p, "/"); R.Append(p, name)
END TempFile;

(* Runs c, with its standard error, and its standard output too if
   both, to the file err; returns whether it ended with status 0, and
   warns, passing on err, if not. prog names the program. *)
PROCEDURE RunStep(c: R.Command; prog: ARRAY OF CHAR; both: BOOLEAN;
    VAR err: ARRAY OF CHAR): BOOLEAN;
  VAR st: INTEGER; m: ARRAY 200 OF CHAR;
BEGIN
  IF both THEN R.AddText(c, " >"); R.Add(c, err); R.AddText(c, " 2>&1")
  ELSE R.AddText(c, " 2>"); R.Add(c, err)
  END;
  st := R.Run(c);
  IF st # 0 THEN
    D.PassOn(err);
    m := "Could not convert pic diagram: "; R.Append(m, prog);
    R.Append(m, " ended with status "); R.AppendInt(m, st);
    R.Append(m, "; it stays a code block");
    PdIO.Warn(m)
  END;
  RETURN st = 0
END RunStep;

(* Reads a number, maybe negative, from t[i ..], after blanks; returns
   whether there was one *)
PROCEDURE Number(VAR t: ARRAY OF CHAR; VAR i: LONGINT; len: LONGINT;
    VAR n: LONGINT): BOOLEAN;
  VAR neg: BOOLEAN; j: LONGINT;
BEGIN
  WHILE (i < len) & (t[i] = " ") DO INC(i) END;
  neg := (i < len) & (t[i] = "-");
  IF neg THEN INC(i) END;
  j := i; n := 0;
  WHILE (i < len) & (t[i] >= "0") & (t[i] <= "9") DO
    n := n * 10 + ORD(t[i]) - ORD("0"); INC(i)
  END;
  IF neg THEN n := -n END;
  RETURN i > j
END Number;

(* Reads the first %%BoundingBox: line of the file name, as gs's bbox
   device writes it, into x0, y0, x1 and y1; returns whether there was
   one that holds something *)
PROCEDURE ReadBox(VAR name: ARRAY OF CHAR; VAR x0, y0, x1, y1: LONGINT): BOOLEAN;
  VAR t: PdIO.Text; len, i: LONGINT;
BEGIN
  IF ~PdIO.Exists(name) THEN RETURN FALSE END;
  PdIO.ReadFile(name, t, len);
  i := 0;
  WHILE i < len DO
    IF At(t, i, len, "%%BoundingBox:") THEN
      INC(i, 14);
      RETURN Number(t^, i, len, x0) & Number(t^, i, len, y0)
        & Number(t^, i, len, x1) & Number(t^, i, len, y1)
        & (x1 > x0) & (y1 > y0)
    END;
    WHILE (i < len) & (t[i] # 0AX) DO INC(i) END;
    INC(i)
  END;
  RETURN FALSE
END ReadBox;

(* Appends the number n, maybe negative, to s *)
PROCEDURE AppendSigned(VAR s: ARRAY OF CHAR; n: LONGINT);
BEGIN
  IF n < 0 THEN R.Append(s, "-"); n := -n END;
  R.AppendInt(s, n)
END AppendSigned;

(* Draws b, as PNG at dpi dots per inch if dpi > 0 and else as SVG,
   into the file out of w's temporary directory; returns whether it
   did, with warnings if not *)
PROCEDURE DrawImage(w: Walker; b: A.CodeBlk; dpi: LONGINT; VAR out: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command; in, pdf, box, crop, err, o, base: R.Path; x0, y0, x1, y1: LONGINT;
    s: ARRAY 100 OF CHAR; lf: ARRAY 8 OF CHAR;
BEGIN
  IF ~TempDir(w) THEN RETURN FALSE END;
  TempFile(w, "picture.roff", in); TempFile(w, "picture.pdf", pdf);
  TempFile(w, "box", box); TempFile(w, "cropped.pdf", crop);
  TempFile(w, "errors", err); TempFile(w, "picture", base);
  COPY(base, out);
  IF dpi > 0 THEN R.Append(out, ".png") ELSE R.Append(out, ".svg") END;
  (* .lf so that pic's messages give the block's own line numbers: 0
     for the .PS line added before it *)
  IF HasPs(b.text) THEN lf := ".lf 1" ELSE lf := ".lf 0" END;
  IF ~D.WriteFile(in, Ropes.Cat(Ropes.AppendChar(Ropes.Cat(
      Ropes.AppendChar(A.S(".pl 100i"), 0AX), A.S(lf)), 0AX), TroffText(b))) THEN
    PdIO.Warn("Could not convert pic diagram: cannot write it for groff");
    RETURN FALSE
  END;
  c := R.New(); R.Add(c, "groff"); R.Add(c, "-p"); R.Add(c, "-Tpdf");
  R.Add(c, "-P-p100i,100i"); R.AddText(c, " <"); R.Add(c, in);
  R.AddText(c, " >"); R.Add(c, pdf);
  IF ~RunStep(c, "groff", FALSE, err) THEN RETURN FALSE END;
  D.PassOn(err);
  (* the bounding box, which gs writes to its standard error; its
     errors go to its standard output *)
  c := R.New(); R.Add(c, "gs"); R.Add(c, "-q"); R.Add(c, "-dSAFER");
  R.Add(c, "-dBATCH"); R.Add(c, "-dNOPAUSE"); R.Add(c, "-sDEVICE=bbox");
  R.Add(c, pdf);
  IF ~RunStep(c, "gs", TRUE, box) THEN RETURN FALSE END;
  IF ~ReadBox(box, x0, y0, x1, y1) THEN
    PdIO.Warn("Could not convert pic diagram: it draws nothing; it stays a code block");
    RETURN FALSE
  END;
  DEC(x0, Margin); DEC(y0, Margin); INC(x1, Margin); INC(y1, Margin);
  c := R.New(); R.Add(c, "gs"); R.Add(c, "-q"); R.Add(c, "-dSAFER");
  R.Add(c, "-dBATCH"); R.Add(c, "-dNOPAUSE"); R.Add(c, "-sDEVICE=pdfwrite");
  s := "-dDEVICEWIDTHPOINTS="; R.AppendInt(s, x1 - x0); R.Add(c, s);
  s := "-dDEVICEHEIGHTPOINTS="; R.AppendInt(s, y1 - y0); R.Add(c, s);
  R.Add(c, "-dFIXEDMEDIA");
  COPY("-sOutputFile=", o); R.Append(o, crop); R.Add(c, o);
  s := "<</PageOffset ["; AppendSigned(s, -x0); R.Append(s, " ");
  AppendSigned(s, -y0); R.Append(s, "]>> setpagedevice");
  R.Add(c, "-c"); R.Add(c, s); R.Add(c, "-f"); R.Add(c, pdf);
  IF ~RunStep(c, "gs", TRUE, err) THEN RETURN FALSE END;
  c := R.New(); R.Add(c, "pdftocairo");
  IF dpi > 0 THEN
    (* pdftocairo adds .png to base *)
    R.Add(c, "-png"); R.Add(c, "-singlefile"); R.Add(c, "-transp");
    R.Add(c, "-r"); s := ""; R.AppendInt(s, dpi); R.Add(c, s);
    R.Add(c, crop); R.Add(c, base)
  ELSE R.Add(c, "-svg"); R.Add(c, crop); R.Add(c, out)
  END;
  RETURN RunStep(c, "pdftocairo", TRUE, err)
END DrawImage;

(* Whether b is to be drawn as PNG: its setting format, the first good
   one, svg (the default) or png; warns of each one that is neither,
   and takes the next (decision 71) *)
PROCEDURE PngSetting(w: Walker; b: A.CodeBlk): BOOLEAN;
  VAR level: INTEGER; s: ARRAY 64 OF CHAR;
BEGIN
  level := 0;
  LOOP
    D.Lookup(w.doc, b, "pic", "format", TRUE, level, s);
    IF (s = "") OR (s = "svg") THEN RETURN FALSE
    ELSIF s = "png" THEN RETURN TRUE
    END;
    D.Ignore("pic", "format", s, "svg or png")
  END
END PngSetting;

(* b's setting dpi, the first good one, a whole number from 1 to MaxDpi,
   or DefaultDpi; warns of each one that is not, and takes the next
   (decision 74) *)
PROCEDURE DpiSetting(w: Walker; b: A.CodeBlk): LONGINT;
  VAR level: INTEGER; s, m: ARRAY 64 OF CHAR; i, n: LONGINT;
BEGIN
  level := 0;
  LOOP
    D.Lookup(w.doc, b, "pic", "dpi", TRUE, level, s);
    IF s = "" THEN RETURN DefaultDpi END;
    i := 0; n := 0;
    WHILE (s[i] >= "0") & (s[i] <= "9") & (n <= MaxDpi) DO
      n := n * 10 + ORD(s[i]) - ORD("0"); INC(i)
    END;
    IF (s[i] = 0X) & (n >= 1) & (n <= MaxDpi) THEN RETURN n END;
    m := "a whole number from 1 to "; R.AppendInt(m, MaxDpi);
    D.Ignore("pic", "dpi", s, m)
  END
END DpiSetting;

(* Whether the text r may read a file, so that its picture can change
   when its text does not (decision 77): it has a .PS line with <, the
   word copy (pic's copy "file") or a line that starts with .so. A plain
   search: a text it takes by mistake is only drawn again. *)
PROCEDURE ReadsFile(r: Rope): BOOLEAN;
  VAR i, len, e: LONGINT;
BEGIN
  IF Ropes.Find(r, "copy", 0) >= 0 THEN RETURN TRUE END;
  len := Ropes.Length(r); i := 0;
  WHILE i < len DO
    e := Ropes.IndexChar(r, 0AX, i);
    IF e < 0 THEN e := len END;
    IF PsAt(r, i, len) & (Ropes.IndexChar(r, "<", i) >= 0)
        & (Ropes.IndexChar(r, "<", i) < e) THEN
      RETURN TRUE
    END;
    IF (e - i >= 3) & (Ropes.Fetch(r, i) = ".") & (Ropes.Fetch(r, i + 1) = "s")
        & (Ropes.Fetch(r, i + 2) = "o") THEN
      RETURN TRUE
    END;
    i := e + 1
  END;
  RETURN FALSE
END ReadsFile;

(* Sets width to the width at which the PNG file path, drawn at dpi
   dots per inch, shows at its picture's size, in CSS's px, 96 to the
   inch, from its IHDR; to "" if it cannot be read *)
PROCEDURE PngWidth(VAR path: ARRAY OF CHAR; dpi: LONGINT; VAR width: ARRAY OF CHAR);
  VAR t: PdIO.Text; len, n, i: LONGINT;
BEGIN
  width[0] := 0X;
  PdIO.ReadFile(path, t, len);
  IF (len >= 24) & (t[1] = "P") & (t[2] = "N") & (t[3] = "G") & (t[12] = "I")
      & (t[13] = "H") & (t[14] = "D") & (t[15] = "R") THEN
    n := 0;
    FOR i := 16 TO 19 DO n := n * 256 + ORD(t[i]) END;
    R.AppendInt(width, (n * 96 + dpi DIV 2) DIV dpi); R.Append(width, "px")
  END
END PngWidth;

(* b drawn as an image, in pic-images, or b if it cannot be: drawn
   unless its file is there already and it reads no file (decisions 75
   and 77) *)
PROCEDURE ImageBlock(w: Walker; b: A.CodeBlk): A.Block;
  VAR path, out: R.Path; dpi: LONGINT; r: Rope; found: BOOLEAN;
    s: ARRAY 64 OF CHAR; width: ARRAY 32 OF CHAR;
BEGIN
  r := b.text;
  IF PngSetting(w, b) THEN
    dpi := DpiSetting(w, b);
    (* the settings are part of the name *)
    s := "format png dpi "; R.AppendInt(s, dpi);
    r := Ropes.Cat(Ropes.AppendChar(r, 0AX), A.S(s));
    D.ImageName(r, ImageDir, "png", path)
  ELSE dpi := 0; D.ImageName(r, ImageDir, "svg", path)
  END;
  IF ~PdIO.Exists(path) OR ReadsFile(b.text) THEN
    IF ~FoundImage(w) OR ~DrawImage(w, b, dpi, out)
        OR ~D.Place(out, path, ImageDir, "pic") THEN
      RETURN b
    END
  END;
  width := "";
  IF dpi > 0 THEN
    r := A.GetKeyVal(b.attr, "width", found);
    IF ~found THEN r := A.GetKeyVal(b.attr, "height", found) END;
    IF ~found THEN PngWidth(path, dpi, width) END
  END;
  RETURN D.ImagePara(b, path, Own, width)
END ImageBlock;

PROCEDURE (w: Walker) Block*(b: A.Block): A.Block;
  VAR out: R.Path;
BEGIN
  IF (b.kind = A.CodeBlock) & A.HasClass(b(A.CodeBlk).attr, "pic") THEN
    IF w.form = Troff THEN RETURN TroffBlock(w, b(A.CodeBlk))
    ELSIF w.form = Html THEN RETURN ImageBlock(w, b(A.CodeBlk))
    ELSIF (w.form = ConTeXt) & Found(w) & Run(w, b(A.CodeBlk), out) THEN
      RETURN RawBlock(w, out)
    END
  END;
  RETURN b
END Block;

(* Draws the pic code blocks of d for the writer to (ms, mom, context
   and html; the others keep them as code blocks). *)
PROCEDURE Draw*(d: A.Doc; to: ARRAY OF CHAR);
  VAR w: Walker;
BEGIN
  NEW(w); w.doc := d; w.checked := FALSE; w.found := FALSE;
  w.coloured := FALSE; w.dir := ""; COPY(to, w.raw); w.marks := NIL;
  IF (to = "ms") OR (to = "mom") THEN w.form := Troff
  ELSIF to = "context" THEN w.form := ConTeXt
  ELSIF to = "html" THEN w.form := Html
  ELSE w.form := None
  END;
  IF to = "ms" THEN MarkHeads(w, d.blocks) END;
  IF w.form # None THEN A.WalkDoc(w, d) END;
  IF w.dir # "" THEN R.RemoveDir(w.dir) END
END Draw;

END PdPic.
