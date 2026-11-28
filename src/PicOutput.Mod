MODULE PicOutput;
(* PicOutput: the output drivers' interface, and the walk over a
   picture's objects that calls them.

   A Driver is an abstract base: each type-bound procedure draws one
   primitive, and does nothing here. PicDump extends it with the
   geometry dump; the MetaPost drivers (Phase 6) will too.

   Draw is called at the end of a picture. It finds the picture's
   bounding box (PicObjects.Bounds) and how it is scaled, as groff
   1.25's pic does there: by 1/scale, scale's value at the end of the
   picture, and then, if the picture is still wider than maxpswid or
   higher than maxpsht (their values there too), shrunk to fit. Every
   point and size a driver is given is in inches, so scaled, with y up.

   Each object is drawn as groff draws it: a box as a polygon from its
   lower right corner counter-clockwise, a circle, an ellipse, an arc
   (counter-clockwise from its start), a line or a spline; a move, and
   an invisible object, not at all; a polygon through its vertices,
   without arrowheads; a clockwise arc as the counter-clockwise one from
   its end to its start. Then its strings, each with its place among
   them: at the center of a box, circle, ellipse, text or arc, halfway
   from a line's or spline's start to its end, at the mean of a
   polygon's vertices, and at the end of a move.
   A line or spline with an arrowhead and no length is not drawn: groff
   reports "cannot draw arrow on object with zero length", at the end of
   the picture, and does not count it as an error (its exit status
   stays 0). *)

IMPORT Ropes, PicIO, PicInput, PicEnv, PicObjects;

TYPE
  Point* = PicObjects.Point;

  (* How a primitive is drawn, beyond its points. *)
  Style* = RECORD
    heads*: SET;                  (* PicObjects.StartHead, EndHead *)
    headWid*, headHt*: LONGREAL;  (* arrowwid and arrowht, in inches *)
    solid*: BOOLEAN;              (* solid heads (arrowhead # 0), or open *)
    thick*: LONGREAL;             (* the thickness in points; < 0: the default *)
    factor*: LONGREAL             (* inches to a unit of the picture's *)
  END;

  Driver* = POINTER TO DriverDesc;
  DriverDesc* = RECORD END;

(* The driver's procedures. Each draws the primitive it names. *)

(* A picture starts; lo and hi are the corners of its bounding box. *)
PROCEDURE (d: Driver) Begin*(VAR lo, hi: Point);
BEGIN
END Begin;

(* A closed polygon through p[0 .. n-1]. *)
PROCEDURE (d: Driver) Polygon*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: Style);
BEGIN
END Polygon;

(* A circle of radius r centred at c. *)
PROCEDURE (d: Driver) Circle*(c: Point; r: LONGREAL; VAR st: Style);
BEGIN
END Circle;

(* An ellipse wid wide and ht high centred at c. *)
PROCEDURE (d: Driver) Ellipse*(c: Point; wid, ht: LONGREAL; VAR st: Style);
BEGIN
END Ellipse;

(* An arc about c, counter-clockwise from s to e. *)
PROCEDURE (d: Driver) Arc*(s, c, e: Point; VAR st: Style);
BEGIN
END Arc;

(* A line through p[0 .. n-1]. *)
PROCEDURE (d: Driver) Line*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: Style);
BEGIN
END Line;

(* A spline through p[0 .. n-1]: from p[0] to p[n-1], guided by the
   points between. *)
PROCEDURE (d: Driver) Spline*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: Style);
BEGIN
END Spline;

(* The string s, the kth (from 0) of the n strings centred at c. *)
PROCEDURE (d: Driver) Text*(c: Point; s: Ropes.Rope; k, n: INTEGER);
BEGIN
END Text;

(* The picture ends. *)
PROCEDURE (d: Driver) End*;
BEGIN
END End;

(* Drawing *)

(* p scaled by f. *)
PROCEDURE Scaled(p: Point; f: LONGREAL; VAR q: Point);
BEGIN
  q.x := p.x * f; q.y := p.y * f
END Scaled;

(* The factor that takes the picture, lo to hi in its units, to inches,
   as the module's comment says. *)
PROCEDURE Factor(VAR lo, hi: Point): LONGREAL;
  VAR f, w, h, max: LONGREAL;
BEGIN
  f := PicEnv.Get("scale");
  IF f = 0 THEN f := 1 ELSE f := 1 / f END;
  w := (hi.x - lo.x) * f; h := (hi.y - lo.y) * f;
  max := PicEnv.Get("maxpswid");
  IF (w > max) & (max > 0) THEN f := f * max / w; h := h * max / w END;
  max := PicEnv.Get("maxpsht");
  IF (h > max) & (max > 0) THEN f := f * max / h END;
  RETURN f
END Factor;

(* Where o's strings are centred, in its units. *)
PROCEDURE StringsAt(o: PicObjects.Object; VAR c: Point);
  VAR i: INTEGER;
BEGIN
  WITH o: PicObjects.Closed DO c := o.center
  | o: PicObjects.ArcObject DO c := o.center
  | o: PicObjects.Linear DO
    IF o.kind = PicObjects.Move THEN c := o.end
    ELSIF o.kind = PicObjects.Polygon THEN
      c.x := 0; c.y := 0;
      FOR i := 0 TO o.n - 1 DO c.x := c.x + o.points[i].x; c.y := c.y + o.points[i].y END;
      c.x := c.x / o.n; c.y := c.y / o.n
    ELSE c.x := (o.start.x + o.end.x) / 2; c.y := (o.start.y + o.end.y) / 2
    END
  END
END StringsAt;

(* Whether the path p[0 .. n-1] has no length. *)
PROCEDURE ZeroLength(VAR p: ARRAY OF Point; n: INTEGER): BOOLEAN;
  VAR i: INTEGER;
BEGIN
  i := 1;
  WHILE (i < n) & (p[i].x = p[0].x) & (p[i].y = p[0].y) DO INC(i) END;
  RETURN i >= n
END ZeroLength;

(* Draws o, scaled by f, but not its strings. *)
PROCEDURE Shape(d: Driver; o: PicObjects.Object; f: LONGREAL);
  VAR st: Style; p: ARRAY 4 OF Point; q: PicObjects.Points; c: Point; w, h: LONGREAL;
    name: PicInput.Name; i: INTEGER;
BEGIN
  st.heads := o.heads; st.headWid := o.headWid * f; st.headHt := o.headHt * f;
  st.solid := o.solid; st.thick := o.thick; st.factor := f;
  WITH o: PicObjects.Closed DO
    Scaled(o.center, f, c); w := o.wid * f; h := o.ht * f;
    CASE o.kind OF
      PicObjects.Box:
        p[0].x := c.x + w / 2; p[0].y := c.y - h / 2;
        p[1].x := c.x + w / 2; p[1].y := c.y + h / 2;
        p[2].x := c.x - w / 2; p[2].y := c.y + h / 2;
        p[3].x := c.x - w / 2; p[3].y := c.y - h / 2;
        d.Polygon(p, 4, st)
    | PicObjects.Circle: d.Circle(c, w / 2, st)
    | PicObjects.Ellipse: d.Ellipse(c, w, h, st)
    | PicObjects.Text, PicObjects.Block:
    END
  | o: PicObjects.ArcObject DO
    (* drawn counter-clockwise: a clockwise arc from its end, its heads
       swapped *)
    Scaled(o.center, f, p[1]);
    IF o.cw THEN
      Scaled(o.end, f, p[0]); Scaled(o.start, f, p[2]);
      st.heads := {};
      IF PicObjects.StartHead IN o.heads THEN INCL(st.heads, PicObjects.EndHead) END;
      IF PicObjects.EndHead IN o.heads THEN INCL(st.heads, PicObjects.StartHead) END
    ELSE Scaled(o.start, f, p[0]); Scaled(o.end, f, p[2])
    END;
    d.Arc(p[0], p[1], p[2], st)
  | o: PicObjects.Linear DO
    IF o.kind # PicObjects.Move THEN
      NEW(q, o.n);
      FOR i := 0 TO o.n - 1 DO Scaled(o.points[i], f, q[i]) END;
      IF o.kind = PicObjects.Polygon THEN d.Polygon(q^, o.n, st)
      ELSIF (o.heads # {}) & ZeroLength(q^, o.n) THEN
        name := PicInput.File();
        PicIO.ErrorUncounted(name^, PicInput.Line(),
          "cannot draw arrow on object with zero length")
      ELSIF o.kind = PicObjects.Spline THEN d.Spline(q^, o.n, st)
      ELSE d.Line(q^, o.n, st)
      END
    END
  END
END Shape;

(* Draws the picture's objects with d, if it has any. *)
PROCEDURE Draw*(d: Driver);
  VAR lo, hi, c: Point; f: LONGREAL; o: PicObjects.Object; s: PicObjects.String;
    k: INTEGER;
BEGIN
  IF PicObjects.Bounds(lo, hi) THEN
    f := Factor(lo, hi);
    Scaled(lo, f, lo); Scaled(hi, f, hi);
    d.Begin(lo, hi);
    o := PicObjects.first;
    WHILE o # NIL DO
      IF ~o.invis THEN Shape(d, o, f) END;
      StringsAt(o, c); Scaled(c, f, c);
      s := o.strings; k := 0;
      WHILE s # NIL DO d.Text(c, s.text, k, o.count); INC(k); s := s.next END;
      o := o.next
    END;
    d.End
  END
END Draw;

END PicOutput.
