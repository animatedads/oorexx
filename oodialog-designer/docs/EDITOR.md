# The programmer's editor

- **Architecture:** Tom Dyer (the measure: UltraEdit, UltraCompare and Visual SlickEdit)
- **Design and code:** Claude (Opus 5.6), designer v0.90
- **Written by:** Claude (Opus 5.6), 30 Dec 2026

The tools of `OodEditTools.cls`, on every OodRichEdit: the studio's code and
documentation editors, the comparison's windows, any dialog that uses the
control. `docs/RICHEDIT.md` has the control itself, `docs/COMPARE.md` the
comparison.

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
| Macros, recorded, as text | yes; not kept between sessions by the studio yet | UltraEdit, SlickEdit |
| Bookmarks | in the open text; not kept, no list yet | UltraEdit, SlickEdit |
| Completion, tooltips, signatures | ooRexx (since v0.2 of the control) | SlickEdit, in many languages |
| Go to a definition, list the references | ooRexx, since v0.91 (`docs/FINDING.md`) | SlickEdit, in many languages |
| Find and replace in files, taken back | yes, since v0.91 | all |
| Templates and aliases that expand | **no** | SlickEdit |
| Spell check, a hex editor (the comparison shows dumps) | **no** | UltraEdit |
| Texts of gigabytes | **no**: 5000 lines are quick, the whole text is in memory | UltraEdit, SlickEdit |
| Two texts, blocks and words marked, both edited | yes | UltraCompare, SlickEdit |
| Leave out case, blanks, empty lines, lines with a text, columns | yes | UltraCompare |
| Compared as code: line breaks, indenting, how a programmer formats | yes, 11 languages and text, since v0.92 (`docs/COMPARE.md`) | SlickEdit |
| Find a piece of code however it is laid out, `$1` for its parts | yes, since v0.92 | - |
| Find only in, or not in, comments and strings | yes, five choices | SlickEdit, by every colour |
| Three texts merged, the conflicts decided, git's marks | yes | UltraCompare, SlickEdit |
| Two folders | yes, two | UltraCompare: three as well |
| Patch, HTML report, command line, git difftool and mergetool | yes | UltraCompare |
| Bytes | a dump by position in 16 | UltraCompare: also aligned |
| Tables, PDF, Word, archives, FTP | **no** | UltraCompare |
| Compared by what is in it: methods and classes, not lines | **no** | SlickEdit |
| A design (a form) against another, control by control | **no**, and none of them can | - |

## Next

In this order: templates; macros and bookmarks kept with the project; a method
renamed with its calls; a comparison by methods; a comparison of designs,
control by control; names in the other languages.
