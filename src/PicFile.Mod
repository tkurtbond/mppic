MODULE PicFile;
(* PicFile: finds the pictures in a file.

   A picture starts with a line ".PS", followed by a space or the end of
   the line, and ends with ".PE", ".PF" or ".PY" so followed; under -C
   (compat) any character may follow. Lines outside pictures are copied
   to the output unchanged, unless copy is FALSE (the geometry dump). A file with no ".PS" line, and something
   other than blanks in it, is one picture (mppic's choice: dialect
   notes). In a picture a line that starts with "\" is TeX, passed on
   as it is; one that starts with "." is dropped with a warning (gpic
   would take it as a troff request). Each picture's lines are given to
   a Handler. *)

IMPORT PicIO;

TYPE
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

(* A line of TeX in a picture, starting with "\". *)
PROCEDURE (h: Handler) TexLine*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
END TexLine;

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

(* Finds the pictures in t[0 .. len-1], the text of file, gives them to
   h, and writes the lines outside them to the output. *)
PROCEDURE Process*(file: ARRAY OF CHAR; VAR t: ARRAY OF CHAR; len: LONGINT; h: Handler);
  VAR s, e, line, startLine: LONGINT; inPicture, whole: BOOLEAN;
BEGIN
  whole := ~HasStart(t, len) & HasText(t, len);
  inPicture := whole;
  IF whole THEN h.Begin(file, 1, t, 0, 0) END;
  startLine := 1;
  s := 0; line := 0;
  WHILE s < len DO
    e := LineEnd(t, s, len); INC(line);
    IF ~inPicture THEN
      IF IsMarker(t, s, e, "S") THEN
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
    ELSIF t[s] = "\" THEN
      h.TexLine(file, line, t, s, e - s)
    ELSIF t[s] = "." THEN
      PicIO.Warning(file, line, "line starting with '.' in a picture ignored")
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
END Process;

BEGIN
  compat := FALSE; copy := TRUE
END PicFile.
