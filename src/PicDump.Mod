MODULE PicDump;
(* PicDump: the geometry dump, a PicOutput driver, for the tests
   (docs/developer/geometry-dump.md). Each picture is written as

     picture N
     bbox X0 Y0 X1 Y1
     ... one line for each primitive drawn ...
     end

   in inches, as groff 1.25's pic draws it (scaled, with y up), with four
   decimals. Arrowheads are drawn as groff draws them (decision 21): a
   solid head as a filled triangle and its outline, an open head
   (arrowhead = 0) as two strokes (and on an arc a third), with the
   line or arc under the head shortened (docs/dialect-notes.md, "Arrowheads").
   A filled shape is drawn as groff draws it, filled and then outlined;
   dashes and dots are not drawn: a dashed line is one line (decision 8). *)

IMPORT Ropes, PicIO, PicFormat, PicMath, PicObjects, PicOutput;

TYPE
  Point = PicOutput.Point;

  Driver* = POINTER TO DriverDesc;
  DriverDesc* = RECORD (PicOutput.DriverDesc)
    count: LONGINT  (* the pictures dumped so far *)
  END;

(* A new dump driver. *)
PROCEDURE New*(): Driver;
  VAR d: Driver;
BEGIN
  NEW(d); d.count := 0;
  RETURN d
END New;

(* Writing *)

PROCEDURE Number(x: LONGREAL);
  VAR r: Ropes.Rope;
BEGIN
  IF ABS(x) < 0.00005D0 THEN x := 0 END;  (* no "-0.0000" *)
  PicFormat.Fixed(r, x, 4);
  PicIO.WriteChar(" "); PicIO.WriteRope(r)
END Number;

PROCEDURE WritePoint(p: Point);
BEGIN
  Number(p.x); Number(p.y)
END WritePoint;

(* "kind n p0 ... pn-1" *)
PROCEDURE Points(kind: ARRAY OF CHAR; VAR p: ARRAY OF Point; n: INTEGER);
  VAR i: INTEGER;
BEGIN
  PicIO.WriteString(kind); PicIO.WriteChar(" "); PicIO.WriteInt(n);
  FOR i := 0 TO n - 1 DO WritePoint(p[i]) END;
  PicIO.WriteLn
END Points;

(* Arrowheads *)

(* u := the unit vector from b to a; FALSE if they are the same point. *)
PROCEDURE Unit(a, b: Point; VAR u: Point): BOOLEAN;
  VAR len: LONGREAL;
BEGIN
  u.x := a.x - b.x; u.y := a.y - b.y;
  len := PicMath.Sqrt(u.x * u.x + u.y * u.y);
  IF len = 0 THEN RETURN FALSE END;
  u.x := u.x / len; u.y := u.y / len;
  RETURN TRUE
END Unit;

(* Draws the head whose tip is tip, pointing along u, and moves tip to
   where the line under it ends. spline: the line is a spline. *)
PROCEDURE Head(VAR tip: Point; u: Point; VAR st: PicOutput.Style; spline: BOOLEAN);
  VAR n, base: Point; t: ARRAY 3 OF Point; s: LONGREAL;
BEGIN
  n.x := -u.y; n.y := u.x;  (* u turned a quarter counter-clockwise *)
  IF st.solid THEN
    base.x := tip.x - st.headHt * u.x; base.y := tip.y - st.headHt * u.y;
    t[0] := tip;
    t[1].x := base.x - st.headWid / 2 * n.x; t[1].y := base.y - st.headWid / 2 * n.y;
    t[2].x := base.x + st.headWid / 2 * n.x; t[2].y := base.y + st.headWid / 2 * n.y;
    Points("filled", t, 3); Points("polygon", t, 3);
    IF spline THEN s := st.headHt / 10 ELSE s := st.headHt END
  ELSE
    (* as groff: by a quarter of the thickness, taken as inches in the
       picture's units *)
    s := ABS(st.thick) / 72 / 4 * st.factor;
    tip.x := tip.x - s * u.x; tip.y := tip.y - s * u.y;
    base.x := tip.x - st.headHt * u.x; base.y := tip.y - st.headHt * u.y;
    t[1] := tip;
    t[0].x := base.x + st.headWid / 2 * n.x; t[0].y := base.y + st.headWid / 2 * n.y;
    Points("line", t, 2);
    t[0].x := base.x - st.headWid / 2 * n.x; t[0].y := base.y - st.headWid / 2 * n.y;
    Points("line", t, 2);
    s := 0
  END;
  tip.x := tip.x - s * u.x; tip.y := tip.y - s * u.y
END Head;

(* Draws the heads of the line or spline p[0 .. n-1], shortening it.
   Both heads' directions are those of the line as given, as groff's: a
   head longer than the line moves its end past the other. *)
PROCEDURE Heads(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style; spline: BOOLEAN);
  VAR us, ue: Point; s, e: BOOLEAN;
BEGIN
  s := (PicObjects.StartHead IN st.heads) & Unit(p[0], p[1], us);
  e := (PicObjects.EndHead IN st.heads) & Unit(p[n - 1], p[n - 2], ue);
  IF s THEN Head(p[0], us, st, spline) END;
  IF e THEN Head(p[n - 1], ue, st, spline) END
END Heads;

(* The driver *)

PROCEDURE (d: Driver) Begin*(VAR lo, hi: Point);
BEGIN
  INC(d.count);
  PicIO.WriteString("picture "); PicIO.WriteInt(d.count); PicIO.WriteLn;
  PicIO.WriteString("bbox"); WritePoint(lo); WritePoint(hi); PicIO.WriteLn
END Begin;

PROCEDURE (d: Driver) Polygon*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style);
BEGIN
  IF st.fill THEN Points("filled", p, n) END;
  IF st.outline THEN Points("polygon", p, n) END
END Polygon;

(* As groff draws it, primitive by primitive: "fillcircle" four times
   and "filled" twice, then "arc" four times and "line" four times, the
   sides drawn even if they have no length. *)
PROCEDURE (d: Driver) RoundedBox*(c: Point; wid, ht, r: LONGREAL; VAR st: PicOutput.Style);
  VAR l, b, rt, t: LONGREAL; k: ARRAY 4 OF Point; p: ARRAY 4 OF Point; i: INTEGER;

  PROCEDURE Set(VAR p: Point; x, y: LONGREAL);
  BEGIN
    p.x := x; p.y := y
  END Set;

  PROCEDURE Arc(sx, sy: LONGREAL; c: Point; ex, ey: LONGREAL);
    VAR s, e: Point;
  BEGIN
    Set(s, sx, sy); Set(e, ex, ey);
    PicIO.WriteString("arc"); WritePoint(s); WritePoint(c); WritePoint(e); PicIO.WriteLn
  END Arc;

  PROCEDURE Side(x0, y0, x1, y1: LONGREAL);
    VAR q: ARRAY 2 OF Point;
  BEGIN
    Set(q[0], x0, y0); Set(q[1], x1, y1); Points("line", q, 2)
  END Side;

BEGIN
  l := c.x - wid / 2; rt := c.x + wid / 2; b := c.y - ht / 2; t := c.y + ht / 2;
  (* the corners' centers: upper right, upper left, lower left, lower right *)
  Set(k[0], rt - r, t - r); Set(k[1], l + r, t - r);
  Set(k[2], l + r, b + r); Set(k[3], rt - r, b + r);
  IF st.fill THEN
    FOR i := 0 TO 3 DO
      PicIO.WriteString("fillcircle"); WritePoint(k[i]); Number(r); PicIO.WriteLn
    END;
    Set(p[0], rt, t - r); Set(p[1], l, t - r); Set(p[2], l, b + r); Set(p[3], rt, b + r);
    Points("filled", p, 4);
    Set(p[0], rt - r, t); Set(p[1], l + r, t); Set(p[2], l + r, b); Set(p[3], rt - r, b);
    Points("filled", p, 4)
  END;
  IF st.outline THEN
    Arc(l, b + r, k[2], l + r, b); Arc(l + r, t, k[1], l, t - r);
    Arc(rt, t - r, k[0], rt - r, t); Arc(rt - r, b, k[3], rt, b + r);
    Side(l, b + r, l, t - r); Side(l + r, t, rt - r, t);
    Side(rt, t - r, rt, b + r); Side(rt - r, b, l + r, b)
  END
END RoundedBox;

PROCEDURE (d: Driver) Circle*(c: Point; r: LONGREAL; VAR st: PicOutput.Style);
BEGIN
  IF st.fill THEN PicIO.WriteString("fillcircle"); WritePoint(c); Number(r); PicIO.WriteLn END;
  IF st.outline THEN PicIO.WriteString("circle"); WritePoint(c); Number(r); PicIO.WriteLn END
END Circle;

PROCEDURE (d: Driver) Ellipse*(c: Point; wid, ht: LONGREAL; VAR st: PicOutput.Style);
BEGIN
  IF st.fill THEN
    PicIO.WriteString("fillellipse"); WritePoint(c); Number(wid); Number(ht); PicIO.WriteLn
  END;
  IF st.outline THEN
    PicIO.WriteString("ellipse"); WritePoint(c); Number(wid); Number(ht); PicIO.WriteLn
  END
END Ellipse;

(* q := p turned about c by a radians, counter-clockwise. *)
PROCEDURE Turn(p, c: Point; a: LONGREAL; VAR q: Point);
  VAR x, y, cs, sn: LONGREAL;
BEGIN
  x := p.x - c.x; y := p.y - c.y; cs := PicMath.Cos(a); sn := PicMath.Sin(a);
  q.x := c.x + x * cs - y * sn; q.y := c.y + x * sn + y * cs
END Turn;

(* Draws the head of an arc about c of radius r whose tip is tip, the
   arc coming to it turning by sign (1 counter-clockwise, -1 clockwise),
   and moves tip to where the arc under it ends: arrowht back along the
   arc. The head points from there to the tip; an open head's tip is
   moved back along the arc as a line's is, and a stroke joins it to
   the arc's end. *)
PROCEDURE ArcHead(VAR tip: Point; c: Point; r, sign: LONGREAL; VAR st: PicOutput.Style);
  VAR b, t, u, n, base: Point; l: ARRAY 3 OF Point; s: LONGREAL;
BEGIN
  Turn(tip, c, -sign * st.headHt / r, b);
  t := tip;
  IF ~st.solid THEN
    s := ABS(st.thick) / 72 / 4 * st.factor;
    Turn(tip, c, -sign * s / r, t)
  END;
  IF Unit(t, b, u) THEN
    n.x := -u.y; n.y := u.x;
    base.x := t.x - st.headHt * u.x; base.y := t.y - st.headHt * u.y;
    IF st.solid THEN
      l[0] := t;
      l[1].x := base.x - st.headWid / 2 * n.x; l[1].y := base.y - st.headWid / 2 * n.y;
      l[2].x := base.x + st.headWid / 2 * n.x; l[2].y := base.y + st.headWid / 2 * n.y;
      Points("filled", l, 3); Points("polygon", l, 3)
    ELSE
      l[1] := t;
      l[0].x := base.x + st.headWid / 2 * n.x; l[0].y := base.y + st.headWid / 2 * n.y;
      Points("line", l, 2);
      l[0].x := base.x - st.headWid / 2 * n.x; l[0].y := base.y - st.headWid / 2 * n.y;
      Points("line", l, 2);
      l[0] := t; l[1] := b; Points("line", l, 2)
    END
  END;
  tip := b
END ArcHead;

(* Arrowheads on an arc are drawn as groff draws them: each head along
   the chord from its tip to the point arrowht back along the arc, where
   the arc then ends. *)
PROCEDURE (d: Driver) Arc*(s, c, e: Point; VAR st: PicOutput.Style);
  VAR r: LONGREAL;
BEGIN
  r := PicMath.Sqrt((s.x - c.x) * (s.x - c.x) + (s.y - c.y) * (s.y - c.y));
  IF r > 0 THEN
    IF PicObjects.StartHead IN st.heads THEN ArcHead(s, c, r, -1, st) END;
    IF PicObjects.EndHead IN st.heads THEN ArcHead(e, c, r, 1, st) END
  END;
  IF st.outline THEN
    PicIO.WriteString("arc"); WritePoint(s); WritePoint(c); WritePoint(e); PicIO.WriteLn
  END
END Arc;

PROCEDURE (d: Driver) Line*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style);
BEGIN
  Heads(p, n, st, FALSE); IF st.outline THEN Points("line", p, n) END
END Line;

PROCEDURE (d: Driver) Spline*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style);
BEGIN
  Heads(p, n, st, TRUE); IF st.outline THEN Points("spline", p, n) END
END Spline;

(* "text x y k n [ljust|rjust] [above|below] "s"", with each " and \
   in s after a \. The angle is not written (geometry-dump.md). *)
PROCEDURE (d: Driver) Text*(c: Point; str: PicObjects.String; k, n: INTEGER;
  colour: Ropes.Rope; angle: LONGREAL);
  VAR i, len: LONGINT; ch: CHAR; s: Ropes.Rope; just: SET;
BEGIN
  s := str.text; just := str.just;
  PicIO.WriteString("text"); WritePoint(c);
  PicIO.WriteChar(" "); PicIO.WriteInt(k); PicIO.WriteChar(" "); PicIO.WriteInt(n);
  IF PicObjects.LJust IN just THEN PicIO.WriteString(" ljust")
  ELSIF PicObjects.RJust IN just THEN PicIO.WriteString(" rjust")
  END;
  IF PicObjects.Above IN just THEN PicIO.WriteString(" above")
  ELSIF PicObjects.Below IN just THEN PicIO.WriteString(" below")
  END;
  PicIO.WriteString(' "');
  len := Ropes.Length(s);
  FOR i := 0 TO len - 1 DO
    ch := Ropes.Fetch(s, i);
    IF (ch = '"') OR (ch = "\") THEN PicIO.WriteChar("\") END;
    PicIO.WriteChar(ch)
  END;
  PicIO.WriteChar('"'); PicIO.WriteLn
END Text;

PROCEDURE (d: Driver) End*;
BEGIN
  PicIO.WriteString("end"); PicIO.WriteLn
END End;

END PicDump.
