MODULE mppic;
(* mppic: GNU pic for MetaPost. Reads pictures in the pic language, as
   groff 1.25's GNU pic does, and writes MetaPost: MetaFun for ConTeXt
   by default, or plain MetaPost.

   mppic [options] [file ...]

   Each file, or standard input if there is none or for "-", is read in
   turn; the pictures in it are translated and the other lines copied
   through. Under --mpost each picture is a figure of plain MetaPost
   (PicMetaPost), and "end" follows the last; under --dump it is
   written as a geometry dump (PicDump), with nothing else. So far
   (Phase 6.1) MetaFun, the default, is each picture parsed and its
   lines written as MetaPost comments. *)

IMPORT Out, ArgParser, PicIO, PicFile, PicInput, PicParser, PicOutput, PicDump,
  PicMetaPost;

CONST
  Version = "0.1.0";

  (* what is written: --metafun, --mpost, --dump *)
  MetaFun = 0; MPost = 1; Dump = 2;

TYPE
  Name = POINTER TO ARRAY OF CHAR;
  File = POINTER TO FileDesc;
  FileDesc = RECORD
    name: Name;
    next: File
  END;

  (* A Reader that parses each picture and writes it as MetaPost
     comments. *)
  Echo = POINTER TO EchoDesc;
  EchoDesc = RECORD (PicInput.ReaderDesc)
    count: LONGINT  (* the pictures so far, in all files *)
  END;

  (* A Reader that parses each picture and draws it with its driver:
     the geometry dump or plain MetaPost. *)
  Dumper = POINTER TO DumperDesc;
  DumperDesc = RECORD (PicInput.ReaderDesc)
    driver: PicOutput.Driver
  END;

VAR
  parser: ArgParser.Parser;
  files, lastFile: File;
  output: ArgParser.String;  (* -o, or "" *)
  form: INTEGER;             (* MetaFun, MPost or Dump *)
  troffText: BOOLEAN;        (* --troff-text *)
  safer, saferGiven, unsafe: BOOLEAN;  (* -S wins over -U, as in gpic *)
  done: BOOLEAN;             (* --help or --version: nothing more to do *)

(* The command line *)

PROCEDURE Help(): BOOLEAN;
BEGIN
  parser.Usage; done := TRUE;
  RETURN FALSE
END Help;

PROCEDURE ShowVersion(): BOOLEAN;
BEGIN
  Out.String("mppic version "); Out.String(Version); Out.Ln;
  done := TRUE;
  RETURN FALSE
END ShowVersion;

PROCEDURE SetMetaFun(): BOOLEAN;
BEGIN form := MetaFun; RETURN TRUE
END SetMetaFun;

PROCEDURE SetMPost(): BOOLEAN;
BEGIN form := MPost; RETURN TRUE
END SetMPost;

PROCEDURE SetDump(): BOOLEAN;
BEGIN form := Dump; RETURN TRUE
END SetDump;

PROCEDURE SetTroffText(): BOOLEAN;
BEGIN troffText := TRUE; RETURN TRUE
END SetTroffText;

PROCEDURE SetOutput(VAR arg: ARRAY OF CHAR): BOOLEAN;
BEGIN COPY(arg, output); RETURN TRUE
END SetOutput;

PROCEDURE SetSafer(): BOOLEAN;
BEGIN safer := TRUE; saferGiven := TRUE; RETURN TRUE
END SetSafer;

PROCEDURE SetUnsafe(): BOOLEAN;
BEGIN unsafe := TRUE; RETURN TRUE
END SetUnsafe;

PROCEDURE SetCompat(): BOOLEAN;
BEGIN PicFile.compat := TRUE; RETURN TRUE
END SetCompat;

(* -t, -n, -D: gpic's, with nothing to do here *)
PROCEDURE Ignore(): BOOLEAN;
BEGIN RETURN TRUE
END Ignore;

(* -T dev *)
PROCEDURE IgnoreArg(VAR arg: ARRAY OF CHAR): BOOLEAN;
BEGIN RETURN TRUE
END IgnoreArg;

PROCEDURE IgnoreC(): BOOLEAN;
BEGIN
  PicIO.Warning("", 0, "option -c is ignored: it changes only gpic's TeX output");
  RETURN TRUE
END IgnoreC;

PROCEDURE IgnoreZ(): BOOLEAN;
BEGIN
  PicIO.Warning("", 0, "option -z is ignored: it changes only gpic's TeX output");
  RETURN TRUE
END IgnoreZ;

(* Collects an input file; "-" is standard input. *)
PROCEDURE AddInput(startIdx: INTEGER; VAR arg: ARRAY OF CHAR): BOOLEAN;
  VAR f: File; i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(arg)) & (arg[i] # 0X) DO INC(i) END;
  NEW(f); NEW(f.name, i + 1); COPY(arg, f.name^); f.next := NIL;
  IF files = NIL THEN files := f ELSE lastFile.next := f END;
  lastFile := f;
  RETURN TRUE
END AddInput;

PROCEDURE ParseCommandLine;
  PROCEDURE Opt(short: CHAR; long, desc: ARRAY OF CHAR; h: ArgParser.OptionHandler);
  BEGIN parser.AddOption(ArgParser.MakeOption(short, long, desc, h))
  END Opt;
BEGIN
  parser := ArgParser.NewParser("mppic [options] [file ...]", AddInput);
  Opt(0X, "metafun", "Write MetaFun, for ConTeXt (the default).", SetMetaFun);
  Opt(0X, "mpost", "Write plain MetaPost.", SetMPost);
  Opt(0X, "dump", "Write a geometry dump, for the tests.", SetDump);
  Opt(0X, "troff-text", "Translate troff escapes in text.", SetTroffText);
  parser.AddOption(ArgParser.MakeStringOption("o", "",
    "Write to this file, not standard output.", SetOutput));
  Opt("S", "", "Safer mode: sh commands are ignored (the default).", SetSafer);
  Opt("U", "", "Unsafe mode: sh commands are run; -S wins.", SetUnsafe);
  Opt("C", "", ".PS and .PE may be followed by any character.", SetCompat);
  Opt("v", "version", "Show the version and stop.", ShowVersion);
  Opt(0X, "help", "Show this help and stop.", Help);
  Opt("t", "", "Accepted for gpic's sake; ignored.", Ignore);
  Opt("n", "", "Accepted for gpic's sake; ignored.", Ignore);
  Opt("D", "", "Accepted for gpic's sake; ignored.", Ignore);
  parser.AddOption(ArgParser.MakeStringOption("T", "",
    "Accepted for gpic's sake; ignored.", IgnoreArg));
  Opt("c", "", "Ignored, with a warning (gpic's TeX output).", IgnoreC);
  Opt("z", "", "Ignored, with a warning (gpic's TeX output).", IgnoreZ);
  parser.ParseArguments(1)
END ParseCommandLine;

(* Writing each picture as comments *)

PROCEDURE WriteWhere(file: ARRAY OF CHAR; line: LONGINT);
BEGIN
  PicIO.WriteString(" ("); PicIO.WriteString(file); PicIO.WriteChar(":");
  PicIO.WriteInt(line); PicIO.WriteChar(")")
END WriteWhere;

PROCEDURE (h: Echo) Begin*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  INC(h.count);
  PicIO.WriteString("% mppic: picture "); PicIO.WriteInt(h.count);
  WriteWhere(file, line);
  IF len > 0 THEN PicIO.WriteString(": "); PicIO.WriteChars(t, start, len) END;
  PicIO.WriteLn;
  PicOutput.Size(t, start, len);
  h.Begin^(file, line, t, start, len)
END Begin;

PROCEDURE (h: Echo) Line*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  PicIO.WriteChar("%");
  IF len > 0 THEN PicIO.WriteChar(" "); PicIO.WriteChars(t, start, len) END;
  PicIO.WriteLn;
  h.Line^(file, line, t, start, len)
END Line;

PROCEDURE (h: Echo) End*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  PicIO.WriteString("% mppic: end of picture "); PicIO.WriteInt(h.count);
  IF len > 0 THEN
    WriteWhere(file, line); PicIO.WriteString(": "); PicIO.WriteChars(t, start, len)
  END;
  PicIO.WriteLn;
  h.End^(file, line, t, start, len)
END End;

PROCEDURE (h: Echo) Picture*;
BEGIN
  PicParser.Parse
END Picture;

(* The geometry dump *)

PROCEDURE (h: Dumper) Begin*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  PicOutput.Size(t, start, len);
  h.Begin^(file, line, t, start, len)
END Begin;

PROCEDURE (h: Dumper) Picture*;
BEGIN
  PicParser.Parse;
  IF ~PicParser.quit THEN PicOutput.Draw(h.driver) END
END Picture;

(* Reads the file f and translates it. *)
PROCEDURE Translate(f: File; h: PicFile.Handler);
  VAR text: PicIO.Text; len: LONGINT;
BEGIN
  PicIO.ReadFile(f.name^, text, len);
  IF f.name^ = "-" THEN PicFile.Process(PicIO.StdInName, text^, len, h)
  ELSE PicFile.Process(f.name^, text^, len, h)
  END
END Translate;

PROCEDURE Run;
  VAR e: Echo; d: Dumper; mp: PicMetaPost.Driver; h: PicFile.Handler; f: File;
    dash: ARRAY 2 OF CHAR;
BEGIN
  IF files = NIL THEN dash := "-"; IF AddInput(0, dash) THEN END END;
  PicIO.OpenOutput(output);
  IF form = Dump THEN
    NEW(d); d.driver := PicDump.New(); h := d; PicFile.copy := FALSE
  ELSIF form = MPost THEN
    NEW(d); mp := PicMetaPost.New(); d.driver := mp; h := d
  ELSE
    NEW(e); e.count := 0; h := e
  END;
  f := files;
  WHILE f # NIL DO Translate(f, h); f := f.next END;
  IF form = MPost THEN PicMetaPost.Finish(mp) END;
  PicIO.CloseOutput;
  IF PicIO.errors > 0 THEN PicIO.Exit(PicIO.PictureError) END
END Run;

BEGIN
  files := NIL; lastFile := NIL; output := "";
  form := MetaFun; troffText := FALSE;
  safer := TRUE; saferGiven := FALSE; unsafe := FALSE;
  done := FALSE;
  ParseCommandLine;
  IF done THEN PicIO.Exit(PicIO.Success) END;
  IF unsafe & ~saferGiven THEN safer := FALSE END;
  Run
END mppic.
