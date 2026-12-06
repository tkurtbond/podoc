MODULE PdEq;
(* PdEq: the document's eq code blocks (Phase 32, decisions 94 to 97,
   120 and 121), drawn by polout when the filter polout-eq is given
   with --filter (-F). Without it they stay code blocks; the Lout
   writer sets them itself, with or without the filter (decision 94).

   Each CodeBlock with the class eq holds Lout's @Eq notation. For the
   writers ms, mom and context it becomes a Div with the class eq,
   holding a paragraph of an image, eq-images/SHA1.pdf, where SHA1 is
   the SHA-1 of the block's text, with the block's identifier and
   attributes; the writers set such a Div as a centred display
   (decision 120). The image is made unless it is there already. For
   the other writers the block stays as it is.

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

   polout is looked for once; if it is not found, there is one warning,
   and the blocks stay code blocks. *)

IMPORT Ropes, PdIO, R := PdRun, A := PdAst, D := PdDiagram;

CONST
  Program = "polout";
  ImageDir = "eq-images";
  Before = 3; (* the lines of the file before the block's text *)
  Input = "eq.lout"; (* the file polout reads, in the temporary directory *)

TYPE
  Rope = Ropes.Rope;

  Walker = POINTER TO WalkerDesc;
  WalkerDesc = RECORD (A.WalkerDesc)
    checked, found: BOOLEAN; (* whether polout was looked for, and found *)
    dir: R.Path (* the temporary directory, "" until it is made *)
  END;

(* Whether polout can be run, looking for it the first time; warns once
   if it cannot *)
PROCEDURE Found(w: Walker): BOOLEAN;
BEGIN
  IF ~w.checked THEN
    w.checked := TRUE; w.found := R.Found(Program);
    IF ~w.found THEN
      PdIO.Warn("Could not convert eq blocks: check that polout is in path.")
    END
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

(* b drawn as an image, in eq-images, in a Div with the class eq, or b
   if it cannot be *)
PROCEDURE ImageBlock(w: Walker; b: A.CodeBlk): A.Block;
  VAR path, out: R.Path; attr: A.Attr;
BEGIN
  D.ImageName(b.text, ImageDir, "pdf", path);
  IF ~PdIO.Exists(path) THEN
    IF ~Found(w) OR ~Run(w, b, out) OR ~D.Place(out, path, ImageDir, "eq") THEN
      RETURN b
    END
  END;
  attr := A.NewAttr(NIL); A.AddClass(attr, A.S("eq"));
  RETURN A.NewDiv(attr, D.ImagePara(b, path, "", ""))
END ImageBlock;

PROCEDURE (w: Walker) Block*(b: A.Block): A.Block;
BEGIN
  IF (b.kind = A.CodeBlock) & A.HasClass(b(A.CodeBlk).attr, "eq") THEN
    RETURN ImageBlock(w, b(A.CodeBlk))
  END;
  RETURN b
END Block;

(* Draws the eq code blocks of d for the writer to (ms, mom and
   context; the others keep them as code blocks) *)
PROCEDURE Draw*(d: A.Doc; to: ARRAY OF CHAR);
  VAR w: Walker;
BEGIN
  IF (to = "ms") OR (to = "mom") OR (to = "context") THEN
    NEW(w); w.checked := FALSE; w.found := FALSE; w.dir := "";
    A.WalkDoc(w, d);
    IF w.dir # "" THEN R.RemoveDir(w.dir) END
  END
END Draw;

END PdEq.
