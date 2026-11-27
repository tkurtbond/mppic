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

These are decision 10 (PLAN.md).

- **A file with no `.PS` line is one picture**, if it has anything but
  blanks in it; gpic copies such a file through unchanged. A file of
  blank lines is copied through. (`whole-file`, `blank-file`,
  `multi-file`)
- **In a picture, a line starting with `\` is TeX** and is passed
  through as it is; gpic, in its TeX mode, passes it through with `%`
  added. (`tex-and-dot-lines`)
- **In a picture, a line starting with `.` is dropped with a
  warning**, `line starting with '.' in a picture ignored`; gpic, in
  its TeX mode, gives a syntax error and abandons the picture.
  (`tex-and-dot-lines`)
- **gpic's options that only change its TeX output** are ignored:
  `-c` and `-z` with a warning, and `-t`, `-n`, `-D` and `-T dev`
  silently. (`ignored-options`)
