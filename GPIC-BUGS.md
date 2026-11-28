# Bugs and oddities in GNU pic

Gathered from this project's history up to Phase 5.1 (2026-11-27),
and added to since:
`docs/dialect-notes.md`, `docs/grammar.md`, PLAN.md's Decisions and
State, and the probes run along the way. Every item was found by
running groff 1.25.0's `pic` (and `groff -Z`) as a black box, never by
reading its source (decision 2). The case test that pins each item is
given in parentheses, and `docs/dialect-notes.md` describes each one
in full. From Phase 5.2 on, each new item is added here as it is
found (AGENTS.md, Conventions).

The list has three parts:

1. **Bugs**: groff's output is wrong or can't be used.
2. **Where the manuals and groff disagree**.
3. **Oddities**: groff behaves the same way every time, but not the
   way a reader of the manuals would expect.
4. **Where groff differs from troff's pic**, as Kernighan's CSTR 116
   (revised May 1991) describes it.

mppic copies the oddities. For the bugs it copies some and fixes
others, as each entry says.

## 1. Bugs

1. **`chop` on a polygon makes the picture's size NaN.** groff writes
   `.PS -nani -nani`, which troff can't use. mppic ignores `chop` on a
   polygon.
2. **`with .mid n` on a polygon's first and last sides is wrong.**
   groff names the right point for the sides in between (`.mid 2` of a
   triangle). For the first and last sides the point it gives depends
   on where the polygon is put, and it isn't on the side at all. mppic
   names the middle of the side, the last side running back to the
   first point.
3. **`arc at P` moves only the centre.** The ends stay where they were,
   so the arc drawn no longer passes through them. mppic copies this.
   (`place-paths`, `dump-arcs`)
4. **A `%` at the end of a sprintf format puts a NUL byte in the
   message.** groff writes the NUL between the quotes of `invalid
   sprintf conversion specifier ''`. mppic writes nothing there
   (decision 23). (`test/PicSprintfTest`)
5. **`%#g` loses its zeros when rounding carries into a new digit.**
   `sprintf("%#g", 999999.5)` gives `1.e+06` where C asks for
   `1.00000e+06`. The bug is glibc's, so gpic has it on Linux and not
   on the BSDs. mppic follows C (decision 22). (`test/PicFormatTest`)
6. **A bad body's error spreads to every later picture.** After a
   `then`, `else`, `do` or `sh` body with no delimiter, or no closing
   one, groff reports `missing closing delimiter` at the `.PE` of every
   later picture in the file. mppic reads each picture on its own
   (decision 24). (`body-then`, `body-none`)
7. **The message for a file that can't be opened is garbled.**
   groff 1.25.0's fatal `cannot open` message carries a file name and
   line number, and they come out garbled. mppic leaves them out.
   (`missing-file`)
8. **Some errors leave the exit status at 0.** groff reports them as
   `error:`, but:
   - a nested `.PS` is reported and dropped, and the status is still 0
     (`nested-ps`);
   - a bad sprintf conversion, and too few sprintf arguments, leave it
     at 0 (`expr-sprintf`);
   - `cannot draw arrow on object with zero length` leaves it at 0
     (`dump-zero`);
   - `reset` of a name that isn't a built-in variable reports `'x' is
     not a predefined variable` and carries on with the picture
     (`expr-reset-unknown`).

   mppic copies all four.
9. **`.v` or `.mid` of a position label crashes groff.** After
   `A: 1,2`, `A.v 1` (or `.mid`, or `.v 1 of A`) is a segmentation
   fault, status 139. mppic gives the position itself, as groff does
   for a position's corners. (`place-vertices`)
10. **`.v n` and `.mid n` out of a polygon's range read memory groff
    has not set.** For a polygon of four points, `.v 0`, `.v 5`,
    `.mid 0` and `.mid 5` print tiny denormals such as
    `0, 4.00193e-322`. mppic gives the polygon's start, as for an
    object that is not a polygon. (`place-vertices`)
11. **An ordinal past 2^31 is reported as negative.** `` `1e10'th
    box `` gives `there is no -2147483648th box`. mppic copies it.
    (`place-ordinals`)
12. **The suffix in `there is no ...` comes from the last digit,
    except for 11 to 13.** So `` `111'th box `` is `there is no 111st
    box`, and 112 is `112nd`. mppic copies it. (`place-ordinals`)
13. **A token read ahead is carried into the next picture.** After
    `north` ... `center`, `upper` and `lower` (see the lexer, below),
    groff reads the next token to see whether `of`, `left` or `right`
    follows. If the picture is then given up on (`print upper + 1`,
    `last box.upper left`), that token begins the next picture in the
    file, which fails with a syntax error before the token after it.
    mppic reads each picture on its own (decision 29).
    (`lex-carry-over`)
14. **A negative size on the `.PS` line scales by a negative factor.**
    `.PS -1` on a box gives `.PS -0.667i -1.000i`, which troff cannot
    draw; `.PS nan` gives `.PS nani nani`. mppic reports a negative
    size, not counted as an error, and does not scale by it, though it
    still replaces `scale` and `maxpswid` (decision 31).
    (`dump-ps-negative`)
15. **A dash or dot length of 0 or less is drawn unevenly.** groff
    draws nothing for a line, box, polygon, circle or arc so dashed,
    but a dashed ellipse whole, and a dotted one as a few strokes that
    do not follow it. mppic draws no outline for any of them
    (decision 32).
16. **An empty colour name is the previous colour.** pic writes
    `box shaded ""` as `.fcolor` with no name, which troff takes as
    the colour before the current one: `box shaded "red"; box shaded
    ""` fills both red, and `box color ""` takes an outline colour set
    objects before. mppic draws an empty name black, as an unknown
    one (decisions 40 and 41). (`colour`)
17. **A font or size change in a string lasts past it, and past the
    picture.** pic gives troff each string as it is, so `"\fBa"
    "b"` sets both in bold, and the text after `.PE` too. mppic, under
    `--troff-text`, starts each string in the document's font and
    size. (`troff-text`)
18. **`copy thru` data that runs to the end of a file runs away when
    the last line has no new line** and no `.PE` follows. groff's
    pic loops there, taking memory without bound (22 GB, when the
    OOM killer stopped it, 2026-11-27). mppic ends the data at the
    end of the file, and reports the end of file before `.PE` as
    usual. (`eof-copy-thru`)
19. **Messages about a `.PS <` line come one line late.** `missing
    filename after '<'` (which is not counted) and `fatal error:
    cannot open 'x'` carry the number of the line after the `.PS <`
    line. mppic gives the line itself (decision 46). (`ps-include`,
    `ps-include-missing`)
20. **`copy thru` in a `for` body breaks the loop.** The first pass
    runs as it should: the rest of the body is the data. On the later
    passes groff runs the `thru` body in place of the `for` body,
    once, with no data, and then gives up with a syntax error. mppic
    runs every pass as the first (decision 47). (`for-copy-thru`)
21. **A token runs on past the end of a copied file.** Where the
    file's last line has no new line, groff reads on into what follows
    the `copy`: `box` at the end of the file, then `print 1/0` after
    the command, is the word `boxprint`, and a syntax error before
    `1`. mppic ends the token at the end of the file (decision 48).
22. **A slanted box's slant is left out of the picture's size.** The
    bounding box holds the upright box, so a slant that reaches past
    it is cut off at the edge of the picture: `box xslanted 0.5` is
    0.75 wide, not 1.25. mppic counts the slanted corners (decision
    49). (`dump-slant-size`)
23. **A box with rounded corners drops its slant without a word.**
    `box rad 0.1 xslanted 0.2`, or a slant with `boxrad` set, draws an
    upright rounded box. mppic draws the same, and warns `a box with
    rounded corners is not slanted` (decision 51). (`rounded-slanted`)

## 2. Where the manuals and groff disagree

1. **`linewid` and `movewid` default to 0.5, not 0.75.** The other
   defaults match `pic.pdf`. (`expr-defaults`, `expr-variables`)
2. **groff uses exit status 3, which `pic(1)` doesn't list.** It exits
   with 3 on a fatal error, such as a file that can't be opened.
   `pic(1)` lists only 0, 1 and 2. (`missing-file`)
3. **`pic.pdf` leaves many points of its grammar ambiguous**, and groff
   settles each one its own way. The resolutions are in
   `docs/grammar.md`.
4. **`pic.pdf` calls `maxpsht` `maxpsheight`** in its section on
   `.PS`. groff knows only `maxpsht`: `print maxpsheight` is `there is
   no variable 'maxpsheight'`.
5. **`pic(1)` calls the `.PS` line's second size "a maximum height"**,
   but with a width of 0 it scales the picture up: `.PS 0 2` makes a
   box 3 by 2. mppic copies groff. (`dump-ps-size`)
6. **`pic.pdf` says "the invisible attribute does not affect the
   filling of objects"**, and for a box, circle or ellipse it does
   not, but `polygon invis fill` draws nothing. mppic copies groff.
   (`dump-attributes`)
7. **`pic.pdf` says a fill value above 1 fills with the colour of text
   and lines**; groff writes the grey 1 - v for troff (`box fill 2` is
   `\D'Fg -1.000'`), which troff takes as 0, black, whatever colour
   the lines are. mppic fills it black too (`mp-closed`).
8. **`pic(1)` says `print x y` writes `5 3`** in its example of `:=`;
   groff writes the two values with nothing between them, `53`.
   mppic copies groff. (`expr-variables`)
9. **`pic(1)` says `&&` evaluates its right side only if its left is
   true**, but groff evaluates both sides of `&&` and `||`: `print 0
   && 1/0` and `print 1 || 1/0` are both `division by zero`. mppic
   copies groff. (`expr-errors`)
10. **`pic(1)` says a line is as thick as the type size** (10 points
    at 10 points); groff draws the default line 0.4 points thick
    (`.4 LW` in PostScript), and so does mppic (decision 36; every
    `.mp` case, e.g. `aligned`).
11. **`pic(1)`'s flowchart diamond does not work**: it draws an
    `arrow` and then places the polygon `with .v2 at last line.end`,
    but groff counts an arrow only as an `arrow`, never as a `line`
    (`line ->` is a line), and reports `there is no 1st last line`.
    mppic does the same. (`place-ordinals`)
12. **groff accepts `-x` and `-p`, which `pic(1)` does not list**, and
    warns that each is obsolete. mppic does the same.
    (`ignored-options`)
13. **`pic.pdf` says `.vertex` and `.midpoint` may be written without
    their dots before `of`**; groff takes only `.v 2 of P`, and `vertex
    2 of P` is `there is no variable 'vertex'`. mppic copies groff.
    (`expr-undefined`)
14. **`pic.pdf` says `copy thru` takes up to 9 arguments**; groff takes
    `$10` and beyond. mppic copies groff. (`copy-thru`)
15. **`pic.pdf` says `sh` macro-expands its text**; groff does not:
    after `define m {box}`, `sh { echo m }` runs ` echo m `. mppic
    copies groff. (`sh`; also §4.11)
16. **`pic.pdf`'s grammar says a newline may not come between `then`
    and an `if` body**; groff takes a body on the next line after
    `then`, `else` or `do` (but a newline before `else` is an error).
    mppic copies groff. (`body-delimiters`, `body-errors`)
17. **`pic.pdf` says a backslash before a newline is ignored**, which
    reads as joining the lines; groff takes it as a blank, so `pri\`
    and `nt` on the next line are two names. mppic copies groff.
    (`PicLexerTest`)
18. **`pic.pdf` says an empty string is false for `&&` and `||`**, but
    a string can't be an operand there: `x = "" || 1` is a syntax
    error before `||` in groff. Only a comparison of strings can,
    `("" == "") && 1`. mppic copies groff. (`syntax-errors`,
    `expr-variables`)
19. **`pic.pdf` says `at` sets an open object's centre, and that `from`
    alone places an object as `at` does**; groff puts a line's start at
    the `at` position, and ignores `from` on a box, circle or ellipse.
    mppic copies groff. (`place-paths`)
20. **`pic.pdf`'s grammar lists `xscaled` and `yscaled`**; groff knows
    only `xslanted` and `yslanted`, and `box xscaled 1` is `there is no
    variable 'xscaled'`. mppic copies groff. (`expr-undefined`)

## 3. Oddities

### Finding pictures

- **`.PS` must be followed by a space or the end of the line.**
  `.PS<tab>` and `.PSX` are ordinary lines. Likewise `.PE<tab>` doesn't
  end a picture. Under `-C`, any character may follow. (`not-markers`,
  `compat`)
- **Where "end of file before .PE" is reported depends on the last
  line.** The error is given on the line after the last new line, so
  if the file has no final new line, it is the last line itself.
  (`eof-in-picture`, `eof-no-newline`)
- **A line starting with `\` in a picture is read two ways.** When
  gpic writes TeX (`-t`) it passes the line through, with `%` added;
  when it writes troff, `\` is a character of pic, and the line is a
  syntax error, `syntax error before '\'`, and the picture is given
  up. mppic reads it as troff does (decision 37), so that a picture
  means the same in both. CSTR 116 has no TeX mode. (`tex-and-dot-lines`)
- **The order of the end-of-file and syntax errors also depends on the
  final new line.** Without one, the end-of-file messages come before
  the syntax error; with one, after it. (`eof-syntax`,
  `eof-syntax-newline`)

### The lexer

- **A NUL byte ends the picture's text.** Nothing more is read up to
  `.PE`. (`test/PicLexerTest`)
- **Any ordinal suffix is accepted after a number**, so `1th` and `3st`
  are taken.
- **`north`, `south`, `east`, `west`, `top`, `bottom`, `start`, `end`
  and `center` are keywords only before `of`.** Elsewhere they are
  variables. In the same way, `upper` and `lower` are keywords only
  before `left` or `right`.
- **Such a word at the end of its line is reported at the next
  line.** groff has read the new line to look for `of`, `left` or
  `right`, so `print north` then a new line gives `there is no
  variable 'north'` at the line after; a comment or blanks before the
  new line make no difference. mppic copies it. (`lex-lookahead`)
- **After a dot, `lower` is `.l` and `ower`.** `last box.lower right`
  gives `there is no variable 'ower'`; `.upper` is a syntax error, as
  is every `upper left` or `lower right` after a dot: they go before
  `of`. mppic copies it. (`lex-lookahead`, `place-corners`)
- **`.v` and `.mid` take partial words.** `.v` takes as much of
  `ertex` as follows, so `.ver` is accepted, and `.mid` takes as much
  of `point` as follows.
- **A string ends at a new line**, with `newline in string`. In a
  string, `\"` is a quote, and every other backslash is kept.
- **A body delimited by `"` is closed by the next `"`.** With any
  other delimiter, strings inside the body are skipped whole.
  (`body-quote`, `body-string`)
- **`Here` is the place and `here` is an ordinary variable.**
- **A line that starts with `.` is a token of its own**, troff's,
  wherever it comes, even after a `\` that continues the line before.
  Where a statement can start, groff passes it to troff, and does so
  again on each pass of a `for` body or macro that holds it; anywhere
  else it is a syntax error, `syntax error before '.ft B'`. In the
  data of `copy thru`, it is data. mppic drops it with a warning
  where groff passes it, and copies the rest. (`tex-and-dot-lines`,
  `copy-file`, `test/PicLexerTest`)

### The grammar

- **`left` and `right` in an expression always start `left of ...`.**
  So `x = left` and `box at left` are syntax errors. (`syntax-errors`)
- **`:=` is shown as `':'` in a syntax error.** Every other token is
  shown as written. (`syntax-errors`)
- **The arguments of `print` are exprs, not any-exprs**, so
  `TEXT == TEXT` must be in parentheses. (`syntax-errors`)
- **`define` or `undef` with no name isn't a syntax error.** groff
  reports `can only define variable or placename`, drops the two
  tokens, and goes on with the picture. (`macros`)
- **Evaluation errors come before syntax errors.** groff evaluates
  while it parses, so an error such as `there is no variable 'x'` can
  give up on the picture before a syntax error later in it.
  (`docs/grammar.md`)
- **An empty block is a syntax error.** `{}`, `{;}`, `[]` and `[`
  with only a new line before `]`, labelled or not, give a syntax
  error before the `}` or `]`; `{ x = 1 }` is accepted. mppic copies
  it. (`syntax-empty-blocks`, `place-labels`)
- **`figname` is TeX's alone, but is accepted everywhere.** It names
  the box gpic stores the picture in when it writes TeX; writing
  troff, gpic accepts it silently and does nothing with it. It may
  be given inside a block `[ ]`, where it still names the whole
  picture, and the last one given wins. mppic copies this, and uses
  it for the MetaFun graphic's name. CSTR 116 has no `figname`.
  (`mf-figname`)

### Numbers and expressions

- **Numbers are read digit by digit, not rounded to the nearest
  double.** So `0.3` is 0.30000000000000004, `.3e22` is
  3.0000000000000005e+21, and `0.1+0.2 == 0.3` is 1, although `==` is
  exact. An exponent is `pow(10, e)`, so where that rounds the value
  is the libm's: `1e23` is 1.0000000000000001e+23 with glibc and
  9.9999999999999992e+22 with FreeBSD's libm. mppic copies both.
  (`expr-numbers`)
- **`print` runs before the statement is checked.** So `print (1,2)*3`
  prints `1, 2` and then reports a syntax error. (`expr-positions`)
- **`&&` and `||` evaluate both sides**: `0 && 1/0` is a division by
  zero. (`expr-errors`)
- **The maths is libm's**:
  - `exp(x)` is `pow(10, x)`, and `log` is to base 10, as in troff's
    pic (§4);
  - `max(1, NaN)` is NaN, but `max(NaN, 1)` is 1;
  - the log of a negative number is NaN, not an error;
  - `10^-323` is a subnormal, not a range error.

  (`expr-functions`, `expr-arith`)
- **-0 keeps its sign**: `print -0` and `sprintf("%g", -0)` both write
  `-0`. On x86, `(1e308*10)-(1e308*10)` comes out as `-nan`.
- **sprintf is lax**:
  - extra arguments are ignored without a word;
  - a width or precision on `%%` is ignored (`%5%` is `%`);
  - after an error, the rest of the format is copied from its `%`
    unchanged.

  (`test/PicSprintfTest`)
- **`rand()` is the low 15 bits of glibc's `random()`, over 32768.**
  `rand(x)` is deprecated, with a warning each time it is used, and
  gives the same value as `rand()`. `srand(x)` reduces `x` modulo 2^32,
  so `srand(-1)` is `srand(4294967295)`. An infinity or a NaN becomes
  `srand(0)`, which glibc treats as 1. (`test/PicMathTest`,
  `expr-functions`)
- **Errors are reported at the line groff has read to when it
  evaluates.** For a binary operator, that is after its right operand
  and the token after it. (`expr-errors`)

### `for` and `if`

Checked against CSTR 116 on 2026-11-27: it says nothing on any of
these, so none is in §4.

- **A body runs after the token that follows the command**, so `if
  1 then {print "a"} print "b"` and `[ if 1 then {box} ]` are syntax
  errors before `print` and `box`, and a new line before `else` is a
  syntax error before `else`, once the then-body has run. mppic
  copies it. (`body-errors`)
- **The end test of `for` is exact.** `for i = 0 to 1.4 by 0.1` stops
  at 1.3, as fourteen steps of 0.1 come to a little over 1.4. A reader
  might expect an allowance for rounding, as mppic's plan did; there
  is none. mppic copies it. (`for-loops`)
- **`by 0` runs, and does not end** unless the body sets the variable
  past the end; nor does `by *1`. There is no limit on the number of
  passes. mppic copies it. (`for-loops`, with the body ending the loop)
- **`body of 'for' terminated enclosing block` does not count as an
  error**: the exit status stays 0, and the picture goes on after the
  loop. After a syntax error in the body, it is still written, after
  `giving up on this picture`. mppic copies both. (`for-block`)

### Macros

Checked against CSTR 116 (§10, and its grammar's `define`) on
2026-11-27. It agrees with groff on what it says: arguments in
parentheses, missing ones empty, a pair in parentheses as one
argument, definitions lasting from picture to picture. It says
nothing on any of these, so none is in §4.

- **Arguments are read past the end of the macro's text they began
  in**, into the input under it, and through the passes of a `for`
  loop: `for i = 1 to 2 do { m(i}` then `)` ends with `end of input
  while scanning macro arguments`, since each pass opens another `(`.
  mppic copies it. (`macro-errors`)
- **No new line is added after a macro's text**, though one is added
  after the body of `if` or `for`. So `m(1)m(2)` is two uses, and
  `define m {print 1+}` then `m; 2` is a syntax error before `;`, not
  before a new line. mppic copies it. (`macro-args`, `macro-errors`)
- **A use without arguments leaves `$1` as it is**, and arguments need
  the `(` right after the name: `m (5)` is `m`, then `(5)`. mppic
  copies it. (`macro-args`)
- **`#` is not a comment inside arguments**, and a new line does not
  end them: `m(1 # c, 2` and `)` on the next line give `1 # c` and
  `2` and a new line. mppic copies it. (`macro-args`)
- **Two errors do not count towards the exit status**:
  `invalid macro argument number $N` (N above 32) and `end of input
  while scanning macro arguments`. The macro is still expanded, and
  the picture goes on. mppic copies both. (`macro-errors`)
- **`define m {m}` runs for ever**, in constant memory; there is no
  limit on recursion. mppic copies it. (`docs/dialect-notes.md`,
  "Macros", which no test pins, as it does not end)

### Files and commands

- **A message about a copied file gives the line of the last
  character read**, and a new line counts only once the character
  after it is read: so a syntax error before the new line at the end
  of line 2 is at line 2. In the picture's own file it counts at
  once, and the same error is at line 3. mppic copies it.
  (`copy-errors`)
- **A message before anything of a copied file is read has no line**:
  in `copy "f" box`, the `box` is read before the file is put in its
  place, so its syntax error is `pic:f: error: syntax error before
  'box'`. mppic copies it. (`copy-errors`)
- **A file `copy` cannot open is an error, but not counted**: the
  exit status stays 0. So is `sh` without `-U`, `unsafe to run
  command`. (`copy-errors`, `sh`)
- **`copy thru` data starts after the token that follows the
  command**, as a body runs (§3, "`for` and `if`"). So in `copy thru
  {...} ; print "x"` the first data line is ` print "x"`, and in
  `copy thru {...} box` the `box` is a syntax error.
  (`copy-thru-errors`)
- **Fields of `copy thru` data are split at spaces only**; a tab is
  part of a field. (`copy-thru`)
- **A `$` number above 32 in a `thru` body is reported once**, `invalid
  macro argument number $33`, when the command runs, at the line after
  it, not for each data line; it is then empty. (`copy-thru-errors`)
- **`plot` with no format is reported as deprecated**, a warning at
  the line after it; a bad format is reported at the `plot`'s own
  line, and the text is the format as written. (`plot`)

### Placement

- **Attributes an object doesn't take are silently ignored.** This
  covers a direction or a bare number on a box (`box up`, `box 3`),
  and `ht` and `wid` on a move. (On a line, spline or
  arc, `ht` and `wid` size its arrowheads, as both manuals say.)
  (`place-closed`, `place-lines`)
- **Negative sizes are used as given**: `box wid -1` leaves Here at
  (-1, 0). (`place-closed`)
- **Changing the direction doesn't move Here.** After `box ht 2; up`,
  the next box starts at (0.75, 0). (`place-closed`)
- **A direction given with length 0 still changes the direction**:
  `line up 0; box` ends at (0, 0.5). (`place-lines`)
- **Of `at` and `from`, whichever comes later counts.** (`place-paths`)
- **`with` without `at` does nothing.** (`place-paths`)
- **A closed object placed with `at` leaves Here at its exit point**,
  as if it had been entered from Here's side: `box at (1,1)` leaves
  Here at (1.375, 1). (`place-paths`)
- **A line's diagonal corners are all its start.** Its `.v` and `.mid`
  also name the start. Every corner of a move is its end.
- **An arc's corners are those of its whole circle.**
- **`chop` is inconsistent.** A single bare `chop` cuts by
  `circlerad`, but among several chops a bare one counts as 0. With
  several, only the first and the last count. A chop longer than the
  line moves an end past the other. (`place-paths`, `dump-paths`)
- **`same` carries over into later pictures.** On a line, `same`
  copies the last line, arrow, spline or polygon, but `same` on a
  spline or polygon does nothing. (`place-paths`)
- **An arc whose radius is under half its chord, or negative, is
  centred on the chord's middle.** So `arc rad -1` ends at (-1, -1)
  about (-0.5, -0.5). An arc given `to` leaves the direction as it
  was. (`place-arcs`)
- **`last box` is `1st last box` in messages**: `there is no 1st
  last circle`. (`place-ordinals`)
- **A polygon's `.c` in a place is the mean of its points**, but
  `with .c` puts the point halfway from its start to its end.
  (`place-corners`)
- **Every corner of a position is the position.** After `A: 1,2`,
  `A.ne`, `A.start` and `A.c` are (1, 2), and its `.ht` is 0; a
  label given a corner, `C: A.n`, is a position too. A box's, a
  line's and text's `.rad` is 0, a box with rounded corners too.
  (`place-labels`, `place-corners`, `dump-rounded`)
- **A rounded box's diagonal corners are on its arcs.** `.ne`, `.nw`,
  `.se` and `.sw` are the points halfway round each arc, r(1 - 1/sqrt 2)
  in from the upright box's corners; `.n`, `.e` and the others are
  the upright box's. (`dump-rounded`)
- **A slanted box's corners are the upright box's.** `.ne` of `box
  xslanted 0.2` is (0.375, 0.25), not the slanted corner (0.575,
  0.25), and `with` and `at` place the upright box too. mppic copies
  this (decision 50). (`dump-slanted`)
- **A box of negative size is slanted from its signed corner.** The
  slant is added from the corner at minus half the width and height
  from the centre, with their signs, so `box ht -1 xslanted 0.2` has
  its foot moved to the right, not its top, and `box wid -1 yslanted
  0.2` its left side raised. (`dump-slanted`)
- **`.v` and `.mid` of an object that is not a polygon name its
  start**: a box's is its centre. (`place-vertices`)
- **A label on `{ }` names the first object of its first command.**
  `K: {move; box}` names the move, and `L: {x=1; {line}; box}` the
  line. (`place-labels`)
- **Labels outlast their picture, as positions.** In the next
  picture, `A` is where the object was, and `A.wid` and `A.ht` are
  0. CSTR 116 says only that labels last from picture to picture.
  (`place-labels`)
- **In `with (p1, p2)` on a block, a bare label path names the
  centre.** In `[A: box at 1,2; box at 0,0] with (.A.c, .c) at 0,0`
  x comes from A's centre, but in `with (.A, .ne)` the `.A` counts as
  the block's centre; `with (.A, .A)`, the same path twice, does put
  A at (0, 0). mppic copies this. (`block-with`)
- **The path in `with` is looked up when the statement ends**, after
  the token that ends it is read: `box with (.A, .ne) at 0,0` and a
  new line report `object does not contain a place 'A'` on the next
  line. Only the last `with` is looked up. mppic copies this.
  (`block-with`, `block-sizes`)
- **`.v` and `.mid` in a `with` path are a syntax error in two
  places**: `with .A.mid 1 at 0,0` is one before `at`, but `with
  (.A.v1, .A.v1) at 0,0` is one before `.v`. mppic copies both.
  (`block-with`)

### Drawing

- **Scaling uses the values at the end of the picture.** So
  `scale = 2; box; scale = 1; box` draws a box 1.5 by 1 and then one
  0.75 by 0.5. (`dump-scale`)
- **A filled rounded box sets the line thickness to 1 point** after
  the first of the four discs it fills, before the rest; it sets the
  thickness back before the outline, so nothing drawn changes. A
  rounded box is drawn as four arcs then four sides, each side drawn
  even where it has no length. (`dump-rounded`)
- **Text is 0 by 0 by default.** So `"t"` alone gives a bounding box
  of no size. (`dump-closed`)
- **Strings on a line or spline are centred halfway from its start to
  its end, not at the middle of its path.** So
  `line "a" right 1 then up 1` puts the string at (0.5, 0.5).
  - On a move, they go at its end.
  - On a polygon, they go at the mean of its points.
  - The strings of invisible objects are drawn.

  (`dump-lines`)
- **A dashed or dotted spline is drawn solid in troff mode**, with no
  warning, though `pic.pdf` §6.2 describes dashed splines and the TeX
  mode (`-t`) dashes them. mppic dashes and dots them (decision 52).
  (`mp-open`)

### Attributes

- **`solid` does nothing.** `box dashed solid` is dashed.
  (`dump-attributes`)
- **`dotted` beats `dashed`, in either order**, though the last of
  them sets the length: `box dashed 0.2 dotted` is dotted, `dashwid`
  apart. (`dump-attributes`)
- **`dashed` or `dotted` makes an invisible object visible.** `box
  invis dashed` is drawn. (`dump-attributes`)
- **A `fill` without a value, anywhere among an object's attributes,
  wins over every value.** `box fill 0.3 fill` and `box fill fill 0.3`
  both take `fillval`, and `box fill fill -1` is not reported.
  (`fill-errors`)
- **A negative fill value is an error that doesn't count.** It is
  reported at the line where the statement ends, which may be the
  next, and the object is not filled; the exit status stays 0.
  (`fill-errors`)
- **An empty string is not drawn, but keeps its place.** `box "" "box"`
  draws "box" where the second of two strings goes. (`dump-attributes`)
- **`ljust` before any string does nothing.** `box ljust "h"` is
  centred: the attribute is for the string before it, and there is
  none. Of `ljust` and `rjust` the last wins, and of `above` and
  `below`. CSTR 116 (§7) says how each places a string and that they
  can be "compounded", as groff does. mppic copies it.
  (`dump-text-just`)

### Sizes on the `.PS` line

- **They are read as C's `sscanf("%lf %lf")` reads them.** `2.5.5` is
  2.5 and .5; `2c` is 2; `2e` gives neither; `x 0.2` gives neither; a
  third size is ignored; glibc reads `0x10` as 16, which mppic does
  not (`docs/dialect-notes.md`). (`dump-ps-size`)
- **A size given replaces `scale`, `maxpswid` and `maxpsht`**, even
  one that does not scale the picture (`inf`, or a negative one): `.PS
  2` with `scale = 2; maxpswid = 1` makes the picture 2 wide.
  (`dump-ps-size`)
- **A size given for a picture of no width or height is an error that
  doesn't count**, reported at the `.PE` line, the width first.
  (`dump-ps-size`)

### Arrowheads

- **Any non-zero `arrowhead`, 0.5 or 7, gives a solid head.**
- **A solid head shortens a line by `arrowht`, but a spline by only
  `arrowht`/10.** So `arrow 0.05` is drawn backwards, from 0 to -0.05.
  (`dump-heads`)
- **An open head's shortening depends on the line's thickness, not the
  head's size.** It is |thickness in points| / 288 in the picture's
  own units, so it also changes with `scale`. (`dump-heads`)
- **Each head points along the line as given, even when it is longer
  than the line.** Then it carries that end past the other.
  (`dump-heads-diag`)
- **An arrowhead on a line of no length is an error that doesn't
  count.** groff reports it once for each such object, at the line
  where the picture ends; the exit status stays 0. A move's heads are
  never drawn. (`dump-zero`)

### Colours

- **`gray` is not a colour; `grey` is.** groff knows X11's colours
  with the `grey` spellings only (`grey`, `dimgrey`, `slategrey`,
  `lightslategrey`, `grey0` to `grey100`); `gray` is drawn in the
  default colour, with a warning from troff only under `-w color`.
  mppic's plain MetaPost draws it black, as groff does; its MetaFun
  writes `withcolor "gray"`, which ConTeXt knows (decision 41).
  (`colour`)
- **An unknown colour name is drawn in the default colour**, black,
  and troff reports it only under `-w color`. mppic says nothing
  either. (`colour`)
- **Strings take the outline colour, not the fill colour.** `box
  outline "blue" "t"` writes "t" in blue; `box shaded "red" "t"` in
  black. `color` sets both. (`colour`)
- **A block's colour reaches only its own strings.** In `[ box "in" ]
  "block" color "red"`, "block" is red and the box in the block, and
  its string, are black. (`colour`)

### Text

- **troff reports each fault in a string twice.** pic measures each
  string with `\w` before it draws it, so troff reads it twice, and
  writes `numeric expression containing character 'a' is invalid`
  for `\s[abc]` once each time. mppic, under `--troff-text`, writes
  each once. (`troff-text-warnings`)
- **After a bad size, troff sets the rest of the argument as text.**
  `"\s[abc]a"` prints `bc]a`; mppic drops the argument, `[abc]`.
  (`troff-text-warnings`)
- **`\fC` is deprecated, and not a font.** troff reports `cannot open
  font description file 'C'`, `cannot select font 'C'` and `font name
  'C' is deprecated`; mppic warns `cannot select font 'C'`.
- **`\fR`, `\fI`, `\fB` and `\fBI` are styles of the family, which
  `\f` does not change.** `\f(CBx\fRy` sets "y" in Times Roman, not
  Courier; mppic sets it in the document's font. (`troff-text`)

## 4. Where groff differs from troff's pic

Checked on 2026-11-27 against *PIC — A Graphics Language for
Typesetting, User Manual*, CSTR 116, revised May 1991
(`~/Reference/Document-Tools/troff/116.pdf`), by running groff 1.25.0
on each of its claims. mppic follows groff in each case (decision 5).
`pic.pdf` itself notes items 2 and 3.

1. **Defaults.** CSTR 116 lists the defaults twice, in §3 and in its
   Appendix A, and the two lists disagree on two of them:

   | Variable | CSTR §3 | CSTR App. A | groff |
   |---|---|---|---|
   | `linewid`, `movewid` | 0.75 | 0.5 | 0.5 |
   | `dashwid` | 0.05 | 0.1 | 0.05 |
   | `arrowhead` | 2 | 2 | 1 |
   | `maxpsht` | 8.5 | 8.5 | 11 |
   | `maxpswid` | 11 | 11 | 8.5 |
   | `fillval` | 0.3 | 0.3 | 0.5 |

   The rest agree. `pic.pdf`'s 0.75 for `linewid` and `movewid` (§2,
   item 1) is CSTR 116's §3 value. (`expr-defaults`)
2. **`arrowhead`.** In troff's pic, 2 (the default) is an open head
   and 7 a solid one, filled by overstriking. In groff any value but
   0 is solid, so the default head is solid, and CSTR 116's
   `arrowhead = 7; arrow; move; arrowhead = 2; arrow` draws two solid
   heads. (`dump-heads`)
3. **Fill values run the other way.** In troff's pic, as in
   PostScript, smaller is darker; in groff 0 is white and 1 black
   (`box fill 0.1` is drawn with grey 0.9). groff also fills polygons;
   CSTR 116 fills only boxes, circles and ellipses. (The `attributes`
   image test, `test/images`: `box fill 0.3` is light and `box fill 1`
   black.)
7. **Dashes and dots on any outline.** CSTR 116 says "dotted or
   dashed attributes apply only to lines and boxes"; groff dashes and
   dots circles, ellipses, arcs and polygons too, though not splines.
   `pic.pdf` notes it. (`dump-attributes`)
8. **The `.PS` line keeps the picture's shape.** CSTR 116 says its
   numbers "force a picture to a particular width and height"; groff
   scales by one factor, so `.PS 2 2` makes a box 2 by 1.333. `pic(1)`
   notes it. (`dump-ps-size`)
4. **`bot` is a corner only after a dot.** CSTR 116 lists `top bot
   left right start end` as the corners that go before `of`. groff
   takes `last box.bot`, but `bot of last box` is `there is no
   variable 'bot'`; it wants `bottom of`. (`place-corners`)
5. **Syntax errors are reported differently.** troff's pic writes
   `pic: syntax error near line 5, file -` and the context, with
   `>>>` and `<<<` round the token; groff writes `pic:FILE:5: error:
   syntax error before 'arrow'`. (`syntax-errors`)
6. **Blocks nest deeper.** CSTR 116 says only one level can be looked
   into (`B.A`, `B.A.sw`); groff takes `B.A.C` too, and mppic follows
   it (`block-places`, `block-sizes`). CSTR 116's own two block
   examples are drawn alike by both.
9. **Colours.** CSTR 116 has none: `color`, `outline` and `shaded`
   are groff's, and so is the leak of an empty name (§1, 16).
   (`colour`)
10. **Font and size changes in strings** are troff's in both. CSTR
    116's examples change them back themselves (`"\s-4tiny\s+4"`,
    `"\s+2\f(HBSmile!\fP\s-2"`), and it says nothing of pic restoring
    them, which groff does not do (§1, 17). (`troff-text`)
11. **`sh` does not expand macros.** CSTR 116 says "Macros within
    anything are expanded first"; groff runs `sh { echo m }` as
    written, even where `m` is a macro. groff also runs `sh` only
    under `-U`, and has `copy thru ... until`, which CSTR 116 lacks.
    (`sh`, `copy-thru`)

What CSTR 116 documents, groff does, so these are troff pic's
behaviour, not groff's oddities: `exp` and `log` are both to base 10
("Beware: both base 10"); attributes an object does not take are
silently ignored; `ht` and `wid` on a line, spline or arc size its
arrowheads; place names start with a capital and variables with a
small letter; both last from one picture to the next; variables set
inside `[ ]` revert when it ends; `int` truncates; `for ... by *x`
multiplies; `.PS <file` and `.PF` work; `copy "file"` drops the
file's `.PS` and `.PE` lines; `copy thru` with no file reads to the
`.PE`; a line starting with `.` is passed to troff.

