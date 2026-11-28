# Dialect notes

Where mppic does what groff 1.25.0's pic does although `pic(1)` and
*Making Pictures With GNU PIC* (`pic.pdf`) say otherwise or nothing,
and where mppic differs from gpic on purpose. Each entry names the
case test that pins it (`test/cases/<name>`). gpic was run as
`pic -t`, a black box (decision 2).

## Matching groff where the manuals are silent

### Finding pictures

- **`.PS` starts a picture only when a space or the end of the line
  follows it.** `.PS<tab>…` and `.PSX` are ordinary lines, passed
  through. The same rule holds for the end lines `.PE`, `.PF` and
  `.PY`: in a picture `.PE<tab>…` does not end it. Under `-C` any
  character may follow. (`not-markers`, `tex-and-dot-lines`,
  `compat`)
- **A nested `.PS`** is reported, `file:line: error: nested .PS`, and
  dropped, but the exit status stays 0, as in gpic. (`nested-ps`)
- **End of file in a picture** gives two errors and status 1:
  `file:N: error: end of file before .PE, .PF, or .PY`, where N is the
  line after the last new line (so the last line itself when the file
  does not end with one), then `file:L: error: .PS was here`.
  (`eof-in-picture`, `eof-no-newline`)
- **A last line with no new line** outside a picture is written with
  one. (`pictures`)
- **Standard input** is named `<standard input>` in messages.
  (`stdin-whole`)
- **In a picture, a line starting with `\` is pic**, as gpic reads it
  when it writes troff (decision 37): `\` is a character of its own,
  so such a line gives `syntax error before '\'` and `giving up on
  this picture`, and status 1. gpic in its TeX mode (`-t`) passes the
  line through instead, with `%` added; mppic follows troff's reading,
  so that a picture means the same in both. (`tex-and-dot-lines`)

### sprintf

gpic was run with `box sprintf(...)`, and its label read. Pinned by
`test/PicSprintfTest`.

- **A conversion other than `%%`, `%e`, `%E`, `%f`, `%g` and `%G`**
  (with flags, width and precision as digits; `*` and `l` are not
  taken) gives `error: invalid sprintf conversion specifier 'c'`, `c`
  the character after the flags, width and precision. The text is the
  format before the conversion, done, and the rest of the format from
  its `%`, as it is: `sprintf("%d x %g", 1)` is `%d x %g`.
- **Too few arguments** gives `error: too few arguments to sprintf`, and
  the same text: `sprintf("%g x %g", 1)` is `1 x %g`. **Arguments left
  over** are ignored, silently.
- **Neither error changes the exit status**, which stays 0.
- **A width or precision with `%%` is ignored**: `%5%` is `%`.
- **Infinities and NaNs** are written as glibc writes them: `inf`,
  `-inf`, `nan`, `-nan` (by the sign bit), capitals for `%E` and `%G`,
  padded with spaces even under `0`. `log(-1)` gives `nan`, and
  `(1e308*10)-(1e308*10)` gives `-nan` on x86.
- **-0** keeps its sign: `sprintf("%g", -0)` is `-0`.

### The lexer

Pinned by `test/PicLexerTest` unless a case is named.

- **A NUL ends the picture's text**: groff 1.25's pic reads no further
  in that line or the lines after it, up to `.PE`.
- **Blanks** are spaces and tabs. `\` before a new line is a blank,
  and `#` starts a comment that runs to the new line, which is still a
  token. Any other control character is a token of its own, and gives
  a syntax error.
- **A number** may have an `i` or `I` right after it (inches), which
  is dropped. Digits followed at once by `th`, `st`, `nd` or `rd` are
  an ordinal, whichever suffix it is (`1th` and `3st` are taken).
- **`north`, `south`, `east`, `west`, `top`, `bottom`, `start`, `end`
  and `center`** are keywords only before `of`, and `upper` and
  `lower` only before `left` or `right`. Anywhere else they are
  variables. To know which, gpic reads the token after them; when
  that is the new line ending their line (after blanks or a comment,
  if any), a message about them, or about anything before that new
  line, is reported at the next line. (`lex-lookahead`)
- **After `.`** comes the longest corner or size word that follows
  (`.ne`, `.wid`, ...). `.v` takes as much of `ertex` as follows, and
  `.mid` as much of `point`. So `.lower` is `.l` and the variable
  `ower`, and `.upper` a syntax error. (`lex-lookahead`)
- **A string** ends at a new line, with `newline in string`. `\"` in
  it is a quote, and every other backslash is kept.
- **A body** (after `then`, `else`, `do`, `sh`, `thru` and in
  `define`) begins at its first non-blank character, the delimiter.
  `{` is closed by the matching `}`, and any other character by
  itself. Strings inside are skipped whole, so a delimiter in one does
  not close the body, unless the delimiter is `"`, which the next `"`
  closes. No delimiter gives `missing delimiter`, and none to close it
  `missing closing delimiter`. (`body-none`, `body-then`,
  `body-define`, `body-quote`, `body-string`)

### The grammar

The grammar as groff parses it, with each ambiguity of `pic.pdf`
settled by running groff, is `docs/grammar.md`. In short:

- **`left` and `right` in an expression or position** always start
  `left of ...`: `x = left` and `box at left` are syntax errors.
  In attributes, `left of` starts an expression (`line left of A.x`),
  and any other `left` is the direction. (`syntax-errors`)
- **The arguments of `print`** are exprs, not any-exprs:
  `TEXT == TEXT` only in parentheses. (`syntax-errors`)
- **`define` or `undef` with no name after it** gives `can only define
  variable or placename`, not a syntax error. The keyword and the bad
  token are dropped, and the picture goes on. (`macros`)
- **A `define` body with no closing delimiter** gives only
  `missing closing delimiter`, and defines nothing. After `then`,
  `else`, `do` or `sh`, a syntax error follows it. (`body-define`,
  `body-then`)
- **An empty block** is a syntax error before its `}` or `]`: `{}`,
  `{;}`, `[ ]` with only new lines in it, labelled or not. A block
  holding only an assignment is not empty. (`syntax-empty-blocks`)
- **`:=` is shown as `':'`** in a syntax error. Every other token is
  shown as written. (`syntax-errors`)
- **End of file before `.PE`**: the partial picture is parsed. Its
  end-of-file messages come when the lexer first reads past the last
  line, so they come before a syntax error at the end of the picture
  if the file has no final new line, and after it if it has one.
  (`eof-syntax`, `eof-syntax-newline`)
- **`figname = NAME`** may come anywhere in a picture, inside a block
  `[ ]` too, and the last one names the picture. NAME is a name or a
  label. groff uses it only when it writes TeX (`-t`), as the name of
  the box the picture is stored in, and accepts it silently when it
  writes troff. mppic names the MetaFun graphic with it
  (`\startuseMPgraphic{NAME}`), and plain MetaPost ignores it.
  (`mf-figname`)

### Expressions and variables

- **Numbers are read digit by digit**, as groff reads them, not
  rounded to the nearest double: each digit before the point is
  `v*10 + d`; each after it adds `d*f`, `f` starting at 0.1 and divided
  by 10 at each digit; an exponent multiplies by `pow(10, e)`. So `0.3`
  is 0.30000000000000004, `.85` is 0.85000000000000009 and `.3e22` is
  3.0000000000000005e+21, and `0.1+0.2 == 0.3` is 1, although `==` is
  exact. (`test/PicLexerTest`, `expr-numbers`) Where `pow` itself
  rounds, the value is the libm's, in groff as in mppic: 10^23 is
  halfway between two doubles, and `1e23` is 1.0000000000000001e+23
  with glibc, 9.9999999999999992e+22 with FreeBSD's libm (seen with
  groff 1.24.2 there, 2026-11-28); no test pins it.
- **`print`** writes its arguments one after another, with nothing
  between them: a number as `%g` writes it (`-0` as `-0`, `inf`,
  `-inf`), a position as `x, y`. It is done before the end of the
  statement is checked, so `print (1,2)*3` prints `1, 2` and then
  reports a syntax error. (`expr-arith`, `expr-positions`)
- **`&&` and `||` evaluate both sides**: `0 && 1/0` and `1 || 1/0`
  are each a division by zero (GPIC-BUGS §2.9). (`expr-errors`)
- **A place mppic computes by other steps than groff's** may differ
  in its last bits, which `print` shows where the value should be 0:
  after `arc`, `print last arc.c` is `2.77556e-17, 0.25` in mppic and
  `1.53081e-17, 0.25` in groff. The drawing is the same within the
  oracle's tolerance; no test pins the digits.
- **The maths is libm's** (decision 25): `exp(x)` is `pow(10, x)`,
  `log` is to base 10, `%` is `fmod`. `max(1, NaN)` is NaN and
  `max(NaN, 1)` is 1, as C's `a > b ? a : b`. The log of a negative
  number is a NaN, not an error; `sqrt(-0)` is not an error; a
  subnormal result of `^` is not out of range (`10^-323` is
  9.88131e-324). (`expr-functions`, `expr-arith`)
- **The errors**, each followed by `giving up on this picture`, status
  1: `division by zero`, `modulus by zero`, `sqrt argument out of
  domain`, `log result out of range` (`log(0)`), `exp result out of
  range` (an infinity or 0 from a finite argument), `arguments to '^'
  operator out of domain` (a NaN from numbers: `(-8)^0.5`), `result of
  '^' operator out of range` (an infinity, or 0 from a base that is
  not 0). They are reported at the line where groff has read to when
  it evaluates: a binary operator after its right operand and the
  token after it, a function at its `)`. (`expr-errors`)
- **Errors that do not give up the picture**, and do not change the
  exit status: a bad sprintf conversion or too few arguments (at the
  `)`; the text is still made, as in "sprintf" above), `rand` with an
  argument (`use of 'rand' with an argument is deprecated; shift and
  scale 'rand()' with arithmetic instead`, each time; the value is
  `rand()`'s), and `reset` of a name that is not a built-in variable
  (`'x' is not a predefined variable`, each name as it is reached).
  (`expr-sprintf`, `expr-reset-unknown`)
- **`rand()` and `srand(x)`** are glibc's `random()` and `srandom()`,
  as gpic calls them on Linux: `rand()` is the low 15 bits of the next
  `random()`, over 32768; `srand(x)` seeds with `x` truncated and taken
  modulo 2^32 (`srand(-1)` is `srand(4294967295)`, an infinity or NaN
  is `srand(0)`, which glibc takes as 1). An unseeded run starts as
  `srand(1)`. On the BSDs gpic would give other numbers; mppic gives
  glibc's everywhere. (`test/PicMathTest`, `expr-functions`)
- **Scopes**: `[ ]` opens one, `{ }` does not. `x = e` sets `x` in
  the innermost scope; `x := e` changes the `x` found from the
  innermost scope out, and with none reports `variable 'x' not
  defined`. Using a variable that has no value reports `there is no
  variable 'x'`. (`expr-variables`, `expr-undefined`)
- **Built-in variables**: groff's defaults are those of `pic.pdf`,
  except `linewid` and `movewid`, which are 0.5, not 0.75. The sizes
  (`boxht`, `boxwid`, `lineht`, `linewid`, `arcrad`, `circlerad`,
  `ellipseht`, `ellipsewid`, `moveht`, `movewid`, `textht`, `textwid`,
  `arrowht`, `arrowwid`, `dashwid`) are scaled: `scale = v` sets each
  to its default times `v`, in the innermost scope; `reset size` sets
  it to its default times `scale`; `reset` alone sets every size to its
  default and `scale` to 1, leaving `linethick`, `arrowhead`,
  `maxpswid`, `maxpsht` and `fillval` as they are. (`expr-variables`)

### Placement

Found with `print Here` after objects (`Here`, the keyword, is
capitalised; `here` is a variable). The cases are `place-*`.

- **Each picture starts at (0, 0), going right**; neither carries over
  from the picture before.
- **A box, circle, ellipse or text** is placed with its entry side at
  Here, and Here becomes its exit point: Here plus its size along the
  direction (its width going left or right, its height going up or
  down). The sizes are `wid` and `ht`, or `boxwid` and `boxht`,
  `ellipsewid` and `ellipseht`; a circle's is `2 * rad`, from `rad`,
  `diam / 2` (the last of the two given counts) or `circlerad`. A
  negative size is used as it is: `box wid -1` leaves Here at
  (-1, 0). (`place-closed`)
- **Attributes an object does not take are ignored**: `ht` and `wid`
  on a circle, `rad` on an ellipse, `ht` and
  `wid` on a move (on a line, spline or arc they size its arrowheads:
  see Arrowheads), and on a box, circle, ellipse or text a direction
  (`box up` goes right, if that is the direction) or a bare expression
  (`box 3`). (`place-closed`, `place-lines`)
- **A box with rounded corners** takes its radius from `rad`, or
  `diam / 2` (the last of the two given counts), or `boxrad` (0 at
  first) where neither is given; a negative radius counts as its
  size, and one more than half the box's shorter side as that half.
  A radius of 0 is a plain box. Its corners `.ne`, `.nw`, `.se` and
  `.sw` are the points halfway round its arcs, at r(1 - 1/sqrt 2) in
  from the upright box's corners, in `with` and in places; its other
  corners are the upright box's. (`dump-rounded`)
- **A slanted box**, `xslanted x` and `yslanted y` (each 0 at first,
  the last given counts), is a parallelogram: from its corner at minus
  half its width and height from its centre, the next corner is its
  width along and y up, the next its width and x along and its height
  and y up, and the last x along and its height up. The width and
  height keep their signs, so `box ht -1 xslanted 0.2` has its foot
  moved, not its top. Its place, its corners and its `with` are the
  upright box's: the slant moves none of them. A box with rounded
  corners is not slanted: groff drops the slant silently, mppic warns
  `a box with rounded corners is not slanted` (decision 51).
  (`dump-slanted`, `rounded-slanted`)
- **Changing the direction does not move Here**: after `box ht 2; up`
  the next box starts at (0.75, 0). (`place-closed`)
- **A line, arrow, spline, move or polygon** is a path of segments,
  from Here, or from the place the last `from` gives, wherever it
  comes among the attributes. Each segment goes from the end of the
  one before, or to the place `to` gives, and then by the sum of its
  vectors. A direction adds the expression after it, or the default
  length (`linewid` or `lineht`; `movewid` or `moveht` for a move)
  that way; a bare expression adds that much along the last direction
  given, or the current one before any; `by (x, y)` adds (x, y):
  `line up 2 3` ends at (0, 5), `line 2 up` at (2, 0.5),
  `line right 1 left 1` at (0, 0). `then` ends a segment, and a `to`
  after anything else in a segment starts another: `line from (1,1)
  to (2,2) to (3,1)` has two segments, and `line to (3,3) then up 1 by
  (1,2)` ends at (4, 6). A segment given nothing, before a `then` or
  at the end, goes the default length in the last direction given, or
  the current one: `line then then` is three segments. Afterwards the
  direction is the last one given in the line, even with length 0
  (`line up 0; box` ends at (0, 0.5)), or as it was if none was given;
  `to` and `by` do not change it. Here is the path's last point.
  (`place-lines`, `place-paths`)
- **`polygon`** is such a path, closed: drawn as a polygon through its
  points, without arrowheads; `polygon` alone is two points 0.5 apart.
  (`place-paths`, `dump-paths`)
- **`at`** moves a path so that its start, or the point `with` names,
  is at the place given; of `at` and `from` the later counts, so
  `line right 1 from (5,5) at (2,2)` starts at (2, 2), and with them
  the other way round, at (5, 5). `with` without `at` does nothing. A
  box, circle, ellipse or text given `at` has its centre there, or its
  corner `with` names, and Here is then its exit point, as if it had
  been entered from Here's side: `box at (1,1)` leaves Here at
  (1.375, 1). `from`, `to`, `by` and `then` do nothing to a closed
  object. (`place-paths`)
- **What `with` names**: a corner (`.ne`, `.start`, `upper left` as
  `.nw`, `left` as `.w`), a point (x, y) from the start of a path or
  the centre of a closed object, `(.a, .b)` (x from corner a, y from
  corner b), and on a polygon `.v n` and `.mid n`, its nth point and
  the middle of the side from it to the next, counted from 1 (for a
  number out of range, mppic names the start: see "Differences from
  gpic, on purpose"). On a line `.v` and `.mid` name its start, and on
  a move everything does.
- **A line's corners** are its ends: `.n` is the end if it is higher
  than the start, else the start, and `.s`, `.e` and `.w` likewise;
  `.ne`, `.nw`, `.se` and `.sw` are the start; `.c` is halfway from
  start to end. Every corner of a move is its end. A circle's and an
  ellipse's diagonal corners are on their curves (r/√2 from the centre
  each way, for a circle); a box's and text's are its corners; an
  arc's, those of its whole circle.
- **`chop`** (on a line, arrow or spline; not a move) moves its ends
  in, along its first and last segments as given: one `chop e` both
  ends by e, a bare `chop` by `circlerad`; with two or more, the start
  by the first's length and the end by the last's, a bare one counting
  as 0. A chop longer than the line moves an end past the other. Here
  is the chopped end. (`place-paths`, `dump-paths`)
- **`same`** copies the size of the last box, circle or ellipse made
  (the size used, given or the default), in this picture or one
  before; an explicit `wid`, `ht` or `rad` overrides it. A line or
  arrow given `same` and nothing for its last segment goes as the
  last line, arrow, spline or polygon did, from start to end; a move,
  as the last move did. `same` does nothing to a spline, polygon, arc
  or text, though a spline or polygon sets what a line copies.
  (`place-paths`)
- **An arc** goes from Here, or `from`'s place, to `to`'s place; or,
  with no `to`, it turns a quarter counter-clockwise (`cw`: clockwise)
  with radius r, `rad`, `diam / 2` or `arcrad`, starting in the last
  direction given in it or else the current one: from right it ends at
  (r, r), and the direction becomes up; four arcs return to (0, 0)
  going right. An arc with `to` leaves the direction as it was. Its
  centre is on the perpendicular bisector of its chord, to the left of
  it going from start to end (to the right for `cw`), as far from the
  chord's middle as r allows; if r is less than half the chord, or
  negative, the centre is the chord's middle (so `arc rad -1` ends at
  (-1, -1) about (-0.5, -0.5)). The radius drawn is the distance from
  the start to the centre. `at` sets only the centre, leaving the ends
  where they were, as groff does. `wid`, `ht`, `then` and `same` do
  nothing to it. (`place-arcs`, `place-paths`, `dump-arcs`)
- **Places** (`place-corners`, `place-labels`, `place-ordinals`,
  `dump-places`): an object named alone is its centre, if it is a box,
  circle, ellipse, text or arc, the end of a move, and the start of
  anything else. Its corners are as for `with`, by dot (`.ne`, also
  `.t`, `.b`, `.l`, `.r`, `.top`, `.bot` ...) or before `of` (`north
  of`, `upper left of`, `bottom of`; not `bot of`, a variable), but a
  polygon's `.c` is the mean of its points. `.ht` and `.wid` are a
  closed object's, `.rad` a circle's or ellipse's (half its width) or
  an arc's, and anything else's 0, a box with rounded corners too. `nth box`, `` `expr'th box ``,
  `left A` and `right A` (before a label, an ordinal, `last` or
  `` ` ``, not `Here`) are `left of A` and `right of A`, in a position,
  an expression, `with` and after `A:`; but after an object, `line
  left A.x` is the direction `left` with the length `A.x`. A corner
  word before `of` right after a label is that label's corner (DWB's
  `A north of`), so `print A north of A` prints `A.n` and then is a
  syntax error before `of`. (`place-sides`, `syntax-errors`)
  `nth last box` and `last box` count, from 1, the objects of that
  type in the picture, outside `[ ]` blocks, the number truncated;
  `last []` and `nth []` are blocks. An `arrow` is counted only as an
  `arrow`, and a `line ->` only as a `line`, so `arrow; ... last
  line` is `there is no 1st last line` (GPIC-BUGS §2.11). `there is no 3rd box` (and
  `there is no 1st last box` for `last box`) and `there is no place
  'X'` give up on the picture.
- **Labels**: `A: object` names the object, `A: position` the
  position, and `A: {...}` the first object made by the block's
  first command. A label may be set again, even from itself
  (`Box1: Box1 + 1,1`). A position's corners, `.v` and `.mid` are the
  position itself, and its sizes 0. At the end of a picture its
  labels become positions where their objects were, and last into the
  pictures after. Labels set in `[ ]` are its own (below).
- **`[ ]` blocks** (`block-places`, `block-sizes`, `block-with`,
  `block-errors`, `dump-blocks`): what is in a block is laid out with
  Here starting at (0, 0), whatever Here is outside, in the direction
  there is; a `print` in it shows those coordinates. At `]` the
  block is a box around what is in it (the extent the bounding box
  takes: moves and invisible objects count, text only by its `wid`
  and `ht`, a nested block by its box, not arrowheads), or, for an
  empty one (`[x = 1]`), of no size at (0, 0). It is then placed as a
  box is, of that size or of the `wid` and `ht` it is given (its
  contents stay centred), and what is in it moves with it, positions
  its labels name too. Here and the direction after it are those
  before it, then moved as for a box. Its corners are its box's,
  `.start`, `.end` and `.v` its centre, `.rad` 0; a string on it is
  at its centre; `invis`, `dashed`, `fill`, `->`, `thick`, `rad`,
  `chop`, `same`, directions, `from` and `then` do nothing to it.
  Variables set in it revert at `]`. Its labels are its own: outer
  ones are seen in it, and one set in it shadows the outer one only
  there. From outside they are reached only through it, `B.A`,
  `last [].A`, `2nd [].A.ne`, `B.C.A` for one nested deeper, and in
  the next picture the block's label is a position, with none.
  `last` and `nth` outside it do not count what is in it; inside it,
  objects before it count. `B.Z`, `Q.B` of a position, `A.B` of an
  object that is not a block, and `B.A` for an `A` nested a level
  deeper, are `object does not contain a place 'Z'`, at once;
  `there is no 1st last []` if there is no block.
- **`with` a place in a block**: `[...] with .A at p` puts the place
  `A` names in the block (the object's place, or the position; a
  path may go deeper and end in a corner, `.C.A.ne`) at p. Only the
  last `with` counts, and an earlier one's path is not looked up.
  The path is looked up when the statement ends, after its new line
  or `;` is read, so its error is reported at the next line when a
  new line ends it; it is an error on an object that is not a block
  too (`box with .A at 0,0`). In the pair `with (p1, p2)`, x is
  p1's and y p2's, but a path with no corner names the block's
  centre, unless the two are the same path (GPIC-BUGS.md).
- **Text** is `wid` wide, or `textwid` (0), and `ht` high, or `textht`
  (0) times the number of strings. Strings in a box do not change its
  size. (`place-text`)
- **`{ }`** restores Here and the direction at its end; it opens no
  scope. (`place-blocks`)
- **Sizes are in pic's units**: after `scale = 2` a box moves Here by
  1.5, since `boxwid` is 1.5. (`place-closed`)

### Drawing and the bounding box

Found from `pic`'s troff output (its `\D` commands, and the comment
`.\" x0 y0 x1 y1` it writes with the bounding box in pic's units). The
cases are `dump-*`.

- **The bounding box** holds each object's extent: invisible objects
  and moves count; an arc counts by the extent of the curve drawn, not
  of its ends (`arc from (1,0) to (-1,0) rad 1` spans (-1, 0) to
  (1, 1); `arc` is 0.25 by 0.25, `arc; arc` 0.25 wide and 0.5 high);
  text counts by its `wid` and `ht`
  (0 by default, so `"t"` alone gives a box of no size); a spline by
  its ends and, at each point between, (a + 2p + b)/4, where a and b
  are the middles of the segments on either side of p; arrowheads and
  the thickness of lines do not. Negative sizes give the box they
  reach: `box wid -1 ht -2` spans (-1, -1) to (0, 1). A picture with no
  objects, and one given up, draws nothing. (`dump-closed`,
  `dump-lines`, `dump-empty`)
- **Scaling** is done at the end of the picture, with the values of
  `scale`, `maxpswid` and `maxpsht` there: every size is divided by
  `scale`, and then, if the picture is wider than `maxpswid` or higher
  than `maxpsht`, it is shrunk, arrowheads and all, to fit both. So
  `arrow 10` is drawn 8.5 inches long, and `box wid 10 ht 20` 5.5 by 11;
  `scale = 2; box; scale = 1; box` draws a box 1.5 by 1, the size made
  with `boxwid` 1.5, and then one 0.75 by 0.5. (`dump-scale`)
- **Sizes on the `.PS` line**, `.PS w h`, are read as C's `sscanf`
  with `%lf %lf` reads them: `2.5.5` is 2.5 and .5; `2c` and `1i`
  are 2 and 1, the letter ignored; `2e` (an exponent with no digits)
  gives neither; if the first is not a number (`x 0.2`) the second is
  not read; a third is ignored; `inf` and `1e400` are given but do not
  scale. A size given and not 0, even a negative or infinite one,
  takes the place of `scale`, `maxpswid` and `maxpsht`, which are
  then not used. The picture is then scaled to be w wide, if w is
  given; and if h is given, to be h high, if w was not given or the
  picture would be higher than h: so `.PS 2 2` makes a box 2 by 1.333,
  but `.PS 0 2` makes it 3 by 2, scaling it up. A size given for a
  picture with no width, or no height, is reported, `width specified
  for picture with zero width` or `height specified for picture with
  zero height`, at the `.PE` line, the width first, and is not counted
  as an error (the exit status stays 0). (`dump-ps-size`)
- **What is drawn**: a box as a polygon from its lower right corner,
  counter-clockwise; a circle, an ellipse; an arc counter-clockwise from
  its start, and a `cw` arc counter-clockwise from its end; a line or
  spline through its points, a polygon through its points and back; a
  move and an invisible object not at all, nor an invisible object's
  arrowheads. (`dump-closed`, `dump-lines`, `dump-paths`, `dump-arcs`)
- **A box with rounded corners** is drawn as its four arcs,
  counter-clockwise from the lower left one, then its four sides, from
  the left counter-clockwise, each drawn even where it has no length;
  filled, it is four discs at the arcs' centres and two rectangles,
  one the box less r at the top and bottom, the other less r at the
  left and right, all before the outline. Dashed or dotted, it is
  dashed or dotted along the whole outline. A slanted box is drawn as
  a polygon from its lower right corner, counter-clockwise; the slant
  is left out of the bounding box, which mppic counts (decision 49:
  see Differences). (`dump-rounded`, `dump-slanted`)
- **`aligned`** turns an object's strings about their place to the
  direction from its start to its end: on a line, arrow, spline,
  polygon or arc, but not a move or a box, circle, ellipse or text,
  nor an object whose start is its end. Only groff's PostScript and
  PDF drivers draw it; mppic draws it in both its forms, and the
  geometry dump leaves it out. (`aligned`)
- **Strings** are centred at the centre of a box, circle, ellipse, text
  or arc, halfway from the start of a line or spline to its end (not
  at the middle of its path: `line "a" right 1 then up 1` puts it at
  (0.5, 0.5)), at the mean of a polygon's points, and at the end of a
  move
  (`move "m"` puts it 0.5 to the right). Several are stacked a line
  apart about that point, the first highest: troff's line spacing,
  which pic does not know. Invisible objects' strings are drawn.
  (`dump-lines`)

### Attributes

- **`dashed` and `dotted`** each set the length to `dashwid` when no
  length follows, so the last one given sets it; but `dotted` beats
  `dashed`, in either order: `box dotted dashed` and `box dashed 0.2
  dotted` are dotted, 0.05 apart. `solid` does nothing: `box dashed
  solid` is dashed. groff dashes and dots boxes, lines, polygons, circles,
  ellipses and arcs, but draws a spline whole; mppic dashes a spline
  too (decision 52, below). (`dump-attributes`, `mp-open`)
- **`dashed` or `dotted` makes an invisible object visible**: `box
  invis dashed` is drawn dashed. (`dump-attributes`)
- **`fill`** without a value takes `fillval`, and a `fill` without a
  value anywhere among an object's attributes wins over every value:
  `box fill 0.3 fill`, `box fill fill 0.3` and `box fill fill -1` are
  all filled with `fillval`. Otherwise the last value is used: `box
  fill -1 fill 0.3` is 0.3. It fills boxes,
  polygons, circles and ellipses, and nothing else. The fill of an
  invisible box, circle or ellipse is drawn, without its outline; an
  invisible polygon is not drawn at all. A negative value is reported,
  `bad fill value -1`, at the line where the statement ends, and the
  object is not filled; it is not counted as an error. A value above 1
  is not reported: groff writes the grey 1 - v, below 0, for troff
  (`box fill 2` is `\D'Fg -1.000'`).
  (`dump-attributes`, `fill-errors`)
- **An empty string** `""` is not drawn, but takes its place among
  its object's strings, so the others are stacked as if it were
  there. (`dump-attributes`)
- **`ljust`, `rjust`, `above` and `below`** apply to the string
  before them, the last given: `box ljust "h"` is centred, and in
  `circle "l" ljust above "m" "n" rjust below` "m" is. Of `ljust` and
  `rjust` the last wins, and so of `above` and `below`: `"a" ljust
  rjust` is `rjust`, `"c" above below` is `below`. `ljust` puts the
  string's start at its place and `rjust` its end; `above` moves it
  up half a line and `below` down, from its place in its object's
  stack, as CSTR 116's §7 says. (`dump-text-just`)

### Arrowheads

Measured from `pic`'s troff output, which gives three decimals (so
groff's `-Z` output, in 1/72000 inch, is no more precise). The cases are
`dump-heads` and `dump-heads-diag`, and `make oracle` checks them
against groff. With u the direction of the line at the tip (from the
point before it), n u turned a quarter counter-clockwise, and `wid`
and `ht` the values of `arrowwid` and `arrowht` when the object was
made (as are `arrowhead` and `linethick`; setting them later changes
nothing):

- **`wid` and `ht` on a line, arrow, spline or arc are its heads'**
  width and length, in place of `arrowwid` and `arrowht`: `arrow ht 0.3
  wid 0.2`. The last of each given counts, and they are scaled as
  `arrowwid` and `arrowht` are. `same` does not copy them, and they do
  not change the object's own `.wid` and `.ht`, which stay 0. `pic.pdf`
  (§21) and CSTR 116 both say so. (`dump-head-size`)

- **`arrow` is `line ->`** unless it is given heads of its own:
  `arrow <-` has only the head at its start. `<-`, `->` and `<->`
  add up: `line -> <-` is `line <->`. A move's heads are not drawn.
- **A solid head** (`arrowhead` not 0; any value, 0.5 or 7, is solid)
  is a filled triangle, tip, tip - ht·u - (wid/2)·n,
  tip - ht·u + (wid/2)·n, and then the same triangle as an outline. A
  line under it is shortened by `ht`, and may pass its start
  (`arrow 0.05` is drawn from 0 to -0.05); a spline is shortened by
  only `ht`/10 (`spline 2 ->` ends at 1.99). Thickness changes
  neither.
- **An open head** (`arrowhead = 0`) is two strokes, from
  tip' - ht·u + (wid/2)·n and then from tip' - ht·u - (wid/2)·n, to
  tip', where tip' = tip - s·u, and the line or spline ends at tip'.
  s is a quarter of the line's thickness in points (`thick`, or
  `linethick`), taken as inches in the picture's own units:
  |thickness| / 288, then scaled as the rest of the picture. So s is
  1/288 at the default thickness (`linethick` -1), 10/288 for
  `thick 10`, the same for `thick -10`, 0 for `thick 0`, and, after
  `scale = 10`, 1/2880 inch. It does not depend on `arrowwid` or
  `arrowht`.
- **The start's head is drawn first**, then the end's, then the line.
  Both heads point along the line as it was given, so a head longer
  than its line moves that end past the other end, and the other head
  still points the line's way: `arrowht = 0.4; line up 0.1 left 0.05
  <->` is drawn from 0.4 beyond its end to 0.4 beyond its start.
  (`dump-heads-diag`, which has heads on diagonals in each quadrant,
  of both kinds, with `arrowwid` and `arrowht` changed)
- **A line of several segments** has its heads on its first and last
  segments, which are shortened as a line of one is.
  (`dump-paths`)
- **On an arc**, with r its radius and the tip at one of its ends, the
  arc is drawn only to B, the point on it `ht` along the arc back from
  the tip (an angle of ht/r), and the head points from B to the tip: u
  is the unit vector from B to the tip. A solid head is then the
  triangle above. An open head's tip is moved back along the arc by s
  (an angle of s/r), and u taken from B to that point; it is the two
  strokes above, and a third from that point to B. The start's head
  is drawn first, the start being where a `cw` arc ends.
  (`dump-arc-heads`)
- **A line or spline of no length with a head** is not drawn, heads or
  line: groff reports `cannot draw arrow on object with zero length`,
  once for each, at the line of the end of the picture, and does not
  count it: the exit status stays 0. Its strings are drawn. An
  invisible one, or a move, is not reported. (`dump-zero`)

### Colours

- **`color` (`colour`, `colored`, `coloured`)** sets an object's
  outline, its strings and, for a box, circle, ellipse or polygon, its
  fill; **`outline` (`outlined`)** its outline and strings; **`shaded`**
  its fill, which fills it. The last given of each wins, and a
  `shaded` colour wins over `fill`'s grey: `box fill 0.5 shaded
  "green"` is green. (`colour`)
- **Strings take the outline colour**: `box shaded "red" "t"` writes
  "t" in black. (`colour`)
- **A block's colour reaches only its own strings**, not the objects
  in it. (`colour`)
- **An unknown name is drawn black**, with no message, as groff draws
  it in troff's default colour and troff reports it only under `-w
  color`. groff knows X11's colours with the `grey` spellings only:
  `gray` is unknown. Plain MetaPost has groff's 544 colours, with
  groff's values (decision 40); MetaFun writes the name, `gray` for
  `grey` (decision 41). (`colour`)

### Text under `--troff-text`

- **Fonts.** `\fX`, `\f(XY` and `\f[NAME]` select a font. `R`, `I`,
  `B` and `BI` (and `1` to `4`) are styles of the document's family,
  as in troff, where they are styles of the current family, which
  `\f` does not change: `\f(CBx\fRy` sets "y" in Roman. `P`, or `\f[]`,
  is the font before. Other names are a family and a style: `T`, `N`,
  `P` and `BM` are serif, `H`, `HN` and `A` sans, and `C` typewriter,
  followed by `R`, `I`, `B` or `BI`; `CW` is typewriter and `ZCMI`
  serif italic. `S`, `SS`, `ZD`, `ZDR` and `EURO`, troff's symbol
  fonts, change nothing. Any other name is warned of, as troff warns,
  `cannot select font 'X'`. (`troff-text`, `troff-text-warnings`)
- **Sizes.** `\sN` (two digits if the first is 1, 2 or 3), `\s(NN`,
  `\s[N]` and `\s'N'`, with any delimiter, each with `+` or `-`
  before it, or inside it for all but `\sN` (`\s(+12`); `\s0` is the
  size before. A bad size is reported in troff's words, `numeric
  expression containing character 'a' is invalid` or `expected valid
  digit in type size escape sequence, got 'c'` (`"'"` for a quote, as
  troff writes it), and changes nothing. As troff's errors do not
  change pic's exit status, these do not count. (`troff-text`,
  `troff-text-warnings`)
- **Messages are given at the line of the string**, as troff gives
  them, since pic writes `.lf` lines. (`troff-text-warnings`)

### `for` and `if`

- **A body runs after the token that follows the command.** groff
  reads the token after the whole `if` or `for` before it runs the
  body, then reads the body, with a new line added, as if it came
  next. So the command must end with a separator: `if 1 then {print
  "a"} print "b"` is a syntax error before `print`, and nothing is
  printed; `[ if 1 then {box} ]` is a syntax error before `box`; and
  a new line before `else` is a syntax error before `else`, after the
  then-body has run. The new line shows in `if 1 then {print 1+}; 2`,
  a syntax error before newline. (`body-errors`)
- **A body is spliced into the input**, so it may close a `[ ]` or
  `{ }` the command is in, or open one that the text after it closes:
  `if 1 then { [ box }` then `]` on the next line is a block.
  (`body-splice`)
- **Errors in a body are reported at the line the picture has reached**:
  the body's own lines are not counted. That is the line after the
  body's end when a new line follows it, or the same line when `;`
  does. (`body-errors`)
- **A label on `if` or `for` names Here before the body runs**: in
  `X: for ... do { circle; move }`, `X` is where the first circle
  begins. (`body-splice`)
- **The loop's expressions** are evaluated `from`, `to`, `by`, in that
  order; then the variable is set to `from`, as `=` sets it, in the
  innermost `[ ]`. So `i = 1; for i = 5 to i+1 by -1` runs to 2. The
  variable is set even when the loop does not run. (`for-loops`)
- **Whether the loop runs at all**: with `by`, not if `by` is positive
  and `from` is past `to`, or negative and `from` is before `to`; with
  `by 0`, it runs. With `by *`, only if the factor is positive and
  `from` is not past `to`. (`for-loops`)
- **At the end of each pass** the variable is found, from the
  innermost `[ ]` out, stepped by `by` (added, or multiplied with
  `by *`), and set as `=` sets it, in the innermost `[ ]`. The loop
  goes round again while the variable has not passed `to` on the side
  `from` started on; when `from` is `to`, while it equals `to`. So a
  body may end the loop by setting the variable. (`for-loops`)
- **The end test is exact.** `for i = 0 to 1.4 by 0.1` stops at 1.3,
  since the sum of fourteen 0.1s is a little over 1.4. groff makes no
  allowance for rounding, though mppic's plan had expected one.
  (`for-loops`; GPIC-BUGS.md §3)
- **A loop that does not end** (`by 0`, `by *1`) runs for ever in
  groff, and in mppic. A step that overflows gives `inf`, with no
  error.
- **A body that closes the `[ ]` its loop began in** is reported as
  `body of 'for' terminated enclosing block` at the end of the pass,
  before the step, and the loop stops. It does not count towards the
  exit status, and the picture goes on. It is the block that counts,
  not the depth: a body that closes it and opens another (`] ; B: [`)
  is reported too. Braces do not count. After a syntax error in the
  pass, groff still writes it, after `giving up on this picture`.
  (`for-block`; GPIC-BUGS.md §3)
- **String comparison**: `==` and `!=` compare two strings, also from
  `sprintf`, and the result may be combined with `&&`, `||` and `!`.
  Empty bodies (`{}`, `X X`) do nothing. (`if-else`)

### Macros

`pic.pdf` (§14) says that a macro is used as `name(arg1, ...)`, with
up to 32 arguments put in for `$1`, `$2` ..., that arguments are text,
not tokens (`jumper( 1 )` gives `" 1 "`), that a pair in parentheses
is one argument, and that macros last from picture to picture until
`undef`. What it does not say, groff 1.25 does as follows; each is
pinned by `macro-args`, `macro-errors` or `macro-draw`.

- **Arguments need `(` right after the name.** `m (5)` uses `m` with
  none, and `(5)` is read after its text. A use without arguments
  leaves its text as it is: `$1` stays `$1`. Only the source the name
  is in is looked at, so a name that ends a macro's text takes no
  arguments from the text after the use.
- **Arguments are text, as written**: `m( a b )` gives ` a b `, with
  its blanks. They are split at a `,` outside parentheses and
  strings; parentheses nest (`m(f(1,2))` is one argument) and a string
  is skipped whole, `\"` and all (`m(")", ",(")` is two). New lines,
  `\`-new lines and `#` are kept as they are: a comment is not one
  inside arguments. Arguments are not expanded when read: `m(m(1))`
  gives the argument `m(1)`, which is expanded, if at all, where the
  text uses it.
- **`$` and digits** are replaced everywhere in the text, inside
  strings too, and all the digits are read: `$01` and `$001` are `$1`.
  `$0`, and a number up to 32 with no argument, give nothing, with no
  message. A number above 32 gives `invalid macro argument number $N`,
  with N as written (`$0100`), once for each, which does not count
  towards the exit status, and is replaced by nothing. A `$` not
  followed by a digit stays: `$a`, `$$`; `$$1` is `$` and the first
  argument.
- **Arguments may run past the end of the text they began in**, into
  the input under it: with `define n {m(1}`, `n,2)` gives `m` the
  arguments `1` and `2`. Reading them ends a `for` loop's pass, and
  the next pass is read on: `for i = 1 to 2 do { m(i}` then `)` never
  closes them, since pass 2 opens another `(`. (GPIC-BUGS.md §3)
- **More than 32 arguments**: the rest are dropped, with
  `warning: pic supports at most 32 macro arguments; ignoring excess`,
  once, at the line of the `,` or `)` that ends the 33rd.
- **The end of the picture inside arguments** is
  `end of input while scanning macro arguments`, at the `.PE` line,
  not counted towards the exit status. The arguments finished are
  kept, the one not finished is dropped, and the macro is expanded:
  `m(1, 2` gives `[1][]`, and `m(1, (2` too.
- **No new line is added after a macro's text**, unlike the body of
  `if` or `for`, so `m(1)m(2)` is two uses, and a use must be
  followed by a separator where a statement would be: `m print "b"`
  runs `m` and is then a syntax error before `print`.
- **Errors in a macro's text are reported at the line of the use**,
  as in a body: its own lines are not counted. With arguments over
  several lines, that is the line of the `)`.
- **A name is a macro wherever a token is read**: in an expression
  (`define two {2}; print two*3`), as a label (`define Foo {Bar}`
  makes `Foo.x` `Bar.x`), as a `for` loop's variable, and after a
  label (`A: m`, with `m` a box, names the box). Not right after
  `define` and `undef`, which take the name itself, nor in a string.
- **`define` may be used in a macro**, and replaces a macro of the
  same name. `undef` of a name that is not a macro does nothing.
- **Recursion has no limit**: `define m {if $1 > 0 then {...;
  m($1-1)}}` counts down. `define m {m}` runs for ever in groff, in
  constant memory, so a macro's used-up text is dropped before the
  next is read; mppic does the same (`PicInput.DropSpent`).
- **The token read ahead is expanded too**: after `if 1 then {print
  "a"}`, a use of `m` on the same line is expanded before the body
  runs, and its first token is the syntax error.

### Files and commands

- **`copy "file"`** puts the file's text in place of the command,
  after the token that follows it, with its `.PS`, `.PE`, `.PF` and
  `.PY` lines dropped. A file that cannot be opened is `can't open
  'name': No such file or directory`, not counted. (`copy-file`,
  `copy-errors`)
- **Messages about a copied file** give its name, and the line of the
  last character read, a new line counting only once the character
  after it is read; before anything of it is read, no line:
  `mppic:f: error: syntax error before 'box'`. (`copy-errors`)
- **`copy thru`** runs its body for each data line, with the line's
  fields, split at spaces (not tabs), for `$1` to `$32`; a macro's
  name for the body takes the macro. Its data is the file's lines, or
  with no file the picture's lines after the command, starting after
  the token that follows it, and running to the `.PE`, or to a line
  whose first field is the `until` word. The body is run as input
  with a new line after it, and the next line read only once it has
  been read. Lines starting with `.` are data. A `$` number above 32
  in the body is reported once, as the command runs, and is then
  empty. (`copy-thru`, `copy-thru-errors`)
- **`sh`** runs its command, as written, with no macros expanded, only
  under `-U`; otherwise it is `unsafe to run command '...'; ignoring`,
  not counted (decision 12). `-S` wins over `-U` in either order;
  `-U` after `-S` is reported, `ignoring '-U' option; '-S' already
  specified`, and not counted. (`sh`, `sh-unsafe`, `ignored-options`)
- **`command`** writes its arguments, as `print` does, as a MetaPost
  comment, `% text`, in place among the objects (decision 45); groff
  passes them to troff. A picture with nothing drawn draws nothing,
  and its commands are dropped with it. (`command`)
- **`plot expr ["format"]`** is text: sprintf of the format, `%g`
  when there is none, which is warned of, `'plot' is deprecated; use
  'sprintf' instead`, at the line after it. A bad format is reported
  at the `plot`'s line, not counted, and the text is then the format
  as written. It is placed as any text is. (`plot`)
- **`.PS <file`** reads the file for pictures in place of the line;
  `.PS <` with no name is `missing filename after '<'`, not counted;
  a file that cannot be opened is fatal, status 3. (`ps-include`,
  `ps-include-missing`)
- **A line starting with `.`** is, as in groff, a token of its own:
  where a statement can start it is dropped with a warning, `line
  starting with '.' in a picture ignored`, once for each time it is
  read, so once for each pass of a `for` body or each use of a macro
  that holds it; anywhere else it is a syntax error, `syntax error
  before '.ft B'`. It is a token even after a `\` that continues the
  line before. (`tex-and-dot-lines`, `copy-file`, `test/PicLexerTest`)

### Messages and exit statuses

- Messages are `mppic:file:line: error: msg` or `warning:`, with no
  space after the program's name, as gpic writes them; `mppic: ...`
  where there is no file.
- **A file that cannot be opened is fatal**:
  `mppic: fatal error: cannot open 'name': No such file or directory`,
  exit status 3. groff 1.25 does this, though `pic(1)` lists only the
  statuses 0, 1 and 2. gpic's message here also carries a file name
  and line, garbled in 1.25.0; mppic leaves them out. (`missing-file`)
- A bad command line exits with 2, through ArgParser, whose message
  (`Error: …` and the usage) is not gpic's. (`bad-option`)

## Differences from gpic, on purpose

The first three are decision 10 (PLAN.md). The next two, decisions 22
and 23, follow C where glibc does not, and keep a NUL out of a
message. The next two are decisions 24 and 29, and the rest avoid
what look like groff's bugs, or follow `pic.pdf` where groff's reading
is that of C's library, or follow from the colours ConTeXt knows and
from setting troff's text with TeX, or are decisions 45 to 48 and
52, except the last, which is decision 10.

- **A file with no `.PS` line is one picture**, if it has anything but
  blanks in it; gpic copies such a file through unchanged. A file of
  blank lines is copied through. (`whole-file`, `blank-file`,
  `multi-file`)
- **In a picture, a line starting with `.` is dropped with a
  warning** where a statement can start, `line starting with '.' in a
  picture ignored`; gpic passes it to troff, which mppic does not
  write, and in its TeX mode gives a syntax error and abandons the
  picture. Elsewhere both give a syntax error. (`tex-and-dot-lines`)
- **gpic's options for its output formats** are ignored: `-c` and
  `-z`, which change only its TeX output, with a warning, and
  silently `-t` (TeX output), `-n` (troff output without groff's
  extensions: open arrowheads, no fill), and `-D` and `-T dev`, which
  gpic ignores too. gpic's obsolete `-x` and `-p` are ignored with
  its warning, `command-line option '-x' is obsolete; ignoring`.
  (`ignored-options`)
- **`%#g` when rounding carries into a new digit**: glibc, and so gpic
  on Linux, writes `sprintf("%#g", 999999.5)` as `1.e+06`, dropping the
  zeros `#` keeps; C asks for `1.00000e+06`, which the BSDs' printf
  writes, and so does mppic. (`test/PicFormatTest`,
  `tools/mkformatexpected`)
- **A `%` at the end of a sprintf format** is reported as
  `invalid sprintf conversion specifier ''`; gpic writes a NUL byte
  between the quotes. (`test/PicSprintfTest`)
- **Each picture is read on its own after a bad body** (decision 24).
  After a `then`, `else`, `do` or `sh` body with no delimiter or no
  closing one, gpic reports `missing closing delimiter` at the `.PE`
  of every later picture in the file; mppic reads the next picture
  as usual. (`body-then`, `body-none`: each such body is in the last
  picture of its file)
- **No token is carried into the next picture** (decision 29). After
  `north` ... `center`, `upper` or `lower`, gpic reads a token ahead;
  if the picture is then given up on, gpic begins the next picture
  in the file with that token, and reports a syntax error before the
  one after it. (`lex-carry-over`)
- **`chop` on a polygon is ignored.** groff writes NaN for the
  picture's size (`.PS -nani -nani`), which troff cannot use.
- **`with .mid n` on a polygon** names the middle of the side from
  the nth point to the next, the last side going back to the first.
  groff does this for the sides between (`.mid 2` of a triangle); for
  the first side, and the last, it gives points that depend on where
  the polygon is put, none of them on the side.
- **`.v` and `.mid` of a position label** are the position; gpic
  crashes (a segmentation fault). (`place-vertices`)
- **`.v n` and `.mid n` out of a polygon's range** name its start;
  gpic reads memory it has not set, and prints numbers such as
  `4.00193e-322`. (`place-vertices`)
- **A negative size on the `.PS` line** is reported, `negative width
  specified for picture` or `negative height specified for picture`,
  at the `.PE`, and not counted as an error (decision 31); it takes
  the place of `scale` and `maxpswid` but does not scale the picture.
  An infinite size is not reported, and does not scale it either; gpic
  scales by a negative factor where the size it scales by is
  negative, which troff cannot draw: `.PS -1` on a box gives `.PS
  -0.667i -1.000i`. Where gpic's factor is positive (`.PS 2 -1` on a
  box is scaled by its width, 2 by 1.333) mppic's is the same. NaN
  (`.PS nan`), for which gpic writes `.PS nani nani`, is given and does
  not scale. (`dump-ps-negative`, `dump-ps-size`)
- **Hexadecimal sizes on the `.PS` line** are not read: glibc reads
  `.PS 0x10` as 16, mppic as 0 (and stops at the `x`).
- **A dash or dot length of 0 or less** draws no outline (decision
  32). gpic draws
  none for a line, box, polygon, circle or arc, but a dashed ellipse
  whole and a dotted one as a few strokes that do not follow it.
  A spline, which gpic dashes only in its TeX mode, is drawn whole by
  both.
- **A slanted box counts in the picture's size by its slanted
  corners** (decision 49); gpic counts the upright box, so a slant
  that reaches past it can be cut off. (`dump-slant-size`)
- **A box with rounded corners that is given a slant** is drawn
  rounded and not slanted, as gpic draws it, but mppic warns `a box
  with rounded corners is not slanted` at the line of the box
  (decision 51); gpic says nothing. (`rounded-slanted`)
- **An empty colour name is black**, like an unknown one; in groff
  it is the colour before the current one (`GPIC-BUGS.md` §1, 16).
  (`colour`)
- **Under MetaFun, a colour ConTeXt knows is drawn**, though groff
  may not know it: `gray`, and ConTeXt's own colours (decision 41).
- **Under `--troff-text`, each string starts in the document's font
  and size.** troff carries a change in one string on to the next,
  and past `.PE` (`GPIC-BUGS.md` §1, 17). (`troff-text`)
- **Under `--troff-text`, a fault in a string is reported once**;
  troff reports it twice, since pic measures the string first. After
  a bad size, the argument is dropped; troff sets the rest of it as
  text (`"\s[abc]a"` prints `bc]a`). (`troff-text-warnings`)
- **Under `--troff-text`, what TeX cannot follow is warned of and
  dropped**, in mppic's words, `escape '\h' is not translated;
  ignored`: motions (`\h`, `\v`, `\u`, `\d`, `\r`), drawing
  (`\D`, `\l`, `\L`), registers, strings and arguments (`\n`, `\*`,
  `\$`, `\k`, `\w`), overstrikes (`\o`, `\z`, `\b`, `\Z`),
  `\X`, `\!` (and the rest of its string), and the like.
  `\#` drops the rest of its string, as a comment. Unknown escapes
  are dropped as troff drops them, `ignoring escape character before
  'q'`. Special characters are a subset of troff's: dashes, quotes,
  the marks, fractions, mathematical signs, Greek, and the Latin
  letters and accented letters of Latin-1, with `\['E]` and `\C'xx'`;
  any other is warned of, as troff warns of an unknown one, `special
  character 'zz' not defined`. TeX's special characters are printed
  (decision 43); in plain TeX, `<`, `>` and `|`, which its text fonts
  lack, are set in maths. (`troff-text`, `troff-text-warnings`)
- **`command`'s text is a MetaPost comment** (decision 45), where
  gpic passes it to troff. (`command`)
- **A message about a `.PS <` line gives its own line** (decision
  46); gpic gives the line after it. (`ps-include`,
  `ps-include-missing`)
- **What `sh` writes comes where it runs**: mppic writes out what it
  has made before it runs the command. gpic buffers its output, so
  the command's output comes before all of it, even text before the
  picture. (`sh-unsafe`)
- **A token ends at the end of a copied file** (decision 48). gpic
  reads on from a copied file's last line, when it has no new line,
  into what follows the command: `box` at the end of the file, then
  `print` after the `copy`, is the word `boxprint` (`GPIC-BUGS.md`
  §1, 21).
- **`copy thru` in a `for` body runs on every pass** (decision 47). gpic runs the
  first pass, then, on the later ones, runs the `thru` body in place
  of the `for` body and gives up with a syntax error
  (`GPIC-BUGS.md` §1, 20). (`for-copy-thru`)
- **`copy thru` data at the end of a file with no new line** ends
  there; gpic runs away, taking memory without bound (`GPIC-BUGS.md`
  §1, 18). (`eof-copy-thru`)
- **A dashed or dotted spline is dashed or dotted** (decision 52), as
  `pic.pdf` describes and gpic's TeX mode draws it; in troff mode gpic
  draws it solid, saying nothing. The geometry dump does not show
  dashes, so the oracle cannot see this; `mp-open`'s `.mp` pins it.
- **A picture is drawn where it is, unless it has a `figname`.**
  gpic, writing TeX, stores every picture in a box, `\graph` or its
  `figname`, and never places it: the document places it. mppic's
  MetaFun puts a picture without `figname` in `\startMPcode` …
  `\stopMPcode`, which draws it where it was, and defines one with a
  `figname` as `\startuseMPgraphic{NAME}`, which the document places
  with `\useMPgraphic{NAME}`. (`mf-figname`)
