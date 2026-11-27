MODULE PicParser;
(* PicParser: recognises a picture, by recursive descent over
   PicLexer's tokens, as groff 1.25's pic parses it, and reports the
   first syntax error as gpic does:

     syntax error before 'X'        (X the token as written)
     syntax error before newline
     syntax error at end of picture

   each followed by "giving up on this picture". It builds nothing yet.
   The grammar it follows, with each ambiguity settled by running groff,
   is docs/grammar.md.

   Bodies (after "then", "else", "do", "sh", "thru" and a macro's name)
   are read whole and not parsed: groff parses them only when it runs
   them. Macros are not expanded yet (Phase 7.2): define and undef are
   followed, and at the first use of a defined macro the rest of the
   picture is not checked. Nor is the rest of a picture after "copy
   thru" with no file, whose data lines follow it (Phase 7.3). *)

IMPORT Ropes, PicIO, PicInput, PicLexer, PicTables;

CONST
  (* What an expression, or a position, turned out to be *)
  KScalar = 0; KPos = 1; KText = 2;  (* KText: TEXT == TEXT *)

  (* The context an expression is in, a SET of: *)
  P = 0;  (* a position may be here: "<" after an expression starts
             "expr < position, position >" *)
  A = 1;  (* an any-expr: "TEXT == TEXT" may be here *)
  Q = 2;  (* an expr-pair: "(expr, expr)" may be here *)

  peekedBody = 103;  (* ASSERT: a body was to be read after a peek *)

TYPE
  Macro = POINTER TO MacroDesc;
  MacroDesc = RECORD (PicTables.EntryDesc) END;

VAR
  tok, ahead: PicLexer.Token;  (* the next token, and the one after *)
  haveAhead: BOOLEAN;          (* whether ahead has been read *)
  quit: BOOLEAN;               (* whether the picture is given up *)
  macros: PicTables.Table;     (* the macros defined, by name *)

(* Tokens *)

(* Gives up on the picture, saying nothing: tok becomes EOF, and so
   does every token after it. *)
PROCEDURE Stop;
BEGIN
  quit := TRUE; haveAhead := FALSE; tok.kind := PicLexer.EOF
END Stop;

(* Reports a syntax error before tok, unless the picture is given up
   already, and gives up on it. *)
PROCEDURE SyntaxError;
  VAR name: PicInput.Name; msg: Ropes.Rope;
BEGIN
  IF ~quit THEN
    name := PicInput.File();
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
    PicIO.ErrorRope(name^, tok.line, msg);
    PicIO.Error(name^, tok.line, "giving up on this picture")
  END;
  Stop
END SyntaxError;

PROCEDURE IsName(kind: INTEGER): BOOLEAN;
BEGIN
  RETURN (kind = PicLexer.Variable) OR (kind = PicLexer.Label)
END IsName;

(* Moves to the next token, without looking for a macro's use. *)
PROCEDURE AdvanceRaw;
BEGIN
  IF quit THEN tok.kind := PicLexer.EOF
  ELSIF haveAhead THEN tok := ahead; haveAhead := FALSE
  ELSE PicLexer.Next(tok)
  END
END AdvanceRaw;

(* Moves to the next token; stops at a macro's use. *)
PROCEDURE Advance;
BEGIN
  AdvanceRaw;
  IF IsName(tok.kind) & (PicTables.Find(macros, tok.text) # NIL) THEN Stop END
END Advance;

(* The kind of the token after tok. *)
PROCEDURE Peek(): INTEGER;
BEGIN
  IF quit THEN RETURN PicLexer.EOF END;
  IF ~haveAhead THEN PicLexer.Next(ahead); haveAhead := TRUE END;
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

(* TEXT: a string, or sprintf("format", expr, ...). *)
PROCEDURE ^Expr(ctx: SET): INTEGER;
PROCEDURE ^AnyExpr(ctx: SET): INTEGER;
PROCEDURE ^Position;
PROCEDURE ^Item(ctx: SET): INTEGER;
PROCEDURE ^Statements(closer: INTEGER);

PROCEDURE Text;
  VAR k: INTEGER;
BEGIN
  IF tok.kind = PicLexer.String THEN Advance
  ELSIF tok.kind = PicLexer.Sprintf THEN
    Advance; Expect(PicLexer.LParen); Expect(PicLexer.String);
    WHILE tok.kind = PicLexer.Comma DO Advance; k := Expr({}) END;
    Expect(PicLexer.RParen)
  ELSE SyntaxError
  END
END Text;

(* Places *)

(* An object type, after an ordinal or "last". *)
PROCEDURE ObjectType;
BEGIN
  IF (tok.kind >= PicLexer.Box) & (tok.kind <= PicLexer.Spline)
    OR (tok.kind = PicLexer.String) THEN
    Advance
  ELSIF tok.kind = PicLexer.LBracket THEN
    Advance; Expect(PicLexer.RBracket)
  ELSE SyntaxError
  END
END ObjectType;

(* LABEL or an nth primitive, then ". LABEL" any number of times. *)
PROCEDURE LabelRef;
  VAR k: INTEGER;
BEGIN
  IF tok.kind = PicLexer.Label THEN Advance
  ELSIF (tok.kind = PicLexer.Ordinal) OR (tok.kind = PicLexer.Last)
    OR (tok.kind = PicLexer.Backquote) THEN
    IF tok.kind = PicLexer.Ordinal THEN Advance
    ELSIF tok.kind = PicLexer.Backquote THEN
      Advance; k := AnyExpr({A}); Expect(PicLexer.Th)
    END;
    IF tok.kind = PicLexer.Last THEN Advance END;
    ObjectType
  ELSE SyntaxError
  END;
  WHILE tok.kind = PicLexer.Dot DO Advance; Expect(PicLexer.Label) END
END LabelRef;

(* ".v expr", ".v `expr'", ".mid expr", ".mid `expr'". *)
PROCEDURE RefPoint;
  VAR k: INTEGER;
BEGIN
  Advance;
  IF tok.kind = PicLexer.Backquote THEN
    Advance; k := Expr({});
    IF (tok.kind = PicLexer.Char) & Ropes.EqualString(tok.src, "'") THEN Advance
    ELSE SyntaxError
    END
  ELSE k := Expr({})
  END
END RefPoint;

(* "upper left", "lower right", ... *)
PROCEDURE UpperLower;
BEGIN
  Advance;
  IF (tok.kind = PicLexer.Left) OR (tok.kind = PicLexer.Right) THEN Advance
  ELSE SyntaxError
  END
END UpperLower;

(* A corner or reference point after a label, if there is one. *)
PROCEDURE Suffix;
BEGIN
  IF tok.kind = PicLexer.Corner THEN Advance
  ELSIF (tok.kind = PicLexer.DotVertex) OR (tok.kind = PicLexer.DotMid) THEN RefPoint
  ELSIF (tok.kind = PicLexer.Upper) OR (tok.kind = PicLexer.Lower) THEN UpperLower
  END
END Suffix;

(* A place; tok starts one (IsPlaceStart or IsSideOf). *)
PROCEDURE Place;
  VAR k: INTEGER;
BEGIN
  k := tok.kind;
  IF IsLabelStart() THEN LabelRef; Suffix
  ELSIF k = PicLexer.Corner THEN
    Advance; IF tok.kind = PicLexer.Of THEN Advance END; LabelRef
  ELSIF (k = PicLexer.DotVertex) OR (k = PicLexer.DotMid) THEN
    RefPoint; Expect(PicLexer.Of); LabelRef
  ELSIF (k = PicLexer.Upper) OR (k = PicLexer.Lower) THEN
    UpperLower; IF tok.kind = PicLexer.Of THEN Advance END; LabelRef
  ELSIF k = PicLexer.Here THEN Advance
  ELSE (* north ... center, left, right: before "of" *)
    Advance; Expect(PicLexer.Of); LabelRef
  END
END Place;

(* Expressions *)

(* func1(any-expr), func2(any-expr, any-expr), rand([any-expr]). *)
PROCEDURE Function(): INTEGER;
  VAR f, k: INTEGER;
BEGIN
  f := tok.kind; Advance; Expect(PicLexer.LParen);
  IF (f # PicLexer.Rand) OR (tok.kind # PicLexer.RParen) THEN
    k := AnyExpr({A});
    IF (f = PicLexer.Atan2) OR (f = PicLexer.Max) OR (f = PicLexer.Min) THEN
      Expect(PicLexer.Comma); k := AnyExpr({A})
    END
  END;
  Expect(PicLexer.RParen);
  RETURN KScalar
END Function;

(* "(" ... ")". Where a position may be, it holds a position, an
   any-expr or "(position, position)"; else an any-expr, or, where
   ctx has Q, an expr-pair. *)
PROCEDURE Paren(ctx: SET): INTEGER;
  VAR k: INTEGER;
BEGIN
  Advance;
  IF P IN ctx THEN
    k := Item({P, A});
    IF (k = KPos) & (tok.kind = PicLexer.Comma) THEN
      Advance; IF Item({P, A}) # KPos THEN SyntaxError END
    END
  ELSE
    k := AnyExpr(ctx * {Q} + {A});
    IF (Q IN ctx) & (k = KScalar) & (tok.kind = PicLexer.Comma) THEN
      Advance; k := Expr({}); k := KPos
    END
  END;
  Expect(PicLexer.RParen);
  IF k = KText THEN k := KScalar END;
  RETURN k
END Paren;

(* TEXT == TEXT, or TEXT != TEXT. *)
PROCEDURE TextCompare(): INTEGER;
BEGIN
  Text;
  IF (tok.kind = PicLexer.EqEq) OR (tok.kind = PicLexer.NotEq) THEN
    Advance; IF IsText() THEN Text ELSE SyntaxError END
  ELSE SyntaxError
  END;
  RETURN KText
END TextCompare;

PROCEDURE Primary(ctx: SET): INTEGER;
  VAR k: INTEGER;
BEGIN
  k := tok.kind;
  IF (k = PicLexer.Number) OR (k = PicLexer.Variable) THEN Advance; RETURN KScalar
  ELSIF k = PicLexer.LParen THEN RETURN Paren(ctx)
  ELSIF (k >= PicLexer.Sin) & (k <= PicLexer.Srand) THEN RETURN Function()
  ELSIF IsText() & (A IN ctx) THEN RETURN TextCompare()
  ELSIF IsPlaceStart() OR (k = PicLexer.Left) OR (k = PicLexer.Right) THEN
    Place;  (* in an expression, "left" can only start "left of" *)
    IF (tok.kind >= PicLexer.DotX) & (tok.kind <= PicLexer.DotRad) THEN
      Advance; RETURN KScalar
    ELSIF P IN ctx THEN RETURN KPos
    END
  END;
  SyntaxError; RETURN KScalar
END Primary;

(* primary [^ unary]: "^" is right-associative, and binds tighter than
   unary minus. *)
PROCEDURE ^Unary(ctx: SET): INTEGER;

PROCEDURE Power(ctx: SET): INTEGER;
  VAR k: INTEGER;
BEGIN
  k := Primary(ctx);
  IF (k = KScalar) & (tok.kind = PicLexer.Caret) THEN Advance; k := Unary({}) END;
  RETURN k
END Power;

PROCEDURE Unary(ctx: SET): INTEGER;
  VAR k: INTEGER;
BEGIN
  IF tok.kind = PicLexer.Minus THEN Advance; k := Unary({}); RETURN KScalar
  ELSIF tok.kind = PicLexer.Not THEN Advance; k := Unary(ctx * {A}); RETURN KScalar
  END;
  RETURN Power(ctx)
END Unary;

PROCEDURE Mul(ctx: SET): INTEGER;
  VAR k, r: INTEGER;
BEGIN
  k := Unary(ctx);
  IF k = KScalar THEN
    WHILE (tok.kind = PicLexer.Star) OR (tok.kind = PicLexer.Slash)
      OR (tok.kind = PicLexer.Percent) DO
      Advance; r := Unary({})
    END
  END;
  RETURN k
END Mul;

PROCEDURE Add(ctx: SET): INTEGER;
  VAR k, r: INTEGER;
BEGIN
  k := Mul(ctx);
  IF k = KScalar THEN
    WHILE (tok.kind = PicLexer.Plus) OR (tok.kind = PicLexer.Minus) DO
      Advance; r := Mul({})
    END
  END;
  RETURN k
END Add;

(* Where a position may be, "<" does not compare: it is left for Item,
   as the start of "expr < position, position >". *)
PROCEDURE Rel(ctx: SET): INTEGER;
  VAR k, r: INTEGER;
BEGIN
  k := Add(ctx);
  IF k = KScalar THEN
    WHILE (tok.kind = PicLexer.Lt) & ~(P IN ctx) OR (tok.kind = PicLexer.Gt)
      OR (tok.kind = PicLexer.Le) OR (tok.kind = PicLexer.Ge) DO
      Advance; r := Add({})
    END
  END;
  RETURN k
END Rel;

PROCEDURE Eq(ctx: SET): INTEGER;
  VAR k, r: INTEGER;
BEGIN
  k := Rel(ctx);
  IF k # KPos THEN
    WHILE (tok.kind = PicLexer.EqEq) OR (tok.kind = PicLexer.NotEq) DO
      Advance; r := Rel(ctx * {A}); k := KScalar
    END
  END;
  RETURN k
END Eq;

PROCEDURE And(ctx: SET): INTEGER;
  VAR k, r: INTEGER;
BEGIN
  k := Eq(ctx);
  IF k # KPos THEN
    WHILE tok.kind = PicLexer.AndAnd DO Advance; r := Eq(ctx * {A}); k := KScalar END
  END;
  RETURN k
END And;

PROCEDURE Or(ctx: SET): INTEGER;
  VAR k, r: INTEGER;
BEGIN
  k := And(ctx);
  IF k # KPos THEN
    WHILE tok.kind = PicLexer.OrOr DO Advance; r := And(ctx * {A}); k := KScalar END
  END;
  RETURN k
END Or;

(* An expression, or, where ctx allows, a position or a text
   comparison; ctx is passed down the leftmost operand only. *)
PROCEDURE AnyExpr(ctx: SET): INTEGER;
BEGIN
  RETURN Or(ctx)
END AnyExpr;

PROCEDURE Expr(ctx: SET): INTEGER;
BEGIN
  RETURN Or(ctx - {A})
END Expr;

(* expr, expr; or (expr-pair). *)
PROCEDURE ExprPair;
  VAR k: INTEGER;
BEGIN
  k := Expr({Q});
  IF k = KScalar THEN Expect(PicLexer.Comma); k := Expr({})
  ELSIF k # KPos THEN SyntaxError
  END
END ExprPair;

(* An expression or a position, where a position may be: after an
   expression, "," makes an expr-pair, and "between", "of the way
   between" and "<" a position between two others; after a position,
   "+" or "-" and an expr-pair. *)
PROCEDURE Item(ctx: SET): INTEGER;
  VAR k: INTEGER;
BEGIN
  k := AnyExpr(ctx + {P});
  IF k = KScalar THEN
    IF tok.kind = PicLexer.Comma THEN
      Advance; k := Expr({}); k := KPos
    ELSIF tok.kind = PicLexer.Between THEN
      Advance; Position; Expect(PicLexer.And); Position; k := KPos
    ELSIF tok.kind = PicLexer.Of THEN
      Advance; Expect(PicLexer.The); Expect(PicLexer.Way); Expect(PicLexer.Between);
      Position; Expect(PicLexer.And); Position; k := KPos
    ELSIF tok.kind = PicLexer.Lt THEN
      Advance; Position; Expect(PicLexer.Comma); Position; Expect(PicLexer.Gt);
      k := KPos
    END
  END;
  IF k = KPos THEN
    WHILE (tok.kind = PicLexer.Plus) OR (tok.kind = PicLexer.Minus) DO
      Advance; ExprPair
    END
  END;
  RETURN k
END Item;

PROCEDURE Position;
BEGIN
  IF Item({}) # KPos THEN SyntaxError END
END Position;

(* Attributes *)

(* After a place given to "with": "+" or "-" and an expr-pair. *)
PROCEDURE PositionRest;
BEGIN
  WHILE (tok.kind = PicLexer.Plus) OR (tok.kind = PicLexer.Minus) DO
    Advance; ExprPair
  END
END PositionRest;

(* ". LABEL [. LABEL ...] [corner]", or a corner. *)
PROCEDURE RelativePath;
BEGIN
  IF tok.kind = PicLexer.Dot THEN
    Advance; Expect(PicLexer.Label);
    WHILE tok.kind = PicLexer.Dot DO Advance; Expect(PicLexer.Label) END;
    Suffix
  ELSIF tok.kind = PicLexer.Corner THEN Advance
  ELSIF (tok.kind = PicLexer.DotVertex) OR (tok.kind = PicLexer.DotMid) THEN RefPoint
  ELSIF (tok.kind = PicLexer.Upper) OR (tok.kind = PicLexer.Lower) THEN UpperLower
  ELSIF (tok.kind = PicLexer.Left) OR (tok.kind = PicLexer.Right) THEN Advance
  ELSE SyntaxError
  END
END RelativePath;

(* "with" path, or "with" position. A corner followed by "of" or a
   label is a place. *)
PROCEDURE With;
  VAR k: INTEGER;
BEGIN
  Advance; k := tok.kind;
  IF (k = PicLexer.Corner) OR (k = PicLexer.DotVertex) OR (k = PicLexer.DotMid)
    OR (k = PicLexer.Upper) OR (k = PicLexer.Lower) THEN
    RelativePath;
    IF (tok.kind = PicLexer.Of) OR IsLabelStart() THEN
      IF tok.kind = PicLexer.Of THEN Advance END;
      LabelRef; PositionRest
    END
  ELSIF k = PicLexer.Dot THEN RelativePath
  ELSIF (k = PicLexer.Left) OR (k = PicLexer.Right) THEN
    IF Peek() = PicLexer.Of THEN Position ELSE Advance END
  ELSIF (k = PicLexer.LParen) & ((Peek() = PicLexer.Corner) OR (ahead.kind = PicLexer.Dot)) THEN
    Advance; RelativePath; Expect(PicLexer.Comma); RelativePath; Expect(PicLexer.RParen)
  ELSE Position
  END
END With;

PROCEDURE Attributes;
  VAR k: INTEGER;
BEGIN
  LOOP
    k := tok.kind;
    IF IsSideOf() THEN k := Expr({})  (* "left of A.x" *)
    ELSIF (k = PicLexer.Height) OR (k = PicLexer.Width) OR (k = PicLexer.Radius)
      OR (k = PicLexer.Diameter) OR (k = PicLexer.Thickness)
      OR (k = PicLexer.XSlanted) OR (k = PicLexer.YSlanted) THEN
      Advance; k := Expr({})
    ELSIF (k >= PicLexer.Up) & (k <= PicLexer.Right) OR (k = PicLexer.Dotted)
      OR (k = PicLexer.Dashed) OR (k = PicLexer.Chop) OR (k = PicLexer.Fill) THEN
      Advance; IF IsExprStart() THEN k := Expr({}) END
    ELSIF (k = PicLexer.From) OR (k = PicLexer.To) OR (k = PicLexer.At) THEN
      Advance; Position
    ELSIF k = PicLexer.With THEN With
    ELSIF k = PicLexer.By THEN Advance; ExprPair
    ELSIF (k = PicLexer.Then) OR (k = PicLexer.Invis) OR (k = PicLexer.Solid)
      OR (k >= PicLexer.Same) & (k <= PicLexer.Aligned)
      OR (k >= PicLexer.RightArrow) & (k <= PicLexer.DoubleArrow) THEN
      Advance
    ELSIF (k = PicLexer.Color) OR (k = PicLexer.Outline) OR (k = PicLexer.Shaded) THEN
      Advance; Text
    ELSIF IsText() THEN Text
    ELSIF IsExprStart() THEN k := Expr({})
    ELSE EXIT
    END
  END
END Attributes;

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
   "TEXT == TEXT" only in parentheses. *)
PROCEDURE PrintArgs;
  VAR k: INTEGER;
BEGIN
  IF ~IsArgStart() THEN SyntaxError END;
  WHILE IsArgStart() DO
    IF IsText() THEN Text ELSE k := Item({}) END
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
      IF ~quit & (PicTables.Find(macros, name) = NIL) THEN
        NEW(m); PicTables.Put(macros, name, m)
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

(* "copy" [FILENAME] ["thru" macro-or-body ["until" TEXT]]. *)
PROCEDURE Copy;
  VAR file: BOOLEAN;
BEGIN
  Advance;
  file := tok.kind = PicLexer.String;
  IF file THEN Advance; IF tok.kind # PicLexer.Thru THEN RETURN END END;
  IF tok.kind # PicLexer.Thru THEN SyntaxError; RETURN END;
  ASSERT(~haveAhead, peekedBody);
  PicLexer.ReadThru(tok, macros);
  IF (tok.kind = PicLexer.Body) OR IsName(tok.kind) THEN AdvanceRaw ELSE SyntaxError END;
  IF tok.kind = PicLexer.Until THEN Advance; Text END;
  IF ~file THEN Stop END  (* the data lines follow: Phase 7.3 *)
END Copy;

PROCEDURE For;
  VAR k: INTEGER;
BEGIN
  Advance; Expect(PicLexer.Variable); Expect(PicLexer.Assign);
  k := Expr({}); Expect(PicLexer.To); k := Expr({});
  IF tok.kind = PicLexer.By THEN
    Advance; IF tok.kind = PicLexer.Star THEN Advance END; k := Expr({})
  END;
  IF tok.kind = PicLexer.Do THEN AdvanceBody; ExpectBody ELSE SyntaxError END
END For;

PROCEDURE If;
  VAR k: INTEGER;
BEGIN
  Advance; k := AnyExpr({A});
  IF tok.kind = PicLexer.Then THEN
    AdvanceBody; ExpectBody;
    IF tok.kind = PicLexer.Else THEN AdvanceBody; ExpectBody END
  ELSE SyntaxError
  END
END If;

PROCEDURE Reset;
BEGIN
  Advance;
  IF tok.kind = PicLexer.Variable THEN
    Advance;
    LOOP
      IF tok.kind = PicLexer.Comma THEN Advance; Expect(PicLexer.Variable)
      ELSIF tok.kind = PicLexer.Variable THEN Advance
      ELSE EXIT
      END
    END
  END
END Reset;

PROCEDURE ^Command(VAR block: BOOLEAN);

(* After "LABEL :" and any separators: a position or a command. *)
PROCEDURE Labelled(VAR block: BOOLEAN);
  VAR k: INTEGER; command: BOOLEAN;
BEGIN
  k := tok.kind;
  IF k = PicLexer.Variable THEN
    command := (Peek() = PicLexer.Assign) OR (ahead.kind = PicLexer.ColonAssign)
  ELSIF k = PicLexer.Label THEN command := Peek() = PicLexer.Colon
  ELSIF (k = PicLexer.Left) OR (k = PicLexer.Right) THEN command := ~IsSideOf()
  ELSE command := ~IsExprStart()
  END;
  IF command THEN Command(block) ELSE Position END
END Labelled;

(* One command; block is set when none of ";", a new line or a
   closing bracket need follow it ("{...}", define, undef). *)
PROCEDURE Command(VAR block: BOOLEAN);
  VAR k: INTEGER;
BEGIN
  k := tok.kind;
  IF (k >= PicLexer.Box) & (k <= PicLexer.Move) THEN Advance; Attributes
  ELSIF k = PicLexer.Plot THEN Advance; k := Expr({}); Text; Attributes
  ELSIF IsText() THEN Text; Attributes
  ELSIF k = PicLexer.LBracket THEN
    Advance; Statements(PicLexer.RBracket); Expect(PicLexer.RBracket); Attributes
  ELSIF k = PicLexer.LBrace THEN
    Advance; Statements(PicLexer.RBrace); Expect(PicLexer.RBrace); block := TRUE
  ELSIF k = PicLexer.Variable THEN
    Advance;
    IF (tok.kind = PicLexer.Assign) OR (tok.kind = PicLexer.ColonAssign) THEN
      Advance; k := AnyExpr({A})
    ELSE SyntaxError
    END
  ELSIF k = PicLexer.Label THEN
    Advance; Expect(PicLexer.Colon);
    WHILE (tok.kind = PicLexer.Semicolon) OR (tok.kind = PicLexer.Newline) DO Advance END;
    Labelled(block)
  ELSIF (k >= PicLexer.Up) & (k <= PicLexer.Right) THEN Advance
  ELSIF (k = PicLexer.Print) OR (k = PicLexer.Command) THEN Advance; PrintArgs
  ELSIF k = PicLexer.Sh THEN AdvanceBody; ExpectBody
  ELSIF k = PicLexer.Copy THEN Copy
  ELSIF k = PicLexer.For THEN For
  ELSIF k = PicLexer.If THEN If
  ELSIF k = PicLexer.Reset THEN Reset
  ELSIF k = PicLexer.Define THEN Define; block := TRUE
  ELSIF k = PicLexer.Undef THEN Undef; block := TRUE
  ELSIF k = PicLexer.Figname THEN
    Advance; Expect(PicLexer.Assign);
    IF IsName(tok.kind) THEN Advance ELSE SyntaxError END
  ELSIF k = PicLexer.TexLine THEN Advance
  ELSE SyntaxError
  END
END Command;

(* Commands, each followed by ";" or a new line, up to closer. *)
PROCEDURE Statements(closer: INTEGER);
  VAR block: BOOLEAN;
BEGIN
  LOOP
    WHILE (tok.kind = PicLexer.Newline) OR (tok.kind = PicLexer.Semicolon) DO Advance END;
    IF (tok.kind = closer) OR (tok.kind = PicLexer.EOF) THEN EXIT END;
    block := FALSE; Command(block);
    IF ~(block OR (tok.kind = PicLexer.Newline) OR (tok.kind = PicLexer.Semicolon)
      OR (tok.kind = closer) OR (tok.kind = PicLexer.EOF) & (closer = PicLexer.EOF)) THEN
      SyntaxError
    END
  END;
  IF (closer # PicLexer.EOF) & (tok.kind = PicLexer.EOF) THEN SyntaxError END
END Statements;

(* Recognises the picture that is PicInput's only source. *)
PROCEDURE Parse*;
BEGIN
  quit := FALSE; haveAhead := FALSE;
  Advance; Statements(PicLexer.EOF)
END Parse;

BEGIN
  macros := PicTables.New(NIL); quit := FALSE; haveAhead := FALSE
END PicParser.
