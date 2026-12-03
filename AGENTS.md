# AGENTS.md

Notes for agents (and people) working in this repository.

## What this is

mppic is a GNU pic for MetaPost: an Oberon-2 program, built with the
Peaseblossom Oberon Compiler (`poc`), that reads pictures in the pic
language as groff 1.25's GNU pic does and writes MetaPost, in plain
MetaPost or MetaFun form, for ConTeXt (LMTX). It is run as a
preprocessor from make; the picture it writes is placed in a document
with `\useMPgraphic` or `\input`.

Read `docs/research/metapost-gpic.md` before writing code: it records
what pic is, what mppic must do, the risks, and why the choices were
made. The plan, phase by phase, is `PLAN.md`; each phase's state is
recorded there.

The user's decisions are in `PLAN.md`'s "Decisions" (2026-11-26). Do
not settle a new question silently. Raise it with the user, then
record the decision, dated, there.

## Status

As of 2026-11-28: Phases 1 to 4 done (the build, a program that finds
pictures, the groundwork, the lexer and a parser that reports syntax
errors as gpic does, the evaluation of expressions, variables and
`print`: `PicMath`, `PicExpr`, `PicEnv`, the primitive objects placed
one after another: `PicObjects`, the drivers' interface and the
geometry dump: `PicOutput`, `PicDump`, `--dump`, and the oracle:
`tools/groffdump`, `tools/dumpcmp`, `make oracle`), and Phase 5.1,
moving and joining (paths of segments, `at` and `with`, `chop`,
`same`, `cw`, `polygon`, arcs by their chord, arrowheads on arcs),
and Phase 5.2, positions and labels (corners, vertices, `nth` and
`last`, labels, `.ht .wid .rad`), and Phase 5.3, blocks (`[ ]`,
labels reached through them, `with .A` paths), and Phase 5.4,
attributes and scaling (dashes, dots, fill, `.PS wid ht`, and the
corpus compared picture by picture, with `tools/corpus-pending`),
and Phase 6.1, plain MetaPost (`PicMetaPost`, `--mpost`, `make
mpost`), and Phase 6.2, MetaFun, the default (`\startMPcode`,
`\startuseMPgraphic{figname}`, `textext`, `make context`, `make
images`), and Phase 6.3, text and colour (`PicColours`, `PicTroff`,
`--troff-text`), and Phase 7.1, `for` and `if` (bodies run as input,
`PicInput.PushBody`), and Phase 7.2, macros (expanded in
`PicParser.Lex`, `PicLexer.ReadArgs`, `PicLexer.Substitute`), and
Phase 7.3, files and commands (`copy`, `copy thru`, `sh`, `command`,
`plot`, `.PS <`, lines starting with `.` as tokens), and Phase 8.1,
shapes and lines (rounded boxes, `xslanted`, `yslanted`, `aligned`;
`PicOutput`'s `RoundedBox`, `PicObjects.SlantCorners`), and Phase
8.2, what was left (`left A`, `docs/features.md`: every feature of
`pic(1)` and `pic.pdf` with its test), and Phase 9.1, portability
(`make test` passes on FreeBSD, NetBSD and OpenBSD, in the VMs on
atla), and Phase 9.2, installing and documenting (`make install`,
`docs/user/mppic.md`, `docs/user/mppic.1`): version 1 is finished.
See PLAN.md's State.

## Reference material

| What | Where |
|---|---|
| The specification: `pic(1)` | `man 1 pic` (groff 1.25.0), source `/usr/local/sw/src/doctools/roff/groff/groff-1.25.0/src/preproc/pic/pic.1.man` |
| The specification: *Making Pictures With GNU PIC* | `/usr/local/sw/versions/groff/1.25.0/share/doc/groff-1.25.0/pdf/pic.pdf` (§21: lexical items and grammar) |
| troff's pic, for comparison: Kernighan, *PIC — A Graphics Language for Typesetting*, CSTR 116 (revised 1991) | `~/Reference/Document-Tools/troff/116.pdf`; where groff differs, see `GPIC-BUGS.md` §4 |
| Its source (GPLv3; examples for tests, read in place) | `/usr/local/sw/versions/groff/1.25.0/share/doc/groff-1.25.0/pic.ms` |
| The oracle: GNU pic and groff 1.25.0 | `/usr/local/sw/versions/groff/1.25.0/bin/{pic,groff}` (`/usr/bin/gpic` is 1.23.0: do not use it) |
| groff's pic tests (inputs only) | `/usr/local/sw/src/doctools/roff/groff/groff-1.25.0/src/preproc/pic/tests/` |
| dpic 2025.08.01, for comparison only | `/usr/local/sw/versions/dpic/2025.08.01/bin/dpic`, source `/usr/local/sw/src/doctools/dpic/dpic-2025.08.01/` |
| ConTeXt LMTX | `/usr/local/sw/versions/context/lmtx/tex/texmf-linux-64/bin/context`; MetaFun in `tex/context/base/mkxl/meta-*.mkxl`, `mlib-*.lmt` |
| Ropes, ArgParser | `~/Repos/Oberon/Ropes`, `~/Repos/Oberon/ArgParser` |
| A sibling project to copy conventions from | `~/Repos/Oberon/podoc` |

**groff's C++ source is not read** (decision 2). mppic is written from
`pic(1)` and `pic.pdf`; where they say nothing or are wrong, run
groff 1.25.0's `pic` or `groff -Z` as a black box and do what it does.
The tests in `src/preproc/pic/tests/` may be read for their pic input,
and dpic's source for MetaPost technique, but neither for pic's
semantics.

**GPL material stays out of the repository.** The examples in
`pic.ms` and groff's tests are GPLv3; tests read them from the groff
trees above at run time, and are skipped where those are missing.
mppic is BSD-3.

## The compiler

- **Use the installed `poc`**: `/usr/bin/poc`, version 0.15.0 (39d2137)
  as of 2026-11-26. Its libraries are in `/usr/lib/poc`, and libraries
  installed by the user in `~/.local/lib/poc/<triple>/{O2,OC}`. Check
  what the compiler accepts by running it, not by reading its source.
- **`~/Repos/Oberon/Peaseblossom` is reference only.** Read its
  `doc/users-guide.md`, `doc/developer/language-extensions.md`, its
  runtime (`rtl/`) and its `AGENTS.md` for conventions, but never
  modify, build or commit anything there. A poc bug found here is
  reported to the user, who records it in Peaseblossom's `PLAN.md`; do
  not work around it silently.
- **Target:** LLVM, `x86_64-redhat-linux-gnu` by default; Linux,
  FreeBSD, NetBSD and OpenBSD. Not VAX/VMS (decision 14). No C.
- **Size models:** under `-O2`, the default, `INTEGER` and `LONGINT` are
  16 and 32 bits; under `-OC` they are 32 and 64. Every module must
  compile and pass its tests under both. Index text with `LONGINT`.
  pic's numbers are `LONGREAL`.
- **A `NEW` that finds no memory** stops mppic with "heap exhausted"
  (trap 11), never leaving NIL: always since poc 0.16.0, which removed
  `-trap-heap-exhausted`.
- **Functions cannot return records or arrays** in poc; they come back
  through a `VAR` parameter.
- **Module names** must not collide with poc's runtime modules or
  other libraries: Oberon has one global module namespace. mppic's
  modules are prefixed `Pic`; the main module is `mppic`.

## Libraries

| Library | Use | Notes |
|---|---|---|
| Ropes | all strings: tokens, macro bodies, saved `for`/`if` bodies, labels, output | immutable, byte-oriented |
| ArgParser | the command line | ends with status 2 on a bad option, as gpic |

Both must be installed under both models in `~/.local/lib/poc`
(`POCLIBDIR`), and are used from there, not vendored (decision 15). A
missing one is installed from its checkout under `~/Repos/Oberon`:
`make -f pocGNUmakefile install` in `ArgParser` and in `Ropes`. A
library records the poc that built it, and another poc refuses it:
rebuild and reinstall both after upgrading poc. `make` checks for them
and names the one that is missing or out of date.

## Building and testing

- `make` builds `mppic` under `-O2` and `-OC` in `build/O2` and
  `build/OC`. `make install` installs the one built under `MODEL`
  (`OC` by default) in `$(PREFIX)/bin` (`~/.local` by default), with
  `docs/user/mppic.1` and the documentation (`LICENSE`,
  `docs/user/mppic.md`, `docs/dialect-notes.md`) in `share/man/man1`
  and `share/doc/mppic`; `DESTDIR`, `BINDIR`, `MANDIR` and `DOCDIR`
  are honoured. `make uninstall` removes them. The user's guide and
  the manual page are kept with the options (`--help`) and the
  output forms; lint the page with `mandoc -T lint`.
- `make test` runs the unit tests (`test/<Name>Test.Mod`, printing
  `ok   - ` and `FAIL - ` lines, compared with `<Name>Test.expected`)
  and the case tests (`tools/runcases`: `test/cases/<name>.pic` with
  optional `<name>.args`, run with `--metafun`, `--mpost` or `--dump`
  for each expected `<name>.mf`, `.mp` or `.dump` beside it, with
  `<name>.errors` and `<name>.status`; a `stdin-` case is read from
  standard input), under both models. It needs neither groff nor
  ConTeXt. `make` first runs `tools/checklibs`, which names a library
  that is missing or was built by another poc.
- `make corpus-syntax` (where groff 1.25.0 and its sources are
  installed) runs `tools/syntaxpass` over the GPL corpus, read in
  place: `pic.ms` and the pictures in groff's pic test scripts. It
  checks that every message mppic writes is one that groff's pic
  writes too. It is skipped, with a message, where groff is missing.
- `make oracle` (where groff 1.25.0 is installed) makes geometry dumps
  from groff's drawing (`tools/groffdump`) and compares them with
  mppic's within a tolerance (`tools/dumpcmp`, decision 17), over each
  case with a `.dump`, which must match, and the GPL corpus read in
  place, picture by picture (each run after the pictures before it
  in its input, so that their macros are defined, decision 44), where
  every picture must match except
  those listed, with their phase, in `tools/corpus-pending`
  (decision 30): an unlisted difference fails, and so does a listed
  picture that matches. A new `.dump` is
  mppic's output, checked with `make oracle` before it is committed;
  where mppic must differ, the case goes in `docs/dialect-notes.md`
  and has a `<name>.differs` beside it saying why, and `make oracle`
  then requires it to differ (decision 31).
- `make mpost` (where `mpost` is installed) runs MetaPost on each
  case's `.mp` (`tools/mpostcheck`) and checks that it runs without
  error. It is skipped, with a message, where there is no `mpost`.
- `make context` (where ConTeXt is installed) typesets each case's
  `.mf` with ConTeXt (`tools/contextcheck`) and checks that it runs
  without error. It is skipped, with a message, where there is no
  `context`.
- `make images` (where ConTeXt, `mpost`, `pdftoppm` and ImageMagick's
  `magick` are installed) draws each picture in `test/images` with
  ConTeXt and with `mpost`, at 100 dpi in grey, and compares each
  image with the PNG committed beside it (`tools/imagecheck`,
  decision 39): the same size, and a normalised RMSE of at most 0.02.
  A new image is left in `build/images` to be checked by eye. It is
  skipped, with a message, where a tool is missing.

## Exit statuses and halt codes

As gpic: 0 on success, 1 for an error in a picture, 2 for a bad
command line, and 3 for a fatal error, such as a file that cannot be
opened (groff 1.25 does this, though pic(1) lists only 0, 1 and 2).
Messages are written as gpic writes them: `mppic:file:line: error:
message`, or `warning:`, on standard error; `mppic: ...` where there
is no file.

`HALT` and `ASSERT` are for what should never happen. mppic is an
application, so its codes start at 100, as in the other Oberon
projects: the runtime uses 10..20 and the po* libraries 61..99. The
codes in use, and how `HALT` and `ASSERT` report them, are in
`docs/developer/halt-codes.md`; list each new code there.

## Conventions

- **Claim only what has been verified.** Say in PLAN.md's State what
  was run and what passed, with the date.
- **Commit only when asked.** When a phase is done and its tests
  pass, stop and ask the user whether to commit (the user's rule,
  2026-11-26).
- **Commit on `devel`**, not `main`. Before committing, check the
  branch and bring `devel` up to date with `main`.
- **Temporary files** go under `/usr/local/sw/tmp`, in a directory per
  session, never `/tmp` (a RAM disk on this machine). Delete it when
  done. Large runs (ConTeXt, whole-corpus comparisons) are capped with
  `systemd-run --user --scope -q -p MemoryMax=... -p MemorySwapMax=0`.
- **Portable:** Linux and the BSDs. GNU make is the build tool; shell
  scripts are POSIX `sh`.
- **Match groff 1.25's pic**, not a reading of its manual alone: when
  `pic.pdf` is silent or wrong, run groff and do what it does, and
  record the case, with the test that pins it, in
  `docs/dialect-notes.md` (decision 5).
- **Keep `GPIC-BUGS.md` up to date.** It lists groff's bugs, where the
  manuals and groff disagree, and groff's oddities. Add each one as it
  is found, in the same change as its dialect note, with the test that
  pins it, and say whether mppic copies it or differs. Check new
  behaviour against CSTR 116 too, and list where groff differs from
  troff's pic in its §4; mppic still follows groff.
- **Formatting is type-safe** (decision 4): numbers are written with
  `PicFormat`'s procedures. C format strings appear only in pic's own
  `sprintf`, which is parsed and sent to them.
- **The grammar** as mppic resolves it is kept in `docs/grammar.md`
  (decision 16); change it with the parser.
- **Scope:** add a feature when GNU pic has it or the plan schedules
  it. Everything else goes to PLAN.md's "Later".
- **Style:** as the other Oberon projects under `~/Repos/Oberon`: one
  module per file, `src/<Module>.Mod`, exported procedures commented.
