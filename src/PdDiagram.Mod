MODULE PdDiagram;
(* PdDiagram: what the diagram filters, PdMermaid and PdPic, share: a
   diagram's settings, looked up as decision 52 says, and running the
   program that draws it.

   A diagram's setting key, for the filter prefix (mermaid or pic),
   comes from the first of these that has it:

   0. the block's attribute key;
   1. PREFIX.diagrams.ID.key in the metadata, where ID is the block's
      identifier;
   2. the variable PREFIX-key (-V), or else that metadata field;
   3. the field key of the metadata map PREFIX. *)

IMPORT SYSTEM, Platform, Ropes, PdIO, R := PdRun, A := PdAst, T := PdTemplate,
  L := PdLayout, C := PdTemplateContext, PdShared;

CONST
  Places* = 4; (* the places a setting is looked for in, 0 .. 3 *)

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

END PdDiagram.
