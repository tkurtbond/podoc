MODULE PdPaper;
(* PdPaper: the page of the roff writers' templates, for mm (both
   engines) and for poroff's ms: its size, from papersize, its margins,
   from margin-left, margin-right, margin-top and margin-bottom, and the
   line length they leave (decision 140). All are worked out here, in
   points, since neither troff can give its template a paper's width,
   and the two know different names. *)

IMPORT Ropes, L := PdLayout, T := PdTemplate, C := PdTemplateContext, PdIO, PdRun;

CONST
  Inch = 72.0D0;
  Side = 90.0D0; (* the side margins, and ms's top and bottom ones:
    1.25 inches, as in pandoc's ms *)
  Letter = 612.0D0; LetterLen = 792.0D0;
  Small = 504.0D0; (* a page narrower than 7 inches has margins in
    proportion to letter's *)
  Least = 36.0D0; (* the shortest line, or height of text, allowed *)

TYPE
  Str = ARRAY 128 OF CHAR;

VAR
  given*: BOOLEAN; (* whether the last Set found a paper size *)
  widthP*, lengthP*: ARRAY 24 OF CHAR; (* and what it is, "396p" *)

PROCEDURE Lower(VAR s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE s[i] # 0X DO
    IF (s[i] >= "A") & (s[i] <= "Z") THEN s[i] := CHR(ORD(s[i]) + 32) END;
    INC(i)
  END
END Lower;

(* Reads a length at s[i], past blanks: a number and i or in, c or cm,
   mm, p or pt, or P or pc (picas, 12 points), as x points *)
PROCEDURE Length(VAR s: ARRAY OF CHAR; VAR i: LONGINT; VAR x: LONGREAL): BOOLEAN;
  VAR scale: LONGREAL; digits: BOOLEAN;

  PROCEDURE Unit(u: ARRAY OF CHAR; points: LONGREAL): BOOLEAN;
    VAR k: LONGINT;
  BEGIN
    k := 0;
    WHILE (u[k] # 0X) & (s[i + k] = u[k]) DO INC(k) END;
    IF u[k] # 0X THEN RETURN FALSE END;
    INC(i, k); x := x * points;
    RETURN TRUE
  END Unit;

BEGIN
  WHILE s[i] = " " DO INC(i) END;
  x := 0.0D0; digits := FALSE;
  WHILE (s[i] >= "0") & (s[i] <= "9") DO
    x := x * 10.0D0 + (ORD(s[i]) - ORD("0")); digits := TRUE; INC(i)
  END;
  IF s[i] = "." THEN
    INC(i); scale := 0.1D0;
    WHILE (s[i] >= "0") & (s[i] <= "9") DO
      x := x + scale * (ORD(s[i]) - ORD("0")); scale := scale / 10.0D0;
      digits := TRUE; INC(i)
    END
  END;
  IF ~digits OR (x > 10000.0D0) THEN RETURN FALSE END;
  WHILE s[i] = " " DO INC(i) END;
  RETURN Unit("in", Inch) OR Unit("i", Inch) OR Unit("cm", Inch / 2.54D0)
    OR Unit("mm", Inch / 25.4D0) OR Unit("c", Inch / 2.54D0)
    OR Unit("pt", 1.0D0) OR Unit("pc", 12.0D0) OR Unit("p", 1.0D0)
    OR Unit("P", 12.0D0)
END Length;

(* Finds the paper called name: its width and length in points *)
PROCEDURE Named(VAR name: ARRAY OF CHAR; VAR w, l: LONGREAL): BOOLEAN;
  VAR found: BOOLEAN;

  PROCEDURE P(n: ARRAY OF CHAR; width, length: LONGREAL);
  BEGIN
    IF name = n THEN w := width; l := length; found := TRUE END
  END P;

BEGIN
  found := FALSE;
  P("letter", 612.0D0, 792.0D0); P("legal", 612.0D0, 1008.0D0);
  P("statement", 396.0D0, 612.0D0); P("halfletter", 396.0D0, 612.0D0);
  P("digest", 396.0D0, 612.0D0); P("executive", 522.0D0, 756.0D0);
  P("tabloid", 792.0D0, 1224.0D0); P("ledger", 1224.0D0, 792.0D0);
  P("a0", 2384.0D0, 3370.0D0); P("a1", 1684.0D0, 2384.0D0);
  P("a2", 1191.0D0, 1684.0D0); P("a3", 842.0D0, 1191.0D0);
  P("a4", 595.0D0, 842.0D0); P("a5", 420.0D0, 595.0D0);
  P("a6", 298.0D0, 420.0D0); P("a7", 210.0D0, 298.0D0);
  P("b0", 2835.0D0, 4008.0D0); P("b1", 2004.0D0, 2835.0D0);
  P("b2", 1417.0D0, 2004.0D0); P("b3", 1001.0D0, 1417.0D0);
  P("b4", 709.0D0, 1001.0D0); P("b5", 499.0D0, 709.0D0);
  P("b6", 354.0D0, 499.0D0); P("b7", 249.0D0, 354.0D0);
  P("c3", 918.0D0, 1298.0D0); P("c4", 649.0D0, 918.0D0);
  P("c5", 459.0D0, 649.0D0); P("c6", 323.0D0, 459.0D0);
  RETURN found
END Named;

(* Reads the paper size s: a name, in any case, one ending in l turned
   to landscape (a4l); or a width and a length, with a blank, a comma or
   an x between them *)
PROCEDURE Size(s: ARRAY OF CHAR; VAR w, l: LONGREAL): BOOLEAN;
  VAR i, n: LONGINT; t: Str; x: LONGREAL;
BEGIN
  i := 0;
  IF Length(s, i, w) THEN
    WHILE s[i] = " " DO INC(i) END;
    IF (s[i] = ",") OR (s[i] = "x") THEN INC(i) END;
    IF ~Length(s, i, l) THEN RETURN FALSE END;
    WHILE s[i] = " " DO INC(i) END;
    RETURN (s[i] = 0X) & (w >= 2.0D0 * Least) & (l >= 2.0D0 * Least)
  END;
  COPY(s, t); Lower(t);
  IF Named(t, w, l) THEN RETURN TRUE END;
  n := 0; WHILE t[n] # 0X DO INC(n) END;
  IF (n > 1) & (t[n - 1] = "l") THEN
    t[n - 1] := 0X;
    IF Named(t, w, l) THEN x := w; w := l; l := x; RETURN TRUE END
  END;
  RETURN FALSE
END Size;

(* Sets s to x points as troff takes them, to a thousandth: "396p" *)
PROCEDURE Points(x: LONGREAL; VAR s: ARRAY OF CHAR);
  VAR n, k, d: LONGINT; i, j: LONGINT; t: ARRAY 16 OF CHAR;
BEGIN
  n := ENTIER(x * 1000.0D0 + 0.5D0); k := n DIV 1000; n := n MOD 1000;
  j := 0; REPEAT t[j] := CHR(ORD("0") + k MOD 10); INC(j); k := k DIV 10 UNTIL k = 0;
  i := 0; WHILE j > 0 DO DEC(j); s[i] := t[j]; INC(i) END;
  IF n # 0 THEN
    s[i] := "."; INC(i); d := 100;
    WHILE n # 0 DO
      s[i] := CHR(ORD("0") + n DIV d); INC(i); n := n MOD d; d := d DIV 10
    END
  END;
  s[i] := "p"; s[i + 1] := 0X
END Points;

(* Sets s to the field key of ctx, and returns TRUE, if it is text *)
PROCEDURE Field(ctx: T.Value; key: ARRAY OF CHAR; VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR v: T.Value; r: Ropes.Rope;
BEGIN
  v := T.Get(ctx, key);
  IF (v = NIL) OR (v.kind # T.SimpleV) THEN RETURN FALSE END;
  r := Ropes.Trim(L.Render(v.doc, 0));
  (* the metadata's text is written for troff: .75in as \&.75in *)
  IF Ropes.HasPrefix(r, "\&") THEN r := Ropes.Substring(r, 2, Ropes.Length(r) - 2) END;
  IF (Ropes.Length(r) = 0) OR (Ropes.Length(r) >= LEN(s)) THEN RETURN FALSE END;
  Ropes.ToString(r, s);
  RETURN TRUE
END Field;

PROCEDURE Ignored(key, s, why: ARRAY OF CHAR);
  VAR m: ARRAY 320 OF CHAR;
BEGIN
  COPY(key, m); PdRun.Append(m, ": "); PdRun.Append(m, s); PdRun.Append(m, why);
  PdIO.Warn(m)
END Ignored;

PROCEDURE Put(ctx: T.Value; key: ARRAY OF CHAR; x: LONGREAL);
  VAR s: ARRAY 24 OF CHAR;
BEGIN
  Points(x, s); C.ResetField(ctx, key, T.NewString(s))
END Put;

(* Sets in the template's fields ctx, each as points ("396p"):
   - paper-width and paper-length, if papersize gives a size;
   - margin-left and line-length;
   - margin-top and margin-bottom, for mm only if they are given, as it
     has its own.
   With no margins given they are 1.25 inches, or in proportion on a
   small page, but ms on paper as wide as letter keeps pandoc's line of
   5.5 inches. What cannot be read, or leaves no room for text, is
   warned about and left out. *)
PROCEDURE Set*(ctx: T.Value; ms: BOOLEAN);
  VAR s: Str; w, l, left, right, top, bottom, side: LONGREAL; tb, sides: BOOLEAN;

  PROCEDURE Margin(key: ARRAY OF CHAR; VAR x: LONGREAL): BOOLEAN;
    VAR y: LONGREAL; i: LONGINT;
  BEGIN
    IF ~Field(ctx, key, s) THEN RETURN FALSE END;
    i := 0;
    IF Length(s, i, y) & (s[i] = 0X) THEN x := y; RETURN TRUE END;
    Ignored(key, s, " is not a length (1i, 2.5cm, 54pt); ignored");
    RETURN FALSE
  END Margin;

BEGIN
  given := FALSE; w := Letter; l := LetterLen;
  IF Field(ctx, "papersize", s) THEN
    IF Size(s, w, l) THEN
      given := TRUE; Points(w, widthP); Points(l, lengthP);
      Put(ctx, "paper-width", w); Put(ctx, "paper-length", l)
    ELSE
      w := Letter; l := LetterLen;
      Ignored("papersize", s, " is not a paper's name, or a width and a height (5.5i 8.5i); ignored")
    END
  END;
  side := Side;
  IF w < Small THEN side := Side * w / Letter END;
  left := side; right := side; top := side; bottom := side;
  sides := Margin("margin-left", left);
  IF Margin("margin-right", right) THEN sides := TRUE END;
  IF ms & ~sides & (w = Letter) THEN right := w - left - 5.5D0 * Inch END;
  IF left + right + Least > w THEN
    PdIO.Warn("margin-left and margin-right leave no room for text; ignored");
    left := side; right := side
  END;
  tb := Margin("margin-top", top);
  IF tb OR ms THEN Put(ctx, "margin-top", top) ELSE C.ResetField(ctx, "margin-top", T.NewBool(FALSE)) END;
  tb := Margin("margin-bottom", bottom);
  IF tb OR ms THEN Put(ctx, "margin-bottom", bottom) ELSE C.ResetField(ctx, "margin-bottom", T.NewBool(FALSE)) END;
  IF top + bottom + Least > l THEN
    PdIO.Warn("margin-top and margin-bottom leave no room for text; ignored");
    IF ms THEN Put(ctx, "margin-top", side); Put(ctx, "margin-bottom", side)
    ELSE C.ResetField(ctx, "margin-top", T.NewBool(FALSE)); C.ResetField(ctx, "margin-bottom", T.NewBool(FALSE))
    END
  END;
  Put(ctx, "margin-left", left); Put(ctx, "line-length", w - left - right)
END Set;

BEGIN
  given := FALSE; widthP := ""; lengthP := ""
END PdPaper.
