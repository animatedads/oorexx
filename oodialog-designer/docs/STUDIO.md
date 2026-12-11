# OodStudio: the native designer, phase 1

Architecture: Tom Dyer. Code: Claude (Opus 5.5).

```
rexx oodstudio.rex [designer program]
```

A main window in ooDialog that edits the same design as the browser page,
through the same model (`OodDesign`). It is built from the kit in
`COMPONENTS.md`.

| part | what it does |
|---|---|
| menu bar | **File**: New, Open..., Save, Save as..., Exit. **Edit**: Delete, Select all. **Layout**: align left, top, right and bottom, same width and height, snap to grid. **Help**: About. |
| palette (a list box) | Choose a kind, then click on the form to place it (Esc cancels). A double click places it at the top left. A menu item or a timer has no place on the form: choosing it adds it at once. |
| form (OodFormCanvas) | Select, move, resize, band select, resize the form, arrow keys. Every change goes to `setGeometry`, which keeps controls inside the form, and the canvas follows the design. |
| properties (OodPropertyGrid) | With one control selected: its properties (`propNames`), with the designer's own labels. x, y, w and h are numbers; checked, groupstart, resizable, erase, enabled and grayed are yes/no; role is a choice. Otherwise: the form's properties. Each change is the design's `setProp` (or `setGeometry`), and its refusal is shown under the rows. |
| status line | What was done, or what to do next. |
| splitters | Palette \| form \| properties, each bar draggable. The window can be resized. |

The title shows the form's name, the file, and `*` when the design has
unsaved changes. Save writes `design~generate`, the same program the page
writes, which the page and `OodDesign~fromSource` read back.

`OodStudioBridge` (`OodStudioBridge.cls`) is the part with no dialog. It
gives the canvas its items and the grid its properties, and turns their
changes into the design's calls. `tests/t18_studio.rex` tests it with 17
checks.

`tests/ood/st01_studio` goes end to end, with one set of steps for the page
and Qt:
- open a written design;
- choose Check box in the palette and click on the form;
- set its text in the grid;
- drag the button;
- File, Save; File, Exit.

The program then prints the design and the saved file read back.

## Not in phase 1

- Event code (double click on a control): phase 2, with OodRichEdit.
- Run and trace: phase 3.
- Libraries, Plugins, Strings, source control and the bound-data settings:
  phase 4.
- A control's styles (`opts`) are edited as text, with the allowed words in
  the help line, not as check boxes.
- Undo.
- Copy and paste.
- Tab order.
- Menu items and timers are added but not listed anywhere yet.
