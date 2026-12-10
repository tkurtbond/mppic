MODULE PicSprintf;
(* PicSprintf: pic's sprintf("format", expr, ...) (pic.pdf section 13).

   The format's conversions are %%, and %e, %E, %f, %g and %G with C's
   flags ("-", "+", " ", "#", "0"), a width and a precision, each
   given as digits; each but %% takes the next argument, and PicFormat
   writes it. The rest of the format is copied.

   As in groff 1.25's pic (run as a black box): a conversion that is not
   one of these, or one with no argument left for it, ends the work; the
   format from its "%" on is copied as it is, and the error is
   returned for the caller to report, with the conversion character for
   the first (0X at the end of the format). gpic's exit status is 0 after
   these errors. Arguments left over are ignored. A width or precision
   with %% is ignored: "%5%" is "%". *)

IMPORT Ropes, PicFormat;

CONST
  (* what Sprintf returns *)
  Done* = 0;
  BadConversion* = 1;    (* bad is the conversion character *)
  TooFewArguments* = 2;

  MaxNumber = 10000000;  (* a width or precision is held below this *)

(* r := the format fmt with args[0 .. n-1] written in it. Returns Done,
   BadConversion (with bad set) or TooFewArguments. *)
PROCEDURE Sprintf*(VAR r: Ropes.Rope; fmt: Ropes.Rope; VAR args: ARRAY OF LONGREAL;
                   n: LONGINT; VAR bad: CHAR): INTEGER;
  VAR len, i, start, used: LONGINT; ch: CHAR; spec: PicFormat.Spec;
    text: Ropes.Rope; result: INTEGER;

  PROCEDURE At(k: LONGINT): CHAR;
  BEGIN
    IF k < len THEN RETURN Ropes.Fetch(fmt, k) ELSE RETURN 0X END
  END At;

  PROCEDURE Number(VAR v: LONGINT);
  BEGIN
    v := 0;
    WHILE (At(i) >= "0") & (At(i) <= "9") DO
      IF v < MaxNumber DIV 10 THEN v := v * 10 + ORD(At(i)) - ORD("0") END;
      INC(i)
    END
  END Number;

  PROCEDURE Copy(from, to: LONGINT);  (* fmt[from .. to-1] *)
  BEGIN
    IF to > from THEN r := Ropes.Cat(r, Ropes.Substring(fmt, from, to - from)) END
  END Copy;

BEGIN
  r := NIL; result := Done; bad := 0X;
  len := Ropes.Length(fmt); i := 0; start := 0; used := 0;
  WHILE (result = Done) & (i < len) DO
    IF At(i) # "%" THEN
      i := Ropes.IndexChar(fmt, "%", i); IF i < 0 THEN i := len END
    ELSE
      Copy(start, i); start := i; INC(i);
      spec.left := FALSE; spec.plus := FALSE; spec.space := FALSE;
      spec.alt := FALSE; spec.zero := FALSE; spec.precision := -1;
      LOOP
        ch := At(i);
        IF ch = "-" THEN spec.left := TRUE
        ELSIF ch = "+" THEN spec.plus := TRUE
        ELSIF ch = " " THEN spec.space := TRUE
        ELSIF ch = "#" THEN spec.alt := TRUE
        ELSIF ch = "0" THEN spec.zero := TRUE
        ELSE EXIT
        END;
        INC(i)
      END;
      Number(spec.width);
      IF At(i) = "." THEN INC(i); Number(spec.precision) END;
      ch := At(i);
      IF ch = "%" THEN
        r := Ropes.AppendChar(r, "%"); INC(i); start := i
      ELSIF (ch = "e") OR (ch = "E") OR (ch = "f") OR (ch = "g") OR (ch = "G") THEN
        IF used < n THEN
          spec.conv := ch;
          PicFormat.Format(text, args[used], spec); INC(used);
          r := Ropes.Cat(r, text); INC(i); start := i
        ELSE
          result := TooFewArguments
        END
      ELSE
        result := BadConversion; bad := ch
      END
    END
  END;
  Copy(start, len);  (* after an error, start is at its "%" *)
  RETURN result
END Sprintf;

(* msg := the message for Sprintf's result result, as gpic words it; bad
   is the character Sprintf gave; msg has room for 48 characters. gpic
   writes a 0X between the quotes for a "%" at the end of the format;
   here there is nothing there. *)
PROCEDURE Message*(result: INTEGER; bad: CHAR; VAR msg: ARRAY OF CHAR);
  VAR i: INTEGER;
BEGIN
  IF result = BadConversion THEN
    COPY("invalid sprintf conversion specifier '", msg);
    i := 0; WHILE msg[i] # 0X DO INC(i) END;
    IF bad # 0X THEN msg[i] := bad; INC(i) END;
    msg[i] := "'"; msg[i + 1] := 0X
  ELSIF result = TooFewArguments THEN
    COPY("too few arguments to sprintf", msg)
  ELSE
    msg[0] := 0X
  END
END Message;

END PicSprintf.
