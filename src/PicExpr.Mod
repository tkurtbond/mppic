MODULE PicExpr;
(* PicExpr: pic's numbers. Variables, in the scopes that "[ ]" blocks
   open, and the operators and functions that can fail, with gpic's
   errors (groff 1.25, run as a black box; docs/dialect-notes.md,
   "Expressions").

   A variable is assigned with "=" in the innermost scope, a new one
   there if it is not; "x := e" changes the x found from the innermost
   scope out. Scopes are closed at the end of their block, and what was
   assigned in them goes with them. The outermost scope lasts from
   picture to picture.

   The results are libm's (PicMath), infinities and NaNs as they come:
   only what gpic reports as an error is one here. Each procedure that
   can fail returns Ok or the error's code, whose words Message gives. *)

IMPORT Ropes, RopeTables, PicMath;

CONST
  (* what the procedures below return *)
  Ok* = 0;
  DivisionByZero* = 1;
  ModulusByZero* = 2;
  PowerDomain* = 3;    (* (-8)^0.5 *)
  PowerRange* = 4;     (* 0^-1, 10^400, 10^-400 *)
  LogRange* = 5;       (* log(0) *)
  ExpRange* = 6;       (* exp(400), exp(-400) *)
  SqrtDomain* = 7;     (* sqrt(-1) *)

TYPE
  Variable* = POINTER TO VariableDesc;
  VariableDesc* = RECORD (RopeTables.EntryDesc)
    value*: LONGREAL
  END;

VAR
  global-: RopeTables.Table;  (* the outermost scope *)
  scope-: RopeTables.Table;   (* the innermost *)

(* Variables *)

(* The variable name, from the innermost scope out, or NIL. *)
PROCEDURE Find*(name: Ropes.Rope): Variable;
  VAR e: RopeTables.Entry;
BEGIN
  e := RopeTables.Lookup(scope, name);
  IF e = NIL THEN RETURN NIL END;
  RETURN e(Variable)
END Find;

(* name = value: in the innermost scope. *)
PROCEDURE Set*(name: Ropes.Rope; value: LONGREAL);
  VAR e: RopeTables.Entry; v: Variable;
BEGIN
  e := RopeTables.Find(scope, name);
  IF e = NIL THEN NEW(v); RopeTables.Put(scope, name, v) ELSE v := e(Variable) END;
  v.value := value
END Set;

(* Opens a scope, for a block. *)
PROCEDURE Open*;
BEGIN
  scope := RopeTables.New(scope)
END Open;

(* Closes the innermost scope, which Open opened. *)
PROCEDURE Close*;
BEGIN
  ASSERT(scope # global, 104);
  scope := scope.parent
END Close;

(* Closes every scope that Open opened: after a picture given up in a
   block. *)
PROCEDURE CloseAll*;
BEGIN
  scope := global
END CloseAll;

(* Operators and functions *)

(* r := a / b. *)
PROCEDURE Divide*(a, b: LONGREAL; VAR r: LONGREAL): INTEGER;
BEGIN
  IF b = 0 THEN RETURN DivisionByZero END;
  r := a / b; RETURN Ok
END Divide;

(* r := a % b, C's fmod: the remainder has a's sign. *)
PROCEDURE Modulus*(a, b: LONGREAL; VAR r: LONGREAL): INTEGER;
BEGIN
  IF b = 0 THEN RETURN ModulusByZero END;
  r := PicMath.Fmod(a, b); RETURN Ok
END Modulus;

(* r := a ^ b, C's pow. A NaN from numbers is out of the domain; an
   infinity from finite numbers, or 0 from finite ones of which a is
   not 0, out of range. A subnormal result is not (10^-323 is
   9.88131e-324). *)
PROCEDURE Power*(a, b: LONGREAL; VAR r: LONGREAL): INTEGER;
  VAR finite: BOOLEAN;
BEGIN
  r := PicMath.Pow(a, b);
  finite := PicMath.Finite(a) & PicMath.Finite(b);
  IF PicMath.IsNaN(r) & ~PicMath.IsNaN(a) & ~PicMath.IsNaN(b) THEN RETURN PowerDomain
  ELSIF finite & (PicMath.IsInf(r) OR (r = 0) & (a # 0)) THEN RETURN PowerRange
  END;
  RETURN Ok
END Power;

(* r := log(x), to base 10. log(0) is out of range; log of a negative
   number is a NaN, not an error. *)
PROCEDURE Log*(x: LONGREAL; VAR r: LONGREAL): INTEGER;
BEGIN
  IF x = 0 THEN RETURN LogRange END;
  r := PicMath.Log10(x); RETURN Ok
END Log;

(* r := exp(x), which is 10^x in pic: C's pow(10, x). An infinity or 0
   from a finite x is out of range. *)
PROCEDURE Exp*(x: LONGREAL; VAR r: LONGREAL): INTEGER;
BEGIN
  r := PicMath.Pow(10, x);
  IF PicMath.Finite(x) & (PicMath.IsInf(r) OR (r = 0)) THEN RETURN ExpRange END;
  RETURN Ok
END Exp;

(* r := sqrt(x). A number below 0 is out of the domain; -0 is not. *)
PROCEDURE Sqrt*(x: LONGREAL; VAR r: LONGREAL): INTEGER;
BEGIN
  IF x < 0 THEN RETURN SqrtDomain END;
  r := PicMath.Sqrt(x); RETURN Ok
END Sqrt;

(* max(a, b) and min(a, b), as C's "a > b ? a : b" and "a < b ? a : b":
   max(1, NaN) is NaN, max(NaN, 1) is 1. *)
PROCEDURE Max*(a, b: LONGREAL): LONGREAL;
BEGIN
  IF a > b THEN RETURN a ELSE RETURN b END
END Max;

PROCEDURE Min*(a, b: LONGREAL): LONGREAL;
BEGIN
  IF a < b THEN RETURN a ELSE RETURN b END
END Min;

(* msg := the words of the error code, as gpic writes them; msg has
   room for 48 characters. *)
PROCEDURE Message*(code: INTEGER; VAR msg: ARRAY OF CHAR);
BEGIN
  CASE code OF
    DivisionByZero: COPY("division by zero", msg)
  | ModulusByZero: COPY("modulus by zero", msg)
  | PowerDomain: COPY("arguments to '^' operator out of domain", msg)
  | PowerRange: COPY("result of '^' operator out of range", msg)
  | LogRange: COPY("log result out of range", msg)
  | ExpRange: COPY("exp result out of range", msg)
  | SqrtDomain: COPY("sqrt argument out of domain", msg)
  ELSE msg[0] := 0X
  END
END Message;

BEGIN
  global := RopeTables.New(NIL); scope := global
END PicExpr.
