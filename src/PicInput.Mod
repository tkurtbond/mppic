MODULE PicInput;
(* PicInput: the text the lexer reads, a stack of sources.

   A source is a rope of text with a name (the file it came from) and
   the number of its current line. The lexer reads the source on top
   of the stack, a character at a time; when that is used up it is
   popped (Pop) and the one under it is read again. A picture is one
   source; the body of an "if" or a "for" loop, or a macro's text, is
   pushed on top of it as another (PushBody). A body has the
   name of the source it was pushed on and, as in gpic, its line: the
   lines in a body are not counted, and a message about it is given
   the line the source under it has reached. When a body is used up
   and popped, its Body's Ended is called: a "for" loop's goes round
   again there.

   A source ends at its first NUL, if it has one: groff 1.25's pic
   stops reading a picture there, with no message (docs/dialect-notes.md).

   A Reader is a PicFile.Handler that collects each picture's lines
   into one text, a new line after each, and pushes it as a source
   when the picture ends. Lines that PicFile drops (a nested ".PS")
   are given as empty lines, so that the line numbers stay right. A
   picture cut short
   by the end of its file is pushed too, as far as it goes, and the end
   of file is reported when the lexer first reads past it (Peek or
   AtEnd), or after the picture if it never does: gpic parses as it
   reads, so its messages come in that order. *)

IMPORT Ropes, PicFile;

CONST
  EOT* = 0X;  (* what Peek gives past the end of a source *)

TYPE
  Name* = POINTER TO ARRAY OF CHAR;

  (* What a body was pushed for; an extension says what is done when
     it is used up (Ended). *)
  Body* = POINTER TO BodyDesc;
  BodyDesc* = RECORD END;

  Source = POINTER TO SourceDesc;
  SourceDesc = RECORD
    it: Ropes.Iterator;
    len: LONGINT;     (* its characters are it's rope's [0 .. len-1] *)
    name: Name;
    line: LONGINT;    (* the line its next character is in *)
    lineStart: BOOLEAN;  (* whether the next character starts a line *)
    copied: BOOLEAN;  (* a file's, read by "copy": see LastLine *)
    body: Body;       (* a body's, or NIL *)
    base: Source;     (* a body's: the source whose line it has; or NIL *)
    next: Source      (* the source under it *)
  END;

  (* A PicFile.Handler that collects a picture and pushes it. *)
  Reader* = POINTER TO ReaderDesc;
  ReaderDesc* = RECORD (PicFile.HandlerDesc)
    text: Ropes.Rope;
    name: Name;
    first, next: LONGINT  (* the picture's first line, and the next *)
  END;

VAR
  top: Source;
  depth: INTEGER;
  noName: Name;
  (* the end of file in a picture, to be reported: *)
  endPending: BOOLEAN;
  endName: Name;
  endLine, endStart: LONGINT;

(* Reports the end of file in the picture, if it is still to be. *)
PROCEDURE ReportEnd;
BEGIN
  IF endPending THEN
    endPending := FALSE; PicFile.ReportEnd(endName^, endLine, endStart)
  END
END ReportEnd;

(* A copy of s, as a Name. *)
PROCEDURE NewName*(s: ARRAY OF CHAR): Name;
  VAR n: Name; i: LONGINT;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO INC(i) END;
  NEW(n, i + 1); COPY(s, n^);
  RETURN n
END NewName;

(* Called when the source b was pushed with is used up and popped
   (Pop), after it is: here, nothing is done. *)
PROCEDURE (b: Body) Ended*;
END Ended;

PROCEDURE New(text: Ropes.Rope; name: Name; line: LONGINT): Source;
  VAR s: Source;
BEGIN
  NEW(s); s.it := Ropes.NewIterator(text, 0);
  s.len := Ropes.IndexChar(text, 0X, 0);
  IF s.len < 0 THEN s.len := Ropes.Length(text) END;
  s.name := name; s.line := line; s.lineStart := TRUE; s.copied := FALSE;
  s.body := NIL; s.base := NIL;
  s.next := top; top := s; INC(depth);
  RETURN s
END New;

(* Pushes text as a new source, named name, its first line line. *)
PROCEDURE Push*(text: Ropes.Rope; name: Name; line: LONGINT);
  VAR s: Source;
BEGIN
  s := New(text, name, line)
END Push;

(* Pushes text, the text of the file name read by "copy", as a new
   source, its first line 1; see LastLine. *)
PROCEDURE PushCopied*(text: Ropes.Rope; name: Name);
  VAR s: Source;
BEGIN
  s := New(text, name, 1); s.copied := TRUE
END PushCopied;

(* Pushes text, a body, as a new source on the one on top, which there
   must be, with its name and its line; b's Ended is called when it is
   popped, if b is not NIL. *)
PROCEDURE PushBody*(text: Ropes.Rope; b: Body);
  VAR s, base: Source;
BEGIN
  base := top; IF base.base # NIL THEN base := base.base END;
  s := New(text, base.name, 0); s.body := b; s.base := base
END PushBody;

(* Pops the source on top; if it is a body, its Body's Ended is called
   then. *)
PROCEDURE Pop*;
  VAR s: Source;
BEGIN
  IF top # NIL THEN
    s := top; top := s.next; DEC(depth);
    IF s.body # NIL THEN s.body.Ended END
  END
END Pop;

(* Pops the sources on top, but not the last, that are used up and were
   not pushed with a Body: before a macro's text is pushed, so that a
   macro that ends by using itself does not pile up sources. *)
PROCEDURE DropSpent*;
BEGIN
  WHILE (depth > 1) & (top.body = NIL) & (top.it.Pos() >= top.len) DO Pop END
END DropSpent;

(* Drops every source. *)
PROCEDURE Clear*;
BEGIN
  top := NIL; depth := 0; endPending := FALSE
END Clear;

(* How many sources there are. *)
PROCEDURE Depth*(): INTEGER;
BEGIN
  RETURN depth
END Depth;

(* Whether the source on top is used up, or there is none. *)
PROCEDURE AtEnd*(): BOOLEAN;
BEGIN
  IF (top = NIL) OR (top.it.Pos() >= top.len) THEN
    IF (top = NIL) OR (top.next = NIL) THEN ReportEnd END;
    RETURN TRUE
  END;
  RETURN FALSE
END AtEnd;

(* The character k after the next in the source on top (k >= 0), or
   EOT if that is past its end. *)
PROCEDURE Peek*(k: LONGINT): CHAR;
  VAR i: LONGINT;
BEGIN
  IF top = NIL THEN ReportEnd; RETURN EOT END;
  i := top.it.Pos() + k;
  IF i >= top.len THEN
    IF top.next = NIL THEN ReportEnd END;
    RETURN EOT
  END;
  RETURN top.it.Peek(i)
END Peek;

(* Moves past the next character of the source on top, counting a new
   line. *)
PROCEDURE Advance*;
  VAR ch: CHAR;
BEGIN
  IF ~AtEnd() THEN
    ch := top.it.Get(); top.it.Incr;
    top.lineStart := ch = 0AX;
    IF ch = 0AX THEN INC(top.line) END
  END
END Advance;

(* Moves past a "\" and the new line after it, a continuation: the
   line is counted, but the next character does not start a line. *)
PROCEDURE Continue*;
BEGIN
  Advance; Advance;
  IF top # NIL THEN top.lineStart := FALSE END
END Continue;

(* Whether the next character of the source on top starts a line: it
   is the first, or follows a new line. *)
PROCEDURE AtLineStart*(): BOOLEAN;
BEGIN
  RETURN (top # NIL) & top.lineStart
END AtLineStart;

(* Whether the next character of the source on top follows a new line,
   even one after a "\", or starts it, if it is not a body: where gpic
   takes a "." to start a line for troff. *)
PROCEDURE AfterNewline*(): BOOLEAN;
  VAR pos: LONGINT;
BEGIN
  IF top = NIL THEN RETURN FALSE END;
  pos := top.it.Pos();
  IF pos = 0 THEN RETURN top.body = NIL END;
  RETURN top.it.Peek(pos - 1) = 0AX
END AfterNewline;

(* The line the next character of the source on top is in; in a
   body, the line the source it was pushed on has reached. *)
PROCEDURE Line*(): LONGINT;
BEGIN
  IF top = NIL THEN RETURN 0
  ELSIF top.base # NIL THEN RETURN top.base.line
  END;
  RETURN top.line
END Line;

(* Whether the line messages are given is LastLine's: the source on
   top is a file read by "copy", or a body pushed on one. *)
PROCEDURE Copied*(): BOOLEAN;
BEGIN
  RETURN (top # NIL) & (top.copied OR (top.base # NIL) & top.base.copied)
END Copied;

(* In a file read by "copy", or a body pushed on one, the line of the
   last character read: gpic counts a new line there only once it reads
   the character after it, where it counts it at once in a picture. If
   none of it is read yet, -1: gpic then gives no line. *)
PROCEDURE LastLine*(): LONGINT;
  VAR s: Source;
BEGIN
  s := top; IF s.base # NIL THEN s := s.base END;
  IF s.it.Pos() = 0 THEN RETURN -1
  ELSIF s.lineStart THEN RETURN s.line - 1
  END;
  RETURN s.line
END LastLine;

(* Whether the lines of the source on top are counted: it is not a
   body. *)
PROCEDURE Counted*(): BOOLEAN;
BEGIN
  RETURN (top = NIL) OR (top.base = NIL)
END Counted;

(* The name of the source on top. *)
PROCEDURE File*(): Name;
BEGIN
  IF top = NIL THEN RETURN noName END;
  RETURN top.name
END File;

(* The position of the next character in the source on top. *)
PROCEDURE Pos*(): LONGINT;
BEGIN
  IF top = NIL THEN RETURN 0 END;
  RETURN top.it.Pos()
END Pos;

(* The text of the source on top, [start .. start+len-1]. *)
PROCEDURE Text*(start, len: LONGINT): Ropes.Rope;
BEGIN
  RETURN Ropes.Substring(top.it.Source(), start, len)
END Text;

(* Reads the rest of the current line of the source on top, without
   its new line, into line, and moves past it and its new line: a data
   line of "copy thru". FALSE, and nothing is read, if the source is
   used up. *)
PROCEDURE ReadLine*(VAR line: Ropes.Rope): BOOLEAN;
  VAR start: LONGINT;
BEGIN
  IF AtEnd() THEN RETURN FALSE END;
  start := top.it.Pos();
  WHILE ~AtEnd() & (Peek(0) # 0AX) DO Advance END;
  line := Text(start, top.it.Pos() - start);
  IF ~AtEnd() THEN Advance END;
  RETURN TRUE
END ReadLine;

(* The Reader *)

(* Adds empty lines to r's text until its next line is line. *)
PROCEDURE (r: Reader) Fill(line: LONGINT);
BEGIN
  WHILE r.next < line DO r.text := Ropes.AppendChar(r.text, 0AX); INC(r.next) END
END Fill;

(* Adds line line, t[start .. start+len-1], to r's text. *)
PROCEDURE (r: Reader) Add(line: LONGINT; VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  r.Fill(line);
  IF len > 0 THEN r.text := Ropes.Cat(r.text, Ropes.FromSubchars(t, start, len)) END;
  r.text := Ropes.AppendChar(r.text, 0AX); INC(r.next)
END Add;

PROCEDURE (r: Reader) Begin*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  r.text := Ropes.FromString(""); r.name := NewName(file);
  IF len > 0 THEN r.first := line + 1 ELSE r.first := line END;
  r.next := r.first
END Begin;

PROCEDURE (r: Reader) Line*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  r.Add(line, t, start, len)
END Line;

(* What is done with a picture once it is the only source. *)
PROCEDURE (r: Reader) Picture*;
BEGIN
END Picture;

(* Pushes the picture, alone, and calls Picture. *)
PROCEDURE (r: Reader) End*(file: ARRAY OF CHAR; line: LONGINT;
  VAR t: ARRAY OF CHAR; start, len: LONGINT);
BEGIN
  IF len > 0 THEN r.Fill(line) END;
  Clear; Push(r.text, r.name, r.first);
  r.Picture;
  Clear; r.text := NIL
END End;

(* Pushes the picture as far as it goes, its last line without a new
   line if the file has none, and calls Picture; the end of file is
   reported as the module's comment says. *)
PROCEDURE (r: Reader) Abandon*(file: ARRAY OF CHAR; line, start: LONGINT);
  VAR n: LONGINT;
BEGIN
  IF line >= r.next THEN r.Fill(line)
  ELSE
    n := Ropes.Length(r.text);
    IF (n > 0) & (Ropes.Fetch(r.text, n - 1) = 0AX) THEN
      r.text := Ropes.Substring(r.text, 0, n - 1)
    END
  END;
  Clear; Push(r.text, r.name, r.first);
  endPending := TRUE; endName := NewName(file); endLine := line; endStart := start;
  r.Picture;
  ReportEnd; Clear; r.text := NIL
END Abandon;

BEGIN
  top := NIL; depth := 0; noName := NewName(""); endPending := FALSE
END PicInput.
