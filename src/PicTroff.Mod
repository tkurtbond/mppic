MODULE PicTroff;
(* PicTroff: --troff-text (decision 6), a string's troff escapes written
   as TeX, for pictures made for troff.

   Without --troff-text a string goes to TeX as it is. With it, the
   string is read as troff reads it (groff 1.25's troff, run as a black
   box) and written as TeX: for MetaPost's btex ... etex, plain TeX with
   Computer Modern, or for MetaFun's textext, ConTeXt. Each string starts
   in the default font and size: troff carries a change on to the next
   string, and past the picture, but mppic does not.

   - Fonts, \fX, \f(XY, \f[NAME]: R, I, B and BI (and 1 to 4) change
     the style and keep the family; a font of one of groff's families
     (T, N, P and BM serif, H, HN and A sans, C typewriter, and CW and
     ZCMI) changes both; P and \f[] go back to the previous font. The
     symbol fonts (S, SS, ZD, ZDR, EURO) change nothing, and any other
     name is warned of as troff does, "cannot select font 'X'".
   - Sizes, \sN, \s+N, \s-N, \s(NN, \s[N], \s'N': troff's size n (10 the
     default) is n/10 of the text's size (decision 42); \s0 goes back to
     the previous size.
   - Special characters, \(xx, \[name] and \C'name': the common ones,
     below; any other is warned of as troff does, "special character
     'xx' not defined".
   - \\, \e and \E are a backslash, \- a minus, "\ " and \~ a space,
     \0 a digit's width of space, \| and \^ a sixth and a twelfth of an
     em, \/ an italic correction, \t a space; \&, \), \c, \%, \:, \,,
     \{, \}, \p and \a are dropped, and \# drops the rest of the string.
   - The other escapes troff knows, which draw, move or interpolate, are
     dropped with their arguments, with a warning in mppic's words; an
     escape troff does not know is warned of as troff does, "ignoring
     escape character before 'q'", and the character kept.
   - TeX's special characters are written so that TeX prints them
     (decision 43).

   A font or size change is a group of its own: it closes the group the
   last opened, if any, and opens one that sets the size, family and
   style, so that nothing need be restored. In ConTeXt a size is
   \switchtobodyfont[\the\dimexpr\bodyfontsize*S/10000\relax], S the
   size in thousandths of a point, and a family and style \rm, \ss or
   \tt and \tf, \it, \bf or \bi; a special character that is not ASCII
   is {\char N}, which ConTeXt does not expand when it reads the graphic
   (it expands \# to # before TeX reads the string). In plain TeX a font
   is \font\mppicf=cmr10 at Npt\mppicf, from cmr10, cmti10, cmbx10,
   cmbxti10, cmss10, cmssi10, cmssbx10, cmtt10 and cmitt10; <, > and |,
   which cmr10 prints as other characters, are written in maths. *)

IMPORT Ropes, PicIO;

CONST
  MaxChars = 224;     (* the most special characters in the table *)
  NormalSize = 10000; (* troff's default size, 10 points, in thousandths *)

  (* families *)
  Document = 0; Serif = 1; Sans = 2; Typewriter = 3;
  (* styles: R, I, B, BI *)
  Roman = 0; Italic = 1; Bold = 2; BoldItalic = 3;

TYPE
  Font = RECORD family, style: INTEGER END;

VAR
  charNames: ARRAY MaxChars OF ARRAY 4 OF CHAR;
  plainForms: ARRAY MaxChars OF ARRAY 72 OF CHAR;
  contextForms: ARRAY MaxChars OF ARRAY 24 OF CHAR;
  nChars: INTEGER;

  (* the string being translated, and where *)
  src: Ropes.Rope;
  srcLen, pos: LONGINT;
  metafun: BOOLEAN;
  file: POINTER TO ARRAY OF CHAR;
  line: LONGINT;
  out: Ropes.Rope;

  (* the state *)
  font, prevFont: Font;
  size, prevSize: LONGINT;
  changed, inGroup: BOOLEAN;

(* Output *)

PROCEDURE Add(s: ARRAY OF CHAR);
BEGIN
  out := Ropes.Cat(out, Ropes.FromString(s))
END Add;

PROCEDURE AddChar(ch: CHAR);
BEGIN
  out := Ropes.AppendChar(out, ch)
END AddChar;

PROCEDURE AddInt(n: LONGINT);
BEGIN
  IF n >= 10 THEN AddInt(n DIV 10) END;
  AddChar(CHR(ORD("0") + n MOD 10))
END AddInt;

(* The size s, in thousandths of a point, in points: 12, 10.5. *)
PROCEDURE AddSize(s: LONGINT);
  VAR f: LONGINT;
BEGIN
  AddInt(s DIV 1000); f := s MOD 1000;
  IF f # 0 THEN
    AddChar(".");
    WHILE f # 0 DO AddChar(CHR(ORD("0") + f DIV 100)); f := f MOD 100 * 10 END
  END
END AddSize;

(* {\char n}, for ConTeXt. *)
PROCEDURE AddCode(n: LONGINT);
BEGIN
  Add("{\char"); AddInt(n); AddChar("}")
END AddCode;

(* The plain TeX font for f at the current size. *)
PROCEDURE PlainFont(f: Font);
BEGIN
  Add("\font\mppicf=");
  IF f.family = Sans THEN
    CASE f.style OF
      Roman: Add("cmss10") | Italic: Add("cmssi10") | Bold, BoldItalic: Add("cmssbx10")
    END
  ELSIF f.family = Typewriter THEN
    IF f.style IN {Italic, BoldItalic} THEN Add("cmitt10") ELSE Add("cmtt10") END
  ELSE
    CASE f.style OF
      Roman: Add("cmr10") | Italic: Add("cmti10") | Bold: Add("cmbx10")
    | BoldItalic: Add("cmbxti10")
    END
  END;
  Add(" at "); AddSize(size); Add("pt\mppicf ")
END PlainFont;

(* Before text is written: a change of font or size since the last
   closes the open group and opens one with the font and size. *)
PROCEDURE Settle;
BEGIN
  IF changed THEN
    changed := FALSE;
    IF inGroup THEN AddChar("}"); inGroup := FALSE END;
    IF (size # NormalSize) OR (font.family # Document) OR (font.style # Roman) THEN
      AddChar("{"); inGroup := TRUE;
      IF ~metafun THEN PlainFont(font)
      ELSE
        IF size # NormalSize THEN
          Add("\switchtobodyfont[\the\dimexpr\bodyfontsize*"); AddInt(size);
          Add("/10000\relax]")
        END;
        CASE font.family OF
          Document:
        | Serif: Add("\rm ")
        | Sans: Add("\ss ")
        | Typewriter: Add("\tt ")
        END;
        CASE font.style OF
          Roman: IF font.family # Document THEN Add("\tf ") END
        | Italic: Add("\it ")
        | Bold: Add("\bf ")
        | BoldItalic: Add("\bi ")
        END
      END
    END
  END
END Settle;

(* Writes s, TeX, in plain TeX, or c in ConTeXt. *)
PROCEDURE Put(s, c: ARRAY OF CHAR);
BEGIN
  Settle;
  IF metafun THEN Add(c) ELSE Add(s) END
END Put;

(* Writes the character ch as TeX prints it. *)
PROCEDURE PutChar(ch: CHAR);
BEGIN
  Settle;
  CASE ch OF
    "#", "$", "%", "&", "_", "{", "}", "~", "^", "\":
    IF metafun THEN AddCode(ORD(ch))
    ELSIF ch = "{" THEN Add("$\{$")
    ELSIF ch = "}" THEN Add("$\}$")
    ELSIF ch = "~" THEN Add("\~{}")
    ELSIF ch = "^" THEN Add("\^{}")
    ELSIF ch = "\" THEN Add("$\backslash$")
    ELSE AddChar("\"); AddChar(ch)
    END
  | "<", ">", "|":
    IF metafun THEN AddChar(ch) ELSE AddChar("$"); AddChar(ch); AddChar("$") END
  ELSE AddChar(ch)
  END
END PutChar;

(* Messages *)

PROCEDURE Warn(a, b, c: ARRAY OF CHAR);
  VAR r: Ropes.Rope;
BEGIN
  r := Ropes.Cat(Ropes.Cat(Ropes.FromString(a), Ropes.FromString(b)), Ropes.FromString(c));
  PicIO.WarningRope(file^, line, r)
END Warn;

PROCEDURE WarnRope(a: ARRAY OF CHAR; b: Ropes.Rope; c: ARRAY OF CHAR);
BEGIN
  PicIO.WarningRope(file^, line,
    Ropes.Cat(Ropes.Cat(Ropes.FromString(a), b), Ropes.FromString(c)))
END WarnRope;

(* Reading *)

PROCEDURE Next(): CHAR;
  VAR ch: CHAR;
BEGIN
  IF pos < srcLen THEN ch := Ropes.Fetch(src, pos); INC(pos) ELSE ch := 0X END;
  RETURN ch
END Next;

PROCEDURE AtEnd(): BOOLEAN;
BEGIN
  RETURN pos >= srcLen
END AtEnd;

(* name := the characters up to the delimiter delim, which is passed. *)
PROCEDURE Until(delim: CHAR; VAR name: Ropes.Rope);
  VAR start: LONGINT;
BEGIN
  start := pos;
  WHILE (pos < srcLen) & (Ropes.Fetch(src, pos) # delim) DO INC(pos) END;
  name := Ropes.Substring(src, start, pos - start);
  IF pos < srcLen THEN INC(pos) END
END Until;

(* r := the next two characters, or those there are. *)
PROCEDURE Two(VAR r: Ropes.Rope);
  VAR n: LONGINT;
BEGIN
  n := srcLen - pos; IF n > 2 THEN n := 2 END;
  r := Ropes.Substring(src, pos, n); INC(pos, n)
END Two;

(* A name, as troff's escapes take it: X, (XY or [NAME]. *)
PROCEDURE Name(VAR name: Ropes.Rope);
  VAR ch: CHAR;
BEGIN
  IF AtEnd() THEN name := NIL
  ELSE
    ch := Next();
    IF ch = "(" THEN
      Two(name)
    ELSIF ch = "[" THEN Until("]", name)
    ELSE name := Ropes.FromChar(ch)
    END
  END
END Name;

(* A delimited argument: 'arg', the delimiter any character. *)
PROCEDURE Delimited;
  VAR arg: Ropes.Rope; ch: CHAR;
BEGIN
  IF ~AtEnd() THEN ch := Next(); Until(ch, arg) END
END Delimited;

(* Fonts *)

(* \f: the font named name. R, I, B and BI (and 1 to 4) are styles of
   the document's family, as in troff, where they are styles of the
   current family, which \f does not change: \f(CB then \fR is Times
   Roman, not Courier. P, or an empty name, is the previous font. *)
PROCEDURE SelectFont(name: Ropes.Rope);
  VAR f, t: Font; n: LONGINT; fam: Ropes.Rope; ok: BOOLEAN;
BEGIN
  f := font; ok := TRUE; n := Ropes.Length(name);
  IF (n = 0) OR Ropes.EqualString(name, "P") THEN
    t := font; font := prevFont; prevFont := t; changed := TRUE; RETURN
  ELSIF Ropes.EqualString(name, "R") OR Ropes.EqualString(name, "1") THEN f.family := Document; f.style := Roman
  ELSIF Ropes.EqualString(name, "I") OR Ropes.EqualString(name, "2") THEN f.family := Document; f.style := Italic
  ELSIF Ropes.EqualString(name, "B") OR Ropes.EqualString(name, "3") THEN f.family := Document; f.style := Bold
  ELSIF Ropes.EqualString(name, "BI") OR Ropes.EqualString(name, "4") THEN f.family := Document; f.style := BoldItalic
  ELSIF Ropes.EqualString(name, "CW") THEN f.family := Typewriter; f.style := Roman
  ELSIF Ropes.EqualString(name, "ZCMI") THEN f.family := Serif; f.style := Italic
  ELSIF Ropes.EqualString(name, "S") OR Ropes.EqualString(name, "SS")
     OR Ropes.EqualString(name, "ZD") OR Ropes.EqualString(name, "ZDR")
     OR Ropes.EqualString(name, "EURO") THEN
    (* a symbol font: the text font stays *)
  ELSE
    (* a family and a style *)
    IF (n > 2) & (Ropes.Fetch(name, n - 2) = "B") & (Ropes.Fetch(name, n - 1) = "I") THEN
      f.style := BoldItalic; fam := Ropes.Substring(name, 0, n - 2)
    ELSIF n > 1 THEN
      CASE Ropes.Fetch(name, n - 1) OF
        "R": f.style := Roman | "I": f.style := Italic | "B": f.style := Bold
      ELSE ok := FALSE
      END;
      fam := Ropes.Substring(name, 0, n - 1)
    ELSE ok := FALSE
    END;
    IF ~ok THEN
    ELSIF Ropes.EqualString(fam, "T") OR Ropes.EqualString(fam, "N")
       OR Ropes.EqualString(fam, "P") OR Ropes.EqualString(fam, "BM") THEN f.family := Serif
    ELSIF Ropes.EqualString(fam, "H") OR Ropes.EqualString(fam, "HN")
       OR Ropes.EqualString(fam, "A") THEN f.family := Sans
    ELSIF Ropes.EqualString(fam, "C") THEN f.family := Typewriter
    ELSE ok := FALSE
    END
  END;
  IF ok THEN prevFont := font; font := f; changed := TRUE
  ELSE WarnRope("cannot select font '", name, "'")
  END
END SelectFont;

(* Sizes *)

(* n := the number in r, in thousandths, with sign its sign ("+", "-"
   or 0X); FALSE, with bad the character that is not part of one, or
   0X if r ends too soon. *)
PROCEDURE Number(r: Ropes.Rope; VAR n: LONGINT; VAR sign, bad: CHAR): BOOLEAN;
  VAR i, len, scale: LONGINT; ch: CHAR; point: BOOLEAN;
BEGIN
  len := Ropes.Length(r); i := 0; n := 0; sign := 0X; point := FALSE; scale := 1000;
  IF (len > 0) & ((Ropes.Fetch(r, 0) = "+") OR (Ropes.Fetch(r, 0) = "-")) THEN
    sign := Ropes.Fetch(r, 0); i := 1
  END;
  IF i = len THEN bad := 0X; RETURN FALSE END;
  WHILE i < len DO
    ch := Ropes.Fetch(r, i);
    IF (ch >= "0") & (ch <= "9") THEN
      IF ~point THEN
        IF n < 1000000 THEN n := n * 10 + (ORD(ch) - ORD("0")) * 1000 END
      ELSIF scale > 1 THEN scale := scale DIV 10; n := n + (ORD(ch) - ORD("0")) * scale
      END
    ELSIF (ch = ".") & ~point THEN point := TRUE
    ELSE bad := ch; RETURN FALSE
    END;
    INC(i)
  END;
  RETURN TRUE
END Number;

(* An error in a size: a, then the character ch quoted as troff quotes
   it ('x', but "'"), then b. *)
PROCEDURE SizeError(a: ARRAY OF CHAR; ch: CHAR; b: ARRAY OF CHAR);
  VAR q: CHAR;
BEGIN
  IF ch = "'" THEN q := '"' ELSE q := "'" END;
  PicIO.ErrorRopeUncounted(file^, line, Ropes.Cat(Ropes.Cat(Ropes.Cat(Ropes.Cat(
    Ropes.FromString(a), Ropes.FromChar(q)), Ropes.FromChar(ch)),
    Ropes.FromChar(q)), Ropes.FromString(b)))
END SizeError;

(* \s, after the s: \sN (N two digits if the first is 1 to 3), \s(NN,
   \s[N] or \sxNx with x any other character, each with a sign before
   it or, but for \sN, in it (\s(+NN). As troff, a bad size is an error, and
   changes nothing. *)
PROCEDURE SetSize;
  VAR sign, ch, bad, delim: CHAR; arg: Ropes.Rope; n, s, t: LONGINT;
BEGIN
  sign := 0X; delim := 0X;
  IF ~AtEnd() & ((Ropes.Fetch(src, pos) = "+") OR (Ropes.Fetch(src, pos) = "-")) THEN
    sign := Next()
  END;
  IF AtEnd() THEN RETURN END;
  ch := Next();
  IF ch = "(" THEN
    IF (sign = 0X) & ~AtEnd()
       & ((Ropes.Fetch(src, pos) = "+") OR (Ropes.Fetch(src, pos) = "-")) THEN
      sign := Next()
    END;
    Two(arg);
    IF Ropes.Length(arg) < 2 THEN RETURN END;
    IF ~((Ropes.Fetch(arg, 0) >= "0") & (Ropes.Fetch(arg, 0) <= "9")) THEN
      SizeError("expected valid digit in type size escape sequence, got ",
        Ropes.Fetch(arg, 0), ""); RETURN
    ELSIF ~((Ropes.Fetch(arg, 1) >= "0") & (Ropes.Fetch(arg, 1) <= "9")) THEN
      SizeError("expected valid digit in type size escape sequence, got ",
        Ropes.Fetch(arg, 1), ""); RETURN
    END
  ELSIF (ch >= "0") & (ch <= "9") THEN
    arg := Ropes.FromChar(ch);
    IF (sign = 0X) & (ch >= "1") & (ch <= "3") & ~AtEnd()
       & (Ropes.Fetch(src, pos) >= "0") & (Ropes.Fetch(src, pos) <= "9") THEN
      arg := Ropes.AppendChar(arg, Next())
    END
  ELSE
    IF ch = "[" THEN delim := "]" ELSE delim := ch END;
    Until(delim, arg)
  END;
  IF sign # 0X THEN arg := Ropes.Cat(Ropes.FromChar(sign), arg) END;
  IF ~Number(arg, n, sign, bad) THEN
    IF bad = 0X THEN bad := delim END;
    SizeError("numeric expression containing character ", bad, " is invalid");
    RETURN
  END;
  IF (sign = 0X) & (n = 0) THEN s := prevSize
  ELSIF sign = "+" THEN s := size + n
  ELSIF sign = "-" THEN s := size - n
  ELSE s := n
  END;
  IF s < 1000 THEN s := 1000 END;
  t := size; size := s; prevSize := t; changed := TRUE
END SetSize;

(* Special characters *)

PROCEDURE Special(name: Ropes.Rope);
  VAR lo, hi, mid, c: INTEGER;
BEGIN
  lo := 0; hi := nChars - 1;
  WHILE lo <= hi DO
    mid := (lo + hi) DIV 2; c := Ropes.CompareString(name, charNames[mid]);
    IF c = 0 THEN Put(plainForms[mid], contextForms[mid]); RETURN
    ELSIF c < 0 THEN hi := mid - 1
    ELSE lo := mid + 1
    END
  END;
  WarnRope("special character '", name, "' not defined")
END Special;

(* Escapes *)

PROCEDURE NotTranslated(ch: CHAR);
  VAR s: ARRAY 2 OF CHAR;
BEGIN
  s[0] := ch; s[1] := 0X;
  Warn("escape '\", s, "' is not translated; ignored")
END NotTranslated;

(* The escape after a backslash. *)
PROCEDURE Escape;
  VAR ch: CHAR; name: Ropes.Rope; s: ARRAY 2 OF CHAR;
BEGIN
  IF AtEnd() THEN RETURN END;
  ch := Next();
  CASE ch OF
    "\", "e", "E": PutChar("\")
  | "-": Put("$-$", "{\char8722}")
  | " ", "~": Put("\ ", "\ ")
  | "0": Put("\hphantom{0}", "\hphantom{0}")
  | "|": Put("\kern.1667em ", "\kern.1667em ")
  | "^": Put("\kern.0833em ", "\kern.0833em ")
  | "/": Put("\/", "\/")
  | "t": PutChar(" ")
  | ".": PutChar(".")
  | "_": PutChar("_")
  | "'": Special(Ropes.FromString("aa"))
  | "`": Special(Ropes.FromString("ga"))
  | "&", ")", "c", "%", ":", ",", "{", "}", "p", "a":
  | "#": pos := srcLen
  | "!": NotTranslated(ch); pos := srcLen
  | "f": Name(name); SelectFont(name)
  | "s": SetSize
  | "(", "[":
    DEC(pos); Name(name); Special(name)
  | "C": IF ~AtEnd() THEN ch := Next(); Until(ch, name); Special(name) END
  | "h", "v", "w", "o", "X", "D", "l", "L", "Z", "b", "x", "A", "B", "H",
    "S", "N", "R":
    NotTranslated(ch); Delimited
  | "n":
    NotTranslated(ch);
    IF ~AtEnd() & ((Ropes.Fetch(src, pos) = "+") OR (Ropes.Fetch(src, pos) = "-")) THEN
      INC(pos)
    END;
    Name(name)
  | "g", "m", "M", "Y", "V", "k", "F", "O", "*", "$":
    NotTranslated(ch); Name(name)
  | "u", "d", "r", "z": NotTranslated(ch)
  ELSE
    s[0] := ch; s[1] := 0X;
    Warn("ignoring escape character before '", s, "'");
    PutChar(ch)
  END
END Escape;

(* out := the string s, troff text, as TeX: plain TeX, or ConTeXt if
   context; problems are reported at line line of file name. *)
PROCEDURE Translate*(s: Ropes.Rope; context: BOOLEAN; name: ARRAY OF CHAR; at: LONGINT;
  VAR result: Ropes.Rope);
  VAR ch: CHAR; n: LONGINT;
BEGIN
  n := 0; WHILE name[n] # 0X DO INC(n) END;
  NEW(file, n + 1); COPY(name, file^); line := at;
  src := s; srcLen := Ropes.Length(s); pos := 0; metafun := context; out := NIL;
  font.family := Document; font.style := Roman; prevFont := font;
  size := NormalSize; prevSize := NormalSize; changed := FALSE; inGroup := FALSE;
  WHILE ~AtEnd() DO
    ch := Next();
    IF ch = "\" THEN Escape ELSE PutChar(ch) END
  END;
  IF inGroup THEN AddChar("}") END;
  result := out; src := NIL; out := NIL
END Translate;

(* The table *)

(* name, written p in plain TeX and c in ConTeXt. *)
PROCEDURE E(name, p, c: ARRAY OF CHAR);
BEGIN
  ASSERT(nChars < MaxChars, 109);
  COPY(name, charNames[nChars]); COPY(p, plainForms[nChars]); COPY(c, contextForms[nChars]);
  INC(nChars)
END E;

(* name, written p in plain TeX and as character code in ConTeXt. *)
PROCEDURE U(name, p: ARRAY OF CHAR; code: LONGINT);
  VAR c: ARRAY 24 OF CHAR; d: ARRAY 8 OF CHAR; i, j: INTEGER;
BEGIN
  c := "{\char"; i := 6; j := 0;
  REPEAT d[j] := CHR(ORD("0") + code MOD 10); code := code DIV 10; INC(j) UNTIL code = 0;
  WHILE j > 0 DO DEC(j); c[i] := d[j]; INC(i) END;
  c[i] := "}"; c[i + 1] := 0X;
  E(name, p, c)
END U;

(* name, maths, $m$ in both. *)
PROCEDURE M(name, m: ARRAY OF CHAR);
  VAR s: ARRAY 72 OF CHAR; i, j: INTEGER;
BEGIN
  s[0] := "$"; i := 1; j := 0;
  WHILE m[j] # 0X DO s[i] := m[j]; INC(i); INC(j) END;
  s[i] := "$"; s[i + 1] := 0X;
  E(name, s, s)
END M;

(* The accented letters: accent a (the first character of their names)
   on each of letters, upper case, whose ConTeXt codes are codes (each
   3 digits), and on the same letters in lower case, at codes + 32
   (but y with a diaeresis at 255). Plain TeX's is {\aL}, with \" for
   ":", "\c " for "," and \i for i. *)
PROCEDURE Accents(a: CHAR; letters, codes: ARRAY OF CHAR);
  VAR name: ARRAY 4 OF CHAR; p: ARRAY 12 OF CHAR; i, code: INTEGER;

  PROCEDURE Plain(letter: CHAR);
    VAR k: INTEGER;
  BEGIN
    p[0] := "{"; p[1] := "\"; k := 3;
    IF a = ":" THEN p[2] := '"'
    ELSIF a = "," THEN p[2] := "c"; p[3] := " "; k := 4
    ELSE p[2] := a
    END;
    IF letter = "i" THEN p[k] := "\"; INC(k) END;
    p[k] := letter; p[k + 1] := "}"; p[k + 2] := 0X
  END Plain;

BEGIN
  i := 0; name[0] := a; name[2] := 0X;
  WHILE letters[i] # 0X DO
    code := (ORD(codes[3 * i]) - ORD("0")) * 100 + (ORD(codes[3 * i + 1]) - ORD("0")) * 10
      + ORD(codes[3 * i + 2]) - ORD("0");
    name[1] := letters[i]; Plain(letters[i]); U(name, p, code);
    name[1] := CHR(ORD(letters[i]) + 32); Plain(name[1]);
    IF (a = ":") & (letters[i] = "Y") THEN U(name, p, 255) ELSE U(name, p, code + 32) END;
    INC(i)
  END
END Accents;

(* Sorts the table by name, in byte order, for Special's search. *)
PROCEDURE Sort;
  VAR i, j: INTEGER; n: ARRAY 4 OF CHAR; p: ARRAY 72 OF CHAR; c: ARRAY 24 OF CHAR;
BEGIN
  FOR i := 1 TO nChars - 1 DO
    COPY(charNames[i], n); COPY(plainForms[i], p); COPY(contextForms[i], c);
    j := i;
    WHILE (j > 0) & (charNames[j - 1] > n) DO
      charNames[j] := charNames[j - 1]; plainForms[j] := plainForms[j - 1];
      contextForms[j] := contextForms[j - 1]; DEC(j)
    END;
    COPY(n, charNames[j]); COPY(p, plainForms[j]); COPY(c, contextForms[j])
  END;
  FOR i := 1 TO nChars - 1 DO ASSERT(charNames[i - 1] < charNames[i], 109) END
END Sort;

PROCEDURE Init;
BEGIN
  nChars := 0;
  (* dashes, quotes and marks *)
  U("em", "---", 8212); U("en", "--", 8211); E("hy", "-", "-");
  U("lq", "``", 8220); U("rq", "''", 8221); U("oq", "`", 8216); U("cq", "'", 8217);
  U("aq", "'", 39); U("dq", '"', 34);
  U("ha", "\^{}", 94); U("ti", "\~{}", 126); U("ga", "\`{}", 96); U("aa", "\'{}", 180);
  U("rs", "$\backslash$", 92); E("sl", "/", "/"); U("ru", "\_", 95); U("ul", "\_", 95);
  E("at", "@", "@"); U("sh", "\#", 35); U("Do", "\$", 36);
  M("ba", "|"); M("br", "|");
  U("sc", "{\S}", 167); U("ps", "{\P}", 182);
  U("co", "{\copyright}", 169);
  U("rg", "{\ooalign{\hfil\raise.07ex\hbox{\sevenrm R}\hfil\crcr\mathhexbox20D}}", 174);
  U("tm", "$^{\rm TM}$", 8482);
  U("de", "$^\circ$", 176);
  U("12", "${1\over2}$", 189); U("14", "${1\over4}$", 188); U("34", "${3\over4}$", 190);
  (* maths *)
  M("bu", "\bullet"); M("+-", "\pm"); M("mu", "\times"); M("di", "\div");
  M("->", "\rightarrow"); M("<-", "\leftarrow"); M("ua", "\uparrow"); M("da", "\downarrow");
  M("<>", "\leftrightarrow"); M("rA", "\Rightarrow"); M("lA", "\Leftarrow");
  M("hA", "\Leftrightarrow"); M("uA", "\Uparrow"); M("dA", "\Downarrow");
  M("<=", "\leq"); M(">=", "\geq"); M("!=", "\neq"); M("==", "\equiv"); M("~=", "\cong");
  M("ap", "\sim"); M("~~", "\approx"); M("if", "\infty"); M("sr", "\surd");
  M("pl", "+"); M("mi", "-"); M("eq", "="); M("**", "\ast");
  M("mo", "\in"); M("nm", "\notin"); M("sb", "\subset"); M("sp", "\supset");
  M("ib", "\subseteq"); M("ip", "\supseteq"); M("ca", "\cap"); M("cu", "\cup");
  M("es", "\emptyset"); M("fa", "\forall"); M("te", "\exists"); M("pd", "\partial");
  M("gr", "\nabla"); M("no", "\neg"); M("AN", "\wedge"); M("OR", "\vee"); M("is", "\int");
  M("pt", "\propto"); M("ci", "\bigcirc"); M("dg", "\dagger"); M("dd", "\ddagger");
  (* Greek *)
  M("*a", "\alpha"); M("*b", "\beta"); M("*g", "\gamma"); M("*d", "\delta");
  M("*e", "\epsilon"); M("*z", "\zeta"); M("*y", "\eta"); M("*h", "\theta");
  M("*i", "\iota"); M("*k", "\kappa"); M("*l", "\lambda"); M("*m", "\mu");
  M("*n", "\nu"); M("*c", "\xi"); E("*o", "o", "o"); M("*p", "\pi"); M("*r", "\rho");
  M("*s", "\sigma"); E("ts", '$\mathchar"0126$', "$\varsigma$"); M("*t", "\tau");
  M("*u", "\upsilon"); M("*f", "\phi"); M("*x", "\chi"); M("*q", "\psi"); M("*w", "\omega");
  E("*A", "A", "A"); E("*B", "B", "B"); M("*G", "\Gamma"); M("*D", "\Delta");
  E("*E", "E", "E"); E("*Z", "Z", "Z"); E("*Y", "H", "H"); M("*H", "\Theta");
  E("*I", "I", "I"); E("*K", "K", "K"); M("*L", "\Lambda"); E("*M", "M", "M");
  E("*N", "N", "N"); M("*C", "\Xi"); E("*O", "O", "O"); M("*P", "\Pi");
  E("*R", "P", "P"); M("*S", "\Sigma"); E("*T", "T", "T"); M("*U", "\Upsilon");
  M("*F", "\Phi"); E("*X", "X", "X"); M("*Q", "\Psi"); M("*W", "\Omega");
  (* letters *)
  U("ss", "{\ss}", 223); U("ae", "{\ae}", 230); U("AE", "{\AE}", 198);
  U("oe", "{\oe}", 339); U("OE", "{\OE}", 338); U("/o", "{\o}", 248); U("/O", "{\O}", 216);
  U("oa", "{\aa}", 229); U("oA", "{\AA}", 197); U("/l", "{\l}", 322); U("/L", "{\L}", 321);
  Accents("`", "AEIOU", "192200204210217");
  Accents("'", "AEIOUY", "193201205211218221");
  Accents("^", "AEIOU", "194202206212219");
  Accents("~", "ANO", "195209213");
  Accents(":", "AEIOUY", "196203207214220376");
  Accents(",", "C", "199");
  Sort
END Init;

BEGIN
  Init
END PicTroff.
