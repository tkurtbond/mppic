MODULE PicTables;
(* PicTables: maps from Ropes to entries, for pic's variables, labels,
   macros and the like.

   A table hashes its keys with Ropes.Hash into chains (open hashing),
   and doubles its buckets when it holds more entries than three
   quarters of them. It also keeps its entries in the order they were
   put in, which is the order First and Next give them. An entry is a
   record the caller extends from EntryDesc with what it needs.

   A table may have a parent: Find looks only in the table itself,
   Lookup in it and then in its parents, as pic looks up a name in a
   [ ] block and then outside it. *)

IMPORT Ropes;

CONST
  InitialSize = 16;  (* buckets in a new table; always a power of two *)

TYPE
  Table* = POINTER TO TableDesc;
  Entry* = POINTER TO EntryDesc;
  EntryDesc* = RECORD
    key-: Ropes.Rope;
    hash: HUGEINT;
    chain: Entry;        (* the next in the same bucket *)
    prev, next: Entry;   (* the order they were put in *)
    owner: Table         (* the table it is in, or NIL *)
  END;

  Buckets = POINTER TO ARRAY OF Entry;

  TableDesc* = RECORD
    parent-: Table;
    count-: LONGINT;     (* how many entries *)
    buckets: Buckets;
    first, last: Entry
  END;

(* Makes an empty table with the parent parent, or none if it is NIL. *)
PROCEDURE New*(parent: Table): Table;
  VAR t: Table;
BEGIN
  NEW(t); t.parent := parent; t.count := 0;
  NEW(t.buckets, InitialSize);
  t.first := NIL; t.last := NIL;
  RETURN t
END New;

PROCEDURE Index(t: Table; hash: HUGEINT): LONGINT;
BEGIN
  RETURN SHORT(hash MOD LEN(t.buckets^))
END Index;

(* Doubles t's buckets and spreads its entries over them again. *)
PROCEDURE Grow(t: Table);
  VAR old: Buckets; e, next: Entry; i, j: LONGINT;
BEGIN
  old := t.buckets;
  NEW(t.buckets, 2 * LEN(old^));
  FOR i := 0 TO LEN(old^) - 1 DO
    e := old[i];
    WHILE e # NIL DO
      next := e.chain; j := Index(t, e.hash);
      e.chain := t.buckets[j]; t.buckets[j] := e;
      e := next
    END
  END
END Grow;

PROCEDURE FindHashed(t: Table; key: Ropes.Rope; hash: HUGEINT): Entry;
  VAR e: Entry;
BEGIN
  e := t.buckets[Index(t, hash)];
  WHILE (e # NIL) & ~((e.hash = hash) & Ropes.Equal(e.key, key)) DO e := e.chain END;
  RETURN e
END FindHashed;

(* The entry for key in t itself, or NIL if there is none. *)
PROCEDURE Find*(t: Table; key: Ropes.Rope): Entry;
BEGIN
  RETURN FindHashed(t, key, Ropes.Hash(key))
END Find;

(* The entry for key in t or, if there is none, in its nearest parent
   that has one; NIL if none has. *)
PROCEDURE Lookup*(t: Table; key: Ropes.Rope): Entry;
  VAR e: Entry; hash: HUGEINT;
BEGIN
  hash := Ropes.Hash(key); e := NIL;
  WHILE (t # NIL) & (e = NIL) DO e := FindHashed(t, key, hash); t := t.parent END;
  RETURN e
END Lookup;

(* Takes e out of t's bucket chain. *)
PROCEDURE Unchain(t: Table; e: Entry);
  VAR p: Entry; i: LONGINT;
BEGIN
  i := Index(t, e.hash);
  IF t.buckets[i] = e THEN t.buckets[i] := e.chain
  ELSE
    p := t.buckets[i];
    WHILE p.chain # e DO p := p.chain END;
    p.chain := e.chain
  END;
  e.chain := NIL
END Unchain;

(* Puts e into t under key. If t already has an entry for key, e takes
   its place, in the order too, and the old entry leaves the table;
   otherwise e goes last. e must not be in a table. *)
PROCEDURE Put*(t: Table; key: Ropes.Rope; e: Entry);
  VAR old: Entry; i: LONGINT;
BEGIN
  ASSERT(e.owner = NIL, 101);
  e.key := key; e.hash := Ropes.Hash(key);
  old := FindHashed(t, key, e.hash);
  IF old # NIL THEN
    Unchain(t, old);
    e.prev := old.prev; e.next := old.next;
    IF e.prev = NIL THEN t.first := e ELSE e.prev.next := e END;
    IF e.next = NIL THEN t.last := e ELSE e.next.prev := e END;
    old.prev := NIL; old.next := NIL; old.owner := NIL
  ELSE
    IF t.count >= LEN(t.buckets^) DIV 4 * 3 THEN Grow(t) END;
    e.prev := t.last; e.next := NIL;
    IF t.last = NIL THEN t.first := e ELSE t.last.next := e END;
    t.last := e;
    INC(t.count)
  END;
  i := Index(t, e.hash);
  e.chain := t.buckets[i]; t.buckets[i] := e;
  e.owner := t
END Put;

(* Takes the entry for key out of t itself, and says whether there was
   one. The entry's Next stays as it was, so a loop over First and Next
   may delete the entry it is at. *)
PROCEDURE Delete*(t: Table; key: Ropes.Rope): BOOLEAN;
  VAR e: Entry;
BEGIN
  e := Find(t, key);
  IF e # NIL THEN
    Unchain(t, e);
    IF e.prev = NIL THEN t.first := e.next ELSE e.prev.next := e.next END;
    IF e.next = NIL THEN t.last := e.prev ELSE e.next.prev := e.prev END;
    e.prev := NIL; e.owner := NIL;
    DEC(t.count)
  END;
  RETURN e # NIL
END Delete;

(* t's first entry, in the order they were put in; NIL if it is empty. *)
PROCEDURE First*(t: Table): Entry;
BEGIN
  RETURN t.first
END First;

(* The entry after e in its table, or NIL after the last. *)
PROCEDURE Next*(e: Entry): Entry;
BEGIN
  RETURN e.next
END Next;

END PicTables.
