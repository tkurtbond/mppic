# The geometry dump

`mppic --dump` writes, instead of MetaPost, what each picture draws:
one line for each primitive, with its points in inches. It is how
mppic is tested against groff 1.25 (decision 17): `tools/groffdump`
(Phase 4.4) makes the same dump from `groff -Z` output, and
`tools/dumpcmp` compares two dumps within a tolerance. A case's
expected dump is `test/cases/<name>.dump`.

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
| `polygon n p1 … pn` | a closed polygon: a box, from its lower right corner counter-clockwise, or an arrowhead's outline |
| `filled n p1 … pn` | a filled polygon: a solid arrowhead |
| `line n p1 … pn` | an open polyline: a line or arrow, or a stroke of an open arrowhead |
| `spline n p1 … pn` | a spline from p1 to pn, guided by the points between |
| `circle c r` | a circle, its centre and radius |
| `ellipse c w h` | an ellipse, its centre, width and height |
| `arc s c e` | an arc about c, counter-clockwise from s to e |
| `text c k n "s"` | the kth string (from 0) of the n an object has, centred at c |

In a `text` line, each `"` and `\` in the string has a `\` before it.
The string is as written in the picture; its stacking (the kth of n
is placed a line below the (k-1)th, around c) is left to the reader,
since it depends on troff's line spacing.

## What is in it, and what is not

- **Arrowheads** are drawn as groff draws them (decision 21): a solid
  head as a `filled` triangle and then the same triangle as a
  `polygon`; an open head (`arrowhead = 0`) as two `line` strokes. The
  line or spline under a head ends where groff ends it. The rules are
  in `docs/dialect-notes.md`, "Arrowheads". The heads come before the
  line they are on, the start's first.
- **Not drawn**: invisible objects (their strings are), moves, and a
  line or spline with a head but no length (groff reports it).
- **Not in the dump**: dashes and dots (a dashed line is one `line`,
  decision 8, where groff draws many short ones; groffdump joins
  them), line thickness, colour and fill, and the attributes of text
  (`ljust`, `above` and the rest). They do not move what is drawn.
- **Not yet** (see `docs/dialect-notes.md`'s list): arrowheads on
  arcs (Phase 5.1); lines of several segments, and `polygon`
  (Phase 5.1); `.PS wid ht` (Phase 5.4).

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
