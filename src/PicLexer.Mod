MODULE PicLexer;
(* PicLexer: the lexical items of pic (pic.pdf, section 21.1), read
   from PicInput, as groff 1.25's pic reads them. The rules, found by
   running groff as a black box where pic.pdf is silent, are in
   docs/dialect-notes.md ("The lexer"); in short:

   - Blanks are spaces and tabs; "\" and a new line is a blank too, and
     "#" starts a comment that runs to the new line, which is still a
     token. Other control characters are tokens of their own (Char).
   - A line whose first character is "\" is a TeX line.
   - A number is digits, ".", digits and an exponent ("e", a sign and
     digits), or begins with "." and a digit; an "i" or "I" right after
     it is dropped (inches). Digits followed at once by "th", "st",
     "nd" or "rd" are an ordinal; "'th" is a token.
   - A name is a letter followed by letters, digits and "_": a keyword,
     or else a variable (lower case) or a label (upper case).
     "north", "south", "east", "west", "top", "bottom", "start", "end"
     and "center" are keywords only before the word "of", and "upper"
     and "lower" only before "left" or "right". When such a word ends
     its line, messages are reported at the next line until the new
     line is read, as gpic, which has read it to decide, reports them
     (MessageLine).
   - After ".", the longest of the corner and size words that follows
     (".ne", ".wid", ...), ".v" and as much of "ertex" as follows, or
     ".mid" and as much of "point"; else "." alone.
   - A string is in double quotes; \" in it is a quote, and every other
     backslash is kept. A new line ends it, with an error.

   Bodies (the text after "then", "else", "do", "sh", "thru" and a
   macro's name) are read by ReadBody, which the parser calls instead
   of Next. A macro's arguments are read as text by ReadArgs, and put
   in its body by Substitute. *)

IMPORT Strings, Ropes, PicIO, PicInput, RopeTables, PicMath;

CONST
  (* token kinds *)
  EOF* = 0;        (* the end of the picture *)
  Newline* = 1;
  Number* = 2;     (* value *)
  Ordinal* = 3;    (* "1st", "2nd", ...: value *)
  String* = 4;     (* text, with \" made " *)
  Variable* = 5;   (* text *)
  Label* = 6;      (* text *)
  TroffLine* = 7;  (* a line starting with ".": text, without its new line *)
  Body* = 8;       (* text, inside its delimiters *)
  Char* = 9;       (* any other character *)
  Bad* = 10;       (* a body with no closing delimiter, or none at all *)
  Corner* = 11;    (* ".n", ".ne", ...: sub *)
  DotX* = 12; DotY* = 13; DotHt* = 14; DotWid* = 15; DotRad* = 16;
  DotVertex* = 17; DotMid* = 18;
  Dot* = 19;       (* "." alone *)
  Plus* = 20; Minus* = 21; Star* = 22; Slash* = 23; Percent* = 24;
  Caret* = 25; Lt* = 26; Gt* = 27; Le* = 28; Ge* = 29; EqEq* = 30;
  NotEq* = 31; AndAnd* = 32; OrOr* = 33; Not* = 34; Assign* = 35;
  ColonAssign* = 36; RightArrow* = 37; LeftArrow* = 38;
  DoubleArrow* = 39; Comma* = 40; Semicolon* = 41; Colon* = 42;
  LParen* = 43; RParen* = 44; LBracket* = 45; RBracket* = 46;
  LBrace* = 47; RBrace* = 48;
  Backquote* = 49; (* "`", as in "`i'th" *)
  Th* = 50;        (* "'th" *)

  (* keywords; those with more than one spelling are noted *)
  Box* = 51; Circle* = 52; Ellipse* = 53; Polygon* = 54; Arc* = 55;
  Line* = 56; Arrow* = 57; Spline* = 58; Move* = 59; Plot* = 60;
  Height* = 61;    (* ht, height *)
  Width* = 62;     (* wid, width *)
  Radius* = 63;    (* rad, radius *)
  Diameter* = 64;  (* diam, diameter *)
  Up* = 65; Down* = 66; Left* = 67; Right* = 68; From* = 69; To* = 70;
  At* = 71; With* = 72; By* = 73; Then* = 74;
  Dotted* = 75; Dashed* = 76;
  Thickness* = 77; (* thick, thickness *)
  Chop* = 78;
  Invis* = 79;     (* invis, invisible *)
  Solid* = 80;
  Fill* = 81;      (* fill, filled *)
  XSlanted* = 82; YSlanted* = 83;
  Color* = 84;     (* colour, color, coloured, colored *)
  Outline* = 85;   (* outline, outlined *)
  Shaded* = 86;
  Same* = 87; Cw* = 88; Ccw* = 89; Ljust* = 90; Rjust* = 91; Above* = 92;
  Below* = 93; Aligned* = 94;
  Of* = 95; The* = 96; Way* = 97; Between* = 98; And* = 99; Last* = 100;
  Sprintf* = 101; Print* = 102; Command* = 103; Sh* = 104; Copy* = 105;
  Thru* = 106; Until* = 107; For* = 108; Do* = 109; If* = 110;
  Else* = 111; Reset* = 112; Define* = 113; Undef* = 114; Figname* = 115;
  Sin* = 116; Cos* = 117; Atan2* = 118; Log* = 119; Exp* = 120;
  Sqrt* = 121; Max* = 122; Min* = 123; Int* = 124; Rand* = 125;
  Srand* = 126;
  Here* = 127;
  (* keywords only before "of" *)
  North* = 128; South* = 129; East* = 130; West* = 131; Top* = 132;
  Bottom* = 133; Start* = 134; End* = 135; Center* = 136;
  (* keywords only before "left" or "right" *)
  Upper* = 137; Lower* = 138;
  Kinds = 139;

  MaxArgs* = 32;  (* the most arguments a macro is given *)
  MaxExponent = 100000;  (* an exponent is held below this; 10^it is infinite *)

  (* a Corner's sub *)
  N* = 0; NE* = 1; E* = 2; SE* = 3; S* = 4; SW* = 5; W* = 6; NW* = 7;
  C* = 8; StartCorner* = 9; EndCorner* = 10;

TYPE
  (* a macro's arguments, [1 .. MaxArgs] (ReadArgs) *)
  Args* = ARRAY MaxArgs + 1 OF Ropes.Rope;

  Token* = RECORD
    kind*, sub*: INTEGER;
    value*: LONGREAL;      (* a Number's or an Ordinal's *)
    text*: Ropes.Rope;     (* as the kinds above say; else src *)
    src*: Ropes.Rope;      (* the token as written *)
    first*, line*: LONGINT (* the lines it starts and ends in *)
  END;

  Keyword = POINTER TO KeywordDesc;
  KeywordDesc = RECORD (RopeTables.EntryDesc)
    kind: INTEGER
  END;

  DotWord = RECORD
    word: ARRAY 8 OF CHAR;
    kind, sub: INTEGER
  END;

VAR
  keywords: RopeTables.Table;
  names: ARRAY Kinds OF ARRAY 20 OF CHAR;
  dotWords: ARRAY 32 OF DotWord;
  nDotWords: INTEGER;
  last: Ropes.Rope;  (* the last token's src *)
  ahead: BOOLEAN;    (* the new line after the token has been counted *)
  empty: Ropes.Rope;

(* Characters *)

PROCEDURE IsDigit(ch: CHAR): BOOLEAN;
BEGIN
  RETURN (ch >= "0") & (ch <= "9")
END IsDigit;

PROCEDURE IsLower(ch: CHAR): BOOLEAN;
BEGIN
  RETURN (ch >= "a") & (ch <= "z")
END IsLower;

PROCEDURE IsLetter(ch: CHAR): BOOLEAN;
BEGIN
  RETURN IsLower(ch) OR (ch >= "A") & (ch <= "Z")
END IsLetter;

PROCEDURE IsNameChar(ch: CHAR): BOOLEAN;
BEGIN
  RETURN IsLetter(ch) OR IsDigit(ch) OR (ch = "_")
END IsNameChar;

PROCEDURE Skip(n: LONGINT);
BEGIN
  WHILE n > 0 DO PicInput.Advance; DEC(n) END
END Skip;

(* Whether the input from offset k on is the characters of w. *)
PROCEDURE Is(k: LONGINT; w: ARRAY OF CHAR): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE w[i] # 0X DO
    IF PicInput.Peek(k + i) # w[i] THEN RETURN FALSE END;
    INC(i)
  END;
  RETURN TRUE
END Is;

(* Whether, after blanks, the input from offset k on is the whole word
   w. *)
PROCEDURE Followed(k: LONGINT; w: ARRAY OF CHAR): BOOLEAN;
  VAR ch: CHAR;
BEGIN
  LOOP
    ch := PicInput.Peek(k);
    IF (ch = " ") OR (ch = 09X) THEN INC(k)
    ELSIF (ch = "\") & (PicInput.Peek(k + 1) = 0AX) THEN INC(k, 2)
    ELSE EXIT
    END
  END;
  RETURN Is(k, w) & ~IsNameChar(PicInput.Peek(k + Strings.Length(w)))
END Followed;

(* Whether only blanks and a comment lie between offset k and a new line. *)
PROCEDURE LineEnds(k: LONGINT): BOOLEAN;
  VAR ch: CHAR;
BEGIN
  LOOP
    ch := PicInput.Peek(k);
    IF (ch = " ") OR (ch = 09X) THEN INC(k)
    ELSIF (ch = "\") & (PicInput.Peek(k + 1) = 0AX) THEN INC(k, 2)
    ELSIF ch = "#" THEN
      WHILE (PicInput.Peek(k) # 0AX) & (PicInput.Peek(k) # 0X) DO INC(k) END
    ELSE EXIT
    END
  END;
  RETURN ch = 0AX
END LineEnds;

(* The line messages are reported at. As in gpic, a word that is a
   keyword only before another ("north" before "of", "upper" before
   "left" or "right") and ends its line has counted that line's new
   line already, until the new line is read; but not in a body, whose
   lines are not counted (PicInput.Counted). In a file read by "copy",
   it is the line of the last character read (PicInput.LastLine). *)
PROCEDURE MessageLine*(): LONGINT;
BEGIN
  IF PicInput.Copied() THEN RETURN PicInput.LastLine()
  ELSIF ahead & PicInput.Counted() THEN RETURN PicInput.Line() + 1
  ELSE RETURN PicInput.Line()
  END
END MessageLine;

(* How many characters, from offset k, are a prefix of w. *)
PROCEDURE Prefix(k: LONGINT; w: ARRAY OF CHAR): INTEGER;
  VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (w[i] # 0X) & (PicInput.Peek(k + i) = w[i]) DO INC(i) END;
  RETURN i
END Prefix;

(* Reports the error msg at the current line, counted if counted. *)
PROCEDURE Error(msg: ARRAY OF CHAR; counted: BOOLEAN);
  VAR file: PicInput.Name;
BEGIN
  file := PicInput.File();
  IF counted THEN PicIO.Error(file^, MessageLine(), msg)
  ELSE PicIO.ErrorUncounted(file^, MessageLine(), msg)
  END
END Error;

(* Tokens *)

(* The line a token just read is in, as gpic gives it in messages:
   in a file read by "copy", the line of its last character. *)
PROCEDURE TokenLine(): LONGINT;
BEGIN
  IF PicInput.Copied() THEN RETURN PicInput.LastLine() END;
  RETURN PicInput.Line()
END TokenLine;

PROCEDURE Finish(VAR t: Token; kind: INTEGER; start: LONGINT);
BEGIN
  t.kind := kind;
  t.src := PicInput.Text(start, PicInput.Pos() - start);
  t.line := TokenLine()
END Finish;

PROCEDURE ScanNumber(VAR t: Token; start: LONGINT);
  VAR i, e: LONGINT; ch: CHAR; digitsOnly, negative: BOOLEAN; f: LONGREAL;

  PROCEDURE Digit(): INTEGER;
  BEGIN
    RETURN ORD(PicInput.Peek(i)) - ORD("0")
  END Digit;

BEGIN
  (* the value as gpic reads it, digit by digit, not correctly rounded:
     0.3 is 3 * 0.1, 0.30000000000000004 *)
  i := 0; t.value := 0;
  WHILE IsDigit(PicInput.Peek(i)) DO t.value := t.value * 10 + Digit(); INC(i) END;
  digitsOnly := TRUE;
  IF PicInput.Peek(i) = "." THEN
    digitsOnly := FALSE; INC(i); f := 1.0D0 / 10.0D0;
    WHILE IsDigit(PicInput.Peek(i)) DO t.value := t.value + Digit() * f; f := f / 10; INC(i) END
  END;
  ch := PicInput.Peek(i);
  IF (ch = "e") OR (ch = "E") THEN
    ch := PicInput.Peek(i + 1);
    IF IsDigit(ch) OR ((ch = "+") OR (ch = "-")) & IsDigit(PicInput.Peek(i + 2)) THEN
      digitsOnly := FALSE; negative := ch = "-";
      INC(i); IF ~IsDigit(ch) THEN INC(i) END;
      e := 0;
      WHILE IsDigit(PicInput.Peek(i)) DO
        IF e < MaxExponent THEN e := e * 10 + Digit() END;
        INC(i)
      END;
      IF negative THEN e := -e END;
      t.value := t.value * PicMath.Pow(10, e)
    END
  END;
  Skip(i);
  IF digitsOnly & (Is(0, "th") OR Is(0, "st") OR Is(0, "nd") OR Is(0, "rd")) THEN
    Skip(2); Finish(t, Ordinal, start)
  ELSE
    ch := PicInput.Peek(0);
    IF (ch = "i") OR (ch = "I") THEN PicInput.Advance END;
    Finish(t, Number, start)
  END
END ScanNumber;

PROCEDURE ScanName(VAR t: Token; start: LONGINT);
  VAR i: LONGINT; e: RopeTables.Entry; first: CHAR;
BEGIN
  first := PicInput.Peek(0);
  i := 1;
  WHILE IsNameChar(PicInput.Peek(i)) DO INC(i) END;
  Skip(i);
  Finish(t, Variable, start);
  e := RopeTables.Find(keywords, t.src);
  IF e # NIL THEN
    t.kind := e(Keyword).kind;
    IF (t.kind >= North) & (t.kind <= Center) & ~Followed(0, "of")
      OR (t.kind >= Upper) & ~Followed(0, "left") & ~Followed(0, "right") THEN
      t.kind := Variable;
      IF LineEnds(0) & ~PicInput.Copied() THEN ahead := TRUE; t.line := t.line + 1 END
    END
  ELSIF ~IsLower(first) THEN
    t.kind := Label
  END
END ScanName;

PROCEDURE ScanString(VAR t: Token; start: LONGINT);
  VAR ch: CHAR; s: Ropes.Rope;
BEGIN
  PicInput.Advance; s := empty;
  LOOP
    IF PicInput.AtEnd() THEN EXIT END;
    ch := PicInput.Peek(0);
    IF ch = '"' THEN PicInput.Advance; EXIT
    ELSIF ch = 0AX THEN
      PicInput.Advance;
      Error("newline in string", FALSE);
      EXIT
    ELSIF (ch = "\") & (PicInput.Peek(1) = '"') THEN
      s := Ropes.AppendChar(s, '"'); Skip(2)
    ELSE
      s := Ropes.AppendChar(s, ch); PicInput.Advance
    END
  END;
  Finish(t, String, start); t.text := s
END ScanString;

(* After ".": a corner or size word, ".v..." or ".mid...", or "."
   alone. *)
PROCEDURE ScanDot(VAR t: Token; start: LONGINT);
  VAR i, best, n: INTEGER; ch: CHAR;
BEGIN
  ch := PicInput.Peek(1);
  IF ch = "v" THEN
    n := Prefix(2, "ertex"); Skip(2 + n); Finish(t, DotVertex, start);
    IF n <= 2 THEN t.src := Ropes.FromString(".v")
    ELSIF n <= 4 THEN t.src := Ropes.FromString(".ver")
    END
  ELSIF ch = "m" THEN
    IF Is(2, "id") THEN
      n := Prefix(4, "point"); Skip(4 + n); Finish(t, DotMid, start);
      IF n < 5 THEN t.src := Ropes.FromString(".mid") END
    ELSE
      (* as groff: ".m" and ".mi" are "." *)
      IF PicInput.Peek(2) = "i" THEN Skip(3) ELSE Skip(2) END;
      Finish(t, Dot, start); t.src := Ropes.FromString(".")
    END
  ELSE
    best := -1;
    FOR i := 0 TO nDotWords - 1 DO
      IF Is(1, dotWords[i].word)
        & ((best < 0) OR (Strings.Length(dotWords[i].word) > Strings.Length(dotWords[best].word))) THEN
        best := i
      END
    END;
    IF best < 0 THEN
      PicInput.Advance; Finish(t, Dot, start)
    ELSE
      Skip(1 + Strings.Length(dotWords[best].word));
      Finish(t, dotWords[best].kind, start); t.sub := dotWords[best].sub
    END
  END
END ScanDot;

(* An operator or another character. *)
PROCEDURE ScanOther(VAR t: Token; start: LONGINT);
  VAR ch, next: CHAR; kind, n: INTEGER;
BEGIN
  ch := PicInput.Peek(0); next := PicInput.Peek(1); n := 1;
  CASE ch OF
    "+": kind := Plus
  | "-": IF next = ">" THEN kind := RightArrow; n := 2 ELSE kind := Minus END
  | "*": kind := Star
  | "/": kind := Slash
  | "%": kind := Percent
  | "^": kind := Caret
  | "<":
      IF Is(1, "->") THEN kind := DoubleArrow; n := 3
      ELSIF next = "-" THEN kind := LeftArrow; n := 2
      ELSIF next = "=" THEN kind := Le; n := 2
      ELSE kind := Lt
      END
  | ">": IF next = "=" THEN kind := Ge; n := 2 ELSE kind := Gt END
  | "=": IF next = "=" THEN kind := EqEq; n := 2 ELSE kind := Assign END
  | "!": IF next = "=" THEN kind := NotEq; n := 2 ELSE kind := Not END
  | "&": IF next = "&" THEN kind := AndAnd; n := 2 ELSE kind := Char END
  | "|": IF next = "|" THEN kind := OrOr; n := 2 ELSE kind := Char END
  | ":": IF next = "=" THEN kind := ColonAssign; n := 2 ELSE kind := Colon END
  | ",": kind := Comma
  | ";": kind := Semicolon
  | "(": kind := LParen
  | ")": kind := RParen
  | "[": kind := LBracket
  | "]": kind := RBracket
  | "{": kind := LBrace
  | "}": kind := RBrace
  | "`": kind := Backquote
  | "'": IF Is(1, "th") THEN kind := Th; n := 3 ELSE kind := Char END
  ELSE kind := Char
  END;
  Skip(n); Finish(t, kind, start)
END ScanOther;

(* Reads the next token into t. *)
PROCEDURE Next*(VAR t: Token);
  VAR ch: CHAR; start: LONGINT;
BEGIN
  t.sub := 0; t.value := 0; t.text := NIL; ahead := FALSE;
  LOOP
    IF PicInput.AtEnd() THEN
      IF PicInput.Depth() > 1 THEN
        PicInput.Pop
      ELSE
        t.kind := EOF; t.src := empty; t.text := empty;
        t.first := PicInput.Line(); t.line := t.first;
        last := t.src;
        RETURN
      END
    ELSE
      ch := PicInput.Peek(0);
      IF (ch = " ") OR (ch = 09X) THEN PicInput.Advance
      ELSIF (ch = "\") & (PicInput.Peek(1) = 0AX) THEN PicInput.Continue
      ELSIF ch = "#" THEN
        WHILE ~PicInput.AtEnd() & (PicInput.Peek(0) # 0AX) DO PicInput.Advance END
      ELSE EXIT
      END
    END
  END;
  start := PicInput.Pos(); t.first := PicInput.Line();
  IF ch = 0AX THEN
    PicInput.Advance; Finish(t, Newline, start)
  ELSIF (ch = ".") & PicInput.AfterNewline() THEN
    WHILE ~PicInput.AtEnd() & (PicInput.Peek(0) # 0AX) DO PicInput.Advance END;
    Finish(t, TroffLine, start)
  ELSIF IsDigit(ch) OR (ch = ".") & IsDigit(PicInput.Peek(1)) THEN
    ScanNumber(t, start)
  ELSIF IsLetter(ch) THEN
    ScanName(t, start)
  ELSIF ch = '"' THEN
    ScanString(t, start)
  ELSIF ch = "." THEN
    ScanDot(t, start)
  ELSE
    ScanOther(t, start)
  END;
  (* a string's text is its own, even empty (an empty rope is NIL) *)
  IF (t.text = NIL) & (t.kind # String) THEN t.text := t.src END;
  last := t.src
END Next;

(* Reads a body into t, in place of the next token: after blanks and
   new lines, a delimiter, then text up to the same delimiter again, or
   to the "}" that matches a "{". Strings in it are skipped whole,
   unless the delimiter is a double quote. With no delimiter, or no
   closing one, the error is reported and t is Bad. *)
PROCEDURE ReadBody*(VAR t: Token);
  VAR ch, delim: CHAR; start, inner: LONGINT; depth: LONGINT;
BEGIN
  t.sub := 0; t.value := 0;
  WHILE ~PicInput.AtEnd()
    & ((PicInput.Peek(0) = " ") OR (PicInput.Peek(0) = 09X) OR (PicInput.Peek(0) = 0AX)) DO
    PicInput.Advance
  END;
  t.first := PicInput.Line();
  IF PicInput.AtEnd() THEN
    Error("missing delimiter", TRUE);
    t.kind := Bad; t.src := last; t.text := empty; t.line := TokenLine();
    RETURN
  END;
  start := PicInput.Pos(); delim := PicInput.Peek(0); PicInput.Advance;
  inner := PicInput.Pos(); depth := 0;
  LOOP
    IF PicInput.AtEnd() THEN
      Error("missing closing delimiter", TRUE);
      Finish(t, Bad, start); t.text := empty;
      EXIT
    END;
    ch := PicInput.Peek(0);
    IF (ch = delim) & (delim # "{") OR (delim = "{") & (ch = "}") & (depth = 0) THEN
      t.text := PicInput.Text(inner, PicInput.Pos() - inner);
      PicInput.Advance; Finish(t, Body, start);
      EXIT
    ELSIF ch = '"' THEN  (* a string, when " is not the delimiter *)
      PicInput.Advance;
      WHILE ~PicInput.AtEnd() & (PicInput.Peek(0) # '"') DO
        IF (PicInput.Peek(0) = "\") & (PicInput.Peek(1) = '"') THEN PicInput.Advance END;
        PicInput.Advance
      END;
      PicInput.Advance
    ELSIF (delim = "{") & (ch = "{") THEN
      INC(depth); PicInput.Advance
    ELSIF (delim = "{") & (ch = "}") THEN
      DEC(depth); PicInput.Advance
    ELSE
      PicInput.Advance
    END
  END;
  last := t.src
END ReadBody;

(* Reads what follows "thru" into t: a name in macros, as a token, or
   else a body (ReadBody). *)
PROCEDURE ReadThru*(VAR t: Token; macros: RopeTables.Table);
  VAR k, n: LONGINT; name: Ropes.Rope;
BEGIN
  k := 0;
  WHILE (PicInput.Peek(k) = " ") OR (PicInput.Peek(k) = 09X) DO INC(k) END;
  IF IsLetter(PicInput.Peek(k)) THEN
    n := k; WHILE IsNameChar(PicInput.Peek(n)) DO INC(n) END;
    name := PicInput.Text(PicInput.Pos() + k, n - k);
    IF RopeTables.Find(macros, name) # NIL THEN Next(t); RETURN END
  END;
  ReadBody(t)
END ReadThru;

(* Macros' arguments *)

(* Whether a macro's name just read has arguments: a "(" follows it at
   once, in the same source. *)
PROCEDURE ArgsFollow*(): BOOLEAN;
BEGIN
  RETURN ~PicInput.AtEnd() & (PicInput.Peek(0) = "(")
END ArgsFollow;

(* Reads a macro's arguments, after its name (ArgsFollow), into
   args[1 .. n]: the text, as written, between the "(" and the ")"
   that matches it, split at each "," outside parentheses and strings.
   They may run past the end of the source on top into the one under
   it, which is popped, as gpic reads them. The arguments after the
   32nd are dropped, with a warning; at the end of the picture, the
   error is reported and the argument not finished is dropped. *)
PROCEDURE ReadArgs*(VAR args: Args; VAR n: INTEGER);
  VAR ch: CHAR; depth: LONGINT; inString, warned: BOOLEAN; arg: Ropes.Rope;
    file: PicInput.Name;
BEGIN
  PicInput.Advance;
  n := 0; depth := 0; inString := FALSE; warned := FALSE; arg := NIL;
  LOOP
    IF PicInput.AtEnd() THEN
      IF PicInput.Depth() > 1 THEN PicInput.Pop
      ELSE Error("end of input while scanning macro arguments", FALSE); EXIT
      END
    ELSE
      ch := PicInput.Peek(0);
      IF inString THEN
        IF (ch = "\") & (PicInput.Peek(1) = '"') THEN
          arg := Ropes.AppendChar(arg, ch); PicInput.Advance; ch := '"'
        ELSIF ch = '"' THEN inString := FALSE
        END;
        arg := Ropes.AppendChar(arg, ch); PicInput.Advance
      ELSIF (depth = 0) & ((ch = ",") OR (ch = ")")) THEN
        IF n < MaxArgs THEN INC(n); args[n] := arg
        ELSIF ~warned THEN
          warned := TRUE; file := PicInput.File();
          PicIO.Warning(file^, MessageLine(),
            "pic supports at most 32 macro arguments; ignoring excess")
        END;
        arg := NIL; PicInput.Advance;
        IF ch = ")" THEN EXIT END
      ELSE
        IF ch = '"' THEN inString := TRUE
        ELSIF ch = "(" THEN INC(depth)
        ELSIF ch = ")" THEN DEC(depth)
        END;
        arg := Ropes.AppendChar(arg, ch); PicInput.Advance
      END
    END
  END
END ReadArgs;

(* body with each "$" and the digits after it replaced by the argument
   they number, args[1 .. n], or by nothing if there is no such
   argument, or else, if keep, left as they are; a number above 32 is
   reported, and replaced by nothing. *)
PROCEDURE Replace(body: Ropes.Rope; VAR args: Args; n: INTEGER; keep: BOOLEAN): Ropes.Rope;
  VAR r, digits: Ropes.Rope; i, j, len, k: LONGINT;
    file: PicInput.Name;
BEGIN
  r := NIL; len := Ropes.Length(body); i := 0;
  WHILE i < len DO
    j := Ropes.IndexChar(body, "$", i); IF j < 0 THEN j := len END;
    r := Ropes.Cat(r, Ropes.Substring(body, i, j - i)); i := j;
    IF i = len THEN (* done *)
    ELSIF (i + 1 < len) & IsDigit(Ropes.Fetch(body, i + 1)) THEN
      j := i + 1; k := 0;
      WHILE (j < len) & IsDigit(Ropes.Fetch(body, j)) DO
        IF k <= MaxArgs THEN k := k * 10 + ORD(Ropes.Fetch(body, j)) - ORD("0") END;
        INC(j)
      END;
      IF k > MaxArgs THEN
        digits := Ropes.Cat(Ropes.FromString("invalid macro argument number "),
          Ropes.Substring(body, i, j - i));
        file := PicInput.File();
        PicIO.ErrorRopeUncounted(file^, MessageLine(), digits)
      ELSIF keep THEN r := Ropes.Cat(r, Ropes.Substring(body, i, j - i))
      ELSIF (k >= 1) & (k <= n) THEN r := Ropes.Cat(r, args[k])
      END;
      i := j
    ELSE
      r := Ropes.AppendChar(r, "$"); INC(i)
    END
  END;
  RETURN r
END Replace;

(* body, a macro's text, with each "$" and the digits after it replaced
   by the argument they number, args[1 .. n], or by nothing if there is
   no such argument; a number above 32 is reported. *)
PROCEDURE Substitute*(body: Ropes.Rope; VAR args: Args; n: INTEGER): Ropes.Rope;
BEGIN
  RETURN Replace(body, args, n, FALSE)
END Substitute;

(* body, the body of a "copy thru", with each "$" number above 32
   reported and dropped, as gpic does once, before the body is run:
   then Substitute finds none. *)
PROCEDURE Checked*(body: Ropes.Rope): Ropes.Rope;
  VAR args: Args;
BEGIN
  RETURN Replace(body, args, 0, TRUE)
END Checked;

(* How a message shows t: its text as written, up to a new line. *)
PROCEDURE Shown*(VAR t: Token): Ropes.Rope;
  VAR i: LONGINT;
BEGIN
  i := Ropes.IndexChar(t.src, 0AX, 0);
  IF i >= 0 THEN RETURN Ropes.Substring(t.src, 0, i) END;
  RETURN t.src
END Shown;

(* The name of the kind of token kind, as the tests show it: "number",
   "variable", ...; a keyword's first spelling; an operator itself. *)
PROCEDURE KindName*(kind: INTEGER; VAR s: ARRAY OF CHAR);
BEGIN
  IF (kind >= 0) & (kind < Kinds) THEN COPY(names[kind], s) ELSE COPY("?", s) END
END KindName;

(* Setting up *)

PROCEDURE K(word: ARRAY OF CHAR; kind: INTEGER);
  VAR k: Keyword;
BEGIN
  NEW(k); k.kind := kind;
  RopeTables.Put(keywords, Ropes.FromString(word), k);
  IF names[kind] = "" THEN COPY(word, names[kind]) END
END K;

PROCEDURE D(word: ARRAY OF CHAR; kind, sub: INTEGER);
BEGIN
  COPY(word, dotWords[nDotWords].word);
  dotWords[nDotWords].kind := kind; dotWords[nDotWords].sub := sub;
  INC(nDotWords)
END D;

PROCEDURE Init;
  VAR i: INTEGER;
BEGIN
  empty := NIL; last := empty;
  FOR i := 0 TO Kinds - 1 DO names[i] := "" END;
  names[EOF] := "end"; names[Newline] := "newline"; names[Number] := "number";
  names[Ordinal] := "ordinal"; names[String] := "string";
  names[Variable] := "variable"; names[Label] := "label";
  names[TroffLine] := "troff line";
  names[Body] := "body"; names[Char] := "char";
  names[Bad] := "bad"; names[Corner] := "corner"; names[DotX] := ".x";
  names[DotY] := ".y"; names[DotHt] := ".ht"; names[DotWid] := ".wid";
  names[DotRad] := ".rad"; names[DotVertex] := ".vertex";
  names[DotMid] := ".mid"; names[Dot] := ".";
  names[Plus] := "+"; names[Minus] := "-"; names[Star] := "*";
  names[Slash] := "/"; names[Percent] := "%"; names[Caret] := "^";
  names[Lt] := "<"; names[Gt] := ">"; names[Le] := "<="; names[Ge] := ">=";
  names[EqEq] := "=="; names[NotEq] := "!="; names[AndAnd] := "&&";
  names[OrOr] := "||"; names[Not] := "!"; names[Assign] := "=";
  names[ColonAssign] := ":="; names[RightArrow] := "->";
  names[LeftArrow] := "<-"; names[DoubleArrow] := "<->";
  names[Comma] := ","; names[Semicolon] := ";"; names[Colon] := ":";
  names[LParen] := "("; names[RParen] := ")"; names[LBracket] := "[";
  names[RBracket] := "]"; names[LBrace] := "{"; names[RBrace] := "}";
  names[Backquote] := "`"; names[Th] := "'th";

  keywords := RopeTables.New(NIL);
  K("box", Box); K("circle", Circle); K("ellipse", Ellipse);
  K("polygon", Polygon); K("arc", Arc); K("line", Line); K("arrow", Arrow);
  K("spline", Spline); K("move", Move); K("plot", Plot);
  K("ht", Height); K("height", Height); K("wid", Width); K("width", Width);
  K("rad", Radius); K("radius", Radius); K("diam", Diameter);
  K("diameter", Diameter);
  K("up", Up); K("down", Down); K("left", Left); K("right", Right);
  K("from", From); K("to", To); K("at", At); K("with", With); K("by", By);
  K("then", Then);
  K("dotted", Dotted); K("dashed", Dashed); K("thick", Thickness);
  K("thickness", Thickness); K("chop", Chop); K("invis", Invis);
  K("invisible", Invis); K("solid", Solid); K("fill", Fill);
  K("filled", Fill); K("xslanted", XSlanted); K("yslanted", YSlanted);
  K("colour", Color); K("color", Color); K("coloured", Color);
  K("colored", Color); K("outline", Outline); K("outlined", Outline);
  K("shaded", Shaded);
  K("same", Same); K("cw", Cw); K("ccw", Ccw); K("ljust", Ljust);
  K("rjust", Rjust); K("above", Above); K("below", Below);
  K("aligned", Aligned);
  K("of", Of); K("the", The); K("way", Way); K("between", Between);
  K("and", And); K("last", Last);
  K("sprintf", Sprintf); K("print", Print); K("command", Command);
  K("sh", Sh); K("copy", Copy); K("thru", Thru); K("until", Until);
  K("for", For); K("do", Do); K("if", If); K("else", Else);
  K("reset", Reset); K("define", Define); K("undef", Undef);
  K("figname", Figname);
  K("sin", Sin); K("cos", Cos); K("atan2", Atan2); K("log", Log);
  K("exp", Exp); K("sqrt", Sqrt); K("max", Max); K("min", Min);
  K("int", Int); K("rand", Rand); K("srand", Srand);
  K("Here", Here);
  K("north", North); K("south", South); K("east", East); K("west", West);
  K("top", Top); K("bottom", Bottom); K("start", Start); K("end", End);
  K("center", Center); K("upper", Upper); K("lower", Lower);

  nDotWords := 0;
  D("n", Corner, N); D("ne", Corner, NE); D("nw", Corner, NW);
  D("s", Corner, S); D("se", Corner, SE); D("sw", Corner, SW);
  D("e", Corner, E); D("w", Corner, W); D("c", Corner, C);
  D("center", Corner, C); D("t", Corner, N); D("top", Corner, N);
  D("b", Corner, S); D("bot", Corner, S); D("bottom", Corner, S);
  D("l", Corner, W); D("left", Corner, W); D("r", Corner, E);
  D("right", Corner, E); D("start", Corner, StartCorner);
  D("end", Corner, EndCorner);
  D("x", DotX, 0); D("y", DotY, 0); D("ht", DotHt, 0);
  D("height", DotHt, 0); D("wid", DotWid, 0); D("width", DotWid, 0);
  D("rad", DotRad, 0)
END Init;

BEGIN
  ahead := FALSE;
  Init
END PicLexer.
