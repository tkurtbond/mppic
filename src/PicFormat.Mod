MODULE PicFormat;
(* PicFormat: numbers written as text, as C's printf writes them with
   %f, %e, %E, %g and %G, into Ropes (decision 4: no C format strings).

   The digits come from RealDigits, which rounds exactly (to the
   nearest, ties to even) from the binary value, as glibc does, so the
   text is the same as glibc's printf for every value and precision.
   Infinities and NaNs are written as glibc writes them: "inf", "-inf",
   "nan" and "-nan" (by the sign bit), in capitals for %E and %G, and
   padded with spaces, never zeros. *)

IMPORT SYSTEM, Ropes, RealDigits;

CONST
  MaxDigits = 800;   (* more than any LONGREAL's exact decimal digits *)
  MaxDecimals = 1100; (* more than the smallest subnormal's decimal places *)
  BufSize = 128;

TYPE
  (* A conversion: %[flags][width][.precision]conv. *)
  Spec* = RECORD
    left*: BOOLEAN;      (* "-": pad on the right *)
    plus*: BOOLEAN;      (* "+": a sign, even "+" *)
    space*: BOOLEAN;     (* " ": a space where there is no sign *)
    alt*: BOOLEAN;       (* "#": always a point; %g keeps its zeros *)
    zero*: BOOLEAN;      (* "0": pad with zeros after the sign *)
    width*: LONGINT;     (* the least width; 0 for none *)
    precision*: LONGINT; (* -1 for the default, 6 *)
    conv*: CHAR          (* "f", "e", "E", "g" or "G" *)
  END;

  (* Text being made: buf[0 .. n-1] after r. *)
  Builder = RECORD
    r: Ropes.Rope;
    buf: ARRAY BufSize OF CHAR;
    n: INTEGER
  END;

  Digits = ARRAY MaxDigits + 1 OF CHAR;

(* Builders *)

PROCEDURE Start(VAR b: Builder);
BEGIN
  b.r := NIL; b.n := 0
END Start;

PROCEDURE Flush(VAR b: Builder);
BEGIN
  IF b.n > 0 THEN
    IF b.r = NIL THEN b.r := Ropes.FromSubchars(b.buf, 0, b.n)
    ELSE b.r := Ropes.Cat(b.r, Ropes.FromSubchars(b.buf, 0, b.n))
    END;
    b.n := 0
  END
END Flush;

PROCEDURE Put(VAR b: Builder; ch: CHAR);
BEGIN
  IF b.n = BufSize THEN Flush(b) END;
  b.buf[b.n] := ch; INC(b.n)
END Put;

PROCEDURE PutString(VAR b: Builder; s: ARRAY OF CHAR);
  VAR i: INTEGER;
BEGIN
  i := 0; WHILE (i < LEN(s)) & (s[i] # 0X) DO Put(b, s[i]); INC(i) END
END PutString;

PROCEDURE Done(VAR b: Builder; VAR r: Ropes.Rope);
BEGIN
  Flush(b);
  IF b.r = NIL THEN r := Ropes.FromString("") ELSE r := b.r END
END Done;

(* Numbers *)

(* Whether x's sign bit is set: so for -0 and some NaNs too. *)
PROCEDURE Negative(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN SYSTEM.VAL(HUGEINT, x) < 0
END Negative;

PROCEDURE IsNaN(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN x # x
END IsNaN;

PROCEDURE IsInf(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN (x = x) & (x - x # 0)
END IsInf;

(* Writes the digits ds[0 .. count-1], which mean d0.d1d2... *
   10^exponent, with decimals places after the point; places outside
   the digits are 0. With no digits (count = 0) the number is 0. A
   point is written when there are places after it, or when alt. *)
PROCEDURE PutFixed(VAR b: Builder; VAR ds: Digits; count, exponent: INTEGER;
                   decimals: LONGINT; alt: BOOLEAN);
  VAR k: LONGINT;

  PROCEDURE Digit(place: LONGINT);  (* the digit for 10^place *)
    VAR i: LONGINT;
  BEGIN
    i := exponent - place;
    IF (i >= 0) & (i < count) THEN Put(b, ds[i]) ELSE Put(b, "0") END
  END Digit;

BEGIN
  IF count = 0 THEN exponent := 0 END;
  IF exponent < 0 THEN Put(b, "0")
  ELSE k := exponent; WHILE k >= 0 DO Digit(k); DEC(k) END
  END;
  IF (decimals > 0) OR alt THEN Put(b, ".") END;
  k := 1; WHILE k <= decimals DO Digit(-k); INC(k) END
END PutFixed;

(* Writes ds[0 .. count-1] as d0.d1d2...e+XX, with decimals places after
   the point, the rest 0s, and an exponent of at least two digits. *)
PROCEDURE PutScientific(VAR b: Builder; VAR ds: Digits; count, exponent: INTEGER;
                        decimals: LONGINT; alt, capital: BOOLEAN);
  VAR k: LONGINT; e: ARRAY 8 OF CHAR; i: INTEGER;
BEGIN
  IF count = 0 THEN Put(b, "0") ELSE Put(b, ds[0]) END;
  IF (decimals > 0) OR alt THEN Put(b, ".") END;
  k := 1;
  WHILE k <= decimals DO
    IF k < count THEN Put(b, ds[k]) ELSE Put(b, "0") END;
    INC(k)
  END;
  IF capital THEN Put(b, "E") ELSE Put(b, "e") END;
  IF exponent < 0 THEN Put(b, "-"); exponent := -exponent ELSE Put(b, "+") END;
  i := 0;
  REPEAT e[i] := CHR(ORD("0") + exponent MOD 10); exponent := exponent DIV 10; INC(i)
  UNTIL exponent = 0;
  IF i = 1 THEN Put(b, "0") END;
  WHILE i > 0 DO DEC(i); Put(b, e[i]) END
END PutScientific;

PROCEDURE Min(a, b: LONGINT): INTEGER;
BEGIN
  IF a < b THEN RETURN SHORT(a) ELSE RETURN SHORT(b) END
END Min;

(* x, which is finite and not negative, as %f with decimals places. *)
PROCEDURE BodyFixed(VAR b: Builder; x: LONGREAL; decimals: LONGINT; alt: BOOLEAN);
  VAR ds: Digits; count, exponent: INTEGER;
BEGIN
  IF x = 0 THEN count := 0; exponent := 0
  ELSE RealDigits.Fixed(x, Min(decimals, MaxDecimals), MaxDigits, ds, count, exponent)
  END;
  PutFixed(b, ds, count, exponent, decimals, alt)
END BodyFixed;

(* x, which is finite and not negative, rounded to precision significant
   digits, which are in ds[0 .. count-1] with the exponent exponent;
   count = 0 for 0. *)
PROCEDURE Significant(x: LONGREAL; precision: LONGINT; VAR ds: Digits;
                      VAR count, exponent: INTEGER);
BEGIN
  IF x = 0 THEN count := 0; exponent := 0
  ELSE
    count := Min(precision, MaxDigits);
    RealDigits.Digits(x, count, ds, exponent)
  END
END Significant;

(* x, which is finite and not negative, as %e with decimals places. *)
PROCEDURE BodyScientific(VAR b: Builder; x: LONGREAL; decimals: LONGINT;
                         alt, capital: BOOLEAN);
  VAR ds: Digits; count, exponent: INTEGER;
BEGIN
  Significant(x, decimals + 1, ds, count, exponent);
  PutScientific(b, ds, count, exponent, decimals, alt, capital)
END BodyScientific;

(* x, which is finite and not negative, as %g with precision p > 0: as
   %e if its exponent, rounded to p digits, is below -4 or not below p,
   otherwise as %f; without trailing zeros (and point) unless alt. *)
PROCEDURE BodyGeneral(VAR b: Builder; x: LONGREAL; p: LONGINT; alt, capital: BOOLEAN);
  VAR ds: Digits; count, exponent, shown: INTEGER;
BEGIN
  Significant(x, p, ds, count, exponent);
  IF alt THEN shown := Min(p, MaxDigits)
  ELSE
    shown := count;
    WHILE (shown > 0) & (ds[shown - 1] = "0") DO DEC(shown) END;
    IF shown = 0 THEN shown := 1 END
  END;
  IF (exponent < -4) OR (exponent >= p) THEN
    IF alt THEN PutScientific(b, ds, count, exponent, p - 1, TRUE, capital)
    ELSE PutScientific(b, ds, count, exponent, shown - 1, FALSE, capital)
    END
  ELSIF alt THEN PutFixed(b, ds, count, exponent, p - 1 - exponent, TRUE)
  ELSIF shown - 1 - exponent > 0 THEN PutFixed(b, ds, count, exponent, shown - 1 - exponent, FALSE)
  ELSE PutFixed(b, ds, count, exponent, 0, FALSE)
  END
END BodyGeneral;

(* Exported *)

(* r := s padded with spaces to width characters: on the right when left,
   otherwise on the left. *)
PROCEDURE Pad*(VAR r: Ropes.Rope; s: Ropes.Rope; width: LONGINT; left: BOOLEAN);
  VAR n: LONGINT;
BEGIN
  n := width - Ropes.Length(s);
  IF n <= 0 THEN r := s
  ELSIF left THEN r := Ropes.Cat(s, Ropes.Make(n, " "))
  ELSE r := Ropes.Cat(Ropes.Make(n, " "), s)
  END
END Pad;

(* r := x written as spec says, as printf would write it. *)
PROCEDURE Format*(VAR r: Ropes.Rope; x: LONGREAL; VAR spec: Spec);
  VAR b: Builder; body: Ropes.Rope; sign: CHAR; p, n: LONGINT;
    capital, finite: BOOLEAN;
BEGIN
  capital := (spec.conv = "E") OR (spec.conv = "G");
  p := spec.precision; IF p < 0 THEN p := 6 END;
  IF Negative(x) THEN sign := "-"; x := -x
  ELSIF spec.plus THEN sign := "+"
  ELSIF spec.space THEN sign := " "
  ELSE sign := 0X
  END;
  Start(b);
  finite := ~IsNaN(x) & ~IsInf(x);
  IF IsNaN(x) THEN
    IF capital THEN PutString(b, "NAN") ELSE PutString(b, "nan") END
  ELSIF IsInf(x) THEN
    IF capital THEN PutString(b, "INF") ELSE PutString(b, "inf") END
  ELSIF spec.conv = "f" THEN BodyFixed(b, x, p, spec.alt)
  ELSIF (spec.conv = "e") OR (spec.conv = "E") THEN
    BodyScientific(b, x, p, spec.alt, capital)
  ELSE
    IF p = 0 THEN p := 1 END;
    BodyGeneral(b, x, p, spec.alt, capital)
  END;
  Done(b, body);
  n := spec.width - Ropes.Length(body);
  IF sign # 0X THEN DEC(n) END;
  IF (n > 0) & spec.zero & ~spec.left & finite THEN
    body := Ropes.Cat(Ropes.Make(n, "0"), body)
  END;
  IF sign # 0X THEN body := Ropes.Cat(Ropes.FromChar(sign), body) END;
  Pad(r, body, spec.width, spec.left)
END Format;

PROCEDURE Simple(VAR r: Ropes.Rope; x: LONGREAL; conv: CHAR; precision: LONGINT);
  VAR spec: Spec;
BEGIN
  spec.left := FALSE; spec.plus := FALSE; spec.space := FALSE;
  spec.alt := FALSE; spec.zero := FALSE; spec.width := 0;
  spec.precision := precision; spec.conv := conv;
  Format(r, x, spec)
END Simple;

(* r := x as %.<decimals>f writes it. *)
PROCEDURE Fixed*(VAR r: Ropes.Rope; x: LONGREAL; decimals: LONGINT);
BEGIN
  ASSERT(decimals >= 0, 102);
  Simple(r, x, "f", decimals)
END Fixed;

(* r := x as %.<decimals>e writes it, or %E when capital. *)
PROCEDURE Scientific*(VAR r: Ropes.Rope; x: LONGREAL; decimals: LONGINT; capital: BOOLEAN);
BEGIN
  ASSERT(decimals >= 0, 102);
  IF capital THEN Simple(r, x, "E", decimals) ELSE Simple(r, x, "e", decimals) END
END Scientific;

(* r := x as %.<digits>g writes it, or %G when capital. *)
PROCEDURE General*(VAR r: Ropes.Rope; x: LONGREAL; digits: LONGINT; capital: BOOLEAN);
BEGIN
  ASSERT(digits >= 0, 102);
  IF capital THEN Simple(r, x, "G", digits) ELSE Simple(r, x, "g", digits) END
END General;

END PicFormat.
