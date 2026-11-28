# mppic

mppic reads pictures in the pic language, as GNU pic in groff 1.25
reads them, and writes them in MetaPost: MetaFun for ConTeXt (LMTX),
by default, or plain MetaPost. A picture written for groff draws the
same in a ConTeXt document, so that a document set by both, or moved
from one to the other, can keep its pictures.

It is run as a preprocessor, from make, as gpic is run before troff:
it reads a file, translates each picture in it, and copies the rest.
The document then reads what it writes, with `\input`, or places a
graphic it defines with `\useMPgraphic`.

## What it needs

To build it:

- the Peaseblossom Oberon Compiler, `poc`;
- the poc libraries Ropes and ArgParser, installed under both size
  models in `~/.local/lib/poc` (`make -f pocGNUmakefile install` in
  each of their checkouts);
- GNU make (`gmake` on the BSDs).

It builds and passes its tests on Linux, FreeBSD, NetBSD and OpenBSD,
on x86-64, i386 and arm64.

To use what it writes:

- **MetaFun:** ConTeXt LMTX.
- **Plain MetaPost:** `mpost`, from TeX Live or ConTeXt.

It needs neither groff nor troff.

## Building and installing

```sh
make                 # build/O2/mppic and build/OC/mppic
make test            # the unit and case tests, under both
make install         # in ~/.local
make uninstall
```

`make install` installs the mppic built under `MODEL`, `OC` by
default, in `$(PREFIX)/bin`, its manual page in
`$(PREFIX)/share/man/man1`, and this guide, the dialect notes and the
licence in `$(PREFIX)/share/doc/mppic`. `PREFIX` is `~/.local` by
default; `BINDIR`, `MANDIR` and `DOCDIR` may be set on their own, and
`DESTDIR` is put before each, for a package:

```sh
make install PREFIX=/usr/local
make install PREFIX=/usr DESTDIR=/tmp/stage
```

## Running it

```sh
mppic [options] [file ...]
```

mppic reads each file in turn, or the standard input where there is
none or the file is `-`, and writes to the standard output, or to the
file given with `-o`.

A picture starts with a line `.PS` and ends with `.PE`, `.PF` or
`.PY`; each is translated, and the lines between pictures are copied through
as they are. A file with no `.PS` line in it is one picture, so a
file can hold just pic. `.PS` may be followed by a width and a height
(`.PS 3` or `.PS 3 2`, in inches), to which the picture is scaled, or
by `<` and a file name, which reads that file in its place.

| Option | |
|---|---|
| `--metafun` | write MetaFun, for ConTeXt (the default) |
| `--mpost` | write plain MetaPost |
| `--dump` | write a geometry dump, as the tests use |
| `--troff-text` | translate troff's escapes in text (see Text) |
| `-o file` | write to `file`, not the standard output |
| `-S` | safer mode: `sh` commands are ignored (the default) |
| `-U` | unsafe mode: `sh` commands are run; `-S` wins |
| `-C` | `.PS` and `.PE` may be followed by any character |
| `-v`, `--version` | show the version and stop |
| `--help` | show the options and stop |

`-t`, `-n`, `-D` and `-T dev` are accepted for gpic's sake and
ignored, so that a command line written for gpic runs; `-c` and `-z`,
which change only gpic's TeX output, are ignored with a warning, and
gpic's obsolete `-x` and `-p` with gpic's own warning.

Messages are written to the standard error as gpic writes them:

```
mppic:fig.pic:3: error: syntax error before 'bogus'
mppic:fig.pic:3: error: giving up on this picture
```

A picture with an error is given up on, as gpic gives it up, and the
rest of the input is still translated.

### Exit status

| Status | |
|---|---|
| 0 | success |
| 1 | an error in a picture |
| 2 | a bad command line |
| 3 | a fatal error, such as a file that cannot be opened |

## What it writes

### MetaFun, for ConTeXt

Each picture is a block of MetaFun. A picture is drawn where it is:

```tex
\startMPcode
...
\stopMPcode
```

A picture that sets `figname` is defined, not drawn, under that name,
and the document places it, as often as it likes:

```pic
.PS
figname = flow
box "in"; arrow; box "out"
.PE
```

```tex
\startuseMPgraphic{flow}
...
\stopuseMPgraphic
```

```tex
\startplacefigure[title={The flow}]
  \useMPgraphic{flow}
\stopplacefigure
```

Text is set by ConTeXt in the document's font and size, with
`textext`, and the strings stacked in an object are a line apart: the
line height where the graphic is drawn, `LineHeight`, unless the
document sets `mppicbaselineskip`.

### Plain MetaPost

Under `--mpost` each picture is a figure, `beginfig(n)` … `endfig`,
numbered from 1 over all the input; the lines between pictures are
copied, so a file can set MetaPost's own variables before its first
picture; and `end` is written after the last. Text is set with `btex`
… `etex`, and stacked strings are `mppicbaselineskip` apart, 12bp
unless it is set.

```pic
outputtemplate := "%j-%c.mps";
prologues := 3;
.PS
box "A"; arrow; circle "B"
.PE
```

```sh
mppic --mpost -o pics.mp pics.pic
mpost pics.mp                # pics-1.mps
```

### Variables the document may set

Both forms set these only if they are unknown, so that a document, or
the lines before a picture, may set them first:

| Variable | Default | |
|---|---|---|
| `mppiclinewidth` | `0.4pt` | the width of a line whose thickness is not given (groff's at 10pt) |
| `mppicbaselineskip` | `LineHeight` (MetaFun), `12bp` (MetaPost) | the distance between an object's stacked strings, and the step of `above` and `below` |

A `linethick` or `thickness` that is given is used, in points.

In MetaFun, for instance, at the start of a document:

```tex
\startMPinitializations
  mppiclinewidth := 0.6pt;
\stopMPinitializations
```

### Colours

pic's colours are X11's, as groff knows them (`grey`, `slategrey`,
`grey50`). Plain MetaPost writes them as numbers. MetaFun writes their
names, which ConTeXt knows only after

```tex
\usecolors[x11]
```

in the document's setup. Under MetaFun a colour ConTeXt knows is
drawn though groff may not know it, such as `gray` and ConTeXt's own
colours; a name neither knows is drawn black.

### Text

pic's strings are set by TeX as they are, so they may hold TeX:
`"$x^2$"`, `"{\bf bold}"`; a `%`, `#` or `&` to be printed must be
written as TeX wants it, `\%`.

A picture written for troff has troff's escapes in its text instead.
Under `--troff-text` they are translated, and TeX's special
characters (`# $ % & _ { } ~ ^ \`) are printed as troff prints them:

| troff | TeX |
|---|---|
| `\fB`, `\fI`, `\f(BI`, `\fR`, `\fP` | bold, italic, bold italic, roman, the font before |
| `\f(CW`, `\f[HB]`, `\f[TI]` … | typewriter, sans serif, serif, in a style |
| `\s+2`, `\s8`, `\s[12]`, `\s0` | a size relative to the body font (10 is the body font) |
| `\(em`, `\(*a`, `\['e]`, `\C'co'` … | the character: dashes, quotes, maths, Greek, accented letters |
| `\e`, `\-`, `\ `, `\0`, `\^`, `\&` | `\`, a minus, spaces, nothing |

Each string starts in the document's font and size. What TeX cannot
follow, such as `\h` or `\v`, is warned of and dropped.

### The picture's size

Placement, sizes, `.PS` scaling and `scale` are groff's, to a
tolerance the tests check against groff's own drawing. The figure's
bounding box is MetaPost's, around all it draws, labels and pens
included, so its size can differ a little from the one groff gives.

## Make rules for a ConTeXt document

Keep each picture in a file of its own, `fig-NAME.pic`, have make
translate it into `fig-NAME.tex`, and read that in the document:

```make
MPPIC ?= mppic
CONTEXT ?= context
FIGURES := $(patsubst %.pic,%.tex,$(wildcard fig-*.pic))

.DELETE_ON_ERROR:

report.pdf: report.tex $(FIGURES)
	$(CONTEXT) --batchmode report.tex

%.tex: %.pic
	$(MPPIC) -o $@ $<
```

```tex
\usecolors[x11]
\starttext
A picture drawn here:

\input fig-circles

and one defined (it sets figname = boxes) and placed:

\input fig-boxes
\startplacefigure[title={Boxes}]
  \useMPgraphic{boxes}
\stopplacefigure
\stoptext
```

mppic writes its output even when a picture has an error, and ends
with status 1; `.DELETE_ON_ERROR:` has make remove that output, so
that the next run tries again.

A whole document may go through mppic too, as a troff document goes
through gpic: its pictures between `.PS` and `.PE`, its other lines
copied.

```make
report.tex: report.mkpic
	$(MPPIC) -o $@ $<
```

## Where it differs from gpic

mppic does what groff 1.25's pic does, run as a black box, where its
manuals are silent; the cases are in `dialect-notes.md`, installed
beside this guide. It differs on purpose in these, among others; the
dialect notes list them all.

- **It writes MetaPost, not troff.** A line starting with `.` in a
  picture, which gpic passes to troff, is dropped with a warning, and
  `command`'s text is written as a MetaPost comment.
- **A file with no `.PS` line is one picture**; gpic copies it
  through unchanged.
- **A picture is drawn where it is**, unless it has a `figname`; gpic,
  writing TeX, stores every picture and the document places it.
- **gpic's options for its output formats** (`-t`, `-n`, `-c`, `-z`)
  are ignored.
- **A dashed or dotted spline is dashed or dotted**, as `pic.pdf`
  says; gpic, writing troff, draws it solid.
- **A slanted box counts in the picture's size by its slanted
  corners**; gpic counts the upright box, and can cut a slant off.
- **Where gpic crashes, runs away or writes NaN**, mppic does not:
  `.v` of a position, a vertex out of range, `chop` on a polygon,
  `copy thru` data at the end of a file with no new line, `copy thru`
  in a `for` body.
- **Each picture is read on its own**: after an error, gpic can carry
  a token or an unclosed body into the next picture; mppic does not.
- **Under `--troff-text`, each string starts in the document's font
  and size**; troff carries a change in one string on to the next.

## Limits

- Text is measured by pic's rules, not by ConTeXt: a box is as big as
  pic makes it, whatever its text.
- Objects are drawn, not named: the document's own MetaFun cannot
  refer to a box in a picture.
- There is no ConTeXt module that runs mppic from inside the document
  yet; it is run from make.
