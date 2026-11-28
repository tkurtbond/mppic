# The geometry dump

`mppic --dump` writes, instead of MetaPost, what each picture draws:
one line for each primitive, with its points in inches. It is how
mppic is tested against groff 1.25 (decision 17): `tools/groffdump`
makes the same dump from groff's output, `tools/dumpcmp` compares two
dumps within a tolerance, and `make oracle` (`tools/oracle`) does both
for every case with an expected dump, `test/cases/<name>.dump`, and
for the corpus.

The dump is written by `PicDump`, a `PicOutput` driver, so it sees
the picture as the MetaPost drivers will: placed, scaled and sorted
into primitives by `PicOutput.Draw`.

## Form

Lines outside pictures are not copied. Each picture that draws
anything is

    picture N
    bbox X0 Y0 X1 Y1
    ... one line for each primitive, in the order groff draws them ...
    end

N counts the pictures dumped, from 1. A picture with no objects, or
one given up after an error, writes nothing and is not counted.

Every number is in inches, after the picture is scaled (by `scale`,
and to fit `maxpswid` and `maxpsht`), with y up, as pic's own
coordinates: not groff's page coordinates, whose y runs down. Numbers
are written with four decimals; one nearer 0 than 0.00005 is written
`0.0000`. A point is two numbers, x then y.

| Line | Meaning |
|---|---|
| `bbox x0 y0 x1 y1` | the picture's bounding box, lower left and upper right |
| `polygon n p1 … pn` | a closed polygon: a box, upright or slanted, from its lower right corner counter-clockwise, a `polygon`, through its points, or an arrowhead's outline |
| `filled n p1 … pn` | a filled polygon: a box, polygon or solid arrowhead |
| `line n p1 … pn` | an open polyline: a line or arrow, or a stroke of an open arrowhead |
| `spline n p1 … pn` | a spline from p1 to pn, guided by the points between |
| `circle c r` | a circle, its centre and radius |
| `ellipse c w h` | an ellipse, its centre, width and height |
| `arc s c e` | an arc about c, counter-clockwise from s to e (a `cw` arc from its end to its start) |
| `text c k n [j] "s"` | the kth string (from 0) of the n an object has, about c; j is how it is placed, `ljust` or `rjust`, then `above` or `below`, or nothing for centred |
| `fillcircle c r`, `fillellipse c w h` | a filled circle or ellipse |

In a `text` line, each `"` and `\` in the string has a `\` before it.
The string is as written in the picture; its stacking (the kth of n
is placed a line below the (k-1)th, around c) is left to the reader,
since it depends on troff's line spacing; so is moving it half a line
for `above` or `below`, and where it starts for `ljust` or `rjust`.

## What is in it, and what is not

- **Arrowheads** are drawn as groff draws them (decision 21): a solid
  head as a `filled` triangle and then the same triangle as a
  `polygon`; an open head (`arrowhead = 0`) as two `line` strokes, and
  on an arc a third. The line, spline or arc under a head ends where
  groff ends it. The rules are
  in `docs/dialect-notes.md`, "Arrowheads". The heads come before the
  line they are on, the start's first.
- **Fill**: a filled box, polygon, circle or ellipse is drawn as
  groff draws it, the `filled`, `fillcircle` or `fillellipse` first
  and then its outline (none if it is invisible). The fill's value is
  not in the dump.
- **A box with rounded corners** is drawn as groff draws it, with no
  primitive of its own: four `arc`s, counter-clockwise from the lower
  left corner's, then four `line 2` sides, from the left
  counter-clockwise, even a side of no length; filled, four
  `fillcircle`s at the arcs' centres (upper right, upper left, lower
  left, lower right) and two `filled` rectangles come first.
  `tools/dashjoin` passes such a run of four quarter arcs of one
  radius, and the sides after them, through as they are, since the
  gaps between them are not dashes.
- **Not drawn**: invisible objects (their strings are, and a box's,
  circle's or ellipse's fill), moves, a line or spline with a head but
  no length (groff reports it), and an empty string `""`, which still
  takes its place among its object's strings (k and n count it).
- **Not in the dump**: dashes and dots (a dashed line is one `line`,
  decision 8, where groff draws many short ones, and a dot as a line
  of no length; groffdump joins them, through `tools/dashjoin`, into
  what mppic writes), line thickness, colour, and `aligned`. They do
  not move what is drawn. A dashed or dotted box with rounded corners
  is not compared: groff dashes or dots its whole outline, arcs and
  all, and dashjoin cannot join those back into arcs; the corpus
  pictures with one are listed as differing in `tools/corpus-pending`
  (pic.ms 48), and the cases leave them to `.mp` and `.mf` files
  (`rounded-dashed`).

## Example

    .PS
    box; arrow; circle "c"
    .PE

dumps as

    picture 1
    bbox 0.0000 -0.2500 1.7500 0.2500
    polygon 4 0.7500 -0.2500 0.7500 0.2500 0.0000 0.2500 0.0000 -0.2500
    filled 3 1.2500 0.0000 1.1500 -0.0250 1.1500 0.0250
    polygon 3 1.2500 0.0000 1.1500 -0.0250 1.1500 0.0250
    line 2 0.7500 0.0000 1.1500 0.0000
    circle 1.5000 0.0000 0.2500
    text 1.5000 0.0000 0 1 "c"
    end

## groffdump

`tools/groffdump PIC GROFF WORKDIR FILE` runs groff as a black box
(decision 2), in two steps.

1. groff's `pic` turns FILE into troff. From it come each picture's
   bounding box, from the comment `.\" x0 y0 x1 y1` that pic writes in
   its own units, and its size in inches, from `.PS ht wid`, and so
   the factor between them; and its strings. pic writes each string
   at its centre, as `\h'Xi…'\v'Yi-(Mv/2u)+Kv…'`, the Kth of M+1;
   `groff -Z` gives only where the string starts, which depends on its
   font, so the strings are taken from here.
2. The pictures, each alone on a page, with a mark at its origin
   (`\X'mppic-picture …'`), are run through `groff -Z`. Each drawing
   command after the mark (groff_out(5): `Dl Dp DP D~ Da Dc DC De DE`)
   is turned back into pic's coordinates, in inches, scaled, with y
   up.

The result goes through `tools/dashjoin`, which joins the dashes and
dots groff draws into the lines, arcs, circles and ellipses they make
(decision 8): the collinear dashes of a line or of a box's or
polygon's side into one `line 2`; dots, by whether they are collinear
or on a circle or an ellipse; the arcs of a dashed circle, arc or
ellipse into it. What cannot be joined is left as it is, and so shows
as a difference. Its header comment gives the rules and their limits.

Its numbers are as precise as pic's output, three decimals of an inch,
and its corner of the bounding box as precise as the factor found from
them. It writes a picture's strings after all its drawing, so the
order of its lines is not mppic's.

## dumpcmp

`tools/dumpcmp [-t TOL] A B` says whether two dumps are the same: the
same pictures, in order, and in each the same bounding box and the
same primitives in any order. Two primitives match if they are of the
same kind, with the same number of points (and for a string the same
k, n and text), and every number is within TOL, 0.002 inch by
default, of the other's. A `line` of n points is taken as its n - 1
segments, each a `line 2`, since groff draws each segment alone (a
`Dl` each) and mppic writes the line whole; and a `polygon` of n
points as its n sides, since groff draws a dashed or dotted polygon
side by side. A segment matches one the other way round, and a
`filled` polygon one through the same points from any of them, either
way round. Positions are compared from each picture's
lower left corner: a picture is placed by its bounding box, so moving
all of it is not seen, and groffdump finds that corner only roughly.
It prints what is in one dump and not in the other.
