# ooPaint: natural-media painting in ooDialog (v0.1.0)

Architecture: Tom Dyer. Code: Claude (Opus 5.5). This README written by Claude (Opus 5.5).
Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project. Licence: CPL 1.0, as ooDialog.

ooPaint is a paint program built only from ooDialog's own classes: a UserDialog, owner-drawn
buttons for the canvas and the palette, the Mouse class, combo boxes, a list box, track bars,
FileNameDialog and GDI drawing. It is meant to run unchanged wherever ooDialog runs: Windows,
the browser (ooDialog/WASM) and Linux (the Qt6 renderer). It aims at the natural-media
programs (ArtRage, Rebelle, Painter) rather than at pixel editors: the paint mixes, runs, dries
and has thickness.

    rexx ooPaint.rex          a blank canvas
    rexx ooPaint.rex demo     the demo picture, painted from commands

| File | |
|---|---|
| `ooPaint.cls` | the model, brushes, media, mixers and renderers; it does not need ooDialog |
| `ooPaint.rex` | the ooDialog program: the dialog, the palette, the layer panel |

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

## Natural behaviour

- **Pressure** is simulated from the pointer's speed (fast is light). A stroke tapers in, and
  flicks out along its last direction when the button is released.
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

## Layers and repainting

Layers have a name, visibility and opacity; mixing happens within a layer. GDI has no alpha, so
opacity, glazing and soft edges are computed by the media and drawn as plain colours.

A repaint draws only what touches the region that changed. The commands whose boxes meet the
region are found, the region is grown by their boxes until no other command meets it, and it is
cleared to the paper. Every layer that holds one of those commands is then rebuilt from its
record: all its commands are worked, and only those found are drawn. Undo, show/hide, opacity,
clear, the eraser and a stroke under other layers all repaint this way. `regiontest` (below)
checks that every grid cell after a region repaint equals a full replay.

## Measured on ooDialog/WASM (headless Chromium)

| | |
|---|---|
| Demo picture | 22 commands, 6,075 marks |
| Its full repaint | 4.8 s (about 1.6 s of it Rexx, the rest one GDI call per mark) |
| Model replay alone (WASM interpreter on Node) | 1.6 s |

Each GDI call on the port crosses from the worker to the page (about 0.45 ms). A local edit on a
sparse canvas repaints only its region. In a picture where every command overlaps (the demo's
full-width sky washes), the region grows to the whole canvas.

## Tests

| | |
|---|---|
| `tests/t42_oopaint.rex` | the demo picture, a stroke from the pointer, undo |
| `tests/t43_oopaint_tools.rex` | palette, bristle oil mixed as pigment and as light (green pixels counted on the canvas), watercolour with drips, a new layer in chalk, show/hide, opacity, eraser, palette knife, undo, save and open through the file dialog, SVG export |

    python3 tools/oodtest.py --tree demos/oopaint tests/t42_oopaint.rex tests/t43_oopaint_tools.rex

Without ooDialog (any ooRexx 5, run from `demos/oopaint`): `rexx tests/modeltest.rex` and
`rexx tests/regiontest.rex`.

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
