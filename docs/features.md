# Features, and the tests that pin them

Phase 8.2's audit (2026-11-28): every feature of GNU pic as `pic(1)`
and *Making Pictures With GNU PIC* (`pic.pdf`) of groff 1.25.0
describe it, with the tests that pin it in mppic. Where a test name
is given without a directory it is a case, `test/cases/<name>.pic`;
`FooTest` is `test/FooTest.Mod`; `images/x` is `test/images/x.pic`;
"corpus n" is the nth picture of `pic.ms`, compared by `make oracle`.

Status is one of:

- **tested**: a test pins what mppic does, and it is what groff does.
- **differs**: mppic does something else on purpose, recorded in
  `docs/dialect-notes.md` ("Differences from gpic, on purpose") and
  in a decision in `PLAN.md`.
- **manual**: the manual and groff disagree; mppic does as groff does,
  recorded in `GPIC-BUGS.md` §2 (or §4, against CSTR 116).
- **n/a**: troff, PostScript or TeX machinery with no counterpart in
  MetaPost output.

Every point the audit found missing or unrecorded has since been
implemented or recorded; the last column says where.

## pic(1)

### Description, files, exit status

| Feature | Tests | Status |
|---|---|---|
| Copy the input, translating each `.PS` … `.PE` picture | pictures, multi-file, whole-file, blank-file | tested; a file with no `.PS` is read whole, differs (dialect-notes) |
| `.PF` and `.PY` end a picture | pictures | tested; troff's page position n/a |
| No file operands: standard input | stdin-whole | tested |
| `-` as a file operand: standard input | stdin-dash | tested |
| PS/PE/PF/PY macros, `-mpic`, `pic.tmac` | — | n/a |
| Exit status 0, 1, 2; 3 for a fatal error | most cases, `*.status`, bad-option, missing-file | tested; 3 is groff's, not in pic(1) (GPIC-BUGS §2.2) |

### Options

| Option | Tests | Status |
|---|---|---|
| `--help` | help, bad-option | tested |
| `-v`, `--version` | version | tested |
| `-C`, with `.PS`/`.PE` and `.PF`/`.PY` | compat, compat-ends | tested |
| `-S`, the default; a later `-U` ignored, with groff's error | sh, ignored-options | tested |
| `-U` | sh-unsafe | tested |
| `-D`, `-T dev` | ignored-options | tested (ignored, as groff) |
| `-c`, `-z` | ignored-options | differs: ignored with a warning |
| `-n`, `-t` | ignored-options | differs: ignored silently (PLAN.md scope) |
| `-x`, `-p` (obsolete, not in pic(1)) | ignored-options | tested: a warning, as groff; manual (GPIC-BUGS §2.12) |

### Global variables and commands

| Feature | Tests | Status |
|---|---|---|
| `:=` sets the outer variable; `=` makes a local one | expr-variables, expr-undefined, syntax-errors | tested; `print x y` writes `53`, not "5 3": manual (§2.8) |
| Body delimiters: braces or any other character; nested distinct ones | if-else, sh, body-quote, body-delimiters | tested |
| Strings in a body may hold the delimiter | body-string, PicLexerTest | tested |
| `command`: text, expressions, positions, `sprintf` | command | differs: written as a MetaPost comment (decision 45) |
| `copy "file"` | copy-file, copy-errors | tested |
| `copy [file] thru {body}`, `$1` … | copy-thru, copy-thru-errors, for-copy-thru, eof-copy-thru | tested; more than 9 arguments: manual (§2.14) |
| `until "word"`; `until` takes no `sprintf` | copy-thru, copy-thru-errors, body-delimiters | tested |
| `thru macro`; a name that is no macro is a delimiter | copy-thru, body-delimiters | tested |
| No file: the data runs to `.PE` | copy-thru-errors | tested |
| `for … to … [by [*] e] do`; a loop that would not end does not run | for-loops, for-block, body-delimiters | tested |
| `if … then … [else …]` | if-else, body-*, syntax-empty-blocks | tested |
| A newline after `then`, `else` or `do` | body-delimiters, body-errors | tested; manual (§2.16) |
| `print` of expressions, positions and text | expr-*, place-* | tested |
| `reset`, `reset x, y`, `reset x y` | expr-variables, expr-reset-unknown, mp-open | tested |
| Assigning `scale` rescales the size variables | expr-variables, dump-scale | tested |
| `sh` ignored without `-U`, run with it; no macro expansion | sh, sh-unsafe | tested; manual (§2.15) |

### Expressions

| Feature | Tests | Status |
|---|---|---|
| `+ - * / % ^` | expr-arith, expr-errors | tested |
| `sin cos atan2 log exp sqrt int max min rand() srand()`; log and exp base 10 | expr-functions, expr-errors, PicMathTest | tested |
| `rand(x)` | expr-sprintf | tested |
| `! == != < <= > >=`, strings compared | expr-arith, if-else | tested |
| `&&`, `\|\|`: both sides evaluated | expr-arith, expr-errors (`0 && 1/0`, `1 \|\| 1/0`) | tested; manual (§2.9) |
| An empty string in logic cannot be reached | syntax-errors, expr-variables | tested; manual (§2.18) |
| Scientific notation; `i`/`I` suffix | PicLexerTest, expr-numbers, mf-text | tested |
| A nested pair, `((1,2))` | expr-variables | tested |
| `maxpswid`, `maxpsht` | expr-defaults, dump-scale, mp-scale, dump-ps-size | tested |

### Drawing

| Feature | Tests | Status |
|---|---|---|
| Text attributes combine (`"foo" above ljust`) | dump-text-just, mp-text, mf-text | tested |
| Blocks nest; `.A.B.C` | block-sizes, block-places, block-errors, dump-blocks | tested |
| An arc's compass points are its circle's | dump-blocks, dump-places | tested; printed noise of about 1e-17 differs (dialect-notes, untested on purpose) |
| Dashed and dotted circles, ellipses, arcs | dump-attributes, mp-closed, mp-open, colour | tested |
| Dashed and dotted splines | mp-open | differs: dashed (decision 52; groff dashes them only with `-t`, GPIC-BUGS §3) |
| `fillval` and `dashwid` set the defaults | mp-fillval, dump-attributes | tested |
| Rounded boxes: `rad`, `diam`, `boxrad` (0 at first) | dump-rounded, rounded-slanted, rounded-dashed, expr-variables | tested |
| `xslanted`, `yslanted` | dump-slanted, dump-slant-size, rounded-slanted | tested; the size counts the slant (decisions 49, 51) |
| `.PS wid ht` | dump-ps-size, dump-ps-negative | tested; "maximum height": manual (§2.5) |
| Text's box from `wid`/`ht`, `textwid`, `textht`; its compass points | place-text, place-corners, dump-blocks, expr-defaults | tested |
| `sprintf` as text | plot, colour, command, if-else | tested |
| `sprintf` conversions and flags | PicSprintfTest, PicFormatTest, expr-sprintf | tested; `%#g` carry and a final `%` differ (decisions 22, 23) |
| `linethick` (points; −1 default; 0 thinnest); `thick` | expr-defaults, mp-closed, dump-heads | tested; the default is 0.4pt (decision 36): manual (§2.10) |
| Thickness not scaled by `scale` or `.PS` | mp-scale | tested |
| `fill` with a value; above 1; alone uses `fillval` | mp-closed, dump-attributes, fill-errors | tested (§2.7) |
| `invis` does not stop filling | dump-attributes | tested (§2.6) |
| Text drawn after the fill | images/boxes, images/attributes | tested |
| `outline[d]`, `shaded`, `colo[u]r[ed]` | colour, images/colour, PicColoursTest | tested; ConTeXt colour names differ (dialect-notes) |
| `figname`, any macro name | mf-figname | differs: `\startuseMPgraphic{name}` |
| `arrowhead`; solid heads in the outline colour | dump-heads, dump-heads-diag, dump-arc-heads, colour | tested |
| `aligned` | aligned | tested |
| `` `expr'th `` | place-ordinals, PicLexerTest | tested |
| `polygon`; `.vertex .v .ver`, `.midpoint .mid`, `.c` | place-paths, dump-paths, place-vertices, place-corners | tested; `.mid` out of range differs (dialect-notes); `vertex` without its dot: manual (§2.13) |
| The diamond example: an arrow is not a `last line` | place-ordinals | tested; manual (§2.11) |
| Dot and dash spacing scale | mp-scale, dump-attributes | tested; dash phase is MetaPost's (decision 8) |
| Converting to images (pic2graph, gs, gropdf …) | — | n/a; `make images` uses mpost and ConTeXt |
| TeX output: `-t`, tpic specials, `\graph`, `\gpicbox` | ignored-options, mf-figname | n/a |
| Lines starting with `\` | tex-and-dot-lines | differs: troff mode, a syntax error |
| Characters invalid in troff | — | n/a: groff's pic rejects none, nor does mppic |

## pic.pdf

Sections whose features appear above are not repeated.

| § | Feature | Tests | Status |
|---|---|---|---|
| 2, 2.1 | Pictures found; messages and "giving up on this picture" | pictures, not-markers, nested-ps, syntax-errors, `make corpus-syntax` | tested |
| 3 | Basic objects, text on lines, stacked strings, arcs and `cw` | dump-closed, dump-lines, dump-text-just, place-arcs, dump-arcs, corpus 1–7 | tested |
| 4 | `scale`; default sizes; `wid ht rad diam`; `same` | dump-scale, expr-defaults, place-closed, place-paths, corpus 8–12 | tested; `linewid` and `movewid` 0.5 (§2.1) |
| 5 | Diagonals, `then`, `spline`, `polygon` | place-paths, dump-paths, dump-lines, mp-open, corpus 13–17 | tested |
| 6.1 | Font changes `\fR \fI \fB \fP`; motions and glyphs | troff-text, troff-text-warnings, images/troff-text | tested under `--troff-text` (mppic's subset, dialect-notes) |
| 6.2–6.10 | Dashes, dots, rounded and slanted boxes, heads, thickness, `invis`, fill, colour | see Drawing above, corpus 18–24 | tested |
| 7 | `ljust rjust above below`; `aligned` | dump-text-just, aligned, corpus 25 | tested |
| 8 | Directions and exit points | place-closed, place-lines, corpus 26–29 | tested |
| 9 | `last`, `nth`, `nth last`, `` `e'th ``; labels as variables | place-ordinals, place-blocks, place-labels, corpus 30 | tested |
| 10.1, 10.3 | Coordinates, `±`, `between`, `<p,q>`, `(p,q)` | expr-positions, dump-places, corpus 34–36 | tested |
| 10.2.1 | Corners: suffixes, `… of`, `upper`/`lower` | place-corners, dump-paths, corpus 31 | tested |
| 10.2.1 | `left A`, `right 2nd box`: a side before a label, without `of` | place-sides | tested |
| 10.2.1 | DWB's `A north of`: an error in groff | syntax-errors | tested |
| 10.2.2 | `.start .end`, `start of`, vertices and midpoints | place-lines, place-vertices, corpus 32, 33 | tested |
| 10.4 | `at`, `from … to`, `with .corner at`, `chop` | place-paths, place-arcs, dump-paths, corpus 37–39 | tested; what `at` and `from` do to lines and closed objects: manual (§2.19) |
| 11 | `{ }`; `[ ]`; local variables; interior labels; `with .A at` | place-blocks, block-*, dump-blocks, corpus 40–42 | tested |
| 12 | Style variables, defaults, `reset`; kept across pictures | expr-defaults, expr-variables, corpus 43 | tested |
| 13 | Numbers, variables, `.x .y .wid .ht .rad`, operators, functions, `sprintf` | expr-*, place-*, PicMathTest | tested |
| 14 | `define`, `$1`…`$32`, `undef`; macros across pictures | macro-args, macro-errors, macro-draw, macros, corpus 44 | tested |
| 15 | `copy`, `copy thru`, `print`, `command`, `sh` | see Commands above | tested; `command` differs |
| 16 | `for`, `if`, delimiters, strings in bodies | for-loops, if-else, body-* | tested |
| 17.1 | `.PS w h` | dump-ps-size, dump-ps-negative | tested |
| 17.2 | `.PF`, `.PY`, `.PS < file` | pictures, ps-include, ps-include-missing | tested; line numbers differ (dialect-notes) |
| 17.2, 17.5 | ms macros, `.vs` positioning, line filling | — | n/a |
| 17.3 | Lines starting with `.` | tex-and-dot-lines | differs: dropped with a warning |
| 17.4 | eqn in pictures | corpus 46 | geometry tested; typesetting n/a |
| 18 | TeX mode; `figname` | mf-figname, tex-and-dot-lines | see Drawing above |
| 19 | `plot` | plot | tested |
| 20 | Larger examples | corpus 47–50 | tested; 48 differs (decision 49, `tools/corpus-pending`) |
| 21.1 | Comments, backslash-newline, numbers, strings, names, balanced text | PicLexerTest, expr-numbers, tex-and-dot-lines | tested; backslash-newline is a blank: manual (§2.17) |
| 21.1 | `sprintf` not after `last`, an ordinal or `until` | expr-sprintf, copy-thru-errors | tested |
| 21.2 | `LABEL: ;` and `LABEL:` before a newline | place-labels | tested |
| 21.2 | `figname = MACRONAME`, reset each picture | mf-figname | tested |
| 21.2 | `xscaled`, `yscaled` are no keywords | expr-undefined | tested; manual (§2.20) |
| 21.2 | `with` paths; `with` a position | dump-blocks, place-paths, block-with | tested |
| 21.2 | `solid` does nothing | dump-attributes | tested |
| 21.2 | `ht`/`wid` on open objects size the heads | dump-head-size | tested |
| 21.2 | `north of A` but not `north A` or `A north` | place-corners | tested |
| 22, 23 | History, bibliography | — | n/a |
