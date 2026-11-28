# mppic: GNU pic for MetaPost

mppic reads pictures in the pic language, as GNU pic in groff 1.25
has it, and writes MetaPost for ConTeXt: MetaFun by default, or plain
MetaPost. It is written in Oberon-2 and built with poc, the
Peaseblossom Oberon Compiler.

The user's guide is [docs/user/mppic.md](docs/user/mppic.md), with
make rules for a ConTeXt document, and the manual page
[docs/user/mppic.1](docs/user/mppic.1). Where mppic follows groff
beyond its manuals, and where it differs, is in
[docs/dialect-notes.md](docs/dialect-notes.md); [PLAN.md](PLAN.md)
records how it was built, and
[docs/research/metapost-gpic.md](docs/research/metapost-gpic.md) why.

## Building

mppic needs poc and two libraries installed for it under both size
models in `~/.local/lib/poc`: Ropes and ArgParser
(`make -f pocGNUmakefile install` in each of their checkouts).

```sh
make          # build/O2/mppic and build/OC/mppic
make test     # the unit and case tests, under both
make install  # build/OC/mppic, its manual page and guide, in ~/.local
make uninstall
make clean
```

`make install` takes `PREFIX` (`~/.local` by default), `BINDIR`,
`MANDIR`, `DOCDIR`, `DESTDIR`, and `MODEL` (`OC` by default, or `O2`).

## Using

```sh
mppic [options] [file ...]
```

mppic reads each file (or standard input) and translates each picture
between `.PS` and `.PE` (or `.PF` or `.PY`); a file with no `.PS` is
one picture. Other lines are copied through.

| Option | |
|---|---|
| `--metafun` | MetaFun for ConTeXt (the default) |
| `--mpost` | plain MetaPost |
| `--dump` | a geometry dump, for the tests |
| `--troff-text` | translate troff escapes in text |
| `-o file` | write to file, not standard output |
| `-S`, `-U` | safer mode (the default: `sh` is ignored), unsafe mode |
| `-C` | `.PS` and `.PE` may be followed by any character |
| `-v`, `--version`; `--help` | |

`-t`, `-n`, `-D` and `-T dev` are accepted for gpic's sake and
ignored; `-c` and `-z` are ignored with a warning.

### Colours

pic's colours are X11's, as groff knows them (`grey`, `slategrey`,
`grey50`). Plain MetaPost output writes them as numbers. MetaFun
output writes their names, which ConTeXt knows only after

```tex
\usecolors[x11]
```

in the document's setup. A name groff does not know is drawn black.

### Text

pic's strings are set by TeX, as they are. troff's escapes in them,
such as `\fB` and `\(em`, are translated only under `--troff-text`:

| troff | TeX |
|---|---|
| `\fB`, `\fI`, `\f(BI`, `\fR`, `\fP` | bold, italic, bold italic, roman, the font before |
| `\f(CW`, `\f[HB]`, `\f[TI]` … | typewriter, sans serif, serif, in a style |
| `\s+2`, `\s8`, `\s[12]`, `\s0` | a size relative to the body font (10 is the body font) |
| `\(em`, `\(*a`, `\['e]`, `\C'co'` … | the character: dashes, quotes, maths, Greek, accented letters |
| `\e`, `\-`, `\ `, `\0`, `\^`, `\&` | `\`, a minus, spaces, nothing |

Each string starts in the document's font and size. What TeX cannot
follow, such as `\h` or `\v`, is warned of and dropped. TeX's own
special characters (`# $ % & _ { } ~ ^ \`) are printed, as troff
prints them.

## Licence

BSD 3-Clause; see [LICENSE](LICENSE).
