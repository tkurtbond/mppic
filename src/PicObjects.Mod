MODULE PicObjects;
(* PicObjects: pic's objects, placed as groff 1.25's pic places them
   (run as a black box; docs/dialect-notes.md, "Placement").

   A picture starts at (0, 0), going right. An object is described by a
   Spec, which the parser fills from its attributes, and Make places it
   and adds it to the picture.

   - A box, circle, ellipse or text has its entry side at Here, or its
     center, or the corner "with" names, at the place "at" gives. Here
     becomes its exit point. "from", "to", "by" and "then" do nothing to
     it.
   - A line, arrow, spline, move or polygon is a path of segments, from
     Here or "from"'s place, each to "to"'s place if it has one, and then
     by its vectors (directions, "by", bare lengths); "then" ends one.
     A segment given nothing goes the default length in the last
     direction given, or the current one, or, at the end, as the last
     line or move did if "same" is given. "at" moves the path so that
     its start, or the point "with" names, is there. "chop" cuts a
     line's ends. Here becomes its end, and the direction the last one
     given in it.
   - An arc goes from Here or "from" to "to", or turns a quarter, counter-
     clockwise or "cw", from its start. Its center is on the
     perpendicular bisector of its chord, as far from the chord's middle
     as its radius allows, or at the middle; or, a quirk of groff's, at
     "at"'s place, whatever its ends.

   An object keeps what its drawing needs, as it was when the object
   was made: invis, its thickness, its arrowheads, and arrowwid,
   arrowht and arrowhead, whether it is dashed or dotted, and dashwid
   if not given a length, and its fill, and fillval if not given one. An arrow is a line with "->" unless it is
   given heads of its own; a polygon has none.

   - A "[ ]" block is laid out from (0, 0), in the direction there is
     (OpenBlock), and is then a box around its objects (CloseBlock),
     placed as a box is, of that size or the wid and ht it is given
     (MakeBlock); its objects, and the positions its labels name, move
     with it. Its corners are its box's; its start and end its center.
   - A box with "rad", or boxrad if it is given none, has rounded
     corners, of a radius at most half its smaller side; one with
     "xslanted" or "yslanted" is a parallelogram, unless it is rounded.
     "same" copies neither.

   What the parser cannot follow (a place it cannot know) it records in
   the Spec as "inexact": the object is placed, but Here is lost, not
   known, until the picture ends or a "{ }" that saved it before
   restores it (Lose). An object placed while Here is lost, or from an
   inexact Spec, is not known either (its unknown), nor is a block
   that holds one.

   Labels name objects, or positions. They are kept from one picture
   to the next, as groff keeps them; one that named an object in the
   picture before names that object's place (Origin) after it. A "[ ]"
   block has labels of its own, which are seen only in it and through
   it ("B.A", FindIn), and its objects are not counted by "last" and
   "nth" after it ends. *)

IMPORT Ropes, RopeTables, PicEnv, PicMath, PicInput;

CONST
  (* the kinds of object *)
  Box* = 0; Circle* = 1; Ellipse* = 2; Arc* = 3; Line* = 4; Arrow* = 5;
  Spline* = 6; Move* = 7; Text* = 8; Polygon* = 9;
  Block* = 10;  (* a "[ ]" block *)

  (* the directions, counter-clockwise from right *)
  Right* = 0; Up* = 1; Left* = 2; Down* = 3;
  None* = -1;  (* no direction given *)

  (* the ends an arrowhead may be on, a SET of: *)
  StartHead* = 0;  (* "<-" *)
  EndHead* = 1;    (* "->" *)

  (* how a string is placed, a SET of at most one of LJust and RJust
     and one of Above and Below; none is centred *)
  LJust* = 0; RJust* = 1; Above* = 2; Below* = 3;

  (* how an object's outline is drawn *)
  Solid* = 0; Dashed* = 1; Dotted* = 2;

  (* an object's corners, numbered as PicLexer's *)
  N* = 0; NE* = 1; E* = 2; SE* = 3; S* = 4; SW* = 5; W* = 6; NW* = 7;
  C* = 8; StartCorner* = 9; EndCorner* = 10;

  (* what "with" names *)
  ByNone = 0; ByCorner = 1; ByVertex = 2; ByMid = 3; ByPoint = 4;
  ByPath = 5;  (* a block's place, ".A", that the parser finds *)

  badKind = 108;  (* HALT: Make was given a kind it does not have *)

TYPE
  Point* = RECORD x*, y*: LONGREAL END;
  Points* = POINTER TO ARRAY OF Point;

  (* A string in or beside an object. *)
  String* = POINTER TO StringDesc;
  StringDesc* = RECORD
    text*: Ropes.Rope;
    just*: SET;      (* LJust, RJust, Above, Below *)
    file*: PicInput.Name;
    line*: LONGINT;  (* where it was given, for messages about it *)
    next*: String
  END;

  Object* = POINTER TO ObjectDesc;
  ObjectDesc* = RECORD
    kind*: INTEGER;
    start*, end*: Point;   (* where it was entered and left *)
    strings*: String;      (* first to last *)
    count*: INTEGER;       (* how many strings *)
    invis*: BOOLEAN;       (* "invis": only its strings are drawn *)
    thick*: LONGREAL;      (* its thickness in points, or linethick's *)
    heads*: SET;           (* its arrowheads: StartHead, EndHead *)
    headWid*, headHt*: LONGREAL;  (* arrowwid and arrowht when made *)
    solid*: BOOLEAN;       (* arrowhead # 0 when made: solid heads *)
    dash*: INTEGER;        (* Solid, Dashed or Dotted *)
    dashLen*: LONGREAL;    (* its dashes' length, or dots' spacing *)
    fill*: BOOLEAN;        (* whether it is filled *)
    fillVal*: LONGREAL;    (* how dark: 0 white, 1 black *)
    stroke*: Ropes.Rope;   (* the colour of its lines, heads and strings, or NIL *)
    shaded*: BOOLEAN;      (* whether it has a fill colour, shade *)
    shade*: Ropes.Rope;    (* the fill colour; NIL (empty) is black *)
    aligned*: BOOLEAN;     (* "aligned": its strings turned along it *)
    unknown*: BOOLEAN;     (* whether where it is is not known *)
    inner*: BOOLEAN;       (* in a [ ] block that has ended *)
    next*: Object          (* the next in the picture *)
  END;

  (* A box, circle, ellipse or text: its center and size. A circle's
     wid and ht are its diameter. A box may have rounded corners, of
     radius rad, or be slanted, its top xslant to the right of its
     bottom and its right side yslant above its left; others have
     neither. *)
  Closed* = POINTER TO ClosedDesc;
  ClosedDesc* = RECORD (ObjectDesc)
    center*: Point;
    wid*, ht*: LONGREAL;
    rad*: LONGREAL;            (* 0, or at most half its smaller side *)
    xslant*, yslant*: LONGREAL
  END;

  (* An arc: its center and radius (the distance from its start to its
     center), from start to end, counter-clockwise, or clockwise if cw. *)
  ArcObject* = POINTER TO ArcDesc;
  ArcDesc* = RECORD (ObjectDesc)
    center*: Point;
    rad*: LONGREAL;
    cw*: BOOLEAN
  END;

  (* A "[ ]" block: a box around its objects, which come before it in
     the picture, from first to the one before it (none if first is the
     block itself), and the labels set in it. *)
  BlockObject* = POINTER TO BlockDesc;
  BlockDesc* = RECORD (ClosedDesc)
    labels*: RopeTables.Table;
    first: Object
  END;

  (* A line, arrow, spline, move or polygon: through points[0 .. n-1],
     start to end; a polygon's last side goes back to points[0]. *)
  Linear* = POINTER TO LinearDesc;
  LinearDesc* = RECORD (ObjectDesc)
    points*: Points;
    n*: INTEGER
  END;

  (* A segment of a path: to "to" if haveTo, else from the point before,
     then by rel. given: whether anything was given for it. *)
  Segment = RECORD
    to, rel: Point;
    haveTo, given: BOOLEAN
  END;
  Segments = POINTER TO ARRAY OF Segment;

  (* What the attributes say of an object, before it is placed. *)
  Spec* = RECORD
    kind*: INTEGER;
    wid*, ht*, rad*: LONGREAL;
    haveWid*, haveHt*, haveRad*: BOOLEAN;
    dir*: INTEGER;          (* the last direction given, or None *)
    segs: Segments;         (* a path's: segs[0 .. nsegs-1] *)
    nsegs: INTEGER;
    from, at, to: Point;    (* "from", "at", and the last "to" *)
    haveFrom, haveAt, haveTo: BOOLEAN;
    atLast: BOOLEAN;        (* whether "at" came after the last "from" *)
    with: INTEGER;          (* what "with" names: ByNone ... *)
    withX, withY: INTEGER;  (* ByCorner: the corners for x and for y *)
    withN: LONGREAL;        (* ByVertex, ByMid: which *)
    withP: Point;           (* ByPoint: from the start, or center *)
    same, cw: BOOLEAN;      (* "same", and "cw" if the last of cw, ccw *)
    chops: INTEGER;         (* how many "chop"s *)
    chop0, chop1: LONGREAL; (* the first's and the last's lengths *)
    bare0, bare1: BOOLEAN;  (* whether they were given none *)
    strings*, lastString: String;
    count*: INTEGER;        (* how many strings *)
    invis*: BOOLEAN;        (* "invis" *)
    thick*: LONGREAL;       (* "thick e" *)
    haveThick*: BOOLEAN;
    heads*: SET;            (* "<-", "->", "<->" *)
    dash*: INTEGER;         (* Solid, Dashed, or Dotted if any "dotted" *)
    dashLen*: LONGREAL;     (* the last "dashed e" or "dotted e" *)
    haveDashLen*: BOOLEAN;  (* whether the last of them had an e *)
    fill*: BOOLEAN;         (* "fill", "filled" *)
    fillVal*: LONGREAL;     (* the last "fill e" *)
    haveFillVal*: BOOLEAN;  (* whether every "fill" had an e *)
    stroke*, shade*: Ropes.Rope;  (* the last colours given; NIL: none or empty *)
    shaded*: BOOLEAN;       (* whether a fill colour was given *)
    xslant*, yslant*: LONGREAL;  (* "xslanted e", "yslanted e" *)
    haveSlant*: BOOLEAN;    (* whether either was given *)
    aligned*: BOOLEAN;      (* "aligned" *)
    inexact*: BOOLEAN       (* whether an attribute could not be followed *)
  END;

  (* What a "command" gives, to be written in the picture after the
     object after (before the first if it is NIL). *)
  Command* = POINTER TO CommandDesc;
  CommandDesc* = RECORD
    text*: Ropes.Rope;
    after*: Object;
    next*: Command
  END;

  (* A label: the object it names, or, if obj is NIL, the position p;
     known is whether that is known. *)
  Label* = POINTER TO LabelDesc;
  LabelDesc* = RECORD (RopeTables.EntryDesc)
    obj*: Object;
    p*: Point;          (* the position, if obj is NIL *)
    known*: BOOLEAN
  END;

  (* What a "[ ]" block saves while it is read: the labels' scope
     around it, and the last object before it. *)
  Scope* = RECORD
    labels: RopeTables.Table;
    last: Object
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
  commands-: Command;     (* the picture's commands, first to last *)
  lastCommand: Command;

  (* What "same" copies: the last box's, circle's, ellipse's, line's
     (a line, arrow, spline or polygon) and move's, if there has been
     one, in this picture or one before. *)
  sameBox, sameCircle, sameEllipse, sameLine, sameMove: BOOLEAN;
  boxWid, boxHt, circleRad, ellipseWid, ellipseHt: LONGREAL;
  lineVec, moveVec: Point;  (* from start to end *)

  globalLabels: RopeTables.Table;  (* the labels outside any block *)
  labels: RopeTables.Table;        (* the innermost block's *)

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

(* m := the point halfway from a to b. *)
PROCEDURE Middle(a, b: Point; VAR m: Point);
BEGIN
  m.x := (a.x + b.x) / 2; m.y := (a.y + b.y) / 2
END Middle;

PROCEDURE Distance(a, b: Point): LONGREAL;
BEGIN
  RETURN PicMath.Sqrt((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y))
END Distance;

(* Specs *)

PROCEDURE ClearSegment(VAR g: Segment);
BEGIN
  g.to.x := 0; g.to.y := 0; g.rel := g.to; g.haveTo := FALSE; g.given := FALSE
END ClearSegment;

(* Starts the Spec of an object of the kind given. *)
PROCEDURE Begin*(VAR s: Spec; kind: INTEGER);
BEGIN
  s.kind := kind; s.wid := 0; s.ht := 0; s.rad := 0;
  s.haveWid := FALSE; s.haveHt := FALSE; s.haveRad := FALSE;
  s.dir := None;
  NEW(s.segs, 4); s.nsegs := 1; ClearSegment(s.segs[0]);
  s.from.x := 0; s.from.y := 0; s.at := s.from; s.to := s.from;
  s.haveFrom := FALSE; s.haveAt := FALSE; s.haveTo := FALSE; s.atLast := FALSE;
  s.with := ByNone; s.withX := C; s.withY := C; s.withN := 0; s.withP := s.from;
  s.same := FALSE; s.cw := FALSE;
  s.chops := 0; s.chop0 := 0; s.chop1 := 0; s.bare0 := FALSE; s.bare1 := FALSE;
  s.strings := NIL; s.lastString := NIL; s.count := 0;
  s.invis := FALSE; s.thick := 0; s.haveThick := FALSE; s.heads := {};
  s.dash := Solid; s.dashLen := 0; s.haveDashLen := FALSE;
  s.fill := FALSE; s.fillVal := 0; s.haveFillVal := FALSE;
  s.stroke := NIL; s.shade := NIL; s.shaded := FALSE;
  s.xslant := 0; s.yslant := 0; s.haveSlant := FALSE; s.aligned := FALSE;
  s.inexact := FALSE
END Begin;

(* "dashed" or "dotted" (dotted, TRUE), with e if given: the length of
   the dashes, or the dots' spacing; without, dashwid's when the object
   is made. As groff's: the last length given is used, and "dotted"
   anywhere wins over "dashed". *)
PROCEDURE SetDash*(VAR s: Spec; dotted, given: BOOLEAN; e: LONGREAL);
BEGIN
  IF dotted THEN s.dash := Dotted ELSIF s.dash = Solid THEN s.dash := Dashed END;
  s.dashLen := e; s.haveDashLen := given
END SetDash;

(* "fill" or "filled", with e if given: how dark, from 0 (white) to 1
   (black); without, fillval's when the object is made. As groff: a
   "fill" without e anywhere among the attributes gives fillval's;
   otherwise the last e is used. *)
PROCEDURE SetFill*(VAR s: Spec; given: BOOLEAN; e: LONGREAL);
BEGIN
  IF ~s.fill OR s.haveFillVal THEN  (* no "fill" without e yet *)
    s.haveFillVal := given; IF given THEN s.fillVal := e END
  END;
  s.fill := TRUE
END SetFill;

(* "color", "colour", "colored", "coloured" name: the colour of the
   object's lines and strings and what it is filled with; a box,
   circle, ellipse or polygon is filled. As groff's, the last colour
   given for each wins. *)
PROCEDURE SetColour*(VAR s: Spec; name: Ropes.Rope);
BEGIN
  s.stroke := name; s.shade := name; s.shaded := TRUE
END SetColour;

(* "outline", "outlined" name: the colour of the object's lines and
   strings. *)
PROCEDURE SetOutline*(VAR s: Spec; name: Ropes.Rope);
BEGIN
  s.stroke := name
END SetOutline;

(* "shaded" name: the colour a box, circle, ellipse or polygon is
   filled with, which fills it. *)
PROCEDURE SetShade*(VAR s: Spec; name: Ropes.Rope);
BEGIN
  s.shade := name; s.shaded := TRUE
END SetShade;

(* "thick e", "thickness e": the line's thickness in points. *)
PROCEDURE SetThickness*(VAR s: Spec; e: LONGREAL);
BEGIN
  s.thick := e; s.haveThick := TRUE
END SetThickness;

(* "<-", "->" or "<->": adds the heads given (a SET of StartHead and
   EndHead). *)
PROCEDURE AddHeads*(VAR s: Spec; heads: SET);
BEGIN
  s.heads := s.heads + heads
END AddHeads;

(* "ht e", "wid e": as given, even below 0. *)
PROCEDURE SetHeight*(VAR s: Spec; e: LONGREAL);
BEGIN
  s.ht := e; s.haveHt := TRUE
END SetHeight;

PROCEDURE SetWidth*(VAR s: Spec; e: LONGREAL);
BEGIN
  s.wid := e; s.haveWid := TRUE
END SetWidth;

(* "xslanted e", or "yslanted e" if y: the last of each counts. Only a
   box is slanted. *)
PROCEDURE SetSlant*(VAR s: Spec; y: BOOLEAN; e: LONGREAL);
BEGIN
  IF y THEN s.yslant := e ELSE s.xslant := e END;
  s.haveSlant := TRUE
END SetSlant;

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

(* Adds a segment to s's path. *)
PROCEDURE NewSegment(VAR s: Spec);
  VAR t: Segments; i: INTEGER;
BEGIN
  IF s.nsegs = LEN(s.segs^) THEN
    NEW(t, 2 * LEN(s.segs^));
    FOR i := 0 TO s.nsegs - 1 DO t[i] := s.segs[i] END;
    s.segs := t
  END;
  ClearSegment(s.segs[s.nsegs]); INC(s.nsegs)
END NewSegment;

(* The last segment goes by p more. *)
PROCEDURE AddVector(VAR s: Spec; p: Point);
BEGIN
  s.segs[s.nsegs - 1].rel.x := s.segs[s.nsegs - 1].rel.x + p.x;
  s.segs[s.nsegs - 1].rel.y := s.segs[s.nsegs - 1].rel.y + p.y;
  s.segs[s.nsegs - 1].given := TRUE
END AddVector;

(* The last segment, given nothing, goes the default length in the last
   direction given, or the current one. *)
PROCEDURE DefaultSegment(VAR s: Spec);
  VAR d: INTEGER; p: Point;
BEGIN
  d := s.dir; IF d = None THEN d := dir END;
  Along(d, DefaultLength(s.kind, d), p); AddVector(s, p)
END DefaultSegment;

(* "up", "down", "left" or "right" as an attribute, followed by e if
   given is TRUE: a line goes that way by e, or by its default length;
   an arc starts that way. *)
PROCEDURE SetDirectionOf*(VAR s: Spec; d: INTEGER; given: BOOLEAN; e: LONGREAL);
  VAR p: Point;
BEGIN
  IF ~given THEN e := DefaultLength(s.kind, d) END;
  Along(d, e, p); AddVector(s, p); s.dir := d
END SetDirectionOf;

(* A bare expression e: a line goes by e along the last direction given,
   or the current one. *)
PROCEDURE AddLength*(VAR s: Spec; e: LONGREAL);
  VAR p: Point; d: INTEGER;
BEGIN
  d := s.dir; IF d = None THEN d := dir END;
  Along(d, e, p); AddVector(s, p)
END AddLength;

(* "by p": the segment goes by p more. *)
PROCEDURE AddBy*(VAR s: Spec; p: Point);
BEGIN
  AddVector(s, p)
END AddBy;

(* "from p": the path starts at p; the last "from" counts. *)
PROCEDURE SetFrom*(VAR s: Spec; p: Point);
BEGIN
  s.from := p; s.haveFrom := TRUE; s.atLast := FALSE
END SetFrom;

(* "to p": a new segment, unless the last is given nothing, goes to p;
   what follows it in the segment goes on from there. *)
PROCEDURE SetTo*(VAR s: Spec; p: Point);
BEGIN
  IF s.segs[s.nsegs - 1].given THEN NewSegment(s) END;
  s.segs[s.nsegs - 1].to := p; s.segs[s.nsegs - 1].haveTo := TRUE;
  s.segs[s.nsegs - 1].given := TRUE;
  s.to := p; s.haveTo := TRUE
END SetTo;

(* "at p": the object is placed there. The last "at" counts, and for a
   path, of "at" and "from", the later. *)
PROCEDURE SetAt*(VAR s: Spec; p: Point);
BEGIN
  s.at := p; s.haveAt := TRUE; s.atLast := TRUE
END SetAt;

(* "then": the segment ends, going the default length if it was given
   nothing, and another starts. *)
PROCEDURE Then*(VAR s: Spec);
BEGIN
  IF ~s.segs[s.nsegs - 1].given THEN DefaultSegment(s) END;
  NewSegment(s)
END Then;

(* "same". *)
PROCEDURE SetSame*(VAR s: Spec);
BEGIN
  s.same := TRUE
END SetSame;

(* "cw" (cw TRUE) or "ccw": the last counts. *)
PROCEDURE SetClockwise*(VAR s: Spec; cw: BOOLEAN);
BEGIN
  s.cw := cw
END SetClockwise;

(* "chop e", or "chop" alone if given is FALSE. *)
PROCEDURE AddChop*(VAR s: Spec; given: BOOLEAN; e: LONGREAL);
BEGIN
  IF ~given THEN e := 0 END;
  INC(s.chops);
  IF s.chops = 1 THEN s.chop0 := e; s.bare0 := ~given END;
  s.chop1 := e; s.bare1 := ~given
END AddChop;

(* "with" a corner (N ... EndCorner): x and y name the same corner, or,
   for "with (.a, .b)", the corner whose x and whose y are taken. *)
PROCEDURE WithCorner*(VAR s: Spec; x, y: INTEGER);
BEGIN
  s.with := ByCorner; s.withX := x; s.withY := y
END WithCorner;

(* "with .v n" and "with .mid n". *)
PROCEDURE WithVertex*(VAR s: Spec; n: LONGREAL);
BEGIN
  s.with := ByVertex; s.withN := n
END WithVertex;

PROCEDURE WithMid*(VAR s: Spec; n: LONGREAL);
BEGIN
  s.with := ByMid; s.withN := n
END WithMid;

(* "with p": the point p from the start of a path, or from the center
   of anything else. *)
PROCEDURE WithPoint*(VAR s: Spec; p: Point);
BEGIN
  s.with := ByPoint; s.withP := p
END WithPoint;

(* "with .A ...": a place in a block, which the parser finds and gives
   with WithPoint; until it does, IsPathWith is TRUE. A "with" after it
   counts instead. *)
PROCEDURE WithPath*(VAR s: Spec);
BEGIN
  s.with := ByPath
END WithPath;

PROCEDURE IsPathWith*(VAR s: Spec): BOOLEAN;
BEGIN
  RETURN s.with = ByPath
END IsPathWith;

(* A string, in or beside the object, given at line line of file. *)
PROCEDURE AddString*(VAR s: Spec; text: Ropes.Rope; file: PicInput.Name; line: LONGINT);
  VAR t: String;
BEGIN
  NEW(t); t.text := text; t.just := {}; t.file := file; t.line := line; t.next := NIL;
  IF s.lastString = NIL THEN s.strings := t ELSE s.lastString.next := t END;
  s.lastString := t; INC(s.count)
END AddString;

(* "ljust", "rjust", "above" or "below" (j: LJust, RJust, Above or
   Below), for the last string; as groff, it replaces the other of its
   pair, and is ignored before the first string. *)
PROCEDURE Justify*(VAR s: Spec; j: INTEGER);
BEGIN
  IF s.lastString # NIL THEN
    IF j IN {LJust, RJust} THEN s.lastString.just := s.lastString.just - {LJust, RJust}
    ELSE s.lastString.just := s.lastString.just - {Above, Below}
    END;
    INCL(s.lastString.just, j)
  END
END Justify;

(* Corners *)

(* p := o's corner k (N ... EndCorner), as groff's are:

   - a box's or text's, the points of its box, a slanted box's those
     of the upright box (decision 50), a rounded box's diagonal corners
     the middles of its rounded corners; a circle's and an ellipse's
     diagonal corners on their curve, the others where their axes
     cross it; their start and end their center;
   - an arc's, those of its whole circle, and its start and end;
   - a line's, arrow's, spline's or polygon's, its start or its end:
     the north the end if it is higher, else the start; the south the
     end if it is lower; east and west alike; the other four the start;
     the center halfway from start to end;
   - a move's, its end. *)
PROCEDURE Corner*(o: Object; k: INTEGER; VAR p: Point);
  CONST rt2 = 1.4142135623730950488D0;
  VAR a, b: Point; w, h, r: LONGREAL;
BEGIN
  WITH o: Closed DO
    w := o.wid / 2; h := o.ht / 2;
    IF (o.kind = Circle) OR (o.kind = Ellipse) THEN
      a.x := w / rt2; a.y := h / rt2
    ELSIF o.rad > 0 THEN  (* the middle of a rounded corner *)
      r := o.rad * (1 - 1 / rt2);
      IF w < 0 THEN a.x := w + r ELSE a.x := w - r END;
      IF h < 0 THEN a.y := h + r ELSE a.y := h - r END
    ELSE a.x := w; a.y := h
    END;
    p := o.center;
    CASE k OF
      N: p.y := p.y + h
    | NE: p.x := p.x + a.x; p.y := p.y + a.y
    | E: p.x := p.x + w
    | SE: p.x := p.x + a.x; p.y := p.y - a.y
    | S: p.y := p.y - h
    | SW: p.x := p.x - a.x; p.y := p.y - a.y
    | W: p.x := p.x - w
    | NW: p.x := p.x - a.x; p.y := p.y + a.y
    | C, StartCorner, EndCorner:
    END
  | o: ArcObject DO
    w := o.rad; a.x := w / rt2;
    p := o.center;
    CASE k OF
      N: p.y := p.y + w
    | NE: p.x := p.x + a.x; p.y := p.y + a.x
    | E: p.x := p.x + w
    | SE: p.x := p.x + a.x; p.y := p.y - a.x
    | S: p.y := p.y - w
    | SW: p.x := p.x - a.x; p.y := p.y - a.x
    | W: p.x := p.x - w
    | NW: p.x := p.x - a.x; p.y := p.y + a.x
    | C:
    | StartCorner: p := o.start
    | EndCorner: p := o.end
    END
  ELSE
    a := o.start; b := o.end;
    IF o.kind = Move THEN p := b
    ELSE
      p := a;
      CASE k OF
        N: IF b.y > a.y THEN p := b END
      | S: IF b.y < a.y THEN p := b END
      | E: IF b.x > a.x THEN p := b END
      | W: IF b.x < a.x THEN p := b END
      | NE, SE, SW, NW, StartCorner:
      | C: Middle(a, b, p)
      | EndCorner: p := b
      END
    END
  END
END Corner;

(* Whether x, truncated as groff truncates it, is from 1 to n; i := it. *)
PROCEDURE Ordinal(x: LONGREAL; n: INTEGER; VAR i: INTEGER): BOOLEAN;
BEGIN
  x := PicMath.Trunc(x);
  IF (x >= 1) & (x <= n) THEN i := SHORT(ENTIER(x)); RETURN TRUE
  ELSE RETURN FALSE
  END
END Ordinal;

(* p := o's place, where it is when it is named with no corner, as
   groff's: a closed object's or an arc's center, a move's end, the
   start of a line, arrow, spline or polygon. *)
PROCEDURE Origin*(o: Object; VAR p: Point);
BEGIN
  WITH o: Closed DO p := o.center
  | o: ArcObject DO p := o.center
  ELSE
    IF o.kind = Move THEN p := o.end ELSE p := o.start END
  END
END Origin;

(* Starts a picture: no objects, at (0, 0) going right. What "same"
   copies, and the labels outside blocks, are kept, those that named
   objects now naming their places. *)
PROCEDURE Start*;
  VAR e: RopeTables.Entry;
BEGIN
  here.x := 0; here.y := 0; dir := Right; lost := FALSE; first := NIL; last := NIL;
  commands := NIL; lastCommand := NIL;
  IF globalLabels = NIL THEN globalLabels := RopeTables.New(NIL) END;
  labels := globalLabels;
  e := RopeTables.First(labels);
  WHILE e # NIL DO
    WITH e: Label DO
      IF e.obj # NIL THEN Origin(e.obj, e.p); e.known := ~e.obj.unknown; e.obj := NIL END
    END;
    e := RopeTables.Next(e)
  END
END Start;

(* Adds the text of a "command" to the picture, after the last object
   made so far. *)
PROCEDURE AddCommand*(text: Ropes.Rope);
  VAR c: Command;
BEGIN
  NEW(c); c.text := text; c.after := last; c.next := NIL;
  IF lastCommand = NIL THEN commands := c ELSE lastCommand.next := c END;
  lastCommand := c
END AddCommand;

(* p := o's corner k, as an expression names it: as Corner, but a
   polygon's center is the mean of its vertices. ("with .c" takes
   Corner's, halfway from start to end: GPIC-BUGS.md.) *)
PROCEDURE PlaceCorner*(o: Object; k: INTEGER; VAR p: Point);
  VAR i: INTEGER;
BEGIN
  Corner(o, k, p);
  IF (k = C) & (o.kind = Polygon) THEN
    WITH o: Linear DO
      p.x := 0; p.y := 0;
      FOR i := 0 TO o.n - 1 DO p.x := p.x + o.points[i].x; p.y := p.y + o.points[i].y END;
      p.x := p.x / o.n; p.y := p.y / o.n
    ELSE
    END
  END
END PlaceCorner;

(* p := a polygon's vertex n, or if mid the middle of its side n, from
   1, n truncated; the last side goes back to the first vertex. Of an
   object that is not a polygon, or for an n out of range, its start
   (groff reads memory it has not set: GPIC-BUGS.md). *)
PROCEDURE Vertex*(o: Object; n: LONGREAL; mid: BOOLEAN; VAR p: Point);
  VAR i: INTEGER;
BEGIN
  Corner(o, StartCorner, p);
  IF o.kind = Polygon THEN
    WITH o: Linear DO
      IF Ordinal(n, o.n, i) THEN
        IF mid THEN Middle(o.points[i - 1], o.points[i MOD o.n], p)
        ELSE p := o.points[i - 1]
        END
      END
    ELSE
    END
  END
END Vertex;

(* p := the corners of the slanted box c, from its lower right
   counter-clockwise, as groff draws it: from the corner at minus half
   its width and height from its centre, the next corner its width
   along and yslant up, the next its width and xslant along and its
   height and yslant up, the last xslant along and its height up. The
   width and height keep their signs, so a box of negative height is
   slanted at its foot, as groff's is. *)
PROCEDURE SlantCorners*(c: Closed; VAR p: ARRAY OF Point);
  VAR ll: Point;
BEGIN
  ll.x := c.center.x - c.wid / 2; ll.y := c.center.y - c.ht / 2;
  p[0].x := ll.x + c.wid; p[0].y := ll.y + c.yslant;
  p[1].x := ll.x + c.wid + c.xslant; p[1].y := ll.y + c.ht + c.yslant;
  p[2].x := ll.x + c.xslant; p[2].y := ll.y + c.ht;
  p[3] := ll
END SlantCorners;

(* o's ".ht", ".wid" and ".rad", as groff's: a box's, circle's, ellipse's
   or text's height and width (a circle's diameter), 0 for others; a
   circle's, an arc's radius, an ellipse's half its width, 0 for
   others, a box with "rad" too. *)
PROCEDURE Height*(o: Object): LONGREAL;
BEGIN
  WITH o: Closed DO RETURN o.ht ELSE RETURN 0 END
END Height;

PROCEDURE Width*(o: Object): LONGREAL;
BEGIN
  WITH o: Closed DO RETURN o.wid ELSE RETURN 0 END
END Width;

PROCEDURE Radius*(o: Object): LONGREAL;
BEGIN
  WITH o: Closed DO
    IF (o.kind = Circle) OR (o.kind = Ellipse) THEN RETURN o.wid / 2 ELSE RETURN 0 END
  | o: ArcObject DO RETURN o.rad
  ELSE RETURN 0
  END
END Radius;

(* The nth object of the kind given in the picture, n truncated, from
   the first, or from the last if fromLast; or NIL if there is none.
   Kinds are exact: a line is not an arrow, nor an arrow a line. The
   objects in a "[ ]" block that has ended are not counted. *)
PROCEDURE Nth*(kind: INTEGER; n: LONGREAL; fromLast: BOOLEAN): Object;
  VAR o: Object; m, i: LONGINT;
BEGIN
  n := PicMath.Trunc(n);
  IF n < 1 THEN RETURN NIL END;
  m := 0; o := first;
  WHILE o # NIL DO
    IF (o.kind = kind) & ~o.inner THEN INC(m) END;
    o := o.next
  END;
  IF n > m THEN RETURN NIL END;
  IF fromLast THEN i := m + 1 - ENTIER(n) ELSE i := ENTIER(n) END;
  o := first;
  LOOP
    IF (o.kind = kind) & ~o.inner THEN DEC(i); IF i = 0 THEN EXIT END END;
    o := o.next
  END;
  RETURN o
END Nth;

(* Labels *)

(* The label name names the object obj, or if obj is NIL the position p,
   known or not, in the innermost "[ ]" block, or outside them. *)
PROCEDURE SetLabel*(name: Ropes.Rope; obj: Object; p: Point; known: BOOLEAN);
  VAR l: Label;
BEGIN
  NEW(l); l.obj := obj; l.p := p; l.known := known;
  IF obj # NIL THEN l.known := ~obj.unknown END;
  RopeTables.Put(labels, name, l)
END SetLabel;

(* The label name, in the innermost block or around it, or NIL. *)
PROCEDURE FindLabel*(name: Ropes.Rope): Label;
  VAR e: RopeTables.Entry;
BEGIN
  e := RopeTables.Lookup(labels, name);
  IF e = NIL THEN RETURN NIL ELSE RETURN e(Label) END
END FindLabel;

(* The label name in the block o itself, not around it; NIL if there is
   none or o is not a block. *)
PROCEDURE FindIn*(o: Object; name: Ropes.Rope): Label;
  VAR e: RopeTables.Entry;
BEGIN
  e := NIL;
  IF o # NIL THEN
    WITH o: BlockObject DO e := RopeTables.Find(o.labels, name) ELSE END
  END;
  IF e = NIL THEN RETURN NIL ELSE RETURN e(Label) END
END FindIn;

(* A "[ ]" block starts: its labels are its own, and Here is (0, 0), in
   the direction there is. *)
PROCEDURE OpenBlock*(VAR sc: Scope);
BEGIN
  sc.labels := labels; sc.last := last; labels := RopeTables.New(labels);
  here.x := 0; here.y := 0; lost := FALSE
END OpenBlock;

PROCEDURE ^Extent(o, stop: Object; VAR lo, hi: Point): BOOLEAN;
PROCEDURE ^Finish(VAR s: Spec; o: Object; wasLost: BOOLEAN);

(* The block OpenBlock started ends: b is it, not placed yet, centred on
   the box around its objects (or at (0, 0), of no size, if it has
   none); not known if one of them is not. Its labels go, and its
   objects are no longer counted. *)
PROCEDURE CloseBlock*(VAR sc: Scope; VAR b: BlockObject);
  VAR o: Object; lo, hi: Point;
BEGIN
  NEW(b); b.kind := Block; b.labels := labels; b.unknown := FALSE;
  IF sc.last = NIL THEN b.first := first ELSE b.first := sc.last.next END;
  IF Extent(b.first, NIL, lo, hi) THEN END;
  Middle(lo, hi, b.center); b.wid := hi.x - lo.x; b.ht := hi.y - lo.y;
  o := b.first;
  WHILE o # NIL DO
    o.inner := TRUE; IF o.unknown THEN b.unknown := TRUE END; o := o.next
  END;
  labels := sc.labels
END CloseBlock;

(* Moves p by d. *)
PROCEDURE Shift(VAR p: Point; d: Point);
BEGIN
  p.x := p.x + d.x; p.y := p.y + d.y
END Shift;

(* Moves the positions the labels in t name by d; they are not known if
   known is FALSE. *)
PROCEDURE ShiftLabels(t: RopeTables.Table; d: Point; known: BOOLEAN);
  VAR e: RopeTables.Entry;
BEGIN
  e := RopeTables.First(t);
  WHILE e # NIL DO
    WITH e: Label DO
      IF e.obj = NIL THEN Shift(e.p, d); IF ~known THEN e.known := FALSE END END
    END;
    e := RopeTables.Next(e)
  END
END ShiftLabels;

(* Moves the object o by d: o is not known if known is FALSE. *)
PROCEDURE Translate(o: Object; d: Point; known: BOOLEAN);
  VAR i: INTEGER;
BEGIN
  Shift(o.start, d); Shift(o.end, d);
  IF ~known THEN o.unknown := TRUE END;
  WITH o: BlockObject DO Shift(o.center, d); ShiftLabels(o.labels, d, known)
  | o: Closed DO Shift(o.center, d)
  | o: ArcObject DO Shift(o.center, d)
  | o: Linear DO FOR i := 0 TO o.n - 1 DO Shift(o.points[i], d) END
  END
END Translate;

(* p := the point of o, placed for now, that s's "with" names, to be
   put at s's "at": o's start, or a closed object's center, if it names
   none. A polygon's vertices and the midpoints of its sides are named
   from 1 (other objects have none: their start is taken); a move's
   start is taken whatever is named. *)
PROCEDURE WithPlace(o: Object; VAR s: Spec; VAR p: Point);
  VAR q: Point; i: INTEGER;
BEGIN
  Corner(o, StartCorner, p);
  IF o.kind = Move THEN p := o.start
  ELSIF s.with = ByCorner THEN
    Corner(o, s.withX, p); Corner(o, s.withY, q); p.y := q.y
  ELSIF s.with = ByPoint THEN
    p.x := p.x + s.withP.x; p.y := p.y + s.withP.y
  ELSIF (s.with = ByVertex) OR (s.with = ByMid) THEN
    WITH o: Linear DO
      IF (o.kind = Polygon) & Ordinal(s.withN, o.n, i) THEN
        IF s.with = ByVertex THEN p := o.points[i - 1]
        ELSE Middle(o.points[i - 1], o.points[i MOD o.n], p)
        END
      END
    ELSE
    END
  END
END WithPlace;

(* Placing *)

PROCEDURE Append(o: Object);
BEGIN
  o.next := NIL;
  IF last = NIL THEN first := o ELSE last.next := o END;
  last := o
END Append;

(* A closed object of size wid by ht: at s's "at" if it has one, else
   with its entry side at Here. *)
PROCEDURE Put(c: Closed; VAR s: Spec; wid, ht: LONGREAL);
  VAR half, k: Point;
BEGIN
  c.wid := wid; c.ht := ht; c.rad := 0; c.xslant := 0; c.yslant := 0;
  IF Vertical(dir) THEN Along(dir, ht / 2, half) ELSE Along(dir, wid / 2, half) END;
  IF s.haveAt THEN
    c.center.x := 0; c.center.y := 0; WithPlace(c, s, k);
    c.center.x := s.at.x - k.x; c.center.y := s.at.y - k.y
  ELSE c.center.x := here.x + half.x; c.center.y := here.y + half.y
  END;
  c.start.x := c.center.x - half.x; c.start.y := c.center.y - half.y;
  c.end.x := c.center.x + half.x; c.end.y := c.center.y + half.y;
  here := c.end
END Put;

PROCEDURE PlaceClosed(VAR s: Spec; wid, ht: LONGREAL; VAR o: Object);
  VAR c: Closed;
BEGIN
  NEW(c); c.kind := s.kind; Put(c, s, wid, ht); o := c
END PlaceClosed;

(* An arc, as the module's comment says. *)
PROCEDURE PlaceArc(VAR s: Spec; VAR o: Object);
  VAR a: ArcObject; d: INTEGER; r, half, h: LONGREAL; p, m, n: Point;
BEGIN
  NEW(a); a.kind := s.kind; a.cw := s.cw;
  IF s.haveRad THEN r := s.rad ELSE r := PicEnv.Get("arcrad") END;
  IF s.haveFrom THEN a.start := s.from ELSE a.start := here END;
  IF s.haveTo THEN a.end := s.to
  ELSE  (* a quarter turn *)
    d := s.dir; IF d = None THEN d := dir END;
    IF s.cw THEN Along((d + 3) MOD 4, r, p) ELSE Along((d + 1) MOD 4, r, p) END;
    m.x := a.start.x + p.x; m.y := a.start.y + p.y;
    Along(d, r, p);
    a.end.x := m.x + p.x; a.end.y := m.y + p.y;
    IF s.cw THEN dir := (d + 3) MOD 4 ELSE dir := (d + 1) MOD 4 END
  END;
  Middle(a.start, a.end, m); a.center := m;
  half := Distance(a.start, a.end) / 2;
  IF (half > 0) & (r >= half) THEN
    h := PicMath.Sqrt(r * r - half * half);
    (* the unit normal to the chord, to its left going counter-clockwise *)
    n.x := -(a.end.y - a.start.y) / (2 * half); n.y := (a.end.x - a.start.x) / (2 * half);
    IF s.cw THEN n.x := -n.x; n.y := -n.y END;
    a.center.x := m.x + h * n.x; a.center.y := m.y + h * n.y
  END;
  IF s.haveAt THEN a.center := s.at END;  (* groff's quirk: the ends stay *)
  a.rad := Distance(a.start, a.center);
  here := a.end; o := a
END PlaceArc;

(* Moves the ends of the line l in along its first and last segments,
   by cs and ce. *)
PROCEDURE Chop(l: Linear; cs, ce: LONGREAL);
  VAR us, ue: Point; ls, le: LONGREAL;
BEGIN
  us.x := l.points[1].x - l.points[0].x; us.y := l.points[1].y - l.points[0].y;
  ue.x := l.points[l.n - 1].x - l.points[l.n - 2].x;
  ue.y := l.points[l.n - 1].y - l.points[l.n - 2].y;
  ls := PicMath.Sqrt(us.x * us.x + us.y * us.y);
  le := PicMath.Sqrt(ue.x * ue.x + ue.y * ue.y);
  IF ls > 0 THEN
    l.points[0].x := l.points[0].x + cs * us.x / ls;
    l.points[0].y := l.points[0].y + cs * us.y / ls
  END;
  IF le > 0 THEN
    l.points[l.n - 1].x := l.points[l.n - 1].x - ce * ue.x / le;
    l.points[l.n - 1].y := l.points[l.n - 1].y - ce * ue.y / le
  END
END Chop;

(* A path, as the module's comment says. *)
PROCEDURE PlaceLinear(VAR s: Spec; VAR o: Object);
  VAR l: Linear; p, k: Point; i: INTEGER; cs, ce: LONGREAL;
BEGIN
  IF ~s.segs[s.nsegs - 1].given THEN
    IF s.same & (s.kind = Move) & sameMove THEN AddVector(s, moveVec)
    ELSIF s.same & ((s.kind = Line) OR (s.kind = Arrow)) & sameLine THEN AddVector(s, lineVec)
    ELSE DefaultSegment(s)
    END
  END;
  NEW(l); l.kind := s.kind; l.n := s.nsegs + 1; NEW(l.points, l.n);
  IF s.haveFrom THEN p := s.from ELSE p := here END;
  l.points[0] := p;
  FOR i := 0 TO s.nsegs - 1 DO
    IF s.segs[i].haveTo THEN p := s.segs[i].to END;
    p.x := p.x + s.segs[i].rel.x; p.y := p.y + s.segs[i].rel.y;
    l.points[i + 1] := p
  END;
  l.start := l.points[0]; l.end := l.points[l.n - 1];
  IF s.haveAt & s.atLast THEN
    WithPlace(l, s, k); k.x := s.at.x - k.x; k.y := s.at.y - k.y;
    FOR i := 0 TO l.n - 1 DO
      l.points[i].x := l.points[i].x + k.x; l.points[i].y := l.points[i].y + k.y
    END;
    l.start := l.points[0]; l.end := l.points[l.n - 1]
  END;
  IF s.kind = Move THEN
    moveVec.x := l.end.x - l.start.x; moveVec.y := l.end.y - l.start.y; sameMove := TRUE
  ELSE
    lineVec.x := l.end.x - l.start.x; lineVec.y := l.end.y - l.start.y; sameLine := TRUE
  END;
  IF (s.chops > 0) & (s.kind # Move) & (s.kind # Polygon) THEN
    (* one chop cuts both ends, by circlerad if it is given no length;
       of more, the first cuts the start and the last the end *)
    IF s.chops = 1 THEN
      IF s.bare0 THEN cs := PicEnv.Get("circlerad") ELSE cs := s.chop0 END;
      ce := cs
    ELSE cs := s.chop0; ce := s.chop1
    END;
    Chop(l, cs, ce);
    l.start := l.points[0]; l.end := l.points[l.n - 1]
  END;
  here := l.end;
  IF s.dir # None THEN dir := s.dir END;
  o := l
END PlaceLinear;

(* Places the object s describes and adds it to the picture; o is the
   object. *)
PROCEDURE Make*(VAR s: Spec; VAR o: Object);
  VAR wid, ht, r: LONGREAL; wasLost: BOOLEAN;
BEGIN
  wasLost := lost;
  CASE s.kind OF
    Box:
      IF s.haveWid THEN wid := s.wid ELSIF s.same & sameBox THEN wid := boxWid
      ELSE wid := PicEnv.Get("boxwid")
      END;
      IF s.haveHt THEN ht := s.ht ELSIF s.same & sameBox THEN ht := boxHt
      ELSE ht := PicEnv.Get("boxht")
      END;
      boxWid := wid; boxHt := ht; sameBox := TRUE;
      PlaceClosed(s, wid, ht, o);
      IF s.haveRad THEN r := ABS(s.rad) ELSE r := ABS(PicEnv.Get("boxrad")) END;
      IF r > ABS(wid) / 2 THEN r := ABS(wid) / 2 END;
      IF r > ABS(ht) / 2 THEN r := ABS(ht) / 2 END;
      o(Closed).rad := r;
      IF r = 0 THEN o(Closed).xslant := s.xslant; o(Closed).yslant := s.yslant END
  | Circle:
      IF s.haveRad THEN wid := 2 * s.rad ELSIF s.same & sameCircle THEN wid := 2 * circleRad
      ELSE wid := 2 * PicEnv.Get("circlerad")
      END;
      circleRad := wid / 2; sameCircle := TRUE;
      PlaceClosed(s, wid, wid, o)
  | Ellipse:
      IF s.haveWid THEN wid := s.wid ELSIF s.same & sameEllipse THEN wid := ellipseWid
      ELSE wid := PicEnv.Get("ellipsewid")
      END;
      IF s.haveHt THEN ht := s.ht ELSIF s.same & sameEllipse THEN ht := ellipseHt
      ELSE ht := PicEnv.Get("ellipseht")
      END;
      ellipseWid := wid; ellipseHt := ht; sameEllipse := TRUE;
      PlaceClosed(s, wid, ht, o)
  | Text:
      IF s.haveWid THEN wid := s.wid ELSE wid := PicEnv.Get("textwid") END;
      IF s.haveHt THEN ht := s.ht ELSE ht := PicEnv.Get("textht") * s.count END;
      PlaceClosed(s, wid, ht, o)
  | Arc: PlaceArc(s, o)
  | Line, Arrow, Spline, Move, Polygon: PlaceLinear(s, o)
  ELSE HALT(badKind)
  END;
  Finish(s, o, wasLost)
END Make;

(* The block b, CloseBlock's, placed as s says, with its objects; o is
   it. It is placed as a box of its size, or of the wid and ht s gives,
   around its center. *)
PROCEDURE MakeBlock*(VAR s: Spec; b: BlockObject; VAR o: Object);
  VAR wid, ht: LONGREAL; c0, d: Point; known, wasLost: BOOLEAN; p: Object;
BEGIN
  wasLost := lost; c0 := b.center;
  IF s.haveWid THEN wid := s.wid ELSE wid := b.wid END;
  IF s.haveHt THEN ht := s.ht ELSE ht := b.ht END;
  Put(b, s, wid, ht);
  d.x := b.center.x - c0.x; d.y := b.center.y - c0.y;
  known := ~b.unknown & ~wasLost & ~s.inexact;
  p := b.first;
  WHILE p # NIL DO Translate(p, d, known); p := p.next END;
  ShiftLabels(b.labels, d, known);
  IF b.unknown THEN s.inexact := TRUE END;
  o := b; Finish(s, o, wasLost)
END MakeBlock;

(* What Make and MakeBlock do last: o gets what s says it is drawn with,
   and is added to the picture. *)
PROCEDURE Finish(VAR s: Spec; o: Object; wasLost: BOOLEAN);
BEGIN
  o.strings := s.strings; o.count := s.count;
  o.invis := s.invis;
  IF s.haveThick THEN o.thick := s.thick ELSE o.thick := PicEnv.Get("linethick") END;
  o.heads := s.heads;
  IF (s.kind = Arrow) & (o.heads = {}) THEN o.heads := {EndHead} END;
  IF s.kind = Polygon THEN o.heads := {} END;
  (* on a line, spline or arc, wid and ht are its heads' width and
     length; same does not copy them *)
  IF s.haveWid & (s.kind IN {Line, Arrow, Spline, Arc}) THEN o.headWid := s.wid
  ELSE o.headWid := PicEnv.Get("arrowwid")
  END;
  IF s.haveHt & (s.kind IN {Line, Arrow, Spline, Arc}) THEN o.headHt := s.ht
  ELSE o.headHt := PicEnv.Get("arrowht")
  END;
  o.solid := PicEnv.Get("arrowhead") # 0;
  o.dash := s.dash;
  IF s.haveDashLen THEN o.dashLen := s.dashLen ELSE o.dashLen := PicEnv.Get("dashwid") END;
  o.fill := s.fill OR s.shaded;
  o.stroke := s.stroke; o.shade := s.shade; o.shaded := s.shaded;
  o.aligned := s.aligned;
  IF s.haveFillVal THEN o.fillVal := s.fillVal ELSE o.fillVal := PicEnv.Get("fillval") END;
  IF s.inexact THEN lost := TRUE END;
  o.unknown := wasLost OR s.inexact; o.inner := FALSE;
  Append(o)
END Finish;

(* The picture's extent *)

PROCEDURE Include(VAR lo, hi: Point; p: Point);
BEGIN
  IF p.x < lo.x THEN lo.x := p.x END; IF p.x > hi.x THEN hi.x := p.x END;
  IF p.y < lo.y THEN lo.y := p.y END; IF p.y > hi.y THEN hi.y := p.y END
END Include;

(* The extent of the arc a's curve: its ends, and where it crosses its
   circle's axes. *)
PROCEDURE ArcBounds(a: ArcObject; VAR lo, hi: Point);
  CONST pi = 3.14159265358979323846D0;
  VAR s, e, p, q: Point; a0, a1, t: LONGREAL; k: INTEGER;
BEGIN
  Include(lo, hi, a.start); Include(lo, hi, a.end);
  IF a.cw THEN s := a.end; e := a.start ELSE s := a.start; e := a.end END;
  a0 := PicMath.Atan2(s.y - a.center.y, s.x - a.center.x);
  a1 := PicMath.Atan2(e.y - a.center.y, e.x - a.center.x);
  IF a1 < a0 THEN a1 := a1 + 2 * pi END;
  FOR k := -2 TO 6 DO
    t := k * pi / 2;
    IF (t > a0) & (t < a1) THEN
      Along(k MOD 4, a.rad, q);
      p.x := a.center.x + q.x; p.y := a.center.y + q.y; Include(lo, hi, p)
    END
  END
END ArcBounds;

(* The extent of the spline l, as groff's: its ends, and the middle of
   each of its pieces, the quadratic from halfway along one segment to
   halfway along the next, guided by the point between. *)
PROCEDURE SplineBounds(l: Linear; VAR lo, hi: Point);
  VAR i: INTEGER; a, b, p: Point;
BEGIN
  Include(lo, hi, l.points[0]); Include(lo, hi, l.points[l.n - 1]);
  FOR i := 1 TO l.n - 2 DO
    Middle(l.points[i - 1], l.points[i], a); Middle(l.points[i], l.points[i + 1], b);
    p.x := (a.x + 2 * l.points[i].x + b.x) / 4; p.y := (a.y + 2 * l.points[i].y + b.y) / 4;
    Include(lo, hi, p)
  END
END SplineBounds;

(* lo and hi := the corners of the box that holds the objects from o to
   the one before stop, as groff 1.25 finds it: each object's extent,
   moves and invisible objects too, an arc's and a spline's as above,
   text by its wid and ht, a block by its box, not the objects in it;
   not arrowheads or the thickness of lines. Returns FALSE, and lo and
   hi are (0, 0), if there are none. *)
PROCEDURE Extent(o, stop: Object; VAR lo, hi: Point): BOOLEAN;
  VAR p: Point; q: ARRAY 4 OF Point; i: INTEGER; any: BOOLEAN;
BEGIN
  lo.x := 0; lo.y := 0; hi := lo; any := FALSE;
  WHILE o # stop DO
    IF ~o.inner THEN
      IF ~any THEN lo := o.start; hi := lo; any := TRUE END;
      WITH o: Closed DO
        p.x := o.center.x - o.wid / 2; p.y := o.center.y - o.ht / 2; Include(lo, hi, p);
        p.x := o.center.x + o.wid / 2; p.y := o.center.y + o.ht / 2; Include(lo, hi, p);
        IF (o.xslant # 0) OR (o.yslant # 0) THEN  (* decision 49 *)
          SlantCorners(o, q); FOR i := 0 TO 3 DO Include(lo, hi, q[i]) END
        END
      | o: ArcObject DO ArcBounds(o, lo, hi)
      | o: Linear DO
        IF o.kind = Spline THEN SplineBounds(o, lo, hi)
        ELSE FOR i := 0 TO o.n - 1 DO Include(lo, hi, o.points[i]) END
        END
      END
    END;
    o := o.next
  END;
  RETURN any
END Extent;

(* lo and hi := the corners of the box that holds the picture, as
   Extent finds it. Returns FALSE, and lo and hi are (0, 0), if it has
   no objects. *)
PROCEDURE Bounds*(VAR lo, hi: Point): BOOLEAN;
BEGIN
  RETURN Extent(first, NIL, lo, hi)
END Bounds;

BEGIN
  sameBox := FALSE; sameCircle := FALSE; sameEllipse := FALSE;
  sameLine := FALSE; sameMove := FALSE;
  globalLabels := NIL;
  Start
END PicObjects.
