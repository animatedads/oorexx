# Code layout (v0.63)

Architecture: Tom Dyer. Code: Claude (Opus 5.5).

## Why

Every developer has a view on how code is laid out. The designer does not
pick one for everybody. It lays code out by a layout file of rules, ships a
few common ones, and lets each person and each project choose.

## A layout file

`name.layout.txt` holds lines of `rule = value`. Blank lines and `--`
comments are passed over. A rule the file does not set keeps the designer's
own.

| Rule | Values | What it does |
| --- | --- | --- |
| `name`, `description` | text | how it is offered |
| `indent.width` | 0, 1, 2 ... | spaces a level (a tab's width with tabs) |
| `indent.tabs` | yes, no | a tab a level |
| `tab.width` | 0, 1, 2 ... | how wide a tab is taken to be |
| `indent.do` | yes, no | a DO or LOOP's body a level in |
| `indent.end` | outer, body | END under its DO, or with the body |
| `indent.select` | yes, no | WHEN and OTHERWISE a level in under SELECT |
| `indent.then` | yes, no | an instruction on the line after THEN or ELSE a level in |
| `indent.continuation` | 0, 1, 2 ... | spaces more for a line continued from the one before (`,` or `-`) |
| `indent.method` | 0, 1, 2 ... | levels for a method's or routine's body under its directive |
| `indent.label` | left, code | a label at the left edge, or with the code |
| `comments.indent` | code, keep | a comment alone on a line indented with the code, or left as it is |
| `keywords.case` | keep, lower, upper, capital | the case of the instructions' keywords |
| `space.after.comma` | keep, one | one blank after each comma outside strings and comments |
| `blank.lines.max` | -1, 0, 1 ... | blank lines together at most (-1: as written) |
| `trailing.blanks` | strip, keep | blanks at the ends of lines |

A rule the designer does not know, or a value a rule cannot have, is
refused. The refusal names the line, and for a value says what it may be.

## The layouts shipped (`layouts/`)

| Id | Name | In short |
| --- | --- | --- |
| `designer` | ooDialog Designer | two spaces, END under its DO, keywords as written: what the designer writes |
| `oodialog` | ooDialog sources | three spaces, a method's body a level in, as ooDialog's own classes are laid out |
| `capitals` | Capitals | keywords in capitals, three spaces, one blank after a comma |
| `lowercase` | Small letters | keywords in small letters, two spaces, one blank after a comma, one blank line at most |
| `tabs` | Tabs | a tab a level |
| `endbody` | END with the body | END indented with the block's body, three spaces |

Your own layouts go in `~/.ood-layouts` (a copy of a shipped one, changed in
any editor). They are offered with the rest.

## Which layout is used

1. **The project's**, when it has one: `layout use=ID` in its `.oodproj`
   file. A team's code is laid out one way.
2. **Else the person's**: `OOD_LAYOUT`, or the first line of
   `~/.ood-layout`. Each holds a layout's id or a layout file.
3. **Else the designer's own.**

Code > Code layout... lists the layouts and shows the chosen one's rules.
**Use it for me** keeps it in `~/.ood-layout`; **Use it for this project**
puts it in the project.

## Laying code out

- **Code > Lay out this code:** the open event or method. It is one edit,
  so Undo takes it back.
- **Code > Lay out all the form's code:** every event and method.
- **From the command line:**

      rexx tools/oodlayout.rex --layout capitals --check src/*.cls
      rexx tools/oodlayout.rex --layout oodialog --write MyDialog.rex

  - `--check` exits 1 when a file is not laid out so (for a commit hook or
    a build). `--write` replaces each file that changes.
  - With neither, the laid-out text goes to standard output.
  - Progress goes through the estate's logging framework when
    `ESTATE_PACKAGES` has `oorexx_logging_v0.7`.

## What it never changes

A layout changes only:
- blanks at the start and end of lines;
- the case of instruction keywords;
- a blank after a comma;
- how many blank lines stand together.

Strings and comments are never touched. The lines of a block comment that
spans lines are kept as they are.

It checks this every time. The code's signature must be the same after:
every character outside blanks (keywords' case aside), strings and comments
exactly, and each line's end. If it is not, the layout is refused and the
code is left as it was.

As a trial, every one of the designer's 44 class files was laid out with
`oodialog`:
- each still compiled;
- the whole test suite passed on them;
- laying them out again changed nothing.

## Not yet

- The program the designer writes keeps its own frame (two spaces under each
  method). The layout applies to the code in events and methods.
- The page designer has no layout menu yet.
