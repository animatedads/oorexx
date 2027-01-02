ooPaint test release (ooPaint v0.12.1, ooDialog for ooRexx/WASM v0.43.2)
========================================================================

Architecture: Tom Dyer.  Code: Claude (Opus 5.5); v0.11.0 and v0.12.0 Claude (Sonnet 5.6).
This note written by Claude (Opus 5.5), revised by Claude (Opus 5.6).
ooRexx/WASM runtime: Josep Maria Blasco (oorexxwasm 0.2.5).  ooDialog: Rexx Language Association.

ooPaint is a natural-media paint program (oil, watercolour, chalk, pencil, palette knife;
paint that mixes as pigment, runs and dries; layers) written in ooRexx with ooDialog.
Here it runs in your web browser. Nothing is installed and nothing leaves your computer:
a small web server on this computer only (localhost) hands the page to your browser.


START
-----

Windows:   double-click  start-windows.bat
           (if Windows warns that it came from the internet: More info, Run anyway)
macOS:     double-click  start-mac.command
           (the first time: right-click it, choose Open, then Open, because it came from
           the internet; it needs Python 3 or Node.js, which most Macs have)
Linux:     run  ./start-linux.sh   (needs Python 3 or Node.js)

Your browser opens on ooPaint. Leave the small black window open while you paint;
close it when you have finished. Use a current Chrome, Edge, Firefox or Safari.


TRY THIS
--------

1. Layer, Import sketch picture...   choose  pencil-sketch.bmp  (the phone photo) or
   pencil-sketch-clean.bmp  (a cleaned copy) and press Open.
   The pencil sketch is traced onto a sketch layer that lies over the painting like
   a tracing on a light box. The status line says how long it took.
2. Pick a colour in the palette at the bottom, a brush and a medium on the right, and paint
   on the canvas. The paint goes on the paint layer under the sketch.
3. Layer, Show the sketch: hides and shows it. Select the sketch in the layer list to set its
   opacity with the slider on the right.
4. Edit, Undo; Edit, Dry all layers; Brush, Medium and Mixing menus.
5. Help, Paint the demo: a sample picture painted from its record.
6. File, Save, or File, Export SVG: a panel shows the file; its Save button downloads it
   to your computer.
7. File, New...: choose the picture's size (landscape, portrait, square, screen, A4) or type it.
8. Drag a file from your computer onto ooPaint's window: a picture you saved (.oop) opens;
   a photo or drawing (JPEG, PNG, GIF, WebP, BMP) is traced onto a sketch layer.

Also there: test-drawing.bmp (a clean line drawing) and test-drawing-photo.bmp (the same
drawing as a dim, uneven photo of paper).


WHAT TO REPORT
--------------

What you did, what you expected, what happened; your system and browser; a screenshot.
If ooPaint does not start, copy the text shown under the buttons on the page.


KNOWN LIMITS
------------

- Pictures for import can be JPEG, PNG, GIF, WebP, BMP, PPM or PGM. Large photos are scaled
  down to fit the 1200 x 800 picture.
- File, Open lists only the files in the page's own memory: to open a picture you saved
  earlier, drag it onto the window.
- In a photo of a sketch, lines running along the very edge of the picture are left out: that
  is usually the edge of the paper. A paper edge well inside the picture is still traced.
- Pencil shading is traced as many short strokes, not as tone.
- A dense picture takes a second or two to repaint after an undo.


FILES
-----

start-windows.bat, serve.ps1     Windows: the local web server (PowerShell, part of Windows)
start-mac.command, start-linux.sh, serve.py
                                 macOS and Linux: the local web server (Python 3; Node.js if
                                 there is no Python)
web/                             the page, the ooRexx/WASM runtime, ooDialog, ooPaint, pictures
native/                          ooPaint.rex and ooPaint.cls alone, for ooRexx 5 with ooDialog
                                 (Windows):   rexx ooPaint.rex
LICENSE, NOTICE.md               Common Public License 1.0; which licence covers which part
