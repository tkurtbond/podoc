MODULE PdImages;
(* PdImages: the document's local images, copied, named and converted
   for the output (decision 23, Phase 21).

   Extract does what pandoc 3.10's --extract-media=DIR does
   (Text.Pandoc.Class.IO.extractMedia, MediaBag.insertMedia): it copies
   each local image into DIR, under its own relative path or, if that
   cannot be kept, under the SHA-1 of its contents, and points the
   image at the copy. For ms it also converts the copies that groff
   cannot show to PDF, beside them, and points the images at the PDFs,
   for .PDFPIC. ForMs converts them without --extract-media, into the
   directory beside the ms file. For Lout (ConvertToPng) the images
   polout cannot show, all but PNG, JPEG and PostScript, are converted
   to PNG instead (Phase 31.2). For ms for poroff (ConvertToEps) every
   image but EPS and PostScript is converted to EPS, which dpost
   includes for -mpictures' .BP (decision 127); for poroff through
   dpdf (SetDpdf, decisions 132 and 133) PDF, PNG, JPEG and SVG stay,
   and the other images are converted to PDF. Convert converts one
   image to PDF;
   PdPdf uses it for the images of a PDF made with groff or pdfroff,
   and with groff for PostScript images too (decision 26). *)

IMPORT Ropes, Strings, A := PdAst, PdIO, R := PdRun, PdMime, PdSha1;

CONST
  Missing = 0; Local = 1; (* Item.state *)

TYPE
  Rope = Ropes.Rope;
  Path = R.Path;

  (* a local image of the document, by its canonical path *)
  Item = POINTER TO ItemDesc;
  ItemDesc = RECORD
    key: Rope; (* the canonical path *)
    src: Rope; (* the path as first written; Extract makes it the copy's *)
    shown: Rope; (* the path as first written, for warnings *)
    state: INTEGER;
    convert: BOOLEAN; (* whether it is to be converted, to PDF or PNG *)
    url: Rope; (* what the image becomes, or NIL if it stays *)
    next: Item
  END;

  (* a file name used in the output directory *)
  Name = POINTER TO NameDesc;
  NameDesc = RECORD
    s: Rope;
    next: Name
  END;

  Collector = POINTER TO CollectorDesc;
  CollectorDesc = RECORD (A.WalkerDesc) END;

  Rewriter = POINTER TO RewriterDesc;
  RewriterDesc = RECORD (A.WalkerDesc)
    replace: BOOLEAN (* whether a missing image becomes its description *)
  END;

VAR
  items, last: Item;
  names: Name;
  convertMs: BOOLEAN; (* whether Collect marks images to convert *)
  convertPs: BOOLEAN; (* whether it marks PostScript too (for mom) *)
  convertPng: BOOLEAN; (* whether it converts to PNG (for Lout) *)
  convertEps: BOOLEAN; (* whether it converts for poroff *)
  dpdf: BOOLEAN; (* whether poroff's PDF is dpdf's, not ps2pdf's (decision 132) *)

(* Paths *)

(* Whether url has a scheme (http:, data:, file: and the like) *)
PROCEDURE HasScheme*(VAR url: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT; ch: CHAR;
BEGIN
  ch := CAP(url[0]);
  IF (ch < "A") OR (ch > "Z") THEN RETURN FALSE END;
  i := 1;
  LOOP
    ch := CAP(url[i]);
    IF ch = ":" THEN RETURN i > 1 (* not a DOS drive letter *)
    ELSIF ~(((ch >= "A") & (ch <= "Z")) OR ((ch >= "0") & (ch <= "9"))
            OR (ch = "+") OR (ch = "-") OR (ch = ".")) THEN
      RETURN FALSE
    END;
    INC(i)
  END
END HasScheme;

(* Sets ext to the extension of the last part of the path p, with its
   ".", or "" *)
PROCEDURE Extension*(VAR p: ARRAY OF CHAR; VAR ext: ARRAY OF CHAR);
  VAR i, dot, k: LONGINT;
BEGIN
  i := 0; dot := -1;
  WHILE (i < LEN(p)) & (p[i] # 0X) DO
    IF p[i] = "." THEN dot := i ELSIF p[i] = "/" THEN dot := -1 END;
    INC(i)
  END;
  k := 0;
  IF dot >= 0 THEN
    i := dot;
    WHILE (p[i] # 0X) & (k < LEN(ext) - 1) DO ext[k] := p[i]; INC(i); INC(k) END
  END;
  ext[k] := 0X
END Extension;

(* Whether the extension ext is s, ignoring case; s is lower case *)
PROCEDURE IsExt*(VAR ext: ARRAY OF CHAR; s: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT; ch: CHAR;
BEGIN
  i := 0;
  LOOP
    ch := ext[i];
    IF (ch >= "A") & (ch <= "Z") THEN ch := CHR(ORD(ch) + 32) END;
    IF ch # s[i] THEN RETURN FALSE END;
    IF ch = 0X THEN RETURN TRUE END;
    INC(i)
  END
END IsExt;

(* Whether the image at path is one groff cannot show and podoc
   converts to PDF: its extension's MIME type is an image's, ignoring
   case (SVG, PNG, JPEG and the like; not .pdf, .ps or .eps) *)
PROCEDURE Convertible*(VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR ext: Path; i: LONGINT;
BEGIN
  Extension(path, ext);
  IF ext = "" THEN RETURN FALSE END;
  (* Category takes the extension without its dot *)
  i := 0; WHILE ext[i] # 0X DO ext[i] := ext[i + 1]; INC(i) END;
  RETURN PdMime.Category(ext) = PdMime.Image
END Convertible;

(* Whether the image at path is PostScript, which the ms writer shows
   with .PSPIC: its extension is .eps or .ps, matched exactly, as
   pandoc's ms writer matches it. groff -Tpdf (gropdf) ignores .PSPIC,
   so for PDF made with groff these are converted (decision 26). *)
PROCEDURE PostScript*(VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR ext: Path;
BEGIN
  Extension(path, ext);
  RETURN (ext = ".eps") OR (ext = ".ps")
END PostScript;

(* Whether the image at path is one polout cannot show and podoc
   converts to PNG: an image or a PDF, by its extension, ignoring case,
   but not PNG or JPEG (nor PostScript, which polout shows) *)
PROCEDURE ForPng*(VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR ext: Path;
BEGIN
  Extension(path, ext);
  IF IsExt(ext, ".png") OR IsExt(ext, ".jpg") OR IsExt(ext, ".jpeg") THEN RETURN FALSE END;
  RETURN IsExt(ext, ".pdf") OR Convertible(path)
END ForPng;

(* Whether the image at path is one poroff's dpdf shows as it is, by
   its extension, ignoring case: PDF, PNG, JPEG, SVG, or PostScript
   (.eps and .ps) (decision 133) *)
PROCEDURE ForDpdf*(VAR path: ARRAY OF CHAR): BOOLEAN;
  VAR ext: Path;
BEGIN
  Extension(path, ext);
  RETURN IsExt(ext, ".pdf") OR IsExt(ext, ".png") OR IsExt(ext, ".jpg")
    OR IsExt(ext, ".jpeg") OR IsExt(ext, ".svg") OR PostScript(path)
END ForDpdf;

(* Whether ch separates the parts of a path *)
PROCEDURE Sep(ch: CHAR): BOOLEAN;
BEGIN RETURN (ch = "/") OR (ch = "\")
END Sep;

(* Sets s to the path p as pandoc canonicalizes it (filepath's
   normalise, "\" made "/"): repeated "/" and "." parts dropped *)
PROCEDURE Normalise(VAR p, s: ARRAY OF CHAR);
  VAR i, k, start: LONGINT; trail: BOOLEAN;
BEGIN
  i := 0; k := 0; trail := FALSE;
  IF Sep(p[0]) THEN s[0] := "/"; k := 1 END;
  WHILE p[i] # 0X DO
    IF Sep(p[i]) THEN INC(i); trail := TRUE
    ELSE
      start := i;
      WHILE (p[i] # 0X) & ~Sep(p[i]) DO INC(i) END;
      IF (i - start = 1) & (p[start] = ".") THEN trail := TRUE
      ELSE
        IF (k > 0) & (s[k - 1] # "/") THEN s[k] := "/"; INC(k) END;
        WHILE start < i DO s[k] := p[start]; INC(k); INC(start) END;
        trail := FALSE
      END
    END
  END;
  IF trail & (k > 0) & (s[k - 1] # "/") THEN s[k] := "/"; INC(k) END;
  IF k = 0 THEN s[0] := "."; k := 1 END;
  s[k] := 0X
END Normalise;

(* Whether s contains t *)
PROCEDURE Contains(VAR s: ARRAY OF CHAR; t: ARRAY OF CHAR): BOOLEAN;
  VAR i, j: LONGINT;
BEGIN
  i := 0;
  WHILE s[i] # 0X DO
    j := 0;
    WHILE (t[j] # 0X) & (s[i + j] = t[j]) DO INC(j) END;
    IF t[j] = 0X THEN RETURN TRUE END;
    INC(i)
  END;
  RETURN FALSE
END Contains;

(* Sets p to the directory dir and the name, joined as pandoc's
   Posix.</> joins them *)
PROCEDURE Join(VAR dir, name, p: ARRAY OF CHAR);
  VAR n: LONGINT;
BEGIN
  COPY(dir, p);
  n := 0; WHILE p[n] # 0X DO INC(n) END;
  IF (n > 0) & (p[n - 1] # "/") THEN R.Append(p, "/") END;
  R.Append(p, name)
END Join;

(* Sets dir to the directory part of the path p, "" if it has none *)
PROCEDURE DirName(VAR p, dir: ARRAY OF CHAR);
  VAR i, slash: LONGINT;
BEGIN
  i := 0; slash := -1;
  WHILE p[i] # 0X DO IF p[i] = "/" THEN slash := i END; INC(i) END;
  IF slash = 0 THEN COPY("/", dir)
  ELSE
    i := 0; WHILE i < slash DO dir[i] := p[i]; INC(i) END;
    IF slash < 0 THEN dir[0] := 0X ELSE dir[slash] := 0X END
  END
END DirName;

(* Makes the directory dir and those above it; returns whether it
   could. *)
PROCEDURE MakeDirs(VAR dir: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command;
BEGIN
  IF dir = "" THEN RETURN TRUE END;
  c := R.New(); R.AddText(c, "mkdir -p"); R.Add(c, dir); R.AddText(c, " 2>/dev/null");
  RETURN R.Run(c) = 0
END MakeDirs;

(* Sets name to the name pandoc gives the image at path when it cannot
   keep the path: the SHA-1 of its contents and the extension of its
   MIME type (insertMedia's hashpath) *)
PROCEDURE HashName(VAR path, name: ARRAY OF CHAR);
  VAR t: PdIO.Text; len, i: LONGINT; empty: ARRAY 1 OF CHAR;
    p, ext, canon: Path;
BEGIN
  PdIO.ReadFile(path, t, len);
  IF len = 0 THEN PdSha1.Hex(empty, 0, name) ELSE PdSha1.Hex(t^, len, name) END;
  COPY(path, p); Extension(p, ext);
  IF ext = ".gz" THEN
    i := 0; WHILE p[i] # 0X DO INC(i) END;
    p[i - 3] := 0X; Extension(p, ext)
  END;
  IF ext = "" THEN PdMime.Canonical("", canon)
  ELSE
    i := 0; WHILE ext[i + 1] # 0X DO ext[i] := ext[i + 1]; INC(i) END;
    ext[i] := 0X;
    PdMime.Canonical(ext, canon)
  END;
  R.Append(name, "."); R.Append(name, canon)
END HashName;

(* Converting *)

(* Whether the command c succeeds, its output and errors discarded *)
PROCEDURE Quiet(c: R.Command): BOOLEAN;
BEGIN
  R.AddText(c, " </dev/null >/dev/null 2>&1");
  RETURN R.Run(c) = 0
END Quiet;

(* Converts the bitmap src to the PDF out with ImageMagick: prog is
   "magick" or ImageMagick 6's "convert", ident its identify command.
   An image with no resolution of its own is given 96 dpi. *)
PROCEDURE Magick(VAR src, out: ARRAY OF CHAR; prog, ident: ARRAY OF CHAR): BOOLEAN;
  VAR c: R.Command;
BEGIN
  c := R.New(); R.AddText(c, "if "); R.AddText(c, ident);
  R.AddText(c, " -format '%U\n'"); R.Add(c, src);
  R.AddText(c, " 2>/dev/null | head -n 1 | grep -qx Undefined; then ");
  R.Add(c, prog); R.AddText(c, " -units PixelsPerInch -density 96");
  R.Add(c, src); R.Add(c, out);
  R.AddText(c, "; else "); R.Add(c, prog); R.Add(c, src); R.Add(c, out);
  R.AddText(c, "; fi");
  RETURN Quiet(c)
END Magick;

(* Converts the image src to the PDF out: SVG with rsvg-convert, as
   pandoc's convertImage does, but for groff (groff TRUE) as PDF 1.4,
   which gropdf can read, if rsvg-convert can write it; PostScript
   (.eps and .ps) with Ghostscript, as PDF 1.4 cropped to the bounding
   box (decision 26); any other image with the first of img2pdf and
   magick (or ImageMagick 6's convert) that is found and succeeds.
   (GraphicsMagick's PDFs have an object gropdf refuses, so gm is not
   used.) Returns whether it converted the image; if not, warns, naming
   it shown, its path in the document, as src may be a copy. *)
PROCEDURE Convert*(VAR src, out, shown: ARRAY OF CHAR; groff: BOOLEAN): BOOLEAN;
  VAR ext: Path; m: ARRAY R.PathLen + 100 OF CHAR; tried: BOOLEAN;

  PROCEDURE Rsvg(format: ARRAY OF CHAR): BOOLEAN;
    VAR c: R.Command;
  BEGIN
    c := R.New(); R.Add(c, "rsvg-convert");
    R.Add(c, "-f"); R.Add(c, format); R.Add(c, "-a");
    R.Add(c, "--dpi-x"); R.Add(c, "96"); R.Add(c, "--dpi-y"); R.Add(c, "96");
    R.Add(c, "-o"); R.Add(c, out); R.Add(c, src);
    RETURN Quiet(c)
  END Rsvg;

  PROCEDURE Img2pdf(): BOOLEAN;
    VAR c: R.Command;
  BEGIN
    c := R.New(); R.Add(c, "img2pdf"); R.Add(c, "-o"); R.Add(c, out); R.Add(c, src);
    RETURN Quiet(c)
  END Img2pdf;

  PROCEDURE Gs(): BOOLEAN;
    VAR c: R.Command; o: ARRAY R.PathLen + 16 OF CHAR;
  BEGIN
    c := R.New(); R.Add(c, "gs");
    R.Add(c, "-q"); R.Add(c, "-dSAFER"); R.Add(c, "-dBATCH"); R.Add(c, "-dNOPAUSE");
    R.Add(c, "-sDEVICE=pdfwrite"); R.Add(c, "-dEPSCrop");
    R.Add(c, "-dCompatibilityLevel=1.4");
    o := "-sOutputFile="; R.Append(o, out); R.Add(c, o);
    R.Add(c, src);
    RETURN Quiet(c)
  END Gs;

BEGIN
  m := "Could not convert image "; R.Append(m, shown);
  IF PostScript(src) THEN
    IF ~R.Found("gs") THEN
      R.Append(m, ": check that gs is in path.");
      PdIO.Warn(m); RETURN FALSE
    END;
    IF Gs() THEN RETURN TRUE END;
    R.Append(m, ": conversion from PostScript failed"); PdIO.Warn(m);
    RETURN FALSE
  END;
  Extension(src, ext);
  IF IsExt(ext, ".svg") THEN
    IF ~R.Found("rsvg-convert") THEN
      R.Append(m, ": check that rsvg-convert is in path.");
      PdIO.Warn(m); RETURN FALSE
    END;
    IF groff & Rsvg("pdf1.4") OR Rsvg("pdf") THEN RETURN TRUE END;
    R.Append(m, ": conversion from SVG failed"); PdIO.Warn(m);
    RETURN FALSE
  END;
  tried := FALSE;
  IF R.Found("img2pdf") THEN
    tried := TRUE;
    IF Img2pdf() THEN RETURN TRUE END
  END;
  IF R.Found("magick") THEN
    tried := TRUE;
    IF Magick(src, out, "magick", "magick identify") THEN RETURN TRUE END
  ELSIF R.Found("convert") & R.Found("identify") THEN
    tried := TRUE;
    IF Magick(src, out, "convert", "identify") THEN RETURN TRUE END
  END;
  IF tried THEN R.Append(m, ": conversion to PDF failed")
  ELSE R.Append(m, ": check that img2pdf or magick is in path.")
  END;
  PdIO.Warn(m);
  RETURN FALSE
END Convert;

(* Converts the image src to the PNG out, for polout, which draws a
   PNG at the density it records: a PDF with pdftocairo at 192 dpi; SVG
   first to PDF, as Convert converts it; any other image with magick
   (or ImageMagick 6's convert), at 96 dpi if it records none. Returns
   whether it converted the image; if not, warns, naming it shown. *)
PROCEDURE ConvertPng*(VAR src, out, shown: ARRAY OF CHAR): BOOLEAN;
  VAR ext, dir, pdf: Path; m: ARRAY R.PathLen + 100 OF CHAR; ok: BOOLEAN;

  (* The PDF in to out with pdftocairo *)
  PROCEDURE Cairo(VAR in: ARRAY OF CHAR): BOOLEAN;
    VAR c: R.Command; base: Path; n: LONGINT;
  BEGIN
    IF ~R.Found("pdftocairo") THEN
      R.Append(m, ": check that pdftocairo is in path."); PdIO.Warn(m);
      RETURN FALSE
    END;
    (* pdftocairo adds .png to the name it is given *)
    COPY(out, base); n := 0; WHILE base[n] # 0X DO INC(n) END;
    IF n > 4 THEN base[n - 4] := 0X END;
    c := R.New(); R.Add(c, "pdftocairo"); R.Add(c, "-png"); R.Add(c, "-singlefile");
    R.Add(c, "-r"); R.Add(c, "192"); R.Add(c, in); R.Add(c, base);
    IF Quiet(c) THEN RETURN TRUE END;
    R.Append(m, ": conversion from PDF failed"); PdIO.Warn(m);
    RETURN FALSE
  END Cairo;

BEGIN
  m := "Could not convert image "; R.Append(m, shown);
  Extension(src, ext);
  IF IsExt(ext, ".pdf") THEN RETURN Cairo(src) END;
  IF IsExt(ext, ".svg") THEN
    R.MakeTempDir(dir, ok);
    IF ~ok THEN
      R.Append(m, ": no temporary directory"); PdIO.Warn(m); RETURN FALSE
    END;
    COPY(dir, pdf); R.Append(pdf, "/image.pdf");
    ok := Convert(src, pdf, shown, FALSE) & Cairo(pdf);
    R.RemoveDir(dir);
    RETURN ok
  END;
  IF R.Found("magick") THEN
    IF Magick(src, out, "magick", "magick identify") THEN RETURN TRUE END
  ELSIF R.Found("convert") & R.Found("identify") THEN
    IF Magick(src, out, "convert", "identify") THEN RETURN TRUE END
  ELSE
    R.Append(m, ": check that magick is in path."); PdIO.Warn(m);
    RETURN FALSE
  END;
  R.Append(m, ": conversion to PNG failed"); PdIO.Warn(m);
  RETURN FALSE
END ConvertPng;

(* Converts the image src to the EPS out, for dpost (decision 127): a
   PDF's first page with pdftops -eps; any other image first to PDF, as
   Convert converts it. Returns whether it converted the image; if not,
   warns, naming it shown. *)
PROCEDURE ConvertEps*(VAR src, out, shown: ARRAY OF CHAR): BOOLEAN;
  VAR ext, dir, pdf: Path; m: ARRAY R.PathLen + 100 OF CHAR; ok: BOOLEAN;

  PROCEDURE Pdftops(VAR in: ARRAY OF CHAR): BOOLEAN;
    VAR c: R.Command;
  BEGIN
    IF ~R.Found("pdftops") THEN
      R.Append(m, ": check that pdftops is in path."); PdIO.Warn(m);
      RETURN FALSE
    END;
    c := R.New(); R.Add(c, "pdftops"); R.Add(c, "-eps"); R.Add(c, "-f"); R.Add(c, "1");
    R.Add(c, "-l"); R.Add(c, "1"); R.Add(c, in); R.Add(c, out);
    IF Quiet(c) THEN RETURN TRUE END;
    R.Append(m, ": conversion from PDF failed"); PdIO.Warn(m);
    RETURN FALSE
  END Pdftops;

BEGIN
  m := "Could not convert image "; R.Append(m, shown);
  Extension(src, ext);
  IF IsExt(ext, ".pdf") THEN RETURN Pdftops(src) END;
  R.MakeTempDir(dir, ok);
  IF ~ok THEN
    R.Append(m, ": no temporary directory"); PdIO.Warn(m); RETURN FALSE
  END;
  COPY(dir, pdf); R.Append(pdf, "/image.pdf");
  ok := Convert(src, pdf, shown, FALSE) & Pdftops(pdf);
  R.RemoveDir(dir);
  RETURN ok
END ConvertEps;

(* Sets w and h to the size in points of the EPS or PostScript file at
   path, from its first %%BoundingBox comment with four numbers (not
   "(atend)"); returns FALSE if it has none or cannot be read. For
   poroff's .BP, whose frame is 3 inches high unless told (decision
   127). *)
PROCEDURE EpsSize*(VAR path: ARRAY OF CHAR; VAR w, h: LONGREAL): BOOLEAN;
  VAR t: PdIO.Text; len, i: LONGINT; n: ARRAY 4 OF LONGREAL; k: INTEGER;
    key: ARRAY 16 OF CHAR;

  (* The number, perhaps signed or with a fraction, at t[i], skipping
     blanks before it, in x *)
  PROCEDURE Number(VAR x: LONGREAL): BOOLEAN;
    VAR neg, any: BOOLEAN; f: LONGREAL;
  BEGIN
    WHILE (i < len) & ((t[i] = " ") OR (t[i] = 09X)) DO INC(i) END;
    neg := (i < len) & (t[i] = "-");
    IF neg OR (i < len) & (t[i] = "+") THEN INC(i) END;
    x := 0; any := FALSE;
    WHILE (i < len) & (t[i] >= "0") & (t[i] <= "9") DO
      x := x * 10 + (ORD(t[i]) - ORD("0")); INC(i); any := TRUE
    END;
    IF (i < len) & (t[i] = ".") THEN
      INC(i); f := 0.1D0;
      WHILE (i < len) & (t[i] >= "0") & (t[i] <= "9") DO
        x := x + f * (ORD(t[i]) - ORD("0")); f := f / 10; INC(i); any := TRUE
      END
    END;
    IF neg THEN x := -x END;
    RETURN any
  END Number;

BEGIN
  IF ~PdIO.Exists(path) THEN RETURN FALSE END;
  PdIO.ReadFile(path, t, len);
  key := "%%BoundingBox:";
  i := 0;
  WHILE i < len DO
    k := 0;
    WHILE (key[k] # 0X) & (i + k < len) & (t[i + k] = key[k]) DO INC(k) END;
    IF key[k] = 0X THEN
      INC(i, k); k := 0;
      WHILE (k < 4) & Number(n[k]) DO INC(k) END;
      IF (k = 4) & (n[2] > n[0]) & (n[3] > n[1]) THEN
        w := n[2] - n[0]; h := n[3] - n[1]; RETURN TRUE
      END
    END;
    (* the next line *)
    WHILE (i < len) & (t[i] # 0AX) & (t[i] # 0DX) DO INC(i) END;
    WHILE (i < len) & ((t[i] = 0AX) OR (t[i] = 0DX)) DO INC(i) END
  END;
  RETURN FALSE
END EpsSize;

(* Sets w and h to the size in points of the first page of the PDF at
   path, as pdfinfo reports it ("Page size: 595.28 x 841.89 pts");
   returns FALSE, with no warning, if pdfinfo is not found or cannot
   read it. For mom's .PDF_IMAGE, which needs a size (decision 27). *)
PROCEDURE PageSize*(VAR path: ARRAY OF CHAR; VAR w, h: LONGREAL): BOOLEAN;
  VAR dir, out: Path; ok: BOOLEAN; c: R.Command; t: PdIO.Text; len, i: LONGINT;

  (* The number at t[i], skipping spaces before it, in x *)
  PROCEDURE Number(VAR x: LONGREAL): BOOLEAN;
    VAR s: ARRAY 32 OF CHAR; k: LONGINT;
  BEGIN
    WHILE (i < len) & (t[i] = " ") DO INC(i) END;
    k := 0;
    WHILE (i < len) & (k < LEN(s) - 1) & ((t[i] >= "0") & (t[i] <= "9") OR (t[i] = ".")) DO
      s[k] := t[i]; INC(k); INC(i)
    END;
    s[k] := 0X;
    IF k = 0 THEN RETURN FALSE END;
    Strings.StrToLongReal(s, x);
    RETURN x > 0
  END Number;

BEGIN
  IF ~R.Found("pdfinfo") THEN RETURN FALSE END;
  R.MakeTempDir(dir, ok);
  IF ~ok THEN RETURN FALSE END;
  COPY(dir, out); R.Append(out, "/size");
  c := R.New(); R.AddText(c, "pdfinfo"); R.Add(c, path);
  R.AddText(c, " 2>/dev/null </dev/null | grep '^Page size:' >"); R.Add(c, out);
  ok := R.Run(c) = 0;
  IF ok THEN PdIO.ReadFile(out, t, len) END;
  R.RemoveDir(dir);
  IF ~ok OR (len <= 10) THEN RETURN FALSE END;
  i := 10; (* after "Page size:" *)
  IF ~Number(w) THEN RETURN FALSE END;
  WHILE (i < len) & (t[i] = " ") DO INC(i) END;
  IF (i >= len) OR (t[i] # "x") THEN RETURN FALSE END;
  INC(i);
  RETURN Number(h)
END PageSize;

(* The unsigned big-endian number of n bytes at t[i] *)
PROCEDURE BigEndian(VAR t: ARRAY OF CHAR; i, n: LONGINT): LONGINT;
  VAR x: LONGINT;
BEGIN
  x := 0;
  WHILE n > 0 DO x := x * 256 + ORD(t[i]); INC(i); DEC(n) END;
  RETURN x
END BigEndian;

(* Sets w and h to the size in points of the PNG file at path: its
   pixels at the resolution of its pHYs chunk, or at 96 dots per inch
   if it gives none, as img2pdf takes them; FALSE if it cannot be
   read *)
PROCEDURE PngSize(VAR path: ARRAY OF CHAR; VAR w, h: LONGREAL): BOOLEAN;
  VAR t: PdIO.Text; len, i, n: LONGINT; xd, yd: LONGREAL;
BEGIN
  PdIO.ReadFile(path, t, len);
  IF (len < 24) OR (t[1] # "P") OR (t[2] # "N") OR (t[3] # "G") OR (t[12] # "I")
      OR (t[13] # "H") OR (t[14] # "D") OR (t[15] # "R") THEN
    RETURN FALSE
  END;
  w := BigEndian(t^, 16, 4); h := BigEndian(t^, 20, 4);
  IF (w <= 0) OR (h <= 0) THEN RETURN FALSE END;
  xd := 96; yd := 96;
  i := 8;
  WHILE i + 8 <= len DO
    n := BigEndian(t^, i, 4);
    IF (t[i + 4] = "I") & (t[i + 5] = "D") & (t[i + 6] = "A") & (t[i + 7] = "T")
        OR (n < 0) OR (i + 12 + n > len) THEN
      i := len
    ELSE
      IF (t[i + 4] = "p") & (t[i + 5] = "H") & (t[i + 6] = "Y") & (t[i + 7] = "s")
          & (n >= 9) & (ORD(t[i + 16]) = 1) & (BigEndian(t^, i + 8, 4) > 0)
          & (BigEndian(t^, i + 12, 4) > 0) THEN
        (* dots per metre *)
        xd := BigEndian(t^, i + 8, 4) * 0.0254D0; yd := BigEndian(t^, i + 12, 4) * 0.0254D0
      END;
      INC(i, 12 + n)
    END
  END;
  w := w * 72 / xd; h := h * 72 / yd;
  RETURN TRUE
END PngSize;

(* Sets w and h to the size in points of the JPEG file at path: its
   pixels, from its frame header, at the resolution of its JFIF header,
   or at 96 dots per inch if it gives none, as img2pdf takes them;
   FALSE if it cannot be read *)
PROCEDURE JpegSize(VAR path: ARRAY OF CHAR; VAR w, h: LONGREAL): BOOLEAN;
  VAR t: PdIO.Text; len, i, n, m: LONGINT; xd, yd: LONGREAL; found: BOOLEAN;
BEGIN
  PdIO.ReadFile(path, t, len);
  IF (len < 4) OR (ORD(t[0]) # 0FFH) OR (ORD(t[1]) # 0D8H) THEN RETURN FALSE END;
  xd := 96; yd := 96; found := FALSE;
  i := 2;
  WHILE ~found & (i + 4 <= len) & (ORD(t[i]) = 0FFH) DO
    m := ORD(t[i + 1]);
    IF (m = 0FFH) THEN INC(i)
    ELSIF (m = 0D8H) OR (m >= 0D0H) & (m <= 0D7H) OR (m = 01H) THEN INC(i, 2)
    ELSE
      n := BigEndian(t^, i + 2, 2);
      IF (n < 2) OR (i + 2 + n > len) THEN RETURN FALSE END;
      IF (m = 0E0H) & (n >= 14) & (t[i + 4] = "J") & (t[i + 5] = "F") & (t[i + 6] = "I")
          & (t[i + 7] = "F") & (t[i + 8] = 0X) & (BigEndian(t^, i + 12, 2) > 0)
          & (BigEndian(t^, i + 14, 2) > 0) THEN
        IF ORD(t[i + 11]) = 1 THEN
          xd := BigEndian(t^, i + 12, 2); yd := BigEndian(t^, i + 14, 2)
        ELSIF ORD(t[i + 11]) = 2 THEN (* dots per centimetre *)
          xd := BigEndian(t^, i + 12, 2) * 2.54D0; yd := BigEndian(t^, i + 14, 2) * 2.54D0
        END
      ELSIF (m >= 0C0H) & (m <= 0CFH) & (m # 0C4H) & (m # 0C8H) & (m # 0CCH) & (n >= 7) THEN
        h := BigEndian(t^, i + 5, 2); w := BigEndian(t^, i + 7, 2);
        found := (w > 0) & (h > 0)
      END;
      INC(i, 2 + n)
    END
  END;
  IF ~found THEN RETURN FALSE END;
  w := w * 72 / xd; h := h * 72 / yd;
  RETURN TRUE
END JpegSize;

(* Sets w and h to the size in points of the SVG file at path, as
   rsvg-convert draws it at 96 dots per inch: the svg element's width
   and height, in px if they have no unit, or else its viewBox's in px,
   scaled to the one of width and height given; FALSE if it has
   neither *)
PROCEDURE SvgSize(VAR path: ARRAY OF CHAR; VAR w, h: LONGREAL): BOOLEAN;
  VAR t: PdIO.Text; len, s, e: LONGINT; vb: ARRAY 4 OF LONGREAL; hasW, hasH, hasVb: BOOLEAN;

  (* The number at t[i], skipping blanks and commas before it, in x; i
     is moved past it *)
  PROCEDURE Number(VAR i: LONGINT; VAR x: LONGREAL): BOOLEAN;
    VAR s: ARRAY 32 OF CHAR; k: LONGINT;
  BEGIN
    WHILE (i < e) & ((t[i] = " ") OR (t[i] = ",") OR (t[i] < " ")) DO INC(i) END;
    k := 0;
    IF (i < e) & ((t[i] = "-") OR (t[i] = "+")) THEN s[0] := t[i]; k := 1; INC(i) END;
    WHILE (i < e) & (k < LEN(s) - 1) & ((t[i] >= "0") & (t[i] <= "9") OR (t[i] = ".")) DO
      s[k] := t[i]; INC(k); INC(i)
    END;
    s[k] := 0X;
    IF (k = 0) OR (k = 1) & ((s[0] = "-") OR (s[0] = "+")) THEN RETURN FALSE END;
    Strings.StrToLongReal(s, x);
    RETURN TRUE
  END Number;

  (* The index of the value of the attribute name of the element in
     t[s .. e), after its quote, or -1 *)
  PROCEDURE Attr(name: ARRAY OF CHAR): LONGINT;
    VAR i, k: LONGINT;
  BEGIN
    i := s;
    WHILE i < e DO
      IF t[i - 1] <= " " THEN
        k := 0;
        WHILE (name[k] # 0X) & (i + k < e) & (t[i + k] = name[k]) DO INC(k) END;
        IF (name[k] = 0X) & (i + k + 1 < e) & (t[i + k] = "=")
            & ((t[i + k + 1] = 22X) OR (t[i + k + 1] = "'")) THEN
          RETURN i + k + 2
        END
      END;
      INC(i)
    END;
    RETURN -1
  END Attr;

  (* The length of the attribute name in points, in x *)
  PROCEDURE Length(name: ARRAY OF CHAR; VAR x: LONGREAL): BOOLEAN;
    VAR i: LONGINT; u: ARRAY 3 OF CHAR;
  BEGIN
    i := Attr(name);
    IF (i < 0) OR ~Number(i, x) OR (x <= 0) THEN RETURN FALSE END;
    u[0] := 0X; u[1] := 0X; u[2] := 0X;
    IF (i < e) & (t[i] # 22X) & (t[i] # "'") THEN u[0] := t[i] END;
    IF (i + 1 < e) & (u[0] # 0X) & (t[i + 1] # 22X) & (t[i + 1] # "'") THEN u[1] := t[i + 1] END;
    IF (u = "") OR (u = "px") THEN x := x * 0.75D0
    ELSIF u = "pt" THEN
    ELSIF u = "pc" THEN x := x * 12
    ELSIF u = "in" THEN x := x * 72
    ELSIF u = "cm" THEN x := x * 72 / 2.54D0
    ELSIF u = "mm" THEN x := x * 72 / 25.4D0
    ELSE RETURN FALSE
    END;
    RETURN TRUE
  END Length;

  PROCEDURE ViewBox(): BOOLEAN;
    VAR i, k: LONGINT;
  BEGIN
    i := Attr("viewBox");
    IF i < 0 THEN RETURN FALSE END;
    k := 0;
    WHILE (k < 4) & Number(i, vb[k]) DO INC(k) END;
    RETURN (k = 4) & (vb[2] > 0) & (vb[3] > 0)
  END ViewBox;

BEGIN
  PdIO.ReadFile(path, t, len);
  s := 0;
  WHILE (s + 4 < len) & ~((t[s] = "<") & (t[s + 1] = "s") & (t[s + 2] = "v")
      & (t[s + 3] = "g") & (t[s + 4] <= " ")) DO
    INC(s)
  END;
  IF s + 4 >= len THEN RETURN FALSE END;
  INC(s, 4);
  e := s; WHILE (e < len) & (t[e] # ">") DO INC(e) END;
  hasW := Length("width", w); hasH := Length("height", h); hasVb := ViewBox();
  IF hasW & hasH THEN RETURN TRUE
  ELSIF ~hasVb THEN RETURN FALSE
  ELSIF hasW THEN h := w * vb[3] / vb[2]
  ELSIF hasH THEN w := h * vb[2] / vb[3]
  ELSE w := vb[2] * 0.75D0; h := vb[3] * 0.75D0
  END;
  RETURN TRUE
END SvgSize;

(* Sets w and h to the size in points of the picture at path, for
   poroff's .BP (decisions 127 and 133): an EPS's or PostScript's
   bounding box, a PDF's first page, a PNG's or JPEG's pixels at its
   resolution (96 dots per inch if it gives none), an SVG's size at 96
   dots per inch; FALSE if it has none or cannot be read *)
PROCEDURE PictureSize*(VAR path: ARRAY OF CHAR; VAR w, h: LONGREAL): BOOLEAN;
  VAR ext: Path;
BEGIN
  IF ~PdIO.Exists(path) THEN RETURN FALSE END;
  Extension(path, ext);
  IF PostScript(path) THEN RETURN EpsSize(path, w, h)
  ELSIF IsExt(ext, ".pdf") THEN RETURN PageSize(path, w, h)
  ELSIF IsExt(ext, ".png") THEN RETURN PngSize(path, w, h)
  ELSIF IsExt(ext, ".jpg") OR IsExt(ext, ".jpeg") THEN RETURN JpegSize(path, w, h)
  ELSIF IsExt(ext, ".svg") THEN RETURN SvgSize(path, w, h)
  ELSE RETURN EpsSize(path, w, h)
  END
END PictureSize;

(* Makes the next ForMs and Extract, and poroff's own images (PdPdf),
   take poroff's PDF to be made by dpdf (on TRUE) or by dpost and
   ps2pdf (decisions 132 and 133) *)
PROCEDURE SetDpdf*(on: BOOLEAN);
BEGIN
  dpdf := on
END SetDpdf;

(* Whether poroff's PDF is made by dpdf (SetDpdf) *)
PROCEDURE Dpdf*(): BOOLEAN;
BEGIN
  RETURN dpdf
END Dpdf;

(* Makes the next ForMs and Extract convert PostScript (.eps and .ps)
   to PDF too, as mom's .PDF_IMAGE shows only PDF (on TRUE) *)
PROCEDURE ConvertPostScript*(on: BOOLEAN);
BEGIN
  convertPs := on
END ConvertPostScript;

(* Makes the next ForMs and Extract convert for poroff (on TRUE): to
   EPS every image but EPS and PostScript, or through dpdf to PDF every
   image but those it shows (ForDpdf) *)
PROCEDURE ConvertToEps*(on: BOOLEAN);
BEGIN
  convertEps := on
END ConvertToEps;

(* Makes the next ForMs and Extract convert to PNG, for Lout, the
   images polout cannot show (ForPng), instead of to PDF (on TRUE) *)
PROCEDURE ConvertToPng*(on: BOOLEAN);
BEGIN
  convertPng := on
END ConvertToPng;

(* The document's images *)

(* A Span of the image's description in place of the image l, which
   could not be read, as fillMediaBag's replacementSpan *)
PROCEDURE Replacement*(l: A.LinkInl): A.Inline;
  VAR a: A.Attr; p: A.StrList; kv: A.KeyVal;
BEGIN
  IF l.attr = NIL THEN a := A.NewAttr(NIL) ELSE a := A.NewAttr(l.attr.id) END;
  A.AddClass(a, A.S("image")); A.AddClass(a, A.S("placeholder"));
  IF l.attr # NIL THEN
    p := l.attr.classes;
    WHILE p # NIL DO A.AddClass(a, p.s); p := p.next END
  END;
  A.AddKeyVal(a, A.S("original-image-src"), l.url);
  A.AddKeyVal(a, A.S("original-image-title"), l.title);
  IF l.attr # NIL THEN
    kv := l.attr.attrs;
    WHILE kv # NIL DO A.AddKeyVal(a, kv.key, kv.value); kv := kv.next END
  END;
  RETURN A.NewSpan(a, l.content)
END Replacement;

(* Warns that the image src could not be read, as pandoc does *)
PROCEDURE WarnMissing*(src: Rope);
  VAR m, s: Path;
BEGIN
  Ropes.ToString(src, s);
  m := "Could not fetch resource "; R.Append(m, s);
  R.Append(m, ": replacing image with description");
  PdIO.Warn(m)
END WarnMissing;

(* The item for the local image url, NIL if url is not local; a new
   item is added if add is TRUE *)
PROCEDURE Find(url: Rope; add: BOOLEAN): Item;
  VAR s, n: Path; key: Rope; it: Item;
BEGIN
  IF Ropes.Length(url) >= R.PathLen THEN RETURN NIL END;
  Ropes.ToString(url, s);
  IF (s = "") OR HasScheme(s) THEN RETURN NIL END;
  Normalise(s, n); key := Ropes.FromString(n);
  it := items;
  WHILE (it # NIL) & ~Ropes.Equal(it.key, key) DO it := it.next END;
  IF (it = NIL) & add THEN
    NEW(it); it.key := key; it.src := url; it.shown := url; it.url := NIL; it.next := NIL;
    IF PdIO.Exists(s) THEN it.state := Local ELSE it.state := Missing END;
    IF convertPng THEN it.convert := convertMs & (it.state = Local) & ForPng(n)
    ELSIF convertEps & dpdf THEN it.convert := convertMs & (it.state = Local) & ~ForDpdf(n)
    ELSIF convertEps THEN it.convert := convertMs & (it.state = Local) & ~PostScript(n)
    ELSE it.convert := convertMs & (it.state = Local) & (Convertible(n) OR convertPs & PostScript(n))
    END;
    IF last = NIL THEN items := it ELSE last.next := it END;
    last := it
  END;
  RETURN it
END Find;

PROCEDURE (w: Collector) Inline*(i: A.Inline): A.Inline;
  VAR it: Item;
BEGIN
  IF i.kind = A.Image THEN it := Find(i(A.LinkInl).url, TRUE) END;
  RETURN i
END Inline;

PROCEDURE (w: Rewriter) Inline*(i: A.Inline): A.Inline;
  VAR it: Item; l: A.LinkInl;
BEGIN
  IF i.kind = A.Image THEN
    l := i(A.LinkInl);
    it := Find(l.url, FALSE);
    IF it # NIL THEN
      IF (it.state = Missing) & w.replace THEN
        WarnMissing(l.url); RETURN Replacement(l)
      ELSIF it.url # NIL THEN l.url := it.url
      END
    END
  END;
  RETURN i
END Inline;

(* Collects the local images of d *)
PROCEDURE Collect(d: A.Doc; ms: BOOLEAN);
  VAR w: Collector;
BEGIN
  items := NIL; last := NIL; names := NIL; convertMs := ms;
  NEW(w);
  A.WalkMetaValue(w, d.meta);
  d.blocks := A.WalkBlocks(w, d.blocks)
END Collect;

(* Points the images of d at what Collect's items became; a missing one
   becomes its description if replace is TRUE *)
PROCEDURE Rewrite(d: A.Doc; replace: BOOLEAN);
  VAR w: Rewriter;
BEGIN
  NEW(w); w.replace := replace;
  A.WalkMetaValue(w, d.meta);
  d.blocks := A.WalkBlocks(w, d.blocks)
END Rewrite;

(* Whether the name s is used *)
PROCEDURE Used(VAR s: ARRAY OF CHAR): BOOLEAN;
  VAR n: Name; r: Rope;
BEGIN
  r := Ropes.FromString(s); n := names;
  WHILE (n # NIL) & ~Ropes.Equal(n.s, r) DO n := n.next END;
  RETURN n # NIL
END Used;

(* Records the name s as used *)
PROCEDURE Use(VAR s: ARRAY OF CHAR);
  VAR n: Name;
BEGIN
  NEW(n); n.s := Ropes.FromString(s); n.next := names; names := n
END Use;

(* Sets pdf to the name, unused, of the PDF (for Lout the PNG, for
   poroff through dpost the EPS) made
   from the image named name: name with ".pdf" (".png") for its
   extension, and "-2", "-3" and so on added before it if that is used *)
PROCEDURE PdfName(VAR name, pdf: ARRAY OF CHAR);
  VAR base: Path; ext, to: Path; i, k, n: LONGINT;
BEGIN
  IF convertPng THEN to := ".png" ELSIF convertEps & ~dpdf THEN to := ".eps" ELSE to := ".pdf" END;
  COPY(name, base); Extension(base, ext);
  i := 0; WHILE base[i] # 0X DO INC(i) END;
  k := 0; WHILE ext[k] # 0X DO INC(k) END;
  base[i - k] := 0X;
  COPY(base, pdf); R.Append(pdf, to);
  n := 2;
  WHILE Used(pdf) DO
    COPY(base, pdf); R.Append(pdf, "-"); R.AppendInt(pdf, n); R.Append(pdf, to);
    INC(n)
  END;
  Use(pdf)
END PdfName;

(* Converts the image file to a PDF (for Lout a PNG, for poroff through
   dpost an EPS)
   in dir, named
   from name; sets the item's url to its path, joined to urlDir, if it
   could *)
PROCEDURE ConvertItem(it: Item; VAR file, dir, name, urlDir: ARRAY OF CHAR);
  VAR pdf, out, url, shown: Path; ok: BOOLEAN;
BEGIN
  Ropes.ToString(it.shown, shown);
  PdfName(name, pdf);
  Join(dir, pdf, out);
  IF convertPng THEN ok := ConvertPng(file, out, shown)
  ELSIF convertEps & ~dpdf THEN ok := ConvertEps(file, out, shown)
  ELSE ok := Convert(file, out, shown, TRUE)
  END;
  IF ok THEN
    Join(urlDir, pdf, url); it.url := Ropes.FromString(url)
  END
END ConvertItem;

(* Copies the local images of d into the directory dir, as pandoc's
   --extract-media=DIR does, and points the images at the copies; an
   image that cannot be read becomes its description, with a warning.
   For ms (ms TRUE) the copies groff cannot show are converted to PDF
   beside them, and the images pointed at the PDFs. *)
PROCEDURE Extract*(d: A.Doc; VAR dir: ARRAY OF CHAR; ms: BOOLEAN);
  VAR it: Item; src, key, name, file, sub, url: Path;
    m: ARRAY R.PathLen + 100 OF CHAR;
BEGIN
  Collect(d, ms);
  it := items;
  WHILE it # NIL DO
    IF it.state = Local THEN
      Ropes.ToString(it.src, src); Ropes.ToString(it.key, key);
      IF (key[0] # "/") & ~Contains(key, "..") & ~Contains(key, "%") THEN
        COPY(key, name)
      ELSE HashName(src, name)
      END;
      Use(name);
      Join(dir, name, file); DirName(file, sub);
      IF ~MakeDirs(sub) OR ~R.Copy(src, file) THEN
        m := "Could not extract image "; R.Append(m, src); R.Append(m, " to ");
        R.Append(m, file);
        PdIO.Fail("", m, PdIO.IOError)
      END;
      Join(dir, name, url); it.url := Ropes.FromString(url);
      it.src := Ropes.FromString(name) (* for ConvertItem below *)
    END;
    it := it.next
  END;
  it := items;
  WHILE it # NIL DO
    IF it.convert THEN
      Ropes.ToString(it.src, name); Join(dir, name, file);
      ConvertItem(it, file, dir, name, dir)
    END;
    it := it.next
  END;
  Rewrite(d, TRUE)
END Extract;

(* Warns of each collected image that is not there, for Lout written to
   a file in outDir, whose images polout finds from the directory it
   runs in. One in outDir is not warned of, unless it needed converting
   (decision 129). *)
PROCEDURE WarnNotFound(VAR outDir: ARRAY OF CHAR);
  VAR it: Item; src, path: Path; m: ARRAY R.PathLen + 100 OF CHAR;
BEGIN
  it := items;
  WHILE it # NIL DO
    IF it.state = Missing THEN
      Ropes.ToString(it.shown, src); Join(outDir, src, path);
      IF (src[0] = "/") OR ForPng(src) OR ~PdIO.Exists(path) THEN
        m := "Could not find image "; R.Append(m, src);
        R.Append(m, " from the current directory: its path is left as it is");
        PdIO.Warn(m)
      END
    END;
    it := it.next
  END
END WarnNotFound;

(* Converts the local images of d that groff cannot show to PDF, for ms
   written to the file output, into the directory beside it named for
   it, out-media for out.ms, and points the images at the PDFs, by
   paths relative to the output's directory (groff finds .PDFPIC files
   from the directory it runs in). With no output file, standard
   output, it converts none and warns if there were any. For Lout it
   also warns of images that are not there. *)
PROCEDURE ForMs*(d: A.Doc; VAR output: ARRAY OF CHAR);
  VAR it: Item; any: BOOLEAN; outDir, base, media, dir, src, name: Path;
    i, k: LONGINT;
BEGIN
  Collect(d, TRUE);
  DirName(output, outDir);
  IF convertPng THEN WarnNotFound(outDir) END;
  any := FALSE; it := items;
  WHILE it # NIL DO any := any OR it.convert; it := it.next END;
  IF ~any THEN RETURN END;
  IF (output = "") OR (output = "-") THEN
    IF convertPng THEN
      PdIO.Warn("Images not converted to PNG for lout written to standard output: use -o FILE or --extract-media=DIR")
    ELSIF convertEps & dpdf THEN
      PdIO.Warn("Images not converted to PDF for ms for poroff written to standard output: use -o FILE or --extract-media=DIR")
    ELSIF convertEps THEN
      PdIO.Warn("Images not converted to EPS for ms for poroff written to standard output: use -o FILE or --extract-media=DIR")
    ELSIF convertPs THEN
      PdIO.Warn("Images not converted to PDF for mom written to standard output: use -o FILE or --extract-media=DIR")
    ELSE
      PdIO.Warn("Images not converted to PDF for ms written to standard output: use -o FILE or --extract-media=DIR")
    END;
    RETURN
  END;
  (* media: the output's name without its extension, and "-media" *)
  i := 0; k := 0;
  WHILE output[i] # 0X DO IF output[i] = "/" THEN k := i + 1 END; INC(i) END;
  i := 0; WHILE output[k] # 0X DO base[i] := output[k]; INC(i); INC(k) END;
  base[i] := 0X;
  Extension(base, src);
  k := 0; WHILE src[k] # 0X DO INC(k) END;
  IF (k > 0) & (k < i) THEN base[i - k] := 0X END;
  COPY(base, media); R.Append(media, "-media");
  Join(outDir, media, dir);
  IF (outDir = "") THEN COPY(media, dir) END;
  IF ~MakeDirs(dir) THEN
    PdIO.Fail(dir, "cannot be made", PdIO.IOError)
  END;
  it := items;
  WHILE it # NIL DO
    IF it.convert THEN
      Ropes.ToString(it.src, src); Ropes.ToString(it.key, name);
      (* the last part of the path *)
      i := 0; k := 0;
      WHILE name[i] # 0X DO IF name[i] = "/" THEN k := i + 1 END; INC(i) END;
      i := 0; WHILE name[k] # 0X DO name[i] := name[k]; INC(i); INC(k) END;
      name[i] := 0X;
      ConvertItem(it, src, dir, name, media)
    END;
    it := it.next
  END;
  Rewrite(d, FALSE)
END ForMs;

BEGIN
  items := NIL; last := NIL; names := NIL; convertMs := FALSE; convertPs := FALSE;
  convertPng := FALSE; convertEps := FALSE; dpdf := TRUE
END PdImages.
