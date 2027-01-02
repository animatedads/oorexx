# ooPaint: natural-media painting in ooDialog (v0.12.1)

Architecture: Tom Dyer. Code: Claude (Opus 5.5) and Claude (Sonnet 5.6). This README written by Claude (Opus 5.5); the v0.11.0 and v0.12.0 parts (undo of Dry and Clear; the edges of photos) coded and written by Claude (Sonnet 5.6).
Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project. Licence: CPL 1.0, as ooDialog.

ooPaint is a paint program built only from ooDialog's own classes: a UserDialog with a
UserMenuBar, owner-drawn buttons for the canvas and the palette, the Mouse class, scroll bars,
combo boxes, a list box, track bars, FileNameDialog, MessageDialog and GDI drawing. It is meant to run unchanged wherever ooDialog runs: Windows,
the browser (ooDialog/WASM) and Linux (the Qt6 renderer). It aims at the natural-media
programs (ArtRage, Rebelle, Painter) rather than at pixel editors: the paint mixes, runs, dries
and has thickness.

The window can be sized: the canvas, its scroll bars, the palette and the status follow it
(ResizingAdmin), and the panel keeps to the right. The picture is 1200 x 800 pixels, larger
than the window; the scroll bars and the mouse wheel (with Shift: sideways) move the view.

    rexx ooPaint.rex          a blank canvas
    rexx ooPaint.rex demo     the demo picture, painted from commands

| File | |
|---|---|
| `ooPaint.cls` | the model, brushes, media, mixers and renderers; it does not need ooDialog |
| `ooPaint.rex` | the ooDialog program: the dialog, the palette, the layer panel |

## Menus and files

| Menu | |
|---|---|
| File | New..., Open..., Save, Save as..., Export SVG..., Exit |
| Edit | Undo, Dry all layers, Clear layer |
| Layer | New paint layer, New sketch layer, Import sketch picture..., Delete layer, Move up, Move down, Show or hide, Show the sketch |
| Brush, Medium, Mixing | made from the registry, as the combo boxes are; the two stay in step |
| Help | Paint the demo, About ooPaint |

**File, New... (v0.8.0)** asks the picture's size: a list (landscape 1200 x 800, the first
picture's size; portrait; square; screen 1920 x 1080; A4 portrait and landscape at 150 dpi) fills
the width and height, which can be typed; 200 to 4000 pixels each way (larger is a grid of 1.8
million cells a layer). The dialog starts at the current picture's size; Cancel changes
nothing, and the question about unsaved work comes after the size. The size is saved in the
`.oop` file (`SIZE`). A picture smaller than the window lies at the top left on a grey desk:
the renderer lays the desk beside and below the paper when it is done (`DCRenderer~desk`), so
a stroke carried off the paper shows only on the paper.

The title bar names the file. New, Open, Exit, Close and Escape ask before work that is not
saved is lost (MessageDialog, Yes / No / Cancel). A picture is saved as its record (`.oop`,
plain text). In the browser the program's files are in the page's memory, so Save and Export
also hand the file to the user (`.oodn~deliver`): the panel's Save button puts it on the user's
own computer.

**Files dropped on the window (v0.6.0).** Where the dialog class has `connectDropFiles` (the
port's addition from v0.38.0, and the Qt6 renderer; Windows' ooDialog has no file drop, so
there ooPaint does not connect it), a file dragged from the desktop onto ooPaint is:

- an ooPaint picture (its first word is `OOPAINT`): opened, after the usual question about
  unsaved work. One picture a drop: the first.
- a picture ooPaint reads (BMP, PPM, PGM; in the browser JPEG, PNG, GIF and WebP too): traced
  onto a new sketch layer, as Layer, Import sketch picture does.
- anything else: named in the status line, with what is wrong; nothing changes.

In the browser the port gives a copy of the file under `/drop/`; ooPaint deletes the copy when
it is done with it. So in the browser this is the way to bring a picture or a saved `.oop` in
from the user's computer.

## Sketch layers

A sketch layer lies over the painting like a tracing on a light box. It is always above the
paint layers and is drawn through its opacity (70%) over whatever is painted under it, so it
stays in sight while the painting goes on. It takes no part in the paint: nothing mixes with it
and the eyedropper does not see it. Choosing a sketch layer gives the Pencil (sepia, thin);
choosing a paint layer gives the paint tool back. "Show the sketch" hides and shows every
sketch layer.

While a stroke is made on a paint layer, the sketch is laid over again where the stroke has
just painted (`overlaySketch`), from the sketch's recorded marks, blended with the paint as it
is now. The marks of a sketch are recorded in their own colour, not in the blend.

### Importing a sketch picture

Layer, Import sketch picture... reads a picture of a line drawing and traces it into pencil
strokes on a new sketch layer, in the picture's own ink colour (`SketchTracer`):

1. A coarse look finds the drawing: edge rows and columns that are 85% dark (a letterbox, a
   screenshot's black bars) are cut off.
2. The drawing is sampled onto a grid of 2-pixel cells, fitted to the picture and centred.
3. Ink is what is darker than Otsu's threshold.
4. The ink is thinned to a skeleton one cell wide (Zhang and Suen).
5. The skeleton is walked into lines between its ends and junctions; spurs of five cells or
   fewer are dropped; each line is simplified (Ramer, Douglas and Peucker).
6. Areas of solid ink at least seven cells across are hatched at 45 degrees.

**Photos of a sketch on paper (v0.5.0).** A phone photo of pencil on paper has shadow, uneven
light and grey paper, and its pencil is faint: Otsu's threshold then takes the shadow for ink.
The first, coarse look measures the paper: the 90th-percentile grey of each block that has
paper in it. If those levels spread by more than 16 between the 10th and 90th percentile
blocks, or their median is under 200, the picture is taken as a photo, and:

- the greys are divided by the paper's grey around them (the block levels, gaps filled from
  their neighbours, smoothed by a box of the block's size): the light is flattened;
- ink is what is darker than the flattened paper's median by five median deviations (24 at
  least), since a sparse sketch has too little ink for Otsu's two classes;
- the pencil's colour comes from the flattened greys, twice as far from the paper as the
  photo shows it, in graphite grey.

For every picture, since v0.5.0: each cell is the darkest of 2 x 2 points, so a line thinner
than a cell is kept; the ink grows by one cell before thinning, which bridges the gaps of a
faint line; and the ink's colour keeps its hue but is made twice as far from white as the ink
found (a sketch is a guide and must read; the layer's opacity lightens it). The test drawing
traces to 128 lines and 132 hatches (157 and 121 in v0.4.0), the screenshot to 425 and 274
(461 and 253).

**One line a diagonal (v0.6.0).** Two faults made a diagonal several short lines, or none:

- A picture smaller than the document was sampled at 2 pixels a cell whatever its size, so a
  300 x 200 picture had four cells a pixel and a diagonal became a staircase six cells wide.
  A cell is now one picture pixel at least (the step grows to the scale).
- Thinning leaves a diagonal as a staircase of single cells; at each step one cell touches the
  cell before it and the two after, so it counted three neighbours and the walk cut the line
  there and dropped the short pieces. Before the walk, `unstair` takes away each cell whose
  neighbours touch one another without it (one group, eight ways). What it joined stays
  joined; line ends and the middles of lines stay.

A 300 x 200 house with a roof of two diagonals traces to 9 lines (26 before, one roof line
lost); the test drawing to 24 lines and 27 hatches, its circles whole; the screenshot to 268
lines (425). After an import the view is centred on the sketch.

Each line is an ordinary `StrokeCommand`, so the record needs no picture afterwards, and the
whole import is one step of undo. Pictures are read in ooRexx by registered readers that look
at the content, not the name: BMP (8, 24 and 32 bits, uncompressed) and PGM / PPM (binary,
8 bits). A JPEG or PNG is converted first, for example:

    magick sketch.jpg sketch.bmp

A 2340 x 1080 screenshot of a sketch traced in 2.8 s (WASM interpreter on Node, JavaScript
kernels; 18.7 s in v0.3.0): 461 lines and 253 hatching strokes. The status line and Help, About
say which kernels did the work.

## How it is built

**Vector record.** Every stroke is a `StrokeCommand`: tool, colour, random seed and the
pointer's points with their timing. A stroke is played the same way live and in a replay
(`begin`, `addPoint` for each point, `finish`), so a replay gives the same marks. Undo, layers,
saving (`.oop`, plain text) and SVG export are all replays of the record.

**Pseudo bit-level surface.** Each layer has a `PigmentGrid`, one cell per 3 pixels, holding
the paint's colour, wetness and thickness. The physics runs on the grid. `DryCommand` and
`ClearCommand` act on the grid alone.

**Families, each registered by name in `PaintRegistry`.** The dialog fills its lists from the
registry. A new brush, medium or mixer is one class and one `register` call.

| Family | Classes | What a member decides |
|---|---|---|
| `PaintBrush` | `RoundBrush`, `BristleBrush`, `FlatBrush`, `AirBrush` | the marks (discs, segments) a stroke sample makes |
| `PaintMedium` | `OilPaint`, `Watercolour`, `Chalk`, `PaletteKnife`, `Eraser` | each mark's colour, what it picks up, what it leaves on the grid |
| `PigmentMixer` | `KubelkaMunkMixer`, `RgbMixer` | how two colours mix |
| `PaintRenderer` | `DCRenderer`, `SvgRenderer`, `NullRenderer` | where the marks go |
| `PaintCommand` | `StrokeCommand`, `DryCommand`, `ClearCommand` | one entry of the record |
| `PaintKernels` | `JsKernels`, `RexxKernels` | who does the tracer's whole-grid raster work (sample, histogram, crop, ink mask, solid, thin; since v0.5.0 paper levels, flatten, grow) |

## Natural behaviour

- **Pressure** is simulated from the pointer's speed (fast is light). A stroke tapers in, and
  flicks out along its last direction when the button is released.
  The time of a point is when the program took the mouse event, and on a busy machine events
  queue and are taken a millisecond apart, which read as a flick and laid thin paint (one
  t43 run counted 39 green pixels where 115 to 565 are usual). Since v0.7.0 a point taken
  less than 6 ms after the last (pointer moves come at the display's frame rate, never closer)
  keeps the brush's last speed. A replay applies the same rule to the recorded times.
- **Bristles.** The bristle brush is a row of bristles across the direction of travel. Each
  bristle has its own thickness, carries slightly different paint and runs dry at its own rate.
  A loaded brush paints a solid band; a tired one only touches the ridges of the canvas weave
  (dry brush).
- **Oil.** Into wet paint the colours mix on the canvas, and the brush picks up what it
  touches, so its colour drifts along the stroke. Paint builds thickness: each bristle track
  throws a shadow, and light catches thick ridges.
- **Watercolour** is a transparent film over what is there, so washes darken as they are
  layered. Within one stroke each cell is glazed once over what it held before the stroke, so a
  wash is even. Pigment gathers at the edge: at the end of a stroke the rims of all its dabs are
  drawn and then all their fills, so only the outer edge keeps a darker rim. A new wash blooms
  into wet paint, pigment granulates in the paper's hollows, and on a tilted canvas heavy wet
  paint runs down and ends in a bead.
- **Chalk** marks only the ridges of the paper, more of them the harder it is pressed.
- **The palette knife** carries no paint: it picks up the layer's paint, drags and smears it,
  and flattens the impasto.
- **Drying.** Paint loses half its water every 15 seconds; Dry dries every layer at once.
- **Pigment mixing.** `KubelkaMunkMixer` turns each channel's reflectance into K/S, mixes in
  proportion and turns the result back. Blue over wet yellow gives green; in the test, 585
  green pixels at the crossing against 0 with `RgbMixer`, which averages light as a pixel editor
  does. Three channels stand in for the spectrum. This is an approximation, not the spectral
  model of Krita or Mixbox.
- **Palette.** Twelve paints by their pigment names. Left click loads a paint, right click mixes
  a third of it into the brush, and a right click on the canvas picks up the colour shown there.

## The view

`CanvasView` shows the part of the picture from `ox, oy` at the window's top left. The
pointer's window points become picture points there, and `DCRenderer` draws in picture
coordinates, minus the view's offset. Marks wholly outside the view are not sent.

Every command keeps the marks it drew, with their final colours. A scroll, a resize or a paint
event draws the view again from those marks, without working the paint again. For the demo at
1200 x 800 that is 9,187 marks: 0.33 s to draw from the record against 4.84 s to replay
(WASM interpreter on Node).

The view's size is measured again at each paint event, scroll, wheel and size event. On the port
a control's size can change after initDialog, as the page lays the dialog out again.

## Layers and repainting

Layers have a name, visibility and opacity; mixing happens within a layer. GDI has no alpha, so
opacity, glazing and soft edges are computed by the media and drawn as plain colours.

A repaint draws only what touches the region that changed. The commands whose boxes meet the
region are found, the region is grown by their boxes until no other command meets it, and it is
cleared to the paper. The layers are then drawn bottom first:
- The layer that changed is rebuilt from its record: all its commands are worked, and those
  found are drawn.
- A layer above it is rebuilt the same way where it holds a command found, because its glazes
  and opacity were mixed with what lay underneath. A sketch layer is not: its marks are kept in
  their own colour and blended as they are drawn, so they never mixed with what lay under them
  (v0.9.0).
- Every other layer draws the commands found from their recorded marks.

**Undo in place (v0.9.0).** Rebuilding the layer was nearly all of an undo's time: undoing a
stroke on the demo's paint layer worked its 13 strokes again (2.08 s under Node with a renderer
that draws nothing; 10,000 drawing calls cost far less). Now a stroke made with the pointer
keeps a journal: while it paints, its layer's grid notes each cell's colour, wetness,
thickness and wet flag before the cell's first change (`PigmentGrid~startJournal`, `note`,
`stopJournal`); the layer's drying clock and its command count are kept with it. Undoing that
stroke, when it is the last command on its layer, puts the cells back
(`PaintDocument~undoInPlace`) and only draws: the layer is not dirty, it is the lowest that
changed. Anything else (a stroke from a loaded file, a journal no longer kept) is undone by the
rebuild, as before. Journals are kept for the last 16 commands (a stroke is one; Dry all layers
is one per layer).

**Dry and Clear (v0.11.0).** Undoing Dry all layers used to leave the layers dry: the step left
the record but nothing put the water back. Each layer's Dry now keeps a journal of the cells it
dries, and the undo restores them; no colour changes, so nothing is drawn. Clear throws the grid
away, so it keeps a snapshot of the whole grid (`PigmentGrid~snapshot`, `restoreSnapshot`); its
undo puts the grid back and draws, without working the layer again (0.68 s in Chromium for the
demo's paint layer, one run). `undotest` (below) checks that after two strokes, oil and eraser, are undone in place
every cell's colour, wetness and thickness, the wet cells and the drying clocks are as in a
picture that never had them, and the same after Dry all layers and after Clear are undone.

Undo of a stroke on the demo picture (t42), measured on this machine: 2.29 s on v0.8.0, 0.67 s
on v0.9.0 in Chromium, 0.74 s in Firefox 155 and in WebKit 26.6; what is left is the drawing of
the 3,763 marks in the region. Under Node, the undo test: 0.07 to 0.17 s in place against 1.45
s by rebuilding. Undo, show/hide, opacity,
clear, the eraser and a stroke under other layers all repaint this way. `regiontest` (below)
checks that every grid cell after a region repaint equals a full replay.

## Accelerated work (v0.4.0)

The time went to loops over whole grids, not to maths functions. Profiled on the WASM
interpreter under Node, square roots and other scalar maths were about 2% of a replay or a
trace. So the acceleration is in two places.

**Raster kernels for the tracer.** `PaintKernels` is a family like the others, registered in
`PaintRegistry` in order of preference. `PaintKernels~best` takes the first that loads and
passes its self-test:

| Provider | Where it loads | How |
|---|---|---|
| `JsKernels` | ooRexx/WASM: the browser's worker, Node | each kernel is one JavaScript function built once through `js.cls`; a whole grid goes over as one string and comes back as one |
| `RexxKernels` | everywhere | the same kernels in ooRexx, on byte strings (one byte a cell) rather than arrays |

Each kernel works one grid: sample the picture to greys, histogram, crop the dark edges, ink
mask, solid areas, thinning. The walk, simplification and hatching stay in ooRexx; they are
small. The providers give the same bytes; `tests/kerneltest.rex` checks every provider that
loads against `RexxKernels`, and a trace with either gives the same strokes. A new provider (a
native library on Windows or Qt, or the estate's Foreign Runtime) is one subclass and one
`registerKernels` call.

**Disc offsets in the grid.** A mark paints the cells within its radius. `PigmentGrid` now keeps
each disc's cells by radius, to the half pixel, as offsets from the centre cell, so a disc is
measured once and then added as offsets. This is plain ooRexx and applies on every platform.
Cells are now chosen centre to centre from the cell under the mark, so a record made in v0.3.0
replays to very slightly different marks; files still load.

**Not accelerated, by choice.** Scalar maths (`paintSqrt` and the like) stays in ooRexx. A
square root through rxmath took 90 µs here against 23 µs for the ooRexx Newton version. A call
into JavaScript costs about 70 µs, so per-cell calls lose. And the ooRexx arithmetic gives the
same digits on every platform, which keeps a replay deterministic across Windows, the browser
and Qt; a platform library would not promise that.

## Measured on ooDialog/WASM (headless Chromium)

| | |
|---|---|
| v0.1.0, demo at 600 x 400, port v0.36.0 | 6,075 marks; full repaint 4.8 s (about 1.6 s of it Rexx; one page call per GDI call, about 0.45 ms each) |
| Port v0.37.0 (batched drawing) | the port lane measured ooPaint's full repaint at 5.9 s for 12,161 marks, against 11.3 s before |
| v0.2.0, demo at 1200 x 800 | 22 commands, 9,187 marks; replay 4.84 s, redraw from the record 0.33 s (WASM interpreter on Node) |
| v0.2.0, undo of the last demo stroke | 1.7 to 2.1 s in the browser |
| v0.9.0, undo of a stroke on the demo picture (t42) | 0.67 s in Chromium, 0.74 s in Firefox and WebKit; 2.29 s on v0.8.0 |
| v0.4.0 against v0.3.0, WASM interpreter on Node | demo replay 2.41 s (4.68 s); trace of the 2340 x 1080 screenshot 2.80 s (18.74 s); trace of the test sketch 0.72 s (14.31 s) |
| v0.4.0, ooRexx kernels only | trace of the screenshot 4.6 to 6.0 s over two runs (byte strings in place of arrays) |
| v0.5.0, a 720 x 1280 phone photo of a pencil sketch, WASM interpreter on Node | taken as a photo; 144 lines in 0.75 s (JavaScript), 3.83 s (ooRexx), the same record |
| v0.4.0, in the browser (t46, now t54) | the test sketch traced in 0.6 to 0.7 s with the JavaScript kernels in the worker; undo of the last demo stroke 2.4 s, now mostly drawing |

A local edit on a sparse canvas repaints only its region. In a picture where every command
overlaps (the demo's full-width sky washes), the region grows to the whole canvas, but only the
changed layer and the layers above it are worked again.

## Tests

On port v0.43.0 (24 Dec 2026) the six tests pass in each of Chromium, Firefox 155 and WebKit
26.6 (Playwright's builds, headless; `OODTEST_BROWSER=firefox` or `webkit` picks the engine), the
JavaScript kernels and the worker's JPEG and PNG decoding included. The mixing check in t43
counted 53 to 566 green pixels for pigment over 11 runs on the three engines, and 0 for light
every time: how much wet yellow the brush carries down varies with the pace of the events, so
the check asks for more than 20 and for light to show less than a quarter of that.

| | |
|---|---|
| `tests/t42_oopaint.rex` | the demo picture, a stroke from the pointer, undo |
| `tests/t54_oopaint_sketch.rex` | the menu bar; a picture (`t54_oopaint_sketch.files/sketch.bmp`, an original test drawing in a black letterbox) traced to a sketch layer, with the JavaScript kernels in the browser's worker (status and About say so); paint under the sketch with the sketch still over it (its pixels counted in the paint); the sketch hidden and shown; the Brush menu in step with its combo box; Save as, New, Open (the sketch comes back); About; Exit |
| `tests/t53_oopaint_view.rex` | the window made larger (canvas, scroll bars and panel follow; the bars' ranges fit the view), End on the horizontal bar, one wheel notch, a stroke in the scrolled view found at its picture position, undo |
| `tests/t55_oopaint_drop.rex` | files dropped on the window: a BMP made in the page (a house) traced to a sketch layer, the view moved to it; saved, the `.oop` taken back from the delivery panel, a new picture, the `.oop` dropped and opened with its sketch and the title; a PNG with a transparent background and a JPEG, made in the page, each traced to clean lines (5 to 9 lines, no hatching); a text file named in the status line, nothing changed |
| `tests/t56_oopaint_new.rex` | File, New...: the dialog starts at 1200 x 800, a size from the list fills the boxes, Portrait made; 640 x 480 typed; 50 refused with a warning and the dialog kept; Cancel; a 300 x 300 picture with a stroke carried off the paper (blue on the paper, none on the desk); Save as writes `SIZE 300 300` |
| `tests/t43_oopaint_tools.rex` | palette, bristle oil mixed as pigment and as light (green pixels counted on the canvas), watercolour with drips, a new layer in chalk, show/hide, opacity, eraser, palette knife, undo, save and open through the file dialog, SVG export |

    python3 tools/oodtest.py --tree demos/oopaint tests/t42_oopaint.rex tests/t43_oopaint_tools.rex tests/t53_oopaint_view.rex tests/t54_oopaint_sketch.rex tests/t55_oopaint_drop.rex tests/t56_oopaint_new.rex

The view and sketch tests were t45 and t46 on the branch oodialog-wasm; on main those numbers
are the port's own (`t45_dropfiles`, `t46_scaledrect`).

Without ooDialog (any ooRexx 5, run from `demos/oopaint`): `rexx tests/modeltest.rex`,
`rexx tests/regiontest.rex`, `rexx tests/sketchtest.rex`,
`rexx tests/tracetest.rex ../../tests/t54_oopaint_sketch.files/sketch.bmp` and
`rexx tests/kerneltest.rex ../../tests/t54_oopaint_sketch.files/sketch.bmp` and
`rexx tests/phototest.rex` (the clean test drawing is not taken as a photo;
`sketch_photo.bmp`, the same drawing made dim, uneven and faint, is, and traces to at least
half its lines; every provider gives the same record) and `rexx tests/undotest.rex` (undo in
place leaves every grid as a picture without the strokes; with the restore switched off it
fails: 7,510 wet cells against 7,198, and 0 against 75,205 and 7,198 for Dry and Clear).

**A test bundle for someone else.** `bundle/` holds the page, the local servers and the start
scripts of a zip that runs ooPaint in a browser with nothing installed: `start-windows.bat`
(PowerShell), `start-mac.command` and `start-linux.sh` (Python 3, or Node.js). `bundle/MANIFEST.txt`
says which files go in it.

The model was also checked without ooDialog, under the WASM interpreter on Node. It confirmed
the mixing, a deterministic replay, a save/load round trip that replays to identical marks, and
a region repaint that leaves the grids as a full replay would. The demo page
(`site/oodialog.html`) lists ooPaint; `site/samples/ooPaint.*` are links to these files.

## Not tested here

Windows and the Qt6 renderer: no Windows here; the program uses only upstream ooDialog calls.
On Windows the mouse handlers are connected with willReply so strokes arrive in order. For that
reason they send no window message (status text is set only from button and list handlers).

## Known limits

- **Eraser over fine detail on a lower layer.** While erasing, the eraser shows the lower
  layers at the grid's resolution (3 px), and a replay of the eraser does the same. Where a
  lower layer has fine detail under an erased area, small blocks remain. The exact fix is to
  treat erasure as a mask on that layer's earlier marks during the replay.
- **No offscreen bitmap in ooDialog's API.** A repaint is a replay; a dense picture repaints in
  seconds.
- **Mixing happens within a layer, as in ArtRage.**
- **The scroll bars follow the view when the thumb is let go,** not while it is dragged.
- **JPEG, PNG, GIF and WebP are read in the browser (v0.7.0) and on the Qt6 renderer
  (v0.10.0), not on Windows.** `HostImageReader` asks the kernels to `decode`. `JsKernels`
  gives the file to the worker's `createImageBitmap` (with `js.cls`'s `~await`): the browser
  applies the picture's orientation and colour space; ooPaint draws it on white (a transparent
  PNG would otherwise be black), fits it within 1200 x 800 (the tracer uses no more) and reads
  the result as a binary PPM. A provider with no decoder of its own (`RexxKernels`, which the
  Qt6 renderer and Windows use) asks the renderer: from Qt6 renderer v0.38.0,
  `.js~page["__ood"]~imagePPM(bytes, maxWidth, maxHeight)` answers the same PPM from QImage
  (on white, EXIF orientation, sRGB; JPEG, PNG, GIF, BMP, ICO, SVG, and WebP where Qt's image
  formats plugin is installed). Where there is none (Windows: no `js.cls`; the page: no
  `imagePPM`) such a picture is refused with that reason.
- **Check boxes set in initDialog do not reach the page on ooDialog/WASM** (and setCheckState
  there does not return). ooPaint sets them again on the dialog's first activation
  (connectActivate). Reported to the port; both still so on v0.42.1 (checked 22 Dec 2026).
- **Bytes from JavaScript are cut at the first NUL.** In `js.cls` of oorexxwasm 0.2.5,
  `.js~bytes` stops at the first `"00"x`. `JsKernels` sends its grids as Base64 and takes
  results back through `~js.byteString`. Reported to the port lane.
- **A photo's edges (v0.12.0).** Lines lying wholly in a side's outer 8 percent are left out
  where together they run along at least half that side: the paper's edge and the shadow beside
  it. A line of the drawing that runs along a side that close (a ground line at the very foot of
  a photo) is left out with them; a paper edge further in than 8 percent is still traced.
- **A dropped file opens at the top left of the picture,** as File, Open does; an import is
  centred.
- **No native kernels on Windows or Qt yet.** There the tracer uses `RexxKernels`.
- **A picture's size is chosen when it is made** (File, New...); it cannot be changed after.
- **Edit boxes filled in initDialog are empty on ooDialog/WASM,** as check boxes are (the combo
  box's selection does arrive). The New picture dialog gives the boxes their first values as
  dialog data (the stem given to `UserDialog~new`) instead. Reported to the port.
- **An object variable that was never set answers its own name, not `.nil`.** Every attribute
  that is tested against `.nil` is set in its class's `init`. That trap cost a test run in v0.2.0.
