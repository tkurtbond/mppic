MODULE PicSprintfTest;
(* Tests of PicSprintf. Each case gives a format and its arguments, and
   the text and message groff 1.25's pic gives for them (run as a black
   box, 2026-11-27; docs/dialect-notes.md). *)

IMPORT Out, Strings, Ropes, PicSprintf;

VAR
  failures: INTEGER;
  args: ARRAY 8 OF LONGREAL;
  inf: LONGREAL;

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

(* sprintf(fmt, args[0 .. n-1]) should give text, and the message msg
   ("" for none). *)
PROCEDURE Case(fmt: ARRAY OF CHAR; n: INTEGER; text, msg: ARRAY OF CHAR);
  VAR r: Ropes.Rope; result: INTEGER; bad: CHAR; m: ARRAY 48 OF CHAR;
    name: ARRAY 128 OF CHAR; ok: BOOLEAN;
BEGIN
  result := PicSprintf.Sprintf(r, Ropes.FromString(fmt), args, n, bad);
  PicSprintf.Message(result, bad, m);
  ok := Ropes.EqualString(r, text) & (m = msg) & ((result = PicSprintf.Done) = (msg = ""));
  name := 'sprintf("'; Strings.Append(fmt, name); Strings.Append('") -> [', name);
  Strings.Append(text, name); Strings.Append("]", name);
  IF msg # "" THEN Strings.Append(" ", name); Strings.Append(msg, name) END;
  Report(ok, name);
  IF ~ok THEN
    Out.String("     got ["); WriteRope(r); Out.String("] "); Out.String(m); Out.Ln
  END
END Case;

PROCEDURE Set(a, b, c, d, e, f: LONGREAL);
BEGIN
  args[0] := a; args[1] := b; args[2] := c; args[3] := d; args[4] := e; args[5] := f
END Set;

BEGIN
  failures := 0;
  inf := 1.0D308; inf := inf * 10;
  Set(1, 0, 0, 0, 0, 0);
  Case("%g", 1, "1", "");
  Case("a", 1, "a", "");
  Case("", 0, "", "");
  Case("%%", 0, "%", "");
  Case("100%%", 0, "100%", "");
  Case("%5%", 0, "%", "");
  Case("%d", 1, "%d", "invalid sprintf conversion specifier 'd'");
  Case("%s", 1, "%s", "invalid sprintf conversion specifier 's'");
  Case("%g", 0, "%g", "too few arguments to sprintf");
  Case("%g %g", 1, "1 %g", "too few arguments to sprintf");
  Case("%g x %g y", 1, "1 x %g y", "too few arguments to sprintf");
  Case("%d x %g y", 1, "%d x %g y", "invalid sprintf conversion specifier 'd'");
  Case("%5.2d|%g", 1, "%5.2d|%g", "invalid sprintf conversion specifier 'd'");
  Case("%", 0, "%", "invalid sprintf conversion specifier ''");
  Case("abc%", 0, "abc%", "invalid sprintf conversion specifier ''");
  Case("%*g", 2, "%*g", "invalid sprintf conversion specifier '*'");
  Case("%.*g", 2, "%.*g", "invalid sprintf conversion specifier '*'");
  Case("%lf", 1, "%lf", "invalid sprintf conversion specifier 'l'");
  Case("%-05g|", 1, "1    |", "");
  Case("%+ g", 1, "+1", "");
  Set(7, 0, 0, 0, 0, 0);
  Case("%5%|%g", 1, "%|7", "");
  Set(3.14159D0, 2.5, 3, 4, 5, -2.25);
  Case("%5.2f|%-8.3e|%+g|% g|%#g|%05.1f", 6, " 3.14|2.500e+00|+3| 4|5.00000|-02.2", "");
  Set(1, 2, 3, 0, 0, 0);
  Case("%#.0f|%#.0e|%#.3g", 3, "1.|2.e+00|3.00", "");
  Set(1.5, 2.5, 2.5, 0, 0, 0);
  Case("%.0g|%.g|%.f", 3, "2|2|2", "");
  Set(1.0D-5, 123456, 1234567, 0, 0, 0);
  Case("%g|%g|%g", 3, "1e-05|123456|1.23457e+06", "");
  Set(1.0D300, 1.0D-10, 0, 0, 0, 0);
  Case("%E|%G", 2, "1.000000E+300|1E-10", "");
  Set(-1.5, 0, 0, 0, 0, 0);
  Case("%010.3e", 1, "-1.500e+00", "");
  Set(inf, inf, -inf, inf, inf, 0);
  Case("%g|%E|%5.1f|%+G|%05g", 5, "inf|INF| -inf|+INF|  inf", "");
  Set(1, 2, 3, 0, 0, 0);
  Case("%g and %g", 3, "1 and 2", "");
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END PicSprintfTest.
