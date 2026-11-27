# mppic: GNU pic for MetaPost

mppic reads pictures in the pic language, as GNU pic in groff 1.25
has it, and writes MetaPost for ConTeXt: MetaFun by default, or plain
MetaPost. It is written in Oberon-2 and built with poc, the
Peaseblossom Oberon Compiler.

It is being written: see [PLAN.md](PLAN.md) for what is done and what
is next, and [docs/research/metapost-gpic.md](docs/research/metapost-gpic.md)
for why.

## Building

mppic needs poc and two libraries installed for it under both size
models in `~/.local/lib/poc`: Ropes and ArgParser
(`make -f pocGNUmakefile install` in each of their checkouts).

```sh
make          # build/O2/mppic and build/OC/mppic
make test     # the unit and case tests, under both
make clean
```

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

## Licence

BSD 3-Clause; see [LICENSE](LICENSE).
