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
   an invisible object, not at all. Then its strings, each with its
   place among them: at the center of a box, circle, ellipse, text or
   arc, at the middle of a line or spline, and at the end of a move.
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
BEGIN
  WITH o: PicObjects.Closed DO c := o.center
  | o: PicObjects.ArcObject DO c := o.center
  ELSE
    IF o.kind = PicObjects.Move THEN c := o.end
    ELSE c.x := (o.start.x + o.end.x) / 2; c.y := (o.start.y + o.end.y) / 2
    END
  END
END StringsAt;

(* Draws o, scaled by f, but not its strings. *)
PROCEDURE Shape(d: Driver; o: PicObjects.Object; f: LONGREAL);
  VAR st: Style; p: ARRAY 4 OF Point; c: Point; w, h: LONGREAL; name: PicInput.Name;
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
    | PicObjects.Text:
    END
  | o: PicObjects.ArcObject DO
    Scaled(o.start, f, p[0]); Scaled(o.center, f, p[1]); Scaled(o.end, f, p[2]);
    d.Arc(p[0], p[1], p[2], st)
  ELSE
    IF o.kind # PicObjects.Move THEN
      IF (o.heads # {}) & (o.start.x = o.end.x) & (o.start.y = o.end.y) THEN
        name := PicInput.File();
        PicIO.ErrorUncounted(name^, PicInput.Line(),
          "cannot draw arrow on object with zero length")
      ELSE
        Scaled(o.start, f, p[0]); Scaled(o.end, f, p[1]);
        IF o.kind = PicObjects.Spline THEN d.Spline(p, 2, st) ELSE d.Line(p, 2, st) END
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
