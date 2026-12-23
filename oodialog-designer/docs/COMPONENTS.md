# The native designer's components (v0.1)

Architecture: Tom Dyer. Code: Claude (Opus 5.5).

These are the first pieces of the designer written in ooDialog itself (see
`NATIVE_PLAN.md`). Like OodRichEdit and OodFlowChart, they use only upstream
ooDialog calls. Each one is drawn on an owner-drawn push button, takes the
mouse through the Mouse class, and takes the keys through a 1x1 edit (a key
proxy). So they run on Windows, ooDialog/WASM and the Linux Qt6 renderer.

| file | what is in it |
|---|---|
| `OodSurface.cls` | `OodSurfaceControl` (the base: paint, mouse, keys, focus), `OodGfx` (fill, frame, line, text, ellipse, fitted text) with an `OodGfxCache` of pens, brushes and fonts, `OodSurfaceLink` (a control's way back to its dialog: redraw, size, capture, cursor, focus) |
| `OodSplitter.cls` | `OodSplitPane`, `OodSplit`, `OodSplitBar`, `OodSplitter`, `OodSplitPlacer` |
| `OodPropertyGrid.cls` | `OodProperty`, `OodPropertySet`, the editors (`OodTextEditor`, `OodNumberEditor`, `OodChoiceEditor`, `OodBoolEditor`, `OodColourEditor`), `OodPropertyGrid` |
| `OodFormCanvas.cls` | `OodCanvasItem`, `OodCanvasModel`, `OodItemPainter`, `OodClassicPainter`, `OodFormCanvas` |
| `OodSurfaceDlg.cls` | the dialog's side: `OodSurfaceHost`, `OodSplitterHost`, `OodPropertyGridHost` |

The dialog's side is in a file of its own because it needs `ooDialog.cls`
(for `.Mouse` and `.Point`), and the controls are tested without a dialog
(`tests/t17_components.rex`).

```rexx
::class MyDialog subclass UserDialog inherit OodSurfaceHost OodSplitterHost OodPropertyGridHost
::requires "OodSurfaceDlg.cls"
```

## A control on a surface

```rexx
-- defineDialog
self~defineSurface(100, x, y, cx, cy, "canvas", 101)     -- 101: its key proxy (0: no keys)
-- initDialog
self~attachSurface(100, aControl, 101)                   -- answers its OodSurfaceLink
```

A control is a subclass of `OodSurfaceControl` and answers to these methods,
each a no-op by default:

- `paint(gfx, w, h)`
- `mouseDown(x, y, keys)`, `mouseMove(x, y, keys, down)`, `mouseUp`,
  `doubleClick`, `rightClick`
- `wheel(delta, keys)`
- `key(code, shift, control, alt)` and `typed(text)`
- `setFocused(flag)` and `takeEscape`

`keys` holds `SHIFT` and `CONTROL`. The control calls `self~redraw` when it
has changed, and `link~capture` when a drag starts.

- **The mouse.** The host gives a control the keys on a click. It releases
  the mouse on every button release. It does not capture the mouse on a
  press: a control captures it only when a drag begins (a bar does so at
  once).
- **Escape.** Escape in a key proxy is also the dialog's IDCANCEL. A dialog
  whose controls should take Escape first says so in its own `cancel`:
  `if self~surfaceTookEscape then return 0` then `forward class (super)`.
  `surfaceTookEscape` asks each control's `takeEscape` (an open editor, a
  drag, a selection). A menu's Exit calls `cancelNow`, which goes past the
  controls.
- **Unguarded methods.** Every method of these controls is unguarded, as the
  flow chart's are. With guarded methods, a paint that arrived while another
  handler held the object's lock deadlocked in the page.

## OodSplitter: panes a user can resize

A layout is a tree. An `OodSplit` holds two parts and the bar between them;
each part is an `OodSplitPane` or another split.

- `OodSplit~new(direction, first, second, position, barId)`
  - `direction`: `V` puts the parts side by side, `H` one above the other.
  - `position`: pixels, or a fraction such as 0.3.
- `keep` decides what a resize does: `FIRST` keeps the first part's size,
  `SECOND` keeps the second's, `RATIO` (the default) keeps the share.
- `minFirst` and `minSecond` (30 pixels by default) hold both a drag and a
  resize. The bar is 6 pixels (`barSize`).
- A pane holds dialog controls. `add(item, x, y, w, h, anchors)` places an
  item at an offset. Its anchors (`L T R B`) are the pane edges it keeps its
  distance to after the first layout: `LTRB` stretches it, the default `LT`
  keeps its size. `fill(item, margin)` covers the pane.
- An item is a dialog control (moved with `moveTo` and `resizeTo`; an Edit's
  `setRect` is its formatting rectangle, not its place), or anything with
  `placeAt(x, y, w, h)`.
- `OodSplitter~new(root)`:
  - `margins` ("left top right bottom") are kept out of the client area;
  - `listener~splitMoved(splitter, split)` is told when a bar is let go;
  - `pane(name)` and `split(barId)` find parts.
- `defineSplitBar(id, name)` at `defineDialog`, then `attachSplitter(sp)`
  after. That attaches the bars, lays the tree out in the client area, and
  follows the dialog's resizes (`connectResize`).
- After every layout the host redraws every surface: the page and Qt do not
  repaint an owner-drawn control that was moved or resized.

## OodPropertyGrid: name and value rows, edited in place

- `OodProperty~new(name, label, kind, value, category, choices)`. Each
  property also has `readOnly`, `help` (shown under the rows), `min`, `max`
  and `data`.
- Kinds and their editors: `TEXT`, `NUMBER`, `CHOICE` (choices as
  `value=label`), `BOOL` (a check box), `COLOUR` (`#rrggbb` or a colour's
  name, shown with a swatch).
- `grid~setEditor(kind, editor)` replaces an editor or adds a kind. An editor
  (`OodPropertyEditor`) answers to `display`, `paintValue`, `click`, `begin`,
  `validate` and `parse`. TEXT, NUMBER and COLOUR edit in an Edit moved over
  the cell; CHOICE in a ComboBox; BOOL toggles on a click or Space.
- Categories are shown when there is more than one, and can be folded.
- The divider between names and values can be dragged.
- The listener:
  - `propertyChanging(grid, prop, new)` answers `.true`, or `.false` or a
    reason to refuse the change; the reason is shown under the rows;
  - `propertyChanged(grid, prop, old)`;
  - `propertySelected(grid, prop)`.
- Keys on the grid: Up, Down, PgUp, PgDn, Home and End move the selection;
  Enter or F2 edits; Space toggles; Left and Right fold and unfold; typing a
  character starts editing with it.
- Keys in an editor: Enter keeps the value, Esc drops it, and Up and Down
  keep it and move.
- The in-place Edit is MULTILINE, so Enter is a key and does not press the
  dialog's default button.
- `definePropertyGrid(id, x, y, cx, cy, proxyId, editId, comboId, barId, name)`
  at `defineDialog`, then `attachPropertyGrid(id, grid)`.

## OodFormCanvas: the form being designed

- `OodCanvasModel~new(formW, formH, title)` holds the form and its
  `OodCanvasItem(id, kind, x, y, w, h, text)` items, in dialog units.
- `unitX` and `unitY` (1.5 and 1.625: MS Shell Dlg 8 at 96 dots an inch) and
  `originX` and `originY` place the form on the surface in pixels. Item
  places are therefore the same on every platform.
- Items are drawn by painters chosen by kind. `OodClassicPainter` draws the
  designer's kinds the Windows way; `setPainter(kind, painter)` adds or
  replaces one.
- **The canvas never owns the design.** Every change it makes (MOVE, RESIZE,
  FORM, ALIGN) is offered to `canvasChanging(canvas, what, changes)` first,
  and put back if the listener refuses. It is then told to
  `canvasChanged`. `changes` holds `.array(item, oldRect, newRect)`.
- The canvas also tells `canvasSelected`, `canvasOpen` (a double click),
  `canvasDelete` (the Delete key; the listener removes the items and calls
  `refresh`), `canvasMenu` (the right button) and `canvasDrop` (`dropKind`:
  a kind from a palette).
- **The mouse:**
  - a click selects; Ctrl adds or removes; Shift adds;
  - a drag moves the selection on the grid (`grid`, 4 units; 0 for none);
  - the handles of a single selection resize it;
  - a drag on the empty form draws a band that selects what it touches;
  - the corner handle resizes the form.
- **Keys:**
  - arrows move by a unit, Ctrl+arrows by a grid step, Shift+arrows resize;
  - Delete, Ctrl+A, Tab and Shift+Tab;
  - Esc clears the selection.
- `align(LEFT TOP RIGHT BOTTOM HCENTRE VCENTRE WIDTH HEIGHT SIZE)` aligns
  the selection to its primary (the last item selected). `nudge` and `grow`
  move and size it from a program.
- Locked items have no handles and are not moved.

## Tests

- `tests/t17_components.rex`: 65 checks, with no dialog.
- `tests/ood/ns01_shell`: the three together in one dialog. A click selects
  a control on the canvas and the grid shows it. A drag moves it, and the
  grid follows. The grid edits its text, and the canvas follows. The bar is
  dragged. One set of steps runs on ooDialog/WASM v0.36.0 and on Qt6
  v0.17.0.

Three things the steps work around, each reported to its lane:
- in the page, a click on another surface soon after a drag can be lost;
- the page and Qt do not repaint an owner-drawn control after it is moved
  or resized (the host repaints);
- on Qt, a multi-line edit's selection cannot be set (`EM_SETSEL`), so the
  steps press Ctrl+A in the editor.

## Not done yet (v0.1)

- Keyboard focus by Tab between the components (each takes the keys on a
  click).
- The canvas has no scrolling or zoom, and no snap lines to other items.
- A colour chooser dialog.
- Grid rows taller than one line.
- Splitter bars cannot be moved with the keys.
- None of it has been run on Windows.
