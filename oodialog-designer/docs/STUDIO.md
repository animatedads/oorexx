# OodStudio: the native designer, phases 1 and 2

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

## Phase 2: code (v0.38)

Below the form, a tree and the code editor:

- **The tree** lists the form and each control, with their events under
  them, then the form's own methods and "(new method)". An event with code
  is marked `*`. The marks come up to date when the tree is built again
  (after a control is added, removed or renamed, after Open or New).
- **Opening code.** Choosing an event opens its code in the editor and
  selects its control on the form. A double click on a control on the form
  opens its first event. "(new method)" asks for a name (an InputBox) and
  opens an empty method.
- **The editor** is OodRichEdit with ooRexx (`oodUseRexx`): colours,
  completion and tooltips. Its scope is read from the design's generated
  program, so completion knows the form's methods and accessors. The status
  line shows the method's line (`::method on_btn1_clicked`) and the
  arguments ooDialog passes it.
- **Keeping the code.** It goes back to the design (`setEventCode`,
  `setMethod`) when another event or method is opened, and on Save. The
  design cleans it as the page does (trailing blanks, a line starting with
  `::` refused with the design's reason).
- Escape goes to the editor first (its list, tooltip or find bar), then the
  canvas and the grid.

`tests/ood/st02_code` covers it:
- choose CLICKED in the tree;
- click in the editor and type a line;
- File, Save; File, Exit.

It checks that the tree had 11 nodes, and that the code and an existing
method read back from the saved file.

## Not done yet

- The tree's `*` marks are not refreshed while typing.
- Boston Crab findings in the editor (the page shows them); the event
  thread setting (background) is not in the studio yet.
- Run and trace: phase 3.
- Libraries, Plugins, Strings, source control and the bound-data settings:
  phase 4.
- A control's styles (`opts`) are edited as text, with the allowed words in
  the help line, not as check boxes.
- Undo.
- Copy and paste.
- Tab order.
- Menu items and timers are added but not listed anywhere yet.
