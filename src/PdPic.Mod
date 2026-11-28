MODULE PdPic;
(* PdPic: the document's pic code blocks (Phase 29, decisions 62 to
   66), drawn when the filter mppic is given with --filter (-F). Without
   it they stay code blocks.

   Each CodeBlock with the class pic becomes, for the writer to:

   ms, mom   a raw block of the writer's format, for groff's pic: the
             block's text as it is if it has a .PS line, and otherwise
             .PS, the text and .PE. No program is run. The writer's
             source for a PDF runs groff with -p when it holds a .PS
             line (PdPdf).
   others    the code block, unchanged (decision 63).

   A .PS line is one that starts with .PS followed by the end of the
   line, a blank or <, as mppic and groff read it: ".PS", ".PS 2 1",
   ".PS <file". *)

IMPORT Ropes, A := PdAst;

TYPE
  Rope = Ropes.Rope;

  Walker = POINTER TO WalkerDesc;
  WalkerDesc = RECORD (A.WalkerDesc)
    raw: ARRAY 16 OF CHAR (* the raw blocks' format, "" to leave the
      blocks alone *)
  END;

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
PROCEDURE Troff(b: A.CodeBlk): Rope;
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
END Troff;

PROCEDURE (w: Walker) Block*(b: A.Block): A.Block;
BEGIN
  IF (w.raw # "") & (b.kind = A.CodeBlock) & A.HasClass(b(A.CodeBlk).attr, "pic") THEN
    RETURN A.NewRawBlock(A.S(w.raw), Troff(b(A.CodeBlk)))
  END;
  RETURN b
END Block;

(* Draws the pic code blocks of d for the writer to (ms, mom; the
   others keep them as code blocks). *)
PROCEDURE Draw*(d: A.Doc; to: ARRAY OF CHAR);
  VAR w: Walker;
BEGIN
  IF (to = "ms") OR (to = "mom") THEN
    NEW(w); COPY(to, w.raw);
    A.WalkDoc(w, d)
  END
END Draw;

END PdPic.
