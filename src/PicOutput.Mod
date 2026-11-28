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
   higher than maxpsht (their values there too), shrunk to fit. But if
   the .PS line gives a width or a height (Size), scale, maxpswid and
   maxpsht are not used: the picture, in its units, is scaled to that
   width, or to that height if it is given and the width is not, or if
   the picture would otherwise be higher. A size that is negative or
   not finite is not used (groff's draws the picture scaled by a
   negative factor: docs/dialect-notes.md), but still stops scale and
   the rest from being used. A size given for a picture that has no
   width or no height is reported, as groff's pic reports it, at the
   end of the picture, and not counted as an error; so is a negative
   one (decision 31), which groff's does not report. Every point and
   size a driver is given is in inches, so scaled, with y up.

   Each object is drawn as groff draws it: a box as a polygon from its
   lower right corner counter-clockwise, a slanted one too, a rounded
   one as RoundedBox says, a circle, an ellipse, an arc
   (counter-clockwise from its start), a line or a spline; a move, and
   an invisible one, not at all (but see below); a polygon through its vertices,
   without arrowheads; a clockwise arc as the counter-clockwise one from
   its end to its start. Then its strings, each with its place among
   them: at the center of a box, circle, ellipse, text or arc, halfway
   from a line's or spline's start to its end, at the mean of a
   polygon's vertices, and at the end of a move. An "aligned" line,
   arrow, spline, polygon or arc has its strings turned along it, by the
   angle from its start to its end; a move's, and a closed object's, are
   not turned.
   As groff's: a dashed or dotted object is drawn even if invisible; a
   box, circle or ellipse that is filled is filled even if invisible,
   and a polygon only if it is drawn. Other kinds are not filled. A
   dashed or dotted object whose dashes have no length (0 or less) has
   no line or outline drawn, but its fill and arrowheads are; a spline
   is drawn whole, so it is drawn. A string with no text is not drawn,
   though it takes its place among its object's.
   A line or spline with an arrowhead and no length is not drawn: groff
   reports "cannot draw arrow on object with zero length", at the end of
   the picture, and does not count it as an error (its exit status
   stays 0). *)

IMPORT Ropes, PicIO, PicInput, PicEnv, PicMath, PicObjects;

CONST
  MaxExponent = 100000;  (* an exponent is held below this; 10^it is infinite *)

TYPE
  Point* = PicObjects.Point;

  (* How a primitive is drawn, beyond its points. *)
  Style* = RECORD
    heads*: SET;                  (* PicObjects.StartHead, EndHead *)
    headWid*, headHt*: LONGREAL;  (* arrowwid and arrowht, in inches *)
    solid*: BOOLEAN;              (* solid heads (arrowhead # 0), or open *)
    thick*: LONGREAL;             (* the thickness in points; < 0: the default *)
    factor*: LONGREAL;            (* inches to a unit of the picture's *)
    dash*: INTEGER;               (* PicObjects.Solid, Dashed or Dotted *)
    dashLen*: LONGREAL;           (* the dashes' length or dots' spacing, inches *)
    outline*: BOOLEAN;            (* whether the line or outline is drawn *)
    fill*: BOOLEAN;               (* whether a closed shape is filled, first *)
    fillVal*: LONGREAL;           (* how dark: 0 white, 1 black; may be > 1 *)
    stroke*: Ropes.Rope;          (* the colour of the lines and heads, or NIL *)
    shaded*: BOOLEAN;             (* whether it is filled with shade, not fillVal's grey *)
    shade*: Ropes.Rope            (* the fill's colour; NIL (empty) is black *)
  END;

  Driver* = POINTER TO DriverDesc;
  DriverDesc* = RECORD END;

VAR
  psWid, psHt: LONGREAL;      (* the .PS line's width and height *)
  wGiven, hGiven: BOOLEAN;    (* whether each was given, and not 0 *)

(* The driver's procedures. Each draws the primitive it names. *)

(* A picture starts; lo and hi are the corners of its bounding box. *)
PROCEDURE (d: Driver) Begin*(VAR lo, hi: Point);
BEGIN
END Begin;

(* A closed polygon through p[0 .. n-1]. *)
PROCEDURE (d: Driver) Polygon*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: Style);
BEGIN
END Polygon;

(* A box wid by ht centred at c, with its corners rounded, quarter
   circles of radius r, at most half its smaller side. As groff draws
   it: filled first, as four circles of radius r centred at the rounded
   corners' centers, from the upper right counter-clockwise, and two
   rectangles, one as wide as the box and one as high; then its
   outline, as the corners, each an arc counter-clockwise from the lower
   left, and then the sides, counter-clockwise from the left. *)
PROCEDURE (d: Driver) RoundedBox*(c: Point; wid, ht, r: LONGREAL; VAR st: Style);
BEGIN
END RoundedBox;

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

(* The string s (s.text), the kth (from 0) of the n strings centred
   at c, placed as s.just says (PicObjects.LJust, RJust, Above, Below):
   groff stacks the strings one line apart about c, then puts the start (LJust) or
   the end (RJust) of each at its place, or its middle, and moves it up
   (Above) or down (Below) half a line. It is drawn in the colour
   named colour, its object's outline colour, or as text is by default
   if colour is NIL. If angle is not 0, the strings, placed so, are
   then turned about c by angle degrees, counter-clockwise ("aligned"). *)
PROCEDURE (d: Driver) Text*(c: Point; s: PicObjects.String; k, n: INTEGER;
  colour: Ropes.Rope; angle: LONGREAL);
BEGIN
END Text;

(* The text of a "command", to be written where it is among the
   drawing's primitives, if the driver can: a MetaPost comment, say. *)
PROCEDURE (d: Driver) Comment*(text: Ropes.Rope);
BEGIN
END Comment;

(* The picture ends. *)
PROCEDURE (d: Driver) End*;
BEGIN
END End;

(* The .PS line *)

(* Whether the characters at t[i ..], before e, are word, in either
   case; if so, i is moved past them. *)
PROCEDURE Word(VAR t: ARRAY OF CHAR; VAR i: LONGINT; e: LONGINT; word: ARRAY OF CHAR): BOOLEAN;
  VAR k: LONGINT; ch: CHAR;
BEGIN
  k := 0;
  WHILE word[k] # 0X DO
    IF i + k >= e THEN RETURN FALSE END;
    ch := CAP(t[i + k]);
    IF ch # CAP(word[k]) THEN RETURN FALSE END;
    INC(k)
  END;
  INC(i, k);
  RETURN TRUE
END Word;

(* Reads a number from t[i .. e-1] as C's scanf reads one with %lf,
   after blanks: a sign, digits with a decimal point, an exponent; or
   inf, infinity or nan. TRUE if one is there: x is its value (0 for
   nan) and nonzero whether it is not 0 (TRUE for nan), and i is moved
   past it. Hexadecimal numbers are not read (dialect notes). *)
PROCEDURE ScanReal(VAR t: ARRAY OF CHAR; VAR i: LONGINT; e: LONGINT;
  VAR x: LONGREAL; VAR nonzero: BOOLEAN): BOOLEAN;
  VAR j, exp, places: LONGINT; digits, negative, expNegative: BOOLEAN;

  PROCEDURE Digit(k: LONGINT): BOOLEAN;
  BEGIN
    RETURN (k < e) & (t[k] >= "0") & (t[k] <= "9")
  END Digit;

BEGIN
  x := 0; nonzero := FALSE;
  WHILE (i < e) & ((t[i] = " ") OR (t[i] = 09X)) DO INC(i) END;
  j := i; negative := FALSE;
  IF (j < e) & ((t[j] = "+") OR (t[j] = "-")) THEN negative := t[j] = "-"; INC(j) END;
  IF Word(t, j, e, "infinity") OR Word(t, j, e, "inf") THEN
    x := PicMath.Pow(10, MaxExponent); nonzero := TRUE
  ELSIF Word(t, j, e, "nan") THEN
    nonzero := TRUE
  ELSE
    digits := FALSE; places := 0;
    WHILE Digit(j) DO x := x * 10 + (ORD(t[j]) - ORD("0")); digits := TRUE; INC(j) END;
    IF (j < e) & (t[j] = ".") THEN
      INC(j);
      WHILE Digit(j) DO x := x * 10 + (ORD(t[j]) - ORD("0")); digits := TRUE; INC(places); INC(j) END
    END;
    IF ~digits THEN x := 0; RETURN FALSE END;
    exp := 0;
    IF (j < e) & ((t[j] = "e") OR (t[j] = "E")) THEN
      (* as glibc's: an "e" not followed by an exponent is no number *)
      INC(j); expNegative := FALSE;
      IF (j < e) & ((t[j] = "+") OR (t[j] = "-")) THEN expNegative := t[j] = "-"; INC(j) END;
      IF ~Digit(j) THEN x := 0; RETURN FALSE END;
      WHILE Digit(j) DO
        IF exp < MaxExponent THEN exp := exp * 10 + (ORD(t[j]) - ORD("0")) END;
        INC(j)
      END;
      IF expNegative THEN exp := -exp END
    END;
    IF x # 0 THEN x := x * PicMath.Pow(10, exp - places) END;
    nonzero := x # 0
  END;
  IF negative THEN x := -x END;
  i := j;
  RETURN TRUE
END ScanReal;

(* A picture starts; t[start .. start+len-1] is its .PS line, or len = 0
   if it has none. Reads the width and height the line may give after
   ".PS", as groff 1.25's pic reads them, with C's scanf and "%lf %lf":
   whatever follows them is ignored, and if the first is not a number
   the second is not read. *)
PROCEDURE Size*(VAR t: ARRAY OF CHAR; start, len: LONGINT);
  VAR i, e: LONGINT;
BEGIN
  psWid := 0; psHt := 0; wGiven := FALSE; hGiven := FALSE;
  IF len > 3 THEN
    i := start + 3; e := start + len;
    IF ScanReal(t, i, e, psWid, wGiven) & ScanReal(t, i, e, psHt, hGiven) THEN END
  END
END Size;

(* Drawing *)

(* p scaled by f. *)
PROCEDURE Scaled(p: Point; f: LONGREAL; VAR q: Point);
BEGIN
  q.x := p.x * f; q.y := p.y * f
END Scaled;

(* The factor that takes the picture, lo to hi in its units, to inches,
   as the module's comment says. *)
PROCEDURE Factor(VAR lo, hi: Point): LONGREAL;
  VAR f, w, h, max: LONGREAL; byWid: BOOLEAN; name: PicInput.Name;
BEGIN
  IF wGiven OR hGiven THEN
    f := 1; byWid := FALSE; name := PicInput.File();
    w := hi.x - lo.x; h := hi.y - lo.y;
    IF wGiven THEN
      IF w = 0 THEN
        PicIO.ErrorUncounted(name^, PicInput.Line(), "width specified for picture with zero width")
      ELSIF psWid < 0 THEN  (* decision 31 *)
        PicIO.ErrorUncounted(name^, PicInput.Line(), "negative width specified for picture")
      ELSIF (psWid > 0) & PicMath.Finite(psWid / w) THEN f := psWid / w; byWid := TRUE
      END
    END;
    IF hGiven THEN
      IF h = 0 THEN
        PicIO.ErrorUncounted(name^, PicInput.Line(), "height specified for picture with zero height")
      ELSIF psHt < 0 THEN  (* decision 31 *)
        PicIO.ErrorUncounted(name^, PicInput.Line(), "negative height specified for picture")
      ELSIF (psHt > 0) & PicMath.Finite(psHt / h) & (~byWid OR (h * f > psHt)) THEN f := psHt / h
      END
    END;
    RETURN f
  END;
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

(* The angle, in degrees counter-clockwise, o's strings are turned by:
   if o is "aligned" and is a line, arrow, spline, polygon or arc, that
   from its start to its end; else 0. *)
PROCEDURE Angle(o: PicObjects.Object): LONGREAL;
  CONST pi = 3.14159265358979323846D0;
  VAR a: LONGREAL;
BEGIN
  a := 0;
  IF o.aligned & (o.kind IN {PicObjects.Line, PicObjects.Arrow, PicObjects.Spline,
    PicObjects.Polygon, PicObjects.Arc})
    & ((o.start.x # o.end.x) OR (o.start.y # o.end.y)) THEN
    a := PicMath.Atan2(o.end.y - o.start.y, o.end.x - o.start.x) * 180 / pi
  END;
  RETURN a
END Angle;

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
    name: PicInput.Name; i: INTEGER; visible: BOOLEAN;
BEGIN
  st.heads := o.heads; st.headWid := o.headWid * f; st.headHt := o.headHt * f;
  st.solid := o.solid; st.thick := o.thick; st.factor := f;
  st.dash := o.dash; st.dashLen := o.dashLen * f; st.fillVal := o.fillVal;
  st.stroke := o.stroke; st.shade := o.shade; st.shaded := o.shaded;
  visible := ~o.invis OR (o.dash # PicObjects.Solid);
  st.outline := visible &
    ((o.dash = PicObjects.Solid) OR (o.dashLen > 0) OR (o.kind = PicObjects.Spline));
  st.fill := o.fill & ((o.kind IN {PicObjects.Box, PicObjects.Circle, PicObjects.Ellipse})
    OR (o.kind = PicObjects.Polygon) & visible);
  IF ~st.outline & ~st.fill & ~(visible & (o.heads # {})) THEN RETURN END;
  WITH o: PicObjects.Closed DO
    Scaled(o.center, f, c); w := o.wid * f; h := o.ht * f;
    CASE o.kind OF
      PicObjects.Box:
      IF o.rad > 0 THEN d.RoundedBox(c, ABS(w), ABS(h), o.rad * f, st)
      ELSIF (o.xslant # 0) OR (o.yslant # 0) THEN
        PicObjects.SlantCorners(o, p);
        FOR i := 0 TO 3 DO Scaled(p[i], f, p[i]) END;
        d.Polygon(p, 4, st)
      ELSE
        p[0].x := c.x + w / 2; p[0].y := c.y - h / 2;
        p[1].x := c.x + w / 2; p[1].y := c.y + h / 2;
        p[2].x := c.x - w / 2; p[2].y := c.y + h / 2;
        p[3].x := c.x - w / 2; p[3].y := c.y - h / 2;
        d.Polygon(p, 4, st)
      END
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

(* Gives d the commands, from cmd on, that come after the object o (NIL:
   before the first); cmd becomes the first after them. *)
PROCEDURE Commands(d: Driver; VAR cmd: PicObjects.Command; o: PicObjects.Object);
BEGIN
  WHILE (cmd # NIL) & (cmd.after = o) DO d.Comment(cmd.text); cmd := cmd.next END
END Commands;

(* Draws the picture's objects with d, if it has any, and gives it the
   picture's commands, each after the object made before it. *)
PROCEDURE Draw*(d: Driver);
  VAR lo, hi, c: Point; f, a: LONGREAL; o: PicObjects.Object; s: PicObjects.String;
    k: INTEGER; cmd: PicObjects.Command;
BEGIN
  IF PicObjects.Bounds(lo, hi) THEN
    f := Factor(lo, hi);
    Scaled(lo, f, lo); Scaled(hi, f, hi);
    d.Begin(lo, hi);
    cmd := PicObjects.commands; Commands(d, cmd, NIL);
    o := PicObjects.first;
    WHILE o # NIL DO
      Shape(d, o, f);
      StringsAt(o, c); Scaled(c, f, c); a := Angle(o);
      s := o.strings; k := 0;
      WHILE s # NIL DO
        IF Ropes.Length(s.text) > 0 THEN d.Text(c, s, k, o.count, o.stroke, a) END;
        INC(k); s := s.next
      END;
      Commands(d, cmd, o);
      o := o.next
    END;
    d.End
  END
END Draw;

BEGIN
  psWid := 0; psHt := 0; wGiven := FALSE; hGiven := FALSE
END PicOutput.
