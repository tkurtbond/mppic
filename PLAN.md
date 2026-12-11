# Plan

mppic is a GNU pic for MetaPost: an Oberon-2 program, built with
`poc`, that reads pictures in groff 1.25's pic language and writes
MetaPost, in plain MetaPost or MetaFun form, for ConTeXt. Version 1 is
a preprocessor run from make.

The research behind this plan, and the reasons for its choices, are in
[docs/research/metapost-gpic.md](docs/research/metapost-gpic.md).
Section numbers below (§n) refer to it. The user's decisions on its
open questions are recorded under "Decisions" below.

Each phase ends with its tests passing under `-O2` and `-OC` and a
commit. A phase is marked `[done]` in its heading when it is, and the
State section at the end records what was verified.

## Goal and scope

- Input: the pic language as GNU pic in groff 1.25 has it, in full
  (§3.1, decision 5): every object, placement, position, attribute,
  expression and language construct `pic(1)` and `pic.pdf` describe,
  including `polygon`, `xslanted`/`yslanted` and `aligned`.
- `.PS`/`.PE` blocks in any file, or a whole file as one picture; the
  lines outside pictures passed through (decisions 10, 33).
- Output: plain MetaPost and MetaFun for ConTeXt, MetaFun by default
  (§3.4, decision 7), and a geometry dump for the tests (decision 17).
- gpic's command line where it means something for MetaPost, with
  `-S`/`-U` exactly as gpic (decision 12), and gpic's exit statuses.
- Pictures that groff draws, drawn by mppic in the same places, to a
  tolerance (decision 8).

Not in scope: troff output and gpic's `-n`/`-t` drivers; dpic's
extensions (decision 5); sizing boxes to their text (decision 13, but
see "Later"); the in-document ConTeXt module (decision 11, "Later");
VAX/VMS (decision 14).

## Decisions

Made by the user on 2026-11-26, on the questions of §7.

1. **Name and place:** `mppic`, in `~/Repos/Oberon/mppic`. The
   research is `docs/research/metapost-gpic.md`.
2. **Written from the documentation.** mppic is written from `pic(1)`
   and `pic.pdf` only. groff's source is not read, and the groff
   program is only a black-box oracle. mppic is BSD-3 (§5.2).
3. **Strings are Ropes** (§5.3).
4. **Formatting is type-safe**: Oberon procedures whose parameters say
   what they write. C format strings appear only in pic's own
   `sprintf`, which is parsed and sent to those procedures (§5.3).
5. **Dialect:** GNU pic as of groff 1.25 in full, including `polygon`,
   `xslanted`/`yslanted` and `aligned`, with no dpic extensions. Where
   `pic.pdf` says nothing, follow groff. Where they disagree, follow
   groff and record the case, with the test that pins it, in
   `docs/dialect-notes.md`.
6. **Text in labels** goes to TeX untouched. A `--troff-text` option
   translates troff's font, size and special-character escapes
   (`\fB`, `\s-2`, `\(em`) for imported figures.
7. **Output form:** plain MetaPost (`beginfig`, `btex…etex`) and
   MetaFun/ConTeXt (`textext`, named ConTeXt colours, `\startMPcode`
   wrappers), behind one output interface. MetaFun is the default.
8. **MetaPost draws the details:** arrowheads, dashes, dots and
   rounded corners use MetaPost's primitives. Tests compare positions
   and paths within a tolerance, not decorations.
9. **Colours and fill:** `fill` follows GNU's rule (0 is white, 1 is
   black). Colour names pass through to ConTeXt in MetaFun mode; a
   small table of groff's colours serves plain MetaPost (the table is
   all of groff's colours: decision 40).
10. **Input:** `.PS`/`.PE` blocks are read from any file, and a file
    with no `.PS` is one picture. Lines beginning with `\` pass through
    as TeX (replaced by decision 37: in a picture they are pic); lines
    beginning with `.` are dropped with a warning.
    `figname` names the MetaFun graphic (`\useMPgraphic{name}`).
11. **ConTeXt integration:** version 1 is an external preprocessor run
    from make. The in-document `t-mppic.mkxl` module comes later.
12. **Safety:** gpic's `-S`/`-U` copied exactly: `sh` is ignored
    unless `-U` is given, and `copy` is not restricted. The later
    ConTeXt module will always use `-S` and limit `copy` to relative
    paths under the document's directory.
13. **No sizing boxes to their text in version 1.** Text objects keep
    a width and height that can be filled in from outside, so that a
    two-pass mode measuring labels in ConTeXt can be added later.
14. **No VAX/VMS.** mppic builds where poc's LLVM back end does:
    Linux, FreeBSD, NetBSD and OpenBSD.
15. **Installed libraries:** Ropes and ArgParser are used as installed
    poc libraries (`~/.local/lib/poc`, through `-library-path`), not
    vendored. They are rebuilt after a poc upgrade, and the build
    checks for them and names the one missing or out of date.
16. **Parser:** hand-written recursive descent from `pic.pdf` §21.2,
    with the grammar as resolved (precedence, each ambiguity) written
    out in `docs/grammar.md`.
17. **Test oracle:** geometry dumps parsed from groff 1.25.0's
    `groff -Z`, compared within a tolerance, plus a few image tests of
    the MetaPost side.
18. **`mpost` checks plain MetaPost** (2026-11-26): TeX Live's
    `texlive-metapost` is installed so that every case's plain
    MetaPost output is run by `mpost`, not only through ConTeXt.
19. **The first commit is on `main`** (2026-11-26): the research,
    AGENTS.md and this plan; `devel` is made from it, and work goes on
    there.
20. **mppic's own options** (2026-11-26): `--metafun` (the default)
    and `--mpost` choose the output form; `--dump` writes the geometry
    dump; `--troff-text` (decision 6); `-o file` writes to a file
    instead of standard output. The long options take two dashes, as
    ArgParser reads them (the user, 2026-11-26; first proposed with
    one).
21. **Arrowheads are in the geometry dump as groff draws them**
    (2026-11-26). groff draws a solid head as a filled triangle and
    its outline and shortens the line under it by `arrowht`; with
    `arrowhead=0` it draws two open strokes and shortens the line a
    little. mppic's dump driver, and only it, writes the same: the
    head's triangle or strokes from `arrowwid` and `arrowht`, and the
    shortened line. The MetaPost drivers still draw heads with
    `drawarrow`, sized from the same variables (decision 8). The
    shortening, and a head's direction on arcs and splines, are
    measured from groff and recorded in `docs/dialect-notes.md`.
22. **`%#g` follows C, not glibc** (2026-11-27). When rounding carries
    into a new digit, glibc, and so gpic on Linux, drops the zeros `#`
    keeps (`sprintf("%#g", 999999.5)` is `1.e+06`); mppic writes what
    C asks and the BSDs write, `1.00000e+06`.
23. **No NUL in sprintf's message for a `%` at the end of a format**
    (2026-11-27). gpic writes a NUL byte between the quotes of
    `invalid sprintf conversion specifier ''`; mppic writes nothing
    there.
24. **Each picture is read on its own after a bad body** (2026-11-27).
    After a `then`, `else`, `do` or `sh` body with no delimiter or no
    closing one, gpic reports `missing closing delimiter` in every
    later picture of the file; mppic does not carry the error into
    the next picture.
25. **pic's maths from libm** (2026-11-27). `PicMath` declares the C
    library's `log10`, `pow`, `fmod`, `sqrt`, `sin`, `cos`, `atan2`,
    `floor` and `trunc` as external `["C"]` procedures, as the
    runtime's `MathL` does, so that mppic's results are libm's, as
    groff's are. `MathL` is not used for them: it clamps infinities,
    refuses `pow` of a negative base, and has no `log10` (its
    `ln(x)/ln(10)` differs from `log10` in the last bit for most
    numbers). There is still no C source.
26. **`polygon` in Phase 5.1** (2026-11-27). groff 1.25's `polygon`
    (used by its test `polygon-command-works.sh`) is scheduled with
    the lines of several segments, in Phase 5.1. Until then it is
    parsed and placed as a line that loses Here.
27. **groffdump's strings from pic's troff** (2026-11-27). `groff -Z`
    gives only where a string starts, which depends on its font, so
    tools/groffdump takes the strings' centres, and the bounding box,
    from what groff's `pic` writes for troff, and the drawing from
    `groff -Z`.
28. **The corpus is counted, not required, by `make oracle` until
    Phase 5.4** (2026-11-27). The cases must match groff; the corpus
    needs placement, `polygon` and macros first.
29. **No token is carried into the next picture** (2026-11-27). After
    `north` … `center`, `upper` or `lower`, groff reads a token ahead
    to see whether `of`, `left` or `right` follows; if the picture is
    then given up on, groff begins the next picture in the file with
    that token, which gives a syntax error there. mppic reads each
    picture on its own, as in decision 24 (GPIC-BUGS.md §1).
30. **The corpus is compared picture by picture, with a list of those
    still pending** (2026-11-27; it replaces decision 28 from Phase
    5.4 on). `tools/oracle` splits each corpus input into its
    pictures and compares each on its own. Every picture must match
    groff's, except those listed in the committed `tools/corpus-pending`
    (the input's name, the picture's number and the phase that should
    make it match; no GPL text). An unlisted picture that differs
    fails, and so does a listed one that matches, so the list is
    shortened as each phase is done.
31. **A negative size on the `.PS` line is reported and not used**
    (2026-11-27). groff scales the picture by a negative factor, which
    troff cannot draw. mppic reports `negative width specified for
    picture` (or `height`), at the `.PE`, not counted as an error, as
    groff's own messages about the `.PS` sizes are, and does not scale
    by it; the size still takes the place of `scale`, `maxpswid` and
    `maxpsht`. A case that differs from groff on purpose has a
    `<name>.differs` beside it, saying why, and `make oracle` requires
    it to differ (`dump-ps-negative`).
32. **A dash or dot length of 0 or less draws no outline** (2026-11-27).
    groff draws none for a line, box, polygon, circle or arc, but
    draws a dashed ellipse whole and a dotted one as a few strokes that
    do not follow it; mppic draws no outline for any of them.
33. **Plain MetaPost copies the other lines and ends with `end`**
    (2026-11-27). Under `--mpost` the lines outside pictures are
    copied through, as gpic copies them, so a file can carry its own
    MetaPost (`prologues`, `verbatimtex`) before its first picture;
    each picture is `beginfig(n)` … `endfig`, numbered from 1 over all
    the files, and `end` is written after the last.
34. **Stacked strings are `mppicbaselineskip` apart** (2026-11-27).
    pic does not know troff's line spacing, which groff uses to stack
    an object's strings and to move them `above` and `below`. The
    MetaPost output uses a variable, `mppicbaselineskip`, set to 12bp
    (troff's spacing at 10pt) before the first picture unless it is
    already known; each string is a label of its own, moved by it and
    justified on its own.
35. **MetaPost measures the figure** (2026-11-27). The figure's
    bounding box is MetaPost's own, around all it draws, labels and
    pens included, and not pic's, so its size can differ a little from
    groff's.
36. **The default line width is `mppiclinewidth`** (2026-11-27). An
    object whose thickness is the default (`linethick` below 0) is
    drawn with `pencircle scaled mppiclinewidth`, a variable set to
    0.4pt (as groff draws at 10pt) before the first picture unless it
    is already known; a thickness that is given is used, in points.
37. **A line starting with `\` in a picture is pic** (2026-11-27;
    it replaces that part of decision 10). groff's pic passes such a
    line through only when it writes TeX (`-t`); writing troff, it
    reads it as pic, which gives `syntax error before '\'` and gives
    up on the picture. mppic is for pictures shared by troff and TeX
    documents, so it reads the line as groff's pic does for troff.
38. **Under MetaFun, stacked strings are `mppicskip` apart**
    (2026-11-27; for MetaFun in place of decision 34). `mppicskip` is
    `mppicbaselineskip` if the document has set it, and otherwise
    ConTeXt's `LineHeight`, the line height where the graphic is
    drawn, so that the spacing follows the body font. It is a
    `vardef`, defined in each graphic, since MetaFun's variables
    persist from one graphic to the next, and a value set once would
    keep the first graphic's line height.
39. **Image tests compare within a tolerance** (2026-11-27). `make
    images` draws each `test/images/<name>.pic` with ConTeXt
    (rasterised by `pdftoppm`) and with `mpost` (which writes PNG
    itself), at 100 dpi, grey, and compares them with the PNGs
    committed beside it with `magick compare -metric RMSE`: same size,
    and a normalised RMSE of at most 0.02, so that a small change in
    a font or rasteriser does not fail them. It is skipped where a
    tool is missing.
40. **Plain MetaPost knows every colour groff knows** (2026-11-27; in
    place of decision 9's "small table"). The table is the 544 names
    groff 1.25 knows writing PostScript or PDF (X11's colours, with
    their `grey` spellings), with the values groff's `-Z` output gives
    for them. A name not in it draws black, as an undefined colour
    does in groff.
41. **Under MetaFun, a colour is its name** (2026-11-27), as decision
    7 says, `withcolor "name"`, but with groff's `grey` spellings
    written `gray` (`grey`, `dimgrey`, `slategrey`, `lightslategrey`),
    since ConTeXt has none. ConTeXt knows X11's names only after
    `\usecolors[x11]`, which the manual tells the document to give;
    an unknown name draws black, as in groff. groff's numbered greys,
    `grey0` to `grey100`, which ConTeXt has in neither spelling, are
    written as their grey, `withcolor 0.498white` for `grey50`
    (the user, 2026-11-27).
42. **`--troff-text` sizes are relative to the body font**
    (2026-11-27). troff's size n (points, 10 the default) is n/10 of
    the text's size: under MetaFun `\switchtobodyfont` at n/10 of the
    body font where the string starts; in plain MetaPost the Computer
    Modern font of the current style at n pt, since plain TeX's body
    is 10pt.
43. **`--troff-text` escapes TeX's special characters** (2026-11-27):
    `#`, `$`, `%`, `&`, `_`, `{`, `}`, `~`, `^` and `\` are ordinary
    in troff text, and are written so that TeX prints them. Without
    `--troff-text` text still goes to TeX untouched (decision 6).
44. **The oracle runs each corpus picture after the pictures before
    it** (2026-11-27; it refines decision 30). Each corpus picture's
    file holds the pictures before it in the same input, then the
    picture, so that it runs with the macros they define; only its
    own part of each dump is compared (the pictures after those the
    file before it gave). Seven pictures of `pic.ms` use macros from
    earlier ones and could not be compared alone.
45. **`command` writes a MetaPost comment** (2026-11-27). gpic passes
    `command`'s text to troff; mppic, which writes no troff, writes
    it as a comment, `% text`, in place among the objects, so that it
    can be seen in the output. A picture with nothing drawn is
    dropped, and its commands with it (the user, 2026-11-27).
46. **A message about a `.PS <` line gives its true line**
    (2026-11-27). groff gives the line after it, for `missing
    filename after '<'` and for a file it cannot open; mppic gives the
    line of the `.PS <` itself, and records groff's as a bug (the
    user, 2026-11-27).
47. **`copy thru` in a `for` body runs on every pass** (2026-11-27).
    groff runs the first pass, then runs the `thru` body in place of
    the `for` body and gives up with a syntax error (GPIC-BUGS.md §1,
    20); mppic runs every pass alike (the user, 2026-11-27).
48. **A token ends at the end of a copied file** (2026-11-27). Where
    the file's last line has no new line, groff reads on into what
    follows the `copy`, so `box` at its end and `print` after the
    command make the word `boxprint`; mppic ends the token at the end
    of the file (the user, 2026-11-27).
49. **A slanted box's slant counts in the picture's size**
    (2026-11-28). groff's bounding box is the upright box's, so a
    slant that sticks out past the other objects is drawn outside the
    picture; mppic counts the parallelogram's drawn corners (the
    user, 2026-11-28; GPIC-BUGS.md §1).
50. **A slanted box's corners are the upright box's** (2026-11-28).
    As groff's, `.ne`, `.n`, `.c` and the rest, and what `with` and
    `at` place, ignore the slant, so that a picture shared with troff
    is laid out alike (the user, 2026-11-28; GPIC-BUGS.md §3).
51. **A rounded box drops its slant, with a warning** (2026-11-28).
    groff draws `box rad r xslanted x` as a plain rounded box and says
    nothing; mppic draws the same and warns that the slant is ignored
    (the user, 2026-11-28; GPIC-BUGS.md §1).
52. **A dashed or dotted spline is drawn dashed or dotted**
    (2026-11-28). groff 1.25 draws it solid in troff mode, saying
    nothing, and dashes it only in TeX mode (`-t`); mppic dashes it,
    as `pic.pdf` §6.2 describes (the user, 2026-11-28; GPIC-BUGS.md
    §3, dialect-notes "Differences from gpic, on purpose").

## Design

- **Pure Oberon.** No C; the runtime's `Files` and `Platform` and the
  two libraries are all mppic uses, so it builds wherever poc does.
- **Pipeline:** input lines → `.PS`/`.PE` scanning → lexer (with the
  macro and input-source stack) → parser → objects placed as they are
  parsed, as pic's semantics require (a position may name any earlier
  object) → at `.PE`, the picture's bounding box and scaling → an
  output driver walks the objects.
- **Characters, not tokens, are re-read** (§5.1): macro bodies and the
  bodies of `for` and `if` are saved as Ropes and pushed back onto the
  input stack, so each use is lexed afresh, as GNU pic's are. A Rope
  shares its structure, so a body is stored once however often it
  runs.
- **Objects are an extensible record type** with type-bound
  procedures (corners, bounding box, drawing), one extension per kind;
  a `[ ]` block holds its own list and label scope. Text objects keep
  a width and height, zero until measured (decision 13).
- **Output is an abstract driver** (`PicOutput`): a base type whose
  type-bound procedures draw lines, splines, arcs, circles, ellipses,
  polygons and text, with fill, colour, dash and arrowhead
  attributes. Three drivers extend it: the geometry dump, plain
  MetaPost and MetaFun. All coordinates are in inches inside mppic,
  as pic's are, and in bp in the output.
- **Numbers are written by `PicFormat`** (decision 4): `Fixed`,
  `Scientific`, `General` and `Pad`, writing into a Rope over the
  runtime's correctly rounded digits. pic's `sprintf` parses its
  format string and calls them.
- **Modules** (names prefixed `Pic`):
  - `PicIO`: reading files, buffered output, messages and exit.
  - `PicTables`: a hash map from a Rope to a value, over `Ropes.Hash`,
    for variables, labels and macros.
  - `PicFormat`: number formatting and the `sprintf` parser.
  - `PicInput`: the input-source stack (files, macro bodies, saved
    bodies, `copy`) with file names and line numbers.
  - `PicLexer`: characters to tokens (§21.1), and `define`, `undef`
    and `$n` expansion.
  - `PicParser`: recursive descent (§21.2).
  - `PicExpr`: numbers, variables, built-in functions, positions.
  - `PicObjects`: objects, the placement engine, corners, blocks,
    `nth`/`last`.
  - `PicEnv`: the built-in variables, `reset`, `scale`.
  - `PicOutput`: the driver interface; `PicDump`, `PicMetaPost` (plain
    and MetaFun, which share most of their code): the drivers.
  - `PicTroff`: `--troff-text`'s translation of escapes.
  - `mppic`: the main module, options, `.PS`/`.PE` scanning.
- **Command line:** gpic's options: `-S` and `-U` as gpic; `-C` (end
  lines `.PS` and `.PE` followed by any character); `-v`/`--version`
  and `--help`; `-t`, `-n`, `-D` and `-T dev` accepted and ignored, and
  `-c` and `-z`, which would change gpic's TeX output, ignored with a
  warning. mppic's own: `--metafun`, `--mpost`, `--dump`,
  `--troff-text` and `-o file` (decision 20).
- **Errors** are reported as gpic reports them: `mppic:file:line:
  error: ...` (or `warning:`) on standard error. After an error in a
  picture mppic goes on, and exits with 1 at the end; a bad command
  line exits with 2, and a file that cannot be opened is fatal, with
  3, as in groff 1.25 (a status pic(1) does not list;
  `docs/dialect-notes.md`). HALT, with a code in mppic's range
  (below), is kept for what should never happen.

## Halt codes

mppic is an application, so its codes start at 100, as in the other
Oberon projects: the runtime uses 10..20 and the po* libraries 61..99.
The table is kept in `docs/developer/halt-codes.md` as codes are
assigned.

## Testing

- `make test` builds and runs `test/<Name>Test.Mod` unit tests, which
  print `ok   - ` and `FAIL - ` lines, compared with
  `test/<Name>Test.expected`, and the case tests (`tools/runcases`):
  each `test/cases/<name>.pic` is run through mppic, with the extra
  arguments in `<name>.args` if there is one, and compared with the
  committed `<name>.dump` (the geometry dump, `--dump`), `<name>.mp`
  (plain MetaPost, `--mpost`) and `<name>.mf` (MetaFun, `--metafun`)
  that exist beside it; standard error with `<name>.errors`, or
  nothing; the exit status with `<name>.status`, or 0. A case whose
  name starts with `stdin-` is read from standard input. Both run under `-O2` and `-OC`.
  `make test` needs neither groff nor ConTeXt.
- **The geometry dump** (`docs/developer/geometry-dump.md`) is one
  line per drawn primitive: its kind, its points in inches, and the
  attributes that change where it lies; arrowheads as groff draws
  them (decision 21), but not dashes or dots (decision 8). `tools/groffdump` makes the same dump from groff 1.25's
  output: the drawing from `groff -Z` (its `D` commands), and the
  bounding box and the strings' centres from what groff's `pic` writes
  for troff, since `-Z` gives only where a string starts, which
  depends on its font.
- **`make oracle`**, where groff 1.25.0 is installed, runs groff and
  mppic over every case and over the corpus, and compares the dumps
  within a tolerance (`tools/dumpcmp`): each case, and each picture of
  the corpus on its own, must match, except the corpus pictures listed
  in `tools/corpus-pending` (decision 30). A case's committed `.dump` is
  made this way and checked by eye before it is committed; where mppic
  must differ, the case is recorded in `docs/dialect-notes.md` and
  has a `<name>.differs` saying why; `make oracle` then requires it
  to differ (decision 31). A corpus picture that must differ is listed
  in `tools/corpus-pending` with the phase `differs` and the reason,
  and `make oracle` requires it to differ.
- **The corpus** (§5.1): the examples in `pic.ms` and the inputs in
  groff's `src/preproc/pic/tests/`, read in place (they are GPLv3, so
  are not copied), and mppic's own cases. `tools/extractpic` pulls the
  `.PS`/`.PE` blocks out of `pic.ms` at test time.
- **`make images`**, where ConTeXt is installed, typesets the image
  tests in plain MetaPost and MetaFun and compares them with committed
  PNGs, within a tolerance.

## Phase 1: The repository and the skeleton [done]

### Phase 1.1: Repository files and the build [done]

- `README.md`, `LICENSE` (BSD 3-Clause, as the other Oberon projects),
  `.gitattributes`, `.gitignore`.
- `GNUmakefile`: `make` builds `mppic` under `-O2` and `-OC` in
  `build/O2` and `build/OC`; `make test`; `make clean`.
- Check that Ropes and ArgParser are installed for both size models
  and built by the installed poc, and stop with a message naming the
  one that is not (decision 15).
- `docs/developer/halt-codes.md`, from podoc's, with mppic's range.

### Phase 1.2: A program that runs [done]

- `PicIO`: reading files and standard input, buffered output to
  standard output, gpic's `mppic:file:line:` messages, the exit statuses.
- `mppic` reads the files named on the command line (or standard
  input), finds the `.PS`/`.PE` blocks, or takes the whole file as one
  picture where there is no `.PS`, and writes each picture's text,
  unchanged, between markers; `\` lines outside pictures pass through
  and `.` lines are dropped with a warning (decision 10). Check each
  rule against groff 1.25's `pic -t` as a black box.
- The command line through ArgParser: gpic's options and mppic's own
  (Design, decision 20), `-v` and `--help`.
- `tools/runcases` and a first case test, to prove the harness.

## Phase 2: Groundwork [done]

### Phase 2.1: `PicTables` [done]

- An open-hashing map from a Rope to a value (a pointer to a record
  the caller extends), over `Ropes.Hash` and `Ropes.Equal`, growing as
  it fills; lookup, insert, delete, and iteration in insertion order.
- Scopes: a table with a parent, for labels and variables in `[ ]`
  blocks.
- Unit tests, including 100,000 keys under `-O2`.

### Phase 2.2: `PicFormat` [done]

- `Fixed`, `Scientific`, `General` and `Pad`, writing into a Rope,
  correctly rounded, with infinities and NaNs written as C's
  `printf` writes them.
- Unit tests against C's `printf` output, recorded in the
  `.expected` file, for a table of values and precisions. It is made
  with awk's `printf` (`tools/mkformatexpected`), not the shell's:
  bash's and coreutils' `printf` use `long double`, whose digits are
  not a `double`'s.

### Phase 2.3: pic's `sprintf` [done]

- Parse a format string (`%%`, `%e`, `%E`, `%f`, `%g`, `%G`, with
  flags, width and precision, `pic.pdf` §13) and call `PicFormat`;
  report an unknown conversion or a wrong argument count as groff does
  (black box).
- Unit tests, and a list of groff's answers for the edge cases in
  `docs/dialect-notes.md`.

## Phase 3: The lexer and the grammar [done]

### Phase 3.1: `PicInput` and `PicLexer` [done]

- `PicInput`: a stack of input sources (file, string), each with a
  name and line number, that the lexer reads characters from. It
  reads the pictures `PicFile` (Phase 1.2) finds, through a
  `PicFile.Handler` in place of mppic's echo.
- `PicLexer`: the lexical items of `pic.pdf` §21.1: numbers (with
  exponents and the `i` suffix), strings, names and labels, `.corner`
  suffixes, `1st`/`2nd`/`nth`, operators, comments, `\` continuation,
  and every keyword.
- Unit tests over token streams.

### Phase 3.2: `docs/grammar.md` and `PicParser` [done]

- Write out `pic.pdf` §21.2 as mppic resolves it: precedence, and the
  settling of each ambiguity of §5.1 (`(expr)` against `(x,y)`,
  ordinals, `.x`, `between … and` against `&&`, attribute order),
  each checked against groff.
- `PicParser`: recursive descent that recognises the whole grammar and
  reports syntax errors with the file and line, and builds nothing
  yet.
- Case tests: a syntax-only pass over the corpus finds no error where
  groff finds none.

## Phase 4: Expressions, the first objects and the oracle

### Phase 4.1: `PicExpr` [done]

- Arithmetic, comparison and logic; `sin cos atan2 log exp sqrt max
  min int rand srand`; variables with `=` and `:=`.
- Positions: `(x,y)`, vector arithmetic, `.x` and `.y`.
- `print`, as the first visible output of an expression.

### Phase 4.2: `PicObjects`, `PicEnv` and the primitive objects [done]

- `box`, `circle`, `ellipse`, `arc`, `line`, `arrow`, `spline`, `move`
  and text, with their sizes (`ht wid rad diam`) and the built-in
  variables that give their defaults (`PicEnv`).
- The current position and direction (`up`, `down`, `left`, `right`),
  objects placed one after another.

### Phase 4.3: `PicOutput` and the geometry dump [done]

- The driver interface (Design) and `PicDump`;
  `docs/developer/geometry-dump.md`.
- Arrowheads in the dump as groff draws them (decision 21): solid
  heads (`arrowhead` non-zero) as a filled triangle and its outline,
  open heads as two strokes, from `arrowwid` and `arrowht`, with the
  line shortened under the head; for `<-`, `->` and `<->` on lines.
  The amounts measured from groff go in `docs/dialect-notes.md`.
- The picture's bounding box at `.PE`.

### Phase 4.4: The oracle [done]

- `tools/groffdump`: groff 1.25's `groff -Z` output to a geometry
  dump. `tools/dumpcmp`: two dumps compared within a tolerance.
- `make oracle`; the first cases' `.dump` files made with it.
- Cases that pin arrowheads: each direction, both head styles, and
  changed `arrowwid` and `arrowht`.

## Phase 5: Placement [done]

### Phase 5.1: Moving and joining [done]

- `from`, `to`, `at`, `with`, `by`, `then`, `chop`, `same`, `cw`,
  `ccw`; lines and splines with several segments.
- `polygon`, as groff 1.25 draws it (decision 26).
- Arrowheads on arcs and splines in the dump: their direction measured
  from groff and recorded (decision 21).
- An arc's part of the bounding box: the extent of its curve, as
  groff's (now the box of its ends).

### Phase 5.2: Positions and labels [done]

- Corners (`.n .ne .e … .c`, `.start .end .mid .v`, and the long
  names), labels, `nth` and `last` references, `between … and`,
  `of the way between`, `.ht .wid .rad` of objects.

### Phase 5.3: Blocks [done]

- `[ ]` blocks: their own scope, their corners, labels reached through
  them (`B.A.ne`), the direction after a block, `last` within one.

### Phase 5.4: Attributes and scaling [done]

- `solid`, `dotted`, `dashed` with their lengths, `fill`/`filled`,
  and the attributes not yet followed (`invis`, `thick`, the
  arrowheads with `<- -> <->`, `arrowhead`, `arrowwid` and `arrowht`
  are, since Phase 4.3).
- `.PS wid ht` (`scale`, `maxpswid` and `maxpsht` are followed since
  Phase 4.3).
- groffdump joins the pieces of a dashed or dotted line, as the dump
  has them (decision 8); mppic's dump writes fill.
- The corpus's placements match groff's, within the tolerance; each
  difference fixed or recorded in `docs/dialect-notes.md`. `make
  oracle` then requires each corpus picture to match, except those
  listed, with their phase, in `tools/corpus-pending` (decision 30).

## Phase 6: MetaPost output [done]

### Phase 6.1: Plain MetaPost [done]

- `PicMetaPost`, plain form: `beginfig`/`endfig`, paths in bp, MetaPost
  arrows, dashes and dots (decision 8), fill as GNU's rule
  (decision 9), `btex…etex` labels placed with `ljust rjust above
  below`.
- Case tests (`.mp`); `mpost` runs every case without error.

### Phase 6.2: MetaFun [done]

- The MetaFun form, the default: `textext`, `\startMPcode` wrappers or
  `\startuseMPgraphic{figname}` (decision 7); named colours come with
  colour, in 6.3.
- Case tests (`.mf`); ConTeXt typesets every case.
- `make images`: the first image tests.
- Milestone: the basic figures of `pic.ms` look the same in ConTeXt as
  in `groff -Tpdf`.

### Phase 6.3: Text and colour [done]

- `--troff-text` (`PicTroff`, decision 6): `\f`, `\s` and the common
  `\(xx` characters.
- Colours: `colo[u]red`, `outlined`, `shaded`; named ConTeXt colours
  for MetaFun (decision 7), the table of groff's colours for plain
  MetaPost (decision 9).

## Phase 7: The language

### Phase 7.1: `for` and `if` [done]

- Bodies saved as text and re-read on each pass (Design); `for … to …
  by [*] … do`, the end test, `if … then … else`, string
  comparison. (The plan said "the fuzzy end test"; groff's turned out
  to be exact, and mppic follows groff: see State, 2026-11-27.)

### Phase 7.2: Macros [done]

- `define` with any delimiter, `undef`, `$1` to `$32`, arguments with
  nested parentheses and strings; every case recorded where `pic.pdf`
  is silent.

### Phase 7.3: Files, commands and the rest [done]

- `copy "file"`, `copy … thru … until`, `sh` (only under `-U`,
  decision 12), `command`, `reset`, `sprintf` in text, `plot`.
- The whole corpus runs without errors that groff does not give.

## Phase 8: GNU extensions [done]

### Phase 8.1: Shapes and lines [done]

- `polygon` (groff 1.25), `xslanted`/`yslanted`, `aligned`,
  `thickness`, rounded boxes (`rad` on `box`).

### Phase 8.2: What is left [done]

- Go through `pic(1)` and `pic.pdf` section by section and list every
  feature with its test; implement or record what is missing.
- The corpus matches groff within the tolerance; each difference
  fixed or recorded.

## Phase 9: Version 1, finished [done]

### Phase 9.1: Portability [done]

- Build and test on FreeBSD, NetBSD and OpenBSD in the VMs, as podoc
  does, with clean checkouts of mppic and its libraries.

### Phase 9.2: Installing and documenting [done]

- `make install` (`PREFIX`, `~/.local` by default; `MODEL`,
  `DESTDIR`) and `make uninstall`.
- `docs/user/mppic.md` and a man page: the options, the output forms,
  the differences from gpic, and make rules for a ConTeXt document
  (decision 11).

## Later, not scheduled

- The in-document ConTeXt module `t-mppic.mkxl`: `\startPIC …
  \stopPIC`, run through Lua and cached by a hash of the buffer, always
  with `-S` and `copy` limited to relative paths (decisions 11, 12).
- Sizing boxes to their text in two passes, with labels measured by
  ConTeXt (decision 13).
- Each object written as a named MetaFun path or picture, so that the
  document's own MetaFun can refer to `A.n` (§3.4).
- `--troff-text`: groff's Unicode names (`\[u00E9]`), more of its
  special characters, and the motions (`\h`, `\v`, `\u`, `\d`),
  which mppic now warns of and drops.

## State

- 2026-11-26: Research done and recorded in
  `docs/research/metapost-gpic.md`; the user decided its open
  questions (Decisions); the repository made (`git init`, branch
  `main`, nothing committed); AGENTS.md and this plan written. No code
  yet. Phase 1 next.
- 2026-11-26: Decisions 18 to 20. Checked: Ropes and ArgParser are
  installed for both models and a program importing both built and
  ran under `-O2` and `-OC` with poc 0.15.0; `groff -Z` (1.25.0) gives
  the drawing commands the oracle needs. No `mpost` installed yet
  (decision 18).
- 2026-11-26: Decision 21 (arrowheads in the dump). Measured with
  groff 1.25.0: a 0.5i `arrow` is drawn as a 0.4i line plus a filled
  triangle 0.1i long and 0.05i wide, and its outline; with
  `arrowhead=0`, as two strokes and a line of 0.497i.
- 2026-11-26: `texlive-metapost` installed (decision 18): `/usr/bin/mpost`,
  MetaPost 3.00 (TeX Live 2026), ran a figure with `drawarrow` and a
  `btex…etex` label, status 0.
- 2026-11-26: Phase 1 done. Written: `GNUmakefile` (both models,
  `make`, `make test`, `make clean`), `tools/checklibs` (the libraries
  for both models, built by this poc), `src/PicIO.Mod` (input, buffered
  output, gpic's messages and exit statuses), `src/PicFile.Mod`
  (finding pictures; the name `PicInput` is kept for Phase 3.1),
  `src/mppic.Mod` (the command line as Design and decision 20, with
  double-dash long options; each picture written as MetaPost
  comments between markers), `tools/runcases`, `docs/dialect-notes.md`,
  halt code 100. Each rule was checked against groff 1.25.0's `pic -t`;
  one found that way: gpic reports a nested `.PS` but exits 0, and
  mppic does the same. Verified: `make` and `make test` from clean,
  14 of 14 case tests pass under `-O2` and under `-OC`; runcases was
  seen to fail (status 1) on a changed expected output and on a wrong
  status; `-o` writes the file, and one it cannot create is fatal (3).
  No unit tests yet (none needed until Phase 2).
- 2026-11-27: Phase 2 done. Written: `src/PicTables.Mod` (Ropes to
  entries the caller extends, chained buckets that double at three
  quarters full, insertion order, parent scopes), `src/PicFormat.Mod`
  (`Format` with C's flags, width and precision, and `Fixed`,
  `Scientific`, `General`, `Pad`, over the runtime's `RealDigits`),
  `src/PicSprintf.Mod` (pic's `sprintf`, its errors as gpic's),
  `tools/mkformatexpected`, halt codes 101 and 102, and the sprintf
  section of `docs/dialect-notes.md`. groff 1.25.0's `pic` was run as
  a black box for sprintf: a bad conversion or too few arguments is
  reported, the format is copied from its `%` on, and the exit status
  stays 0; extra arguments are ignored; `%5%` is `%`. One difference:
  glibc writes `%#g` of 999999.5 as `1.e+06`, C and the BSDs as
  `1.00000e+06`, and so does mppic. Verified: `make test` from clean
  passes under `-O2` and `-OC`: PicTablesTest 27 of 27 (with 100,000
  keys), PicFormatTest 1,209 table lines the same as C's `printf` (39
  formats by 31 values, from 0 and -0 to 5e-324 and the largest
  double) and 17 checks (infinities, NaNs, the other procedures),
  PicSprintfTest 29 of 29, and the 14 case tests. `%.1100f`, `%.900e`,
  `%.900g` and `%#.900g` of 5e-324 matched awk's `printf` byte for
  byte under both models (a check run once, not kept).
- 2026-11-27: Phase 3 done. Written: `src/PicInput.Mod` (a stack of
  sources, each ending at its first NUL; the end-of-file messages
  given when the lexer first reads past the last line),
  `src/PicLexer.Mod` (pic.pdf §21.1, and bodies read whole),
  `src/PicParser.Mod` (recursive descent over the whole grammar, with
  the contexts P, A and Q; it reports the first syntax error as gpic
  does and builds nothing), `docs/grammar.md`, `tools/syntaxpass` and
  `make corpus-syntax` (skipped where groff or the corpus is missing),
  `test/PicLexerTest`, 9 case tests (`syntax-errors`, `eof-syntax`,
  `eof-syntax-newline`, the five `body-*`, `macros`), halt code 103,
  and the lexer and grammar sections of `docs/dialect-notes.md`. In
  `src/PicFile.Mod`, the end-of-file messages became `ReportEnd` and
  `Handler.Abandon`; `src/mppic.Mod` parses each picture as it echoes
  it. Each rule was checked against groff 1.25.0's `pic -t`: about 250
  probes, each run through both and their messages compared, all
  agreeing. Verified: `make test` from clean passes under `-O2` and
  `-OC`: PicLexerTest 82 of 82 and the earlier unit tests, and 23 of
  23 case tests, whose expected messages are groff's. `make
  corpus-syntax`: 3 of 3 inputs (pic.ms and the two pictures in
  groff's test scripts) give no message groff does not; 14 of
  pic.ms's 50 pictures are checked only up to their first macro use.
  A mutation run, dropping the last word of one picture line of
  pic.ms at a time (447 variants), found no syntax error mppic reports
  where groff finds none. 8 variants give a different first error: 7
  because groff reports a semantic error first, and 1 because groff's
  error is in a macro's expansion. In 69 groff finds an error that
  mppic does not: 66 after a macro use and 3 in a `for` body, which
  are checked from Phase 7. Differences, in `docs/grammar.md`: groff's
  semantic errors come first; macro uses and `for` bodies are not
  checked yet; after a body with no closing delimiter, groff reports
  one in every later picture of the file, and mppic does not (decision
  24, the user's, 2026-11-27).
- 2026-11-27: Phase 4.1 done. Written: `src/PicMath.Mod` (libm's
  functions as external C procedures, decision 25, and glibc's
  `random()`/`srandom()` generator), `src/PicExpr.Mod` (variables in
  scopes, and the operators that can fail, with gpic's messages),
  `src/PicEnv.Mod` (the built-in variables, `scale` and `reset`);
  `src/PicParser.Mod` now evaluates expressions, positions, `=`,
  `:=`, `reset` and `print` as it parses, at the points where groff
  does, so its messages come at groff's lines; `src/PicLexer.Mod`
  reads numbers digit by digit, as groff does; `PicIO.Print` and
  `ErrorRopeUncounted`. Places are 0 until Phase 4.2, and `if`/`for`
  bodies, `copy` and macro uses are passed by until Phase 7; after
  either, no evaluation error is reported (for the rest of the picture
  or the run), since the values may not be gpic's. Halt codes 104 to
  107; the "Expressions and variables" section of
  `docs/dialect-notes.md`. Each rule was checked against groff
  1.25.0's `pic -t`: about 80 probes, compared message for message,
  all agreeing except `A: box; print A.x` (0 where groff gives 0.375,
  for Phase 4.2). Verified: `make clean; make test` passes under `-O2`
  and `-OC`: PicLexerTest 88 of 88 (6 new: numbers read as groff
  reads them), PicMathTest 16 of 16 (glibc's `random()` for 7 seeds,
  from a C program run once and not kept, and groff's `srand`
  conversions), the earlier unit tests, and 32 of 32 case tests (9
  new, `expr-*`, whose expected messages and statuses are groff's).
  `make corpus-syntax`: 3 of 3.
- 2026-11-27: Phase 4.2 done. `src/PicObjects.Mod`: the objects of a
  picture, in order (closed objects, arcs and lines as extensions of
  one record), the current position and direction, and a `Spec` that
  the parser fills from an object's attributes before `Make` places
  it. `PicParser` places each box, circle, ellipse, arc, line, arrow,
  spline, move and text as it parses it, follows `up`/`down`/`left`/
  `right` as commands and attributes, saves and restores Here and the
  direction around `{ }`, and gives `Here` its value. What is not
  followed yet (`at from to with by then chop same cw`, `polygon`,
  `plot`, `[ ]`) loses Here; a use of a lost Here, or of any other
  place, makes the picture inexact, as before. Halt code 108; the
  "Placement" section of `docs/dialect-notes.md`. The rules were found
  with over 100 `print Here` probes against groff 1.25.0's `pic -t`
  and compared message for message with mppic's: all agree except
  where Phase 5 is needed (`box at (1,1)`, a label's value).
  Verified: `make clean; make test` passes under `-O2` and `-OC`: the
  unit tests and 38 of 38 case tests (6 new, `place-*`, whose expected
  messages are groff's, except in `place-inexact` at the two places
  marked for Phase 5). `make corpus-syntax`: 3 of 3.
- 2026-11-27: Phase 4.3 done. `src/PicOutput.Mod`: the drivers'
  interface (an abstract `Driver` with a procedure for each
  primitive) and `Draw`, which at the end of a picture finds its
  bounding box (`PicObjects.Bounds`) and scale (`scale`, then the fit
  to `maxpswid` and `maxpsht`) and draws each object as groff does,
  then its strings; `src/PicDump.Mod`: the geometry dump
  (`docs/developer/geometry-dump.md`), with arrowheads on lines and
  splines as groff draws them (decision 21); `mppic --dump`.
  `PicObjects` records `invis`, `thick`, the heads (`<- -> <->`, and
  `arrow`'s) and `arrowwid`, `arrowht`, `arrowhead` when an object is
  made. groff's "cannot draw arrow on object with zero length". The
  "Drawing and the bounding box" and "Arrowheads" sections of
  `docs/dialect-notes.md`. The rules were measured from groff 1.25.0's
  `pic` troff output (its `\D` commands and bounding-box comment);
  each of the 6 new cases' dumps was compared with groff's drawing, by
  a throwaway script not kept (4.4 makes the real one), primitive for
  primitive within 0.0015 inch: all agree. Verified: `make clean; make test`
  passes under `-O2` and `-OC`: the unit tests and 44 of 44 case
  tests (6 new, `dump-*`; the messages and statuses in `dump-zero`
  and `dump-empty` are groff's). `make corpus-syntax`: 3 of 3. No new
  halt codes.
- 2026-11-27: Phase 4.4 done. `tools/groffdump` makes the geometry
  dump from groff 1.25.0's drawing (`groff -Z`'s `D` commands, after a
  mark at each picture's origin), with the bounding box and the
  strings' centres from `pic`'s troff output; `tools/dumpcmp` compares
  two dumps, primitive for primitive in any order, within 0.002 inch,
  from each picture's lower left corner; `tools/oracle` and `make
  oracle` do both for every case with a `.dump` and, counted but not
  required until Phase 5.4, for the corpus. `tools/corpusinputs` takes
  the pictures out of groff's test scripts, for `syntaxpass` and the
  oracle. The oracle found one bug: a head longer than its line took
  the other head's direction from the moved end (fixed in `PicDump`,
  recorded under "Arrowheads"). New case `dump-heads-diag`. The
  committed `.dump` files are mppic's output, checked against groff
  with the oracle. dumpcmp was checked to report a point moved by
  0.01, a primitive missing and a string changed. Verified: `make
  oracle`: 7 of 7 cases match groff; the corpus 0 of 3 (pic.ms, where
  mppic draws 35 pictures and groff 50; `polygon`, Phase 5.1; a macro,
  Phase 7). `make clean; make test` passes under `-O2` and `-OC`: the
  unit tests and 45 of 45 case tests. `make corpus-syntax`: 3 of 3.
  `make oracle` and `make corpus-syntax` give the same with `awk` as
  `gawk --posix` and the tools run by `bash --posix` (no other awk or
  sh is installed here). That found that `syntaxpass`'s `\x27`, not
  POSIX, took no pictures from groff's test scripts under a POSIX awk;
  corpusinputs uses `\047`.
- 2026-11-27: Phase 5.1 done. `PicObjects` places paths of segments
  (`from`, `to`, `by`, `then`, bare lengths and directions), `at` and
  `with` (corners, points, `(.a, .b)`, a polygon's `.v` and `.mid`),
  `chop`, `same` (kept across pictures, as groff keeps it), `cw` and
  `ccw`, arcs by their chord, and `polygon`; it gives each object's
  corners (`Corner`, for Phase 5.2), and an arc's and a spline's true
  extent in the bounding box. `PicParser` follows these instead of
  losing Here; an object loses Here now only if a value given to it is
  not known (a place other than Here, Phase 5.2). `PicOutput` draws
  paths, polygons and `cw` arcs; `PicDump` draws arcs' arrowheads, as
  measured from groff (dialect-notes, "Arrowheads"). `tools/dumpcmp`
  takes a `line` of n points as its n - 1 segments, as groff draws
  them. All was measured from groff 1.25.0 as a black box
  (dialect-notes, "Placement", "Drawing", "Arrowheads"). Two
  differences on purpose, where groff seems wrong: `chop` on a
  polygon is ignored (groff writes NaN), and `with .mid` on a
  polygon's first and last sides names their middles. New cases
  `place-paths` (54 prints, the same as groff's), `dump-paths`,
  `dump-arcs`, `dump-arc-heads`; `place-inexact` now gives groff's
  messages but for the label (Phase 5.2). Verified: `make clean; make
  test` passes under `-O2` and `-OC`: the unit tests and 49 of 49
  case tests. `make oracle`: 10 of 10 cases match groff; the corpus
  0 of 3 (pic.ms, where mppic draws 35 pictures and groff 50, for
  labels; a picture that needs blocks and macros; and fill in
  `polygon-command-works`, Phase 5.4, now its only difference).
  `make corpus-syntax`: 3 of 3. No new halt codes.
- 2026-11-27: Checked against troff's pic, as CSTR 116 (revised
  1991, `~/Reference/Document-Tools/troff/116.pdf`) describes it, by
  running groff 1.25.0 on each of its claims; where groff differs is
  in `GPIC-BUGS.md` §4 (defaults, `arrowhead`, fill values, `bot of`,
  syntax messages, nested blocks), and mppic follows groff. The check
  found an mppic bug from Phase 4.2: `wid` and `ht` on a line, arrow,
  spline or arc are its arrowheads' width and length (as `pic.pdf`
  §21 also says), and mppic ignored them; fixed in `PicObjects.Make`
  (dialect-notes, "Arrowheads"). New cases `dump-head-size` and
  `expr-defaults` (every built-in variable's default, as groff prints
  them). Verified: `make test` passes under `-O2` and `-OC`, 51 of 51
  case tests; `make oracle`: 11 of 11 cases match groff;
  `make corpus-syntax`: 3 of 3.
- 2026-11-27: Phase 5.2 done. `PicObjects` gives places: an object's
  place when named alone (`Origin`), corners as a place names them
  (`PlaceCorner`: a polygon's `.c` is the mean of its points),
  vertices (`Vertex`), `.ht`, `.wid` and `.rad`, `nth` and `last`
  objects of a type outside `[ ]` blocks (`Nth`), and labels
  (`SetLabel`, `FindLabel`), which become positions at the end of a
  picture and last into the next; `{ }` and `[ ]` blocks mark their
  objects and scope their labels (`OpenBlock`, `CloseBlock`).
  `PicParser` evaluates every place, binds a label after the command
  it labels (an object, a position, or a block's first object), and
  reports `there is no place 'X'` and `there is no 3rd box` as gpic
  does (with its ordinal suffixes, and `-2147483648th` past 2^31).
  Also fixed: an empty `{}` or `[]` is a syntax error, as in groff; a
  word that is a keyword only before another and ends its line is
  reported at the next line, as groff reports it
  (`PicLexer.MessageLine`). Decision 29: no token is carried into the
  next picture. Places in `[ ]` blocks are still not known (Phase
  5.3). New in GPIC-BUGS.md: groff crashes on `.v` of a position and
  reads unset memory for `.v` out of range (mppic gives the position
  and the start), the ordinal messages, the carried-over token,
  `.lower` as `.l`, empty blocks, and the places' oddities; §4.4
  (`bot of`) is pinned. New cases `place-corners`, `place-labels`,
  `place-ordinals` (their messages and prints the same as groff's),
  `place-vertices` and `lex-carry-over` (mppic's own, in
  dialect-notes), `lex-lookahead`, `syntax-empty-blocks`,
  `dump-places`; `place-inexact` now gives groff's messages.
  Verified: `make clean; make test` passes under `-O2` and `-OC`:
  the unit tests and 59 of 59 case tests. `make oracle`: 12 of 12
  cases match groff; the corpus 0 of 3 (pic.ms: mppic draws 35
  pictures and groff 50, for macros and blocks). `make
  corpus-syntax`: 3 of 3. No new halt codes.
- **2026-11-27: Phase 5.3, blocks, done.** `PicObjects` has the
  `Block` kind (`BlockObject`, with its own label table): `OpenBlock`
  starts its contents at (0, 0), `CloseBlock` makes the block a box
  around their extent (a nested block counts by its box), and
  `MakeBlock` places it as a box, of that size or the `wid` and `ht`
  given, and moves its contents and their positions with it
  (`Translate`, `ShiftLabels`). `PicParser` parses `[ ]` as an
  object with attributes, looks labels up through blocks (`B.A`,
  `last [].A.ne`, `B.C.A`, with `object does not contain a place`),
  and takes `with .A.ne` and `with (.A, .B)` paths, looked up when
  the statement ends, as groff does. Places in and through blocks
  are now known; `plot` is still not followed. New in GPIC-BUGS.md:
  the bare label path in a `with` pair, the `with` path's late
  lookup, the two places of the `.v` syntax error; §4.6 (`B.A.C`) is
  pinned, and CSTR 116's two block examples are drawn by mppic as by
  groff (checked by hand under both models). New cases
  `block-places`, `block-sizes`, `block-with`, `block-errors` (their
  messages, prints and statuses the same as groff's) and
  `dump-blocks`. Verified: `make clean; make test` passes under
  `-O2` and `-OC`: the unit tests and 64 of 64 case tests. `make
  oracle`: 13 of 13 cases match groff; the corpus 0 of 3 (not
  required until Phase 5.4). `make corpus-syntax`: 3 of 3. No new
  halt codes.
- **2026-11-27: Phase 5.4, attributes and scaling, done.** Objects
  carry `dashed` and `dotted` with their lengths (`dotted` beats
  `dashed`; `solid` does nothing; either makes an invisible object
  visible) and `fill` (a bare `fill` anywhere gives `fillval`; a
  negative value is reported, uncounted, where the statement ends),
  and the drivers get them in `PicOutput.Style`. `PicOutput.Size`
  reads the `.PS` line's sizes as groff does (as `sscanf("%lf %lf")`),
  and `Factor` scales by them in place of `scale` and `maxps*`,
  reporting a size given for a picture of no width or height; 196
  combinations of sizes and pictures were compared with groff, and
  all match but those where groff's factor is negative. The dump
  writes fill (`filled`, `fillcircle`, `fillellipse`) and leaves out
  empty strings. `tools/dashjoin` (new) joins groff's dashes and dots
  into the lines, arcs, circles and ellipses they make, and groffdump
  uses it; dumpcmp compares a polygon by its sides, a segment either
  way round, and a filled polygon from any point. `tools/oracle` now
  compares the corpus picture by picture, and fails on any difference
  not listed in `tools/corpus-pending` (decision 30), which lists 20
  pictures with their phases (14 for macros, 7.2; 3 for rounded or
  slanted boxes, 8.1; 1 for colour, 6.3; and the macro-argument test,
  7.2). The oracle was checked to fail on an unlisted difference, a
  listed picture that matches, and a listed one that is not in the
  corpus. New cases `dump-attributes`, `dump-ps-size` and
  `fill-errors` (their messages and statuses the same as groff's).
  New in GPIC-BUGS.md: §1.14 and 15, §2.5 to 7, the attributes and
  the `.PS` sizes in §3, and §4.7 and 8 from CSTR 116. The user
  decided the two differences: a negative `.PS` size is reported and
  not used (decision 31; `tools/oracle` now takes a case's
  `.differs`, and the new case `dump-ps-negative` has one), and a dash
  length of 0 or less draws no outline (decision 32). Verified: `make
  clean; make test` passes under `-O2` and `-OC`: the unit tests and
  68 of 68 case tests. `make oracle`: 16 of 16 cases match groff and
  1 differs on purpose; 32 of 52 corpus pictures match, with 20
  pending and 0 failed. `make corpus-syntax`: 3 of
  3. No new halt codes.
- 2026-11-27: Phase 6.1 done. Decisions 33 to 37 (the user's). Written:
  `src/PicMetaPost.Mod`, the plain MetaPost driver, and `--mpost` in
  `mppic`: the lines outside pictures copied, a prelude before the
  first figure (`mppicbaselineskip`, `mppiclinewidth`, set only if
  unknown, and `mppicopenhead`), each picture `beginfig(n)` …
  `endfig` in bp, and `end` after the last. Closed shapes are filled
  with `(1 - v)white` and then outlined; arrows use `drawarrow` and
  `drawdblarrow` with `ahlength` and `ahangle` set from `arrowht` and
  `arrowwid`, and dashed lines and open heads `filldraw arrowhead` and
  `mppicopenhead`; arcs are drawn as Bezier pieces of at most 90°,
  splines as groff draws them; each string is a label of its own,
  `btex s etex`. `ljust`, `rjust`, `above` and `below` are now parsed
  into each string (`PicObjects.Justify`), passed to the drivers'
  `Text`, written in the dump, and taken from pic's troff by
  `tools/groffdump`. Decision 37: the lexer no longer has TeX lines,
  so a `\` line in a picture is a syntax error, as in groff's troff
  mode (`tex-and-dot-lines` now has status 1). New: `tools/mpostcheck`
  and `make mpost`, which run `mpost` on each case's `.mp`; cases
  `mp-closed`, `mp-open`, `mp-text`, `mp-scale`, `multi-file.mp` and
  `dump-text-just`. The `.mp` cases were drawn with `mpost` and
  compared by eye with groff's PostScript: they match, but for the
  dash patterns, which are MetaPost's (decision 8). The 35 pictures
  of `pic.ms`, run through `--mpost` and `mpost` outside the
  repository, run without error once troff's escapes are taken out of
  their strings (they are for `--troff-text`, decision 6, which is
  scheduled later). New in GPIC-BUGS.md: the two readings of a `\`
  line, and `ljust` before any string, checked against CSTR 116's §7.
  Verified: `make clean; make test` passes under `-O2` and `-OC`: the
  unit tests and 74 of 74 case tests. `make oracle`: 17 of 17 cases
  match groff, 1 differs on purpose; 32 of 52 corpus pictures match,
  20 pending, 0 failed. `make corpus-syntax`: 3 of 3. `make mpost`: 5
  of 5 run without error. No new halt codes.
- 2026-11-27: Phase 6.2 done. Decisions 38 and 39 (the user's).
  Written: the MetaFun form in `PicMetaPost` (`NewMetaFun`,
  `SetName`), now the default. A picture without `figname` is written
  as `\startMPcode` … `\stopMPcode`, in place; one with a `figname`
  (the last one given, inside a block too; `PicParser.figname`) as
  `\startuseMPgraphic{NAME}` … `\stopuseMPgraphic`, for the document
  to place with `\useMPgraphic{NAME}`. Each graphic defines what it
  needs, since MetaFun's variables outlive a graphic:
  `mppiclinewidth` if unknown, `mppicopenhead`, and `mppicskip`, the
  distance between stacked strings (decision 38: `mppicbaselineskip`
  if known, else ConTeXt's `LineHeight`). Strings are `textext`, a
  `"` written as `"&ditto&"`. The lines outside pictures are copied,
  and a picture that draws nothing or has an error writes nothing
  (24 cases now have no graphic). New: `tools/contextcheck` and `make
  context`, which typeset each case's `.mf` with ConTeXt;
  `tools/imagecheck` and `make images` (decision 39), over three
  pictures of my own in `test/images`, each drawn through ConTeXt and
  through `mpost`, which writes PNG itself, and compared with the
  committed PNGs; cases `mf-figname` and `mf-text`. Named ConTeXt
  colours moved to Phase 6.3, with colour. The milestone: each of
  `pic.ms`'s 50 pictures, split into a file of its own outside the
  repository and with troff's escapes taken out of its strings, was
  typeset by ConTeXt (the 35 that mppic draws without error) and
  compared by eye with `groff -Tpdf` at 80 dpi. The basic figures
  look the same: shapes, lines, arcs, splines, arrowheads,
  directions, dashes and dots, fills, justified and stacked text, and
  blocks. What differs is in later phases: rounded and slanted boxes
  (8.1), colour and `\fB` (6.3); and ConTeXt's text is 12pt where
  groff's is 10pt. New in GPIC-BUGS.md and `docs/dialect-notes.md`:
  `figname`. Verified: `make clean; make test` passes under `-O2` and
  `-OC`: the unit tests and 76 of 76 case tests. `make oracle`: 17 of
  17 cases match groff, 1 differs on purpose; 32 of 52 corpus
  pictures match, 20 pending, 0 failed. `make corpus-syntax`: 3 of 3.
  `make mpost`: 5 of 5. `make context`: 29 of 29 typeset (24 with no
  graphic). `make images`: 6 of 6. No new halt codes.
- 2026-11-27: Phase 6.3 done. Decisions 40 to 43 (the user's).
  Colours: `PicColours`, made by `tools/colourtable` from groff run as
  a black box, holds the 544 colours groff knows writing PostScript or
  PDF, with groff's values; plain MetaPost writes a known name as its
  red, green and blue, and an unknown or empty one as black (decision
  40). MetaFun writes `withcolor "name"`, `gray` for groff's `grey`
  spellings and `0.498white` for `grey50` (decision 41); the document
  gives `\usecolors[x11]`, as the README now says, and `make images`'s
  wrapper does. `color` sets an object's outline, strings and fill,
  `outline` its outline and strings, `shaded` its fill, the last of
  each winning. Text: `PicTroff` translates troff's escapes in strings
  under `--troff-text` (decision 6): fonts (`\f`, mapped to the
  document's families and styles, or to Computer Modern in plain
  MetaPost), sizes (`\s`, relative to the body font: decision 42),
  about 200 special characters (`\(xx`, `\[xx]`, `\C'xx'`), the
  spaces and the escapes that print a character; TeX's special
  characters are printed (decision 43). Each string starts in the
  document's font and size, where troff carries a change on (a
  difference, on purpose; I chose it, and it is in the dialect
  notes). Size errors are troff's words; other escapes are warned of
  and dropped, at the string's line (strings now carry their file and
  line). Under MetaFun each font or size change closes a group and
  opens one with the whole state, and each special character is
  `{\char N}`, since `\startMPcode` expands its contents. New: halt
  code 109; cases `colour`, `troff-text`, `troff-text-warnings`; unit
  test `PicColoursTest`; image tests `colour` and `troff-text`
  (`imagecheck` now reads `<name>.args`), both checked by eye, and
  the colours compared with `groff -Tpdf` in colour: they match but
  for groff's leak of an empty name. `pic.ms` picture 24 now matches
  groff. New in GPIC-BUGS.md: §1, 16 and 17; §3, Colours and Text;
  §4, 9 and 10, and §4, 3 is pinned. Verified: `make clean; make
  test` passes under `-O2` and `-OC`: the unit tests and 83 of 83
  case tests. `make oracle`: 18 of 18 cases match groff, 1 differs on
  purpose; 33 of 52 corpus pictures match, 19 pending, 0 failed.
  `make corpus-syntax`: 3 of 3. `make mpost`: 8 of 8. `make context`:
  32 of 32 typeset (24 with no graphic). `make images`: 10 of 10.
- 2026-11-27: Phase 7.1 done. The chosen body of an `if`, and a `for`
  loop's on each pass, is now run as gpic runs it: once the token
  after the command is read, the body and a new line are pushed as
  input (`PicInput.PushBody`, a `Body` whose `Ended` is called when
  it is used up) and read as if they followed that token, so a body
  may close or open a `[ ]` or `{ }` around it. A body's errors are
  reported at the line the enclosing input has reached. `For`
  evaluates `from`, `to` and `by`, sets the variable, decides as groff
  does whether to run at all, and at the end of each pass
  (`Loop.Ended`) steps the variable, found from the innermost scope
  out and set in the innermost one, and pushes the body again while
  the exact end test holds. A body that closes the `[ ]` its loop
  began in ends the loop with groff's uncounted `body of 'for'
  terminated enclosing block`. Labels on `if` and `for` now name
  Here. Each rule was found by running groff 1.25.0 as a black box,
  about 60 probes, and then checked by running both programs on about
  35, message for message and status for status: all agree. Contrary
  to this plan and the research notes, groff's end test has no
  allowance for rounding (`for i = 0 to 1.4 by 0.1` stops at 1.3);
  mppic follows groff, as the rule is (decision 5), so this needed no
  new decision. New: halt code 110; cases `if-else`, `for-loops`,
  `for-block`, `body-errors` and `body-splice` (with a `.dump`), whose
  messages and statuses are groff's; the "`for` and `if`" sections of
  `docs/dialect-notes.md` and GPIC-BUGS.md §3 (checked against CSTR
  116, which says nothing on them, so nothing in §4); `docs/grammar.md`
  on running bodies. `pic.ms` picture 45, a `for` loop that was listed
  as pending for macros, now matches groff. Verified: `make clean;
  make test` passes under `-O2` and `-OC`: the unit tests and 89 of 89
  case tests. `make oracle`: 19 of 19 cases match groff, 1 differs on
  purpose; 34 of 52 corpus pictures match, 18 pending, 0 failed. `make
  corpus-syntax`: 3 of 3. `make mpost`: 8 of 8. `make context`: 34 of
  34 typeset (27 with no graphic). `make images`: 10 of 10.
- 2026-11-27: Phase 7.2 done. Macros are expanded as gpic expands
  them, in the lexer: wherever the parser reads a token, also the one
  it reads ahead (`PicParser.Lex`), a name that is a macro is
  replaced by its text, with its arguments put in when a `(` follows
  the name at once (`PicLexer.ReadArgs`, `PicLexer.Substitute`), and
  the text is pushed as input with no new line added. Arguments are
  text, split at `,` outside parentheses and strings, and are read on
  past the end of the source they began in; `$` and digits are
  replaced everywhere; more than 32 arguments, a number above 32 and
  the end of the picture inside arguments are reported as groff
  reports them. A macro's used-up text is dropped before the next is
  pushed (`PicInput.DropSpent`), so recursion in tail position does
  not pile up sources. `define` now keeps the text, and replaces a
  macro; a macro's use no longer stops the checking of a picture.
  Each rule was found by running groff 1.25.0 as a black box, then
  checked by running both programs on 46 probes, message for message
  and status for status: all agree. Decision 44 (the user's): the
  oracle runs each corpus picture after the pictures before it in its
  input, since seven `pic.ms` pictures use macros defined in earlier
  ones. New: cases `macro-args`, `macro-errors` and `macro-draw`
  (with a `.dump`), whose messages and statuses are groff's, and
  `macros` updated, now with a `.dump`; the "Macros" sections of
  `docs/dialect-notes.md` and GPIC-BUGS.md §3 (checked against CSTR
  116 §10, which agrees with groff where it speaks, so nothing in
  §4); `docs/grammar.md` on uses and arguments. No new halt code.
  Twelve `pic.ms` pictures and groff's macro-argument test now match
  groff; `pic.ms` 48 and 49 now differ only in rounded and slanted
  boxes, and are listed for Phase 8.1. Verified: `make clean; make
  test` passes under `-O2` and `-OC`: the unit tests and 94 of 94
  case tests. `make oracle`: 21 of 21 cases match groff, 1 differs on
  purpose; 47 of 52 corpus pictures match, 5 pending (all Phase 8.1),
  0 failed. `make corpus-syntax`: 3 of 3. `make mpost`: 8 of 8. `make
  context`: 36 of 36 typeset (28 with no graphic). `make images`: 10
  of 10.
- 2026-11-27: Phase 7.3 done. `copy "file"` puts the file's text,
  less its `.PS` and `.PE` lines, in as input after the token that
  follows the command (`PicInput.PushCopied`); messages about it give
  the file's name and gpic's lagging line (`PicInput.LastLine`), and
  none before anything of it is read. `copy ... thru ... until` runs
  its body for each data line, from the file or from the picture's
  lines after the command, the next line read once the body has been
  (`PicParser.Thru`, `PicInput.ReadLine`); a `$` number above 32 is
  reported once (`PicLexer.Checked`). `sh` runs its command under
  `-U` only (`PicIO.Shell`); `command` is a MetaPost comment in place
  (decision 45); `plot` is text, sprintf of its format, placed as
  text is, so nothing is left inexact after `plot` or `copy`. A line
  starting with `.` is now a token of the lexer's, as in groff:
  dropped with a warning where a statement can start, data in `copy
  thru`, a syntax error elsewhere. `.PS <file` messages give their
  true line (decision 46, `PicIO.FatalAt`). `reset` (Phase 4.1) and
  `sprintf` in text were done earlier, and checked again (`plot`). Each rule was found by running groff
  1.25.0 as a black box, under a memory cap since one probe made it
  run away (22 GB, which ended the earlier session); then both
  programs were run on the probes and the new cases, message for
  message and status for status: all agree except where mppic
  differs on purpose. Found in groff and recorded in GPIC-BUGS.md §1
  (18 to 20): the runaway on `copy thru` data at the end of a file
  with no new line, the late `.PS <` lines, and `copy thru` in a `for`
  body; §3 has a new section, "Files and commands", and §4 item 11
  (`sh` expands no macros, though CSTR 116 says it does). Decisions
  47 and 48 (the user's): `copy thru` in a `for` body runs on every
  pass, and a token ends at the end of a copied file, both where
  groff differs (GPIC-BUGS.md §1, 20 and 21). New cases:
  `copy-file`, `copy-errors`, `copy-thru`, `copy-thru-errors`,
  `eof-copy-thru`, `for-copy-thru`, `ps-include`,
  `ps-include-missing`, `sh`, `sh-unsafe`, `command` and `plot`;
  `tex-and-dot-lines` and `test/PicLexerTest` updated for the troff
  line token. `tools/oracle` now runs each case in its directory, as
  `tools/runcases` does, so that the files a case copies are found.
  dialect-notes.md has a "Files and commands" section, and the list
  of what mppic did not yet do is gone; `docs/grammar.md` has `copy`,
  `plot`'s optional format and the troff line. No new halt code.
  Verified: `make clean; make test` passes under `-O2` and `-OC`: the
  unit tests and 112 of 112 case tests. `make oracle`: 25 of 25 cases
  match groff, 1 differs on purpose; 47 of 52 corpus pictures match,
  5 pending (all Phase 8.1), 0 failed. `make corpus-syntax`: 3 of 3,
  so the corpus gives no message groff does not. `make mpost`: 10 of
  10. `make context`: 44 of 44 typeset (32 with no graphic). `make
  images`: 10 of 10.
- 2026-11-28: Phase 8.1 done. `polygon` and `thickness` were done
  before. A box with rounded corners (`rad`, `diam / 2` or the new
  `boxrad`, its size, clamped to half the shorter side) has its own
  driver method, `RoundedBox`: the dump writes it as groff draws it
  (four arcs, then four sides; filled, four discs and two rectangles
  first), plain MetaPost and MetaFun as one closed path, so it is
  dashed and dotted as groff dashes it, along the whole outline. Its
  diagonal corners are on its arcs. `xslanted` and `yslanted` make a
  parallelogram (`PicObjects.SlantCorners`), from the corner at minus
  half the signed width and height, as groff; the corners stay the
  upright box's (decision 50), the slant counts in the picture's size
  (decision 49), and a rounded box drops its slant with a warning, at
  the line of the box (decision 51). `aligned` turns the strings of a
  line, arrow, spline, polygon or arc to the direction from its start
  to its end, checked against the rotations in groff's `-Z` output;
  `PicOutput`'s `Text` has the angle, which plain MetaPost and MetaFun
  write as `rotatedaround` and the dump leaves out. `tools/dashjoin`
  passes a solid rounded box's quarter arcs through instead of
  joining them as dashes. `tools/corpus-pending` can list a picture
  as `differs`, with its reason, which `make oracle` then requires to
  differ: pic.ms 21 (decision 49) and 48 (dotted rounded boxes, which
  the dump cannot compare). Recorded in GPIC-BUGS.md §1 (22, 23) and
  §3 (Placement, Drawing), dialect-notes.md and geometry-dump.md.
  `place-closed.mf` and `place-corners.mf` now draw their `box rad`
  rounded, as groff does. New cases: `dump-rounded`, `dump-slanted`,
  `dump-slant-size` (with a `.differs`), `rounded-slanted`, `aligned`
  and `rounded-dashed`; a new image, `boxes`, checked by eye. No new
  halt code. Verified: `make clean; make test` passes under `-O2` and
  `-OC`: the unit tests and 127 of 127 case tests. `make oracle`: 27
  of 27 cases match groff, 2 differ on purpose; 50 of 52 corpus
  pictures match, 2 differ on purpose, 0 pending, 0 failed. `make
  corpus-syntax`: 3 of 3. `make mpost`: 16 of 16. `make context`: 50
  of 50 typeset (32 with no graphic). `make images`: 12 of 12.
- 2026-11-28: Phase 8.2 done. `pic(1)` and `pic.pdf` were gone
  through section by section, each doubtful point probed with groff
  1.25.0 as a black box; the list, each feature with its tests and
  status, is `docs/features.md`. Implemented: `left A` and `right A`
  (and before an ordinal, `last` or `` `e'th ``) as a place without
  `of`, as groff (`IsSidePlace`; `line left A.x` stays a direction);
  a corner word before `of` after a place is a suffix, so DWB's `A
  north of A` is a syntax error as in groff; `until` takes only a
  string, not `sprintf`; `-S` then `-U` gives groff's error; `-x` and
  `-p` are ignored with groff's warning. Decided: a dashed or dotted
  spline stays dashed (decision 52). Recorded: thirteen places where
  the manuals and groff disagree (GPIC-BUGS.md §2, 8 to 20), the
  spline in §3, and the notes in dialect-notes.md, including an arc
  centre's rounding noise. New cases: `place-sides`, `body-delimiters`,
  `mp-fillval`, `stdin-dash`, `help`, `version` and `compat-ends`;
  more in `expr-errors`, `expr-variables`, `expr-undefined`,
  `place-ordinals`, `place-text`, `place-labels`, `syntax-errors`,
  `mf-figname`, `sh`, `copy-thru-errors` and `command`. No new halt
  code. Verified: `make clean; make test` passes under `-O2` and
  `-OC`: the unit tests and 134 of 134 case tests. `make oracle`: 28
  of 28 cases match groff, 2 differ on purpose; 50 of 52 corpus
  pictures match, 2 differ on purpose, 0 pending, 0 failed. `make
  corpus-syntax`: 3 of 3. `make mpost`: 17 of 17. `make context`: 52
  of 52 typeset (35 with no graphic). `make images`: 12 of 12.
- 2026-11-28: Phase 9.1 done. A clean copy of the working tree (`git
  archive`), built with poc 0.15.0 (39d2137) and gmake, passed `make
  test` under `-O2` and `-OC` (the unit tests and 134 of 134 case
  tests) on the six VMs on atla: alerik and rackhir (FreeBSD 15.1,
  amd64 and arm64), artos and yishana (NetBSD 11.0, amd64 and i386),
  jherek and cymoril (OpenBSD 7.9, amd64 and i386), as on Fedora. The
  first run on alerik failed one unit test: `1e23` is
  `1 * pow(10, 23)`, and 10^23 is halfway between two doubles, which
  glibc's `pow` rounds up and FreeBSD's to even; groff 1.24.2 there
  reads it as mppic does (decision 25). `PicLexerTest` and
  `expr-numbers` now use `.3e22` (3.0000000000000005e+21 in groff and
  mppic, any libm), and dialect-notes.md and GPIC-BUGS.md §3 record
  the libm's part. The oracle, `make mpost`, `make context` and `make
  images` were run on Fedora only (Phase 8.2), where groff 1.25,
  mpost and ConTeXt are installed. The VMs' scratch directories were
  removed.
- 2026-11-28: Phase 9.2 done; version 1 is finished. `make install`
  installs `build/$(MODEL)/mppic` (`MODEL` is `OC` by default) in
  `$(BINDIR)`, `docs/user/mppic.1` in `$(MANDIR)/man1`, and `LICENSE`,
  `docs/user/mppic.md` and `docs/dialect-notes.md` in `$(DOCDIR)`,
  under `PREFIX` (`~/.local`) and `DESTDIR`, as pomermaid does; `make
  uninstall` removes them. Installed and uninstalled into a `DESTDIR`
  with `PREFIX=/usr/local` (`MODEL=OC`) and with the default `PREFIX`
  (`MODEL=O2`): the installed mppic ran, and nothing was left but
  empty directories. `docs/user/mppic.md`, the user's guide, gives the
  options, the output forms, the variables, colours and text, make
  rules for a ConTeXt document (decision 11) and the main
  differences from gpic, pointing to the dialect notes for all of
  them. Its examples were run: the make rules and the document,
  with `\input`, `\useMPgraphic`, `\startMPinitializations` setting
  `mppiclinewidth`, TeX in a string, and `.DELETE_ON_ERROR:` removing
  the output of a picture with an error, typeset by ConTeXt LMTX with
  no error, and checked by eye; a whole document through mppic,
  typeset; and the plain MetaPost example, run by `mpost`, giving
  `pics-1.mps` and `pics-2.mps`. `docs/user/mppic.1` is mdoc;
  `mandoc -T lint` gives nothing but its missing database, and groff
  1.25 `-mdoc -ww` no warning. README.md points to the guide and
  describes installing. `make test` passed under both models (the
  unit tests and 134 of 134 case tests).
- 2026-12-10: Rope helpers moved into Ropes (Ropes' PLAN.md, Phase
  E1.4), with the Ropes poc library from Ropes commit 49d7cb3
  installed for both models. `PicFormat` and `PicTroff` use
  `Ropes.Builder` in place of their own builders, and `PicFormat`'s
  padding uses `Ropes.PadLeft`/`PadRight`; `PicMetaPost` uses
  `RIndexSet`, `IndexSet`, `HasPrefix`, `ReplaceAll` and `Map`;
  `PicDump` quotes with `ReplaceAll`; `PicIO`'s private `Chars` gave
  way to `Ropes.ToChars`; `PicParser.Fields` uses `FindToken`, and
  `ReadCopied` takes the file name with `ToChars`, so a name is no
  longer cut at 4096 characters; `PicLexer`, `PicSprintf` and `PicTroff`
  scan with `IndexChar`; the empty rope is written `NIL`; the tests'
  own `WriteRope`s gave way to `Ropes.Write`, and `PicLexerTest` maps
  with `Translate`. Kept: `PicTroff.Number` and `PicSprintf.Number`
  (a fraction; a saturating, unsigned parse) and `PicIO.WriteInt`.
  `make test` passed under both models, with as many `ok` lines as
  before the change (268) and 134 of 134 case tests; `make oracle
  mpost`: 28 of 28 cases and 50 of 52 corpus pictures match groff (2
  differ on purpose each, 0 pending, 0 failed), and 17 of 17
  MetaPost files ran without error.
- 2026-12-11: `PicTables` moved into Ropes as `RopeTables` (Ropes'
  PLAN.md, Enhancement E3), in the Ropes poc library from Ropes commit
  74ab104, installed for both models. The modules that used
  `PicTables` use `RopeTables`, whose `New`, `Find`, `Lookup`, `Put`,
  `Delete`, `First` and `Next` are `PicTables`' own; it grows through
  prime bucket counts, not powers of two. `src/PicTables.Mod` and
  `test/PicTablesTest` went: Ropes' `RopeTablesTest` checks it
  against a naive oracle. Halt code 101 is retired. `make test` passed
  under both models, with 134 of 134 case tests.
