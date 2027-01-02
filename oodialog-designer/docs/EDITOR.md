# The programmer's editor

- **Architecture:** Tom Dyer (the measure: UltraEdit, UltraCompare and Visual SlickEdit)
- **Design and code:** Claude (Opus 5.6), designer v0.90; the window: v0.93
- **Written by:** Claude (Opus 5.6), 30 and 31 Dec 2026

The tools of `OodEditTools.cls`, on every OodRichEdit: the studio's code and
documentation editors, the comparison's windows, any dialog that uses the
control. `docs/RICHEDIT.md` has the control itself, `docs/COMPARE.md` the
comparison.

## The window

- From the studio: menu **Editor, Edit on the full screen**, or F11. The code or document
  shown there opens at the same place; the project's other code and documents
  are in the pane. Saving puts a text into the project (the project's own
  file is saved by the studio, as always).
- Alone: `rexx oodedit.rex a.rex b.sql folder`. Without names, the files that were open the last
  time, with their bookmarks and where one was in them.

| | |
|---|---|
| Tabs | one for each text; `*`: changed. Each has its own undo, marks, folds, language |
| Pane (Ctrl+B) | files; names in this text; bookmarks of all open texts; found; copied (30); macros; templates; used last. The field narrows the list; Enter or a double click opens, goes there, puts in or plays |
| Map | the whole text small; blue: bookmarks; a click goes there |
| Status | line, column, how much is selected, typing over, column mode, recording, line ends, character set if it is not UTF-8, language |

| | Key |
|---|---|
| Whole screen, and back | F11 |
| New, open, save, save all, close, leave | Ctrl+N, Ctrl+O, Ctrl+S, Ctrl+Shift+S, Ctrl+F4, Ctrl+Q |
| Next and previous text | Ctrl+PgDn, Ctrl+PgUp |
| Names in this text | Ctrl+T |
| The text twice, side by side; the other pane | Ctrl+\ ; F6 |

A browser keeps F11, Ctrl+N, Ctrl+T and some others for itself; the menus always work.

- **Bytes** (v0.105): a file that is no text is shown and changed as bytes: `docs/HEX.md`.
- **Large** (v0.106): of a text in a file larger than 20 MB only what is shown is read: `docs/LARGE.md`.
- **Two panes** (v0.101; **View**) show one text twice, side by side or one over the other. What is
  written in one is in the other at once. Carets, selection, folds and the place shown are each
  pane's own; undo steps and bookmarks are shared. Definitions, results and names open in the
  first pane, so that the second keeps its place.
- **Compare** has the text beside what is saved, the next tab, or a file; what is
  changed there comes back as one edit.
- **Find in files** looks at open texts as they are now, saved or not; a replace in
  them is an edit that Ctrl+Z takes back.
- A file that somebody else has written since it was read is not written over
  without asking. Line ends stay as they were (**Lines** changes them).
- **Kept** in `~/.ood-editor`: `templates.txt`, `macros.txt`, `session.txt`, plain texts
  that **Macros, Change the ...** opens like any other.

**Characters** (v0.109, `src/OodCells.cls`). In a UTF-8 text the caret, Backspace, Delete, a selection, typing over, a
block of columns and the line and column shown go by characters. One fills one cell, two (Chinese, Japanese,
Korean, pictures) or none (an accent put over the one before; Backspace takes it alone). A byte that is no UTF-8, as in
a Latin 1 text, is a character of one cell. Upper and lower case change the letters a to z only.

**Character sets** (v0.110, `src/OodTextSet.cls`). The editor works in UTF-8; a file is read into it and written back as
it was. A mark at the front says UTF-8 or UTF-16; without one, a text that is not UTF-8 is taken for Windows-1252.
**EBCDIC is never guessed:** open the file (it may open as bytes), then **Lines, Read as ...**.

| | |
|---|---|
| Sets | UTF-8, UTF-8 with mark, UTF-16 (either end first), Windows-1252, ISO 8859-1, EBCDIC 1047 and 037 |
| EBCDIC, lines of 80 | records without line ends, as a dataset's member comes; blanks at a record's end are put there again |
| **Lines, Read as ...** | the file is read anew in the set chosen |
| **Lines, Save in character set ...** | the next Save writes it in the set chosen |
| A character the set has not | nothing is written; the line at the foot says which one and in which line |

What is read and not changed is written byte for byte as it was. Find in files and the comparison read the sets
too. Not done: a file above 20 MB is shown as it is, in no other set.

**Templates.** `if`, `ife`, `do`, `over`, `while`, `select`, `case`, `class`, `method`,
`routine`, `trap`, `read`, `dialog` for Rexx, `table` and `code` for Markdown. The name alone on
its line and Tab, or Ctrl+Space, or the pane. Tab goes to the next place, Shift+Tab back.

```
== if [rexx] : if ... then do ... end
if ${1:condition} then do
  ${0}
end
```

## What there is

| Tool | Key | Command |
|---|---|---|
| Go to line ("120", "120,8", "-1" is the last) | Ctrl+G | gotoLine |
| To the matching bracket; select to it | Ctrl+] ; Ctrl+Shift+] | gotoBracket, selectToBracket |
| Duplicate, delete, move up, move down, join lines | Ctrl+Shift+D, Ctrl+Shift+K, Alt+Up, Alt+Down, menu | duplicateLines, deleteLines, moveLinesUp, moveLinesDown, joinLines |
| Lines in and out | Tab, Shift+Tab with lines selected | indentLines, outdentLines |
| Comment on or off | Ctrl+/ | toggleComment |
| Sort (up, down, numbers as numbers), each line once, turn round | menu | sortLines, sortLinesDown, uniqueLines, reverseLines |
| Blanks at the ends, tabs to blanks | menu | trimLines, tabsToBlanks |
| Upper and lower case (word, selection, block) | - | upperCase, lowerCase |
| A block of columns | Alt+Shift+arrows; column mode Alt+C, then Shift+arrows or the mouse | blockLeft ..., columnMode |
| 1, 2, 3 ... down a block | menu | insertNumbers |
| Several carets | Ctrl and a click; Ctrl+Alt+Up, Ctrl+Alt+Down | caretAbove, caretBelow |
| The next like it, all like it | Ctrl+D, Ctrl+Shift+L | selectNextSame, selectAllSame |
| Fold, fold all, unfold all | Alt+[, Alt+Shift+[, Alt+Shift+] , the gutter's - and + | toggleFold, foldAll, unfoldAll |
| Only the lines with the text looked for | menu; Alt+L in the find bar | foldMatches |
| Bookmark on or off, next, previous | Ctrl+F2, F2, Shift+F2 | toggleBookmark, nextBookmark, previousBookmark |
| Type over, or between | Insert | toggleOverwrite |
| Letters larger, smaller, as they were | Ctrl+=, Ctrl+-, Ctrl+0 | zoomIn, zoomOut, zoomNormal |
| A macro: record or stop, play | Ctrl+Alt+R, Ctrl+Alt+P | recordMacro, playMacro |

In a browser some keys belong to the browser (Ctrl+D is its bookmark). The
studio's **Editor** menu has the tools, whatever the keys do.

A key map, a menu and a macro all run a command by its name:
`ed~run("sortLines")`. A subclass of `OodEditCommands` changes one.

## How it works

- **Rows and lines.** The view shows rows. A row map (`ed~rowMap`) says which
  line a row shows; without one, row n is line n. Folds are a row map
  (`OodEditFolds`), and so is each side of a comparison, where a row may be
  empty. So scrolling, the mouse, the caret and painting are written once.
- **Several carets.** A command runs at each caret from the last to the first,
  so that no edit moves a caret still to come, and the whole is one undo step.
  A block of columns is a rectangle of its own, since it may reach past the
  ends of lines; a short line is made longer when something is put there.
- **The input proxy** (the real edit control that takes the keys) holds what a
  copy should take: the block, or every selection. What is typed replaces
  that, or is added, at every caret.
- **Folds and bookmarks** move with their lines. A change inside a fold opens it;
  so does the caret going there.
- **A macro** is text, a command to a line, and can be kept in a file
  (`OodEditMacro~new(text)`).

## Measured against the three

Said as it is on 30 Dec 2026. "Yes" is tested (`tests/t47_edittools.rex`,
`tests/t46_compare.rex`, `tests/t48_compareview.rex`, `tests/ood/re07`,
`cm01` to `cm03`, `st29`).

| | here | the others |
|---|---|---|
| Column mode, several carets, numbers down a column | yes | UltraEdit, SlickEdit |
| Fold, hide lines without a match | yes | UltraEdit, SlickEdit (selective display) |
| Sort, each line once, trim, case, comment | yes | all |
| Macros, recorded, as text, kept | yes | UltraEdit, SlickEdit |
| Many texts on tabs, a side pane, a map, the whole screen | yes, since v0.93 | all |
| One text in two panes, side by side or one over the other | yes, since v0.101 | all |
| Bookmarks | yes, listed over all texts; kept with the session | UltraEdit, SlickEdit |
| What was copied before | yes, 30 pieces | UltraEdit, SlickEdit |
| Colours | Rexx, Markdown, XML, JSON, C, C++, Java, JavaScript, CSS, SQL, COBOL, JCL, Python | many more |
| Completion, tooltips, signatures | ooRexx (since v0.2 of the control) | SlickEdit, in many languages |
| Go to a definition, list the references | ooRexx, since v0.91 (`docs/FINDING.md`) | SlickEdit, in many languages |
| Find and replace in files, taken back | yes, since v0.91 | all |
| A name with its uses: where it is defined, used, renamed | ooRexx (renaming since v0.102), C, C++, C#, Java, JavaScript, TypeScript, Python, SQL, COBOL, JCL since v0.103 (`docs/FINDING.md`) | SlickEdit, in some languages |
| Templates that expand, with places to fill in | yes, since v0.93 | SlickEdit |
| Spelling in comments, strings and documents | yes, since v0.104, with a Hunspell dictionary | UltraEdit |
| A hex editor: also EBCDIC, values, files of gigabytes | yes, since v0.105 (`docs/HEX.md`) | UltraEdit |
| Bytes as words, little or big end first; a number found by its value; fields of records by a COBOL copybook | yes, since v0.111 (`docs/HEX.md`) | - (not looked up) |
| Texts of gigabytes | yes, since v0.106 (`docs/LARGE.md`); without completion, folds and the comparison | UltraEdit, SlickEdit |
| Two texts, blocks and words marked, both edited | yes | UltraCompare, SlickEdit |
| Leave out case, blanks, empty lines, lines with a text, columns | yes | UltraCompare |
| Compared as code: line breaks, indenting, how a programmer formats | yes, 11 languages and text, since v0.92 (`docs/COMPARE.md`) | SlickEdit |
| Find a piece of code however it is laid out, `$1` for its parts | yes, since v0.92 | - |
| Find only in, or not in, comments and strings | yes, five choices | SlickEdit, by every colour |
| Three texts merged, the conflicts decided, git's marks | yes | UltraCompare, SlickEdit |
| Two folders, three folders merged | yes; three since v0.107 (`docs/COMPARE.md`) | UltraCompare |
| Patch, HTML report, command line, git difftool and mergetool | yes | UltraCompare |
| Bytes | dumps, lined up, since v0.106 | UltraCompare |
| Character sets: Windows-1252, ISO 8859-1, UTF-16, EBCDIC | yes, since v0.110 | UltraEdit, SlickEdit, many more sets |
| Tables, cell by cell | CSV and TSV, since v0.107; taken over and saved, and workbooks, since v0.108 | UltraCompare |
| Word, OpenDocument, zip files | yes, since v0.108; parts of zip files taken over since v0.110 | UltraCompare |
| PDF | its text, since v0.109 | UltraCompare |
| FTP, RAR, 7z | **no** | UltraCompare |
| Compared by what is in it: methods and classes, not lines | yes, since v0.101, 8 languages and Markdown (`docs/COMPARE.md`) | SlickEdit |
| A design (a form) against another, control by control, and taken over | yes, since v0.102 and v0.103 (`docs/COMPARE.md`) | - |

## Spelling (v0.104)

**Tools, Spelling...** or F7 in the editor's window lists each word that the dictionary has not, how often
it is there and the first line that has it. **Change all** puts the chosen or typed word in every place, as one
edit; **Leave it** is for this time; **My word** keeps it in `~/.ood-editor/words.txt`.

- **Looked at:** in a program its comments and strings; in Markdown all but code and addresses; in a plain
  text everything. Not: words with digits, signs or capitals inside, in capitals only, of one or two letters, parts
  of paths and addresses, and names that the program itself has. 200 words of programming are known.
- **Dictionaries** are Hunspell's: a `.dic` and its `.aff`. Looked for in `~/.ood-editor/dictionaries`,
  `DICPATH`, `/usr/share/hunspell`, `/usr/share/myspell` and LibreOffice's folders. None comes with this package,
  each has a licence of its own. In a browser there is none until the person puts one there.
- **Not read:** words put together of others. German and Dutch write many such words as one: they are
  listed though they are right.

Checked on 1 Jan 2027 against spylls (Hunspell in Python), which words are right: US English 110,905
words, 15 different, all in capitals (not looked at here); British English 8708, Spanish 14,000, Italian 14,000:
none; French 9657: 7; Dutch 7094: 65; German 12,847: 7. `src/OodSpell.cls` has no dialog, `src/OodSpellDlg.cls`
is the window. Code: Claude (Opus 5.6).

## Next

Files above 20 MB in other character sets; three archives merged; tables in archives taken over by cell, row and column
without opening them one by one.
