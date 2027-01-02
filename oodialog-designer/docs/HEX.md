# Bytes: the hex view and editor

- **Architecture:** Tom Dyer (the measure: UltraEdit)
- **Design and code:** Claude (Opus 5.6), designer v0.105; words, conversions and UTF-16 v0.111
- **Written by:** Claude (Opus 5.6), 1 Jan 2027; updated 2 Jan

A file that is no text (a zero byte in its first 8000), or that has a line of more than 16 MB, opens in
the editor's window (`docs/EDITOR.md`) as bytes, on a tab like any other. **Bytes, The file as bytes, or as
text** (Ctrl+F7) turns a saved file from one into the other, at the same place.

| | |
|---|---|
| Each row | the offset, 16 bytes (8, 24, 32: **Bytes in a row**) in hexadecimal, their characters |
| Tab | from the digits to the characters and back: that is where typing goes |
| Typing | a digit is half a byte; characters as they are. Pasted: `4D 5A`, `0x4D, 0x5A`, `4D5A` |
| Ins | over what is there (the start) or between. Bytes are taken out only after Ins |
| Red | not as it is in the file |
| Ctrl+Z, Ctrl+Y | all that was typed in one go is one step; also past a save |
| Ctrl+G | `416`, `x1A0`, `0x1A0`, `+16`, `-x10`, `end` |
| Ctrl+F, Ctrl+H, F3, Shift+F3 | digits, `??` for any byte; or characters, also whatever their case; or a number by its value (16, 32, 64 bits, float; LE or BE); replaced one by one or all |
| Ctrl+F2, F2 | bookmarks; they move with their bytes |
| Ctrl+C, Ctrl+X, Ctrl+V | digits on the one side, characters on the other |
| Double click; Ctrl+Left, Ctrl+Right | four bytes |
| **Values at the caret** | the side pane: whole numbers of 8 to 64 bits, IEEE and S/370 floating point, packed and zoned decimal, bits, seconds since 1970; LE and BE. Enter on one: typed anew |
| **Fill the selection, Insert bytes** | with a pattern, up to 256 MB |
| **Characters** | ISO 8859-1, EBCDIC 1047, EBCDIC 037, UTF-16 LE and BE: shown, typed and looked for |
| **Words** | byte by byte, or 16, 32 or 64 bits as one number, with the little or the big end first |
| **Turn the byte order round** | of the selection, by 16, 32 or 64 bits |
| **Convert EBCDIC, ASCII** | the selection's characters, between EBCDIC 1047, EBCDIC 037 and ISO 8859-1 |
| **Compare** | with the saved file, the next tab, a file: dumps side by side, lined up (`docs/COMPARE.md`) |

The session keeps which files were open as bytes, where one was, and the bookmarks.

## Little and big endian (v0.111)

**Words** changes what is shown, never the file. With the little end first the bytes `E8 03 00 00` are shown as `000003E8`:
the digits stand as the number is read, and so they are typed. The offset on the left and the characters on the right
stay in the file's order.

- A word is counted from the row's start. At the file's end the last word is as long as there are bytes.
- Left, Right and typing follow the digits that are shown; a selection takes whole words.
- After Ins, digits go in byte after byte, as in the file. Copied and pasted digits with blanks between are also
  in the file's order.
- EBCDIC and the byte order do not depend on each other: every combination works.
- UTF-16 characters are counted from the file's start, two bytes each; a text that begins at an odd offset is not read right.

## Records (v0.111)

**Record layout (COBOL copybook)** asks for a copybook: an open text, or a file. From the caret on, the bytes are then taken
for records, one behind the other, as the copybook describes them. The pane **Fields** shows the record the
caret is in: each field with its value, groups indented, tables written out as `ORD-NO(2)`.

- **Alt+PgDn, Alt+PgUp:** the next and the previous record, the same field.
- Enter on a field selects its bytes and asks for a new value. What does not go in (too many digits, a minus without `S`) is refused.
- **Read and written:** `X`, `A`, `9`, `S9`, `V`, `P`, edited pictures as characters, `COMP`, `BINARY`, `COMP-4`, `COMP-5`, `COMP-1`, `COMP-2`, `COMP-3`, `N`;
  `SIGN LEADING` or `TRAILING`, `SEPARATE`; `OCCURS`, `REDEFINES`, several records in one copybook. Levels 88 are passed over.
- Characters and signs are read in the set of **Characters**; binary numbers with the big end first, or with the little end first if
  **Words** shows them so. `COMP-1` and `COMP-2` are S/370 floating point with EBCDIC, IEEE 754 otherwise.
- Bytes that are no such number are shown as they are: `'404040'x`.
- **Not done:** filling bytes of `SYNCHRONIZED`, `COPY` inside a copybook, level 66 (the line at the foot tells the first of them); records of
  different lengths; a table that `DEPENDING ON` makes shorter has its largest length. At most 5000 fields; the pane shows 500 at a time, its filter finds the others.

## Large files

What is changed is a list of pieces: stretches of the file and what was put in. The file is
read in blocks of 64 KB as they are shown, 4 MB of them are kept. Measured on 1 Jan 2027 with a file of 3.5 GB: opened and
its end shown in less than 0.01 s; a byte put in at the front likewise; all of it searched in 2.6 s.

**Saving.** When bytes were only written over, those alone are written into the file. Otherwise
the whole is first written beside it (`name.new1`), then into the file itself, so that its
owner, rights and links stay, and the copy is removed. If that second step fails, the message says
where the whole is. A file that has become shorter since it was read is not written.

What undo needs of a changed file is kept; if that would be more than 32 MB, the
undo steps end at the save.

## Checked

- 1200 edits at random, with undo, redo, saves and searches, against a string changed the same way.
- 18,000 values against Python's `struct`, read and written back: none different. 234 are in the test.
- EBCDIC tables: made from glibc's `iconv`; 037 is the same as Python's `cp037`.
- Words: 300 layouts at random, each painted, clicked and selected, against a plain calculation (`tests/t78_words.rex`).
- Copybooks: 36 made at random, in programs compiled with GnuCOBOL 4.0 (`-std=ibm`), which filled 992 fields and wrote the record: all read the
  same and written back byte for byte; 195 fields are in `tests/t79_copybook.rex`. One difference is meant: GnuCOBOL keeps a `COMP-5` of one or two
  digits in one byte, IBM's compilers in two, and so does this. No file from a mainframe was at hand.
- `tests/t64_bytes.rex`; `tests/ood/hx01_bytes`, `hx02_values`, `hx03_words`, `hx04_records` in three browsers and on Qt6.

## Not there

- Structures other than a copybook's (C, assembler).
- Two panes, folds, macros and templates: of a text only.

## The classes

`src/OodBytes.cls` (`OodBytes`, `OodBytePattern`, `OodByteValues`, `OodCharSet`) has no dialog, nor has `src/OodCopybook.cls`. `src/OodHexView.cls`
(`OodHexDoc`, `OodHexView`) is an `OodSurfaceControl`. `src/OodHexDlg.cls` binds it to a dialog (`OodHexHost`) and has the
find window. For a dialog of one's own:

```
::class MyDialog subclass UserDialog inherit OodSurfaceHost OodHexHost
-- defineDialog
self~defineHexView(200, 201, 4, 4, 300, 200, "bytes", 202)
-- initDialog
view = .OodHexView~new(self)
self~attachHexView(view, 200, 201, 202)
view~show(.OodHexDoc~new(.OodBytes~ofFile("a.bin")))
-- told what happens: CARET, BYTES, MODE, MARKS, SAY, ZOOM, or a command that is the host's
::method hexNote unguarded
  use strict arg what
  if what == "CARET" | what == "BYTES" then self~hexSync
```
