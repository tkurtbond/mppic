MODULE PicIO;
(* PicIO: mppic's input and output, and its messages.

   Input is read whole into a flat array of bytes (a Text). Output goes
   to standard output or to one file, through a buffer, as strings,
   characters and Ropes. Messages go to standard error as gpic writes
   them: "mppic:file:line: error: msg" or "warning:", and "mppic: ..."
   where there is no file. An error in a picture is counted, and mppic
   goes on and ends with PictureError; a fatal error, such as a file that
   cannot be opened, ends it at once with FatalError. *)

IMPORT SYSTEM, Platform, Err, Out, Ropes;

CONST
  (* exit statuses, as gpic's *)
  Success* = 0;
  PictureError* = 1;  (* an error in a picture *)
  UsageError* = 2;    (* a bad command line; ArgParser exits with it *)
  FatalError* = 3;    (* e.g. a file that cannot be opened *)

  Program* = "mppic";
  StdInName* = "<standard input>";  (* standard input's name in messages *)

  (* what TryReadFile did *)
  Opened* = 0; Unopened* = 1; Unread* = 2;

  BufSize = 8192;
  ReadChunk = 65536;

TYPE
  (* A text read whole: its bytes are t[0 .. len-1], len kept apart. *)
  Text* = POINTER TO ARRAY OF CHAR;

VAR
  errors*: LONGINT;  (* the errors reported so far *)
  out: Platform.FileHandle;
  outIsFile: BOOLEAN;
  outName: ARRAY 4096 OF CHAR;
  buf: ARRAY BufSize OF CHAR;
  bufLen: LONGINT;

(* Messages *)

(* Ends the program with the exit status code, after writing what is
   buffered for standard output and for the output. *)
PROCEDURE Exit*(code: INTEGER);
BEGIN
  IF bufLen > 0 THEN
    IF Platform.Write(out, SYSTEM.ADR(buf[0]), bufLen) # 0 THEN END;
    bufLen := 0
  END;
  Out.Flush; Err.Flush;
  Platform.Exit(code)
END Exit;

(* Writes "mppic:file:line: kind: msg" and a new line to standard error;
   "mppic: kind: msg" when file is empty, and "mppic:file: kind: msg"
   when line is negative. *)
PROCEDURE Report(file: ARRAY OF CHAR; line: LONGINT; kind, msg: ARRAY OF CHAR);
BEGIN
  Out.Flush;
  Err.String(Program); Err.Char(":");
  IF file # "" THEN
    Err.String(file); Err.Char(":");
    IF line >= 0 THEN Err.Int(line, 0); Err.Char(":") END
  END;
  Err.Char(" "); Err.String(kind); Err.String(": "); Err.String(msg); Err.Ln;
  Err.Flush
END Report;

(* Reports an error in a picture at line line of file, and counts it. *)
PROCEDURE Error*(file: ARRAY OF CHAR; line: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(file, line, "error", msg); INC(errors)
END Error;

(* Reports an error at line line of file that, as in gpic, does not
   change the exit status: a nested .PS. *)
PROCEDURE ErrorUncounted*(file: ARRAY OF CHAR; line: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(file, line, "error", msg)
END ErrorUncounted;

(* The characters of r, followed by 0X. *)
PROCEDURE Chars(r: Ropes.Rope): Text;
  VAR t: Text; n: LONGINT;
BEGIN
  n := Ropes.Length(r); NEW(t, n + 1);
  IF n > 0 THEN Ropes.Blit(r, 0, t^, 0, n) END;
  t[n] := 0X;
  RETURN t
END Chars;

(* Error, with the message a rope. *)
PROCEDURE ErrorRope*(file: ARRAY OF CHAR; line: LONGINT; msg: Ropes.Rope);
  VAR t: Text;
BEGIN
  t := Chars(msg); Error(file, line, t^)
END ErrorRope;

(* ErrorUncounted, with the message a rope. *)
PROCEDURE ErrorRopeUncounted*(file: ARRAY OF CHAR; line: LONGINT; msg: Ropes.Rope);
  VAR t: Text;
BEGIN
  t := Chars(msg); ErrorUncounted(file, line, t^)
END ErrorRopeUncounted;

(* Writes the characters of a chunk to standard error. *)
PROCEDURE VisitErrChunk(VAR chunk: ARRAY OF CHAR): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO LEN(chunk) - 1 DO Err.Char(chunk[i]) END;
  RETURN TRUE
END VisitErrChunk;

(* Writes r and a new line to standard error, as pic's print does. *)
PROCEDURE Print*(r: Ropes.Rope);
BEGIN
  Out.Flush;
  Ropes.IterateChunks(r, VisitErrChunk); Err.Ln;
  Err.Flush
END Print;

(* Reports a warning at line line of file; with file empty, one about no
   file, "mppic: warning: msg". *)
PROCEDURE Warning*(file: ARRAY OF CHAR; line: LONGINT; msg: ARRAY OF CHAR);
BEGIN
  Report(file, line, "warning", msg)
END Warning;

(* Warning, with the message a rope. *)
PROCEDURE WarningRope*(file: ARRAY OF CHAR; line: LONGINT; msg: Ropes.Rope);
  VAR t: Text;
BEGIN
  t := Chars(msg); Warning(file, line, t^)
END WarningRope;

(* Writes "mppic: fatal error: abcd", the strings a to d, and ends the
   program with FatalError. *)
PROCEDURE Fatal*(a, b, c, d: ARRAY OF CHAR);
BEGIN
  Out.Flush;
  Err.String(Program); Err.String(": fatal error: ");
  Err.String(a); Err.String(b); Err.String(c); Err.String(d); Err.Ln;
  Exit(FatalError)
END Fatal;

(* Ends the program, as Fatal does, with the message given at line
   line of file. *)
PROCEDURE FatalAt*(file: ARRAY OF CHAR; line: LONGINT; a, b, c, d: ARRAY OF CHAR);
BEGIN
  Out.Flush;
  Err.String(Program); Err.Char(":"); Err.String(file); Err.Char(":");
  Err.Int(line, 0); Err.String(": fatal error: ");
  Err.String(a); Err.String(b); Err.String(c); Err.String(d); Err.Ln;
  Exit(FatalError)
END FatalAt;

(* Input *)

(* Makes t hold at least need bytes, keeping its first len; t may be
   NIL. *)
PROCEDURE Reserve*(VAR t: Text; len, need: LONGINT);
  VAR n: Text; size, i: LONGINT;
BEGIN
  IF t = NIL THEN size := ReadChunk ELSE size := LEN(t^) END;
  WHILE size < need DO size := size * 2 END;
  IF (t = NIL) OR (size > LEN(t^)) THEN
    NEW(n, size);
    i := 0; WHILE i < len DO n[i] := t[i]; INC(i) END;
    t := n
  END
END Reserve;

(* Reads all of h into t; len is how many bytes. *)
PROCEDURE ReadHandle(h: Platform.FileHandle; VAR t: Text; VAR len: LONGINT): Platform.ErrorCode;
  VAR n: LONGINT; e: Platform.ErrorCode;
BEGIN
  t := NIL; len := 0;
  LOOP
    IF (t = NIL) OR (LEN(t^) - len < ReadChunk) THEN Reserve(t, len, len + ReadChunk) END;
    e := Platform.Read(h, SYSTEM.ADR(t[len]), LEN(t^) - len, n);
    IF e # 0 THEN
      IF ~Platform.Interrupted(e) THEN RETURN e END
    ELSIF n = 0 THEN
      EXIT
    ELSE
      INC(len, n)
    END
  END;
  RETURN 0
END ReadHandle;

(* What went wrong, as strerror says it, for the errors Platform tells
   apart; "" for another. *)
PROCEDURE Reason(e: Platform.ErrorCode; VAR s: ARRAY OF CHAR);
BEGIN
  IF Platform.Absent(e) THEN COPY(": No such file or directory", s)
  ELSIF Platform.Inaccessible(e) THEN COPY(": Permission denied", s)
  ELSE s[0] := 0X
  END
END Reason;

(* Reads the file name, or standard input when name is "-", whole into
   t; len is its length in bytes. A file that cannot be opened or read
   is a fatal error, as in gpic. *)
PROCEDURE ReadFile*(name: ARRAY OF CHAR; VAR t: Text; VAR len: LONGINT);
  VAR h: Platform.FileHandle; e, e2: Platform.ErrorCode;
    n: ARRAY 4096 OF CHAR; why: ARRAY 64 OF CHAR;
BEGIN
  IF name = "-" THEN
    e := ReadHandle(Platform.StdIn, t, len);
    IF e # 0 THEN Fatal("cannot read standard input", "", "", "") END
  ELSE
    COPY(name, n);
    e := Platform.OldRO(n, h);
    IF e # 0 THEN Reason(e, why); Fatal("cannot open '", name, "'", why) END;
    e := ReadHandle(h, t, len);
    e2 := Platform.Close(h);
    IF e # 0 THEN Reason(e, why); Fatal("cannot read '", name, "'", why) END
  END
END ReadFile;

(* Reads the file name whole into t, as ReadFile does but with no
   fatal error, for pic's "copy": Opened, Unopened, with why what went
   wrong (": No such file or directory", or "" if Platform does not
   tell), or Unread (a directory, say), with t empty. *)
PROCEDURE TryReadFile*(name: ARRAY OF CHAR; VAR t: Text; VAR len: LONGINT;
  VAR why: ARRAY OF CHAR): INTEGER;
  VAR h: Platform.FileHandle; e, e2: Platform.ErrorCode; n: ARRAY 4096 OF CHAR;
BEGIN
  why[0] := 0X; t := NIL; len := 0;
  COPY(name, n);
  e := Platform.OldRO(n, h);
  IF e # 0 THEN Reason(e, why); RETURN Unopened END;
  e := ReadHandle(h, t, len);
  e2 := Platform.Close(h);
  IF e # 0 THEN t := NIL; len := 0; RETURN Unread END;
  RETURN Opened
END TryReadFile;

(* Output *)

(* Ends the program because the output cannot be written. *)
PROCEDURE WriteFailed;
BEGIN
  bufLen := 0;
  IF outIsFile THEN Fatal("cannot write '", outName, "'", "")
  ELSE Fatal("cannot write standard output", "", "", "")
  END
END WriteFailed;

(* Sends what is buffered to the output. *)
PROCEDURE FlushBuf;
BEGIN
  IF bufLen > 0 THEN
    IF Platform.Write(out, SYSTEM.ADR(buf[0]), bufLen) # 0 THEN WriteFailed END;
    bufLen := 0
  END
END FlushBuf;

(* Makes the file name the output, or standard output when name is "" or
   "-". The file is created, or emptied if it is there. *)
PROCEDURE OpenOutput*(name: ARRAY OF CHAR);
  VAR e: Platform.ErrorCode; why: ARRAY 64 OF CHAR;
BEGIN
  FlushBuf;
  IF (name = "") OR (name = "-") THEN
    out := Platform.StdOut; outIsFile := FALSE; outName := ""
  ELSE
    COPY(name, outName);
    e := Platform.New(outName, out);
    IF e # 0 THEN Reason(e, why); Fatal("cannot create '", name, "'", why) END;
    outIsFile := TRUE
  END
END OpenOutput;

(* Writes the bytes t[start .. start+len-1]. *)
PROCEDURE WriteChars*(VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  IF len >= BufSize THEN
    FlushBuf;
    IF Platform.Write(out, SYSTEM.ADR(t[start]), len) # 0 THEN WriteFailed END
  ELSE
    IF bufLen + len > BufSize THEN FlushBuf END;
    WHILE len > 0 DO buf[bufLen] := t[start]; INC(bufLen); INC(start); DEC(len) END
  END
END WriteChars;

(* Writes the character ch. *)
PROCEDURE WriteChar*(ch: CHAR);
BEGIN
  IF bufLen = BufSize THEN FlushBuf END;
  buf[bufLen] := ch; INC(bufLen)
END WriteChar;

(* Writes the string s, up to its 0X. *)
PROCEDURE WriteString*(s: ARRAY OF CHAR);
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < LEN(s)) & (s[i] # 0X) DO WriteChar(s[i]); INC(i) END
END WriteString;

(* Writes the number n, which is not negative, in decimal. *)
PROCEDURE WriteInt*(n: LONGINT);
  VAR d: ARRAY 24 OF CHAR; i: INTEGER;
BEGIN
  ASSERT(n >= 0, 100);
  i := 0;
  REPEAT d[i] := CHR(ORD("0") + n MOD 10); n := n DIV 10; INC(i) UNTIL n = 0;
  WHILE i > 0 DO DEC(i); WriteChar(d[i]) END
END WriteInt;

(* Writes a new line. *)
PROCEDURE WriteLn*;
BEGIN
  WriteChar(0AX)
END WriteLn;

(* A chunk is all LEN(chunk) characters of a leaf, with no 0X after. *)
PROCEDURE VisitChunk(VAR chunk: ARRAY OF CHAR): BOOLEAN;
BEGIN
  WriteChars(chunk, 0, LEN(chunk));
  RETURN TRUE
END VisitChunk;

(* Writes the rope r. *)
PROCEDURE WriteRope*(r: Ropes.Rope);
BEGIN
  Ropes.IterateChunks(r, VisitChunk)
END WriteRope;

(* Runs cmd, pic's "sh" under -U, with the shell, once what is written
   so far is out; its status is not used, as in gpic. *)
PROCEDURE Shell*(cmd: Ropes.Rope);
  VAR t: Text; status: INTEGER;
BEGIN
  FlushBuf; Out.Flush; Err.Flush;
  t := Chars(cmd); status := Platform.System(t^)
END Shell;

(* Writes what is buffered and closes the output if it is a file. *)
PROCEDURE CloseOutput*;
BEGIN
  FlushBuf;
  IF outIsFile THEN
    IF Platform.Close(out) # 0 THEN WriteFailed END;
    outIsFile := FALSE
  END;
  out := Platform.StdOut
END CloseOutput;

BEGIN
  out := Platform.StdOut; outIsFile := FALSE; outName := ""; bufLen := 0;
  errors := 0
END PicIO.
