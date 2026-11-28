MODULE PicColoursTest;
(* Tests of PicColours: the number of colours, their order, and some
   names and values groff 1.25 gives them. *)

IMPORT Out, Ropes, C := PicColours;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

(* Whether name is found, with the value r, g, b *)
PROCEDURE Is(name: ARRAY OF CHAR; r, g, b: INTEGER): BOOLEAN;
  VAR fr, fg, fb: INTEGER;
BEGIN
  RETURN C.Find(Ropes.FromString(name), fr, fg, fb) & (fr = r) & (fg = g) & (fb = b)
END Is;

PROCEDURE Missing(name: ARRAY OF CHAR): BOOLEAN;
  VAR r, g, b: INTEGER;
BEGIN
  RETURN ~C.Find(Ropes.FromString(name), r, g, b) & (r = 0) & (g = 0) & (b = 0)
END Missing;

(* Whether the names are in byte order, with no two the same *)
PROCEDURE Sorted(): BOOLEAN;
  VAR i: INTEGER; a, b: ARRAY 24 OF CHAR;
BEGIN
  C.Name(0, a);
  FOR i := 1 TO C.Count - 1 DO
    C.Name(i, b);
    IF Ropes.CompareString(Ropes.FromString(a), b) >= 0 THEN RETURN FALSE END;
    a := b
  END;
  RETURN TRUE
END Sorted;

(* Whether every name is found by Find *)
PROCEDURE AllFound(): BOOLEAN;
  VAR i, r, g, b: INTEGER; s: ARRAY 24 OF CHAR;
BEGIN
  FOR i := 0 TO C.Count - 1 DO
    C.Name(i, s);
    IF ~C.Find(Ropes.FromString(s), r, g, b) THEN RETURN FALSE END
  END;
  RETURN TRUE
END AllFound;

BEGIN
  failures := 0;
  Report(C.Count = 544, "544 colours");
  Report(Sorted(), "in byte order");
  Report(AllFound(), "each found");
  Report(Is("aliceblue", 240, 248, 255), "the first, aliceblue");
  Report(Is("yellowgreen", 154, 205, 50), "the last, yellowgreen");
  Report(Is("red", 255, 0, 0), "red");
  Report(Is("grey", 190, 190, 190), "grey");
  Report(Is("grey0", 0, 0, 0), "grey0");
  Report(Is("grey50", 127, 127, 127), "grey50");
  Report(Is("grey100", 255, 255, 255), "grey100");
  Report(Is("lightgray", 211, 211, 211), "lightgray");
  Report(Missing("gray"), "gray: groff has none");
  Report(Missing(""), "the empty name");
  Report(Missing("Red"), "names compared exactly");
  Report(Missing("redd"), "a longer name");
  Report(Missing("re"), "a shorter name");
  Report(Missing("zzz"), "after the last");
  Report(Missing("aaa"), "before the first");
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END PicColoursTest.
