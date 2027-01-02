MODULE podoc;
(* podoc: the parts of pandoc that the user's writing builds need, in
   Oberon-2. The command line is pandoc's: podoc [OPTIONS] [FILES];
   PdOptions reads it and works out the formats.

   The inputs are joined as pandoc joins them. The "source" format
   writes them out unchanged; the others read them as pandoc markdown.

   The document's metadata is that of the metadata files, then of the
   document, then of -M, the later replacing the earlier, key by
   key.

   The template's variables are those of -V, then those podoc sets, as
   pandoc does: sourcefile, outputfile, pandoc-version, pdf-engine,
   include-before (-B), include-after (-A), header-includes (-H) and
   curdir.

   The filters run in order on the document read: pandoc-include is
   PdInclude, the user's Lua filters are PdFilters.

   The heap may grow to poc's default limit, 1 GB, or to the number of
   megabytes PODOC_HEAP_LIMIT gives. *)

IMPORT SYSTEM, GarbageCollectedHeap, Platform, PdIO, PdSource, A := PdAst, PdMarkdown, PdRst, PdOrg, PdJson,
  T := PdTemplate, C := PdTemplateContext, PdHtml, PdMs, PdMm, PdMom, PdLout, PdLoutFonts, PdConTeXt, PdMdWriter,
  PdInclude, PdFilters, PdMermaid, PdPic, PdEq, PdXref, PdPdf, PdImages, O := PdOptions, Sh := PdShared, PdCodeAlign, PdKeywords;

CONST
  PandocVersion = "3.14"; (* the pandoc podoc follows *)

VAR
  doc: A.Doc; (* the document, once it is read *)

(* Running *)

(* Sets the heap's limit from PODOC_HEAP_LIMIT, a number of megabytes,
   when it is set; one too big for the machine's addresses is taken as
   the most they allow. Anything but a positive number ends podoc with
   status 6. *)
PROCEDURE SetHeapLimit;
  CONST mb = 1048576;
  VAR v: ARRAY 64 OF CHAR; n, most: SYSTEM.ADDRESS; i: INTEGER;
BEGIN
  v := ""; Platform.GetEnv("PODOC_HEAP_LIMIT", v);
  IF v # "" THEN
    most := MAX(SYSTEM.ADDRESS) DIV mb;
    n := 0; i := 0;
    WHILE (i < LEN(v)) & (v[i] >= "0") & (v[i] <= "9") DO
      IF n <= (most - (ORD(v[i]) - ORD("0"))) DIV 10 THEN
        n := n * 10 + (ORD(v[i]) - ORD("0"))
      ELSE
        n := most
      END;
      INC(i)
    END;
    IF (i < LEN(v)) & (v[i] # 0X) OR (n = 0) THEN
      PdIO.Fail("PODOC_HEAP_LIMIT", "not a positive number of megabytes", 6)
    END;
    GarbageCollectedHeap.SetHeapLimit(n * mb)
  END
END SetHeapLimit;

(* Sets the keys of the map from in the map to *)
PROCEDURE MergeMeta(to, from: A.MetaMapV);
  VAR e: A.MetaEntry;
BEGIN
  e := from.entries;
  WHILE e # NIL DO A.SetMeta(to, e.key, e.value); e := e.next END
END MergeMeta;

(* Runs the filters on the document d *)
PROCEDURE RunFilters(d: A.Doc);
  VAR f: O.Filter; n: O.String; i: O.File;
BEGIN
  f := O.filters;
  WHILE f # NIL DO
    O.FileName(f.name^, n);
    IF n = "pandoc-include" THEN
      i := O.files;
      WHILE i # NIL DO PdInclude.AddInput(i.name^); i := i.next END;
      PdInclude.Expand(d, f.name^)
    ELSIF n = "subs.lua" THEN PdFilters.Subs(d, f.name^)
    ELSIF n = "strip-comments.lua" THEN PdFilters.StripComments(d)
    ELSIF n = "general.lua" THEN PdFilters.General(d, O.filterFormat)
    ELSIF n = "toc-columns.lua" THEN PdFilters.TocColumns(d)
    ELSIF n = "combine-docs.lua" THEN PdFilters.CombineDocs(d, f.name^)
    ELSIF (n = "pandoc-mermaid-selenium-filter") OR (n = "pomermaid") THEN
      PdMermaid.Draw(d, O.to, O.Poroff())
    ELSIF n = "mppic" THEN PdPic.Draw(d, O.to)
    ELSIF n = "polout-eq" THEN PdEq.Draw(d, O.to)
    ELSIF n = "podoc-xref" THEN PdXref.Refer(d, O.to, O.numberSections, O.topLevelDivision)
    END;
    f := f.next
  END
END RunFilters;

(* The document in text[0 .. len-1], with the metadata of the metadata
   files and -M *)
PROCEDURE ReadDoc(text: PdIO.Text; len: LONGINT): A.Doc;
  VAR m: A.MetaMapV; f: O.File; d: A.Doc;
BEGIN
  PdMarkdown.gridTables := O.gridTables;
  PdMarkdown.titleBlock := O.titleBlock;
  PdMarkdown.columns := O.columns; PdRst.columns := O.columns;
  PdOrg.columns := O.columns;
  m := A.NewMetaMap();
  f := O.metaFiles;
  WHILE f # NIL DO
    MergeMeta(m, PdMarkdown.ReadMetaFile(f.name^, O.tabStop));
    f := f.next
  END;
  IF O.rst THEN
    PdRst.autoIds := O.autoIds; PdRst.lhs := O.lhs; PdRst.standalone := O.standalone;
    IF O.unknown = "warn" THEN PdRst.unknown := PdRst.WarnUnknown
    ELSIF O.unknown = "error" THEN PdRst.unknown := PdRst.FailUnknown
    ELSE PdRst.unknown := PdRst.Quiet
    END;
    d := PdRst.Read(text, len, O.tabStop)
  ELSIF O.org THEN
    PdOrg.autoIds := O.OrgAutoIds IN O.orgExts;
    PdOrg.asciiIds := O.OrgAsciiIds IN O.orgExts;
    PdOrg.gfmIds := O.OrgGfmIds IN O.orgExts;
    PdOrg.citations := O.OrgCitations IN O.orgExts;
    PdOrg.specialStrings := O.OrgSpecialStrings IN O.orgExts;
    PdOrg.taskLists := O.OrgTaskLists IN O.orgExts;
    PdOrg.smart := O.OrgSmart IN O.orgExts;
    PdOrg.smartQuotes := O.OrgSmartQuotes IN O.orgExts;
    PdOrg.fancyLists := O.OrgFancyLists IN O.orgExts;
    PdOrg.eastAsian := O.OrgEastAsian IN O.orgExts;
    PdOrg.standalone := O.standalone;
    IF O.unknown = "warn" THEN PdOrg.unknown := PdOrg.WarnUnknown
    ELSIF O.unknown = "error" THEN PdOrg.unknown := PdOrg.FailUnknown
    ELSE PdOrg.unknown := PdOrg.Quiet
    END;
    d := PdOrg.Read(text, len, O.tabStop)
  ELSE
    d := PdMarkdown.Read(text, len, O.tabStop)
  END;
  MergeMeta(m, d.meta); MergeMeta(m, O.cmdMeta);
  d.meta := m;
  RunFilters(d);
  RETURN d
END ReadDoc;

(* The document read from text, read once *)
PROCEDURE Doc(text: PdIO.Text; len: LONGINT): A.Doc;
BEGIN
  IF doc = NIL THEN doc := ReadDoc(text, len) END;
  RETURN doc
END Doc;

(* Adds the contents of the files to the list variable key *)
PROCEDURE AddFiles(key: ARRAY OF CHAR; f: O.File);
BEGIN
  WHILE f # NIL DO C.AddFileContents(key, f.name^); f := f.next END
END AddFiles;

(* The variables podoc sets, after -V, as pandoc's outputSettings sets
   them *)
PROCEDURE SetVariables;
  VAR f: O.File;
BEGIN
  IF O.files = NIL THEN C.AddListString("sourcefile", "-")
  ELSE
    f := O.files;
    WHILE f # NIL DO C.AddListString("sourcefile", f.name^); f := f.next END
  END;
  IF O.output = "" THEN C.SetVariableIfAbsent("outputfile", "-")
  ELSE C.SetVariableIfAbsent("outputfile", O.output)
  END;
  C.SetVariableIfAbsent("pandoc-version", PandocVersion);
  IF O.pdfEngine # "" THEN C.SetVariableIfAbsent("pdf-engine", O.pdfEngine) END;
  AddFiles("include-before", O.before);
  AddFiles("include-after", O.after);
  AddFiles("header-includes", O.header);
  C.SetVariableIfAbsent("curdir", Platform.CWD)
END SetVariables;

PROCEDURE Run;
  VAR text: PdIO.Text; len: LONGINT; f: O.File; tmpl: T.Template;
    to: O.String; src: ARRAY 4096 OF CHAR;
BEGIN
  O.Resolve;
  COPY(O.to, to); doc := NIL;
  IF O.codeStyle # "" THEN Sh.cmdCodeStyle := Sh.CodeStyleOf(O.codeStyle) END;
  IF O.codeAlign # "" THEN Sh.cmdCodeAlign := PdCodeAlign.AlignOf(O.codeAlign) END;
  f := O.codeKeywords;
  WHILE f # NIL DO PdKeywords.AddFile(f.name^); f := f.next END;
  IF O.pdf THEN PdPdf.CheckTerminal END;
  f := O.metaFiles;
  WHILE f # NIL DO
    IF ~PdIO.Exists(f.name^) THEN
      PdIO.Message3("Could not find metadata file '", f.name^, "'");
      PdIO.Exit(PdIO.CouldNotFindMetadataFile)
    END;
    f := f.next
  END;
  SetVariables;
  (* json has no default template, and writes none *)
  tmpl := NIL;
  IF O.standalone & (O.template # "") THEN C.Get(O.template, to, tmpl)
  ELSIF O.standalone & (to = "html") THEN C.GetDefault("html5", tmpl)
  ELSIF O.standalone & (to = "ms") & O.Poroff() THEN C.GetDefault("poroff.ms", tmpl)
  ELSIF O.standalone & (to = "ms") THEN C.GetDefault("ms", tmpl)
  ELSIF O.standalone & (to = "mm") THEN C.GetDefault("mm", tmpl)
  ELSIF O.standalone & (to = "mom") THEN C.GetDefault("mom", tmpl)
  ELSIF O.standalone & (to = "lout") THEN C.GetDefault("lout", tmpl)
  ELSIF O.standalone & (to = "context") THEN C.GetDefault("context", tmpl)
  ELSIF O.standalone & (to = "markdown") THEN C.GetDefault("markdown", tmpl)
  ELSIF O.standalone & (to = "plain") THEN C.GetDefault("plain", tmpl)
  END;
  text := NIL; len := 0;
  IF O.files = NIL THEN
    PdSource.AddFile(text, len, "-", O.tabStop)
  ELSE
    f := O.files;
    WHILE f # NIL DO
      PdSource.AddFile(text, len, f.name^, O.tabStop);
      f := f.next
    END
  END;
  IF O.Poroff() THEN PdPdf.PoroffSetting(Doc(text, len)) END;
  IF O.pdf THEN
    (* the engine's source goes to the temporary directory, ConTeXt's
       without ligatures, as pandoc writes it for a TeX engine *)
    PdPdf.Prepare(Doc(text, len), to = "context");
    PdConTeXt.SetLigatures(to # "context");
    PdPdf.Source(src); PdIO.OpenOutput(src)
  ELSE
    (* local images: copied by --extract-media; for ms and mm, converted to
       PDF (decision 23), for mom PostScript too (decision 27), for
       Lout to PNG (Phase 31.2), and for ms and mm for poroff to EPS (decision
       127), or through dpdf to PDF if dpdf cannot show them (decision
       133) *)
    PdImages.ConvertPostScript(to = "mom");
    PdImages.ConvertToPng(to = "lout");
    PdImages.ConvertToEps(((to = "ms") OR (to = "mm")) & O.Poroff());
    IF O.extractMedia # "" THEN
      PdImages.Extract(Doc(text, len), O.extractMedia, (to = "ms") OR (to = "mm") OR (to = "mom") OR (to = "lout"))
    ELSIF (to = "ms") OR (to = "mm") OR (to = "mom") OR (to = "lout") THEN PdImages.ForMs(Doc(text, len), O.output)
    END;
    PdIO.OpenOutput(O.output)
  END;
  IF to = "json" THEN
    IF O.standalone THEN PdJson.WriteDocNoNl(Doc(text, len))
    ELSE PdJson.WriteDoc(Doc(text, len))
    END
  ELSIF to = "html" THEN
    IF O.files = NIL THEN
      PdHtml.SetOptions(O.idPrefix, O.numberSections, O.wrap = "preserve", O.toc, O.tocDepth, "-")
    ELSE
      PdHtml.SetOptions(O.idPrefix, O.numberSections, O.wrap = "preserve", O.toc, O.tocDepth, O.files.name^)
    END;
    PdHtml.WriteDoc(Doc(text, len), tmpl)
  ELSIF to = "ms" THEN
    PdMs.SetOptions(O.numberSections, O.wrap = "preserve", O.toc, O.tocDepth);
    IF O.wrap = "auto" THEN PdMs.SetWidth(O.columns) ELSE PdMs.SetWidth(0) END;
    PdMs.WriteDoc(Doc(text, len), tmpl)
  ELSIF to = "mm" THEN
    PdMm.SetOptions(O.numberSections, O.wrap = "preserve", O.toc, O.tocDepth);
    IF O.wrap = "auto" THEN PdMm.SetWidth(O.columns) ELSE PdMm.SetWidth(0) END;
    PdMm.WriteDoc(Doc(text, len), tmpl)
  ELSIF to = "mom" THEN
    PdMom.SetOptions(O.wrap = "preserve", O.toc, O.tocDepth, O.numberSections,
      O.referenceLocation = "document");
    PdMom.SetOutput(O.output);
    IF O.wrap = "auto" THEN PdMom.SetWidth(O.columns) ELSE PdMom.SetWidth(0) END;
    PdMom.WriteDoc(Doc(text, len), tmpl)
  ELSIF to = "lout" THEN
    PdLout.SetOptions(O.wrap = "preserve", O.toc, O.numberSections, O.topLevelDivision);
    (* the fonts' database beside the output, or under PDF the source
       in the temporary directory (decision 116) *)
    IF ~O.pdf THEN COPY(O.output, src) END;
    IF O.files = NIL THEN PdLoutFonts.SetFiles("-", src)
    ELSE PdLoutFonts.SetFiles(O.files.name^, src)
    END;
    IF O.wrap = "auto" THEN PdLout.SetWidth(O.columns) ELSE PdLout.SetWidth(0) END;
    PdLout.WriteDoc(Doc(text, len), tmpl)
  ELSIF to = "context" THEN
    PdConTeXt.SetOptions(O.numberSections, O.wrap = "preserve", O.toc, O.tocDepth);
    PdConTeXt.SetTopLevel(O.topLevelDivision);
    IF O.wrap = "auto" THEN PdConTeXt.SetWidth(O.columns) ELSE PdConTeXt.SetWidth(0) END;
    PdConTeXt.WriteDoc(Doc(text, len), tmpl)
  ELSIF (to = "markdown") OR (to = "plain") THEN
    PdHtml.SetOptions(O.idPrefix, O.numberSections, FALSE, FALSE, O.tocDepth, "-");
    PdMdWriter.SetOptions(O.wrap = "preserve", O.toc, O.tocDepth, O.numberSections, O.idPrefix);
    PdMdWriter.SetPlain(to = "plain");
    PdMdWriter.SetGutenberg(O.gutenberg);
    PdMdWriter.SetWrapping(O.wrap = "auto", O.columns);
    PdMdWriter.WriteDoc(Doc(text, len), tmpl)
  ELSIF len > 0 THEN
    PdIO.WriteChars(text^, 0, len)
  END;
  PdIO.CloseOutput;
  IF O.pdf THEN PdPdf.Make END
END Run;

BEGIN
  SetHeapLimit;
  O.Parse;
  IF O.done THEN PdIO.CloseOutput ELSE Run END
END podoc.
