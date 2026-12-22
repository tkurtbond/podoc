MODULE PdPdf;
(* PdPdf: PDF output, as pandoc 3.10's makePDF (Text.Pandoc.PDF) makes
   it with pdfroff, groff or context, and with pdfmom, which pandoc
   does not have, for podoc's mom writer (decision 27), and with
   polout for podoc's Lout writer (Phase 31.6, decisions 86 to 88).

   Prepare makes a temporary directory, copies the document's local
   images into it and points the images at the copies (fillMediaBag and
   extractMedia); for ConTeXt it also converts SVG images to PDF with
   rsvg-convert (convertImages), and for groff and pdfroff every image
   they cannot show (PdImages.Convert, decision 23), and for groff, whose
   gropdf ignores .PSPIC, EPS and PostScript images too (decision 26),
   as for pdfmom.
   The writer then writes its source into
   the directory, at the path Source gives, and Make runs the engine on
   it: pdfroff and groff in the working directory, the source on their
   standard input and the PDF from their standard output; pdfmom, which
   reads its input more than once, on the source's path; context in
   the temporary directory, on input.tex, which makes input.pdf. The
   PDF is copied to the output, and the directory is removed.

   polout runs in the temporary directory too, on input.lout, so that
   its cross references (lout.li, input.lout.ld) and the fonts'
   database (PdLoutFonts) are made there; images it cannot show are
   converted to PNG. It is run again while its messages change from
   one run to the next, at most four times or lout-runs (decision 87),
   in safe mode, -S, unless lout-code is packages (decision 88). The
   last run's messages that mean text was lost are passed on as
   warnings, the others under --verbose (decision 86).

   poroff (decisions 125 to 128) is no program: Poroff runs poroff's
   commands one after the other in the temporary directory, each on the
   last one's output, tbl, pic if the source has a picture, eqn, troff
   -mg -ms (and -mpictures for .BP) and dpdf, or with the setting
   poroff-pdf: ps2pdf, dpost and ps2pdf in place of dpdf (decision
   132); each is named by an environment variable, TBL, PIC, EQN,
   TROFF, DPDF, DPOST and PS2PDF, as a makefile's variables name them,
   or by its own name. Through dpdf, images but PDF, PNG, JPEG, SVG,
   EPS and PostScript are converted to PDF for .BP (decision 133);
   through ps2pdf, images but EPS and PostScript are converted to EPS
   (decision 127). *)

IMPORT Err, Platform, Ropes, A := PdAst, T := PdTemplate, L := PdLayout,
  C := PdTemplateContext, O := PdOptions, PdIO, R := PdRun, PdImages,
  PdDiagram, PdPaper;

CONST
  LoutRuns = 4; (* the most polout runs, by default (decision 87) *)
  MaxLoutRuns = 99; (* the most lout-runs may give *)

TYPE
  Rope = Ropes.Rope;
  Path = R.Path;

  (* an image already handled: its url, and what it became (url NIL if
     it could not be read) *)
  Seen = POINTER TO SeenDesc;
  SeenDesc = RECORD
    src: Rope;
    url: Rope;
    next: Seen
  END;

  Walker = POINTER TO WalkerDesc;
  WalkerDesc = RECORD (A.WalkerDesc) END;

VAR
  tmp: Path; (* the temporary directory, "" if there is none *)
  tex: BOOLEAN; (* whether the engine is context *)
  gropdf: BOOLEAN; (* whether the engine is groff or pdfmom, which run
    groff -Tpdf *)
  mom: BOOLEAN; (* whether the engine is pdfmom *)
  mm: BOOLEAN; (* whether the writer is mm, for groff or poroff *)
  lout: BOOLEAN; (* whether the engine is polout *)
  poroff: BOOLEAN; (* whether the engine is poroff (decision 125) *)
  safe: BOOLEAN; (* whether polout runs with -S *)
  runs: INTEGER; (* the most polout runs *)
  seen: Seen;
  images: LONGINT; (* the number of the next image copied *)

(* Messages *)

(* Writes the bytes t[0 .. len-1] to standard error. *)
PROCEDURE ErrText(t: PdIO.Text; len: LONGINT);
  VAR i: LONGINT;
BEGIN
  i := 0; WHILE i < len DO Err.Char(t[i]); INC(i) END;
  Err.Flush
END ErrText;

(* Removes the temporary directory and ends the program with the exit
   status code. *)
PROCEDURE Quit(code: INTEGER);
BEGIN
  IF tmp # "" THEN R.RemoveDir(tmp); tmp := "" END;
  PdIO.Exit(code)
END Quit;

(* Ends the program, as pandoc does when the engine prog is not
   there. *)
PROCEDURE NotFound(prog: ARRAY OF CHAR);
  VAR m: ARRAY 2 * R.PathLen + 100 OF CHAR;
BEGIN
  m := "'"; R.Append(m, prog);
  R.Append(m, "' not found. Please select a different --pdf-engine or install '");
  R.Append(m, prog); R.Append(m, "'");
  PdIO.Message(m);
  Quit(PdIO.PDFProgramNotFound)
END NotFound;

(* Ends the program with "Error producing PDF." and the bytes
   t[0 .. len-1], as pandoc does when the engine fails. *)
PROCEDURE Failed(t: PdIO.Text; len: LONGINT);
BEGIN
  PdIO.Message("Error producing PDF.");
  ErrText(t, len); Err.Ln; Err.Flush;
  Quit(PdIO.PDFError)
END Failed;

(* Images *)

(* The last part of the path p *)
PROCEDURE BaseName(VAR p, base: ARRAY OF CHAR);
  VAR i, start, k: LONGINT;
BEGIN
  i := 0; start := 0;
  WHILE p[i] # 0X DO IF p[i] = "/" THEN start := i + 1 END; INC(i) END;
  k := 0;
  WHILE p[start] # 0X DO base[k] := p[start]; INC(k); INC(start) END;
  base[k] := 0X
END BaseName;

(* Sets path to a new name in the temporary directory, with the
   extension ext *)
PROCEDURE TempName(VAR path: ARRAY OF CHAR; ext: ARRAY OF CHAR);
BEGIN
  COPY(tmp, path); R.Append(path, "/img"); R.AppendInt(path, images); INC(images);
  R.Append(path, ext)
END TempName;

(* What the image src becomes: the path of its copy in the temporary
   directory, or NIL if it cannot be read. For ConTeXt an SVG image is
   converted to PDF, for groff and pdfroff any image they cannot show
   (decision 23), and for groff an EPS or PostScript image (decision
   26), and for polout any image but PNG and JPEG is converted to PNG,
   and for poroff any but EPS and PostScript to EPS (decision 127), or
   through dpdf any dpdf cannot show to PDF (decision 133);
   one that cannot be converted keeps its copy. *)
PROCEDURE Fetch(src: Rope): Rope;
  VAR s: Seen; url, path, ext, pdf: Path; r: Rope;
BEGIN
  s := seen;
  WHILE (s # NIL) & ~Ropes.Equal(s.src, src) DO s := s.next END;
  IF s # NIL THEN RETURN s.url END;
  Ropes.ToString(src, url);
  IF PdImages.HasScheme(url) THEN
    r := src (* podoc does not fetch URLs; the engine may *)
  ELSIF ~PdIO.Exists(url) THEN
    r := NIL
  ELSE
    PdImages.Extension(url, ext);
    TempName(path, ext);
    IF ~R.Copy(url, path) THEN r := NIL
    ELSIF poroff & PdImages.Dpdf() THEN
      IF ~PdImages.ForDpdf(path) THEN
        TempName(pdf, ".pdf");
        IF PdImages.Convert(path, pdf, url, TRUE) THEN COPY(pdf, path) END
      END;
      r := Ropes.FromString(path)
    ELSIF poroff THEN
      IF ~PdImages.PostScript(path) THEN
        TempName(pdf, ".eps");
        IF PdImages.ConvertEps(path, pdf, url) THEN COPY(pdf, path) END
      END;
      r := Ropes.FromString(path)
    ELSIF lout THEN
      IF PdImages.ForPng(path) THEN
        TempName(pdf, ".png");
        IF PdImages.ConvertPng(path, pdf, url) THEN COPY(pdf, path) END
      END;
      r := Ropes.FromString(path)
    ELSE
      IF tex & PdImages.IsExt(ext, ".svg") OR ~tex & PdImages.Convertible(path)
          OR gropdf & PdImages.PostScript(path) THEN
        TempName(pdf, ".pdf");
        IF PdImages.Convert(path, pdf, url, ~tex) THEN COPY(pdf, path) END
      END;
      r := Ropes.FromString(path)
    END
  END;
  NEW(s); s.src := src; s.url := r; s.next := seen; seen := s;
  RETURN r
END Fetch;

PROCEDURE (w: Walker) Inline*(i: A.Inline): A.Inline;
  VAR l: A.LinkInl; r: Rope;
BEGIN
  IF i.kind = A.Image THEN
    l := i(A.LinkInl);
    r := Fetch(l.url);
    IF r = NIL THEN
      PdImages.WarnMissing(l.url);
      RETURN PdImages.Replacement(l)
    END;
    l.url := r
  END;
  RETURN i
END Inline;

(* Making the PDF *)

(* Sets safe and runs from d's settings lout-code and lout-runs, the
   variables or the metadata fields *)
PROCEDURE LoutSettings(d: A.Doc);
  VAR s: ARRAY 64 OF CHAR; m: ARRAY 160 OF CHAR; i, n: INTEGER;
BEGIN
  PdDiagram.Setting(d, "lout-code", s);
  safe := s # "packages";
  PdDiagram.Setting(d, "lout-runs", s);
  runs := LoutRuns;
  IF s # "" THEN
    i := 0; n := 0;
    WHILE (s[i] >= "0") & (s[i] <= "9") & (n <= MaxLoutRuns) DO
      n := n * 10 + ORD(s[i]) - ORD("0"); INC(i)
    END;
    IF (s[i] = 0X) & (n >= 1) & (n <= MaxLoutRuns) THEN runs := n
    ELSE
      m := "lout-runs: "; R.Append(m, s);
      R.Append(m, " is not a number of runs from 1 to 99; 4 is used");
      PdIO.Warn(m)
    END
  END
END LoutSettings;

(* Makes the temporary directory and handles the images of d for the
   engine: context when context is TRUE, else pdfroff, groff, pdfmom
   or polout. *)
PROCEDURE Prepare*(d: A.Doc; context: BOOLEAN);
  VAR ok: BOOLEAN; w: Walker; prog, base: Path;
BEGIN
  tex := context; seen := NIL; images := 0;
  COPY(O.pdfEngine, prog); BaseName(prog, base);
  lout := ~tex & (base = "polout");
  poroff := ~tex & (base = "poroff");
  gropdf := ~tex & ~lout & ~poroff & (base # "pdfroff");
  mom := ~tex & (base = "pdfmom");
  mm := O.to = "mm";
  IF lout THEN LoutSettings(d) END;
  R.MakeTempDir(tmp, ok);
  IF ~ok THEN tmp := ""; PdIO.Fail("", "cannot make a temporary directory", PdIO.IOError) END;
  NEW(w);
  A.WalkMetaValue(w, d.meta);
  d.blocks := A.WalkBlocks(w, d.blocks)
END Prepare;

(* Sets name to the path the writer writes the engine's source to. *)
PROCEDURE Source*(VAR name: ARRAY OF CHAR);
BEGIN
  COPY(tmp, name);
  IF tex THEN R.Append(name, "/input.tex")
  ELSIF mom THEN R.Append(name, "/input.mom")
  ELSIF lout THEN R.Append(name, "/input.lout")
  ELSIF mm THEN R.Append(name, "/input.mm")
  ELSE R.Append(name, "/input.ms")
  END
END Source;

(* Whether the text t[0 .. len-1] contains s *)
PROCEDURE Contains(t: PdIO.Text; len: LONGINT; s: ARRAY OF CHAR): BOOLEAN;
  VAR i, j: LONGINT;
BEGIN
  i := 0;
  WHILE i < len DO
    j := 0;
    WHILE (s[j] # 0X) & (i + j < len) & (t[i + j] = s[j]) DO INC(j) END;
    IF s[j] = 0X THEN RETURN TRUE END;
    INC(i)
  END;
  RETURN FALSE
END Contains;

(* Adds the paper size arguments, from -V papersize, as pandoc does for
   pdfroff and groff, or for mm the size PdPaper worked out *)
PROCEDURE AddPaper(c: R.Command);
  VAR v: T.Value; s: Path; a: ARRAY R.PathLen + 4 OF CHAR; n: LONGINT;
BEGIN
  IF mm THEN
    (* the size the template was given, from the metadata too, which
       gropdf wants as length,width; troff has it from the template *)
    IF PdPaper.given THEN
      a := "-P-p"; R.Append(a, PdPaper.lengthP); R.Append(a, ",");
      R.Append(a, PdPaper.widthP); R.Add(c, a)
    END;
    RETURN
  END;
  v := T.Get(C.variables, "papersize");
  IF (v # NIL) & (v.kind = T.SimpleV) THEN
    Ropes.ToString(L.Render(v.doc, 0), s);
    n := 0; WHILE s[n] # 0X DO INC(n) END;
    a := "-P-p";
    IF (n > 0) & (s[n - 1] = "l") THEN
      s[n - 1] := 0X; R.Append(a, s); R.Add(c, a); R.Add(c, "-P-l")
    ELSE
      R.Append(a, s); R.Add(c, a)
    END
  END
END AddPaper;

(* Adds the --pdf-engine-opt arguments *)
PROCEDURE AddOpts(c: R.Command);
  VAR f: O.File;
BEGIN
  f := O.pdfEngineOpts;
  WHILE f # NIL DO R.Add(c, f.name^); f := f.next END
END AddOpts;

(* Writes the PDF in the file pdf to the output, -o or standard output,
   and removes the temporary directory. *)
PROCEDURE Deliver(VAR pdf: ARRAY OF CHAR);
  VAR t: PdIO.Text; len: LONGINT;
BEGIN
  PdIO.ReadFile(pdf, t, len);
  R.RemoveDir(tmp); tmp := "";
  PdIO.OpenOutput(O.output);
  IF len > 0 THEN PdIO.WriteChars(t^, 0, len) END;
  PdIO.CloseOutput
END Deliver;

(* Whether the source t[0 .. len-1] has a pic drawing, a line ".PS",
   or ".PS" and then a blank or < (a mermaid diagram, PdMermaid, or a
   pic block, PdPic), for groff's -p *)
PROCEDURE HasPic(t: PdIO.Text; len: LONGINT): BOOLEAN;
  VAR s: ARRAY 6 OF CHAR;
BEGIN
  s[0] := 0AX; s[1] := "."; s[2] := "P"; s[3] := "S"; s[4] := 0AX; s[5] := 0X;
  IF Contains(t, len, s) THEN RETURN TRUE END;
  s[4] := " ";
  IF Contains(t, len, s) THEN RETURN TRUE END;
  s[4] := 09X;
  IF Contains(t, len, s) THEN RETURN TRUE END;
  s[4] := "<";
  RETURN Contains(t, len, s)
END HasPic;

(* Runs pdfroff or groff on the ms source *)
PROCEDURE Roff(VAR prog, base: ARRAY OF CHAR);
  VAR c: R.Command; src, pdf: Path; t: PdIO.Text; len: LONGINT;
BEGIN
  Source(src);
  COPY(tmp, pdf); R.Append(pdf, "/output.pdf");
  PdIO.ReadFile(src, t, len);
  c := R.New(); R.Add(c, prog);
  IF mm THEN R.Add(c, "-mm") ELSE R.Add(c, "-ms") END;
  IF base = "pdfroff" THEN R.Add(c, "-mpdfmark"); R.Add(c, "-mspdf") ELSE R.Add(c, "-Tpdf") END;
  R.Add(c, "-e"); R.Add(c, "-t"); R.Add(c, "-k"); R.Add(c, "-KUTF-8");
  IF base = "pdfroff" THEN R.Add(c, "-i") END;
  IF Contains(t, len, ".PDFPIC") THEN R.Add(c, "-U") END;
  IF HasPic(t, len) THEN R.Add(c, "-p") END;
  AddPaper(c); AddOpts(c);
  R.AddText(c, " <"); R.Add(c, src); R.AddText(c, " >"); R.Add(c, pdf);
  IF R.Run(c) # 0 THEN
    PdIO.ReadFile(pdf, t, len);
    Failed(t, len)
  END;
  Deliver(pdf)
END Roff;

(* Sets cmd to the command that runs poroff's tool name: the value of
   the environment variable var, which may hold arguments as a make
   variable may, or name itself; and prog to its first word, the
   program *)
PROCEDURE Tool(var, name: ARRAY OF CHAR; VAR cmd, prog: ARRAY OF CHAR);
  VAR i, k: LONGINT;
BEGIN
  IF ~Platform.getEnv(var, cmd) THEN cmd[0] := 0X END;
  i := 0; WHILE (cmd[i] = " ") OR (cmd[i] = 09X) DO INC(i) END;
  IF cmd[i] = 0X THEN COPY(name, cmd); i := 0 END;
  k := 0;
  WHILE (cmd[i] # 0X) & (cmd[i] # " ") & (cmd[i] # 09X) DO
    prog[k] := cmd[i]; INC(k); INC(i)
  END;
  prog[k] := 0X
END Tool;

(* Sets, from the setting poroff-pdf of the document doc, the variable
   or the metadata field, how poroff's PDF is made (decision 132):
   dpdf, the default, or ps2pdf, dpost and ps2pdf; another value is
   warned about, and dpdf used. For PdImages and PdMs as well, even
   with no PDF made. *)
PROCEDURE PoroffSetting*(doc: A.Doc);
  VAR s: ARRAY 64 OF CHAR; m: ARRAY 160 OF CHAR;
BEGIN
  PdDiagram.Setting(doc, "poroff-pdf", s);
  PdImages.SetDpdf(s # "ps2pdf");
  IF (s # "") & (s # "dpdf") & (s # "ps2pdf") THEN
    m := "poroff-pdf: "; R.Append(m, s);
    R.Append(m, " is not dpdf or ps2pdf; using dpdf");
    PdIO.Warn(m)
  END
END PoroffSetting;

(* Runs poroff's commands on the ms or mm source (decisions 125 to 128, 132
   for dpdf, and 134 for their names): each is checked before any runs, as there is no poroff program to look
   for; each runs in the temporary directory on the last one's output,
   its messages passed on, and the first that fails ends the program
   with them *)
PROCEDURE Poroff;
  CONST N = 7; Tbl = 0; Pic = 1; Eqn = 2; Troff = 3; Dpost = 4; Ps2pdf = 5;
    Dpdf = 6;
  VAR cmd: ARRAY N OF Path; prog: Path; src, in, out, log: Path;
    t: PdIO.Text; len: LONGINT; pic, bp, dpdf: BOOLEAN; c: R.Command; k: INTEGER;

  PROCEDURE Get(k: INTEGER; var, name: ARRAY OF CHAR);
  BEGIN
    Tool(var, name, cmd[k], prog);
    IF ~R.Found(prog) THEN NotFound(prog) END
  END Get;

  (* Get for a command of poroff's own, which its make install names
     po and name, unless told otherwise: that if it is there, or name,
     which may be groff's or heirloom's; with neither, the message
     names the first *)
  PROCEDURE GetPo(k: INTEGER; var, name: ARRAY OF CHAR);
    VAR po: ARRAY 32 OF CHAR;
  BEGIN
    po := "po"; R.Append(po, name);
    IF ~R.Found(po) & R.Found(name) THEN Get(k, var, name)
    ELSE Get(k, var, po)
    END
  END GetPo;

BEGIN
  Source(src);
  PdIO.ReadFile(src, t, len);
  pic := HasPic(t, len); bp := Contains(t, len, ".BP ");
  GetPo(Tbl, "TBL", "tbl");
  IF pic THEN GetPo(Pic, "PIC", "pic") END;
  GetPo(Eqn, "EQN", "eqn"); GetPo(Troff, "TROFF", "troff");
  dpdf := PdImages.Dpdf();
  IF dpdf THEN GetPo(Dpdf, "DPDF", "dpdf")
  ELSE GetPo(Dpost, "DPOST", "dpost"); Get(Ps2pdf, "PS2PDF", "ps2pdf")
  END;
  COPY(tmp, log); R.Append(log, "/podoc-poroff.log");
  COPY(src, in);
  FOR k := Tbl TO Dpdf DO
    IF ((k # Pic) OR pic) & (((k = Dpdf) = dpdf) OR (k < Dpost)) THEN
      COPY(tmp, out); R.Append(out, "/output"); R.AppendInt(out, k);
      IF (k = Ps2pdf) OR (k = Dpdf) THEN R.Append(out, ".pdf") END;
      c := R.New(); R.AddText(c, "cd"); R.Add(c, tmp); R.AddText(c, " && ");
      R.AddText(c, cmd[k]);
      IF k = Troff THEN
        R.Add(c, "-mg"); R.Add(c, "-mpdf");
        IF mm THEN R.Add(c, "-mm") ELSE R.Add(c, "-ms") END;
        IF bp THEN R.Add(c, "-mpictures") END;
        AddOpts(c)
      END;
      IF k = Ps2pdf THEN R.Add(c, in); R.Add(c, out); R.AddText(c, " </dev/null")
      ELSE R.AddText(c, " <"); R.Add(c, in); R.AddText(c, " >"); R.Add(c, out)
      END;
      R.AddText(c, " 2>"); R.Add(c, log);
      IF R.Run(c) # 0 THEN
        PdIO.ReadFile(log, t, len);
        Failed(t, len)
      END;
      PdIO.ReadFile(log, t, len);
      IF len > 0 THEN ErrText(t, len) END;
      COPY(out, in)
    END
  END;
  Deliver(in)
END Poroff;

(* Runs pdfmom on the mom source, given by its path: pdfmom runs groff
   more than once when the contents are relocated. No -dpaper: the
   template's .PAPER sets the page. *)
PROCEDURE Mom(VAR prog: ARRAY OF CHAR);
  VAR c: R.Command; src, pdf: Path; t: PdIO.Text; len: LONGINT;
BEGIN
  Source(src);
  COPY(tmp, pdf); R.Append(pdf, "/output.pdf");
  PdIO.ReadFile(src, t, len);
  c := R.New(); R.Add(c, prog);
  R.Add(c, "-t"); R.Add(c, "-k"); R.Add(c, "-KUTF-8");
  IF Contains(t, len, ".EQ") THEN R.Add(c, "-e") END;
  IF HasPic(t, len) THEN R.Add(c, "-p") END;
  AddOpts(c); R.Add(c, src);
  R.AddText(c, " </dev/null >"); R.Add(c, pdf);
  IF R.Run(c) # 0 THEN
    PdIO.ReadFile(pdf, t, len);
    Failed(t, len)
  END;
  Deliver(pdf)
END Mom;

(* Runs context on input.tex in the temporary directory *)
PROCEDURE ConTeXt(VAR prog: ARRAY OF CHAR);
  VAR c: R.Command; log, pdf: Path; t, m: PdIO.Text; len, i, j, k: LONGINT;
BEGIN
  COPY(tmp, log); R.Append(log, "/podoc-context.log");
  COPY(tmp, pdf); R.Append(pdf, "/input.pdf");
  c := R.New(); R.AddText(c, "cd"); R.Add(c, tmp); R.AddText(c, " && ");
  R.Add(c, prog); R.Add(c, "--batchmode"); AddOpts(c); R.Add(c, "input.tex");
  R.AddText(c, " </dev/null >"); R.Add(c, log);
  IF R.Run(c) # 0 THEN
    PdIO.ReadFile(log, t, len);
    (* the first line that starts with "tex error", or the whole log *)
    i := 0;
    WHILE (i < len) & ~((len - i >= 9) & (t[i] = "t") & (t[i+1] = "e") & (t[i+2] = "x")
        & (t[i+3] = " ") & (t[i+4] = "e") & (t[i+5] = "r") & (t[i+6] = "r")
        & (t[i+7] = "o") & (t[i+8] = "r")) DO
      WHILE (i < len) & (t[i] # 0AX) DO INC(i) END;
      IF i < len THEN INC(i) END
    END;
    IF i < len THEN
      j := i; WHILE (j < len) & (t[j] # 0AX) DO INC(j) END;
      NEW(m, j - i + 1);
      k := 0; WHILE i < j DO m[k] := t[i]; INC(k); INC(i) END;
      m[k] := 0AX;
      Failed(m, k + 1)
    END;
    Failed(t, len)
  END;
  IF ~PdIO.Exists(pdf) THEN Failed(NIL, 0) END;
  Deliver(pdf)
END ConTeXt;

(* Sets dir to the absolute path of the first input file's directory,
   or the working directory for standard input *)
PROCEDURE InputDir(VAR dir: ARRAY OF CHAR);
  VAR name: Path; i, last: LONGINT;
BEGIN
  IF (O.files = NIL) OR (O.files.name^ = "-") THEN COPY(Platform.CWD, dir)
  ELSE
    COPY(O.files.name^, name);
    i := 0; last := -1;
    WHILE name[i] # 0X DO IF name[i] = "/" THEN last := i END; INC(i) END;
    IF last = 0 THEN COPY("/", dir)
    ELSIF last > 0 THEN name[last] := 0X;
      IF name[0] = "/" THEN COPY(name, dir)
      ELSE COPY(Platform.CWD, dir); R.Append(dir, "/"); R.Append(dir, name)
      END
    ELSE COPY(Platform.CWD, dir)
    END
  END
END InputDir;

(* Whether the bytes a[0 .. alen-1] are b[0 .. blen-1] *)
PROCEDURE Same(a: PdIO.Text; alen: LONGINT; b: PdIO.Text; blen: LONGINT): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  IF alen # blen THEN RETURN FALSE END;
  i := 0; WHILE (i < alen) & (a[i] = b[i]) DO INC(i) END;
  RETURN i = alen
END Same;

(* Whether polout's message m means that text was lost: something
   deleted or replaced by a space or an empty object, an EPS file
   ignored, a page that overflows, or a glyph with no ink *)
PROCEDURE Lost(VAR m: ARRAY OF CHAR): BOOLEAN;
  VAR t: PdIO.Text; n: LONGINT;
BEGIN
  n := 0; WHILE m[n] # 0X DO INC(n) END;
  NEW(t, n + 1); COPY(m, t^);
  RETURN Contains(t, n, " deleted (") OR Contains(t, n, " deleted from here")
    OR Contains(t, n, "replaced by space") OR Contains(t, n, "replacing with empty object")
    OR Contains(t, n, "EPS file ignored") OR Contains(t, n, "page will overflow")
    OR Contains(t, n, "so has no ink")
END Lost;

(* Passes polout's messages t[0 .. len-1], a line each, on: those that
   mean text was lost as warnings, the others under --verbose *)
PROCEDURE LoutMessages(t: PdIO.Text; len: LONGINT);
  VAR m: ARRAY 4096 OF CHAR; i, k: LONGINT;
BEGIN
  i := 0;
  WHILE i < len DO
    k := 0;
    WHILE (i < len) & (t[i] # 0AX) DO
      IF k < LEN(m) - 1 THEN m[k] := t[i]; INC(k) END;
      INC(i)
    END;
    m[k] := 0X; INC(i);
    IF k > 0 THEN
      IF Lost(m) THEN PdIO.Warn(m) ELSE PdIO.Info(m) END
    END
  END
END LoutMessages;

(* Runs polout on input.lout in the temporary directory, again while
   its messages change, at most runs times *)
PROCEDURE Lout(VAR prog: ARRAY OF CHAR);
  VAR c: R.Command; log, pdf, dir: Path; t, prev: PdIO.Text; len, plen: LONGINT;
    n: INTEGER; settled: BOOLEAN; m: ARRAY 64 OF CHAR;
BEGIN
  COPY(tmp, log); R.Append(log, "/podoc-polout.log");
  COPY(tmp, pdf); R.Append(pdf, "/output.pdf");
  InputDir(dir);
  prev := NIL; plen := 0; n := 0;
  REPEAT
    INC(n);
    m := "polout run "; R.AppendInt(m, n); PdIO.Info(m);
    c := R.New(); R.AddText(c, "cd"); R.Add(c, tmp); R.AddText(c, " && ");
    R.Add(c, prog); R.Add(c, "-8"); R.Add(c, "-a"); R.Add(c, "-PDF");
    IF safe THEN R.Add(c, "-S") END;
    R.Add(c, "-I"); R.Add(c, dir); AddOpts(c);
    R.Add(c, "-o"); R.Add(c, "output.pdf"); R.Add(c, "input.lout");
    R.AddText(c, " </dev/null >"); R.Add(c, log); R.AddText(c, " 2>&1");
    IF R.Run(c) # 0 THEN
      PdIO.ReadFile(log, t, len);
      Failed(t, len)
    END;
    PdIO.ReadFile(log, t, len);
    settled := Same(t, len, prev, plen);
    prev := t; plen := len
  UNTIL settled OR (n >= runs);
  LoutMessages(t, len);
  Deliver(pdf)
END Lout;

(* Runs the engine, --pdf-engine, on the source written to Source, and
   writes the PDF to the output; an engine that fails ends the program
   with its message and PDFError. *)
PROCEDURE Make*;
  VAR prog, base: Path;
BEGIN
  COPY(O.pdfEngine, prog); BaseName(prog, base);
  IF poroff THEN Poroff; RETURN END;
  IF ~R.Found(prog) THEN NotFound(prog) END;
  IF tex THEN ConTeXt(prog)
  ELSIF mom THEN Mom(prog)
  ELSIF lout THEN Lout(prog)
  ELSE Roff(prog, base)
  END
END Make;

(* Ends the program, as pandoc does, if PDF would be written to a
   terminal. *)
PROCEDURE CheckTerminal*;
BEGIN
  IF (O.output = "") & R.OutputIsTerminal() THEN
    PdIO.Message("Cannot write pdf output to terminal.");
    PdIO.Note("Specify an output file using the -o option, or use '-o -' to force output to stdout.", "", "");
    PdIO.Exit(PdIO.AppError)
  END
END CheckTerminal;

BEGIN
  tmp := ""; tex := FALSE; gropdf := FALSE; mom := FALSE; lout := FALSE;
  poroff := FALSE; mm := FALSE;
  safe := TRUE; runs := LoutRuns; seen := NIL; images := 0
END PdPdf.
