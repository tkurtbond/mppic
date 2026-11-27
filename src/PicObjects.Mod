MODULE PicObjects;
(* PicObjects: pic's objects, placed one after another as groff 1.25's
   pic places them (run as a black box; docs/dialect-notes.md,
   "Placement").

   A picture starts at (0, 0), going right. An object is described by a
   Spec, which the parser fills from its attributes, and Make places it
   at Here: a box, circle, ellipse or text with its entry side there, a
   line, arrow, spline or move starting there, an arc turning a quarter
   counter-clockwise from there. Here becomes the object's exit point,
   and after a line or an arc the direction may change. The objects of
   the picture are kept in order, first to last, for the output.

   What the parser does not follow yet (at, from, to, with, by, then,
   chop, same, cw, polygons: Phase 5) it records in the Spec as
   "inexact": the object is placed as if it were not there, and Here is
   lost, not known, until the picture ends or a "{ }" that saved it
   before restores it. So it is after a "[ ]" block (Lose). *)

IMPORT Ropes, PicEnv;

CONST
  (* the kinds of object *)
  Box* = 0; Circle* = 1; Ellipse* = 2; Arc* = 3; Line* = 4; Arrow* = 5;
  Spline* = 6; Move* = 7; Text* = 8;

  (* the directions, counter-clockwise from right *)
  Right* = 0; Up* = 1; Left* = 2; Down* = 3;
  None* = -1;  (* no direction given *)

  badKind = 108;  (* HALT: Make was given a kind it does not have *)

TYPE
  Point* = RECORD x*, y*: LONGREAL END;

  (* A string in or beside an object. *)
  String* = POINTER TO StringDesc;
  StringDesc* = RECORD
    text*: Ropes.Rope;
    next*: String
  END;

  Object* = POINTER TO ObjectDesc;
  ObjectDesc* = RECORD
    kind*: INTEGER;
    start*, end*: Point;   (* where it was entered and left *)
    strings*: String;      (* first to last *)
    next*: Object          (* the next in the picture *)
  END;

  (* A box, circle, ellipse or text: its center and size. A circle's
     wid and ht are its diameter. *)
  Closed* = POINTER TO ClosedDesc;
  ClosedDesc* = RECORD (ObjectDesc)
    center*: Point;
    wid*, ht*: LONGREAL
  END;

  (* An arc: its center and radius, from start to end counter-
     clockwise. *)
  ArcObject* = POINTER TO ArcDesc;
  ArcDesc* = RECORD (ObjectDesc)
    center*: Point;
    rad*: LONGREAL
  END;

  (* A line, arrow, spline or move: from start to end. *)
  Linear* = POINTER TO LinearDesc;
  LinearDesc* = RECORD (ObjectDesc) END;

  (* What the attributes say of an object, before it is placed. *)
  Spec* = RECORD
    kind*: INTEGER;
    wid*, ht*, rad*: LONGREAL;
    haveWid*, haveHt*, haveRad*: BOOLEAN;
    dir*: INTEGER;          (* the last direction given, or None *)
    move*: Point;           (* a line's: the sum of its vectors *)
    haveMove*: BOOLEAN;     (* whether a vector was given *)
    strings*, lastString: String;
    count*: INTEGER;        (* how many strings *)
    inexact*: BOOLEAN       (* whether an attribute is not followed yet *)
  END;

  (* The position and direction, as "{ }" saves them. *)
  State* = RECORD
    here*: Point;
    dir*: INTEGER;
    lost*: BOOLEAN
  END;

VAR
  here-: Point;     (* Here *)
  dir-: INTEGER;    (* the current direction *)
  lost-: BOOLEAN;   (* whether here and dir are not known *)
  first-, last-: Object;  (* the picture's objects *)

(* Starts a picture: no objects, at (0, 0) going right. *)
PROCEDURE Start*;
BEGIN
  here.x := 0; here.y := 0; dir := Right; lost := FALSE; first := NIL; last := NIL
END Start;

(* Here and the direction are not known: after something not followed
   yet. *)
PROCEDURE Lose*;
BEGIN
  lost := TRUE
END Lose;

(* Sets the current direction: "up", "down", "left" or "right". *)
PROCEDURE SetDirection*(d: INTEGER);
BEGIN
  dir := d
END SetDirection;

(* s := the position and direction. *)
PROCEDURE Save*(VAR s: State);
BEGIN
  s.here := here; s.dir := dir; s.lost := lost
END Save;

(* Restores the position and direction that Save gave. *)
PROCEDURE Restore*(VAR s: State);
BEGIN
  here := s.here; dir := s.dir; lost := s.lost
END Restore;

(* Whether d is up or down. *)
PROCEDURE Vertical(d: INTEGER): BOOLEAN;
BEGIN
  RETURN (d = Up) OR (d = Down)
END Vertical;

(* p := the vector of length len in direction d. *)
PROCEDURE Along(d: INTEGER; len: LONGREAL; VAR p: Point);
BEGIN
  p.x := 0; p.y := 0;
  CASE d OF
    Right: p.x := len
  | Up: p.y := len
  | Left: p.x := -len
  | Down: p.y := -len
  END
END Along;

(* Specs *)

(* Starts the Spec of an object of the kind given. *)
PROCEDURE Begin*(VAR s: Spec; kind: INTEGER);
BEGIN
  s.kind := kind; s.wid := 0; s.ht := 0; s.rad := 0;
  s.haveWid := FALSE; s.haveHt := FALSE; s.haveRad := FALSE;
  s.dir := None; s.move.x := 0; s.move.y := 0; s.haveMove := FALSE;
  s.strings := NIL; s.lastString := NIL; s.count := 0; s.inexact := FALSE
END Begin;

(* "ht e", "wid e": as given, even below 0. *)
PROCEDURE SetHeight*(VAR s: Spec; e: LONGREAL);
BEGIN
  s.ht := e; s.haveHt := TRUE
END SetHeight;

PROCEDURE SetWidth*(VAR s: Spec; e: LONGREAL);
BEGIN
  s.wid := e; s.haveWid := TRUE
END SetWidth;

(* "rad e", and "diam e" as "rad e/2": the last given counts. *)
PROCEDURE SetRadius*(VAR s: Spec; e: LONGREAL);
BEGIN
  s.rad := e; s.haveRad := TRUE
END SetRadius;

(* The length a line goes in direction d by default. *)
PROCEDURE DefaultLength(kind, d: INTEGER): LONGREAL;
BEGIN
  IF kind = Move THEN
    IF Vertical(d) THEN RETURN PicEnv.Get("moveht") ELSE RETURN PicEnv.Get("movewid") END
  ELSIF Vertical(d) THEN RETURN PicEnv.Get("lineht")
  ELSE RETURN PicEnv.Get("linewid")
  END
END DefaultLength;

(* "up", "down", "left" or "right" as an attribute, followed by e if
   given is TRUE: a line goes that way by e, or by its default length;
   an arc starts that way. *)
PROCEDURE SetDirectionOf*(VAR s: Spec; d: INTEGER; given: BOOLEAN; e: LONGREAL);
  VAR p: Point;
BEGIN
  IF ~given THEN e := DefaultLength(s.kind, d) END;
  Along(d, e, p);
  s.move.x := s.move.x + p.x; s.move.y := s.move.y + p.y;
  s.haveMove := TRUE; s.dir := d
END SetDirectionOf;

(* A bare expression e: a line goes by e along the last direction given,
   or the current one. *)
PROCEDURE AddLength*(VAR s: Spec; e: LONGREAL);
  VAR p: Point; d: INTEGER;
BEGIN
  d := s.dir; IF d = None THEN d := dir END;
  Along(d, e, p);
  s.move.x := s.move.x + p.x; s.move.y := s.move.y + p.y;
  s.haveMove := TRUE
END AddLength;

(* A string, in or beside the object. *)
PROCEDURE AddString*(VAR s: Spec; text: Ropes.Rope);
  VAR t: String;
BEGIN
  NEW(t); t.text := text; t.next := NIL;
  IF s.lastString = NIL THEN s.strings := t ELSE s.lastString.next := t END;
  s.lastString := t; INC(s.count)
END AddString;

(* Placing *)

PROCEDURE Append(o: Object);
BEGIN
  o.next := NIL;
  IF last = NIL THEN first := o ELSE last.next := o END;
  last := o
END Append;

(* A closed object of size wid by ht, with its entry side at Here. *)
PROCEDURE PlaceClosed(VAR s: Spec; wid, ht: LONGREAL; VAR o: Object);
  VAR c: Closed; half: Point;
BEGIN
  NEW(c); c.wid := wid; c.ht := ht;
  IF Vertical(dir) THEN Along(dir, ht / 2, half) ELSE Along(dir, wid / 2, half) END;
  c.start := here;
  c.center.x := here.x + half.x; c.center.y := here.y + half.y;
  c.end.x := c.center.x + half.x; c.end.y := c.center.y + half.y;
  here := c.end; o := c
END PlaceClosed;

(* A quarter arc counter-clockwise from Here, starting in direction d. *)
PROCEDURE PlaceArc(VAR s: Spec; VAR o: Object);
  VAR a: ArcObject; d: INTEGER; r: LONGREAL; p: Point;
BEGIN
  NEW(a);
  IF s.haveRad THEN r := s.rad ELSE r := PicEnv.Get("arcrad") END;
  d := s.dir; IF d = None THEN d := dir END;
  a.rad := r; a.start := here;
  Along((d + 1) MOD 4, r, p);
  a.center.x := here.x + p.x; a.center.y := here.y + p.y;
  Along(d, r, p);
  a.end.x := a.center.x + p.x; a.end.y := a.center.y + p.y;
  here := a.end; dir := (d + 1) MOD 4; o := a
END PlaceArc;

(* A line from Here by its vectors, or by its default length in the
   current direction. *)
PROCEDURE PlaceLinear(VAR s: Spec; VAR o: Object);
  VAR l: Linear; p: Point;
BEGIN
  NEW(l); l.start := here;
  IF s.haveMove THEN p := s.move ELSE Along(dir, DefaultLength(s.kind, dir), p) END;
  l.end.x := here.x + p.x; l.end.y := here.y + p.y;
  here := l.end;
  IF s.dir # None THEN dir := s.dir END;
  o := l
END PlaceLinear;

(* Places the object s describes, at Here, and adds it to the picture;
   o is the object. *)
PROCEDURE Make*(VAR s: Spec; VAR o: Object);
  VAR wid, ht: LONGREAL;
BEGIN
  CASE s.kind OF
    Box:
      IF s.haveWid THEN wid := s.wid ELSE wid := PicEnv.Get("boxwid") END;
      IF s.haveHt THEN ht := s.ht ELSE ht := PicEnv.Get("boxht") END;
      PlaceClosed(s, wid, ht, o)
  | Circle:
      IF s.haveRad THEN wid := 2 * s.rad ELSE wid := 2 * PicEnv.Get("circlerad") END;
      PlaceClosed(s, wid, wid, o)
  | Ellipse:
      IF s.haveWid THEN wid := s.wid ELSE wid := PicEnv.Get("ellipsewid") END;
      IF s.haveHt THEN ht := s.ht ELSE ht := PicEnv.Get("ellipseht") END;
      PlaceClosed(s, wid, ht, o)
  | Text:
      IF s.haveWid THEN wid := s.wid ELSE wid := PicEnv.Get("textwid") END;
      IF s.haveHt THEN ht := s.ht ELSE ht := PicEnv.Get("textht") * s.count END;
      PlaceClosed(s, wid, ht, o)
  | Arc: PlaceArc(s, o)
  | Line, Arrow, Spline, Move: PlaceLinear(s, o)
  ELSE HALT(badKind)
  END;
  o.kind := s.kind; o.strings := s.strings;
  IF s.inexact THEN lost := TRUE END;
  Append(o)
END Make;

BEGIN
  Start
END PicObjects.
