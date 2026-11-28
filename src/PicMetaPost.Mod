MODULE PicMetaPost;
(* PicMetaPost: plain MetaPost (--mpost) and MetaFun (--metafun, the
   default), a PicOutput driver.

   Each picture is a figure, numbered from 1 over all the files
   (decision 33):

     beginfig(N);
     ... one statement for each primitive drawn ...
     endfig;

   with absolute coordinates in bp (points in inches times 72), y up,
   and its bounding box MetaPost's own (decision 35). Before the first
   figure come the variables the figures use, each set only if it is not
   known, so that lines copied from before the first picture may set
   them (decisions 34, 36):

     mppicbaselineskip  how far apart stacked strings are; 12bp
     mppiclinewidth     the default line width; 0.4pt
     mppicopenhead      an open arrowhead: plain's arrowhead, not closed

   and Finish writes "end" after the last.

   MetaPost draws the details (decision 8):
   - a line is drawn with withpen pencircle scaled mppiclinewidth, or
     its thickness, in points;
   - a dashed line with dashpattern(on L off L), and a dotted one with
     dashpattern(off L/2 on 0 off L/2), L its dashes' length or dots'
     spacing; a spline whose dashes have no length is drawn whole;
   - a filled shape is filled first, with (1 - v)white for a fill value
     v (decision 9: 0 white, 1 black, above 1 black), then outlined;
   - arrowheads with plain's drawarrow and drawdblarrow, ahlength and
     ahangle set (interim) from arrowht and arrowwid (decision 21); a
     dashed line's heads, and open ones (arrowhead = 0), as plain's
     drawarrow draws them, with filldraw arrowhead, or mppicopenhead;
   - circles and ellipses from fullcircle; an arc and a spline as the
     Bezier curves groff draws (an arc in pieces of at most a quarter
     circle; a spline a line to its first segment's midpoint, a
     quadratic curve from each midpoint to the next, and a line to its
     end);
   - each string as a label of its own, btex s etex, at its place
     among its object's strings, mppicbaselineskip apart; ljust and
     rjust with label.rt and label.lft, labeloffset 0 (interim), above
     and below moving it half a line, as groff does. The string is TeX,
     as it is written, or with --troff-text troff's text, which PicTroff
     writes as TeX.

   MetaFun, for ConTeXt, draws the same, but each picture is a graphic
   of its own (decision 7): if it names itself with figname (the last
   one it gives), one to be placed with \useMPgraphic{NAME},

     \startuseMPgraphic{NAME}
     ...
     \stopuseMPgraphic

   and otherwise one placed where the picture was,

     \startMPcode
     ...
     \stopMPcode

   Each graphic starts with what it needs, since ConTeXt may run it in
   an instance of its own: mppiclinewidth, as above, mppicopenhead, and
   mppicskip, how far apart stacked strings are: mppicbaselineskip if it
   is known, and otherwise LineHeight, the document's line height where
   the graphic is drawn (decision 38). A string is written as
   textext("s"), each " in it as "&ditto&". Nothing follows the last
   graphic. *)

IMPORT Ropes, PicIO, PicFormat, PicMath, PicObjects, PicOutput, PicColours, PicTroff;

CONST
  Pi = 3.14159265358979323846D0;
  MaxArc = 4;  (* the most pieces an arc is drawn in *)

TYPE
  Point = PicOutput.Point;
  Rope = Ropes.Rope;

  Driver* = POINTER TO DriverDesc;
  DriverDesc* = RECORD (PicOutput.DriverDesc)
    count: LONGINT;     (* the figures so far *)
    justified: BOOLEAN; (* labeloffset is 0 in this figure *)
    metafun: BOOLEAN;   (* MetaFun, not plain MetaPost *)
    troff: BOOLEAN;     (* strings are troff's, to be translated (--troff-text) *)
    name: Rope          (* MetaFun: the next graphic's name, or NIL *)
  END;

(* A new plain MetaPost driver. *)
PROCEDURE New*(): Driver;
  VAR d: Driver;
BEGIN
  NEW(d); d.count := 0; d.justified := FALSE; d.metafun := FALSE; d.troff := FALSE;
  d.name := NIL;
  RETURN d
END New;

(* A new MetaFun driver. *)
PROCEDURE NewMetaFun*(): Driver;
  VAR d: Driver;
BEGIN
  d := New(); d.metafun := TRUE;
  RETURN d
END NewMetaFun;

(* Whether d translates the strings' troff escapes into TeX
   (--troff-text, PicTroff). *)
PROCEDURE SetTroffText*(d: Driver; on: BOOLEAN);
BEGIN
  d.troff := on
END SetTroffText;

(* Names the next picture d draws (figname), or with NIL does not. *)
PROCEDURE SetName*(d: Driver; name: Rope);
BEGIN
  d.name := name
END SetName;

(* Writing *)

(* r := x with four decimals, its trailing zeros dropped. *)
PROCEDURE Num(VAR r: Rope; x: LONGREAL);
  VAR n: LONGINT;
BEGIN
  IF ABS(x) < 0.00005D0 THEN x := 0 END;  (* no "-0" *)
  PicFormat.Fixed(r, x, 4);
  n := Ropes.Length(r);
  WHILE Ropes.Fetch(r, n - 1) = "0" DO DEC(n) END;
  IF Ropes.Fetch(r, n - 1) = "." THEN DEC(n) END;
  r := Ropes.Substring(r, 0, n)
END Num;

PROCEDURE Add(VAR r: Rope; s: ARRAY OF CHAR);
BEGIN
  r := Ropes.Cat(r, Ropes.FromString(s))
END Add;

PROCEDURE AddNum(VAR r: Rope; x: LONGREAL);
  VAR n: Rope;
BEGIN
  Num(n, x); r := Ropes.Cat(r, n)
END AddNum;

(* "(x,y)", p in bp *)
PROCEDURE AddPoint(VAR r: Rope; p: Point);
BEGIN
  Add(r, "("); AddNum(r, p.x * 72); Add(r, ","); AddNum(r, p.y * 72); Add(r, ")")
END AddPoint;

(* s as a MetaPost string: in quotes, each " in it as "&ditto&" *)
PROCEDURE WriteString(s: Rope);
  VAR i, n: LONGINT; c: CHAR;
BEGIN
  PicIO.WriteChar(22X); n := Ropes.Length(s);
  FOR i := 0 TO n - 1 DO
    c := Ropes.Fetch(s, i);
    IF c = 22X THEN PicIO.WriteString('"&ditto&"') ELSE PicIO.WriteChar(c) END
  END;
  PicIO.WriteChar(22X)
END WriteString;

PROCEDURE WriteNum(x: LONGREAL);
  VAR r: Rope;
BEGIN
  Num(r, x); PicIO.WriteRope(r)
END WriteNum;

(* Whether name is one of groff's numbered greys, "grey0" to
   "grey100", which ConTeXt does not know *)
PROCEDURE NumberedGrey(name: Rope): BOOLEAN;
  VAR i, n: LONGINT; c: CHAR; r, g, b: INTEGER;
BEGIN
  n := Ropes.Length(name);
  IF (n <= 4) OR (Ropes.CompareString(Ropes.Substring(name, 0, 4), "grey") # 0) THEN
    RETURN FALSE
  END;
  FOR i := 4 TO n - 1 DO
    c := Ropes.Fetch(name, i); IF (c < "0") OR (c > "9") THEN RETURN FALSE END
  END;
  RETURN PicColours.Find(name, r, g, b)
END NumberedGrey;

(* " withcolor C" for the colour named name; nothing, which is black,
   for NIL, an empty name, or, in plain MetaPost, a name groff does not
   know. Plain MetaPost: its red, green and blue as groff gives them
   (decision 40). MetaFun: the name, as ConTeXt knows it, with groff's
   grey spellings as gray, and a numbered grey as its grey (decision
   41). *)
PROCEDURE Colour(d: Driver; name: Rope);
  VAR r, g, b: INTEGER;
BEGIN
  IF (name = NIL) OR (Ropes.Length(name) = 0) THEN RETURN END;
  IF ~d.metafun THEN
    IF PicColours.Find(name, r, g, b) THEN
      PicIO.WriteString(" withcolor ("); WriteNum(r / 255.0D0); PicIO.WriteChar(",");
      WriteNum(g / 255.0D0); PicIO.WriteChar(","); WriteNum(b / 255.0D0);
      PicIO.WriteChar(")")
    END
  ELSIF NumberedGrey(name) THEN
    IF PicColours.Find(name, r, g, b) THEN END;
    PicIO.WriteString(" withcolor "); WriteNum(r / 255.0D0); PicIO.WriteString("white")
  ELSE
    IF Ropes.EqualString(name, "grey") OR Ropes.EqualString(name, "dimgrey")
      OR Ropes.EqualString(name, "slategrey") OR Ropes.EqualString(name, "lightslategrey") THEN
      name := Ropes.Cat(Ropes.Substring(name, 0, Ropes.Length(name) - 4),
        Ropes.FromString("gray"))
    END;
    PicIO.WriteString(" withcolor "); WriteString(name)
  END
END Colour;

(* " withpen ...", the dashes, and the colour, for an outline drawn as
   st says *)
PROCEDURE Pen(d: Driver; VAR st: PicOutput.Style; dashes: BOOLEAN);
  VAR l: LONGREAL;
BEGIN
  Colour(d, st.stroke);
  PicIO.WriteString(" withpen pencircle scaled ");
  IF st.thick < 0 THEN PicIO.WriteString("mppiclinewidth")
  ELSE WriteNum(st.thick); PicIO.WriteString("pt")
  END;
  IF dashes & (st.dash # PicObjects.Solid) & (st.dashLen > 0) THEN
    l := st.dashLen * 72;
    IF st.dash = PicObjects.Dashed THEN
      PicIO.WriteString(" dashed dashpattern(on "); WriteNum(l);
      PicIO.WriteString(" off "); WriteNum(l); PicIO.WriteChar(")")
    ELSE
      PicIO.WriteString(" dashed dashpattern(off "); WriteNum(l / 2);
      PicIO.WriteString(" on 0 off "); WriteNum(l / 2); PicIO.WriteChar(")")
    END
  END
END Pen;

(* Statements *)

(* Fills the closed path p, then outlines it, as st says: filled with
   its shade, if it has one, and otherwise its fill value's grey. *)
PROCEDURE Closed(d: Driver; p: Rope; VAR st: PicOutput.Style);
  VAR g: LONGREAL;
BEGIN
  IF st.fill THEN
    g := 1 - st.fillVal; IF g < 0 THEN g := 0 END;
    PicIO.WriteString("fill "); PicIO.WriteRope(p);
    IF st.shaded THEN Colour(d, st.shade)
    ELSE PicIO.WriteString(" withcolor "); WriteNum(g); PicIO.WriteString("white")
    END;
    PicIO.WriteChar(";"); PicIO.WriteLn
  END;
  IF st.outline THEN
    PicIO.WriteString("draw "); PicIO.WriteRope(p); Pen(d, st, TRUE);
    PicIO.WriteChar(";"); PicIO.WriteLn
  END
END Closed;

(* The head at the end of p, or (reverse) at its start. *)
PROCEDURE Head(d: Driver; p: Rope; reverse: BOOLEAN; VAR st: PicOutput.Style);
BEGIN
  IF st.solid THEN PicIO.WriteString("filldraw arrowhead ")
  ELSE PicIO.WriteString("draw mppicopenhead ")
  END;
  IF reverse THEN PicIO.WriteString("reverse ") END;
  PicIO.WriteRope(p); Pen(d, st, FALSE); PicIO.WriteChar(";"); PicIO.WriteLn
END Head;

(* Draws the open path p, with the heads st has. *)
PROCEDURE Open(d: Driver; p: Rope; VAR st: PicOutput.Style);
  VAR start, end: BOOLEAN;
BEGIN
  start := PicObjects.StartHead IN st.heads; end := PicObjects.EndHead IN st.heads;
  IF start OR end THEN
    PicIO.WriteString("interim ahlength := "); WriteNum(st.headHt * 72);
    PicIO.WriteString("; interim ahangle := ");
    WriteNum(2 * PicMath.Atan2(st.headWid / 2, st.headHt) * 180 / Pi);
    PicIO.WriteChar(";"); PicIO.WriteLn
  END;
  IF st.outline & (start OR end) & st.solid
    & ((st.dash = PicObjects.Solid) OR (st.dashLen <= 0)) THEN
    IF start & end THEN PicIO.WriteString("drawdblarrow ")
    ELSIF start THEN PicIO.WriteString("drawarrow reverse ")
    ELSE PicIO.WriteString("drawarrow ")
    END;
    PicIO.WriteRope(p); Pen(d, st, FALSE); PicIO.WriteChar(";"); PicIO.WriteLn
  ELSE
    IF st.outline THEN
      PicIO.WriteString("draw "); PicIO.WriteRope(p); Pen(d, st, TRUE);
      PicIO.WriteChar(";"); PicIO.WriteLn
    END;
    IF start THEN Head(d, p, TRUE, st) END;
    IF end THEN Head(d, p, FALSE, st) END
  END
END Open;

(* The driver's procedures *)

(* The MetaFun graphic's start, and what it needs. *)
PROCEDURE BeginGraphic(d: Driver);
BEGIN
  IF d.name # NIL THEN
    PicIO.WriteString("\startuseMPgraphic{"); PicIO.WriteRope(d.name); PicIO.WriteChar("}")
  ELSE PicIO.WriteString("\startMPcode")
  END;
  PicIO.WriteLn;
  PicIO.WriteString("if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi");
  PicIO.WriteLn;
  PicIO.WriteString("vardef mppicskip = if known mppicbaselineskip: mppicbaselineskip");
  PicIO.WriteString(" else: LineHeight fi enddef;"); PicIO.WriteLn;
  PicIO.WriteString("vardef mppicopenhead expr p = save q; path q; q = arrowhead p;");
  PicIO.WriteString(" subpath (0, length q - 1) of q enddef;"); PicIO.WriteLn
END BeginGraphic;

PROCEDURE (d: Driver) Begin*(VAR lo, hi: Point);
BEGIN
  INC(d.count); d.justified := FALSE;
  IF d.metafun THEN BeginGraphic(d); RETURN END;
  IF d.count = 1 THEN
    PicIO.WriteString("if unknown mppicbaselineskip: mppicbaselineskip := 12bp; fi");
    PicIO.WriteLn;
    PicIO.WriteString("if unknown mppiclinewidth: mppiclinewidth := 0.4pt; fi");
    PicIO.WriteLn;
    PicIO.WriteString("vardef mppicopenhead expr p = save q; path q; q = arrowhead p;");
    PicIO.WriteString(" subpath (0, length q - 1) of q enddef;"); PicIO.WriteLn
  END;
  PicIO.WriteString("beginfig("); PicIO.WriteInt(d.count); PicIO.WriteString(");");
  PicIO.WriteLn
END Begin;

PROCEDURE (d: Driver) Polygon*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style);
  VAR r: Rope; i: INTEGER;
BEGIN
  r := Ropes.FromString("(");
  FOR i := 0 TO n - 1 DO AddPoint(r, p[i]); Add(r, "--") END;
  Add(r, "cycle)");
  Closed(d, r, st)
END Polygon;

(* One closed path, its sides and its corners, each a quarter circle as
   one Bézier curve, from the bottom counter-clockwise; its dashes run
   along all of it, as groff's do. *)
PROCEDURE (d: Driver) RoundedBox*(c: Point; wid, ht, rad: LONGREAL; VAR st: PicOutput.Style);
  CONST kappa = 0.55228474983079339840D0;  (* 4/3 (sqrt 2 - 1) *)
  VAR r: Rope; l, b, rt, t, k: LONGREAL;

  PROCEDURE P(x, y: LONGREAL);
    VAR p: Point;
  BEGIN
    p.x := x; p.y := y; AddPoint(r, p)
  END P;

  PROCEDURE Corner(x0, y0, x1, y1, x2, y2, x3, y3: LONGREAL);
  BEGIN
    P(x0, y0); Add(r, "..controls "); P(x1, y1); Add(r, " and "); P(x2, y2);
    Add(r, ".."); P(x3, y3)
  END Corner;

BEGIN
  l := c.x - wid / 2; rt := c.x + wid / 2; b := c.y - ht / 2; t := c.y + ht / 2;
  k := kappa * rad;
  r := Ropes.FromString("(");
  P(l + rad, b); Add(r, "--");
  Corner(rt - rad, b, rt - rad + k, b, rt, b + rad - k, rt, b + rad); Add(r, "--");
  Corner(rt, t - rad, rt, t - rad + k, rt - rad + k, t, rt - rad, t); Add(r, "--");
  Corner(l + rad, t, l + rad - k, t, l, t - rad + k, l, t - rad); Add(r, "--");
  P(l, b + rad); Add(r, "..controls "); P(l, b + rad - k); Add(r, " and ");
  P(l + rad - k, b); Add(r, "..cycle)");
  Closed(d, r, st)
END RoundedBox;

PROCEDURE (d: Driver) Circle*(c: Point; rad: LONGREAL; VAR st: PicOutput.Style);
  VAR r: Rope;
BEGIN
  r := Ropes.FromString("(fullcircle scaled "); AddNum(r, 2 * rad * 72);
  Add(r, " shifted "); AddPoint(r, c); Add(r, ")");
  Closed(d, r, st)
END Circle;

PROCEDURE (d: Driver) Ellipse*(c: Point; wid, ht: LONGREAL; VAR st: PicOutput.Style);
  VAR r: Rope;
BEGIN
  r := Ropes.FromString("(fullcircle xscaled "); AddNum(r, wid * 72);
  Add(r, " yscaled "); AddNum(r, ht * 72);
  Add(r, " shifted "); AddPoint(r, c); Add(r, ")");
  Closed(d, r, st)
END Ellipse;

(* An arc counter-clockwise from s to e, in pieces of at most a quarter
   circle, each the usual cubic: its control points on the tangents,
   4/3 tan(a/4) of the radius from its ends, for a piece of angle a. A
   start and end that are the same are a whole circle. *)
PROCEDURE (d: Driver) Arc*(s, c, e: Point; VAR st: PicOutput.Style);
  VAR r: Rope; rad, a0, a1, sweep, t0, t1, k: LONGREAL; m, i: INTEGER;
    p0, p1, c0, c1: Point;
BEGIN
  rad := PicMath.Sqrt((s.x - c.x) * (s.x - c.x) + (s.y - c.y) * (s.y - c.y));
  a0 := PicMath.Atan2(s.y - c.y, s.x - c.x); a1 := PicMath.Atan2(e.y - c.y, e.x - c.x);
  sweep := a1 - a0;
  IF sweep <= 0 THEN sweep := sweep + 2 * Pi END;
  m := 1; WHILE (m < MaxArc) & (sweep > m * Pi / 2 + 1.0D-9) DO INC(m) END;
  k := 4 / 3 * PicMath.Sin(sweep / m / 4) / PicMath.Cos(sweep / m / 4) * rad;
  r := Ropes.FromString("("); AddPoint(r, s);
  p0 := s; t0 := a0;
  FOR i := 1 TO m DO
    t1 := a0 + sweep * i / m;
    IF i = m THEN p1 := e
    ELSE p1.x := c.x + rad * PicMath.Cos(t1); p1.y := c.y + rad * PicMath.Sin(t1)
    END;
    c0.x := p0.x - k * PicMath.Sin(t0); c0.y := p0.y + k * PicMath.Cos(t0);
    c1.x := p1.x + k * PicMath.Sin(t1); c1.y := p1.y - k * PicMath.Cos(t1);
    Add(r, "..controls "); AddPoint(r, c0); Add(r, " and "); AddPoint(r, c1);
    Add(r, ".."); AddPoint(r, p1);
    p0 := p1; t0 := t1
  END;
  Add(r, ")");
  Open(d, r, st)
END Arc;

PROCEDURE (d: Driver) Line*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style);
  VAR r: Rope; i: INTEGER;
BEGIN
  r := Ropes.FromString("("); AddPoint(r, p[0]);
  FOR i := 1 TO n - 1 DO Add(r, "--"); AddPoint(r, p[i]) END;
  Add(r, ")");
  Open(d, r, st)
END Line;

(* As groff draws it: a line from p[0] to the middle of the first
   segment, from each middle to the next the quadratic curve guided by
   the point between them (as a cubic, its control points two thirds of
   the way from its ends to that point), and a line to p[n-1]. *)
PROCEDURE (d: Driver) Spline*(VAR p: ARRAY OF Point; n: INTEGER; VAR st: PicOutput.Style);
  VAR r: Rope; i: INTEGER; m0, m1, c: Point;
BEGIN
  r := Ropes.FromString("("); AddPoint(r, p[0]);
  IF n > 2 THEN
    m0.x := (p[0].x + p[1].x) / 2; m0.y := (p[0].y + p[1].y) / 2;
    Add(r, "--"); AddPoint(r, m0);
    FOR i := 1 TO n - 2 DO
      m1.x := (p[i].x + p[i + 1].x) / 2; m1.y := (p[i].y + p[i + 1].y) / 2;
      c.x := (m0.x + 2 * p[i].x) / 3; c.y := (m0.y + 2 * p[i].y) / 3;
      Add(r, "..controls "); AddPoint(r, c);
      c.x := (m1.x + 2 * p[i].x) / 3; c.y := (m1.y + 2 * p[i].y) / 3;
      Add(r, " and "); AddPoint(r, c); Add(r, ".."); AddPoint(r, m1);
      m0 := m1
    END
  END;
  Add(r, "--"); AddPoint(r, p[n - 1]); Add(r, ")");
  Open(d, r, st)
END Spline;

(* A "command"'s text, as a MetaPost comment on a line of its own
   (decision 45); a new line or carriage return in it is a space. *)
PROCEDURE (d: Driver) Comment*(text: Rope);
  VAR i, n: LONGINT; ch: CHAR;
BEGIN
  PicIO.WriteString("% ");
  n := Ropes.Length(text);
  FOR i := 0 TO n - 1 DO
    ch := Ropes.Fetch(text, i);
    IF (ch = 0AX) OR (ch = 0DX) THEN ch := " " END;
    PicIO.WriteChar(ch)
  END;
  PicIO.WriteLn
END Comment;

(* A string turned ("aligned") is drawn as its label's picture, turned
   about c. *)
PROCEDURE (d: Driver) Text*(c: Point; str: PicObjects.String; k, n: INTEGER;
  colour: Ropes.Rope; angle: LONGREAL);
  VAR off: LONGREAL; s: Rope; just: SET;
BEGIN
  s := str.text; just := str.just;
  IF d.troff THEN PicTroff.Translate(s, d.metafun, str.file^, str.line, s) END;
  IF (just * {PicObjects.LJust, PicObjects.RJust} # {}) & ~d.justified THEN
    PicIO.WriteString("interim labeloffset := 0;"); PicIO.WriteLn; d.justified := TRUE
  END;
  IF angle # 0 THEN PicIO.WriteString("draw thelabel") ELSE PicIO.WriteString("label") END;
  IF PicObjects.LJust IN just THEN PicIO.WriteString(".rt")
  ELSIF PicObjects.RJust IN just THEN PicIO.WriteString(".lft")
  END;
  IF d.metafun THEN
    PicIO.WriteString("(textext("); WriteString(s); PicIO.WriteString("), (")
  ELSE
    PicIO.WriteString("(btex "); PicIO.WriteRope(s); PicIO.WriteString(" etex, (")
  END;
  WriteNum(c.x * 72); PicIO.WriteChar(","); WriteNum(c.y * 72);
  off := (n - 1) / 2 - k;
  IF PicObjects.Above IN just THEN off := off + 0.5D0
  ELSIF PicObjects.Below IN just THEN off := off - 0.5D0
  END;
  IF off # 0 THEN
    IF off > 0 THEN PicIO.WriteChar("+") END;
    WriteNum(off);
    IF d.metafun THEN PicIO.WriteString("mppicskip")
    ELSE PicIO.WriteString("mppicbaselineskip")
    END
  END;
  PicIO.WriteString("))");
  IF angle # 0 THEN
    PicIO.WriteString(" rotatedaround(("); WriteNum(c.x * 72); PicIO.WriteChar(",");
    WriteNum(c.y * 72); PicIO.WriteString("), "); WriteNum(angle); PicIO.WriteChar(")")
  END;
  Colour(d, colour); PicIO.WriteChar(";"); PicIO.WriteLn
END Text;

PROCEDURE (d: Driver) End*;
BEGIN
  IF ~d.metafun THEN PicIO.WriteString("endfig;")
  ELSIF d.name # NIL THEN PicIO.WriteString("\stopuseMPgraphic")
  ELSE PicIO.WriteString("\stopMPcode")
  END;
  PicIO.WriteLn
END End;

(* Ends the output: "end" for plain MetaPost, nothing for MetaFun. *)
PROCEDURE Finish*(d: Driver);
BEGIN
  IF ~d.metafun THEN PicIO.WriteString("end"); PicIO.WriteLn END
END Finish;

END PicMetaPost.
