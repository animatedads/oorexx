# Bytes: the hex view and editor

- **Architecture:** Tom Dyer (the measure: UltraEdit)
- **Design and code:** Claude (Opus 5.6), designer v0.105
- **Written by:** Claude (Opus 5.6), 1 Jan 2027

A file that is no text (a zero byte in its first 8000), or one larger than 20 MB, opens in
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
| Ctrl+F, Ctrl+H, F3, Shift+F3 | digits, `??` for any byte; or characters, also whatever their case; replaced one by one or all |
| Ctrl+F2, F2 | bookmarks; they move with their bytes |
| Ctrl+C, Ctrl+X, Ctrl+V | digits on the one side, characters on the other |
| Double click; Ctrl+Left, Ctrl+Right | four bytes |
| **Values at the caret** | the side pane: whole numbers of 8 to 64 bits, IEEE and S/370 floating point, packed decimal, bits, seconds since 1970; LE and BE. Enter on one: typed anew |
| **Fill the selection, Insert bytes** | with a pattern, up to 256 MB |
| **Characters** | ISO 8859-1, EBCDIC 1047, EBCDIC 037: shown, typed and looked for |
| **Compare** | with the saved file, the next tab, a file: dumps side by side, up to 1 MB |

The session keeps which files were open as bytes, where one was, and the bookmarks.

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
- `tests/t64_bytes.rex`; `tests/ood/hx01_bytes`, `hx02_values` in three browsers and on Qt6.

## Not there

- Bytes lined up with each other in a comparison (UltraCompare): one byte put in shifts the rows.
- Structures: a record's fields by name and place.
- Two panes, folds, macros and templates: of a text only.

## The classes

`src/OodBytes.cls` (`OodBytes`, `OodBytePattern`, `OodByteValues`, `OodCharSet`) has no dialog. `src/OodHexView.cls`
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
