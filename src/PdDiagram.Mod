MODULE PdDiagram;
(* PdDiagram: what the diagram filters, PdMermaid, PdPic and PdEq,
   share: a diagram's settings, looked up as decision 52 says, running
   the program that draws it, and the image files drawn for HTML and
   other formats (decisions 49, 54 and 75).

   A diagram's setting key, for the filter prefix (mermaid, pic or eq),
   comes from the first of these that has it:

   0. the block's attribute key;
   1. PREFIX.diagrams.ID.key in the metadata, where ID is the block's
      identifier;
   2. the variable PREFIX-key (-V), or else that metadata field;
   3. the field key of the metadata map PREFIX. *)

IMPORT SYSTEM, Platform, Ropes, PdIO, R := PdRun, A := PdAst, T := PdTemplate,
  L := PdLayout, C := PdTemplateContext, PdShared, PdSha1;

CONST
  Places* = 4; (* the places a setting is looked for in, 0 .. 3 *)
  DefaultDpi* = 192; MaxDpi* = 2400; (* a PNG's resolution (decision 74) *)

TYPE
  Rope = Ropes.Rope;

(* Sets s to the variable key (-V) if it is text, or else to the
   metadata field key of d as plain text; to "" if there is neither. *)
PROCEDURE Setting*(d: A.Doc; key: ARRAY OF CHAR; VAR s: ARRAY OF CHAR);
  VAR v: T.Value; m: A.MetaValue; r: Rope;
BEGIN
  r := NIL;
  v := T.Get(C.variables, key);
  IF (v # NIL) & (v.kind = T.SimpleV) THEN r := L.Render(v.doc, 0)
  ELSE
    m := A.GetMeta(d.meta, key);
    IF m # NIL THEN
      WITH
        m: A.MetaStringV DO r := m.s
      | m: A.MetaInlinesV DO r := PdShared.Stringify(m.inlines)
      ELSE
      END
    END
  END;
  r := Ropes.Trim(r);
  IF r = NIL THEN s[0] := 0X ELSE Ropes.ToString(r, s) END
END Setting;

(* Sets s to m as plain text, if it is a string or inlines, and returns
   TRUE; or returns FALSE. *)
PROCEDURE MetaText(m: A.MetaValue; VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR r: Rope;
BEGIN
  r := NIL;
  IF m # NIL THEN
    WITH
      m: A.MetaStringV DO r := m.s
    | m: A.MetaInlinesV DO r := PdShared.Stringify(m.inlines)
    ELSE RETURN FALSE
    END
  ELSE RETURN FALSE
  END;
  r := Ropes.Trim(r);
  IF r = NIL THEN s[0] := 0X ELSE Ropes.ToString(r, s) END;
  RETURN TRUE
END MetaText;

(* The field key of m, if m is a map; or NIL *)
PROCEDURE Field(m: A.MetaValue; key: ARRAY OF CHAR): A.MetaValue;
BEGIN
  IF (m # NIL) & (m IS A.MetaMapV) THEN RETURN A.GetMeta(m(A.MetaMapV), key) END;
  RETURN NIL
END Field;

(* Sets s to the setting key of the block b of d, for the filter
   prefix, from the first of its places from level on (see the
   module's comment) that has it, and sets level to the next place; or
   s to "" if none has. The block's attribute is not looked at unless
   attr. *)
PROCEDURE Lookup*(d: A.Doc; b: A.CodeBlk; prefix, key: ARRAY OF CHAR; attr: BOOLEAN;
    VAR level: INTEGER; VAR s: ARRAY OF CHAR);
  VAR r: Rope; found: BOOLEAN; map: A.MetaValue; id: ARRAY 64 OF CHAR;
    v: ARRAY 64 OF CHAR;
BEGIN
  s[0] := 0X;
  map := A.GetMeta(d.meta, prefix);
  WHILE level < Places DO
    INC(level);
    CASE level - 1 OF
      0:
        IF attr THEN
          r := A.GetKeyVal(b.attr, key, found);
          IF found THEN
            r := Ropes.Trim(r);
            IF r # NIL THEN Ropes.ToString(r, s) END;
            IF s # "" THEN RETURN END
          END
        END
    | 1:
        IF (b.attr # NIL) & ~Ropes.IsEmpty(b.attr.id)
            & (Ropes.Length(b.attr.id) < LEN(id)) THEN
          Ropes.ToString(b.attr.id, id);
          IF MetaText(Field(Field(Field(map, "diagrams"), id), key), s)
              & (s # "") THEN RETURN END
        END
    | 2:
        COPY(prefix, v); R.Append(v, "-"); R.Append(v, key);
        Setting(d, v, s);
        IF s # "" THEN RETURN END
    | 3:
        IF MetaText(Field(map, key), s) & (s # "") THEN RETURN END
    END
  END;
  s[0] := 0X
END Lookup;

(* Warns that podoc ignores the setting key of the filter prefix, s,
   which is not what what says *)
PROCEDURE Ignore*(prefix, key, s, what: ARRAY OF CHAR);
  VAR m: ARRAY 300 OF CHAR;
BEGIN
  m := "podoc ignores "; R.Append(m, prefix); R.Append(m, " "); R.Append(m, key);
  R.Append(m, " '"); R.Append(m, s); R.Append(m, "': it is not "); R.Append(m, what);
  PdIO.Warn(m)
END Ignore;

(* Whether the block b of d is to be drawn as PNG, for the filter
   prefix: its setting format, the first good one, svg (the default)
   or png; warns of each one that is neither, and takes the next
   (decision 71) *)
PROCEDURE PngSetting*(d: A.Doc; b: A.CodeBlk; prefix: ARRAY OF CHAR): BOOLEAN;
  VAR level: INTEGER; s: ARRAY 64 OF CHAR;
BEGIN
  level := 0;
  LOOP
    Lookup(d, b, prefix, "format", TRUE, level, s);
    IF (s = "") OR (s = "svg") THEN RETURN FALSE
    ELSIF s = "png" THEN RETURN TRUE
    END;
    Ignore(prefix, "format", s, "svg or png")
  END
END PngSetting;

(* The setting dpi of the block b of d, for the filter prefix: the
   first good one, a whole number from 1 to MaxDpi, or DefaultDpi;
   warns of each one that is not, and takes the next (decision 74) *)
PROCEDURE DpiSetting*(d: A.Doc; b: A.CodeBlk; prefix: ARRAY OF CHAR): LONGINT;
  VAR level: INTEGER; s, m: ARRAY 64 OF CHAR; i, n: LONGINT;
BEGIN
  level := 0;
  LOOP
    Lookup(d, b, prefix, "dpi", TRUE, level, s);
    IF s = "" THEN RETURN DefaultDpi END;
    i := 0; n := 0;
    WHILE (s[i] >= "0") & (s[i] <= "9") & (n <= MaxDpi) DO
      n := n * 10 + ORD(s[i]) - ORD("0"); INC(i)
    END;
    IF (s[i] = 0X) & (n >= 1) & (n <= MaxDpi) THEN RETURN n END;
    m := "a whole number from 1 to "; R.AppendInt(m, MaxDpi);
    Ignore(prefix, "dpi", s, m)
  END
END DpiSetting;

(* Passes on the lines of the file err, which need not be there, as
   warnings *)
PROCEDURE PassOn*(VAR err: ARRAY OF CHAR);
  VAR t: PdIO.Text; len, i, j: LONGINT; line: ARRAY 1024 OF CHAR;
BEGIN
  IF ~PdIO.Exists(err) THEN RETURN END;
  PdIO.ReadFile(err, t, len);
  i := 0;
  WHILE i < len DO
    j := 0;
    WHILE (i < len) & (t[i] # 0AX) DO
      IF j < LEN(line) - 1 THEN line[j] := t[i]; INC(j) END;
      INC(i)
    END;
    line[j] := 0X; INC(i);
    IF j > 0 THEN PdIO.Warn(line) END
  END
END PassOn;

(* Writes r and a new line to the file name; returns whether it could.
   (Not through PdIO, whose output may be podoc's own by now.) *)
PROCEDURE WriteFile*(VAR name: ARRAY OF CHAR; r: Rope): BOOLEAN;
  VAR h: Platform.FileHandle; t: PdIO.Text; len: LONGINT; e, e2: Platform.ErrorCode;
BEGIN
  len := Ropes.Length(r);
  NEW(t, len + 1); Ropes.Blit(r, 0, t^, 0, len); t[len] := 0AX;
  IF Platform.New(name, h) # 0 THEN RETURN FALSE END;
  e := Platform.Write(h, SYSTEM.ADR(t[0]), len + 1);
  e2 := Platform.Close(h);
  RETURN (e = 0) & (e2 = 0)
END WriteFile;

(* Image files *)

(* The index just past the value of the attribute name in t[i .. e), if
   it starts at i, after a blank, and its value is a number with no
   unit; else -1 *)
PROCEDURE BareNumber(VAR t: ARRAY OF CHAR; i, e: LONGINT; name: ARRAY OF CHAR): LONGINT;
  VAR k, v: LONGINT;
BEGIN
  IF (t[i - 1] # " ") & (t[i - 1] # 0AX) & (t[i - 1] # 09X) & (t[i - 1] # 0DX) THEN
    RETURN -1
  END;
  k := 0;
  WHILE (name[k] # 0X) & (i + k < e) & (t[i + k] = name[k]) DO INC(k) END;
  IF (name[k] # 0X) OR (i + k + 1 >= e) OR (t[i + k] # "=") OR (t[i + k + 1] # 22X) THEN
    RETURN -1
  END;
  v := i + k + 2; k := v;
  WHILE (k < e) & ((t[k] >= "0") & (t[k] <= "9") OR (t[k] = ".")) DO INC(k) END;
  IF (k > v) & (k < e) & (t[k] = 22X) THEN RETURN k ELSE RETURN -1 END
END BareNumber;

(* Gives the width and height of the svg element of the SVG file path
   the unit pt where they have none (decision 131): pdftocairo from
   poppler 26 writes them in pt, poppler 25 with no unit, which browsers
   take as px, showing the image smaller *)
PROCEDURE SvgPoints*(VAR path: ARRAY OF CHAR);
  VAR t, u: PdIO.Text; len, s, e, i, j, n, k: LONGINT; at: ARRAY 2 OF LONGINT;
    h: Platform.FileHandle; e1, e2: Platform.ErrorCode;
BEGIN
  IF ~PdIO.Exists(path) THEN RETURN END;
  PdIO.ReadFile(path, t, len);
  s := 0;
  WHILE (s + 4 < len) & ~((t[s] = "<") & (t[s + 1] = "s") & (t[s + 2] = "v")
      & (t[s + 3] = "g") & (t[s + 4] <= " ")) DO
    INC(s)
  END;
  IF s + 4 >= len THEN RETURN END;
  e := s; WHILE (e < len) & (t[e] # ">") DO INC(e) END;
  n := 0; i := s + 5;
  WHILE (i < e) & (n < 2) DO
    k := BareNumber(t^, i, e, "width");
    IF k < 0 THEN k := BareNumber(t^, i, e, "height") END;
    IF k >= 0 THEN at[n] := k; INC(n); i := k ELSE INC(i) END
  END;
  IF n = 0 THEN RETURN END;
  NEW(u, len + 2 * n); i := 0; j := 0; k := 0;
  WHILE i < len DO
    IF (k < n) & (i = at[k]) THEN u[j] := "p"; u[j + 1] := "t"; INC(j, 2); INC(k) END;
    u[j] := t[i]; INC(i); INC(j)
  END;
  IF Platform.New(path, h) = 0 THEN
    e1 := Platform.Write(h, SYSTEM.ADR(u[0]), j);
    e2 := Platform.Close(h)
  END
END SvgPoints;

(* Sets path to DIR/SHA1.EXT, where SHA1 is the SHA-1 of r *)
PROCEDURE ImageName*(r: Rope; dir, ext: ARRAY OF CHAR; VAR path: ARRAY OF CHAR);
  VAR t: PdIO.Text; len: LONGINT; hex: ARRAY 41 OF CHAR;
BEGIN
  len := Ropes.Length(r);
  NEW(t, len + 1); Ropes.Blit(r, 0, t^, 0, len); t[len] := 0X;
  PdSha1.Hex(t^, len, hex);
  COPY(dir, path); R.Append(path, "/"); R.Append(path, hex);
  R.Append(path, "."); R.Append(path, ext)
END ImageName;

(* Copies the file out to path, in the directory dir, which it makes if
   it is not there; returns whether it could, with a warning, for the
   filter prefix, if not. *)
PROCEDURE Place*(VAR out, path: ARRAY OF CHAR; dir, prefix: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command; m: ARRAY R.PathLen + 100 OF CHAR;
BEGIN
  c := R.New(); R.AddText(c, "mkdir -p"); R.Add(c, dir); R.AddText(c, " 2>/dev/null");
  IF (R.Run(c) # 0) OR ~R.Copy(out, path) THEN
    m := "Could not convert "; R.Append(m, prefix); R.Append(m, " diagram: cannot write ");
    R.Append(m, path); PdIO.Warn(m);
    RETURN FALSE
  END;
  RETURN TRUE
END Place;

(* Whether the attribute key k is one of the words of drop, which are
   separated by blanks *)
PROCEDURE Dropped(k: Rope; drop: ARRAY OF CHAR): BOOLEAN;
  VAR i, j: INTEGER; w: ARRAY 64 OF CHAR;
BEGIN
  i := 0;
  WHILE drop[i] # 0X DO
    WHILE drop[i] = " " DO INC(i) END;
    j := 0;
    WHILE (drop[i] # 0X) & (drop[i] # " ") DO
      IF j < LEN(w) - 1 THEN w[j] := drop[i]; INC(j) END;
      INC(i)
    END;
    w[j] := 0X;
    IF (j > 0) & Ropes.EqualString(k, w) THEN RETURN TRUE END
  END;
  RETURN FALSE
END Dropped;

(* Sets width to the width at which the PNG file path, drawn at dpi
   dots per inch, shows at its picture's size, in CSS's px, 96 to the
   inch, from its IHDR; to "" if it cannot be read *)
PROCEDURE PngWidth*(VAR path: ARRAY OF CHAR; dpi: LONGINT; VAR width: ARRAY OF CHAR);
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

(* A paragraph of the image at path, with b's identifier and attributes
   but those named in drop, separated by blanks: the filter's own
   settings; and the attribute width, unless it is "" *)
PROCEDURE ImagePara*(b: A.CodeBlk; VAR path: ARRAY OF CHAR; drop, width: ARRAY OF CHAR): A.Block;
  VAR attr: A.Attr; p: A.KeyVal;
BEGIN
  attr := A.NewAttr(b.attr.id); p := b.attr.attrs;
  WHILE p # NIL DO
    IF ~Dropped(p.key, drop) THEN A.AddKeyVal(attr, p.key, p.value) END;
    p := p.next
  END;
  IF width # "" THEN A.AddKeyVal(attr, A.S("width"), A.S(width)) END;
  RETURN A.NewInlinesBlock(A.Para,
    A.NewLink(A.Image, attr, NIL, A.S(path), A.S("")))
END ImagePara;

END PdDiagram.
