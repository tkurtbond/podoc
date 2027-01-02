MODULE PdMermaid;
(* PdMermaid: draws the document's mermaid code blocks with pomermaid
   (Phase 25, decisions 48 to 51), in place of
   pandoc-mermaid-selenium-filter. It runs as that filter would, given
   with --filter by that name or as pomermaid.

   pomermaid is a program of its own (../pomermaid), found
   in PATH and run once on each CodeBlock with the class mermaid:

   ms, mm,   -t pic, as a raw block of the writer's format, measured in
   mom       the document's font and size: the variables, or else the
             metadata, fontfamily and pointsize, as the templates use
             them (T and 10 for ms and mm, T and 12.5 for mom, by
             default). That pic is groff's own, which poroff's pic does
             not read: for ms and mm with poroff, -t svg, as for the
             others, but in that font and size, with the SVG's width and
             height in points, and its text as outlines, since
             rsvg-convert, which dpdf and podoc run on it, does not
             place text as mutool writes it (Phase 42, decision 145);
             for lout, whose SVGs rsvg-convert makes PNGs of, outlines
             too
   context   -t mp, as a raw context block
   others    -t svg, written to mermaid-images/SHA1.svg, where SHA1 is
             the SHA-1 of the block's text, as the Python filter names
             its PNGs, unless that file is there already; the block
             becomes a paragraph of that image, as with the filter

   Each diagram's settings (decision 52, looked up by PdDiagram) come
   from, first to last:

   - the block's attributes size, subgraphs and font;
   - mermaid.diagrams.ID in the metadata, a map, where ID is the
     block's identifier, with the fields size, subgraphs, width and
     font;
   - the variables mermaid-size, mermaid-subgraphs, mermaid-width and
     mermaid-font, or else those metadata fields;
   - the fields of the metadata map mermaid;
   - for ms, mm and mom, the font and size above.

   size, in points, is pomermaid's --size; for context, the drawing is
   also set in that body font (\switchtobodyfont), which makes it
   smaller or larger. subgraphs, stack or side, is --subgraphs; width,
   a length with i, c or p, is --width; font, a groff font, is --font,
   for ms, mm and mom only. The block's width is not pomermaid's: in HTML
   it is the image's, as with the filter. An SVG drawn with settings
   is named by the SHA-1 of its text and its settings.

   What pomermaid writes to standard error is passed on as warnings. A
   block pomermaid cannot draw stays a code block, with a warning; so
   does every block when pomermaid is not found. The writer's source
   for a PDF runs groff with -p when it holds a pic drawing (PdPdf). *)

IMPORT Ropes, PdIO, R := PdRun, A := PdAst, D := PdDiagram;

CONST
  Pic = 0; Mp = 1; Svg = 2; (* what pomermaid draws *)
  Program = "pomermaid";
  ImageDir = "mermaid-images";
  Own = "size subgraphs font"; (* the settings not copied to the image *)

TYPE
  Rope = Ropes.Rope;
  Name = ARRAY 64 OF CHAR;

  Settings = RECORD (* a diagram's, "" for none *)
    font, size, subgraphs, width: Name;
    outline: BOOLEAN (* an SVG's text drawn as outlines *)
  END;

  Walker = POINTER TO WalkerDesc;
  WalkerDesc = RECORD (A.WalkerDesc)
    form: INTEGER; (* Pic, Mp or Svg *)
    raw: Name; (* the raw blocks' format, for Pic and Mp *)
    doc: A.Doc;
    roff: BOOLEAN; (* whether the writer is ms, mm or mom: the text is
      in the document's font and size *)
    font, size: Name; (* the document's --font and --size, for roff; or
      "" for pomermaid's own *)
    checked, found: BOOLEAN; (* whether pomermaid was looked for, and
      found *)
    dir: R.Path (* the temporary directory, "" until it is made *)
  END;

(* Settings *)

(* Whether s is a groff family name, letters and digits only *)
PROCEDURE IsFamily(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (s[i] >= "0") & (s[i] <= "9") OR (CAP(s[i]) >= "A") & (CAP(s[i]) <= "Z") DO INC(i) END;
  RETURN (i > 0) & (s[i] = 0X)
END IsFamily;

(* Takes a unit "p" (groff's points) or "pt" off the end of s, and
   returns whether s is then a number of points, as pomermaid's --size
   takes it: digits, with a decimal part or none. *)
PROCEDURE Points(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR i, j: INTEGER;
BEGIN
  i := 0; WHILE s[i] # 0X DO INC(i) END;
  IF (i >= 2) & (s[i - 2] = "p") & (s[i - 1] = "t") THEN DEC(i, 2); s[i] := 0X
  ELSIF (i >= 1) & (s[i - 1] = "p") THEN DEC(i); s[i] := 0X
  END;
  j := 0; WHILE (s[j] >= "0") & (s[j] <= "9") DO INC(j) END;
  IF j = 0 THEN RETURN FALSE END;
  IF s[j] = "." THEN
    INC(j); i := j;
    WHILE (s[j] >= "0") & (s[j] <= "9") DO INC(j) END;
    IF j = i THEN RETURN FALSE END
  END;
  RETURN s[j] = 0X
END Points;

(* Whether s is a length pomermaid's --width takes: digits, with a
   decimal part or none, and a unit i, c or p or none *)
PROCEDURE IsLength(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR i, j: INTEGER;
BEGIN
  j := 0; WHILE (s[j] >= "0") & (s[j] <= "9") DO INC(j) END;
  IF j = 0 THEN RETURN FALSE END;
  IF s[j] = "." THEN
    INC(j); i := j;
    WHILE (s[j] >= "0") & (s[j] <= "9") DO INC(j) END;
    IF j = i THEN RETURN FALSE END
  END;
  IF (s[j] = "i") OR (s[j] = "c") OR (s[j] = "p") THEN INC(j) END;
  RETURN s[j] = 0X
END IsLength;

(* Whether s is a good value for the setting key *)
PROCEDURE Good(key: ARRAY OF CHAR; VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR t: Name;
BEGIN
  IF key = "size" THEN COPY(s, t); RETURN Points(t)
  ELSIF key = "subgraphs" THEN RETURN (s = "stack") OR (s = "side")
  ELSIF key = "width" THEN RETURN IsLength(s)
  ELSE RETURN IsFamily(s)
  END
END Good;

(* Sets s to b's setting key, the first good one; warns of each one
   that is not, and takes the next *)
PROCEDURE Get(w: Walker; b: A.CodeBlk; key: ARRAY OF CHAR; VAR s: ARRAY OF CHAR);
  VAR level: INTEGER;
BEGIN
  level := 0;
  LOOP
    D.Lookup(w.doc, b, "mermaid", key, key # "width", level, s);
    IF (s = "") OR Good(key, s) THEN EXIT END;
    IF key = "size" THEN D.Ignore("mermaid", key, s, "a number of points")
    ELSIF key = "subgraphs" THEN D.Ignore("mermaid", key, s, "stack or side")
    ELSIF key = "width" THEN D.Ignore("mermaid", key, s, "a length (a number, with i, c or p)")
    ELSE D.Ignore("mermaid", key, s, "a groff font")
    END
  END;
  IF key = "size" THEN IF Points(s) THEN END END (* the unit off *)
END Get;

(* Sets o to b's settings, checked, for w's writer *)
PROCEDURE GetSettings(w: Walker; b: A.CodeBlk; VAR o: Settings);
BEGIN
  Get(w, b, "size", o.size);
  IF (o.size = "") & w.roff THEN o.size := w.size END;
  Get(w, b, "subgraphs", o.subgraphs);
  Get(w, b, "width", o.width);
  o.outline := (w.form = Svg) & (w.roff OR (w.raw = "lout"));
  o.font := "";
  IF w.roff THEN
    Get(w, b, "font", o.font);
    IF o.font = "" THEN o.font := w.font END
  END
END GetSettings;

(* Sets s to the settings o as pomermaid's options, "" for none *)
PROCEDURE Options(VAR o: Settings; VAR s: ARRAY OF CHAR);
BEGIN
  s[0] := 0X;
  IF o.font # "" THEN R.Append(s, " --font "); R.Append(s, o.font) END;
  IF o.size # "" THEN R.Append(s, " --size "); R.Append(s, o.size) END;
  IF o.subgraphs # "" THEN R.Append(s, " --subgraphs "); R.Append(s, o.subgraphs) END;
  IF o.width # "" THEN R.Append(s, " --width "); R.Append(s, o.width) END;
  IF o.outline THEN R.Append(s, " --svg-text outline") END
END Options;

(* Sets w's font and size from d's fontfamily and pointsize, for
   the writer to (ms, mm or mom), with a warning for one podoc cannot
   use. *)
PROCEDURE Fonts(w: Walker; d: A.Doc; to: ARRAY OF CHAR);
  VAR s: Name; m: ARRAY 200 OF CHAR;
BEGIN
  D.Setting(d, "fontfamily", s);
  IF s = "" THEN w.font := "TR"
  ELSIF IsFamily(s) THEN COPY(s, w.font); R.Append(w.font, "R")
  ELSE
    w.font := "TR";
    m := "podoc draws mermaid diagrams in TR: fontfamily '"; R.Append(m, s);
    R.Append(m, "' is not a groff family"); PdIO.Warn(m)
  END;
  D.Setting(d, "pointsize", s);
  IF to = "mom" THEN w.size := "12.5" ELSE w.size := "10" END;
  IF s = "" THEN
  ELSIF Points(s) THEN COPY(s, w.size)
  ELSE
    m := "podoc draws mermaid diagrams at "; R.Append(m, w.size);
    R.Append(m, " points: pointsize '"); D.Setting(d, "pointsize", s); R.Append(m, s);
    R.Append(m, "' is not a number of points"); PdIO.Warn(m)
  END
END Fonts;

(* Running pomermaid *)

(* Whether pomermaid can be run, looking for it the first time; warns
   once if it cannot *)
PROCEDURE Found(w: Walker): BOOLEAN;
BEGIN
  IF ~w.checked THEN
    w.checked := TRUE; w.found := R.Found(Program);
    IF ~w.found THEN
      PdIO.Warn("Could not convert mermaid diagrams: check that pomermaid is in path.")
    END
  END;
  RETURN w.found
END Found;

(* Adds the shell's operator op, then the path p in quotes, to c *)
PROCEDURE AddRedirect(c: R.Command; op, p: ARRAY OF CHAR);
BEGIN
  R.AddText(c, op); R.Add(c, p)
END AddRedirect;

(* Runs pomermaid on the text of b into the file out of w's temporary
   directory, which it makes the first time; returns whether it drew
   it. *)
PROCEDURE Run(w: Walker; b: A.CodeBlk; VAR o: Settings; VAR out: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command; in, err: R.Path; ok: BOOLEAN; st: INTEGER;
    m: ARRAY 200 OF CHAR;
BEGIN
  IF w.dir = "" THEN
    R.MakeTempDir(w.dir, ok);
    IF ~ok THEN
      w.dir := "";
      PdIO.Warn("Could not convert mermaid diagram: no temporary directory");
      RETURN FALSE
    END
  END;
  COPY(w.dir, in); R.Append(in, "/diagram.mmd");
  COPY(w.dir, err); R.Append(err, "/errors");
  COPY(w.dir, out); R.Append(out, "/diagram.out");
  IF ~D.WriteFile(in, b.text) THEN
    PdIO.Warn("Could not convert mermaid diagram: cannot write it for pomermaid");
    RETURN FALSE
  END;
  c := R.New(); R.Add(c, Program);
  R.Add(c, "-t");
  CASE w.form OF
    Pic: R.Add(c, "pic")
  | Mp: R.Add(c, "mp")
  | Svg: R.Add(c, "svg")
  END;
  IF o.font # "" THEN R.Add(c, "--font"); R.Add(c, o.font) END;
  IF o.size # "" THEN R.Add(c, "--size"); R.Add(c, o.size) END;
  IF o.subgraphs # "" THEN R.Add(c, "--subgraphs"); R.Add(c, o.subgraphs) END;
  IF o.width # "" THEN R.Add(c, "--width"); R.Add(c, o.width) END;
  IF o.outline THEN R.Add(c, "--svg-text"); R.Add(c, "outline") END;
  R.Add(c, "-o"); R.Add(c, out);
  AddRedirect(c, " <", in); AddRedirect(c, " 2>", err);
  st := R.Run(c);
  D.PassOn(err);
  IF st # 0 THEN
    m := "Could not convert mermaid diagram: pomermaid ended with status ";
    R.AppendInt(m, st); R.Append(m, "; it stays a code block");
    PdIO.Warn(m)
  END;
  RETURN st = 0
END Run;

(* The blocks *)

(* The raw block of w's format holding the file out, without its last
   new line; for Mp with a size, set in that body font *)
PROCEDURE RawBlock(w: Walker; VAR o: Settings; VAR out: ARRAY OF CHAR): A.Block;
  VAR t: PdIO.Text; len: LONGINT; r: Rope; s: ARRAY 100 OF CHAR;
BEGIN
  PdIO.ReadFile(out, t, len);
  IF (len > 0) & (t[len - 1] = 0AX) THEN DEC(len) END;
  r := Ropes.FromSubchars(t^, 0, len);
  IF (w.form = Mp) & (o.size # "") THEN
    s := "\start\switchtobodyfont["; R.Append(s, o.size); R.Append(s, "pt]");
    r := Ropes.Cat(Ropes.AppendChar(A.S(s), 0AX), r);
    r := Ropes.Cat(Ropes.AppendChar(r, 0AX), A.S("\par\stop"))
  END;
  RETURN A.NewRawBlock(A.S(w.raw), r)
END RawBlock;

(* b drawn as SVG, in mermaid-images, or b if it cannot be *)
PROCEDURE SvgBlock(w: Walker; b: A.CodeBlk; VAR o: Settings): A.Block;
  VAR r: Rope; path, out: R.Path; opts: ARRAY 300 OF CHAR;
BEGIN
  r := b.text; Options(o, opts);
  IF opts # "" THEN (* the settings are part of the name *)
    r := Ropes.Cat(Ropes.AppendChar(r, 0AX), A.S(opts))
  END;
  D.ImageName(r, ImageDir, "svg", path);
  IF PdIO.Exists(path) THEN RETURN D.ImagePara(b, path, Own, "") END;
  IF ~Found(w) OR ~Run(w, b, o, out) THEN RETURN b END;
  IF w.roff THEN D.SvgPoints(out) END; (* so that its text is o.size *)
  IF ~D.Place(out, path, ImageDir, "mermaid") THEN RETURN b END;
  RETURN D.ImagePara(b, path, Own, "")
END SvgBlock;

PROCEDURE (w: Walker) Block*(b: A.Block): A.Block;
  VAR out: R.Path; o: Settings;
BEGIN
  IF (b.kind = A.CodeBlock) & A.HasClass(b(A.CodeBlk).attr, "mermaid") THEN
    GetSettings(w, b(A.CodeBlk), o);
    IF w.form = Svg THEN RETURN SvgBlock(w, b(A.CodeBlk), o)
    ELSIF Found(w) & Run(w, b(A.CodeBlk), o, out) THEN RETURN RawBlock(w, o, out)
    END
  END;
  RETURN b
END Block;

(* Draws the mermaid code blocks of d with pomermaid, for the writer to
   (ms, mom, context, html, markdown and so on); poroff is whether ms
   and mm are for poroff, not groff. *)
PROCEDURE Draw*(d: A.Doc; to: ARRAY OF CHAR; poroff: BOOLEAN);
  VAR w: Walker;
BEGIN
  NEW(w); w.doc := d; w.checked := FALSE; w.found := FALSE; w.dir := "";
  w.font := ""; w.size := ""; COPY(to, w.raw);
  w.roff := (to = "ms") OR (to = "mm") OR (to = "mom");
  IF w.roff THEN Fonts(w, d, to) END;
  IF w.roff & ((to = "mom") OR ~poroff) THEN w.form := Pic
  ELSIF to = "context" THEN w.form := Mp
  ELSE w.form := Svg
  END;
  A.WalkDoc(w, d);
  IF w.dir # "" THEN R.RemoveDir(w.dir) END
END Draw;

END PdMermaid.
