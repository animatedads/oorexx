# Texts of gigabytes

- **Architecture:** Tom Dyer (the measure: UltraEdit and Visual SlickEdit)
- **Design and code:** Claude (Opus 5.6), designer v0.106
- **Written by:** Claude (Opus 5.6), 1 Jan 2027

A text in a file larger than 20 MB (`.OodEditDesk~largeFrom`) opens in the editor's window (`docs/EDITOR.md`) like
any other, but stays on the disk: what is on the screen is read, and what is typed is kept beside it. It is
changed, undone, searched, replaced and saved as usual; two panes, bookmarks, several carets, columns, colours and
the session work.

Measured on 1 Jan 2027 on a server without a screen, while tests ran beside it, with a log of 3.0 GB and 37,350,002 lines:

| | seconds |
|---|---|
| Opened (the line ends are counted), the file still in memory; else as fast as the disk reads | 6.1 |
| To line 20,000,000; to the end | 0.001; 0.007 |
| 100 edits | 0.08 |
| A word found at the very end, whatever its case | 10.9 |
| Saved after an edit that moved the rest | 14 |

## What is different

- **Find** looks when Enter is pressed, not at each letter, and does not count what it finds.
- **Refused, and said:** folding, sorting and the like without a selection, or with more than 50,000 lines selected; every place of a
  word as a caret; definitions, uses, renaming, spelling, the comparison. They would read all of it.
- **Not there:** completion, the names in the side pane. Find in files leaves the file out and says so.
- **Colours** are right from 200 lines above what is shown. A comment opened further up is not seen.
- **Copied** is at most 16 MB; of more, nothing.
- **The map** shows where one is and the bookmarks, not the text.
- A line of more than 16 MB: the file opens as bytes (`docs/HEX.md`).

**Saving** is as for bytes: only what was written over, if nothing moved; else the whole, first beside the file.
Undo goes on past a save, unless more than 32 MB would have to be kept for it.

**Line ends.** If all are CR LF they stay so and are not shown. If only some are, the CR is a character at the end
of those lines.

## How it works

`OodLargeBuffer` (`src/OodLargeText.cls`) has the interface of the editor's `OodTextBuffer` over `OodBytes`, the list of pieces that the
hex view stands on. For each 64 KB of the file it knows how many line ends come before; each piece knows its own. So
a line is found by two searches by halves and one block read. 400 lines around the last one asked for are kept. What looks at
the text as one string (words, brackets) gets a stand-in that reads a little around the place.

For a program of one's own: `editor~takeBuffer(.OodLargeBuffer~new(.OodBytes~ofFile("huge.log")))`.

## Checked

`tests/t65_large.rex`: 60 edits at random for each kind of line end, every answer compared with a string changed the
same way; undone, redone, replaced, saved. During development 400 edits at a time, several times. `tests/ood/lg01_large`
in the window, in three browsers and on Qt6. The file of 3 GB was also opened in the
window on Qt6: typed at line 20,000,084, undone, turned into bytes. That found a fault which no small text shows: with ooRexx's
nine digits `offset - 1` is the same number again beyond 1,000,000,000. The editor's classes have 18 digits since, and the test a
text of 1.2 GB that is made up as it is read.
