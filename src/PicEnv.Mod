MODULE PicEnv;
(* PicEnv: pic's built-in variables, with groff 1.25's defaults (run as
   a black box; docs/dialect-notes.md, "Built-in variables"), and what
   "scale" and "reset" do to them.

   The sizes (boxht ... dashwid) are scaled: "scale = v" sets scale to v
   and each size to its default times v, and "reset size" sets it to its
   default times scale. The rest (linethick, arrowhead, maxpswid,
   maxpsht, fillval) are not. Like any variable, each is set in the
   innermost scope, so what a block does to them ends with it. *)

IMPORT Ropes, PicExpr;

CONST
  Count = 21;  (* the built-in variables, scale apart *)

TYPE
  Builtin = RECORD
    name: Ropes.Rope;
    default: LONGREAL;
    scaled: BOOLEAN
  END;

VAR
  builtins: ARRAY Count OF Builtin;
  n: INTEGER;
  scaleName: Ropes.Rope;

PROCEDURE Add(name: ARRAY OF CHAR; default: LONGREAL; scaled: BOOLEAN);
BEGIN
  builtins[n].name := Ropes.FromString(name);
  builtins[n].default := default; builtins[n].scaled := scaled;
  INC(n)
END Add;

(* The index of the built-in variable name, or -1. *)
PROCEDURE Index(name: Ropes.Rope): INTEGER;
  VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (i < n) & ~Ropes.Equal(builtins[i].name, name) DO INC(i) END;
  IF i = n THEN i := -1 END;
  RETURN i
END Index;

(* The value of the variable scale where it is found. *)
PROCEDURE Scale(): LONGREAL;
  VAR v: PicExpr.Variable;
BEGIN
  v := PicExpr.Find(scaleName);
  IF v = NIL THEN RETURN 1 END;
  RETURN v.value
END Scale;

(* Sets scale, and each size from its default. *)
PROCEDURE SetScale(s: LONGREAL);
  VAR i: INTEGER;
BEGIN
  PicExpr.Set(scaleName, s);
  FOR i := 0 TO n - 1 DO
    IF builtins[i].scaled THEN PicExpr.Set(builtins[i].name, builtins[i].default * s) END
  END
END SetScale;

(* "name = value": as PicExpr.Set, except that "scale = value" sets the
   sizes too. *)
PROCEDURE Assign*(name: Ropes.Rope; value: LONGREAL);
BEGIN
  IF Ropes.Equal(name, scaleName) THEN SetScale(value)
  ELSE PicExpr.Set(name, value)
  END
END Assign;

(* "reset": every size to its default, and scale to 1; the others are
   left as they are. *)
PROCEDURE ResetAll*;
BEGIN
  SetScale(1)
END ResetAll;

(* "reset name": a size to its default times scale, another built-in
   variable to its default, and scale as "scale = 1". Returns FALSE,
   changing nothing, if name is not a built-in variable. *)
PROCEDURE Reset*(name: Ropes.Rope): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  IF Ropes.Equal(name, scaleName) THEN SetScale(1); RETURN TRUE END;
  i := Index(name);
  IF i < 0 THEN RETURN FALSE END;
  IF builtins[i].scaled THEN PicExpr.Set(name, builtins[i].default * Scale())
  ELSE PicExpr.Set(name, builtins[i].default)
  END;
  RETURN TRUE
END Reset;

(* The value of the built-in variable name, for the objects: where it is
   found from the innermost scope out. *)
PROCEDURE Get*(name: ARRAY OF CHAR): LONGREAL;
  VAR v: PicExpr.Variable;
BEGIN
  v := PicExpr.Find(Ropes.FromString(name));
  ASSERT(v # NIL, 105);
  RETURN v.value
END Get;

(* Defines the built-in variables in the outermost scope, with their
   defaults; mppic calls it once, before the first picture. *)
PROCEDURE Init;
  VAR i: INTEGER;
BEGIN
  ASSERT(PicExpr.scope = PicExpr.global, 106);
  FOR i := 0 TO n - 1 DO PicExpr.Set(builtins[i].name, builtins[i].default) END;
  PicExpr.Set(scaleName, 1)
END Init;

BEGIN
  n := 0;
  scaleName := Ropes.FromString("scale");
  (* the sizes, scaled *)
  Add("boxht", 0.5D0, TRUE); Add("boxwid", 0.75D0, TRUE);
  Add("lineht", 0.5D0, TRUE); Add("linewid", 0.5D0, TRUE);
  Add("arcrad", 0.25D0, TRUE); Add("circlerad", 0.25D0, TRUE);
  Add("ellipseht", 0.5D0, TRUE); Add("ellipsewid", 0.75D0, TRUE);
  Add("moveht", 0.5D0, TRUE); Add("movewid", 0.5D0, TRUE);
  Add("textht", 0, TRUE); Add("textwid", 0, TRUE);
  Add("arrowht", 0.1D0, TRUE); Add("arrowwid", 0.05D0, TRUE);
  Add("dashwid", 0.05D0, TRUE); Add("boxrad", 0, TRUE);
  (* the rest *)
  Add("linethick", -1, FALSE); Add("arrowhead", 1, FALSE);
  Add("maxpswid", 8.5D0, FALSE); Add("maxpsht", 11, FALSE);
  Add("fillval", 0.5D0, FALSE);
  ASSERT(n = Count, 107);
  Init
END PicEnv.
