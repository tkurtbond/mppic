MODULE PicFormatTest;
(* Tests of PicFormat. First every format F("...") below with every value
   V("..."), written "format value [text]"; test/PicFormatTest.expected
   has C's printf's text for them, made by tools/mkformatexpected from
   the F and V lines here (so keep each on a line of its own). Then
   infinities, NaNs and the procedures other than Format, with the
   answers gpic and glibc give, as "ok   - " or "FAIL - " lines. *)

IMPORT SYSTEM, Out, Strings, Ropes, PicFormat;

CONST MaxCases = 64;

TYPE Text = ARRAY 64 OF CHAR;

VAR
  failures: INTEGER;
  formats, values: ARRAY MaxCases OF Text;
  nFormats, nValues: INTEGER;

PROCEDURE F(s: ARRAY OF CHAR);
BEGIN COPY(s, formats[nFormats]); INC(nFormats)
END F;

PROCEDURE V(s: ARRAY OF CHAR);
BEGIN COPY(s, values[nValues]); INC(nValues)
END V;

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

(* The spec in s: "%", flags, width, ".precision", conversion. *)
PROCEDURE Parse(s: ARRAY OF CHAR; VAR spec: PicFormat.Spec);
  VAR i: INTEGER;
BEGIN
  spec.left := FALSE; spec.plus := FALSE; spec.space := FALSE;
  spec.alt := FALSE; spec.zero := FALSE; spec.width := 0; spec.precision := -1;
  i := 1;
  LOOP
    CASE s[i] OF
      "-": spec.left := TRUE
    | "+": spec.plus := TRUE
    | " ": spec.space := TRUE
    | "#": spec.alt := TRUE
    | "0": spec.zero := TRUE
    ELSE EXIT
    END;
    INC(i)
  END;
  WHILE (s[i] >= "0") & (s[i] <= "9") DO
    spec.width := spec.width * 10 + ORD(s[i]) - ORD("0"); INC(i)
  END;
  IF s[i] = "." THEN
    INC(i); spec.precision := 0;
    WHILE (s[i] >= "0") & (s[i] <= "9") DO
      spec.precision := spec.precision * 10 + ORD(s[i]) - ORD("0"); INC(i)
    END
  END;
  spec.conv := s[i]
END Parse;

PROCEDURE Table;
  VAR i, j: INTEGER; spec: PicFormat.Spec; x: LONGREAL; r: Ropes.Rope;
BEGIN
  FOR i := 0 TO nFormats - 1 DO
    Parse(formats[i], spec);
    FOR j := 0 TO nValues - 1 DO
      Strings.StrToLongReal(values[j], x);
      PicFormat.Format(r, x, spec);
      Out.String(formats[i]); Out.Char(" "); Out.String(values[j]);
      Out.String(" ["); WriteRope(r); Out.Char("]"); Out.Ln
    END
  END
END Table;

PROCEDURE Check(fmt: ARRAY OF CHAR; x: LONGREAL; want: ARRAY OF CHAR);
  VAR spec: PicFormat.Spec; r: Ropes.Rope; name: ARRAY 64 OF CHAR;
BEGIN
  Parse(fmt, spec); PicFormat.Format(r, x, spec);
  COPY(fmt, name); Strings.Append(" -> ", name); Strings.Append(want, name);
  Report(Ropes.EqualString(r, want), name)
END Check;

PROCEDURE Specials;
  VAR inf, nan, negNan, big: LONGREAL; bits: HUGEINT; r: Ropes.Rope;
BEGIN
  big := 1.0D308; inf := big * 10;
  bits := 7FF8000000000000H; nan := SYSTEM.VAL(LONGREAL, bits);
  bits := -2251799813685248; negNan := SYSTEM.VAL(LONGREAL, bits); (* FFF8... *)
  Check("%g", inf, "inf");
  Check("%E", inf, "INF");
  Check("%5.1f", -inf, " -inf");
  Check("%+G", inf, "+INF");
  Check("%05g", inf, "  inf");
  Check("%-6f|", -inf, "-inf  ");
  Check("% e", inf, " inf");
  Check("%g", nan, "nan");
  Check("%G", negNan, "-NAN");
  Check("%f", negNan, "-nan");
  PicFormat.Fixed(r, 2.5, 0);
  Report(Ropes.EqualString(r, "2"), "Fixed 2.5 0 -> 2");
  PicFormat.Scientific(r, 1234.5, 2, TRUE);
  Report(Ropes.EqualString(r, "1.23E+03"), "Scientific 1234.5 2 capital -> 1.23E+03");
  PicFormat.General(r, 0.0001, 6, FALSE);
  Report(Ropes.EqualString(r, "0.0001"), "General 0.0001 6 -> 0.0001");
  PicFormat.General(r, 1.0D-5, 0, FALSE);
  Report(Ropes.EqualString(r, "1e-05"), "General 1e-5 0 -> 1e-05");
  PicFormat.Pad(r, Ropes.FromString("ab"), 5, FALSE);
  Report(Ropes.EqualString(r, "   ab"), "Pad right-aligned");
  PicFormat.Pad(r, Ropes.FromString("ab"), 5, TRUE);
  Report(Ropes.EqualString(r, "ab   "), "Pad left-aligned");
  PicFormat.Pad(r, Ropes.FromString("abcdef"), 5, TRUE);
  Report(Ropes.EqualString(r, "abcdef"), "Pad wider than width")
END Specials;

BEGIN
  failures := 0; nFormats := 0; nValues := 0;
F("%f");
F("%.0f");
F("%.1f");
F("%.2f");
F("%.3f");
F("%#.0f");
F("%.20f");
F("%10.3f");
F("%-10.3f");
F("%010.2f");
F("%-010.2f");
F("%+.2f");
F("% .2f");
F("%5.0f");
F("%e");
F("%.0e");
F("%.1e");
F("%.3e");
F("%#.0e");
F("%.30e");
F("%+010.3e");
F("%E");
F("%g");
F("%.0g");
F("%.1g");
F("%.2g");
F("%.3g");
F("%.10g");
F("%.17g");
F("%.40g");
F("%#g");
F("%#.3g");
F("%#.0g");
F("%+g");
F("% g");
F("%G");
F("%12G");
F("%-12g");
F("%012g");
V("0");
V("-0");
V("1");
V("-1");
V("0.1");
V("0.5");
V("1.5");
V("2.5");
V("-2.5");
V("0.125");
V("0.05");
V("0.15");
V("0.25");
V("0.35");
V("3.14159265358979");
V("100");
V("123456");
V("999999.5");
V("1234567");
V("9.9999995");
V("12345.6789");
V("0.0001");
V("-0.0001");
V("0.00001234");
V("1e-05");
V("1e-10");
V("1e+21");
V("1e+100");
V("1.7976931348623157e+308");
V("2.2250738585072014e-308");
V("5e-324");
  Table;
  Specials;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END PicFormatTest.
