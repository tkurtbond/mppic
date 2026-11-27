MODULE PicMath;
(* PicMath: the C library's mathematics, as groff's pic uses it, so that
   mppic's results are libm's (decision 25): the functions below are
   external C procedures, called with no checks; their infinities and
   NaNs come back as they are. The runtime's MathL is not used for these:
   it clamps infinities and reports domain errors its own way.

   Rand and Srand are glibc's random() and srandom(), the additive
   feedback generator of degree 31 (TYPE_3), which gpic's rand() and
   srand() call on Linux: written from its published description, and
   checked against glibc's own numbers (test/PicMathTest.Mod). *)

IMPORT SYSTEM;

CONST
  Degree = 31; Separation = 3;  (* glibc's TYPE_3 *)
  Discard = 310;                (* outputs dropped after seeding, 10 * Degree *)

VAR
  state: ARRAY Degree OF HUGEINT;  (* 32-bit words, held as 0 .. 2^32-1 *)
  front, rear: INTEGER;

(* The C library's functions *)

PROCEDURE ["C", "log10"] Log10*(x: LONGREAL): LONGREAL;
PROCEDURE ["C", "pow"] Pow*(x, y: LONGREAL): LONGREAL;
PROCEDURE ["C", "fmod"] Fmod*(x, y: LONGREAL): LONGREAL;
PROCEDURE ["C", "sqrt"] Sqrt*(x: LONGREAL): LONGREAL;
PROCEDURE ["C", "sin"] Sin*(x: LONGREAL): LONGREAL;
PROCEDURE ["C", "cos"] Cos*(x: LONGREAL): LONGREAL;
PROCEDURE ["C", "atan2"] Atan2*(y, x: LONGREAL): LONGREAL;
PROCEDURE ["C", "floor"] Floor*(x: LONGREAL): LONGREAL;
PROCEDURE ["C", "trunc"] Trunc*(x: LONGREAL): LONGREAL;

(* Classes of numbers *)

(* Whether x is a NaN. *)
PROCEDURE IsNaN*(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN x # x
END IsNaN;

(* Whether x is an infinity. *)
PROCEDURE IsInf*(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN (x = x) & (x - x # 0)
END IsInf;

(* Whether x is neither an infinity nor a NaN. *)
PROCEDURE Finite*(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN x - x = 0
END Finite;

(* Whether x's sign bit is set: for -0, and some NaNs, too. *)
PROCEDURE Negative*(x: LONGREAL): BOOLEAN;
BEGIN
  RETURN SYSTEM.VAL(HUGEINT, x) < 0
END Negative;

(* Random numbers *)

(* The next of glibc's random() numbers, 0 .. 2^31-1. *)
PROCEDURE Random*(): LONGINT;
  VAR v: HUGEINT;
BEGIN
  v := (state[front] + state[rear]) MOD 100000000H;
  state[front] := v;
  front := (front + 1) MOD Degree; rear := (rear + 1) MOD Degree;
  RETURN SHORT(v DIV 2)
END Random;

(* Seeds Random as glibc's srandom(seed) does; seed is taken modulo
   2^32, as C's unsigned int. *)
PROCEDURE SeedRandom*(seed: HUGEINT);
  VAR i: INTEGER; word, hi, lo: HUGEINT; n: LONGINT;
BEGIN
  seed := seed MOD 100000000H;
  IF seed = 0 THEN seed := 1 END;
  state[0] := seed;
  word := seed; IF word >= 80000000H THEN word := word - 100000000H END;
  FOR i := 1 TO Degree - 1 DO
    (* 16807 * word MOD (2^31 - 1), as glibc computes it, with C's
       division toward zero *)
    IF word >= 0 THEN hi := word DIV 127773 ELSE hi := -((-word) DIV 127773) END;
    lo := word - hi * 127773;
    word := 16807 * lo - 2836 * hi;
    IF word < 0 THEN word := word + 2147483647 END;
    state[i] := word MOD 100000000H
  END;
  front := Separation; rear := 0;
  FOR i := 1 TO Discard DO n := Random() END
END SeedRandom;

(* pic's srand(x): seeds the generator with x converted to C's unsigned
   int (truncated, then modulo 2^32; an infinity or a NaN seeds it with
   0, which glibc takes as 1). *)
PROCEDURE Srand*(x: LONGREAL);
  VAR t, high: LONGREAL; seed: HUGEINT;
BEGIN
  IF ~Finite(x) THEN SeedRandom(0)
  ELSE
    t := Trunc(x);
    t := t - Floor(t / 4294967296.0D0) * 4294967296.0D0;
    (* in halves: ENTIER gives a LONGINT, 32 bits under -O2 *)
    high := Floor(t / 65536.0D0);
    seed := ENTIER(high); seed := seed * 65536 + ENTIER(t - high * 65536.0D0);
    SeedRandom(seed)
  END
END Srand;

(* pic's rand(): a number from 0 up to 1, from the low 15 bits of the
   next random(), as gpic gives (measured: srand(1) then rand() is
   17767/32768). *)
PROCEDURE Rand*(): LONGREAL;
BEGIN
  RETURN (Random() MOD 32768) / 32768.0D0
END Rand;

BEGIN
  SeedRandom(1)
END PicMath.
