# A GNU pic for MetaPost and ConTeXt, written in Oberon-2 with poc

Research note, 2026-11-26; revised the same day with the user's
decisions (section 7). It covers what writing a GNU-pic-compatible
implementation of pic in Oberon-2 would involve, built with Peaseblossom's
`poc` (0.15.0) and emitting MetaPost for ConTeXt (LMTX/MkXL): the scope,
what it could offer, and the risks.

Sources examined:

- GNU pic in groff 1.25.0 (`/usr/local/sw/src/doctools/roff/groff/groff-1.25.0/src/preproc/pic/`)
- dpic 2025.08.01 (`/usr/local/sw/src/doctools/dpic/dpic-2025.08.01/`)
- the Peaseblossom tree (`~/Repos/Oberon/Peaseblossom`: `AGENTS.md`, `PLAN.md`, `rtl/llvm`, `rtl/vax`)
- the ConTeXt LMTX installation (`tex/context/base/mkxl/meta-ini.mkxl`)
- groff's pic documentation: `pic(1)` and *Making Pictures With GNU PIC*
  (`/usr/local/sw/versions/groff/1.25.0/share/doc/groff-1.25.0/pdf/pic.pdf`,
  41 pages), whose section 21 gives the lexical items and a semi-formal
  grammar
- the Ropes library (`~/Repos/Oberon/Ropes`) and ArgParser
  (`~/Repos/Oberon/ArgParser`)

**The specification is the documentation.** mppic is written from
`pic(1)` and `pic.pdf` only. groff's C++ source is not read while writing
it, and the GNU pic program is used only as a black box to compare output
against. The line counts of groff's source in section 3.2 are there to
show the size of the job, not as a design to follow.

I also ran a small experiment: dpic's MetaPost output, typeset inside
ConTeXt (section 2).

---

## 1. Summary

- **It is feasible, and it is a medium-sized job.** GNU pic is about 9,000
  lines of C++ with a yacc grammar. An Oberon-2 version, with no STL, no
  built-in dynamic strings (Ropes fills that gap; see 5.3) and no parser
  generator, would probably run to 10,000 to
  14,000 lines. Almost all of it is ordinary compiler-front-end and geometry
  code, which poc already handles well: it compiles itself, about 21,000
  lines of strict Oberon-2.
- **The MetaPost back end is the small, easy part.** In GNU pic, an output
  device is one abstract class, `output` in `output.h`, with about 15 virtual
  methods (circle, line, spline, arc, polygon, text and so on). A MetaPost
  driver is about 500 to 600 lines; dpic's `mpo.c` is 578. ConTeXt's
  `\startMPcode` takes plain MetaPost paths, including `btex … etex` labels,
  with no changes (I checked this, section 2).
- **The hard part is everything outside drawing:**
  - pic's macro and lexer layer (`define`, `$1` arguments, `copy … thru`,
    `for`/`if` bodies re-read as text, `sh`, `sprintf`), which takes about
    2,100 lines in groff (`lex.cpp`) and is the part the documentation
    describes least exactly;
  - turning the LALR grammar into recursive descent without changing what
    it means;
  - text dimensions: pic never knows how big a label is.
- **Prior art covers most of the need already.** dpic (BSD licence)
  produces MetaPost with `-s`, and its output works in ConTeXt today. What
  your own implementation would add is GNU pic's exact dialect (dpic
  differs; see section 2), MetaFun/ConTeXt-native output (`textext`, ConTeXt
  colours, layers), and a substantial real-world test program for poc.
- **Main risks:**
  1. getting GNU pic's dialect exactly right, especially the macro layer;
  2. licensing, if the code is translated from groff (GPLv3) rather than
     written fresh;
  3. poc compiler bugs found along the way (likely, but finding them is
     useful in itself);
  4. how much of the work is ConTeXt integration (running an external
     program from inside a document).

**Recommendation (adopted):** go ahead, written fresh from `pic(1)` and
`pic.pdf`, *not* translated from groff's C++. Use the groff program and
dpic only as black boxes to compare output against. Aim at the
GNU dialect, and stage the work so that a useful subset (objects,
positions, attributes, labels; no macros) produces ConTeXt output early.

---

## 2. Experiment: does MetaPost from pic work in ConTeXt?

I sent a small pic file (a filled box, a circle, a dashed ellipse, arrows,
a spline with an arrowhead) through `dpic -s`. I then removed `beginfig`
and `endfig`, wrapped the rest in `\startMPcode … \stopMPcode`, and ran
`context --batchmode`.

- **It worked.** There were no errors, and the PDF has the shapes and the
  labels "Parser", "AST" and "MetaPost" in the document's font. LMTX turns
  `btex … etex` into `textext` itself.
- **dpic output's shape:**
  - absolute coordinates in bp;
  - every object reduced to `--` and `..controls` paths;
  - arrowheads drawn as filled triangles, with the line shortened to meet
    them;
  - small macros (`drw`, `X`, `lcbutt`) defined at the top of the figure.

  This is the "compute everything in pic, emit literal geometry" style,
  and it is the right default.
- **Numbers:** ConTeXt's `metafun` instance uses `method=double`
  (`meta-ini.mkxl`, line 208), so MetaPost's old 4096 limit in its
  `scaled` number system does not apply. Even with `scaledfun`, a drawing
  in bp stays far below that limit.
- **Fill semantics differ:** for `fill 0.2`, dpic wrote
  `withcolor 0.2white`, which is a *dark* grey. GNU pic's man page says
  "0 fills it with white, 1 with black", so in GNU pic `fill 0.2` is a
  *light* grey. This is one concrete example of why "use dpic" is not the
  same as "GNU pic for MetaPost".

ConTeXt has no pic support of its own: there is no `\startpic`, and no
module in the distribution mentions gpic or dpic.

---

## 3. Scope

### 3.1 What GNU pic is

Kernighan's pic, plus groff's extensions. From `pic.ypp` and `pic.1.man`:

| Area | Contents |
|---|---|
| Objects | `box`, `circle`, `ellipse`, `arc`, `line`, `arrow`, `spline`, `move`, `polygon` (new in groff 1.25), text objects, `[ … ]` blocks |
| Placement | `up`/`down`/`left`/`right` direction state, `from`/`to`/`at`/`with`/`by`/`then`, `chop`, `same` |
| Positions | corners (`.n .ne .e … .c`, `.start .end .mid .v`), `nth`/`last` object references, labels, `between … and`, `of the way between`, `(x,y)`, vector arithmetic, `.x .y .ht .wid .rad` |
| Attributes | `ht wid rad diam`, `solid dotted dashed`, `invis`, `fill`/`filled`, `thickness`, `colo[u]red`/`outlined`/`shaded`, `cw`/`ccw`, arrowheads `<- -> <->`, `aligned`, `xslanted`/`yslanted` (new) |
| Text | strings, with `ljust rjust above below` and the `center`/`left`/`right` variants; `sprintf` |
| Expressions | arithmetic, comparisons, `&& \|\| !`, `sin cos atan2 log exp sqrt max min int rand srand` |
| Language | variables (`=` and `:=`), `for … to … by … do { }`, `if … then { } else { }`, `define`/`undef` macros with `$n`, `copy "file"`, `copy … thru … until`, `sh { }`, `print`, `reset`, `command`, `plot` (obsolete) |
| Environment | built-in variables `boxwid circlerad arrowhead dashwid scale …` and `reset` |
| Output scaling | `.PS wid ht`, `scale`, `maxpswid`/`maxpsht` |

### 3.2 Size of the reference implementation

GNU pic, groff 1.25.0:

| File | Lines | What it does |
|---|---:|---|
| `lex.cpp` | 2,127 | the lexer, macro expansion, `copy thru`, `for`/`if` body re-reading |
| `pic.ypp` | 2,036 | the yacc grammar and its semantic actions |
| `object.cpp` + `object.h` | 2,473 | object model, placement, corners, blocks |
| `common.cpp` | 660 | shared drawing helpers (dashed arcs, rounded boxes, dot patterns) |
| `main.cpp` | 710 | options, `.PS`/`.PE` handling, the troff passthrough |
| `troff.cpp`, `tex.cpp` | 1,105 | output drivers (troff `\D`, tpic specials) |

That is roughly **9,100 lines without the drivers you do not need**. dpic
is about 26,000 lines with ten back ends; one of those, `mpo.c`, is the
MetaPost driver at 578 lines.

### 3.3 Proposed structure in Oberon-2

The modules mirror GNU pic's separation of concerns:

```
PicLexer        characters → tokens; numbers, strings, keywords, .corner suffixes
PicMacros       define/undef, $n substitution, copy/thru, the input-source stack
PicParser       recursive descent over the token stream
PicExpr         numeric/position expressions, built-ins, sprintf
PicObjects      object records (type-extended per kind), the placement engine,
                corners, block scopes, nth/last lookup
PicEnv          built-in variables, reset, scale
PicOutput       abstract output: a record of procedure variables, or a base
                type with type-bound procedures, as GNU pic's `output` class
PicMetaPost     the MetaPost/MetaFun driver
PicMain         .PS/.PE scanning, passthrough of non-pic lines, options
```

Oberon-2's type extension with type-bound procedures matches GNU pic's
`object` hierarchy and its `output` class directly, so the design ports
across with no loss.

### 3.4 Output design for MetaPost/ConTeXt

There are two layers, chosen by a command-line flag:

1. **Plain MetaPost** (the default, as dpic does): absolute coordinates in
   bp, explicit paths, `btex…etex` labels, and `beginfig`/`endfig`. This is
   portable to `mpost` and to ConTeXt alike.
2. **MetaFun/ConTeXt mode:**
   - `textext("…")` for labels, so that ConTeXt typesets them (math,
     fonts, `\color`);
   - named ConTeXt colours (`withcolor "darkred"`);
   - `\startMPcode` wrappers instead of `beginfig`;
   - optionally, each object emitted as a named `path`/`picture` variable,
     so that the user's own MetaFun code placed after the picture can refer
     to `A.n` and similar positions.

Arrowheads, dashed and dotted lines, rounded boxes and arcs can be left to
MetaPost (`drawarrow`, `dashed evenly`, `buildcycle`) or done in pic as GNU
pic's `common.cpp` does. The first gives better output. The second matches
`groff -Tps` pixel for pixel, which makes testing by comparison easier.
**Recommendation:** use MetaPost's primitives, with tolerance-based
geometry tests (section 6).

### 3.5 Integration with ConTeXt

There are three ways to run the program from a document:

- **An external preprocessor** (the simplest): `mppic file.pic > file.mp`,
  then `\startMPcode \input file.mp \stopMPcode`, or `\useMPgraphic`. A
  makefile does the work, with no shell escape.
- **From inside the document:** a `\startPIC … \stopPIC` buffer, written out
  and run with `\executesystemcommand`, or with Lua `os.execute`/`io.popen`
  in a small `t-pic.mkxl` module, then read back. This depends on ConTeXt's
  sandbox and shell-escape settings, and needs caching (keyed on a hash of
  the buffer) to avoid running the program on every pass. A third-party
  `filter` module would do this too, but none is installed here.
- **In Lua, without poc** (see 5.4): this is the alternative that rules out
  the external program altogether.

---

## 4. Potentials (what this would offer)

1. **A GNU-dialect pic for ConTeXt.** No such program exists today.
   - groff's `-t` writes tpic `\special`s, which neither pdfTeX nor
     LuaMetaTeX/ConTeXt supports.
   - dpic covers MetaPost, but in its own dialect.
   - Existing GNU pic figures, from troff documents or man pages, would come
     across to ConTeXt unchanged.
2. **Better typography than any troff output.** Labels typeset by ConTeXt
   (`textext`), real math in labels, document colours, and transparency and
   shading through MetaFun.
3. **A hybrid workflow.** Pic for layout, with the user's own MetaFun after
   it that refers to pic's named positions. Neither groff nor dpic offers
   this.
4. **Text-size awareness, possibly.** pic's oldest weakness is that boxes do
   not fit their labels. Because MetaFun can measure `textext`, an optional
   two-pass mode could get the real text widths back from ConTeXt, through
   Lua or a `.tuc`-like side file, and feed them to `fit`-style sizing. This
   is a genuine improvement on the language.
5. **A substantial, real-world test program for poc.** It exercises:
   - text processing and recursive descent;
   - heap-heavy data structures under the collector;
   - type-bound dispatch;
   - `LONGREAL` maths (`MathL.sin/cos/arctan2/sqrt/exp/ln`, all present);
   - files (`Files`);
   - `Platform.System` for `sh`;
   - real-number formatting (`RealDigits`, correctly rounded).

   Porting olibfyaml already turned up four compiler bugs. A program of
   this size will find more, and that is useful.
6. **Portability for free.** The same source builds on Linux and the three
   BSDs that poc supports. (poc's VAX/VMS back end could in principle build
   it too, but VAX/VMS is not a target: 7.1, item 14.)
7. **Clean licensing**, if written fresh: BSD-3, the same licence as
   Peaseblossom.

---

## 5. Risks

### 5.1 Language and dialect fidelity (high)

- **The macro and lexer layer is the hardest part to get exactly right.**
  In GNU pic, macros are expanded on characters in the lexer, not on
  tokens.
  - `define` takes any delimiter character.
  - `$1`, `$2` … are substituted inside macro bodies, with up to 32
    arguments (`pic.pdf`, section 14).
  - The bodies of `for` and `if` are *saved as text* (`DELIMITED`) and
    lexed again on every iteration.
  - `copy "file" thru { … }` / `thru macro until "X"` read lines and
    substitute fields.
  - Strings, comments and `\` line continuation all interact with these.

  `pic.pdf` (sections 14 and 16, and the lexical items and
  BALANCED-TEXT/BALANCED-BODY in 21.1) describes these, but not every
  interaction. Since mppic is written from the documentation, each
  undocumented detail has to be found by running `groff pic` as a black
  box. Every such finding should be written down, in a
  `docs/dialect-notes.md` for example, with the test that pins it.
- **Recursive descent from a semi-formal grammar.** `pic.pdf` section 21.2
  gives a grammar but leaves precedence and ambiguity to the reader (groff
  resolves them with yacc precedence and lookahead). The ambiguous places
  include:
  - `(expr)` against `(x,y)`;
  - `1st box` / `3rd last circle`;
  - `.x` on a position against `.x` as a corner name;
  - `between … and` against the boolean `&&`;
  - attribute lists that can appear in any order.

  Hand-writing a parser for this is feasible, but needs a large test corpus.
  The alternative, writing an LALR parser generator in Oberon or porting
  Coco/R's Oberon version, is a project of its own.
- **Corner cases in the semantics:**
  - the direction state after a `[ ]` block;
  - `chop` on circles against boxes;
  - `same`;
  - `arc` direction (`cw`);
  - `last` within blocks;
  - fuzzy comparison in `for` (groff's turned out to be exact: Phase 7.1,
    `docs/dialect-notes.md`);
  - the meaning of `fill` values (see section 2);
  - `scale` interacting with the built-in variables.
- **troff-specific text.** GNU pic strings often contain troff escapes
  (`\f(CW`, `\s-2`, `\(em`). For TeX these have to be passed through
  untouched or mapped, and there is no clean general answer. `tex.cpp`
  just passes strings through, and so should this, with optional mapping
  of the common escapes.

**Mitigation:** build a corpus, which is the most valuable single asset:
- groff's own pic test files, `src/preproc/pic/tests/` and the
  documentation examples (`pic.ms`);
- dpic's `examples/`;
- Kernighan's paper's figures.

Compare against `groff -Tps`, through a geometry dump or by rasterizing
both to PNG and diffing them.

### 5.2 Licensing (medium; avoidable)

- groff is **GPLv3**. A file-by-file translation of `lex.cpp`, `pic.ypp`
  and `object.cpp` into Oberon is a derivative work, and would be GPLv3.
- dpic is **BSD**, so its geometry code, such as arrowhead shortening and
  arc direction, can be studied and adapted with attribution.
- **Naming:** do not call it "GNU pic". The project is named `mppic`
  (`~/Repos/Oberon/mppic`).
- **Written from the documentation** (decided): with groff's source
  unread, mppic is not a derivative of it and can be BSD-3, like
  Peaseblossom, Ropes and ArgParser. groff's documentation is GPLv3 too
  (`doc/pic.ms`, from which `pic.pdf` is made, says so). Learning the
  language from it is fine, but its example pictures should not be copied
  into mppic's repository. The test suite can read them from an installed
  groff source tree at test time, and mppic's own tests should be newly
  written.

### 5.3 poc as the implementation language (medium)

- **Maturity:** poc is at 0.15.0, compiles itself, has 557 fixtures that
  pass on Linux, FreeBSD, NetBSD and OpenBSD, and 23 items under "Ongoing
  bug fixing" in `PLAN.md`. Expect to stop and fix the compiler from time
  to time. Because the author of the pic program would also be the
  compiler's author, this is cheap, but it makes the schedule less
  predictable.
- **Strings: use Ropes** (`~/Repos/Oberon/Ropes`, BSD-3, about 1,900
  lines, builds with poc through `pocGNUmakefile` and installs as the poc
  library `ropes`). Oberon-2 itself has only fixed `ARRAY OF CHAR`, and
  run-time-length arrays are still undecided in poc (Phase 19, candidate 6).
  Ropes fits pic well:
  - ropes are immutable, and `Cat`, `Substring` and `Insert` share
    structure, so a saved `for` or `if` body, or a macro body, is kept once
    and re-read on every iteration without copying;
  - `Iterator` (`Get`, `Peek`, `Goto`) is what a lexer reading from a
    stack of input sources needs;
  - `ReadLineRider` and `ReadFile` cover `copy` and `copy … thru`;
  - `IndexChar` and `IndexSet` help with `$n` substitution and with
    `copy thru`'s field splitting;
  - `Hash` (and `Equal`) give the keys for symbol tables.
- **Hash tables:** the runtime library has none. A small `PicTables`
  module (an open-hashing map from a Rope to a value, over `Ropes.Hash`)
  serves variables, labels and macros. It is about 150 lines.
- **Command line:** ArgParser (`~/Repos/Oberon/ArgParser`) handles the
  options (`-safe`, `-metafun`, `-mpost` and so on).
- **Formatting in Oberon's style: type-safe procedures, not C format
  strings.** The program's own output (coordinates, dimensions and colour
  values in the `.mp` file, and diagnostics) is written with procedures
  whose parameters say what they write. A module such as `PicFormat`
  would have, for example:
  - `Fixed(VAR r: Rope; x: LONGREAL; decimals: INTEGER)` for coordinates
    (a short, fixed number of decimals; 4 is plenty in bp);
  - `Scientific(VAR r: Rope; x: LONGREAL; digits: INTEGER; capital: BOOLEAN)`;
  - `General(VAR r: Rope; x: LONGREAL; digits: INTEGER; capital: BOOLEAN)`,
    the shortest of the two, as `%g` chooses;
  - `Pad(VAR r: Rope; s: Rope; width: INTEGER; left: BOOLEAN)` for widths.

  These are written in Oberon over poc's correctly rounded digits
  (`RealDigits`) or the equivalent, with no C.
- **pic's own `sprintf` cannot be avoided, because it is part of the pic
  language.** A picture's author writes `sprintf("%.2f", x)`, and
  `pic.pdf` (section 13) defines it as C's sprintf with only `%%`, `%e`,
  `%E`, `%f`, `%g` and `%G`. mppic has to read that format string at run
  time. It does so in one small procedure: it parses each conversion
  (flags, width, precision, letter), checks it against the arguments
  (pic values are all numbers, so the only checks are the letter and the
  argument count), and calls the type-safe procedures above. C format
  strings appear only where a pic user writes one, and nowhere inside the
  program. The obsolete `plot expr "fmt"` (section 19) takes the same
  path.
- **`sh` and `copy`:** these use `Platform.System` and `Files`, which exist
  on both back ends. gpic ignores `sh` by default ("safer mode"; `-U`
  allows it), and mppic does the same (7.1, item 12).
- **Performance:** not a concern. pic inputs are small, and poc's
  `-opt 2` produces adequate code.

### 5.4 Opportunity cost and alternatives (strategic)

| Option | Effort | GNU dialect | ConTeXt-native | Notes |
|---|---|---|---|---|
| Use dpic `-s` as it is | none | no (dpic dialect) | partial (`btex`) | Works today (section 2). |
| A post-processor turning dpic MP into MetaFun | small | no | yes | Cheap way to get `textext` and colours. |
| groff `pic` with a new MetaPost driver (C++ patch) | small to medium | **exact** | yes | Fastest route to exact fidelity, but GPL, C++, and a groff fork to maintain. |
| **Fresh Oberon-2 implementation with poc** | medium to large | close (aim for exact) | yes | This proposal; it also tests poc. |
| pic in Lua inside ConTeXt | medium to large | close | **best** | No external program, no shell escape, direct text measurement; but no use outside ConTeXt, and nothing for poc. |

If the only goal is "GNU pic figures in ConTeXt", writing a MetaPost
`output` class for groff's own pic is the shortest path: about 600 lines
of C++. The Oberon project is justified by the other goals: an independent
BSD implementation, typography native to ConTeXt, and a real application
for poc.

### 5.5 Integration risks (low to medium)

- Running an external program from a ConTeXt document depends on
  shell-escape and sandbox settings. The external-preprocessor workflow
  avoids this entirely.
- The bounding box and baseline: an inline figure needs pic's `.PS`
  width/height scaling to match MetaPost's bounding box. Use
  `setbounds currentpicture to …`, from pic's computed box, so that
  invisible objects still take up space, as pic users expect.
- `textext` labels have different sizes from troff's text, so layouts that
  depend on text size (`ljust` labels next to boxes) will look slightly
  different from groff output. This is unavoidable, and section 4, item 4
  offers a way to fix it properly.

---

## 6. Suggested plan and estimate

The estimates assume one experienced developer who knows poc, part-time.

1. **Groundwork (about 1 week):** the build against the installed `ropes`
   and ArgParser libraries, the `PicTables` hash map, and `PicFormat`'s
   type-safe number formatting with its parser for pic's `sprintf`, each
   with tests.
2. **Core without macros (2 to 3 weeks):** lexer, expressions, objects and
   placement, positions, attributes, text, and plain MetaPost output.
   - Milestone: Kernighan's paper's basic figures render in ConTeXt.
3. **Language (2 to 3 weeks):** variables, `for`/`if` with saved bodies,
   `define`/`undef`/`$n`, `copy`, `copy thru`, `sh`, `sprintf`, `reset`,
   built-in variables, `.PS` scaling.
4. **GNU extensions (1 to 2 weeks):** colours, `thickness`, `polygon`,
   slanting, `aligned`, `command`, and blocks with `.ht/.wid` and similar.
5. **Testing harness (alongside steps 2 to 4):** the corpus, plus a "dump
   geometry" back end (one line per drawn primitive) compared within a
   tolerance against the same dump made from groff's own output, by
   parsing `groff -Z` (device-independent `\D` drawing commands) or
   `-Tps`. This keeps groff a black box, as the decision to write from
   the documentation requires.
6. **ConTeXt layer (about 1 week):** MetaFun mode as the default output,
   `figname` as `\useMPgraphic` names, make rules for the preprocessor
   workflow, and documentation.
7. **Later versions:** the in-document `t-mppic.mkxl` module with
   `\startPIC…\stopPIC` and buffer caching, and text measurement in two
   passes (section 4, item 4).

**Total: about 8 to 12 part-time weeks to a version 1.0 that runs the
corpus.** The biggest variable is how faithfully the macro layer has to
behave.

---

## 7. Decisions

All settled by the user on 2026-11-26.

### 7.1 Decided

1. **Name and place:** `mppic`, in `~/Repos/Oberon/mppic`. This report is
   `docs/research/metapost-gpic.md`.
2. **Source of truth:** mppic is written from `pic(1)` and `pic.pdf` only.
   groff's source is not read, and the groff program serves only as a
   black-box oracle. mppic is BSD-3 (5.2).
3. **Strings:** Ropes (5.3).
4. **Formatting:** type-safe Oberon procedures. C format strings appear
   only in pic's own `sprintf`, which is parsed and sent to those
   procedures (5.3).
5. **Dialect:** GNU pic as of groff 1.25 in full, including `polygon`,
   `xslanted`/`yslanted` and `aligned`, with no dpic extensions.
   - Where `pic.pdf` says nothing, follow groff's behaviour.
   - Where `pic.pdf` and groff contradict each other, follow groff and
     record the case, with the test that pins it, in
     `docs/dialect-notes.md`.
6. **Text in labels:** strings go to TeX untouched by default. A
   `-troff-text` option translates troff's font, size and
   special-character escapes (`\fB`, `\s-2`, `\(em`) for imported
   figures.
7. **Output form:** plain MetaPost (`beginfig`, `btex…etex`) and
   MetaFun/ConTeXt (`textext`, named ConTeXt colours, `\startMPcode`
   wrappers), behind one output interface. MetaFun is the default.
8. **Details are drawn by MetaPost:** arrowheads, dashes, dots and
   rounded corners use MetaPost's primitives (`drawarrow`, `dashed`, …).
   Tests compare positions and paths within a tolerance, not decorations.
9. **Colours and fill:** `fill` follows GNU's rule (0 is white, 1 is
   black). Colour names pass through to ConTeXt in MetaFun mode, and a
   small built-in table of groff's common colours serves plain MetaPost.
10. **Input:**
    - `.PS`/`.PE` blocks are read from any file, and a file with no `.PS`
      is treated as one picture.
    - Lines beginning with `\` pass through as TeX (the `-t` rule), and
      lines beginning with `.` are dropped with a warning.
    - `figname` names the MetaFun graphic (`\useMPgraphic{name}`).
11. **ConTeXt integration:** version 1 is an external preprocessor run
    from make. An in-document `t-mppic.mkxl` module (`\startPIC…\stopPIC`,
    caching by hash) comes in a later version.
12. **Safety:** gpic's `-S`/`-U` are copied exactly. `sh` is ignored
    unless `-U` is given, and `copy` is not restricted. The later ConTeXt
    module will always use `-S`, and will limit `copy` to relative paths
    under the document's directory.
13. **Sizing boxes to their text** is not in version 1. The object model
    keeps text objects' width and height fillable from outside, so that a
    two-pass mode that measures labels in ConTeXt can be added later,
    behind a keyword or option that plain pictures never trigger.
14. **VAX/VMS is not a target.** mppic needs to build on the systems poc's
    LLVM back end supports (Linux, FreeBSD, NetBSD, OpenBSD), and nothing
    else. Nothing is done to keep it building with poc's VAX back end.
15. **Dependencies:** Ropes and ArgParser are used as *installed* poc
    libraries, found through `POC_LIBRARY_PATH` or `-library-path`
    (Ropes' `make -f pocGNUmakefile install` installs into
    `~/.local/lib/poc`). They are not vendored or submoduled.
    - poc refuses a library built by a different poc version, so after
      upgrading poc, Ropes and ArgParser must be rebuilt and reinstalled
      before mppic will build.
    - mppic's build should check for them, and should say clearly which
      library is missing or out of date.
16. **Parser:** hand-written recursive descent from `pic.pdf` §21.2. The
    grammar as mppic resolves it, with precedence and the settling of
    each ambiguity, is written out in `docs/grammar.md`.
17. **Test oracle:** geometry dumps parsed from `groff -Z` output, made
    with the installed groff 1.25.0, compared within a tolerance, plus a
    few image-diff tests for the MetaPost side.
