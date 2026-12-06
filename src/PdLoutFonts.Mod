MODULE PdLoutFonts;
(* PdLoutFonts: the fonts of mainfont and monofont for the Lout writer
   (Phase 31.5, decisions 89 and 116 to 119).

   polout reads an OpenType or TrueType font straight from its file,
   declared by an @FontDef in a database file (.ld), never in the
   document itself. Each of the two variables names a font file: podoc
   finds it and its bold, italic and bold italic faces, reads each
   face's PostScript name from its file for @Name, and writes the four
   @FontDefs, of the family PdMain or PdMono, to a database beside the
   output, which the template names by its absolute path.

   A face's file comes from mainfontoptions or monofontoptions, as
   fontspec's BoldFont=, ItalicFont= and BoldItalicFont= (other options
   are not used); a face not given there is looked for under the
   regular file's name with "Regular" replaced by "Bold", "Italic" (or
   "Oblique") or "BoldItalic" (or "BoldOblique"), or with "-Bold" and
   the rest added where the name has no "Regular"; failing that, the
   regular file serves for it, with a warning.

   A name with a "/" is a path, relative to the working directory. A
   bare name is looked for in the working directory, the input's
   directory, the regular face's directory (for the other faces), then
   in ~/.fonts, ~/.local/share/fonts, /usr/share/fonts and
   /usr/local/share/fonts and their subdirectories. *)

IMPORT SYSTEM, Platform, Ropes, A := PdAst, T := PdTemplate,
  C := PdTemplateContext, L := PdLayout, PdShared, PdDiagram, PdGlob,
  PdIO, R := PdRun;

CONST
  PathLen = R.PathLen;
  NameLen = 128;
  Regular = 0; Bold = 1; Italic = 2; BoldItalic = 3;
  MaxTable = 1000000; (* the most of a name table read *)

TYPE
  Path = ARRAY PathLen OF CHAR;
  Rope = Ropes.Rope;
  Family = RECORD
    file: ARRAY 4 OF Path; (* the faces' files, absolute *)
    name: ARRAY 4 OF ARRAY NameLen OF CHAR (* their PostScript names *)
  END;
  Bytes = POINTER TO ARRAY OF CHAR;

VAR
  inputDir, output: Path;

(* Strings *)

PROCEDURE Length(VAR s: ARRAY OF CHAR): LONGINT;
  VAR n: LONGINT;
BEGIN
  n := 0;
  WHILE (n < LEN(s)) & (s[n] # 0X) DO INC(n) END;
  RETURN n
END Length;

PROCEDURE Lower(ch: CHAR): CHAR;
BEGIN
  IF (ch >= "A") & (ch <= "Z") THEN ch := CHR(ORD(ch) + 32) END;
  RETURN ch
END Lower;

(* Whether a and b are the same but for case *)
PROCEDURE SameCI(VAR a: ARRAY OF CHAR; b: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(a)) & (i < LEN(b)) & (a[i] # 0X) & (Lower(a[i]) = Lower(b[i])) DO INC(i) END;
  RETURN ((i = LEN(a)) OR (a[i] = 0X)) & ((i = LEN(b)) OR (b[i] = 0X))
END SameCI;

(* The index of s's last ch, or -1 *)
PROCEDURE Last(VAR s: ARRAY OF CHAR; ch: CHAR): LONGINT;
  VAR i, k: LONGINT;
BEGIN
  k := -1; i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO IF s[i] = ch THEN k := i END; INC(i) END;
  RETURN k
END Last;

(* Whether the file name ends in .otf or .ttf, in either case *)
PROCEDURE FontExt(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR k: LONGINT; ext: ARRAY 8 OF CHAR; i: INTEGER;
BEGIN
  k := Last(s, ".");
  IF (k < 0) OR (Length(s) - k # 4) THEN RETURN FALSE END;
  FOR i := 0 TO 3 DO ext[i] := Lower(s[k + i]) END; ext[4] := 0X;
  RETURN (ext = ".otf") OR (ext = ".ttf")
END FontExt;

(* s[from .. to-1] to t *)
PROCEDURE Slice(VAR s: ARRAY OF CHAR; from, to: LONGINT; VAR t: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (from < to) & (i < LEN(t) - 1) DO t[i] := s[from]; INC(i); INC(from) END;
  t[i] := 0X
END Slice;

(* Paths *)

(* path is name made absolute, from the working directory *)
PROCEDURE Absolute(name: ARRAY OF CHAR; VAR path: ARRAY OF CHAR);
BEGIN
  IF name[0] = "/" THEN COPY(name, path)
  ELSE COPY(Platform.CWD, path); R.Append(path, "/"); R.Append(path, name)
  END
END Absolute;

(* dir is path's directory, "" if it has none *)
PROCEDURE DirOf(VAR path, dir: ARRAY OF CHAR);
  VAR k: LONGINT;
BEGIN
  k := Last(path, "/");
  IF k = 0 THEN COPY("/", dir) ELSIF k > 0 THEN Slice(path, 0, k, dir) ELSE dir[0] := 0X END
END DirOf;

(* Whether dir/name is there; path is it if it is *)
PROCEDURE In(dir, name: ARRAY OF CHAR; VAR path: ARRAY OF CHAR): BOOLEAN;
BEGIN
  IF dir = "" THEN RETURN FALSE END;
  COPY(dir, path); R.Append(path, "/"); R.Append(path, name);
  RETURN PdIO.Exists(path)
END In;

(* Whether name is in dir or any directory below it; path is the first
   found, in PdGlob's order *)
PROCEDURE Below(dir, name: ARRAY OF CHAR; VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR l: PdGlob.List; pat: Path;
BEGIN
  IF (dir = "") OR ~PdIO.Exists(dir) THEN RETURN FALSE END;
  pat := "**/"; R.Append(pat, name);
  PdGlob.Glob(dir, pat, l);
  IF l = NIL THEN RETURN FALSE END;
  COPY(dir, path); R.Append(path, "/"); R.Append(path, l.name^);
  RETURN TRUE
END Below;

(* Finds the font file name, looking in near first (if not ""); path is
   its absolute path *)
PROCEDURE Find(VAR name: ARRAY OF CHAR; near: ARRAY OF CHAR; VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR home, d: Path;
BEGIN
  IF Last(name, "/") >= 0 THEN Absolute(name, path); RETURN PdIO.Exists(path) END;
  Platform.GetEnv("HOME", home);
  IF In(Platform.CWD, name, path) OR In(inputDir, name, path) OR In(near, name, path) THEN
    RETURN TRUE
  END;
  IF home # "" THEN
    d := home; R.Append(d, "/.fonts");
    IF Below(d, name, path) THEN RETURN TRUE END;
    d := home; R.Append(d, "/.local/share/fonts");
    IF Below(d, name, path) THEN RETURN TRUE END
  END;
  RETURN Below("/usr/share/fonts", name, path) OR Below("/usr/local/share/fonts", name, path)
END Find;

(* The font file's name *)

(* Reads n bytes at off of the file h into b; returns whether it could *)
PROCEDURE ReadAt(h: Platform.FileHandle; off, n: LONGINT; VAR b: ARRAY OF CHAR): BOOLEAN;
  VAR got, k: LONGINT;
BEGIN
  IF (n <= 0) OR (n > LEN(b)) OR (Platform.Seek(h, off, Platform.SeekSet) # 0) THEN RETURN FALSE END;
  k := 0;
  WHILE k < n DO
    IF (Platform.Read(h, SYSTEM.ADR(b[k]), n - k, got) # 0) OR (got <= 0) THEN RETURN FALSE END;
    INC(k, got)
  END;
  RETURN TRUE
END ReadAt;

PROCEDURE U16(VAR b: ARRAY OF CHAR; i: LONGINT): LONGINT;
BEGIN
  RETURN ORD(b[i]) * 256 + ORD(b[i + 1])
END U16;

(* A 32-bit offset or length; one past 2^31 - 1 gives -1 *)
PROCEDURE U32(VAR b: ARRAY OF CHAR; i: LONGINT): LONGINT;
BEGIN
  IF ORD(b[i]) >= 128 THEN RETURN -1 END;
  RETURN ((ORD(b[i]) * 256 + ORD(b[i + 1])) * 256 + ORD(b[i + 2])) * 256 + ORD(b[i + 3])
END U32;

(* How good a name record of platform p, encoding e and language g is
   for the PostScript name: Windows Unicode US English first, then other
   Windows Unicode ones, then Macintosh Roman; 0 if none of those *)
PROCEDURE Rank(p, e, g: LONGINT): INTEGER;
BEGIN
  IF (p = 3) & (e = 1) & (g = 409H) THEN RETURN 3
  ELSIF (p = 3) & ((e = 0) OR (e = 1)) THEN RETURN 2
  ELSIF (p = 1) & (e = 0) THEN RETURN 1
  END;
  RETURN 0
END Rank;

(* Sets name to the PostScript name (name ID 6) of the OpenType or
   TrueType font file path, from its name table, and returns TRUE; or
   returns FALSE if the file is not such a font (a collection, .ttc,
   is not), or has no such name. Only the name's printable ASCII
   characters are kept, as a PostScript name has no others. *)
PROCEDURE PostScriptName*(path: ARRAY OF CHAR; VAR name: ARRAY OF CHAR): BOOLEAN;
  VAR h: Platform.FileHandle; p: Path; head: ARRAY 12 OF CHAR; dir, tab: Bytes;
    n, i, off, len, count, store, rec, id, l, o, best, bl, bo, bp, j: LONGINT;
    rank, bestRank: INTEGER; ok: BOOLEAN; e: Platform.ErrorCode; ch: CHAR;
BEGIN
  name[0] := 0X;
  COPY(path, p);
  IF Platform.OldRO(p, h) # 0 THEN RETURN FALSE END;
  ok := ReadAt(h, 0, 12, head) &
    ((head[0] = 0X) & (head[1] = 1X) & (head[2] = 0X) & (head[3] = 0X)
     OR (head[0] = "O") & (head[1] = "T") & (head[2] = "T") & (head[3] = "O")
     OR (head[0] = "t") & (head[1] = "r") & (head[2] = "u") & (head[3] = "e"));
  len := 0; off := 0;
  IF ok THEN
    n := U16(head, 4); ok := n > 0;
    IF ok THEN NEW(dir, n * 16); ok := ReadAt(h, 12, n * 16, dir^) END;
    IF ok THEN
      i := 0;
      WHILE (i < n) & ~((dir[i * 16] = "n") & (dir[i * 16 + 1] = "a") &
          (dir[i * 16 + 2] = "m") & (dir[i * 16 + 3] = "e")) DO INC(i) END;
      ok := i < n;
      IF ok THEN off := U32(dir^, i * 16 + 8); len := U32(dir^, i * 16 + 12) END;
      ok := ok & (off >= 0) & (len >= 6);
      IF len > MaxTable THEN len := MaxTable END
    END
  END;
  IF ok THEN NEW(tab, len); ok := ReadAt(h, off, len, tab^) END;
  e := Platform.Close(h);
  IF ~ok THEN RETURN FALSE END;
  count := U16(tab^, 2); store := U16(tab^, 4);
  bestRank := 0; bl := 0; bo := 0; bp := 0;
  FOR i := 0 TO count - 1 DO
    rec := 6 + i * 12;
    IF rec + 12 <= len THEN
      id := U16(tab^, rec + 6); l := U16(tab^, rec + 8); o := U16(tab^, rec + 10);
      IF (id = 6) & (store + o + l <= len) THEN
        rank := Rank(U16(tab^, rec), U16(tab^, rec + 2), U16(tab^, rec + 4));
        IF rank > bestRank THEN
          bestRank := rank; bp := U16(tab^, rec); bl := l; bo := store + o
        END
      END
    END
  END;
  IF bestRank = 0 THEN RETURN FALSE END;
  j := 0; i := 0;
  WHILE i < bl DO
    IF bp = 3 THEN
      IF (i + 1 < bl) & (tab[bo + i] = 0X) THEN ch := tab[bo + i + 1] ELSE ch := 0X END;
      INC(i, 2)
    ELSE ch := tab[bo + i]; INC(i)
    END;
    IF (ch > " ") & (ch < 7FX) & (j < LEN(name) - 1) THEN name[j] := ch; INC(j) END
  END;
  name[j] := 0X;
  RETURN j > 0
END PostScriptName;

(* The options *)

(* Sets opt[face] from one of fontspec's options, KEY=VALUE, in s[from ..
   to-1]: BoldFont, ItalicFont and BoldItalicFont, in either case *)
PROCEDURE Option(VAR s: ARRAY OF CHAR; from, to: LONGINT; VAR opt: ARRAY OF Path);
  VAR k: LONGINT; key, val: Path;
BEGIN
  k := from;
  WHILE (k < to) & (s[k] # "=") DO INC(k) END;
  IF k < to THEN
    WHILE (from < k) & (s[from] = " ") DO INC(from) END;
    Slice(s, from, k, key);
    WHILE (Length(key) > 0) & (key[Length(key) - 1] = " ") DO key[Length(key) - 1] := 0X END;
    INC(k);
    WHILE (k < to) & (s[k] = " ") DO INC(k) END;
    WHILE (to > k) & (s[to - 1] = " ") DO DEC(to) END;
    Slice(s, k, to, val);
    IF SameCI(key, "BoldFont") THEN opt[Bold] := val
    ELSIF SameCI(key, "ItalicFont") THEN opt[Italic] := val
    ELSIF SameCI(key, "BoldItalicFont") THEN opt[BoldItalic] := val
    END
  END
END Option;

(* The options in r, split at commas *)
PROCEDURE Options(r: Rope; VAR opt: ARRAY OF Path);
  VAR s: Path; i, from: LONGINT;
BEGIN
  IF r = NIL THEN RETURN END;
  Ropes.ToString(Ropes.Trim(r), s);
  from := 0; i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF s[i] = "," THEN Option(s, from, i, opt); from := i + 1 END;
    INC(i)
  END;
  Option(s, from, i, opt)
END Options;

(* The text of a metadata value, or NIL *)
PROCEDURE MetaText(m: A.MetaValue): Rope;
BEGIN
  IF m # NIL THEN
    WITH
      m: A.MetaStringV DO RETURN m.s
    | m: A.MetaInlinesV DO RETURN PdShared.Stringify(m.inlines)
    ELSE
    END
  END;
  RETURN NIL
END MetaText;

(* opt from the variable key, a string or a list, or else from the
   metadata field key *)
PROCEDURE GetOptions(doc: A.Doc; key: ARRAY OF CHAR; VAR opt: ARRAY OF Path);
  VAR v: T.Value; e: T.Entry; m: A.MetaValue; it: A.MetaItem; i: INTEGER;
BEGIN
  FOR i := 0 TO 3 DO opt[i] := "" END;
  v := T.Get(C.variables, key);
  IF v # NIL THEN
    IF v.kind = T.SimpleV THEN Options(L.Render(v.doc, 0), opt)
    ELSIF v.kind = T.ListV THEN
      e := v.items;
      WHILE e # NIL DO
        IF e.value.kind = T.SimpleV THEN Options(L.Render(e.value.doc, 0), opt) END;
        e := e.next
      END
    END
  ELSE
    m := A.GetMeta(doc.meta, key);
    IF (m # NIL) & (m IS A.MetaListV) THEN
      it := m(A.MetaListV).items;
      WHILE it # NIL DO Options(MetaText(it.value), opt); it := it.next END
    ELSE Options(MetaText(m), opt)
    END
  END
END GetOptions;

(* The faces *)

(* Sets guess to the name of a face's file from the regular one's base
   name: "Regular" replaced by with, or with "-" and it added before the
   extension where there is no "Regular" *)
PROCEDURE Guess(VAR base: ARRAY OF CHAR; with: ARRAY OF CHAR; VAR guess: ARRAY OF CHAR);
  VAR i, k, n, dot: LONGINT; rest: Path;
BEGIN
  n := Length(base); dot := Last(base, ".");
  k := -1; i := 0;
  WHILE i + 7 <= dot DO
    IF (base[i] = "R") & (base[i + 1] = "e") & (base[i + 2] = "g") & (base[i + 3] = "u") &
       (base[i + 4] = "l") & (base[i + 5] = "a") & (base[i + 6] = "r") THEN k := i END;
    INC(i)
  END;
  IF k >= 0 THEN
    Slice(base, 0, k, guess); R.Append(guess, with); Slice(base, k + 7, n, rest)
  ELSE
    Slice(base, 0, dot, guess); R.Append(guess, "-"); R.Append(guess, with);
    Slice(base, dot, n, rest)
  END;
  R.Append(guess, rest)
END Guess;

(* Whether a font file for a face named in name could be found and read
   into f's face *)
PROCEDURE Face(VAR f: Family; face: INTEGER; VAR name, near: ARRAY OF CHAR): BOOLEAN;
BEGIN
  RETURN FontExt(name) & Find(name, near, f.file[face]) &
    PostScriptName(f.file[face], f.name[face])
END Face;

(* Warns about key: "KEY: WHAT" *)
PROCEDURE Warn(key, what: ARRAY OF CHAR);
  VAR m: ARRAY PathLen + 200 OF CHAR;
BEGIN
  COPY(key, m); R.Append(m, ": "); R.Append(m, what); PdIO.Warn(m)
END Warn;

(* Fills in f from the variable key (mainfont or monofont) and its
   options; returns whether its regular face was found *)
PROCEDURE Resolve(doc: A.Doc; key: ARRAY OF CHAR; VAR f: Family): BOOLEAN;
  CONST Kept = "; Lout's own font is kept";
  VAR s, near, base, g, okey: Path; opt: ARRAY 4 OF Path; m: ARRAY PathLen + 100 OF CHAR;
    face: INTEGER; found: BOOLEAN; k: LONGINT;
BEGIN
  PdDiagram.Setting(doc, key, s);
  IF s = "" THEN RETURN FALSE END;
  near := "";
  IF ~FontExt(s) THEN
    COPY(s, m); R.Append(m, " is not an OpenType or TrueType file (.otf, .ttf)"); R.Append(m, Kept);
    Warn(key, m); RETURN FALSE
  ELSIF ~Find(s, near, f.file[Regular]) THEN
    m := "the font file "; R.Append(m, s); R.Append(m, " is not found"); R.Append(m, Kept);
    Warn(key, m); RETURN FALSE
  ELSIF ~PostScriptName(f.file[Regular], f.name[Regular]) THEN
    COPY(f.file[Regular], m); R.Append(m, " is not a font podoc can read"); R.Append(m, Kept);
    Warn(key, m); RETURN FALSE
  END;
  DirOf(f.file[Regular], near);
  k := Last(f.file[Regular], "/"); Slice(f.file[Regular], k + 1, Length(f.file[Regular]), base);
  COPY(key, okey); R.Append(okey, "options");
  GetOptions(doc, okey, opt);
  FOR face := Bold TO BoldItalic DO
    IF opt[face] # "" THEN
      found := Face(f, face, opt[face], near);
      IF ~found THEN
        m := "the font file "; R.Append(m, opt[face]);
        R.Append(m, " is not found or cannot be read; ")
      END
    ELSE
      CASE face OF
        Bold: Guess(base, "Bold", g); found := Face(f, face, g, near)
      | Italic:
          Guess(base, "Italic", g); found := Face(f, face, g, near);
          IF ~found THEN Guess(base, "Oblique", g); found := Face(f, face, g, near) END
      | BoldItalic:
          Guess(base, "BoldItalic", g); found := Face(f, face, g, near);
          IF ~found THEN Guess(base, "BoldOblique", g); found := Face(f, face, g, near) END
      END;
      IF ~found THEN
        m := "no ";
        CASE face OF
          Bold: R.Append(m, "bold")
        | Italic: R.Append(m, "italic")
        | BoldItalic: R.Append(m, "bold italic")
        END;
        R.Append(m, " face is found for "); R.Append(m, s); R.Append(m, "; ")
      END
    END;
    IF ~found THEN
      R.Append(m, "the regular face is used for it"); Warn(key, m);
      f.file[face] := f.file[Regular]; f.name[face] := f.name[Regular]
    END
  END;
  RETURN TRUE
END Resolve;

(* The database *)

(* r with s added *)
PROCEDURE Add(VAR r: Rope; s: ARRAY OF CHAR);
BEGIN
  r := Ropes.Cat(r, Ropes.FromString(s))
END Add;

(* r with s added as a Lout quoted string *)
PROCEDURE AddQuoted(VAR r: Rope; VAR s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  r := Ropes.AppendChar(r, 22X); i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO
    IF (s[i] = 22X) OR (s[i] = "\") THEN r := Ropes.AppendChar(r, "\") END;
    r := Ropes.AppendChar(r, s[i]); INC(i)
  END;
  r := Ropes.AppendChar(r, 22X)
END AddQuoted;

(* r with f's four @FontDefs, of the family fam *)
PROCEDURE AddFamily(VAR r: Rope; VAR f: Family; fam: ARRAY OF CHAR);
  VAR face: INTEGER; fn: ARRAY 16 OF CHAR;
BEGIN
  FOR face := Regular TO BoldItalic DO
    CASE face OF
      Regular: fn := "Base" | Bold: fn := "Bold" | Italic: fn := "Slope" | BoldItalic: fn := "BoldSlope"
    END;
    Add(r, "{ @FontDef @Tag { "); Add(r, fam); Add(r, "-"); Add(r, fn);
    Add(r, " } @Family { "); Add(r, fam); Add(r, " } @Face { "); Add(r, fn); Add(r, " }");
    r := Ropes.AppendChar(r, 0AX);
    Add(r, "  @Name { "); Add(r, f.name[face]); Add(r, " } @Metrics { ");
    AddQuoted(r, f.file[face]); Add(r, " } @Mapping { LtLatin1.LCM } }");
    r := Ropes.AppendChar(r, 0AX)
  END
END AddFamily;

(* db is the database's path without its .ld: beside the output, with
   its .lout replaced by -fonts, or podoc-fonts in the working directory
   if the output is standard output (decision 116) *)
PROCEDURE DbName(VAR db: ARRAY OF CHAR);
  VAR n: LONGINT;
BEGIN
  IF (output = "") OR (output = "-") THEN
    COPY(Platform.CWD, db); R.Append(db, "/podoc-fonts");
    PdIO.Warn("the fonts' definitions are written to podoc-fonts.ld, as the output is standard output")
  ELSE
    Absolute(output, db); n := Length(db);
    IF (n > 5) & (db[n - 5] = ".") & (db[n - 4] = "l") & (db[n - 3] = "o") &
       (db[n - 2] = "u") & (db[n - 1] = "t") THEN db[n - 5] := 0X
    END;
    R.Append(db, "-fonts")
  END
END DbName;

(* Exported *)

(* Sets the input file, whose directory is searched for fonts ("" or
   "-" for standard input), and the output file ("" or "-" for standard
   output), beside which the database is written *)
PROCEDURE SetFiles*(input, out: ARRAY OF CHAR);
  VAR p: Path;
BEGIN
  inputDir := "";
  IF (input # "") & (input # "-") THEN Absolute(input, p); DirOf(p, inputDir) END;
  COPY(out, output)
END SetFiles;

(* For a template: finds the fonts of mainfont and monofont, writes
   their database, and sets ctx's lout-fontdb (the database's quoted
   path), lout-mainfont and lout-monofont (their families, PdMain and
   PdMono) for those found *)
PROCEDURE Prepare*(doc: A.Doc; ctx: T.Value);
  VAR main, mono: Family; hasMain, hasMono: BOOLEAN; r, q: Rope; db, ld, qs: Path;
BEGIN
  hasMain := Resolve(doc, "mainfont", main);
  hasMono := Resolve(doc, "monofont", mono);
  IF hasMain OR hasMono THEN
    r := NIL;
    IF hasMain THEN AddFamily(r, main, "PdMain"); C.DefField(ctx, "lout-mainfont", T.NewString("PdMain")) END;
    IF hasMono THEN AddFamily(r, mono, "PdMono"); C.DefField(ctx, "lout-monofont", T.NewString("PdMono")) END;
    DbName(db); COPY(db, ld); R.Append(ld, ".ld");
    IF ~PdDiagram.WriteFile(ld, Ropes.Substring(r, 0, Ropes.Length(r) - 1)) THEN
      PdIO.Fail(ld, "cannot be written", PdIO.IOError)
    END;
    q := NIL; AddQuoted(q, db); Ropes.ToString(q, qs);
    C.DefField(ctx, "lout-fontdb", T.NewString(qs))
  END
END Prepare;

BEGIN
  inputDir := ""; output := ""
END PdLoutFonts.
