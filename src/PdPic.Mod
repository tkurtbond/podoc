MODULE PdPic;
(* PdPic: the document's pic code blocks (Phase 29, decisions 62 to
   66, and 67 to 69), drawn when the filter mppic is given with --filter (-F). Without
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
   others    the code block, unchanged (decision 63).

   A .PS line is one that starts with .PS followed by the end of the
   line, a blank or <, as mppic and groff read it: ".PS", ".PS 2 1",
   ".PS <file". mppic is run in podoc's directory, so that a file is
   found as groff finds it.

   The setting text (decision 64), troff (--troff-text, the default) or
   tex (the text is TeX), comes from the first of the block's attribute
   text, pic.diagrams.ID.text, the variable or metadata field pic-text,
   and the field text of the map pic, as PdDiagram looks it up; a value
   that is neither is warned of, and the next is taken.

   mppic is looked for once; if it is not found, there is one warning,
   and the blocks stay code blocks. What mppic writes to its standard
   error is passed on as warnings; a block it ends with a status other
   than 0 for stays a code block, with a warning. podoc never runs a
   picture's sh commands: mppic is given -S. *)

IMPORT Ropes, PdIO, R := PdRun, A := PdAst, D := PdDiagram;

CONST
  None = 0; Troff = 1; ConTeXt = 2; (* what the blocks become *)
  Program = "mppic";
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
    checked, found: BOOLEAN; (* whether mppic was looked for, and found *)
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

PROCEDURE (w: Walker) Block*(b: A.Block): A.Block;
  VAR out: R.Path;
BEGIN
  IF (b.kind = A.CodeBlock) & A.HasClass(b(A.CodeBlk).attr, "pic") THEN
    IF w.form = Troff THEN RETURN TroffBlock(w, b(A.CodeBlk))
    ELSIF (w.form = ConTeXt) & Found(w) & Run(w, b(A.CodeBlk), out) THEN
      RETURN RawBlock(w, out)
    END
  END;
  RETURN b
END Block;

(* Draws the pic code blocks of d for the writer to (ms, mom and
   context; the others keep them as code blocks). *)
PROCEDURE Draw*(d: A.Doc; to: ARRAY OF CHAR);
  VAR w: Walker;
BEGIN
  NEW(w); w.doc := d; w.checked := FALSE; w.found := FALSE;
  w.coloured := FALSE; w.dir := ""; COPY(to, w.raw); w.marks := NIL;
  IF (to = "ms") OR (to = "mom") THEN w.form := Troff
  ELSIF to = "context" THEN w.form := ConTeXt
  ELSE w.form := None
  END;
  IF to = "ms" THEN MarkHeads(w, d.blocks) END;
  IF w.form # None THEN A.WalkDoc(w, d) END;
  IF w.dir # "" THEN R.RemoveDir(w.dir) END
END Draw;

END PdPic.
