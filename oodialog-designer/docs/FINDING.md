# Finding: in files, and by name

- **Architecture:** Tom Dyer (the measure: UltraEdit and Visual SlickEdit)
- **Design and code:** Claude (Opus 5.6), designer v0.91; as code, and where to look: v0.92
- **Written by:** Claude (Opus 5.6), 30 Dec 2026

## In the studio (menu Editor)

| What | Key |
|---|---|
| Find and replace in files... : the project (every form's code, every document) or a folder with masks | Ctrl+Shift+F |
| Next result, the one before | F4, Shift+F4 |
| Go to the definition of the name at the caret | F12 |
| Where is it used... | Shift+F12 |
| Go to a name... : every class, method, routine, attribute, constant, resource and label of the project; typing narrows | Ctrl+T |
| Back to where one was (50 places) | Alt+Left |
| Edit a file... : any text file in the editor | - |

A browser keeps some of these keys for itself; the menu always works.

- **See the change** shows the chosen place as it is and as it would be, in
  the comparison's window.
- **A replace can be taken back** (Undo replace), files as well. A text that has
  changed since it was searched is not touched, by a replace or by its undo, and
  is named.
- A file keeps its line ends and every byte that was not replaced. Files that are
  no text are left out and counted.
- **Replace is about text.** A form's own method has its name in the design, not in
  its code: replacing `addUp` changes the calls, not the method's name.
- A name is looked for in the project first, then in what its programs
  require (`::requires`, along REXX_PATH and PATH). The kind narrows it:
  after `~` a method, after `.` a class, before `(` a routine.
- **Uses in strings are listed, and said to be that**: ooDialog connects a method by its
  name in a string. Comments and the lines of a resource are not looked at.

## As code, and where to look

- **As code** (the find bar: Alt+K): the pattern is read as the text is
  (`OodSource.cls`, see `COMPARE.md`), so its blanks, line breaks and, in Rexx, case and
  quotes do not matter: `x=x+1` finds `x = x + 1`, also over two lines.
- **`$1` to `$9`** stand for any piece of a statement whose brackets are closed; the same
  number twice is the same piece twice. In the replacement they are what was found:
  `area($1, $2)` by `area($2, $1)` changes the arguments of every call over.
- **Where**: everywhere; not in comments; not in comments or strings; only in strings;
  only in comments. In every language that has a reader.

## Renaming (v0.102)

**Rename it and its uses...** (Shift+F6; Search in the editor's window, Editor in the studio) gives a
method, attribute, constant, class or routine another name, where it is defined and where it is used: in
every open text and every text of the project. Every place is listed with why it is taken or not.

| Taken | |
|---|---|
| its definition | also `::method "total="`, and a form's own method, whose name is in the design |
| sent to `self` in its class or family | the classes above and below it, by their `::class` lines |
| an object of this class | `.Shop~new~total`; or a variable that its method gives a `.Shop~new` and nothing else |
| no other class has this method | and none of ooRexx's or ooDialog's |
| by name | in a string that is an argument of `connect...`, `start`, `send...`, `hasMethod`, or after `message` |
| the attribute's variable | in the methods of its class that expose it |
| called; the class, by name | a routine; `.Shop`, `subclass Shop` |

| Listed, not taken | |
|---|---|
| perhaps another class's | another class has a method of that name |
| perhaps ooRexx's or ooDialog's own | `x~items` may be an array's |
| a string that reads so | as a whole; a word inside a longer string is not listed |
| perhaps another file's | a routine that is not public |

**Rexx does not say what class a variable's object has.** So what is not sure is left to the person: **Take it,
or not** changes one. **Undo** takes the whole back where nobody has changed the text since. In the
editor's window open texts are changed as edits and not saved; project texts that are not open are written.
A name that the class or its family has already is refused. Code: Claude (Opus 5.6).

## The parts

`src/OodFindFiles.cls` has no dialog. A **place** is a text with a name and a way
to keep a changed one: `OodCodePlace` (an event's or method's code),
`OodDocPlace`, `OodFilePlace`; `oodProjectPlaces`, `oodFolderPlaces` and
`oodLibraryPlaces` make them. `OodFindFiles` finds and replaces in places;
`OodSymbolIndex` reads what they define and where a name is used. A plugin
with texts of its own needs a subclass of `OodPlace` with `text` and `put`.
`src/OodFindDlg.cls` has the windows. `src/OodRename.cls` plans and does a renaming,
`src/OodRenameDlg.cls` is its window.

A pattern is looked for within one line, except as code. Regular expressions are ooRexx's
(`rxregexp`). A search stops at 20,000 hits, and a window lists the first 1000.

## How it was checked

`tests/t49_findfiles.rex` (32 checks), `tests/t51_source.rex`, `tests/ood/st30_find` and `fd01_code` (Qt6 and the browsers).
Against `grep` on this package's 1053 programs, 30 Dec 2026: `setText` 763 and
763, `set[TV][a-z]+` 919 and 919; 5.7 and 12.6 seconds (ooRexx, Linux).

## Not here

Names in C, COBOL, RPG or JavaScript (the estate's `oorexx_source_editor` reads
C and C++); what a variable's class is, so that `x~total` finds every `total`
and asks which (renaming shows what is sure); an estate's whole
source (Cornerman's Code Assist does that).
