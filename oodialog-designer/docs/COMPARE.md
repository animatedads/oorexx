# Comparing and merging

- **Architecture:** Tom Dyer
- **Design and code:** Claude (Opus 5.6), designer v0.90; as code: v0.92
- **Written by:** Claude (Opus 5.6), 30 Dec 2026

## Where it is

- Studio: **Tools, Compare files or folders...**; **Compare with the saved
  file...** (what the form would write now beside its file); in the
  Repository dialog **Compare...** (a version of the history beside the form now).
- Command line: `rexx oodcompare.rex left right`; `-h` lists the options. The
  end's code is 0 the same, 1 different, 2 an error. With git:

```
git config difftool.ood.cmd 'rexx oodcompare.rex "$LOCAL" "$REMOTE"'
git config mergetool.ood.cmd 'rexx oodcompare.rex "$LOCAL" "$REMOTE" "$BASE" "$MERGED"'
```

## The windows

- **Two texts** (`OodCompareDlg`): both sides are editors, with everything the
  editor has. A line the other side has not stands against an empty row. Yellow:
  changed, the parts that differ darker; red: only on the left; green: only on the
  right. Previous, Next, Copy to right, Copy to left, Differences only, Options,
  As code, Save, Report (an `.html` page, or a patch). The strip at the right is the
  whole text; a click goes there. Copying is an edit: Ctrl+Z takes it back.
- **A merge** (`OodMergeDlg`): mine and theirs above, the result below. What
  only one side changed is in the result already. A conflict stands there
  between git's marks until one of Take mine, theirs, both, base is pressed, or the
  person writes it. The result is an editor; what is written elsewhere stays when
  a choice is made. Saving with marks left asks first.
- **Two folders** (`OodFolderCompareDlg`): the bytes decide, not the times. A
  file opens side by side, or is copied over (asked before one is replaced).
  Nothing is ever deleted. `.git`, `.svn` and `CVS` are left out.
- **Three folders** (v0.107, `OodFolderMergeDlg`): a base, mine and theirs. What only one side changed, added or
  deleted is taken from that side; what both changed is merged, and where they clash a person decides: in the merge
  window, or by taking mine or theirs. The result is written into a new or empty folder, or into mine itself.
  Nothing is ever deleted: in mine itself a file that only theirs deleted stays, and is named. Files that are no text, and a
  file that one side deleted and the other changed, are always asked about. In **Compare files or folders** the
  base is the third folder. Without a window:

```
rexx oodcompare.rex -list mine theirs base
rexx oodcompare.rex -merge mine theirs base into
```

- **Tables** (v0.107, `OodTableCompareDlg`): two files `.csv`, `.tsv` or `.tab` open cell by cell. Columns are found by their name,
  rows by a key, wherever they stand. The key is guessed: the first column, or two of the first six, whose values say
  each row apart on both sides; another can be chosen, or none. Numbers by value (2.50 is 2.5), case and blanks as
  wished. **Copy to right**, **Copy to left** (v0.108, `src/OodTableMerge.cls`) make the chosen lines on one side as they are on
  the other: a cell, a row that one side only has (put in behind the row it follows, or taken out), a column that one side
  only has. **Undo** goes back, step by step; **Save** writes what is changed and asks if the file has been changed by
  something else. What is not taken over keeps its bytes: quotes, blanks, line ends, empty lines. Two files with
  different delimiters keep their own. **As text** opens the two texts. The list shows 3000 rows. 100,000 rows of four
  columns take about 6 seconds, and as long again each time something is taken over. Without a window: `rexx oodcompare.rex -table -key id -numbers a.csv b.csv`
- **Archives and documents** (v0.108, `OodArchiveCompareDlg`, `src/OodArchive.cls`): two files that are zip files, whatever they
  are called, open as a list of what differs in them (size and CRC-32 decide). A part opens as it would outside: a
  text, a table, bytes, an archive in the archive. First in the list of a document (`.docx`, `.odt`, `.pptx`, `.odp`) is its
  text: headings with `#`, points of a list with `-`, a table's row as `| a | b |`; notes, headers, footers and comments behind
  it. What Word keeps as taken out is not in it, what is put in is. First for a workbook (`.xlsx`, `.ods`) are its sheets, cell by
  cell: values, not formulas; a date is the number it is stored as. Not read: encrypted files, ZIP64, names
  that lead out of a folder, parts above 6,000,000 bytes (a sheet of 30,000 rows takes
  18 s; with oorexx_compress older than v0.1-dev6: 3,000,000), `.doc`, `.xls`.
  The reader is the estate's oorexx_archive with oorexx_compress, unchanged: it is looked for in ESTATE_PACKAGES, in
  `plugins/estate`, and beside this package; without it such files are shown as bytes, and the window says why.

```
rexx oodcompare.rex -patch old.docx new.docx
rexx oodcompare.rex -table old.xlsx new.ods
rexx oodcompare.rex -list old.zip new.zip
git config diff.ood.textconv "rexx oodcompare.rex -text"
```

- **Zip files changed** (v0.110, `src/OodArchiveMerge.cls`): **Copy to right** and **Copy to left** take the chosen parts over, as
  they are packed, with date and attributes; a part that the other side has not is added or taken out. **Undo** goes back step by step, **Save**
  writes the files that changed. A text or a table that is opened from the list can be edited; its Save puts it into the archive,
  the archive's Save onto the disk. All other parts keep their bytes. Only plain zip files: the parts of a Word or
  Excel file hang together, and taking one alone could make it unreadable. Those stay to read only.
- **PDF files** (v0.109, `src/OodPdf.cls`) open in the same window: the text first, page by page, then `info.txt` (pages, title,
  dates, producer) and the pictures. Lines are found by where the letters stand, in the order the page writes
  them: columns are not put together, a table's cells are parted by blanks. Measured against pdftotext on 15 PDF files of
  LibreOffice, reportlab, matplotlib and TeX with ordinary text: 97 to 100% of the words the same; less for
  formulas and for fonts whose letters only the font file itself names. Not read: encrypted files, LZW; a scanned
  page has no text. A Word file can be compared with its PDF.
- **Three tables** (v0.109, `OodTableMerge3`, `OodTableMergeDlg`): a merge of `.csv`, `.tsv` or `.tab` opens cell by cell if one key says the
  rows apart in all three. What one side alone changed is taken; where both changed a cell, or one took out
  a row that the other changed, a person decides. Mine keeps its bytes wherever nothing of theirs is taken. Without
  such a key, or with **As text**, the merge of texts opens as before. `rexx oodcompare.rex -table mine.csv theirs.csv base.csv into.csv`
- **Bytes** that are no text are shown as dumps, to read only. Since v0.106 they are lined up
  (`src/OodByteDiff.cls`): a byte put in moves nothing else. What one side has not is `..` on the left and `--` on the
  right; a long stretch that is the same is one line that says how long. Where they part, eight bytes that both
  have are looked for in the next 128 KB; the nearest wins. At most 20,000 rows are shown.

## As code

**As code** in the window, `-code` on the command line. The texts are read by a
reader for their language (`OodSource.cls`), by the file's name or as the options
say, and token is compared with token. Light grey: the same code, laid out another
way. Yellow: the statement with a real difference, the token that differs darker.

| Language | Does not count |
|---|---|
| all | how lines are broken, indenting, empty lines, how many blanks, how a comment's words are laid out |
| Rexx | also: case outside strings, `'a'` or `"a"`, a line end or `;`, `,` and `-` that continue a line, `<>` or `\=`, a line end after THEN |
| C, C++, Java, JavaScript, JSON | also: a comma before a closing `}` (JavaScript, JSON: any bracket); C: a long string cut into pieces; JavaScript: quotes, the last `;` before `}` |
| CSS, SQL | CSS: the last `;`, `.5` or `0.5`; SQL: case outside strings and quoted names |
| COBOL, JCL | COBOL: columns 1-6 and 73-80 of a card, case, commas between operands; JCL: 73-80, where a statement is continued |
| Python | how wide an indent is (not how deep a line stands), quotes, a last comma that says nothing |
| XML, HTML | also a blank between a text and the tag next to it |
| text | line breaks inside a paragraph |

**What counts all the same.** A blank between two operands in Rexx is an operator:
`a (b)` is not `a(b)`. Likewise: a string's case and blanks, `a+ +b` against `a++b`, a
line end after JavaScript's `return`, Python's `(a,)`, a line of C's preprocessor.
**When a case is unclear, it is shown**: a layout shown as a change costs a
glance, a change hidden as layout costs a day. One exception, XML's, is in the table.

It does not know that `if (a) b;` and `if (a) { b; }` do the same, nor brackets
that change nothing, nor two JavaScript strings joined by `+`: those are other tokens.

Comments count, unless **Comments do not count either** (`-nocomments`). They are
compared beside the code, so a comment moved from the end of a line to the line above
is no difference. The lines the options leave out, the columns and case work as
before. A merge made with `-code` takes a side that only laid a stretch out anew as
unchanged there. A patch is made of the texts as they are.

## By parts (v0.101)

**Parts...** in the window of two texts, `-parts` on the command line. The texts are cut into what is
in them, and each part is compared with its namesake, wherever that stands.

| Language | Parts |
|---|---|
| Rexx | classes, methods, attributes, constants, routines, requires, resources |
| C, C++, Java, JavaScript | classes (also in classes), methods, functions |
| Python | classes, methods, functions; what is inside a function belongs to it |
| COBOL, JCL, SQL | divisions, sections, paragraphs; job and steps; what is created |
| Markdown | headings |

- A part is **changed**, **renamed** (another name, at least two thirds of its words the same, and
  not too short to say), **moved**, **only its comment**, or **only on the left** or **right**. Laid out
  another way is no difference.
- A comment straight above a part belongs to it. What stands before the first part is `(start)`.
- **The two side by side** opens the one part alone, also when it has moved; what is saved there goes
  back into its text as one edit. **Go to it** puts both texts at it.
- A part begins on a line of its own: two functions on one line count as the first.
- Code: Claude (Opus 5.6).

```
rexx oodcompare.rex -parts old/shop.cls new/shop.cls
CHANGED        146-389     146-437     method OodAndroidGen.generate
```

## Two designs (v0.102)

**Tools, Compare the form with...** in the studio, `-design` on the command line. Two forms are shown
beside each other as they look. Framed red: only on the left; green: only on the right; blue: moved
or sized; orange: another property, name or code. The list has every difference: the form's and
each control's properties, places, events, methods, variables, libraries, the tab order, texts.
A row chosen chooses its control on both, and a control chosen finds its row. **The two codes
side by side** opens an event's or method's two codes.

- A control with another name is the same one when its kind and number agree, and its text or its
  place. Otherwise one is gone and one is new.
- **Take to the left**, **Take to the right** (v0.103): the chosen difference is taken over, with **All of
  them** every one. A control comes with its properties, events and its place in the tab order; a renamed
  one also changes the code that names it. **Undo** takes a step back. **Save** keeps both forms: the one in
  the studio as one step that Undo there takes back, the other in its file. A file that has more in it than
  the designer writes is not written over. What a form refuses (a name that is taken) stays undone, and the
  reason is said.
- On the command line `-design -window` opens the window.
- `tests/t62_designtake.rex`: 60 pairs of random forms, taken over one difference at a time in any order
  and all at once, are the same afterwards; 640 more pairs were tried once (1 Jan 2027).
- Code: Claude (Opus 5.6).

## The files

| File | Has |
|---|---|
| `OodCompare.cls` | `OodCompare` (two texts), `OodMerge3`, `OodFolderCompare`, `OodCompareOptions`; no dialog |
| `OodCompareParts.cls` | `OodPartsCompare`, `oodPartsOf`; no dialog |
| `OodDesignCompare.cls`, `OodDesignTake.cls`, `OodDesignCompareDlg.cls` | two forms, a difference taken over, their window |
| `OodSource.cls` | the readers: a text as tokens, each with its line and column; no dialog |
| `OodCompareView.cls` | `OodComparePair` (two editors kept aligned), `OodMergeView`; no ooDialog |
| `OodCompareDlg.cls` | the windows |
| `oodcompare.rex` | the command line |

**How two texts are matched.** Common ends are taken off. Lines that are there
once on both sides are the anchors, in the longest order that both have; between
two of them it starts again. Where there are none, Myers' shortest edit script,
up to 300 edits; past that the stretch counts as changed. A stretch that could
stand in several places is moved to where a person would cut: before a
directive, after an empty line. In a changed block, the lines most alike stand
against each other.

**A patch hides nothing.** Whatever the options leave out, a patch is made from
the texts as they are, with a missing last line end.

## How "as code" was checked

- **What is left out is really layout.** `tests/OodRelay.cls` writes a program anew from
  its tokens alone, in a random layout. All 57 files in `src` were written anew this way
  and the designer's tests run on them: 51 of 51 passed (an earlier layout: 50 of 50, before the last test was there). `tests/relay.sh`.
- **Other people's formatters**, 30 Dec 2026, differences found line by line and as code:

| Text | Formatter | Lines | By line | As code |
|---|---|---|---|---|
| C++ (Qt renderer) | clang-format, GNU | 7944 to 17656 | 293 blocks | 0 |
| C++ (the same) | clang-format, Google, 60 columns | 7944 to 17178 | 323 | 1 (a string cut inside a word) |
| Java | clang-format, GNU | 233 to 355 | 3 | 2 (strings cut with `+`) |
| CSS | Prettier | 297 to 1455 | 12 | 2 (`-.5` to `-0.5`, a quoted value) |
| JavaScript | Prettier, 60 columns | 3090 to 9565 | 82 | 106 (brackets put in or taken out) |
| Python (argparse) | Black, 50 columns | 2690 to 4277 | 410 | 149 (brackets put in) |
| SQL | sqlformat | 19 to 20 | 1 | 0 |
| XML | xmllint | 263 to 258 | 4 | 1 (the first line put in) |

- One word changed in the restyled C++ of 17656 lines: one difference, at its line.
- `tests/t51_source.rex`: 113 checks, what is the same and what is not, language by language.
- Time: the two C++ texts 6 to 9 s, a program of 2700 lines read in 0.3 s (ooRexx, Linux).

## How it was checked

`tests/t46_compare.rex` makes random texts. For each: the blocks cover both sides
without a gap, what is called the same is the same, the rows show every line
once. `patch` makes the right from the left. Merges without a conflict are
compared with `git merge-file`. A longer run on 30 Dec 2026: 1500 of 1500 patches
applied, 426 of 426 merges the same text as git's. `tests/t48_compareview.rex`:
240 random pairs merged in the editors, either way, end the same.
A key pressed in a comparison of two texts of 5000 lines takes 0.07 s
(ooRexx, Linux).
