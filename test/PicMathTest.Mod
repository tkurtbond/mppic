MODULE PicMathTest;
(* Tests of PicMath: glibc's random() after srandom(seed), for seeds
   from glibc itself (a C program run once, 2026-11-27), pic's srand(x)
   conversions and rand(), as groff 1.25 gives them, and the classes of
   numbers. *)

IMPORT Out, M := PicMath;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* After SeedRandom(seed), Random gives a, b, c, d, e. *)
PROCEDURE Seeded(name: ARRAY OF CHAR; seed: HUGEINT; a, b, c, d, e: LONGINT);
  VAR ok: BOOLEAN;
BEGIN
  M.SeedRandom(seed);
  ok := M.Random() = a; ok := (M.Random() = b) & ok; ok := (M.Random() = c) & ok;
  ok := (M.Random() = d) & ok; ok := (M.Random() = e) & ok;
  Report(ok, name)
END Seeded;

(* After Srand(x), Rand() * 32768 is want. *)
PROCEDURE Srand(name: ARRAY OF CHAR; x: LONGREAL; want: LONGINT);
BEGIN
  M.Srand(x); Report(M.Rand() * 32768 = want, name)
END Srand;

PROCEDURE Classes;
  VAR zero, inf, nan, negzero: LONGREAL;
BEGIN
  zero := 0; inf := 1 / zero; nan := inf - inf; negzero := -zero;
  Report(M.IsNaN(nan) & ~M.IsNaN(inf) & ~M.IsNaN(1), "IsNaN");
  Report(M.IsInf(inf) & M.IsInf(-inf) & ~M.IsInf(nan) & ~M.IsInf(1), "IsInf");
  Report(M.Finite(1) & M.Finite(zero) & ~M.Finite(inf) & ~M.Finite(nan), "Finite");
  Report(M.Negative(negzero) & M.Negative(-1) & ~M.Negative(zero) & ~M.Negative(1), "Negative")
END Classes;

BEGIN
  failures := 0;
  (* the first random() of a run: the module seeds with 1, as glibc *)
  Report(M.Random() = 1804289383, "unseeded random() is 1804289383");
  Seeded("srandom(1)", 1, 1804289383, 846930886, 1681692777, 1714636915, 1957747793);
  Seeded("srandom(0) is srandom(1)", 0, 1804289383, 846930886, 1681692777, 1714636915, 1957747793);
  Seeded("srandom(5)", 5, 590011675, 99788765, 2131925610, 171864072, 317159276);
  Seeded("srandom(7)", 7, 1045618677, 1863967299, 1272579899, 461085871, 21961325);
  Seeded("srandom(123456789)", 123456789, 1965102536, 1639725855, 706684578, 1926601937, 71238646);
  Seeded("srandom(4294967295)", 4294967295, 254925627, 1205188300, 366127624, 1401405153, 76053476);
  Seeded("srandom(2147483648)", 2147483648, 1336741213, 1210407648, 1447044896, 337392383, 82502902);
  (* pic's srand and rand, as groff gives them *)
  Srand("srand(5); rand()", 5, 23835);
  Srand("srand(2.7) is srand(2)", 2.7D0, 6138);
  Srand("srand(-1) is srand(4294967295)", -1, 23355);
  Srand("srand(1e10) is modulo 2^32", 1.0D10, 5292);
  Classes;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END PicMathTest.
