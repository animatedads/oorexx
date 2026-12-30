# Comparing and merging

- **Architecture:** Tom Dyer
- **Design and code:** Claude (Opus 5.6), designer v0.90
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
  Save, Report (an `.html` page, or a patch). The strip at the right is the
  whole text; a click goes there. Copying is an edit: Ctrl+Z takes it back.
- **A merge** (`OodMergeDlg`): mine and theirs above, the result below. What
  only one side changed is in the result already. A conflict stands there
  between git's marks until one of Take mine, theirs, both, base is pressed, or the
  person writes it. The result is an editor; what is written elsewhere stays when
  a choice is made. Saving with marks left asks first.
- **Two folders** (`OodFolderCompareDlg`): the bytes decide, not the times. A
  file opens side by side, or is copied over (asked before one is replaced).
  Nothing is ever deleted. `.git`, `.svn` and `CVS` are left out.
- Bytes that are no text are shown as dumps, to read only.

## The parts

| File | Has |
|---|---|
| `OodCompare.cls` | `OodCompare` (two texts), `OodMerge3`, `OodFolderCompare`, `OodCompareOptions`; no dialog |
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

## How it was checked

`tests/t46_compare.rex` makes random texts. For each: the blocks cover both sides
without a gap, what is called the same is the same, the rows show every line
once. `patch` makes the right from the left. Merges without a conflict are
compared with `git merge-file`. A longer run on 30 Dec 2026: 1500 of 1500 patches
applied, 426 of 426 merges the same text as git's. `tests/t48_compareview.rex`:
240 random pairs merged in the editors, either way, end the same.
A key pressed in a comparison of two texts of 5000 lines takes 0.07 s
(ooRexx, Linux).
