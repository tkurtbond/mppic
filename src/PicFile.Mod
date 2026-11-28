MODULE PicFile;
(* PicFile: finds the pictures in a file.

   A picture starts with a line ".PS", followed by a space or the end of
   the line, and ends with ".PE", ".PF" or ".PY" so followed; under -C
   (compat) any character may follow. Lines outside pictures are copied
   to the output unchanged, unless copy is FALSE (the geometry dump).
   A file with no ".PS" line, and something other than blanks in it, is
   one picture (mppic's choice: dialect notes). Outside a picture, a
   line ".PS <file", with a blank before the "<", is replaced by the
   file, which is read for pictures in its turn (Include). In a picture
   every line but the end is given to the Handler: one that starts with
   "." is a troff line, which the lexer drops with a warning, as gpic
   passes it to troff, unless it is data for "copy thru"; one that
   starts with "\" is pic, as gpic reads it when it writes troff
   (decision 37). *)

IMPORT PicIO;

CONST
  (* what the lexer warns of, at a line starting with "." in a picture *)
  DotWarning* = "line starting with '.' in a picture ignored";

TYPE
  Name = POINTER TO ARRAY OF CHAR;

  (* What is done with each picture. Each line is t[start .. start+len-1],
     without its new line. *)
  Handler* = POINTER TO HandlerDesc;
  HandlerDesc* = RECORD END;

VAR
  compat*: BOOLEAN;  (* -C: .PS and .PE may be followed by any character *)
  copy*: BOOLEAN;    (* whether lines outside pictures are copied; TRUE *)

(* Reports the end of file in a picture, as Handler.Abandon says. *)
PROCEDURE ReportEnd*(file: ARRAY OF CHAR; line, start: LONGINT);
BEGIN
  PicIO.Error(file, line, "end of file before .PE, .PF, or .PY");
  PicIO.Error(file, start, ".PS was here")
END ReportEnd;

(* A picture starts at line line of file; t[start .. start+len-1] is its
   .PS line, or len = 0 for a file that is one picture. *)
PROCEDURE (h: Handler) Begin*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
END Begin;

(* A line of pic, line line of file. *)
PROCEDURE (h: Handler) Line*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
END Line;

(* The picture ends at line line; t[start .. start+len-1] is its end
   line, or len = 0 at the end of a file that is one picture. *)
PROCEDURE (h: Handler) End*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
END End;

(* The file ended in the picture that started at line start, before its
   end line; line is the line after its last new line (the last line
   itself, if the file does not end with one). Reports the end of file
   as gpic does: line and start are where its two errors are reported.
   A handler may report them later (PicInput.Reader does). *)
PROCEDURE (h: Handler) Abandon*(file: ARRAY OF CHAR; line, start: LONGINT);
BEGIN
  ReportEnd(file, line, start)
END Abandon;

(* Whether the line t[s .. e-1] is the marker "." "P" c, for c one of
   the characters in cs, followed by a space or the end of the line, or
   by anything under -C. *)
PROCEDURE IsMarker(VAR t: ARRAY OF CHAR; s, e: LONGINT; cs: ARRAY OF CHAR): BOOLEAN;
  VAR i: INTEGER; found: BOOLEAN;
BEGIN
  IF (e - s < 3) OR (t[s] # ".") OR (t[s + 1] # "P") THEN RETURN FALSE END;
  found := FALSE; i := 0;
  WHILE ~found & (cs[i] # 0X) DO found := t[s + 2] = cs[i]; INC(i) END;
  RETURN found & ((e - s = 3) OR (t[s + 3] = " ") OR compat)
END IsMarker;

(* Where the line that starts at s ends: the index of its new line, or
   len. *)
PROCEDURE LineEnd(VAR t: ARRAY OF CHAR; s, len: LONGINT): LONGINT;
BEGIN
  WHILE (s < len) & (t[s] # 0AX) DO INC(s) END;
  RETURN s
END LineEnd;

(* Whether t[0 .. len-1] has a .PS line. *)
PROCEDURE HasStart(VAR t: ARRAY OF CHAR; len: LONGINT): BOOLEAN;
  VAR s, e: LONGINT;
BEGIN
  s := 0;
  WHILE s < len DO
    e := LineEnd(t, s, len);
    IF IsMarker(t, s, e, "S") THEN RETURN TRUE END;
    s := e + 1
  END;
  RETURN FALSE
END HasStart;

(* Whether t[0 .. len-1] has something other than blanks and new lines. *)
PROCEDURE HasText(VAR t: ARRAY OF CHAR; len: LONGINT): BOOLEAN;
  VAR i: LONGINT;
BEGIN
  i := 0;
  WHILE (i < len) & ((t[i] = " ") OR (t[i] = 09X) OR (t[i] = 0AX) OR (t[i] = 0DX)) DO INC(i) END;
  RETURN i < len
END HasText;

(* Whether the line t[s .. e-1] is ".PS <file", and if it is, name :=
   file: after ".PS", blanks (at least one), "<", blanks, and the file's
   name up to a blank or the end of the line. *)
PROCEDURE IsInclude(VAR t: ARRAY OF CHAR; s, e: LONGINT; VAR name: Name): BOOLEAN;
  VAR i, j, k: LONGINT;
BEGIN
  IF (e - s < 5) OR (t[s] # ".") OR (t[s + 1] # "P") OR (t[s + 2] # "S")
    OR (t[s + 3] # " ") & (t[s + 3] # 09X) THEN
    RETURN FALSE
  END;
  i := s + 3; WHILE (i < e) & ((t[i] = " ") OR (t[i] = 09X)) DO INC(i) END;
  IF (i = e) OR (t[i] # "<") THEN RETURN FALSE END;
  INC(i); WHILE (i < e) & ((t[i] = " ") OR (t[i] = 09X)) DO INC(i) END;
  j := i; WHILE (j < e) & (t[j] # " ") & (t[j] # 09X) DO INC(j) END;
  NEW(name, j - i + 1);
  FOR k := i TO j - 1 DO name[k - i] := t[k] END;
  name[j - i] := 0X;
  RETURN TRUE
END IsInclude;

PROCEDURE ^Run(file: ARRAY OF CHAR; VAR t: ARRAY OF CHAR; len: LONGINT; h: Handler;
  top: BOOLEAN);

(* Processes the file name, from a ".PS <name" line, line line of file,
   in its place. As in gpic, a file that cannot be opened is a fatal
   error, one that cannot be read (a directory) is passed by, and a
   missing name is reported, and not counted; but at the line of the
   ".PS <", where gpic gives the line after it (decision 46). *)
PROCEDURE Include(name: Name; file: ARRAY OF CHAR; line: LONGINT; h: Handler);
  VAR text: PicIO.Text; len: LONGINT; why: ARRAY 64 OF CHAR;
BEGIN
  IF name^ = "" THEN
    PicIO.ErrorUncounted(file, line, "missing filename after '<'")
  ELSIF PicIO.TryReadFile(name^, text, len, why) = PicIO.Unopened THEN
    PicIO.FatalAt(file, line, "cannot open '", name^, "'", why)
  ELSIF len > 0 THEN
    Run(name^, text^, len, h, FALSE)
  END
END Include;

(* Process, for the file given (top) or one a ".PS <" line names. *)
PROCEDURE Run(file: ARRAY OF CHAR; VAR t: ARRAY OF CHAR; len: LONGINT; h: Handler;
  top: BOOLEAN);
  VAR s, e, line, startLine: LONGINT; inPicture, whole: BOOLEAN; name: Name;
BEGIN
  whole := top & ~HasStart(t, len) & HasText(t, len);
  inPicture := whole;
  IF whole THEN h.Begin(file, 1, t, 0, 0) END;
  startLine := 1;
  s := 0; line := 0;
  WHILE s < len DO
    e := LineEnd(t, s, len); INC(line);
    IF ~inPicture THEN
      IF IsInclude(t, s, e, name) THEN
        Include(name, file, line, h)
      ELSIF IsMarker(t, s, e, "S") THEN
        inPicture := TRUE; startLine := line;
        h.Begin(file, line, t, s, e - s)
      ELSIF copy THEN
        PicIO.WriteChars(t, s, e - s); PicIO.WriteLn
      END
    ELSIF IsMarker(t, s, e, "S") THEN
      (* gpic reports it, drops it and still ends with status 0 *)
      PicIO.ErrorUncounted(file, line, "nested .PS")
    ELSIF ~whole & IsMarker(t, s, e, "EFY") THEN
      inPicture := FALSE;
      h.End(file, line, t, s, e - s)
    ELSE
      h.Line(file, line, t, s, e - s)
    END;
    s := e + 1
  END;
  IF whole THEN
    h.End(file, line, t, 0, 0)
  ELSIF inPicture THEN
    (* as gpic: the line after the last new line *)
    IF t[len - 1] = 0AX THEN INC(line) END;
    h.Abandon(file, line, startLine)
  END
END Run;

(* Finds the pictures in t[0 .. len-1], the text of file, gives them to
   h, and writes the lines outside them to the output. A line ".PS
   <name" outside a picture is replaced by the file name, processed in
   the same way, except that it is never one picture for want of a
   ".PS"; one that cannot be read is a fatal error, as in gpic. *)
PROCEDURE Process*(file: ARRAY OF CHAR; VAR t: ARRAY OF CHAR; len: LONGINT; h: Handler);
BEGIN
  Run(file, t, len, h, TRUE)
END Process;

(* Whether "copy", as gpic does, drops the line t[s .. e-1] of a file
   it copies: ".PS", ".PE" and ".PF", as IsMarker finds them. Its other
   lines that start with "." are left to the lexer, as in a picture. *)
PROCEDURE Dropped*(VAR t: ARRAY OF CHAR; s, e: LONGINT): BOOLEAN;
BEGIN
  RETURN IsMarker(t, s, e, "SEF")
END Dropped;

BEGIN
  compat := FALSE; copy := TRUE
END PicFile.
