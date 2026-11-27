MODULE PicTablesTest;
(* Tests of PicTables: putting, finding, replacing, deleting, the order
   of iteration, scopes, and 100,000 keys. *)

IMPORT Out, Ropes, T := PicTables;

CONST Many = 100000;

TYPE
  Item = POINTER TO ItemDesc;
  ItemDesc = RECORD (T.EntryDesc) n: LONGINT END;

VAR failures: INTEGER;

PROCEDURE Report(ok: BOOLEAN; name: ARRAY OF CHAR);
BEGIN
  IF ok THEN Out.String("ok   - ") ELSE Out.String("FAIL - "); INC(failures) END;
  Out.String(name); Out.Ln
END Report;

PROCEDURE R(s: ARRAY OF CHAR): Ropes.Rope;
BEGIN RETURN Ropes.FromString(s)
END R;

(* "k" and the decimal digits of n *)
PROCEDURE Key(n: LONGINT): Ropes.Rope;
  VAR s: ARRAY 24 OF CHAR; d: ARRAY 24 OF CHAR; i, k: INTEGER;
BEGIN
  i := 0;
  REPEAT d[i] := CHR(ORD("0") + n MOD 10); n := n DIV 10; INC(i) UNTIL n = 0;
  s[0] := "k"; k := 1;
  WHILE i > 0 DO DEC(i); s[k] := d[i]; INC(k) END;
  s[k] := 0X;
  RETURN Ropes.FromString(s)
END Key;

PROCEDURE Put(t: T.Table; key: ARRAY OF CHAR; n: LONGINT): Item;
  VAR it: Item;
BEGIN
  NEW(it); it.n := n; T.Put(t, R(key), it);
  RETURN it
END Put;

(* n of the entry for key, through Lookup, or -1 if there is none *)
PROCEDURE Value(t: T.Table; key: ARRAY OF CHAR): LONGINT;
  VAR e: T.Entry;
BEGIN
  e := T.Lookup(t, R(key));
  IF e = NIL THEN RETURN -1 ELSE RETURN e(Item).n END
END Value;

(* Whether t's keys, in order, joined with ",", are want *)
PROCEDURE Order(t: T.Table; want: ARRAY OF CHAR): BOOLEAN;
  VAR e: T.Entry; r: Ropes.Rope;
BEGIN
  r := R(""); e := T.First(t);
  WHILE e # NIL DO
    IF Ropes.Length(r) > 0 THEN r := Ropes.AppendChar(r, ",") END;
    r := Ropes.Cat(r, e.key); e := T.Next(e)
  END;
  RETURN Ropes.EqualString(r, want)
END Order;

PROCEDURE Basic;
  VAR t: T.Table; a, b: Item;
BEGIN
  t := T.New(NIL);
  Report((t.count = 0) & (T.First(t) = NIL) & (T.Find(t, R("x")) = NIL), "empty table");
  a := Put(t, "x", 1); b := Put(t, "y", 2); a := Put(t, "z", 3);
  Report((t.count = 3) & (Value(t, "x") = 1) & (Value(t, "y") = 2)
    & (Value(t, "z") = 3), "put and find");
  Report(Value(t, "w") = -1, "missing key");
  Report(Value(t, "") = -1, "empty key missing");
  a := Put(t, "", 9);
  Report(Value(t, "") = 9, "empty key");
  Report(Order(t, "x,y,z,"), "insertion order");
  a := Put(t, "y", 20);
  Report((t.count = 4) & (Value(t, "y") = 20) & (T.Find(t, R("y")) = a)
    & Order(t, "x,y,z,"), "replace keeps the place");
  Report(T.Find(t, Ropes.Cat(R("y"), R(""))) = a, "key found by value, not identity");
  Report(T.Delete(t, R("x")) & (t.count = 3) & (Value(t, "x") = -1)
    & Order(t, "y,z,"), "delete first");
  Report(T.Delete(t, R("")) & Order(t, "y,z"), "delete last");
  Report(~T.Delete(t, R("x")) & (t.count = 2), "delete missing");
  b := Put(t, "x", 5);
  Report(Order(t, "y,z,x") & (Value(t, "x") = 5), "put again after delete goes last");
  Report(T.Delete(t, R("z")) & Order(t, "y,x"), "delete middle");
  Report(T.Delete(t, R("y")) & T.Delete(t, R("x")) & (t.count = 0)
    & (T.First(t) = NIL), "delete all")
END Basic;

PROCEDURE DeleteWhileIterating;
  VAR t: T.Table; it: Item; e, next: T.Entry; i: LONGINT; ok: BOOLEAN;
BEGIN
  t := T.New(NIL);
  FOR i := 0 TO 9 DO NEW(it); it.n := i; T.Put(t, Key(i), it) END;
  e := T.First(t);
  WHILE e # NIL DO
    next := T.Next(e);
    IF ~ODD(e(Item).n) THEN ok := T.Delete(t, e.key) END;
    e := next
  END;
  Report(Order(t, "k1,k3,k5,k7,k9") & (t.count = 5), "delete while iterating")
END DeleteWhileIterating;

PROCEDURE Scopes;
  VAR outer, inner, innermost: T.Table; a: Item;
BEGIN
  outer := T.New(NIL); inner := T.New(outer); innermost := T.New(inner);
  a := Put(outer, "a", 1); a := Put(outer, "b", 2); a := Put(inner, "b", 3);
  Report((innermost.parent = inner) & (inner.parent = outer) & (outer.parent = NIL),
    "parents");
  Report((Value(innermost, "a") = 1) & (Value(innermost, "b") = 3)
    & (Value(outer, "b") = 2), "lookup through parents");
  Report((T.Find(innermost, R("a")) = NIL) & (T.Find(inner, R("a")) = NIL),
    "find looks only in the table");
  Report((Value(inner, "c") = -1), "lookup misses in every scope");
  Report(T.Delete(inner, R("b")) & (Value(innermost, "b") = 2), "inner delete uncovers outer");
  Report(~T.Delete(inner, R("a")) & (Value(inner, "a") = 1), "delete does not reach parents")
END Scopes;

PROCEDURE ManyKeys;
  VAR t: T.Table; it: Item; e: T.Entry; i: LONGINT; ok: BOOLEAN;
BEGIN
  t := T.New(NIL);
  FOR i := 0 TO Many - 1 DO NEW(it); it.n := i; T.Put(t, Key(i), it) END;
  Report(t.count = Many, "100000 keys: count");
  ok := TRUE; i := 0;
  WHILE ok & (i < Many) DO
    e := T.Find(t, Key(i)); ok := (e # NIL) & (e(Item).n = i); INC(i)
  END;
  Report(ok, "100000 keys: each found");
  ok := TRUE; i := 0; e := T.First(t);
  WHILE ok & (e # NIL) DO ok := e(Item).n = i; INC(i); e := T.Next(e) END;
  Report(ok & (i = Many), "100000 keys: in order");
  Report(T.Find(t, Key(Many)) = NIL, "100000 keys: one more missing");
  ok := TRUE; i := 0;
  WHILE ok & (i < Many) DO ok := T.Delete(t, Key(i)); INC(i, 2) END;
  Report(ok & (t.count = Many DIV 2), "100000 keys: delete half");
  ok := TRUE; i := 0;
  WHILE ok & (i < Many) DO ok := (T.Find(t, Key(i)) = NIL) = ~ODD(i); INC(i) END;
  Report(ok, "100000 keys: the rest found")
END ManyKeys;

BEGIN
  failures := 0;
  Basic; DeleteWhileIterating; Scopes; ManyKeys;
  IF failures > 0 THEN Out.Int(failures, 0); Out.String(" failed"); Out.Ln END
END PicTablesTest.
