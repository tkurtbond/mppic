# The grammar, as mppic resolves it

This is `pic.pdf` §21.2, the grammar of GNU pic, with each of its
ambiguities settled as groff 1.25.0's pic settles them (decision 16).
`src/PicParser.Mod` follows it, and the two are changed together.
Each point below was checked by running `pic -t` as a black box on a
probe and comparing its messages with mppic's (decision 2). Where a
point is pinned by a case test, the test is named:
`test/cases/<name>`.

The tokens are PicLexer's (`pic.pdf` §21.1). `TEXT` is a string or
`sprintf("format", expr, ...)`, and `STRING` a string alone (a file
name, or the word after `until`: `sprintf` there is a syntax error
before it, as in gpic, `copy-thru-errors`); `LABEL` is a name with a capital
first letter, and `VARIABLE` any other name. `{ x }` means x any
number of times, `[ x ]` means x at most once, and `|` separates
choices.

## Pictures and statements

```
picture    = statements EOF .
statements = { separator } [ command { separator { separator } command } ] { separator } .
separator  = ";" | NEWLINE .
```

Each command must be followed by `;`, a new line, the bracket that
closes its block, or the end of the picture. The exceptions are a
`{...}` block, `define` and `undef`, which need nothing after them:
`define m {box} box` is two statements. The statements of a
`{...}` or `[...]` block must hold at least one command: `{}`, `{;}`
and `[` with only new lines before `]` are syntax errors before the
closing bracket. (`syntax-empty-blocks`)

```
command  = primitive attributes
         | "plot" expr [ TEXT ] attributes
         | TEXT attributes
         | "[" statements "]" attributes
         | "{" statements "}"
         | VARIABLE ( "=" | ":=" ) any-expr
         | LABEL ":" { separator } ( position | command )
         | "up" | "down" | "left" | "right"
         | ( "print" | "command" ) args
         | "sh" BODY
         | "copy" ( STRING [ thru ] | thru )
         | TROFFLINE
         | "for" VARIABLE "=" expr "to" expr [ "by" [ "*" ] expr ] "do" BODY
         | "if" any-expr "then" BODY [ "else" BODY ]
         | "reset" [ VARIABLE { [ "," ] VARIABLE } ]
         | "define" NAME BODY
         | "undef" NAME
         | "figname" "=" NAME .
primitive = "box" | "circle" | "ellipse" | "polygon" | "arc" | "line"
          | "arrow" | "spline" | "move" .
args      = ( TEXT | item ) { TEXT | item } .
thru      = "thru" ( BODY | MACRO ) [ "until" STRING ] .
```

- **After `LABEL :`**, separators may come before the position or
  command. A position is taken when the next token starts an
  expression. The exceptions are a `VARIABLE` before `=` or `:=`, a
  `LABEL` before `:`, and `left` or `right` not before `of`, a
  `LABEL`, an `ORDINAL`, `last` or `` ` ``: each of these starts a
  command. (`place-sides`)
- **The arguments of `print` and `command`** are `TEXT` or `item`,
  each an `expr`, not an `any-expr`. So `print 1 && "a"=="b"` is a
  syntax error before `"a"`, but `print ("a"=="a")` is not. `left`
  and `right` always start an argument, as `left of ...` or `left A`.
  (`syntax-errors`)
- **`copy` with neither a file nor `thru`** is a syntax error before
  the token after it.
- **`copy STRING`** puts the file's text in as input after the token that
  follows the command. **`copy` with `thru`** puts each line of its
  data in its body, which is run as input after that token, and reads
  the next line once that has been read; with no file, the data is the
  picture's lines after that token. (dialect-notes.md, "Files and
  commands")
- **`TROFFLINE`** is a line that starts with `.`: the lexer makes it a
  token wherever such a line comes, even after a `\` that continues
  the line before. As a command it is dropped with a warning; anywhere
  else it is a syntax error.

## Bodies

A `BODY` is read by the lexer, not parsed; groff parses it only when
it runs it. It starts at the first character
after the keyword that is not a blank. That character is its
delimiter: `{`, which `}` closes with the braces inside balanced, or
any other character, which closes itself.

- **Strings are skipped whole** inside a body, so a delimiter inside a
  string does not close it: `if 1 then X box "aXb" X`. The exception
  is a body whose delimiter is `"`, which the next `"` closes:
  `for i = 1 to 2 do "a" at 0,0` is a syntax error before `at`.
  (`body-string`, `body-quote`)
- **No delimiter** (a new line or the end of the picture after `sh`,
  say) is `missing delimiter`, then a syntax error before the
  keyword. (`body-none`)
- **No closing delimiter** before the end of the picture is
  `missing closing delimiter`. After `then`, `else`, `do` or `sh` a
  syntax error follows it, before the body as written. After
  `define`, nothing more is reported, the macro is not defined, and
  the next picture is read as usual. (`body-then`, `body-define`)
- **`copy ... thru NAME`**, where NAME is a defined macro, takes the
  macro; anything else is a body.
- **The body of `if` or `for` is run as input** that follows the token
  after the command: the chosen body of an `if` once, a `for` loop's
  on each pass, each with a new line added. Its tokens join the
  statements around it, so the command must be followed by a
  separator, and a body may close or open a `[ ]` or `{ }`. A body
  that closes the `[ ]` its loop began in ends the loop, with
  `body of 'for' terminated enclosing block`. (`body-errors`,
  `body-splice`, `for-block`; dialect-notes.md, "`for` and `if`")

## Macros

```
NAME = VARIABLE | LABEL .
use  = NAME [ "(" ARG { "," ARG } ")" ] .   (* the "(" right after NAME *)
```

- **A macro is defined when its `define` is parsed**, and stays
  defined in the pictures after it until `undef`. A name that is a
  macro is a use of it wherever it is met, except right after
  `define` and `undef`.
- **A use is expanded in the lexer**, before the parser sees it:
  wherever a token is read, also as the token read ahead, in an
  expression, as a label or a `for` loop's variable, but not inside a
  string. Its text, with its arguments put in if a `(` follows its
  name at once, is read in its place, with no new line added (unlike
  the body of `if` or `for`). Its tokens join the statements around
  it, so `define m {print 1+}` then `m; 2` is a syntax error before
  `;`. `define m {...} m` on one line defines `m` and uses it.
  (`macro-args`, `macro-errors`, `macro-draw`; dialect-notes.md,
  "Macros")
- **An ARG is text**, not tokens: what lies between the `(` and the
  matching `)`, split at each `,` outside parentheses and strings. It
  may run on past the end of the macro's text it began in.
- **`define` or `undef` without a name** (a number, a string, a new
  line, `;` or the end of the picture after it) is reported as
  `can only define variable or placename` at the line of the bad
  token. It is not a syntax error, and nothing is given up: the
  keyword and the bad token are dropped, no body is read, and the
  picture goes on. `define 3 box wid` is a syntax error before the
  new line, and `define 3 {box}` runs `{box}` as a block. (`macros`)

## Attributes

```
attributes = { attribute } .
attribute  = ( "ht" | "wid" | "rad" | "diam" | "thick"
             | "xslanted" | "yslanted" ) expr
           | ( "up" | "down" | "left" | "right"
             | "dotted" | "dashed" | "chop" | "fill" ) [ expr ]
           | ( "from" | "to" | "at" ) position
           | "with" with-what
           | "by" expr-pair
           | "then" | "invis" | "solid" | "same" | "cw" | "ccw"
           | "ljust" | "rjust" | "above" | "below" | "aligned"
           | "->" | "<-" | "<->"
           | ( "color" | "outline" | "shaded" ) TEXT
           | TEXT
           | expr .
with-what  = path [ [ "of" ] label-ref { ( "+" | "-" ) expr-pair } ]
           | "." LABEL { "." LABEL } [ suffix ]
           | ( "left" | "right" )
           | "(" path "," path ")"
           | position .
path       = "." LABEL { "." LABEL } [ suffix ] | CORNER
           | ( ".v" | ".mid" ) ref | ( "upper" | "lower" ) ( "left" | "right" )
           | "left" | "right" .
```

- **Attributes come in any order**, any number of times. A bare expr
  is one too: groff takes it as the size along the direction of
  motion.
- **`left of` and `right of` in an attribute start an expr.**
  `line left of A.x` is `line` with the attribute `(left of A).x`.
  `line left of A` is a syntax error before the new line: a place
  alone is not an expr. Any other `left` or `right` is the direction
  attribute, with an optional expr after it.
- **`with`**: a corner, `.v`, `.mid`, `upper` or `lower` starts a
  path. When `of` or a label follows the path, the whole is a place.
  `with left of A` and `with left A` are positions, and `with left`
  is a path. `(`
  followed by a corner or `.` is the pair of paths `(path, path)`.
  Anything else is a position.
- **`.v expr` and `.mid expr`** may give the expr as `` `expr' ``.
- **`with .A ...`** names a place in a block: its labels, then a
  corner (`.ne`, `.start`, `.c`, `upper left` after a space). After a
  dot, `upper` is a syntax error before `upper`. `.v` and `.mid` are
  a syntax error: before the token after their expr in `with .A.v 1`,
  and before `.v` in the pair `(.A.v 1, ...)`. The path is looked up
  when the statement is reduced, after its terminator is read
  (dialect-notes, "`with` a place in a block").

## Expressions

From the loosest to the tightest:

| Level | Operators | Associates |
|---|---|---|
| or | `\|\|` | left |
| and | `&&` | left |
| equality | `==` `!=` | left |
| relation | `<` `>` `<=` `>=` | left |
| additive | `+` `-` | left |
| multiplicative | `*` `/` `%` | left |
| unary | `-` `!` | prefix |
| power | `^` | right |
| primary | | |

`^` binds tighter than unary minus: `-2^2` is −4. Its right operand
is a unary: `2^-1` is 0.5.

```
primary = NUMBER | VARIABLE
        | "(" ... ")"
        | func1 "(" any-expr ")" | func2 "(" any-expr "," any-expr ")"
        | "rand" "(" [ any-expr ] ")"
        | TEXT ( "==" | "!=" ) TEXT            (in an any-expr only)
        | place [ ".x" | ".y" | ".ht" | ".wid" | ".rad" ] .
func1   = "sin" | "cos" | "log" | "exp" | "sqrt" | "int" | "srand" .
func2   = "atan2" | "max" | "min" .
```

A place alone is a position, not an expr. Where only an expr can be
(an attribute's argument, `print`'s, the bounds of `for`), it is a
syntax error before the token after it.

### The contexts

What an expression may turn out to be depends on where it is. The
parser carries a set of three flags down the leftmost operand of each
operator, and clears them for the other operands:

- **P: a position may be here.** A place alone, or `(position)`, is
  then a position, and an operator after a position ends the
  expression. In P, `<` after an expr does not compare. It is left to
  start `expr < position , position >`.
- **A: an any-expr.** `TEXT == TEXT` and `TEXT != TEXT` may be a
  primary. They may be an operand of `!`, `==`, `!=`, `&&` and `||`
  too, but not of arithmetic.
- **Q: an expr-pair may be here** (after `by`, and after `+` or `-`
  following a position). `(expr, expr)` is then a pair.

An `any-expr` (`pic.pdf`'s term) is wanted after `if`, after `=` and
`:=`, in a function's arguments, between `` ` `` and `'th`, and in
parentheses. An `expr` is wanted everywhere else.

### Positions

```
item     = any-expr(P)
           [ "," expr
           | "between" position "and" position
           | "of" "the" "way" "between" position "and" position
           | "<" position "," position ">" ]
           { ( "+" | "-" ) expr-pair } .      (the last only after a position)
position = item .                             (which must be a position)
expr-pair = expr "," expr | "(" expr "," expr ")" .
```

- **`(x, y)` against `(expr)`.** In parentheses where P holds, the
  inside is an item: a position, an any-expr, or a pair of positions
  `(A, B)`, which takes the x of the first and the y of the second.
  `(1, 2)` is an item with a comma, so a position. Where P does not
  hold, the inside is an any-expr, or, under Q, an expr-pair.
- **`between ... and` against `&&`.** `and` is a keyword and `&&` an
  operator, so they never meet. Only `and` follows `between`.
- **A fraction before `of the way between`, `between` and `<`** is
  an expr. With P, `<` belongs to the position, not to a comparison:
  `1/3 < A, B >`.

### Places

```
place     = label-ref [ suffix ]
          | CORNER [ "of" ] label-ref
          | ( ".v" | ".mid" ) ref "of" label-ref
          | ( "upper" | "lower" ) ( "left" | "right" ) [ "of" ] label-ref
          | ( "left" | "right" ) [ "of" ] label-ref
          | ( "north" | "south" | "east" | "west" | "top" | "bottom"
            | "start" | "end" | "center" ) "of" label-ref
          | "Here" .
label-ref = ( LABEL | [ ORDINAL | "`" any-expr "'th" ] [ "last" ] object-type )
            { "." LABEL } .
object-type = primitive | TEXT | "[" "]" .
suffix    = CORNER | ( ".v" | ".mid" ) ref | ( "upper" | "lower" ) ( "left" | "right" )
          | ( "north" | "south" | "east" | "west" | "top" | "bottom"
            | "start" | "end" | "center" | "left" | "right" ) (* before "of" *) .
ref       = expr | "`" expr "'" .
```

- **`.LABEL` after a label-ref** is a label in the block it names,
  looked up before the token after it is read; `B.A.C` looks in the
  block `B.A`. (`block-places`, `block-errors`)
- **Ordinals:** `1st`, `2nd`, `3rd` and `4th`... are ORDINAL tokens.
  `` `expr'th `` is an ordinal from an expression. Each may be
  followed by `last`: `2nd last box`.
- **`left` and `right` in an expression or a position** always start
  a place, `left of A` or `left A` (before a label, an ordinal, `last`
  or `` ` ``, but not `Here`), whatever follows them. So `x = left`,
  `print A left` and `box at left` are syntax errors before the token
  after `left`. (`syntax-errors`, `place-sides`)
- **A corner word before `of`, after a label-ref** (DWB's `A north
  of`) is the label's corner, and the `of` is then a syntax error:
  `print A north of A` prints `A.n`, then fails before `of`, as in
  gpic. After a dotted corner it is not: `A.n north of A` is two
  places. (`syntax-errors`)
- **`.x`, `.y`, `.ht`, `.wid` and `.rad`** after a place make a
  scalar primary. `A.x` is a number, and `A.x, A.y` a position.
- **`upper left` and the like** are a suffix written without a dot,
  `last box upper left`. After a dot the lexer takes the longest
  corner word, so `last box.upper left` is a syntax error before
  `upper`, and `.lower right` is `.l`, then the variable `ower`.
  (`place-corners`, `lex-lookahead`)
- **A corner of a position label** is the position, and so are its
  `.v` and `.mid` in mppic (groff crashes on them: dialect-notes).
  `.v` and `.mid` take a ref: `.v 2 of A`, `A.v 2`. (`place-labels`,
  `place-vertices`)

## Errors

The first syntax error is reported, and the picture is given up:

```
mppic:file:line: error: syntax error before 'X'
mppic:file:line: error: syntax error before newline
mppic:file:line: error: syntax error at end of picture
mppic:file:line: error: giving up on this picture
```

- **X is the token as written in the picture**, except `:=`, which
  gpic shows as `':'`. (`syntax-errors`)
- **The line is the line of the token** the error is before, except
  that `north` ... `center`, `upper` and `lower`, when they are not
  keywords and end their line, are reported at the next line, as
  gpic, which has read the new line to decide, reports them. So is
  any message given while they are the current token.
  (`lex-lookahead`)
- **In a copied file, the line is that of the last character read**,
  a new line counting only once the character after it is read, and
  there is none before anything of the file is read. (`copy-errors`)
- **A picture cut short by the end of the file is parsed as it is.**
  The messages for the end of the file (`end of file before .PE,
  .PF, or .PY` and `.PS was here`) come when the lexer first reads
  past the last line. With no new line at the end of the file, they
  come before `syntax error at end of picture`. With one, they come
  after `syntax error before newline`. (`eof-syntax`,
  `eof-syntax-newline`)

## Where mppic differs from groff

- **Semantic errors first.** groff evaluates while it parses, so a
  semantic error (`there is no variable 'x'`, `no 1st last []`,
  `there is no place 'A'`...) can give up on the picture before a
  syntax error mppic reports later in it. mppic evaluates expressions
  and variables as it parses, as groff does (Phase 4.1), so these come
  in groff's order; `Here` is (Phase 4.2), and other places (Phases
  5.2 and 5.3), in the bodies of `if` and `for` (Phase 7.1) and in
  macros (Phase 7.2), and in what `copy` puts in (Phase 7.3).
- **Error recovery across pictures** (decision 24, on purpose).
  After a then, else, do or sh body that has no delimiter or no
  closing one, groff seems to carry the body's state into the next
  picture. Every picture after it in the file then reports
  `missing closing delimiter` at its `.PE`. mppic treats each picture
  on its own. The case tests keep such a body in the last picture of
  its file.
- **No token read ahead is carried over** (decision 29, on purpose).
  When groff gives up on a picture after it has read a token ahead,
  after `north` ... `center`, `upper` or `lower`, that token begins
  the next picture in the file. mppic drops it. (`lex-carry-over`)
