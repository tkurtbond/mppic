MODULE PicParser;
(* PicParser: recognises a picture, by recursive descent over
   PicLexer's tokens, as groff 1.25's pic parses it, and reports the
   first syntax error as gpic does:

     syntax error before 'X'        (X the token as written)
     syntax error before newline
     syntax error at end of picture

   each followed by "giving up on this picture". The grammar it follows,
   with each ambiguity settled by running groff, is docs/grammar.md.

   Expressions are evaluated as they are parsed (PicExpr), variables
   assigned, "reset" done and "print" written, at the points where gpic
   does them: a semantic error, such as "division by zero", is reported
   at the line the lexer has reached then (PicLexer.MessageLine), and
   the picture given up. A
   variable is looked up before the token after it is read; a function
   is applied at its ")", before the token after it; an operator once
   its right operand is followed by the next token.

   Objects are placed as they are parsed (PicObjects), so Here and
   places are known, unless a value that is not known (a place that
   does not exist, after its error) has lost them. A "[ ]" block is
   laid out by itself, then placed (Block), and a "with" that names a
   place in it is found once its attributes are read (ResolveWith).
   Labels are bound as gpic binds them, after the command they label
   (Labelled). Once a value not known is used, no semantic error is
   reported for the rest of the picture (the picture is "inexact").

   Bodies (after "then", "else", "do", "sh", "thru" and a macro's name)
   are read whole and not parsed: groff parses them only when it runs
   them. The chosen body of an "if", and a "for" loop's on each pass,
   is run as gpic runs it: once the token after the command has been
   read, the body, and a new line, is pushed as input (PicInput.
   PushBody) and read as if it followed that token, so that a body
   may close a "[ ]" or "{ }" the command is in, or open one (If,
   For, Loop). A macro's use is expanded wherever a token is read
   (Lex), as gpic expands it: its text, with its arguments put in
   (PicLexer.ReadArgs, PicLexer.Substitute), is pushed as input in its
   place, with no new line after it.

   "copy" is run as gpic runs it. A file's text, less its ".PS", ".PE"
   and the like, is pushed as input (Insert, PicInput.PushCopied).
   "copy thru" reads its data line by line, from the file or from the
   picture's own lines after the command, and pushes the body, with
   the line's fields put in as arguments and a new line after it, as
   input; when that is read the next line is read (Thru), until the
   data ends or a line's first field is the "until" word. "sh" runs its
   command only under -U (unsafe); "command" keeps its arguments for
   the driver to write as a comment (decision 45); "plot" is text,
   sprintf of its format. *)

IMPORT Ropes, PicIO, PicFile, PicInput, PicLexer, PicTables, PicExpr, PicEnv, PicMath,
  PicFormat, PicSprintf, PicObjects;

CONST
  (* What an expression, or a position, turned out to be *)
  KScalar = 0; KPos = 1; KText = 2;  (* KText: TEXT == TEXT *)

  (* The context an expression is in, a SET of: *)
  P = 0;  (* a position may be here: "<" after an expression starts
             "expr < position, position >" *)
  A = 1;  (* an any-expr: "TEXT == TEXT" may be here *)
  Q = 2;  (* an expr-pair: "(expr, expr)" may be here *)

  peekedBody = 103;  (* ASSERT: a body was to be read after a peek *)
  loopVariable = 110;  (* ASSERT: a "for" loop's variable is not found *)

  (* What a relative path names (Relative's how) *)
  RCorner = 0; RVertex = 1; RMid = 2;
  RLabel = 3;  (* a place in a block: ". LABEL ..." *)

TYPE
  (* An expression's value, or a position's: kind is KScalar (x), KPos
     (x, y) or KText (x, 1 or 0). A position that is an object named
     alone, with no corner, has obj that object; otherwise obj is NIL. *)
  Value = RECORD
    kind: INTEGER;
    x, y: LONGREAL;
    obj: PicObjects.Object
  END;

  Args = POINTER TO ARRAY OF LONGREAL;

  (* A relative path: the corner c (RCorner), or the nth vertex or
     side's middle (RVertex, RMid) *)
  Names = POINTER TO ARRAY OF Ropes.Rope;
  Relative = RECORD
    how, c: INTEGER; n: LONGREAL;
    names: Names; nn: INTEGER;  (* RLabel: names[0 .. nn-1] *)
    bare: BOOLEAN               (* RLabel: whether no corner follows *)
  END;

  Macro = POINTER TO MacroDesc;
  MacroDesc = RECORD (PicTables.EntryDesc)
    body: Ropes.Rope  (* its text *)
  END;

  (* A "[ ]" block that is open *)
  Open = POINTER TO OpenDesc;
  OpenDesc = RECORD next: Open END;

  (* A "copy thru" that is running: its body, with a data line's fields
     put in, is on PicInput's stack *)
  Thru = POINTER TO ThruDesc;
  ThruDesc = RECORD (PicInput.BodyDesc)
    body: Ropes.Rope;   (* the body, its $1, $2, ... not yet replaced *)
    until: Ropes.Rope;  (* the word that ends the data, or NIL *)
    fromFile: BOOLEAN;  (* whether the data is a file's, data, or else
                           the input's lines *)
    data: Ropes.Rope;   (* its lines are data[0 .. len-1], the next at pos *)
    pos, len: LONGINT
  END;

  (* A "for" loop that is running: its body is on PicInput's stack *)
  Loop = POINTER TO LoopDesc;
  LoopDesc = RECORD (PicInput.BodyDesc)
    name, body: Ropes.Rope;  (* its variable, and its body with a new line *)
    from, to, by: LONGREAL;
    times: BOOLEAN;          (* whether "by *" *)
    block: Open              (* the block it is in, or NIL *)
  END;

VAR
  tok, ahead: PicLexer.Token;  (* the next token, and the one after *)
  haveAhead: BOOLEAN;          (* whether ahead has been read *)
  quit-: BOOLEAN;              (* whether the picture is given up *)
  figname-: Ropes.Rope;        (* the picture's last "figname = NAME", or NIL *)
  macros: PicTables.Table;     (* the macros defined, by name *)
  unknown: BOOLEAN;            (* whether a value in this picture is not known *)
  unsafe*: BOOLEAN;            (* whether "sh" runs its command: -U *)
  blocks: Open;                (* the "[ ]" blocks open, innermost first *)
  empty: Ropes.Rope;

  (* What a label on the last command names: the object boundObj, or
     if it is NIL the position boundP, known or not *)
  boundObj: PicObjects.Object;
  boundP: PicObjects.Point;
  boundKnown: BOOLEAN;

  (* The place in a block the last "with .A ..." names (PicObjects.
     IsPathWith): withX, or for "with (.A, .B)" withX's x and withY's y
     (paired). *)
  withX, withY: Relative;
  paired: BOOLEAN;

(* Tokens *)

(* Gives up on the picture, saying nothing: tok becomes EOF, and so
   does every token after it. The bodies being read are dropped, as
   gpic drops them, reading on to the end of the picture: a "for"
   loop's is not run again (Loop.Ended). *)
PROCEDURE Stop;
BEGIN
  quit := TRUE; haveAhead := FALSE; tok.kind := PicLexer.EOF;
  WHILE PicInput.Depth() > 1 DO PicInput.Pop END
END Stop;

(* Reports a syntax error before tok, unless the picture is given up
   already, and gives up on it. *)
PROCEDURE SyntaxError;
  VAR name: PicInput.Name; msg: Ropes.Rope; line: LONGINT;
BEGIN
  IF ~quit THEN
    name := PicInput.File(); line := tok.line;
    (* a token read before a "copy"'s file was pushed: *)
    IF PicInput.Copied() THEN line := PicLexer.MessageLine() END;
    IF tok.kind = PicLexer.EOF THEN
      msg := Ropes.FromString("syntax error at end of picture")
    ELSIF tok.kind = PicLexer.Newline THEN
      msg := Ropes.FromString("syntax error before newline")
    ELSIF tok.kind = PicLexer.ColonAssign THEN  (* as gpic shows it *)
      msg := Ropes.FromString("syntax error before ':'")
    ELSE
      msg := Ropes.Cat(Ropes.FromString("syntax error before '"),
        Ropes.AppendChar(PicLexer.Shown(tok), "'"))
    END;
    PicIO.ErrorRope(name^, line, msg);
    PicIO.Error(name^, line, "giving up on this picture")
  END;
  Stop
END SyntaxError;

(* Whether every value so far is known, so that semantic errors are
   reported. *)
PROCEDURE Exact(): BOOLEAN;
BEGIN
  RETURN ~unknown
END Exact;

(* Reports a semantic error at the line PicInput has reached, unless the
   picture is given up or not exact, and gives up on the picture. *)
PROCEDURE SemanticRope(msg: Ropes.Rope);
  VAR name: PicInput.Name; line: LONGINT;
BEGIN
  IF ~quit & Exact() THEN
    name := PicInput.File(); line := PicLexer.MessageLine();
    PicIO.ErrorRope(name^, line, msg);
    PicIO.Error(name^, line, "giving up on this picture");
    Stop
  END
END SemanticRope;

PROCEDURE SemanticError(msg: ARRAY OF CHAR);
BEGIN
  SemanticRope(Ropes.FromString(msg))
END SemanticError;

(* A semantic error named by its PicExpr code, if code is not Ok. *)
PROCEDURE Check(code: INTEGER);
  VAR msg: ARRAY 64 OF CHAR;
BEGIN
  IF code # PicExpr.Ok THEN PicExpr.Message(code, msg); SemanticError(msg) END
END Check;

(* "'" name "'" after s, as a rope. *)
PROCEDURE Quoted(s: ARRAY OF CHAR; name: Ropes.Rope): Ropes.Rope;
BEGIN
  RETURN Ropes.AppendChar(Ropes.Cat(Ropes.AppendChar(Ropes.FromString(s), "'"), name), "'")
END Quoted;

(* An error that, as in gpic, neither gives up on the picture nor
   changes the exit status, at the line PicInput has reached. *)
PROCEDURE Uncounted(msg: Ropes.Rope);
  VAR name: PicInput.Name;
BEGIN
  IF ~quit THEN
    name := PicInput.File(); PicIO.ErrorRopeUncounted(name^, PicLexer.MessageLine(), msg)
  END
END Uncounted;

PROCEDURE IsName(kind: INTEGER): BOOLEAN;
BEGIN
  RETURN (kind = PicLexer.Variable) OR (kind = PicLexer.Label)
END IsName;

(* Reads the next token into t, expanding each macro's use: its text,
   with its arguments if a "(" follows its name, is pushed as input
   (no new line is added, unlike a body), and read in its place. *)
PROCEDURE Lex(VAR t: PicLexer.Token);
  VAR e: PicTables.Entry; text: Ropes.Rope; args: PicLexer.Args; n: INTEGER;
BEGIN
  PicLexer.Next(t);
  LOOP
    IF ~IsName(t.kind) THEN EXIT END;
    e := PicTables.Find(macros, t.text);
    IF e = NIL THEN EXIT END;
    text := e(Macro).body;
    IF PicLexer.ArgsFollow() THEN
      PicLexer.ReadArgs(args, n); text := PicLexer.Substitute(text, args, n)
    END;
    PicInput.DropSpent;
    IF text # NIL THEN PicInput.PushBody(text, NIL) END;
    PicLexer.Next(t)
  END
END Lex;

(* Moves to the next token, without looking for a macro's use. *)
PROCEDURE AdvanceRaw;
BEGIN
  IF quit THEN tok.kind := PicLexer.EOF
  ELSE ASSERT(~haveAhead, peekedBody); PicLexer.Next(tok)
  END
END AdvanceRaw;

(* Moves to the next token, expanding macros (Lex). *)
PROCEDURE Advance;
BEGIN
  IF quit THEN tok.kind := PicLexer.EOF
  ELSIF haveAhead THEN tok := ahead; haveAhead := FALSE
  ELSE Lex(tok)
  END
END Advance;

(* The kind of the token after tok. *)
PROCEDURE Peek(): INTEGER;
BEGIN
  IF quit THEN RETURN PicLexer.EOF END;
  IF ~haveAhead THEN Lex(ahead); haveAhead := TRUE END;
  RETURN ahead.kind
END Peek;

(* Reads a body as the next token. *)
PROCEDURE AdvanceBody;
BEGIN
  IF quit THEN tok.kind := PicLexer.EOF
  ELSE ASSERT(~haveAhead, peekedBody); PicLexer.ReadBody(tok)
  END
END AdvanceBody;

PROCEDURE Expect(kind: INTEGER);
BEGIN
  IF tok.kind = kind THEN Advance ELSE SyntaxError END
END Expect;

(* Passes a body; it was read as tok. *)
PROCEDURE ExpectBody;
BEGIN
  Expect(PicLexer.Body)
END ExpectBody;

(* What tokens start *)

PROCEDURE IsText(): BOOLEAN;
BEGIN
  RETURN (tok.kind = PicLexer.String) OR (tok.kind = PicLexer.Sprintf)
END IsText;

PROCEDURE IsLabelStart(): BOOLEAN;
  VAR k: INTEGER;
BEGIN
  k := tok.kind;
  RETURN (k = PicLexer.Label) OR (k = PicLexer.Ordinal) OR (k = PicLexer.Last)
    OR (k = PicLexer.Backquote)
END IsLabelStart;

(* Whether tok starts a place; "left" and "right" do only before "of",
   and are not counted here. *)
PROCEDURE IsPlaceStart(): BOOLEAN;
  VAR k: INTEGER;
BEGIN
  k := tok.kind;
  RETURN IsLabelStart() OR (k = PicLexer.Corner) OR (k = PicLexer.DotVertex)
    OR (k = PicLexer.DotMid) OR (k >= PicLexer.North) & (k <= PicLexer.Lower)
    OR (k = PicLexer.Here)
END IsPlaceStart;

(* Whether tok is "left" or "right" before "of". *)
PROCEDURE IsSideOf(): BOOLEAN;
BEGIN
  RETURN ((tok.kind = PicLexer.Left) OR (tok.kind = PicLexer.Right))
    & (Peek() = PicLexer.Of)
END IsSideOf;

(* Whether tok is "left" or "right" starting a place: before "of", or,
   as gpic, before a label, an ordinal or "last" ("left A"). *)
PROCEDURE IsSidePlace(): BOOLEAN;
  VAR k: INTEGER;
BEGIN
  IF (tok.kind = PicLexer.Left) OR (tok.kind = PicLexer.Right) THEN
    k := Peek()
  ELSE k := PicLexer.EOF
  END;
  RETURN (k = PicLexer.Of) OR (k = PicLexer.Label) OR (k = PicLexer.Ordinal)
    OR (k = PicLexer.Last) OR (k = PicLexer.Backquote)
END IsSidePlace;

(* Whether tok starts an expression (not counting "left of"). *)
PROCEDURE IsExprStart(): BOOLEAN;
  VAR k: INTEGER;
BEGIN
  k := tok.kind;
  RETURN (k = PicLexer.Number) OR (k = PicLexer.Variable) OR (k = PicLexer.LParen)
    OR (k = PicLexer.Minus) OR (k = PicLexer.Not)
    OR (k >= PicLexer.Sin) & (k <= PicLexer.Srand)
    OR IsPlaceStart()
END IsExprStart;

(* Text *)

PROCEDURE ^Expr(ctx: SET; VAR v: Value);
PROCEDURE ^AnyExpr(ctx: SET; VAR v: Value);
PROCEDURE ^Position(VAR v: Value);
PROCEDURE ^Item(ctx: SET; VAR v: Value);
PROCEDURE ^Statements(closer: INTEGER);

(* TEXT: a string, or sprintf("format", expr, ...); r := its text.
   sprintf's errors are reported at its ")", and do not give up on the
   picture. *)
PROCEDURE Text(VAR r: Ropes.Rope);
  VAR fmt: Ropes.Rope; v: Value; args, more: Args; n, i: LONGINT;
    result: INTEGER; bad: CHAR; msg: ARRAY 64 OF CHAR;
BEGIN
  r := empty;
  IF tok.kind = PicLexer.String THEN r := tok.text; Advance
  ELSIF tok.kind = PicLexer.Sprintf THEN
    Advance; Expect(PicLexer.LParen);
    fmt := tok.text; Expect(PicLexer.String);
    NEW(args, 8); n := 0;
    WHILE tok.kind = PicLexer.Comma DO
      Advance; Expr({}, v);
      IF n = LEN(args^) THEN
        NEW(more, 2 * n); FOR i := 0 TO n - 1 DO more[i] := args[i] END; args := more
      END;
      args[n] := v.x; INC(n)
    END;
    IF (tok.kind = PicLexer.RParen) & ~quit THEN
      result := PicSprintf.Sprintf(r, fmt, args^, n, bad);
      IF result # PicSprintf.Done THEN
        PicSprintf.Message(result, bad, msg); Uncounted(Ropes.FromString(msg))
      END
    END;
    Expect(PicLexer.RParen)
  ELSE SyntaxError
  END
END Text;

(* Places *)

(* The kind of object the object type tok, after an ordinal or "last",
   names (PicObjects.Box ...), or -1 for "[ ]" or what is not one; tok
   is not passed. *)
PROCEDURE ObjectType(): INTEGER;
  VAR kind: INTEGER;
BEGIN
  kind := -1;
  CASE tok.kind OF
    PicLexer.Box: kind := PicObjects.Box
  | PicLexer.Circle: kind := PicObjects.Circle
  | PicLexer.Ellipse: kind := PicObjects.Ellipse
  | PicLexer.Polygon: kind := PicObjects.Polygon
  | PicLexer.Arc: kind := PicObjects.Arc
  | PicLexer.Line: kind := PicObjects.Line
  | PicLexer.Arrow: kind := PicObjects.Arrow
  | PicLexer.Spline: kind := PicObjects.Spline
  | PicLexer.String: kind := PicObjects.Text
  ELSE
  END;
  RETURN kind
END ObjectType;

(* "there is no nth [last] type", as gpic writes it: n truncated, and
   out of the range of a 32-bit int -2147483648; its suffix "th" for 11,
   12 and 13, else as its last digit (so 111st, 112nd). *)
PROCEDURE NoSuch(n: LONGREAL; fromLast: BOOLEAN; kind: INTEGER);
  VAR msg, t: Ropes.Rope; d: LONGREAL;
BEGIN
  n := PicMath.Trunc(n);
  IF (n >= 2147483648.0D0) OR (n < -2147483648.0D0) OR (n # n) THEN n := -2147483648.0D0 END;
  PicFormat.Fixed(t, n, 0);
  msg := Ropes.Cat(Ropes.FromString("there is no "), t);
  d := n - 10 * PicMath.Trunc(n / 10);
  IF (n >= 11) & (n <= 13) THEN t := Ropes.FromString("th")
  ELSIF d = 1 THEN t := Ropes.FromString("st")
  ELSIF d = 2 THEN t := Ropes.FromString("nd")
  ELSIF d = 3 THEN t := Ropes.FromString("rd")
  ELSE t := Ropes.FromString("th")
  END;
  msg := Ropes.Cat(msg, t);
  IF fromLast THEN msg := Ropes.Cat(msg, Ropes.FromString(" last")) END;
  CASE kind OF
    PicObjects.Box: t := Ropes.FromString(" box")
  | PicObjects.Circle: t := Ropes.FromString(" circle")
  | PicObjects.Ellipse: t := Ropes.FromString(" ellipse")
  | PicObjects.Polygon: t := Ropes.FromString(" polygon")
  | PicObjects.Arc: t := Ropes.FromString(" arc")
  | PicObjects.Line: t := Ropes.FromString(" line")
  | PicObjects.Arrow: t := Ropes.FromString(" arrow")
  | PicObjects.Spline: t := Ropes.FromString(" spline")
  | PicObjects.Text: t := Ropes.FromString(' ""')
  | PicObjects.Block: t := Ropes.FromString(" []")
  END;
  SemanticRope(Ropes.Cat(msg, t))
END NoSuch;

(* v := the object o, at its place (PicObjects.Origin); a place not
   known makes the picture inexact. *)
PROCEDURE ObjectValue(o: PicObjects.Object; VAR v: Value);
  VAR p: PicObjects.Point;
BEGIN
  v.obj := o; PicObjects.Origin(o, p); v.x := p.x; v.y := p.y;
  IF o.unknown THEN unknown := TRUE END
END ObjectValue;

(* v := what the label name in the block v names names: "object does
   not contain a place" if v is not a block or has no such label. *)
PROCEDURE Into(name: Ropes.Rope; VAR v: Value);
  VAR l: PicObjects.Label;
BEGIN
  l := PicObjects.FindIn(v.obj, name);
  v.obj := NIL; v.x := 0; v.y := 0;
  IF l = NIL THEN
    SemanticRope(Quoted("object does not contain a place ", name)); unknown := TRUE
  ELSIF l.obj # NIL THEN ObjectValue(l.obj, v)
  ELSE v.x := l.p.x; v.y := l.p.y; IF ~l.known THEN unknown := TRUE END
  END
END Into;

(* LABEL or an nth primitive or "[]", then ". LABEL" any number of
   times, each a label in the block before it; v := the object or
   position it names. One that is not there is reported. *)
PROCEDURE LabelRef(VAR v: Value);
  VAR n: Value; l: PicObjects.Label; o: PicObjects.Object; count: LONGREAL;
    fromLast: BOOLEAN; kind: INTEGER;
BEGIN
  v.kind := KPos; v.x := 0; v.y := 0; v.obj := NIL;
  IF tok.kind = PicLexer.Label THEN
    IF ~quit THEN
      l := PicObjects.FindLabel(tok.text);
      IF l = NIL THEN SemanticRope(Quoted("there is no place ", tok.text)); unknown := TRUE
      ELSIF l.obj # NIL THEN ObjectValue(l.obj, v)
      ELSE v.x := l.p.x; v.y := l.p.y; IF ~l.known THEN unknown := TRUE END
      END
    END;
    Advance
  ELSIF (tok.kind = PicLexer.Ordinal) OR (tok.kind = PicLexer.Last)
    OR (tok.kind = PicLexer.Backquote) THEN
    count := 1;
    IF tok.kind = PicLexer.Ordinal THEN count := tok.value; Advance
    ELSIF tok.kind = PicLexer.Backquote THEN
      Advance; AnyExpr({A}, n); count := n.x; Expect(PicLexer.Th)
    END;
    fromLast := tok.kind = PicLexer.Last;
    IF fromLast THEN Advance END;
    kind := ObjectType();
    IF kind >= 0 THEN  (* found, as gpic, before the token after it is read *)
      IF ~quit THEN
        o := PicObjects.Nth(kind, count, fromLast);
        IF o = NIL THEN NoSuch(count, fromLast, kind); unknown := TRUE
        ELSE ObjectValue(o, v)
        END
      END;
      Advance
    ELSIF tok.kind = PicLexer.LBracket THEN
      Advance;
      IF tok.kind = PicLexer.RBracket THEN
        IF ~quit THEN
          o := PicObjects.Nth(PicObjects.Block, count, fromLast);
          IF o = NIL THEN NoSuch(count, fromLast, PicObjects.Block); unknown := TRUE
          ELSE ObjectValue(o, v)
          END
        END;
        Advance
      ELSE SyntaxError
      END
    ELSE SyntaxError
    END
  ELSE SyntaxError
  END;
  WHILE tok.kind = PicLexer.Dot DO
    Advance;
    IF tok.kind = PicLexer.Label THEN
      IF ~quit THEN Into(tok.text, v) END;
      Advance
    ELSE SyntaxError
    END
  END
END LabelRef;

(* ".v expr", ".v `expr'", ".mid expr", ".mid `expr'"; v is the
   expr. *)
PROCEDURE RefPoint(VAR v: Value);
BEGIN
  Advance;
  IF tok.kind = PicLexer.Backquote THEN
    Advance; Expr({}, v);
    IF (tok.kind = PicLexer.Char) & Ropes.EqualString(tok.src, "'") THEN Advance
    ELSE SyntaxError
    END
  ELSE Expr({}, v)
  END
END RefPoint;

(* "upper left", "lower right", ...; c is the corner it names
   (PicLexer.NW ...). *)
PROCEDURE UpperLower(VAR c: INTEGER);
  VAR upper: BOOLEAN;
BEGIN
  upper := tok.kind = PicLexer.Upper; Advance; c := PicLexer.C;
  IF tok.kind = PicLexer.Left THEN
    IF upper THEN c := PicLexer.NW ELSE c := PicLexer.SW END; Advance
  ELSIF tok.kind = PicLexer.Right THEN
    IF upper THEN c := PicLexer.NE ELSE c := PicLexer.SE END; Advance
  ELSE SyntaxError
  END
END UpperLower;

(* v := the corner c (PicObjects.N ...) of the object v names; a
   position's corners are all the position. *)
PROCEDURE CornerOf(c: INTEGER; VAR v: Value);
  VAR p: PicObjects.Point;
BEGIN
  IF v.obj # NIL THEN PicObjects.PlaceCorner(v.obj, c, p); v.x := p.x; v.y := p.y END;
  v.obj := NIL
END CornerOf;

(* v := the vertex n, or if mid the middle of the side n, of the object
   v names (PicObjects.Vertex). A position's is the position (groff
   crashes: GPIC-BUGS.md). *)
PROCEDURE VertexOf(n: LONGREAL; mid: BOOLEAN; VAR v: Value);
  VAR p: PicObjects.Point;
BEGIN
  IF v.obj # NIL THEN PicObjects.Vertex(v.obj, n, mid, p); v.x := p.x; v.y := p.y END;
  v.obj := NIL
END VertexOf;

(* The corner "north" ... "center", "left" or "right" names, before
   "of". *)
PROCEDURE SideCorner(k: INTEGER): INTEGER;
  VAR c: INTEGER;
BEGIN
  CASE k OF
    PicLexer.North, PicLexer.Top: c := PicObjects.N
  | PicLexer.South, PicLexer.Bottom: c := PicObjects.S
  | PicLexer.East, PicLexer.Right: c := PicObjects.E
  | PicLexer.West, PicLexer.Left: c := PicObjects.W
  | PicLexer.Start: c := PicObjects.StartCorner
  | PicLexer.End: c := PicObjects.EndCorner
  | PicLexer.Center: c := PicObjects.C
  END;
  RETURN c
END SideCorner;

(* A corner or reference point after a label, if there is one, taken
   of v. *)
PROCEDURE Suffix(VAR v: Value);
  VAR n: Value; c: INTEGER; mid: BOOLEAN;
BEGIN
  IF tok.kind = PicLexer.Corner THEN c := tok.sub; Advance; CornerOf(c, v)
  ELSIF (tok.kind = PicLexer.DotVertex) OR (tok.kind = PicLexer.DotMid) THEN
    mid := tok.kind = PicLexer.DotMid; RefPoint(n); VertexOf(n.x, mid, v)
  ELSIF (tok.kind = PicLexer.Upper) OR (tok.kind = PicLexer.Lower) THEN
    UpperLower(c); CornerOf(c, v)
  ELSIF (tok.kind >= PicLexer.North) & (tok.kind <= PicLexer.Center) OR IsSideOf() THEN
    (* as gpic, DWB's "A north of": the corner is A's, and "of" is then
       a syntax error *)
    c := SideCorner(tok.kind); Advance; CornerOf(c, v)
  END
END Suffix;

(* A place; tok starts one (IsPlaceStart or IsSidePlace); v := its value.
   Here is the current position; an object named alone is at its
   place, and v.obj is it. A place not known makes the picture
   inexact. *)
PROCEDURE Place(VAR v: Value);
  VAR k, c: INTEGER; n: Value; mid: BOOLEAN;
BEGIN
  k := tok.kind;
  IF IsLabelStart() THEN LabelRef(v); Suffix(v)
  ELSIF k = PicLexer.Corner THEN
    c := tok.sub; Advance; IF tok.kind = PicLexer.Of THEN Advance END;
    LabelRef(v); CornerOf(c, v)
  ELSIF (k = PicLexer.DotVertex) OR (k = PicLexer.DotMid) THEN
    mid := k = PicLexer.DotMid; RefPoint(n); Expect(PicLexer.Of); LabelRef(v);
    VertexOf(n.x, mid, v)
  ELSIF (k = PicLexer.Upper) OR (k = PicLexer.Lower) THEN
    UpperLower(c); IF tok.kind = PicLexer.Of THEN Advance END; LabelRef(v); CornerOf(c, v)
  ELSIF k = PicLexer.Here THEN
    Advance; v.kind := KPos; v.obj := NIL;
    v.x := PicObjects.here.x; v.y := PicObjects.here.y;
    IF PicObjects.lost THEN unknown := TRUE END
  ELSIF (k = PicLexer.Left) OR (k = PicLexer.Right) THEN  (* "left [of] A" *)
    c := SideCorner(k); Advance; IF tok.kind = PicLexer.Of THEN Advance END;
    LabelRef(v); CornerOf(c, v)
  ELSE (* north ... center: before "of" *)
    c := SideCorner(k); Advance; Expect(PicLexer.Of); LabelRef(v); CornerOf(c, v)
  END;
  v.kind := KPos
END Place;

(* Expressions *)

(* Whether kind is a function of two arguments. *)
PROCEDURE TwoArgs(kind: INTEGER): BOOLEAN;
BEGIN
  RETURN (kind = PicLexer.Atan2) OR (kind = PicLexer.Max) OR (kind = PicLexer.Min)
END TwoArgs;

(* r := the function f of a and b; one is whether rand had an argument. *)
PROCEDURE Apply(f: INTEGER; a, b: LONGREAL; one: BOOLEAN; VAR r: LONGREAL);
BEGIN
  CASE f OF
    PicLexer.Sin: r := PicMath.Sin(a)
  | PicLexer.Cos: r := PicMath.Cos(a)
  | PicLexer.Atan2: r := PicMath.Atan2(a, b)
  | PicLexer.Log: Check(PicExpr.Log(a, r))
  | PicLexer.Exp: Check(PicExpr.Exp(a, r))
  | PicLexer.Sqrt: Check(PicExpr.Sqrt(a, r))
  | PicLexer.Max: r := PicExpr.Max(a, b)
  | PicLexer.Min: r := PicExpr.Min(a, b)
  | PicLexer.Int: r := PicMath.Trunc(a)
  | PicLexer.Rand:
      IF one THEN
        Uncounted(Ropes.FromString("use of 'rand' with an argument is deprecated; shift and scale 'rand()' with arithmetic instead"));
        r := PicMath.Floor(PicMath.Rand() * a) + 1
      ELSE r := PicMath.Rand()
      END
  | PicLexer.Srand: PicMath.Srand(a); r := 0
  END
END Apply;

(* func1(any-expr), func2(any-expr, any-expr), rand([any-expr]),
   applied at the ")". *)
PROCEDURE Function(VAR v: Value);
  VAR f: INTEGER; a, b: Value; one: BOOLEAN;
BEGIN
  f := tok.kind; Advance; Expect(PicLexer.LParen);
  a.x := 0; b.x := 0; one := FALSE;
  IF (f # PicLexer.Rand) OR (tok.kind # PicLexer.RParen) THEN
    AnyExpr({A}, a); one := TRUE;
    IF TwoArgs(f) THEN Expect(PicLexer.Comma); AnyExpr({A}, b) END
  END;
  v.kind := KScalar; v.x := 0;
  IF (tok.kind = PicLexer.RParen) & ~quit THEN Apply(f, a.x, b.x, one, v.x) END;
  Expect(PicLexer.RParen)
END Function;

(* "(" ... ")". Where a position may be, it holds a position, an
   any-expr or "(position, position)", which is the first's x and the
   second's y; else an any-expr, or, where ctx has Q, an expr-pair. *)
PROCEDURE Paren(ctx: SET; VAR v: Value);
  VAR r: Value;
BEGIN
  Advance;
  IF P IN ctx THEN
    Item({P, A}, v);
    IF (v.kind = KPos) & (tok.kind = PicLexer.Comma) THEN
      Advance; Item({P, A}, r);
      IF r.kind # KPos THEN SyntaxError END;
      v.y := r.y
    END
  ELSE
    AnyExpr(ctx * {Q} + {A}, v);
    IF (Q IN ctx) & (v.kind = KScalar) & (tok.kind = PicLexer.Comma) THEN
      Advance; Expr({}, r); v.y := r.x; v.kind := KPos
    END
  END;
  Expect(PicLexer.RParen);
  IF v.kind = KText THEN v.kind := KScalar END;
  v.obj := NIL
END Paren;

(* TEXT == TEXT, or TEXT != TEXT: 1 or 0. *)
PROCEDURE TextCompare(VAR v: Value);
  VAR a, b: Ropes.Rope; equal: BOOLEAN;
BEGIN
  Text(a); v.kind := KText; v.x := 0;
  IF (tok.kind = PicLexer.EqEq) OR (tok.kind = PicLexer.NotEq) THEN
    equal := tok.kind = PicLexer.EqEq; Advance;
    IF IsText() THEN
      Text(b);
      IF Ropes.Equal(a, b) = equal THEN v.x := 1 END
    ELSE SyntaxError
    END
  ELSE SyntaxError
  END
END TextCompare;

(* The value of the variable named by tok, which is not passed yet. *)
PROCEDURE VariableValue(VAR x: LONGREAL);
  VAR var: PicExpr.Variable;
BEGIN
  var := PicExpr.Find(tok.text); x := 0;
  IF var # NIL THEN x := var.value
  ELSE SemanticRope(Quoted("there is no variable ", tok.text))
  END
END VariableValue;

PROCEDURE Primary(ctx: SET; VAR v: Value);
  VAR k: INTEGER;
BEGIN
  k := tok.kind; v.kind := KScalar; v.x := 0; v.y := 0; v.obj := NIL;
  IF k = PicLexer.Number THEN v.x := tok.value; Advance
  ELSIF k = PicLexer.Variable THEN VariableValue(v.x); Advance
  ELSIF k = PicLexer.LParen THEN Paren(ctx, v)
  ELSIF (k >= PicLexer.Sin) & (k <= PicLexer.Srand) THEN Function(v)
  ELSIF IsText() & (A IN ctx) THEN TextCompare(v)
  ELSIF IsPlaceStart() OR (k = PicLexer.Left) OR (k = PicLexer.Right) THEN
    Place(v);  (* in an expression, "left" can only start a place *)
    k := tok.kind;
    IF (k >= PicLexer.DotX) & (k <= PicLexer.DotRad) THEN
      IF k = PicLexer.DotY THEN v.x := v.y
      ELSIF k = PicLexer.DotX THEN
      ELSIF v.obj = NIL THEN v.x := 0  (* a position's size *)
      ELSIF k = PicLexer.DotHt THEN v.x := PicObjects.Height(v.obj)
      ELSIF k = PicLexer.DotWid THEN v.x := PicObjects.Width(v.obj)
      ELSE v.x := PicObjects.Radius(v.obj)
      END;
      v.kind := KScalar; v.obj := NIL; Advance
    ELSIF ~(P IN ctx) THEN v.kind := KScalar; SyntaxError
    END
  ELSE SyntaxError
  END
END Primary;

(* primary [^ unary]: "^" is right-associative, and binds tighter than
   unary minus. *)
PROCEDURE ^Unary(ctx: SET; VAR v: Value);

PROCEDURE Power(ctx: SET; VAR v: Value);
  VAR r: Value;
BEGIN
  Primary(ctx, v);
  IF (v.kind = KScalar) & (tok.kind = PicLexer.Caret) THEN
    Advance; Unary({}, r); Check(PicExpr.Power(v.x, r.x, v.x))
  END
END Power;

PROCEDURE Unary(ctx: SET; VAR v: Value);
BEGIN
  IF tok.kind = PicLexer.Minus THEN
    Advance; Unary({}, v); v.kind := KScalar; v.x := -v.x
  ELSIF tok.kind = PicLexer.Not THEN
    Advance; Unary(ctx * {A}, v); v.kind := KScalar;
    IF v.x = 0 THEN v.x := 1 ELSE v.x := 0 END
  ELSE Power(ctx, v)
  END
END Unary;

PROCEDURE Mul(ctx: SET; VAR v: Value);
  VAR op: INTEGER; r: Value;
BEGIN
  Unary(ctx, v);
  IF v.kind = KScalar THEN
    WHILE (tok.kind = PicLexer.Star) OR (tok.kind = PicLexer.Slash)
      OR (tok.kind = PicLexer.Percent) DO
      op := tok.kind; Advance; Unary({}, r);
      IF op = PicLexer.Star THEN v.x := v.x * r.x
      ELSIF op = PicLexer.Slash THEN Check(PicExpr.Divide(v.x, r.x, v.x))
      ELSE Check(PicExpr.Modulus(v.x, r.x, v.x))
      END
    END
  END
END Mul;

PROCEDURE Add(ctx: SET; VAR v: Value);
  VAR op: INTEGER; r: Value;
BEGIN
  Mul(ctx, v);
  IF v.kind = KScalar THEN
    WHILE (tok.kind = PicLexer.Plus) OR (tok.kind = PicLexer.Minus) DO
      op := tok.kind; Advance; Mul({}, r);
      IF op = PicLexer.Plus THEN v.x := v.x + r.x ELSE v.x := v.x - r.x END
    END
  END
END Add;

(* 1 if b, else 0. *)
PROCEDURE Truth(b: BOOLEAN): LONGREAL;
BEGIN
  IF b THEN RETURN 1 ELSE RETURN 0 END
END Truth;

(* Where a position may be, "<" does not compare: it is left for Item,
   as the start of "expr < position, position >". *)
PROCEDURE Rel(ctx: SET; VAR v: Value);
  VAR op: INTEGER; r: Value;
BEGIN
  Add(ctx, v);
  IF v.kind = KScalar THEN
    WHILE (tok.kind = PicLexer.Lt) & ~(P IN ctx) OR (tok.kind = PicLexer.Gt)
      OR (tok.kind = PicLexer.Le) OR (tok.kind = PicLexer.Ge) DO
      op := tok.kind; Advance; Add({}, r);
      CASE op OF
        PicLexer.Lt: v.x := Truth(v.x < r.x)
      | PicLexer.Gt: v.x := Truth(v.x > r.x)
      | PicLexer.Le: v.x := Truth(v.x <= r.x)
      | PicLexer.Ge: v.x := Truth(v.x >= r.x)
      END
    END
  END
END Rel;

PROCEDURE Eq(ctx: SET; VAR v: Value);
  VAR op: INTEGER; r: Value;
BEGIN
  Rel(ctx, v);
  IF v.kind # KPos THEN
    WHILE (tok.kind = PicLexer.EqEq) OR (tok.kind = PicLexer.NotEq) DO
      op := tok.kind; Advance; Rel(ctx * {A}, r);
      IF op = PicLexer.EqEq THEN v.x := Truth(v.x = r.x) ELSE v.x := Truth(v.x # r.x) END;
      v.kind := KScalar
    END
  END
END Eq;

PROCEDURE And(ctx: SET; VAR v: Value);
  VAR r: Value;
BEGIN
  Eq(ctx, v);
  IF v.kind # KPos THEN
    WHILE tok.kind = PicLexer.AndAnd DO
      Advance; Eq(ctx * {A}, r);
      v.x := Truth((v.x # 0) & (r.x # 0)); v.kind := KScalar
    END
  END
END And;

PROCEDURE Or(ctx: SET; VAR v: Value);
  VAR r: Value;
BEGIN
  And(ctx, v);
  IF v.kind # KPos THEN
    WHILE tok.kind = PicLexer.OrOr DO
      Advance; And(ctx * {A}, r);
      v.x := Truth((v.x # 0) OR (r.x # 0)); v.kind := KScalar
    END
  END
END Or;

(* An expression, or, where ctx allows, a position or a text
   comparison; ctx is passed down the leftmost operand only. Both
   operands of "&&" and "||" are evaluated, as in gpic. *)
PROCEDURE AnyExpr(ctx: SET; VAR v: Value);
BEGIN
  Or(ctx, v)
END AnyExpr;

PROCEDURE Expr(ctx: SET; VAR v: Value);
BEGIN
  Or(ctx - {A}, v)
END Expr;

(* expr, expr; or (expr-pair). *)
PROCEDURE ExprPair(VAR v: Value);
  VAR r: Value;
BEGIN
  Expr({Q}, v);
  IF v.kind = KScalar THEN
    Expect(PicLexer.Comma); Expr({}, r); v.y := r.x; v.kind := KPos
  ELSIF v.kind # KPos THEN SyntaxError
  END
END ExprPair;

(* v := the point the fraction t of the way from a to b. *)
PROCEDURE Between(t: LONGREAL; VAR a, b, v: Value);
BEGIN
  v.kind := KPos; v.x := a.x + t * (b.x - a.x); v.y := a.y + t * (b.y - a.y);
  v.obj := NIL
END Between;

(* An expression or a position, where a position may be: after an
   expression, "," makes an expr-pair, and "between", "of the way
   between" and "<" a position between two others; after a position,
   "+" or "-" and an expr-pair. *)
PROCEDURE Item(ctx: SET; VAR v: Value);
  VAR op: INTEGER; a, b, r: Value;
BEGIN
  AnyExpr(ctx + {P}, v);
  IF v.kind = KScalar THEN
    IF tok.kind = PicLexer.Comma THEN
      Advance; Expr({}, r); v.y := r.x; v.kind := KPos; v.obj := NIL
    ELSIF tok.kind = PicLexer.Between THEN
      Advance; Position(a); Expect(PicLexer.And); Position(b); Between(v.x, a, b, v)
    ELSIF tok.kind = PicLexer.Of THEN
      Advance; Expect(PicLexer.The); Expect(PicLexer.Way); Expect(PicLexer.Between);
      Position(a); Expect(PicLexer.And); Position(b); Between(v.x, a, b, v)
    ELSIF tok.kind = PicLexer.Lt THEN
      Advance; Position(a); Expect(PicLexer.Comma); Position(b); Expect(PicLexer.Gt);
      Between(v.x, a, b, v)
    END
  END;
  IF v.kind = KPos THEN
    WHILE (tok.kind = PicLexer.Plus) OR (tok.kind = PicLexer.Minus) DO
      op := tok.kind; Advance; ExprPair(r); v.obj := NIL;
      IF op = PicLexer.Plus THEN v.x := v.x + r.x; v.y := v.y + r.y
      ELSE v.x := v.x - r.x; v.y := v.y - r.y
      END
    END
  END
END Item;

PROCEDURE Position(VAR v: Value);
BEGIN
  Item({}, v);
  IF v.kind # KPos THEN SyntaxError; v.kind := KPos; v.y := 0; v.obj := NIL END
END Position;

(* Attributes *)

(* v as a point. *)
PROCEDURE ToPoint(VAR v: Value; VAR p: PicObjects.Point);
BEGIN
  p.x := v.x; p.y := v.y
END ToPoint;

(* After a place v given to "with": "+" or "-" and an expr-pair, added
   to v or taken from it. *)
PROCEDURE PositionRest(VAR v: Value);
  VAR r: Value; op: INTEGER;
BEGIN
  WHILE (tok.kind = PicLexer.Plus) OR (tok.kind = PicLexer.Minus) DO
    op := tok.kind; Advance; ExprPair(r); v.obj := NIL;
    IF op = PicLexer.Plus THEN v.x := v.x + r.x; v.y := v.y + r.y
    ELSE v.x := v.x - r.x; v.y := v.y - r.y
    END
  END
END PositionRest;

(* Adds name to r's names. *)
PROCEDURE AddName(VAR r: Relative; name: Ropes.Rope);
  VAR t: Names; i: INTEGER;
BEGIN
  IF r.names = NIL THEN NEW(r.names, 4)
  ELSIF r.nn = LEN(r.names^) THEN
    NEW(t, 2 * r.nn); FOR i := 0 TO r.nn - 1 DO t[i] := r.names[i] END; r.names := t
  END;
  r.names[r.nn] := name; INC(r.nn)
END AddName;

(* ". LABEL [. LABEL ...] [corner]", or a corner, into r. In a block's
   place, ".v" and ".mid" are a syntax error: before them in a pair
   (inPair), after their expr otherwise, as gpic. *)
PROCEDURE RelativePath(VAR r: Relative; inPair: BOOLEAN);
  VAR v: Value;
BEGIN
  r.how := RCorner; r.c := PicLexer.C; r.n := 0; r.names := NIL; r.nn := 0; r.bare := TRUE;
  IF tok.kind = PicLexer.Dot THEN
    r.how := RLabel;
    REPEAT
      Advance;
      IF tok.kind = PicLexer.Label THEN AddName(r, tok.text); Advance ELSE SyntaxError END
    UNTIL tok.kind # PicLexer.Dot;
    IF tok.kind = PicLexer.Corner THEN r.c := tok.sub; r.bare := FALSE; Advance
    ELSIF (tok.kind = PicLexer.DotVertex) OR (tok.kind = PicLexer.DotMid) THEN
      IF ~inPair THEN RefPoint(v) END;
      SyntaxError
    ELSIF (tok.kind = PicLexer.Upper) OR (tok.kind = PicLexer.Lower) THEN
      UpperLower(r.c); r.bare := FALSE
    END
  ELSIF tok.kind = PicLexer.Corner THEN r.c := tok.sub; Advance
  ELSIF (tok.kind = PicLexer.DotVertex) OR (tok.kind = PicLexer.DotMid) THEN
    IF tok.kind = PicLexer.DotVertex THEN r.how := RVertex ELSE r.how := RMid END;
    RefPoint(v); r.n := v.x
  ELSIF (tok.kind = PicLexer.Upper) OR (tok.kind = PicLexer.Lower) THEN UpperLower(r.c)
  ELSIF tok.kind = PicLexer.Left THEN r.c := PicLexer.W; Advance
  ELSIF tok.kind = PicLexer.Right THEN r.c := PicLexer.E; Advance
  ELSE SyntaxError
  END
END RelativePath;

(* "with" path, or "with" position, into s. A corner followed by "of" or
   a label is a place, and a place is taken as a point (WithPoint). *)
PROCEDURE With(VAR s: PicObjects.Spec);
  VAR k: INTEGER; v: Value; r, r2: Relative; p: PicObjects.Point;
BEGIN
  Advance; k := tok.kind;
  IF (k = PicLexer.Corner) OR (k = PicLexer.DotVertex) OR (k = PicLexer.DotMid)
    OR (k = PicLexer.Upper) OR (k = PicLexer.Lower) THEN
    RelativePath(r, FALSE);
    IF (tok.kind = PicLexer.Of) OR IsLabelStart() THEN
      IF tok.kind = PicLexer.Of THEN Advance END;
      LabelRef(v);
      IF r.how = RCorner THEN CornerOf(r.c, v) ELSE VertexOf(r.n, r.how = RMid, v) END;
      PositionRest(v); ToPoint(v, p); PicObjects.WithPoint(s, p)
    ELSIF r.how = RCorner THEN PicObjects.WithCorner(s, r.c, r.c)
    ELSIF r.how = RVertex THEN PicObjects.WithVertex(s, r.n)
    ELSE PicObjects.WithMid(s, r.n)
    END
  ELSIF k = PicLexer.Dot THEN
    RelativePath(r, FALSE); withX := r; paired := FALSE; PicObjects.WithPath(s)
  ELSIF (k = PicLexer.Left) OR (k = PicLexer.Right) THEN
    IF IsSidePlace() THEN Position(v); ToPoint(v, p); PicObjects.WithPoint(s, p)
    ELSE RelativePath(r, FALSE); PicObjects.WithCorner(s, r.c, r.c)
    END
  ELSIF (k = PicLexer.LParen) & ((Peek() = PicLexer.Corner) OR (ahead.kind = PicLexer.Dot)) THEN
    Advance; RelativePath(r, TRUE); Expect(PicLexer.Comma); RelativePath(r2, TRUE);
    Expect(PicLexer.RParen);
    IF (r.how = RCorner) & (r2.how = RCorner) THEN PicObjects.WithCorner(s, r.c, r2.c)
    ELSE withX := r; withY := r2; paired := TRUE; PicObjects.WithPath(s)
    END
  ELSE Position(v); ToPoint(v, p); PicObjects.WithPoint(s, p)
  END
END With;

(* The direction a token up, down, left or right names. *)
PROCEDURE Direction(k: INTEGER): INTEGER;
  VAR d: INTEGER;
BEGIN
  CASE k OF
    PicLexer.Up: d := PicObjects.Up
  | PicLexer.Down: d := PicObjects.Down
  | PicLexer.Left: d := PicObjects.Left
  | PicLexer.Right: d := PicObjects.Right
  END;
  RETURN d
END Direction;

(* An object's attributes, into s. One given a value not known (a
   place that is not) makes s inexact, which loses Here; those that
   change only how it is drawn are left to the output (Phase 5.4). *)
PROCEDURE Attributes(VAR s: PicObjects.Spec);
  VAR k: INTEGER; v: Value; r: Ropes.Rope; p: PicObjects.Point; before: BOOLEAN;
    line: LONGINT;
BEGIN
  before := unknown; unknown := FALSE;
  LOOP
    k := tok.kind;
    IF IsSideOf() THEN  (* "left of A.x" *)
      Expr({}, v); PicObjects.AddLength(s, v.x)
    ELSIF (k = PicLexer.Height) OR (k = PicLexer.Width) OR (k = PicLexer.Radius)
      OR (k = PicLexer.Diameter) THEN
      Advance; Expr({}, v);
      IF k = PicLexer.Height THEN PicObjects.SetHeight(s, v.x)
      ELSIF k = PicLexer.Width THEN PicObjects.SetWidth(s, v.x)
      ELSIF k = PicLexer.Radius THEN PicObjects.SetRadius(s, v.x)
      ELSE PicObjects.SetRadius(s, v.x / 2)
      END
    ELSIF k = PicLexer.Thickness THEN
      Advance; Expr({}, v); PicObjects.SetThickness(s, v.x)
    ELSIF (k = PicLexer.XSlanted) OR (k = PicLexer.YSlanted) THEN
      Advance; Expr({}, v); PicObjects.SetSlant(s, k = PicLexer.YSlanted, v.x)
    ELSIF (k >= PicLexer.Up) & (k <= PicLexer.Right) THEN
      Advance;
      IF IsExprStart() THEN Expr({}, v); PicObjects.SetDirectionOf(s, Direction(k), TRUE, v.x)
      ELSE PicObjects.SetDirectionOf(s, Direction(k), FALSE, 0)
      END
    ELSIF k = PicLexer.Chop THEN
      Advance;
      IF IsExprStart() THEN Expr({}, v); PicObjects.AddChop(s, TRUE, v.x)
      ELSE PicObjects.AddChop(s, FALSE, 0)
      END
    ELSIF (k = PicLexer.Dotted) OR (k = PicLexer.Dashed) THEN
      Advance;
      IF IsExprStart() THEN Expr({}, v); PicObjects.SetDash(s, k = PicLexer.Dotted, TRUE, v.x)
      ELSE PicObjects.SetDash(s, k = PicLexer.Dotted, FALSE, 0)
      END
    ELSIF k = PicLexer.Fill THEN
      Advance;
      IF IsExprStart() THEN Expr({}, v); PicObjects.SetFill(s, TRUE, v.x)
      ELSE PicObjects.SetFill(s, FALSE, 0)
      END
    ELSIF (k = PicLexer.From) OR (k = PicLexer.To) OR (k = PicLexer.At) THEN
      Advance; Position(v); ToPoint(v, p);
      IF k = PicLexer.From THEN PicObjects.SetFrom(s, p)
      ELSIF k = PicLexer.To THEN PicObjects.SetTo(s, p)
      ELSE PicObjects.SetAt(s, p)
      END
    ELSIF k = PicLexer.With THEN With(s)
    ELSIF k = PicLexer.By THEN Advance; ExprPair(v); ToPoint(v, p); PicObjects.AddBy(s, p)
    ELSIF k = PicLexer.Then THEN Advance; PicObjects.Then(s)
    ELSIF k = PicLexer.Same THEN Advance; PicObjects.SetSame(s)
    ELSIF k = PicLexer.Cw THEN Advance; PicObjects.SetClockwise(s, TRUE)
    ELSIF k = PicLexer.Ccw THEN Advance; PicObjects.SetClockwise(s, FALSE)
    ELSIF k = PicLexer.Invis THEN Advance; s.invis := TRUE
    ELSIF k = PicLexer.RightArrow THEN Advance; PicObjects.AddHeads(s, {PicObjects.EndHead})
    ELSIF k = PicLexer.LeftArrow THEN Advance; PicObjects.AddHeads(s, {PicObjects.StartHead})
    ELSIF k = PicLexer.DoubleArrow THEN
      Advance; PicObjects.AddHeads(s, {PicObjects.StartHead, PicObjects.EndHead})
    ELSIF k = PicLexer.Ljust THEN Advance; PicObjects.Justify(s, PicObjects.LJust)
    ELSIF k = PicLexer.Rjust THEN Advance; PicObjects.Justify(s, PicObjects.RJust)
    ELSIF k = PicLexer.Above THEN Advance; PicObjects.Justify(s, PicObjects.Above)
    ELSIF k = PicLexer.Below THEN Advance; PicObjects.Justify(s, PicObjects.Below)
    ELSIF k = PicLexer.Aligned THEN Advance; s.aligned := TRUE
    ELSIF k = PicLexer.Solid THEN Advance
    ELSIF k = PicLexer.Color THEN Advance; Text(r); PicObjects.SetColour(s, r)
    ELSIF k = PicLexer.Outline THEN Advance; Text(r); PicObjects.SetOutline(s, r)
    ELSIF k = PicLexer.Shaded THEN Advance; Text(r); PicObjects.SetShade(s, r)
    ELSIF IsText() THEN
      line := PicLexer.MessageLine(); Text(r);
      PicObjects.AddString(s, r, PicInput.File(), line)
    ELSIF IsExprStart() THEN Expr({}, v); PicObjects.AddLength(s, v.x)
    ELSE EXIT
    END
  END;
  IF unknown THEN s.inexact := TRUE END;
  unknown := unknown OR before
END Attributes;

(* p := the place r names (RLabel) in the block o, as it is laid out
   inside; ok is whether it is there: if not, "object does not contain
   a place" names the first name not found. *)
PROCEDURE Resolve(o: PicObjects.Object; VAR r: Relative; VAR p: PicObjects.Point;
  VAR ok: BOOLEAN);
  VAR v: Value; l: PicObjects.Label; i: INTEGER;
BEGIN
  v.obj := o; v.x := 0; v.y := 0; ok := TRUE; i := 0;
  WHILE ok & (i < r.nn) DO
    l := PicObjects.FindIn(v.obj, r.names[i]);
    IF l = NIL THEN
      SemanticRope(Quoted("object does not contain a place ", r.names[i]));
      unknown := TRUE; ok := FALSE
    ELSIF l.obj # NIL THEN ObjectValue(l.obj, v)
    ELSE v.obj := NIL; v.x := l.p.x; v.y := l.p.y; IF ~l.known THEN unknown := TRUE END
    END;
    INC(i)
  END;
  IF ok & ~r.bare THEN CornerOf(r.c, v) END;
  p.x := v.x; p.y := v.y
END Resolve;

(* Whether r and r2 are the same bare path. *)
PROCEDURE SamePath(VAR r, r2: Relative): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  IF ~r.bare OR ~r2.bare OR (r.nn # r2.nn) THEN RETURN FALSE END;
  FOR i := 0 TO r.nn - 1 DO
    IF ~Ropes.Equal(r.names[i], r2.names[i]) THEN RETURN FALSE END
  END;
  RETURN TRUE
END SamePath;

(* One coordinate's point for "with (r, other)": the place r names in the
   block o, from its center c; a bare path is the center itself (a quirk
   of gpic's: GPIC-BUGS.md), unless the other is the same; a corner is
   o's. *)
PROCEDURE PairPart(o: PicObjects.Object; VAR r, other: Relative; c: PicObjects.Point;
  VAR p: PicObjects.Point; VAR ok: BOOLEAN);
BEGIN
  ok := TRUE;
  IF r.how # RLabel THEN PicObjects.Corner(o, r.c, p)
  ELSE
    Resolve(o, r, p, ok);
    IF r.bare & ~SamePath(r, other) THEN p := c END
  END;
  p.x := p.x - c.x; p.y := p.y - c.y
END PairPart;

(* If s's "with" names a place in a block ("with .A ..."), it is given as
   the point from o's center, o not placed yet; if o is not a block (or
   is NIL), that is an error. *)
PROCEDURE ResolveWith(VAR s: PicObjects.Spec; o: PicObjects.Object);
  VAR p, q, c: PicObjects.Point; ok: BOOLEAN; before: BOOLEAN;
BEGIN
  IF PicObjects.IsPathWith(s) THEN
    before := unknown; unknown := FALSE;
    c.x := 0; c.y := 0; IF o # NIL THEN PicObjects.Origin(o, c) END;
    IF ~paired THEN
      Resolve(o, withX, p, ok); p.x := p.x - c.x; p.y := p.y - c.y
    ELSE
      PairPart(o, withX, withY, c, p, ok);
      IF ok THEN PairPart(o, withY, withX, c, q, ok); p.y := q.y END
    END;
    IF ~ok THEN p.x := 0; p.y := 0 END;
    PicObjects.WithPoint(s, p);
    IF unknown THEN s.inexact := TRUE END;
    unknown := unknown OR before
  END
END ResolveWith;

(* As groff: a fill below 0 is reported, not counted, at the line where
   the statement ends, and the object is not filled. *)
PROCEDURE CheckFill(VAR s: PicObjects.Spec);
  VAR t: Ropes.Rope;
BEGIN
  IF s.fill & s.haveFillVal & (s.fillVal < 0) THEN
    PicFormat.General(t, s.fillVal, 6, FALSE);
    Uncounted(Ropes.Cat(Ropes.FromString("bad fill value "), t));
    s.fill := FALSE
  END
END CheckFill;

(* An object of the kind given: its attributes, then the object placed,
   if the picture is not given up; a label names it. A box both rounded
   and slanted is drawn rounded, as groff's, with a warning
   (decision 51). *)
PROCEDURE Object(VAR s: PicObjects.Spec);
  VAR o: PicObjects.Object; file: PicInput.Name; line: LONGINT;
BEGIN
  line := PicLexer.MessageLine();
  Attributes(s);
  IF ~quit THEN CheckFill(s); ResolveWith(s, NIL) END;
  IF ~quit THEN
    PicObjects.Make(s, o); boundObj := o;
    IF (s.kind = PicObjects.Box) & ((s.xslant # 0) OR (s.yslant # 0))
      & (o(PicObjects.Closed).rad > 0) THEN
      file := PicInput.File();
      PicIO.Warning(file^, line, "a box with rounded corners is not slanted")
    END
  END
END Object;

(* A "[ ]" block, after its "[": its statements, laid out in a scope of
   their own, then its attributes, and the block placed. *)
PROCEDURE Block;
  VAR state: PicObjects.State; sc: PicObjects.Scope; b: PicObjects.BlockObject;
    s: PicObjects.Spec; o: PicObjects.Object; open: Open;
BEGIN
  PicObjects.Save(state); PicExpr.Open; PicObjects.OpenBlock(sc);
  NEW(open); open.next := blocks; blocks := open;
  Statements(PicLexer.RBracket);
  blocks := open.next;
  PicObjects.CloseBlock(sc, b); PicExpr.Close; PicObjects.Restore(state);
  Expect(PicLexer.RBracket);
  PicObjects.Begin(s, PicObjects.Block); Attributes(s);
  IF ~quit THEN
    IF s.haveWid THEN b.wid := s.wid END;
    IF s.haveHt THEN b.ht := s.ht END;
    CheckFill(s); ResolveWith(s, b)
  END;
  IF ~quit THEN PicObjects.MakeBlock(s, b, o); boundObj := o END
END Block;

(* The kind of object a token box ... move names. *)
PROCEDURE Primitive(k: INTEGER; VAR s: PicObjects.Spec);
  VAR kind: INTEGER;
BEGIN
  CASE k OF
    PicLexer.Box: kind := PicObjects.Box
  | PicLexer.Circle: kind := PicObjects.Circle
  | PicLexer.Ellipse: kind := PicObjects.Ellipse
  | PicLexer.Polygon: kind := PicObjects.Polygon
  | PicLexer.Arc: kind := PicObjects.Arc
  | PicLexer.Line: kind := PicObjects.Line
  | PicLexer.Arrow: kind := PicObjects.Arrow
  | PicLexer.Spline: kind := PicObjects.Spline
  | PicLexer.Move: kind := PicObjects.Move
  END;
  PicObjects.Begin(s, kind)
END Primitive;

(* Commands *)

(* Whether tok starts an argument of print or command: "left" and
   "right" do, as the start of "left of ..." (gpic takes them so, and
   reports a syntax error after them otherwise). *)
PROCEDURE IsArgStart(): BOOLEAN;
BEGIN
  RETURN IsText() OR IsExprStart() OR (tok.kind = PicLexer.Left)
    OR (tok.kind = PicLexer.Right)
END IsArgStart;

(* One or more of TEXT, expr and position; an expr, not an any-expr:
   "TEXT == TEXT" only in parentheses. r := them, one after another, with
   nothing between: a number as %g writes it, a position as "x, y". *)
PROCEDURE PrintArgs(VAR r: Ropes.Rope);
  VAR v: Value; t: Ropes.Rope;
BEGIN
  r := empty;
  IF ~IsArgStart() THEN SyntaxError END;
  WHILE IsArgStart() DO
    IF IsText() THEN Text(t)
    ELSE
      Item({}, v); PicFormat.General(t, v.x, 6, FALSE);
      IF v.kind = KPos THEN
        r := Ropes.Cat(r, Ropes.Cat(t, Ropes.FromString(", ")));
        PicFormat.General(t, v.y, 6, FALSE)
      END
    END;
    r := Ropes.Cat(r, t)
  END
END PrintArgs;

(* After "define" or "undef": whether tok is a name. If it is not, it
   is reported and passed, and nothing more is read for the command: as
   gpic, the picture goes on after it ("define 3 box" draws a box). *)
PROCEDURE MacroName(): BOOLEAN;
  VAR file: PicInput.Name;
BEGIN
  AdvanceRaw;
  IF IsName(tok.kind) THEN RETURN TRUE END;
  IF ~quit THEN
    file := PicInput.File();
    PicIO.Error(file^, tok.line, "can only define variable or placename")
  END;
  Advance;
  RETURN FALSE
END MacroName;

(* "define name body". A body with no delimiter, or no closing one, is
   reported by the lexer alone, and ends the picture; the macro is not
   defined. *)
PROCEDURE Define;
  VAR name: Ropes.Rope; m: Macro;
BEGIN
  IF MacroName() THEN
    name := tok.text; AdvanceBody;
    IF tok.kind = PicLexer.Bad THEN Stop
    ELSE
      IF ~quit THEN
        NEW(m); m.body := tok.text; PicTables.Put(macros, name, m)
      END;
      ExpectBody
    END
  END
END Define;

(* "undef name". *)
PROCEDURE Undef;
BEGIN
  IF MacroName() THEN
    IF PicTables.Delete(macros, tok.text) THEN END;
    Advance
  END
END Undef;

(* Reads the file a "copy" names, name, into t[0 .. len-1]. One that
   cannot be opened is reported, as gpic reports it, at the line the
   input has reached, and not counted; one that cannot be read (a
   directory) is empty, with no message. *)
PROCEDURE ReadCopied(name: Ropes.Rope; VAR t: PicIO.Text; VAR len: LONGINT;
  VAR file: PicInput.Name): BOOLEAN;
  VAR n: ARRAY 4096 OF CHAR; why: ARRAY 64 OF CHAR;
BEGIN
  Ropes.ToString(name, n); file := PicInput.NewName(n);
  IF PicIO.TryReadFile(n, t, len, why) = PicIO.Unopened THEN
    Uncounted(Ropes.Cat(Quoted("can't open ", name), Ropes.FromString(why)));
    RETURN FALSE
  END;
  RETURN TRUE
END ReadCopied;

(* "copy FILENAME": the file's text is pushed as input, after the token
   that follows the command, with the file's name and its lines, as
   gpic reads it: with no new line after it but the one in it. Its
   ".PS", ".PE" and ".PF" lines are dropped, and its other lines that
   start with "." ignored, with a warning, as in a picture
   (PicFile.Copied). *)
PROCEDURE Insert(name: Ropes.Rope);
  VAR t: PicIO.Text; len, s, e, line: LONGINT; text: Ropes.Rope; file: PicInput.Name;
BEGIN
  IF ReadCopied(name, t, len, file) THEN
    text := NIL; s := 0; line := 1;
    WHILE s < len DO
      e := s; WHILE (e < len) & (t[e] # 0AX) DO INC(e) END;
      IF ~PicFile.Dropped(t^, s, e) & (e > s) THEN
        text := Ropes.Cat(text, Ropes.FromSubchars(t^, s, e - s))
      END;
      IF e < len THEN text := Ropes.AppendChar(text, 0AX) END;
      s := e + 1; INC(line)
    END;
    IF text # NIL THEN PicInput.PushCopied(text, file) END
  END
END Insert;

(* line's fields, split at spaces, into args[1 .. n]: those after the
   32nd are dropped. *)
PROCEDURE Fields(line: Ropes.Rope; VAR args: PicLexer.Args; VAR n: INTEGER);
  VAR i, j, len: LONGINT;
BEGIN
  n := 0; i := 0; len := Ropes.Length(line);
  LOOP
    WHILE (i < len) & (Ropes.Fetch(line, i) = " ") DO INC(i) END;
    IF i >= len THEN EXIT END;
    j := i; WHILE (j < len) & (Ropes.Fetch(line, j) # " ") DO INC(j) END;
    IF n < PicLexer.MaxArgs THEN INC(n); args[n] := Ropes.Substring(line, i, j - i) END;
    i := j
  END
END Fields;

(* Reads the next data line, and unless there is none, or its first
   field is the "until" word, pushes the body with the line's fields put
   in for $1, $2, ..., and a new line, to be run. *)
PROCEDURE (t: Thru) Next;
  VAR line: Ropes.Rope; have: BOOLEAN; args: PicLexer.Args; n: INTEGER; e: LONGINT;
BEGIN
  IF ~t.fromFile THEN have := PicInput.ReadLine(line)
  ELSE
    have := t.pos < t.len;
    IF have THEN
      e := Ropes.IndexChar(t.data, 0AX, t.pos);
      IF (e < 0) OR (e > t.len) THEN e := t.len END;
      line := Ropes.Substring(t.data, t.pos, e - t.pos); t.pos := e + 1
    END
  END;
  IF have THEN
    Fields(line, args, n);
    IF (t.until # NIL) & (n > 0) & Ropes.Equal(args[1], t.until) THEN have := FALSE END
  END;
  IF have THEN
    PicInput.PushBody(Ropes.AppendChar(PicLexer.Substitute(t.body, args, n), 0AX), t)
  END
END Next;

(* After a pass, the next, unless the picture is given up. *)
PROCEDURE (t: Thru) Ended*;
BEGIN
  IF ~quit THEN t.Next END
END Ended;

(* "copy" [FILENAME] ["thru" macro-or-body ["until" TEXT]]. As in gpic,
   what the command does is done once the token after it is read: the
   file is pushed as input (Insert), or the body run for each data
   line (Thru), the file's lines, or those that follow that token, to
   the end of the source it is in (the picture, a body or a macro's
   text), until a line whose first field is the "until" word, which is
   passed. *)
PROCEDURE Copy;
  VAR name, body, until: Ropes.Rope; file: BOOLEAN; e: PicTables.Entry; th: Thru;
    t: PicIO.Text; len: LONGINT; fileName: PicInput.Name;
BEGIN
  Advance;
  file := tok.kind = PicLexer.String;
  IF file THEN name := tok.text; Advance END;
  IF tok.kind # PicLexer.Thru THEN
    IF ~file THEN SyntaxError ELSIF ~quit THEN Insert(name) END;
    RETURN
  END;
  ASSERT(~haveAhead, peekedBody);
  PicLexer.ReadThru(tok, macros);
  IF tok.kind = PicLexer.Body THEN body := tok.text
  ELSIF IsName(tok.kind) THEN e := PicTables.Find(macros, tok.text); body := e(Macro).body
  ELSE SyntaxError; RETURN
  END;
  Advance; until := NIL;
  IF tok.kind = PicLexer.Until THEN  (* a string, not sprintf, as gpic *)
    Advance; until := tok.text; Expect(PicLexer.String)
  END;
  IF ~quit THEN
    NEW(th); th.body := PicLexer.Checked(body); th.until := until; th.fromFile := file; th.pos := 0;
    IF file THEN
      IF ~ReadCopied(name, t, len, fileName) THEN RETURN END;
      th.data := NIL; th.len := 0;
      IF len > 0 THEN th.data := Ropes.FromSubchars(t^, 0, len) END;
      th.len := Ropes.IndexChar(th.data, 0X, 0);
      IF th.len < 0 THEN th.len := Ropes.Length(th.data) END
    END;
    th.Next
  END
END Copy;

(* Whether a "for" loop goes round again, its variable now v. As
   groff 1.25 tests it, exactly, with no allowance for rounding: v must
   not have passed the end, on the side of it the start was on; if the
   start was the end, v must be the end. *)
PROCEDURE (l: Loop) Again(v: LONGREAL): BOOLEAN;
BEGIN
  RETURN ((l.from > l.to) OR (v <= l.to)) & ((l.from < l.to) OR (v >= l.to))
END Again;

(* At the end of a pass: unless the block the loop is in has been
   closed by its body, which is reported and ends it, as in gpic, the
   variable, found from the innermost scope out, is stepped and
   assigned in the innermost scope ("="), and if the loop goes round
   again its body is pushed again. Once the picture is given up, the
   loop ends. *)
PROCEDURE (l: Loop) Ended*;
  VAR b: Open; var: PicExpr.Variable; v: LONGREAL; file: PicInput.Name;
BEGIN
  b := blocks; WHILE (b # NIL) & (b # l.block) DO b := b.next END;
  IF b # l.block THEN
    file := PicInput.File();
    PicIO.ErrorUncounted(file^, PicLexer.MessageLine(),
      "body of 'for' terminated enclosing block")
  ELSIF ~quit THEN
    var := PicExpr.Find(l.name); ASSERT(var # NIL, loopVariable);
    IF l.times THEN v := var.value * l.by ELSE v := var.value + l.by END;
    PicEnv.Assign(l.name, v);
    IF l.Again(v) THEN PicInput.PushBody(l.body, l) END
  END
END Ended;

(* "for name = expr to expr [by [*] expr] do body". As in gpic, the
   variable is assigned once the three expressions are evaluated, and
   the loop not run at all if "by" goes away from the end, or if "by *"
   is not positive or the start is past the end. *)
PROCEDURE For;
  VAR name, body: Ropes.Rope; from, to, by: Value; times, run: BOOLEAN; l: Loop;
BEGIN
  Advance; name := tok.text; Expect(PicLexer.Variable); Expect(PicLexer.Assign);
  Expr({}, from); Expect(PicLexer.To); Expr({}, to);
  times := FALSE; by.x := 1;
  IF tok.kind = PicLexer.By THEN
    Advance; IF tok.kind = PicLexer.Star THEN times := TRUE; Advance END; Expr({}, by)
  END;
  IF tok.kind = PicLexer.Do THEN
    AdvanceBody; body := tok.text; ExpectBody;
    IF ~quit THEN
      PicEnv.Assign(name, from.x);
      IF times THEN run := (by.x > 0) & (from.x <= to.x)
      ELSE run := ~((by.x > 0) & (from.x > to.x) OR (by.x < 0) & (from.x < to.x))
      END;
      IF run THEN
        NEW(l); l.name := name; l.body := Ropes.AppendChar(body, 0AX);
        l.from := from.x; l.to := to.x; l.by := by.x; l.times := times; l.block := blocks;
        PicInput.PushBody(l.body, l)
      END
    END
  ELSE SyntaxError
  END
END For;

(* "if any-expr then body [else body]": the chosen body, if there is
   one, is run once the token after the command is read. *)
PROCEDURE If;
  VAR v: Value; yes, no: Ropes.Rope;
BEGIN
  Advance; AnyExpr({A}, v);
  IF tok.kind = PicLexer.Then THEN
    AdvanceBody; yes := tok.text; ExpectBody; no := NIL;
    IF tok.kind = PicLexer.Else THEN AdvanceBody; no := tok.text; ExpectBody END;
    IF ~quit THEN
      IF v.x # 0 THEN PicInput.PushBody(Ropes.AppendChar(yes, 0AX), NIL)
      ELSIF no # NIL THEN PicInput.PushBody(Ropes.AppendChar(no, 0AX), NIL)
      END
    END
  ELSE SyntaxError
  END
END If;

(* "reset", or "reset" and names: each is reset as it is reached; one
   that is not a built-in variable is reported, and the picture goes
   on. *)
PROCEDURE Reset;

  PROCEDURE One;
  BEGIN
    IF ~quit & ~PicEnv.Reset(tok.text) THEN
      Uncounted(Ropes.Cat(Quoted("", tok.text),
        Ropes.FromString(" is not a predefined variable")))
    END;
    Advance
  END One;

BEGIN
  Advance;
  IF tok.kind = PicLexer.Variable THEN
    One;
    LOOP
      IF tok.kind = PicLexer.Comma THEN
        Advance;
        IF tok.kind = PicLexer.Variable THEN One ELSE SyntaxError END
      ELSIF tok.kind = PicLexer.Variable THEN One
      ELSE EXIT
      END
    END
  ELSIF ~quit THEN PicEnv.ResetAll
  END
END Reset;

(* "name = expr" or "name := expr"; tok is name. ":=" changes the
   variable found from the innermost scope out, and there must be one;
   "=" is PicEnv.Assign. *)
PROCEDURE Assignment;
  VAR name: Ropes.Rope; v: Value; define: BOOLEAN; var: PicExpr.Variable;
BEGIN
  name := tok.text; Advance;
  IF (tok.kind = PicLexer.Assign) OR (tok.kind = PicLexer.ColonAssign) THEN
    define := tok.kind = PicLexer.Assign;
    Advance; AnyExpr({A}, v);
    IF ~quit THEN
      var := PicExpr.Find(name);
      IF define THEN PicEnv.Assign(name, v.x)
      ELSIF var # NIL THEN var.value := v.x
      ELSIF Exact() THEN
        SemanticRope(Ropes.Cat(Quoted("variable ", name), Ropes.FromString(" not defined")))
      ELSE PicExpr.Set(name, v.x)
      END
    END
  ELSE SyntaxError
  END
END Assignment;

(* "sh body": under -U (unsafe) the body is run by the shell, as it
   is written, once it is read; otherwise that is reported, as gpic
   reports it, and not counted. *)
PROCEDURE Sh;
BEGIN
  AdvanceBody;
  IF (tok.kind = PicLexer.Body) & ~quit THEN
    IF unsafe THEN PicIO.Shell(tok.text)
    ELSE
      Uncounted(Ropes.Cat(Quoted("unsafe to run command ", tok.text),
        Ropes.FromString("; ignoring")))
    END
  END;
  ExpectBody
END Sh;

(* "plot expr [TEXT] attributes": text, sprintf(TEXT, expr), with TEXT
   "%g" if it is not given, which gpic warns of, once the token after
   the command is read. *)
PROCEDURE Plot;
  VAR v: Value; line: LONGINT; fmt, r: Ropes.Rope; given: BOOLEAN;
    args: ARRAY 1 OF LONGREAL; result: INTEGER; bad: CHAR; msg: ARRAY 64 OF CHAR;
    s: PicObjects.Spec; file: PicInput.Name;
BEGIN
  Advance; Expr({}, v); line := PicLexer.MessageLine();
  given := IsText();
  IF given THEN Text(fmt) ELSE fmt := Ropes.FromString("%g") END;
  r := empty;
  IF ~quit THEN
    args[0] := v.x; result := PicSprintf.Sprintf(r, fmt, args, 1, bad);
    IF result # PicSprintf.Done THEN
      PicSprintf.Message(result, bad, msg); file := PicInput.File();
      PicIO.ErrorUncounted(file^, line, msg)
    END
  END;
  PicObjects.Begin(s, PicObjects.Text); PicObjects.AddString(s, r, PicInput.File(), line);
  Object(s);
  IF ~given & ~quit THEN
    file := PicInput.File();
    PicIO.Warning(file^, PicLexer.MessageLine(), "'plot' is deprecated; use 'sprintf' instead")
  END
END Plot;

PROCEDURE ^Command(VAR block: BOOLEAN);

(* A label on the command names Here, as it is after it, known unless
   Here is lost; or what is not known. *)
PROCEDURE BindHere;
BEGIN
  boundObj := NIL; boundP := PicObjects.here; boundKnown := ~PicObjects.lost
END BindHere;

PROCEDURE BindUnknown;
BEGIN
  boundObj := NIL; boundP.x := 0; boundP.y := 0; boundKnown := FALSE
END BindUnknown;

(* After "LABEL :" and any separators: a position or a command, and
   what the label names (boundObj ...): the object, or position, the
   position names, or what the command's label names, as gpic's: an
   object made, the first command in "{ }", or Here. *)
PROCEDURE Labelled(VAR block: BOOLEAN);
  VAR k: INTEGER; command, before: BOOLEAN; v: Value;
BEGIN
  k := tok.kind;
  IF k = PicLexer.Variable THEN
    command := (Peek() = PicLexer.Assign) OR (ahead.kind = PicLexer.ColonAssign)
  ELSIF k = PicLexer.Label THEN command := Peek() = PicLexer.Colon
  ELSIF (k = PicLexer.Left) OR (k = PicLexer.Right) THEN command := ~IsSidePlace()
  ELSE command := ~IsExprStart()
  END;
  IF command THEN Command(block)
  ELSE
    before := unknown; unknown := FALSE; Position(v);
    boundObj := v.obj; boundP.x := v.x; boundP.y := v.y; boundKnown := ~unknown;
    unknown := unknown OR before
  END
END Labelled;

(* One command; block is set when none of ";", a new line or a
   closing bracket need follow it ("{...}", define, undef). *)
PROCEDURE Command(VAR block: BOOLEAN);
  VAR k: INTEGER; v: Value; r, name: Ropes.Rope; s: PicObjects.Spec;
    state: PicObjects.State; line: LONGINT; name0: PicInput.Name;
BEGIN
  k := tok.kind; BindHere;
  IF (k >= PicLexer.Box) & (k <= PicLexer.Move) THEN Advance; Primitive(k, s); Object(s)
  ELSIF k = PicLexer.Plot THEN Plot
  ELSIF IsText() THEN
    line := PicLexer.MessageLine(); Text(r);
    PicObjects.Begin(s, PicObjects.Text); PicObjects.AddString(s, r, PicInput.File(), line);
    Object(s)
  ELSIF k = PicLexer.LBracket THEN Advance; Block
  ELSIF k = PicLexer.LBrace THEN
    Advance; PicObjects.Save(state); Statements(PicLexer.RBrace);
    Expect(PicLexer.RBrace); PicObjects.Restore(state); block := TRUE
  ELSIF k = PicLexer.Variable THEN Assignment
  ELSIF k = PicLexer.Label THEN
    name := tok.text; Advance; Expect(PicLexer.Colon);
    WHILE (tok.kind = PicLexer.Semicolon) OR (tok.kind = PicLexer.Newline) DO Advance END;
    Labelled(block);
    IF ~quit THEN PicObjects.SetLabel(name, boundObj, boundP, boundKnown) END
  ELSIF (k >= PicLexer.Up) & (k <= PicLexer.Right) THEN
    Advance; PicObjects.SetDirection(Direction(k))
  ELSIF k = PicLexer.Print THEN Advance; PrintArgs(r); IF ~quit THEN PicIO.Print(r) END
  ELSIF k = PicLexer.Command THEN
    Advance; PrintArgs(r); IF ~quit THEN PicObjects.AddCommand(r) END
  ELSIF k = PicLexer.Sh THEN Sh
  ELSIF k = PicLexer.Copy THEN Copy; BindUnknown
  ELSIF k = PicLexer.For THEN For  (* a label names Here, before the body *)
  ELSIF k = PicLexer.If THEN If
  ELSIF k = PicLexer.Reset THEN Reset
  ELSIF k = PicLexer.Define THEN Define; block := TRUE
  ELSIF k = PicLexer.Undef THEN Undef; block := TRUE
  ELSIF k = PicLexer.TroffLine THEN
    name0 := PicInput.File(); PicIO.Warning(name0^, tok.line, PicFile.DotWarning); Advance
  ELSIF k = PicLexer.Figname THEN
    Advance; Expect(PicLexer.Assign);
    IF IsName(tok.kind) THEN figname := tok.text; Advance ELSE SyntaxError END
  ELSE SyntaxError
  END
END Command;

(* Commands, each followed by ";" or a new line, up to closer. What a
   label on the first names is what a label on them all names. *)
PROCEDURE Statements(closer: INTEGER);
  VAR block, first: BOOLEAN; obj: PicObjects.Object; p: PicObjects.Point; known: BOOLEAN;
BEGIN
  first := TRUE; obj := boundObj; p := boundP; known := boundKnown;
  LOOP
    WHILE (tok.kind = PicLexer.Newline) OR (tok.kind = PicLexer.Semicolon) DO Advance END;
    IF (tok.kind = closer) OR (tok.kind = PicLexer.EOF) THEN
      IF first & (closer # PicLexer.EOF) & (tok.kind = closer) THEN SyntaxError END;
      EXIT
    END;
    block := FALSE; Command(block);
    IF first THEN obj := boundObj; p := boundP; known := boundKnown; first := FALSE END;
    IF ~(block OR (tok.kind = PicLexer.Newline) OR (tok.kind = PicLexer.Semicolon)
      OR (tok.kind = closer) OR (tok.kind = PicLexer.EOF) & (closer = PicLexer.EOF)) THEN
      SyntaxError
    END
  END;
  IF (closer # PicLexer.EOF) & (tok.kind = PicLexer.EOF) THEN SyntaxError END;
  boundObj := obj; boundP := p; boundKnown := known
END Statements;

(* Recognises the picture that is PicInput's only source. *)
PROCEDURE Parse*;
BEGIN
  quit := FALSE; haveAhead := FALSE; unknown := FALSE; figname := NIL; blocks := NIL;
  PicExpr.CloseAll; PicObjects.Start; Advance; Statements(PicLexer.EOF)
END Parse;

BEGIN
  macros := PicTables.New(NIL); quit := FALSE; haveAhead := FALSE; figname := NIL;
  unknown := FALSE; unsafe := FALSE; blocks := NIL; empty := Ropes.FromString("")
END PicParser.
