MODULE PicLexerTest;
(* Tests of PicInput and PicLexer. Each case lexes a text, in which "@"
   stands for a new line, and compares the tokens with what groff 1.25's
   pic makes of it (run as a black box, 2026-11-27; docs/dialect-notes.md).
   As the parser will, the test reads a body after "then", "else", "do",
   "sh" and "thru", and after the name that follows "define".

   A token is shown as its kind's name, with what was written in
   parentheses where that differs; a number's or an ordinal's value
   after "="; a string's or a body's text in brackets; a corner's sub
   after "/". "nl" is a new line. *)

IMPORT Out, Strings, Ropes, PicFormat, PicInput, PicLexer;

VAR
  failures: INTEGER;
  name: PicInput.Name;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE WriteRope(r: Ropes.Rope);
  VAR i: LONGINT;
BEGIN
  FOR i := 0 TO Ropes.Length(r) - 1 DO Out.Char(Ropes.Fetch(r, i)) END
END WriteRope;

(* Adds r to s, a new line shown as "@". *)
PROCEDURE Add(VAR s: Ropes.Rope; r: Ropes.Rope);
  VAR i: LONGINT; ch: CHAR;
BEGIN
  FOR i := 0 TO Ropes.Length(r) - 1 DO
    ch := Ropes.Fetch(r, i);
    IF ch = 0AX THEN ch := "@" END;
    s := Ropes.AppendChar(s, ch)
  END
END Add;

PROCEDURE Str(VAR r: Ropes.Rope; s: ARRAY OF CHAR);
BEGIN
  r := Ropes.Cat(r, Ropes.FromString(s))
END Str;

(* The text s, "@" made a new line. *)
PROCEDURE Text(s: ARRAY OF CHAR): Ropes.Rope;
  VAR r: Ropes.Rope; i: INTEGER;
BEGIN
  r := Ropes.FromString(""); i := 0;
  WHILE s[i] # 0X DO
    IF s[i] = "@" THEN r := Ropes.AppendChar(r, 0AX) ELSE r := Ropes.AppendChar(r, s[i]) END;
    INC(i)
  END;
  RETURN r
END Text;

PROCEDURE Show(VAR r: Ropes.Rope; VAR t: PicLexer.Token);
  VAR kind: ARRAY 24 OF CHAR; v: Ropes.Rope;
BEGIN
  IF t.kind = PicLexer.Newline THEN Str(r, "nl"); RETURN END;
  PicLexer.KindName(t.kind, kind); Str(r, kind);
  IF ~Ropes.EqualString(t.src, kind) THEN
    Str(r, "("); Add(r, PicLexer.Shown(t)); Str(r, ")")
  END;
  CASE t.kind OF
    PicLexer.Number, PicLexer.Ordinal:
      PicFormat.General(v, t.value, 6, FALSE); Str(r, "="); r := Ropes.Cat(r, v)
  | PicLexer.String, PicLexer.Body:
      Str(r, "["); Add(r, t.text); Str(r, "]")
  | PicLexer.Corner:
      PicFormat.General(v, t.sub, 6, FALSE); Str(r, "/"); r := Ropes.Cat(r, v)
  ELSE
  END
END Show;

(* The tokens of text, shown, and the line the last ends in. *)
PROCEDURE Lex(text: Ropes.Rope; VAR r: Ropes.Rope; VAR line: LONGINT);
  VAR t: PicLexer.Token; body: BOOLEAN;
BEGIN
  (* after a blank, so that a "." first is not a troff line *)
  PicInput.Clear; PicInput.Push(Ropes.Cat(Text(" "), text), name, 1);
  r := Ropes.FromString(""); body := FALSE;
  LOOP
    IF body THEN PicLexer.ReadBody(t); body := FALSE ELSE PicLexer.Next(t) END;
    IF t.kind = PicLexer.EOF THEN EXIT END;
    IF Ropes.Length(r) > 0 THEN Str(r, " ") END;
    Show(r, t);
    CASE t.kind OF
      PicLexer.Then, PicLexer.Else, PicLexer.Do, PicLexer.Sh, PicLexer.Thru:
        body := TRUE
    | PicLexer.Define:
        PicLexer.Next(t); Str(r, " "); Show(r, t); body := TRUE
    ELSE
    END;
    line := t.line
  END;
  line := t.line
END Lex;

PROCEDURE CaseRope(label: ARRAY OF CHAR; text: Ropes.Rope; want: ARRAY OF CHAR);
  VAR r: Ropes.Rope; line: LONGINT; s: ARRAY 256 OF CHAR;
BEGIN
  Lex(text, r, line);
  s := "["; Strings.Append(label, s); Strings.Append("] ", s); Strings.Append(want, s);
  Report(Ropes.EqualString(r, want), s);
  IF ~Ropes.EqualString(r, want) THEN Out.String("     got "); WriteRope(r); Out.Ln END
END CaseRope;

(* text gives the tokens want. *)
PROCEDURE Case(text, want: ARRAY OF CHAR);
BEGIN
  CaseRope(text, Text(text), want)
END Case;

(* text ends at line line (the line its end is in, counting from 1). *)
PROCEDURE Lines(text: ARRAY OF CHAR; line: LONGINT);
  VAR r: Ropes.Rope; got: LONGINT; s: ARRAY 128 OF CHAR; n: ARRAY 16 OF CHAR;
BEGIN
  Lex(Text(text), r, got);
  s := "["; Strings.Append(text, s); Strings.Append("] ends at line ", s);
  n[0] := CHR(ORD("0") + line); n[1] := 0X; Strings.Append(n, s);  (* line < 10 *)
  Report(got = line, s)
END Lines;

PROCEDURE Nul;
  VAR r: Ropes.Rope;
BEGIN
  (* groff stops reading the picture at a NUL *)
  r := Text("print 1"); r := Ropes.AppendChar(r, 0X);
  r := Ropes.Cat(r, Text(" 2@print 3"));
  CaseRope("print 1 NUL 2@print 3", r, "print number(1)=1")
END Nul;

(* text is one number, which reads as want, written with 17 digits: as
   groff reads it, digit by digit, not rounded to the nearest. *)
PROCEDURE Digits(text, want: ARRAY OF CHAR);
  VAR t: PicLexer.Token; v: Ropes.Rope; s: ARRAY 128 OF CHAR;
BEGIN
  PicInput.Clear; PicInput.Push(Ropes.Cat(Text(" "), Text(text)), name, 1);
  PicLexer.Next(t); PicFormat.General(v, t.value, 17, FALSE);
  s := "["; Strings.Append(text, s); Strings.Append("] reads as ", s); Strings.Append(want, s);
  Report((t.kind = PicLexer.Number) & Ropes.EqualString(v, want), s);
  IF ~Ropes.EqualString(v, want) THEN Out.String("     got "); WriteRope(v); Out.Ln END
END Digits;

PROCEDURE Sources;
  VAR t: PicLexer.Token; r: Ropes.Rope;
BEGIN
  (* a source pushed on top is read first, and its tokens end with it *)
  PicInput.Clear;
  PicInput.Push(Text("x y"), name, 1);
  PicInput.Push(Text("ab"), name, 7);
  r := Ropes.FromString("");
  REPEAT
    PicLexer.Next(t);
    IF t.kind # PicLexer.EOF THEN Show(r, t); Str(r, " ") END
  UNTIL t.kind = PicLexer.EOF;
  Report(Ropes.EqualString(r, "variable(ab) variable(x) variable(y) "),
    "two sources: ab, then x y")
END Sources;

BEGIN
  failures := 0; name := PicInput.NewName("t");

  (* numbers *)
  Case("1 2.5 .5 5. 1.e3", "number(1)=1 number(2.5)=2.5 number(.5)=0.5 number(5.)=5 number(1.e3)=1000");
  Case("1e2 1E+2 1e-2 2.50", "number(1e2)=100 number(1E+2)=100 number(1e-2)=0.01 number(2.50)=2.5");
  Case("1e", "number(1)=1 variable(e)");
  Case("1e+", "number(1)=1 variable(e) +");
  Case("1.2.3", "number(1.2)=1.2 number(.3)=0.3");
  Case("0x10", "number(0)=0 variable(x10)");
  Case("1e400", "number(1e400)=inf");
  Digits("0.3", "0.30000000000000004"); Digits(".7", "0.70000000000000007");
  Digits(".85", "0.85000000000000009"); Digits("2.675", "2.6749999999999998");
  Digits(".3e22", "3.0000000000000005e+21"); Digits("0.1", "0.10000000000000001");
  Case("12345678901234567890", "number(12345678901234567890)=1.23457e+19");
  Case("2i 2I 2ix 2 i", "number(2i)=2 number(2I)=2 number(2i)=2 variable(x) number(2)=2 variable(i)");
  Case("1.x 1.5.x", "number(1.)=1 variable(x) number(1.5)=1.5 .x");
  (* ordinals *)
  Case("1st 2nd 3rd 4th 2st 1rd", "ordinal(1st)=1 ordinal(2nd)=2 ordinal(3rd)=3 ordinal(4th)=4 ordinal(2st)=2 ordinal(1rd)=1");
  Case("1stbox 1stx", "ordinal(1st)=1 box ordinal(1st)=1 variable(x)");
  Case("2 nd 1.5th 1e0th 2ind", "number(2)=2 variable(nd) number(1.5)=1.5 variable(th) number(1e0)=1 variable(th) number(2i)=2 variable(nd)");
  Case("'th 'thing ' th `", "'th 'th variable(ing) char(') variable(th) `");
  (* names *)
  Case("abc a_1 Abc A_2 _", "variable(abc) variable(a_1) label(Abc) label(A_2) char(_)");
  Case("th st here x y n e v mid vertex bot centre", "variable(th) variable(st) variable(here) variable(x) variable(y) variable(n) variable(e) variable(v) variable(mid) variable(vertex) variable(bot) variable(centre)");
  Case("Here here HERE Box", "Here variable(here) label(HERE) label(Box)");
  Case("ht height wid width rad radius diam diameter", "ht ht(height) wid wid(width) rad rad(radius) diam diam(diameter)");
  Case("thick thickness invis invisible fill filled", "thick thick(thickness) invis invis(invisible) fill fill(filled)");
  Case("colour color coloured colored outline outlined", "colour colour(color) colour(coloured) colour(colored) outline outline(outlined)");
  Case("box circle ellipse polygon arc line arrow spline move plot", "box circle ellipse polygon arc line arrow spline move plot");
  Case("up down left right from to at with by", "up down left right from to at with by");
  Case("dotted dashed chop solid xslanted yslanted shaded", "dotted dashed chop solid xslanted yslanted shaded");
  Case("same cw ccw ljust rjust above below aligned", "same cw ccw ljust rjust above below aligned");
  Case("of the way between and last", "of the way between and last");
  Case("sprintf print command copy until for if reset undef figname", "sprintf print command copy until for if reset undef figname");
  Case("sin cos atan2 log exp sqrt max min int rand srand", "sin cos atan2 log exp sqrt max min int rand srand");
  Case("first text nth is", "variable(first) variable(text) variable(nth) variable(is)");
  (* words that are keywords only before "of", "left" or "right" *)
  Case("north of south of east of west of", "north of south of east of west of");
  Case("top of bottom of start of end of center of", "top of bottom of start of end of center of");
  Case("north ofx top x center", "variable(north) variable(ofx) variable(top) variable(x) variable(center)");
  Case("north \@of", "north of");
  Case("north@of", "variable(north) nl of");
  Case("upper left lower right upper leftx lower", "upper left lower right variable(upper) variable(leftx) variable(lower)");
  (* after "." *)
  Case(".n .ne .nw .s .se .sw .e .w .c .center", "corner(.n)/0 corner(.ne)/1 corner(.nw)/7 corner(.s)/4 corner(.se)/3 corner(.sw)/5 corner(.e)/2 corner(.w)/6 corner(.c)/8 corner(.center)/8");
  Case(".t .top .b .bot .bottom .l .left .r .right .start .end", "corner(.t)/0 corner(.top)/0 corner(.b)/4 corner(.bot)/4 corner(.bottom)/4 corner(.l)/6 corner(.left)/6 corner(.r)/2 corner(.right)/2 corner(.start)/9 corner(.end)/10");
  Case(".x .y .ht .height .wid .width .rad", ".x .y .ht .ht(.height) .wid .wid(.width) .rad");
  Case(".nx .cente .widt .radius .north", "corner(.n)/0 variable(x) corner(.c)/8 variable(ente) .wid variable(t) .rad variable(ius) corner(.n)/0 variable(orth)");
  Case(".st .en .bott .heightt .wid2", "corner(.s)/4 variable(t) corner(.e)/2 variable(n) corner(.bot)/4 variable(t) .ht(.height) variable(t) .wid number(2)=2");
  Case(".hei .diam .h", ". variable(hei) . diam . variable(h)");
  Case(".v .ve .ver .vert .verte .vertex .vertexx", ".vertex(.v) .vertex(.v) .vertex(.v) .vertex(.ver) .vertex(.ver) .vertex .vertex variable(x)");
  Case(".vex .v4", ".vertex(.v) variable(x) .vertex(.v) number(4)=4");
  Case(".mid .midp .midpoint .midpointx", ".mid .mid .mid(.midpoint) .mid(.midpoint) variable(x)");
  Case(".m .mi .mix .mB", ". . . variable(x) . label(B)");
  Case("A.B A.5 A . n", "label(A) . label(B) label(A) number(.5)=0.5 label(A) . variable(n)");
  Case("x.x", "variable(x) .x");
  (* a "." after a new line, even a "\" one, starts a troff line *)
  Case("box@.ft B@box", "box nl troff line(.ft B) nl box");
  Case("box \@.5", "box troff line(.5)");
  Case("box@ .5", "box nl number(.5)=0.5");
  (* strings *)
  Case('"abc" "a\"b" "a\b"', 'string("abc")[abc] string("a\"b")[a"b] string("a\b")[a\b]');
  Case('"a\\" b"', 'string("a\\" b")[a\" b]');
  Case('"a # b"', 'string("a # b")[a # b]');
  Case('"ab@c', 'string("ab)[ab] variable(c)');
  Case('"ab\@c', 'string("ab\)[ab\] variable(c)');
  Case('"ab', 'string("ab)[ab]');
  (* comments, blanks and continuations *)
  Case("a # b c@d", "variable(a) nl variable(d)");
  Case("a # b \@d", "variable(a) nl variable(d)");
  Case("pri\@nt", "variable(pri) variable(nt)");
  Case("a \ b", "variable(a) char(\) variable(b)");
  Case("a@\tex line@b", "variable(a) nl char(\) variable(tex) line nl variable(b)");
  Case("a\@\b", "variable(a) char(\) variable(b)");
  (* operators *)
  Case("+ - * / % ^ < > <= >= == != && || ! = :=", "+ - * / % ^ < > <= >= == != && || ! = :=");
  Case("-> <- <-> 1<-2", "-> <- <-> number(1)=1 <- number(2)=2");
  Case(", ; : ( ) [ ] [] { }", ", ; : ( ) [ ] [ ] { }");
  Case("& | ~ +=", "char(&) char(|) char(~) + =");
  (* bodies *)
  Case("if 1 then { print 1 } else {x}", "if number(1)=1 then body({ print 1 })[ print 1 ] else body({x})[x]");
  Case("do@@ {a}", "do body({a})[a]");
  Case("then {a {b} c} d", "then body({a {b} c})[a {b} c] variable(d)");
  Case('then {a "}" b}', 'then body({a "}" b})[a "}" b]');
  Case('then {a "\"}" b}', 'then body({a "\"}" b})[a "\"}" b]');
  Case("then {a # } b", "then body({a # })[a # ] variable(b)");
  Case("then X a X b", "then body(X a X)[ a ] variable(b)");
  Case("then {a@b}", "then body({a)[a@b]");
  Case("define m { a $1 }", "define variable(m) body({ a $1 })[ a $1 ]");
  Case("sh % date % x", "sh body(% date %)[ date ] variable(x)");
  Case("then { print 1@print 2@", "then bad({ print 1)");
  Case("then \@{a}", "then bad(\)");
  Case("then@", "then bad(then)");
  (* lines *)
  Lines("a", 1);
  Lines("a@", 2);
  Lines("a@b@c", 3);
  Lines("a \@b", 2);
  Lines("then {@@}", 3);
  Nul;
  Sources;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END PicLexerTest.
