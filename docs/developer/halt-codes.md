# Halt and assert codes

`HALT` and `ASSERT` are for what should never happen. Errors the user
can cause end mppic with gpic's exit statuses instead (AGENTS.md,
"Exit statuses and halt codes").

In poc the two report differently:

- **`HALT(n)`** ends the program with exit status `n` and prints
  nothing.
- **`ASSERT(x, n)`** always ends it with exit status 10 and prints
  `assertion failed (n)`. Its code is in the message, not the exit
  status.

## Codes in use

Checked 2026-11-21, for podoc, against poc 0.15.0 and the libraries' sources
under `~/Repos/Oberon`.

| Who | Codes | Kind |
|---|---|---|
| poc's traps | 2–14; 15 planned (Peaseblossom's enhancement 15, a full table of out-of-memory hooks) | exit status, with a message (the reference guide's table of traps) |
| poc's runtime (`Files`, `Texts`) | 99 | `HALT`, exit status |
| pounicode | 20–22 | `ASSERT` |
| poDateTime | 20–24; and 20 for a method with no body (`TimeZones`) | `ASSERT`; `HALT` |
| polibfyaml | 61–65 (`Fyaml.Assert...`) | `ASSERT` |
| pofltk | 70–78 (its PLAN.md, "Halt codes") | `ASSERT` |
| polibtls | 90–99 | `ASSERT` |
| Ropes | 1, for misuse: an index out of range, a length that overflows (checked 2026-11-26); and `RopeTables`, given an entry already in a table (2026-12-11) | `HALT`, exit status, no message; `ASSERT` for `RopeTables` |
| ArgParser | none (2 for a bad command line, through `Platform.Exit`) | |
| **mppic** | from 100 (below) | `HALT` and `ASSERT` |

mppic uses Ropes and ArgParser. The others are listed so that
mppic's codes stay clear of every po* library's.

mppic's exit statuses (1, 2 and 3, as gpic's) share numbers with
poc's traps. Only the message tells them apart. Ropes' `HALT(1)`
prints nothing, so it looks like an error in a picture with its
message missing: a status of 1 with nothing on standard error is a
bug in mppic's use of Ropes.

## mppic's codes

List each code here when it is assigned: the code, `HALT` or
`ASSERT`, the module and what it means.

| Code | Kind | Module | Meaning |
|---|---|---|---|
| 100 | `ASSERT` | `PicIO` | `WriteInt` was given a negative number |
| 101 | | | retired: `PicTables`' `Put` given an entry in a table. `PicTables` became Ropes' `RopeTables` (2026-12-11), which asserts with Ropes' code, 1 |
| 102 | `ASSERT` | `PicFormat` | `Fixed`, `Scientific` or `General` was given a negative precision |
| 103 | `ASSERT` | `PicParser` | a body was to be read when the token after the current one had already been read (peeked) |
| 104 | `ASSERT` | `PicExpr` | `Close` was called with no scope open but the outermost |
| 105 | `ASSERT` | `PicEnv` | `Get` was given a name that is not a variable |
| 106 | `ASSERT` | `PicEnv` | `Init` was called with a scope open |
| 107 | `ASSERT` | `PicEnv` | the table of built-in variables does not have `Count` entries |
| 108 | `HALT` | `PicObjects` | `Make` was given a kind of object it does not have |
| 109 | `ASSERT` | `PicTroff` | its table of special characters overflows `MaxChars`, or is not in strictly increasing order |
| 110 | `ASSERT` | `PicParser` | a `for` loop's variable is not found at the end of a pass, though the loop assigned it |

## Checking again

After upgrading poc or a library:

```sh
cd ~/Repos/Oberon
grep -rnE --include='*.Mod' 'HALT\( *[0-9]+ *\)|ASSERT\(.*, *[A-Za-z0-9.]+ *\)' \
    pounicode/src poDateTime/src polibfyaml/src pofltk/src polibtls/src Ropes ArgParser
```

Named codes (polibfyaml's `AssertInvalid` and the like) are defined as
constants in the library's main module. poc's trap statuses are in
Peaseblossom's doc/reference-guide.md, "Traps and exit statuses".
