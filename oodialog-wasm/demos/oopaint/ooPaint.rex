/* ooPaint.rex -- a natural-media paint program in ooDialog: layers, wet
   paint that mixes as pigment, bristle brushes that run dry, impasto,
   watercolour that glazes and runs, chalk on a woven canvas.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   The program is plain ooDialog: a UserDialog, owner-drawn buttons as the
   canvas and the palette, the Mouse class, combo boxes, a list box, track
   bars and GDI drawing.  It is meant to run unchanged wherever ooDialog runs:
   Windows, the browser (ooDialog/WASM) and Linux (the Qt6 renderer).
   The painting model is in ooPaint.cls and does not need ooDialog.

   The window can be sized; the canvas follows it, and scroll bars move the
   view over a picture larger than the window.

   Usage: rexx ooPaint.rex [demo]      (demo: paint the sample picture at once)
*/
parse arg opts
dlg = .PaintDialog~new
if dlg~initCode \= 0 then return 99
dlg~startWithDemo = (opts~strip~upper == "DEMO")
dlg~create(6, 6, 448, 262, "ooPaint: natural media on ooDialog", "CENTER THICKFRAME MAXIMIZEBOX MINIMIZEBOX")
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"
::requires "ooPaint.cls"


::class PaintDialog subclass UserDialog inherit ResizingAdmin
::constant module_version "0.2.0"
::constant CANVAS_WIDTH 1200               -- the picture's size in pixels: larger than the window
::constant CANVAS_HEIGHT 800
::constant module_lastChanged "2026-12-11"
::attribute startWithDemo
::attribute tool                   -- the settings a stroke starts with: brush, medium, mixer, size, colour, tilt
::attribute canvas                 -- the CanvasView
::attribute palette                -- the PaletteView

::method defineDialog
  self~createPushButton(100, 4, 4, 290, 192, "OWNER", "")                  -- the canvas: a view of the picture
  self~createScrollBar(103, 294, 4, 10, 192, "VERTICAL")
  self~createScrollBar(104, 4, 196, 290, 10, "HORIZONTAL")
  self~createPushButton(101, 4, 209, 300, 30, "OWNER", "")                 -- the palette
  self~createStaticText(102, 4, 242, 300, 18, , "")                        -- the status
  x = 312
  w = 130
  self~createStaticText(140, x, 5, 36, 9, , "Brush")
  self~createComboBox(110, x + 36, 3, w - 36, 90, "LIST")
  self~createStaticText(141, x, 21, 36, 9, , "Medium")
  self~createComboBox(111, x + 36, 19, w - 36, 90, "LIST")
  self~createStaticText(142, x, 37, 36, 9, , "Mixing")
  self~createComboBox(112, x + 36, 35, w - 36, 60, "LIST")
  self~createStaticText(143, x, 53, 36, 9, , "Size")
  self~createTrackBar(113, x + 34, 51, w - 34, 14, "HORIZONTAL")
  self~createCheckBox(114, x, 68, w, 10, , "Tilt the canvas (watercolour runs)")
  self~createStaticText(144, x, 82, w, 9, , "Layers, top first (double-click: show/hide)")
  self~createListBox(120, x, 92, w, 60, "NOTIFY")
  self~createPushButton(121, x, 154, 41, 13, , "New", onNewLayer)
  self~createPushButton(122, x + 44, 154, 41, 13, , "Delete", onDeleteLayer)
  self~createPushButton(125, x + 88, 154, 42, 13, , "Show/Hide", onToggleLayer)
  self~createPushButton(123, x, 169, 41, 13, , "Up", onLayerUp)
  self~createPushButton(124, x + 44, 169, 41, 13, , "Down", onLayerDown)
  self~createStaticText(145, x, 187, 34, 9, , "Opacity")
  self~createTrackBar(126, x + 34, 185, w - 34, 14, "HORIZONTAL")
  self~createPushButton(130, x, 203, 41, 13, , "Undo", onUndo)
  self~createPushButton(131, x + 44, 203, 41, 13, , "Dry", onDry)
  self~createPushButton(132, x + 88, 203, 42, 13, , "Clear layer", onClearLayer)
  self~createPushButton(133, x, 218, 41, 13, , "Save", onSave)
  self~createPushButton(134, x + 44, 218, 41, 13, , "Open", onOpen)
  self~createPushButton(135, x + 88, 218, 42, 13, , "SVG", onSvg)
  self~createPushButton(136, x, 244, 63, 14, , "Paint the demo", onDemo)
  self~createPushButton(IDOK, x + 88, 244, 42, 14, , "Close")
  self~connectDraw(100, onDrawCanvas)
  self~connectDraw(101, onDrawPalette)
  self~connectComboBoxEvent(110, "SELCHANGE", onBrush)
  self~connectComboBoxEvent(111, "SELCHANGE", onMedium)
  self~connectComboBoxEvent(112, "SELCHANGE", onMixer)
  self~connectTrackBarEvent(113, "DRAG", onSize)
  self~connectTrackBarEvent(113, "ENDTRACK", onSize)
  self~connectButtonEvent(114, "CLICKED", onTilt)
  self~connectListBoxEvent(120, "SELCHANGE", onLayerPick)
  self~connectListBoxEvent(120, "DBLCLK", onToggleLayer)
  self~connectTrackBarEvent(126, "ENDTRACK", onOpacity)

::method defineSizing              -- the canvas, its scroll bars, the palette and the status follow the window; the panel keeps to the right
  -- every control not named below: the right-hand panel, moved with the right edge, its size kept
  self~defaultSizing(.array~of("STATIONARY", "RIGHT"), .array~of("STATIONARY", "TOP"), .array~of("MYLEFT", "LEFT"), .array~of("MYTOP", "TOP"))
  self~controlSizing(100, .array~of("STATIONARY", "LEFT"), .array~of("STATIONARY", "TOP"), .array~of("STATIONARY", "RIGHT"), .array~of("STATIONARY", "BOTTOM"))
  self~controlSizing(103, .array~of("STATIONARY", "RIGHT", 100), .array~of("STATIONARY", "TOP"), .array~of("MYLEFT", "LEFT"), .array~of("STATIONARY", "BOTTOM", 100))
  self~controlSizing(104, .array~of("STATIONARY", "LEFT"), .array~of("STATIONARY", "BOTTOM", 100), .array~of("STATIONARY", "RIGHT", 100), .array~of("MYTOP", "TOP"))
  self~controlSizing(101, .array~of("STATIONARY", "LEFT"), .array~of("STATIONARY", "BOTTOM"), .array~of("STATIONARY", "RIGHT"), .array~of("MYTOP", "TOP"))
  self~controlSizing(102, .array~of("STATIONARY", "LEFT"), .array~of("STATIONARY", "BOTTOM"), .array~of("STATIONARY", "RIGHT"), .array~of("MYTOP", "TOP"))
  self~controlSizing(136, .array~of("STATIONARY", "RIGHT"), .array~of("STATIONARY", "BOTTOM"), .array~of("MYLEFT", "LEFT"), .array~of("MYTOP", "TOP"))
  self~controlSizing(IDOK, .array~of("STATIONARY", "RIGHT"), .array~of("STATIONARY", "BOTTOM"), .array~of("MYLEFT", "LEFT"), .array~of("MYTOP", "TOP"))
  self~wantSizeEnded(onSizeEnded)
  return 0

::method initDialog
  ctl = self~newPushButton(100)
  doc = .PaintDocument~new(self~CANVAS_WIDTH, self~CANVAS_HEIGHT)
  doc~addLayer("Ground")
  doc~addLayer("Paint")
  self~canvas = .CanvasView~new(ctl, doc)
  self~palette = .PaletteView~new(self~newPushButton(101), .PaintPigments~standard)

  self~tool = .directory~new
  self~tool~brush = "Bristle"
  self~tool~medium = "Oil"
  self~tool~mixer = .PaintRegistry~mixerNames[1]
  self~tool~size = 18
  self~tool~tilt = .false
  self~tool~colour = self~palette~colourOf(6)                              -- Ultramarine
  self~palette~current = self~tool~colour
  self~palette~currentName = self~palette~nameOf(6)

  self~fillCombo(110, .PaintRegistry~brushNames, "BRUSH", self~tool~brush)
  self~fillCombo(111, .PaintRegistry~mediumNames, "MEDIUM", self~tool~medium)
  self~fillCombo(112, .PaintRegistry~mixerNames, "MIXER", self~tool~mixer)
  size = self~newTrackBar(113)
  size~initRange(2, 60)
  size~setPos(self~tool~size)
  opacity = self~newTrackBar(126)
  opacity~initRange(0, 100)
  opacity~setPos(100)

  -- The pointer on the canvas and the palette.  These handlers are answered
  -- (willReply) so that the strokes come in order; they send no window message.
  m = .Mouse~new(ctl)
  m~connectEvent("LBUTTONDOWN", onCanvasDown, .true)
  m~connectEvent("MOUSEMOVE", onCanvasMove, .true)
  m~connectEvent("LBUTTONUP", onCanvasUp, .true)
  m~connectEvent("RBUTTONDOWN", onCanvasPick, .true)
  m~connectEvent("MOUSEWHEEL", onCanvasWheel, .false)      -- not answered: it sets the scroll bars
  self~connectAllSBEvents(103, onVScroll)
  self~connectAllSBEvents(104, onHScroll)
  self~minSize = self~getRealSize                        -- not smaller than it was made
  self~fitScrollBars
  pm = .Mouse~new(self~newPushButton(101))
  pm~connectEvent("LBUTTONDOWN", onPaletteLoad, .true)
  pm~connectEvent("RBUTTONDOWN", onPaletteMix, .true)

  self~refreshLayers
  if self~startWithDemo == .true then do              -- recorded now; the canvas's draw event paints it
    .PaintDemo~paint(doc)
    self~refreshLayers
  end
  self~status("Left button paints. Right button on the canvas picks up its colour." -
              "On the palette: left loads a paint, right mixes it into the brush.")

::method fillCombo                 -- a list from the registry, by each class's title
  use strict arg id, names, family, chosen
  combo = self~newComboBox(id)
  k = 0
  pick = 1
  do name over names
    k = k + 1
    if name == chosen then pick = k
    select
      when family == "BRUSH" then combo~add(.PaintRegistry~brush(name)~new(1)~title)
      when family == "MEDIUM" then combo~add(.PaintRegistry~medium(name)~new~title)
      otherwise combo~add(.PaintRegistry~mixer(name)~title)
    end
  end
  combo~selectIndex(pick)

::method status
  use strict arg text
  self~newStatic(102)~setText(text)

-- ---------------------------------------------------------------- drawing
::method onDrawCanvas unguarded
  use arg id, lp, drawObj, itemID, flags, dc, r, itemData
  if \self~canvas~isA(.CanvasView) then return .true     -- before initDialog: not set, and an unset attribute is not .nil
  if self~canvas~busy then return .true            -- a repaint is drawing all of it already
  self~canvas~paintInto(drawObj, dc)
  return .true

::method onDrawPalette unguarded
  use arg id, lp, drawObj, itemID, flags, dc, r, itemData
  if \self~palette~isA(.PaletteView) then return .true
  self~palette~paintInto(drawObj, dc)
  return .true

-- ---------------------------------------------------------------- the window and the view
::method onSizeEnded unguarded     -- the user stopped sizing the window
  self~canvas~measure
  self~fitScrollBars
  self~canvas~redraw
  self~palette~repaint
  return 0

::method fitScrollBars             -- the scroll bars' ranges and places from the view
  c = self~canvas
  v = self~newScrollBar(103)
  v~setRange(0, c~maxY)
  v~setPos(c~oy)
  h = self~newScrollBar(104)
  h~setRange(0, c~maxX)
  h~setPos(c~ox)
  self~status("Picture" c~document~width "x" c~document~height", view" c~viewWidth "x" c~viewHeight "from" c~ox"," c~oy".")

::method onVScroll unguarded
  use arg wParam, lParam
  self~scrolled(self~newScrollBar(103), wParam, self~canvas~viewHeight)

::method onHScroll unguarded
  use arg wParam, lParam
  self~scrolled(self~newScrollBar(104), wParam, self~canvas~viewWidth)

::method scrolled                  -- one scroll bar event: the bar takes its new place, and the view follows it
  use strict arg bar, wParam, page
  if self~canvas~measure then self~fitScrollBars         -- the canvas was laid out again since the bars were set
  code = .DlgUtil~loWord(wParam)
  if code == 8 then return                               -- ENDSCROLL
  pos = bar~determinePosition(wParam, 24, max(24, page * 0.9 % 1))
  if code == 5 then return                               -- THUMBTRACK: the view follows when the thumb is let go
  self~scrollView(self~newScrollBar(104)~getPos, self~newScrollBar(103)~getPos)

::method scrollView                -- move the view to x, y of the picture and draw it
  use strict arg x, y
  if self~canvas~stroking then return
  if \self~canvas~scrollTo(x, y) then return
  self~canvas~redraw
  self~status("View from" self~canvas~ox"," self~canvas~oy "of" self~canvas~document~width "x" self~canvas~document~height".")

::method onCanvasWheel unguarded   -- the wheel scrolls up and down; with Shift, left and right
  use arg state, pt, mouse, delta
  step = -delta / 120 * 48
  c = self~canvas
  c~measure
  if state~caselessPos("shift") > 0 then self~scrollView(c~ox + step, c~oy)
  else self~scrollView(c~ox, c~oy + step)
  self~newScrollBar(103)~setPos(c~oy)
  self~newScrollBar(104)~setPos(c~ox)
  return 0

-- ---------------------------------------------------------------- the pointer
::method onCanvasDown unguarded
  use arg state, pt, mouse
  if self~canvas~stroking then self~canvas~endStroke(pt~x, pt~y)   -- a release that never came: finish that stroke first
  mouse~capture
  self~canvas~beginStroke(self~tool, pt~x, pt~y)
  return 0

::method onCanvasMove unguarded
  use arg state, pt, mouse
  if state~caselessPos("lButton") == 0 then return 0
  self~canvas~continueStroke(pt~x, pt~y)
  return 0

::method onCanvasUp unguarded       -- the capture goes first: the end of a stroke can take a moment
  use arg state, pt, mouse
  mouse~releaseCapture
  if self~canvas~stroking then self~canvas~endStroke(pt~x, pt~y)
  return 0

::method onCanvasPick unguarded    -- the eyedropper
  use arg state, pt, mouse
  c = self~canvas~pick(pt~x, pt~y)
  self~tool~colour = c
  self~palette~current = c
  self~palette~currentName = "Picked from the canvas"
  self~palette~repaint
  return 0

::method onPaletteLoad unguarded
  use arg state, pt, mouse
  k = self~palette~hit(pt~x, pt~y)
  if k == 0 then return 0
  self~tool~colour = self~palette~colourOf(k)
  self~palette~current = self~tool~colour
  self~palette~currentName = self~palette~nameOf(k)
  self~palette~repaint
  return 0

::method onPaletteMix unguarded    -- mixing on the palette: a third of this paint into the brush
  use arg state, pt, mouse
  k = self~palette~hit(pt~x, pt~y)
  if k == 0 then return 0
  mixer = .PaintRegistry~mixer(self~tool~mixer)
  self~tool~colour = mixer~mix(self~tool~colour, self~palette~colourOf(k), 0.33)
  self~palette~current = self~tool~colour
  self~palette~currentName = "Mixed with" self~palette~nameOf(k)
  self~palette~repaint
  return 0

-- ---------------------------------------------------------------- the tool
::method onBrush
  self~tool~brush = .PaintRegistry~brushNames[self~newComboBox(110)~selectedIndex]
::method onMedium
  self~tool~medium = .PaintRegistry~mediumNames[self~newComboBox(111)~selectedIndex]
  if self~tool~medium == "Knife" then self~status("The palette knife carries no paint: it drags and smears what is on this layer.")
::method onMixer
  self~tool~mixer = .PaintRegistry~mixerNames[self~newComboBox(112)~selectedIndex]
  self~status("Mixing as" .PaintRegistry~mixer(self~tool~mixer)~title". Try blue over wet yellow with each.")
::method onSize
  self~tool~size = self~newTrackBar(113)~pos
::method onTilt
  self~tool~tilt = (self~newCheckBox(114)~checked == 1)

-- ---------------------------------------------------------------- layers
::method refreshLayers             -- the list shows the top layer first
  doc = self~canvas~document
  list = self~newListBox(120)
  list~deleteAll
  n = doc~layers~items
  do k = n to 1 by -1
    L = doc~layer(k)
    if L~visible then mark = "[x]"
    else mark = "[ ]"
    list~add(mark L~name "-" L~opacity"%")
  end
  list~selectIndex(n - doc~active + 1)
  self~newTrackBar(126)~setPos(doc~activeLayer~opacity)

::method layerOfRow
  use strict arg row
  return self~canvas~document~layers~items - row + 1

::method onLayerPick
  doc = self~canvas~document
  row = self~newListBox(120)~selectedIndex
  if row < 1 then return
  doc~active = self~layerOfRow(row)
  self~newTrackBar(126)~setPos(doc~activeLayer~opacity)
  if \doc~activeLayer~visible then self~status("Layer" doc~activeLayer~name "is hidden: show it to paint on it.")
  else self~status("Painting on layer" doc~activeLayer~name".")

::method onNewLayer
  doc = self~canvas~document
  doc~addLayer("Layer" (doc~layers~items + 1))
  self~refreshLayers

::method onDeleteLayer
  doc = self~canvas~document
  if \doc~removeLayer(doc~active) then do
    self~status("The last layer cannot be deleted.")
    return
  end
  self~refreshLayers
  self~repaint

::method onToggleLayer
  doc = self~canvas~document
  L = doc~activeLayer
  L~visible = \L~visible
  self~refreshLayers
  if L~visible then what = "Layer" L~name "shown"
  else what = "Layer" L~name "hidden"
  self~repaintRegion(doc~layerBox(doc~active), .set~new, what, doc~active)   -- its grid is as it was; the layers above it mixed with it

::method onLayerUp
  doc = self~canvas~document
  if doc~moveLayer(doc~active, 1) then do
    self~refreshLayers
    self~repaint
  end

::method onLayerDown
  doc = self~canvas~document
  if doc~moveLayer(doc~active, -1) then do
    self~refreshLayers
    self~repaint
  end

::method onOpacity
  doc = self~canvas~document
  doc~activeLayer~opacity = self~newTrackBar(126)~pos
  self~refreshLayers
  self~repaintRegion(doc~layerBox(doc~active), .set~of(doc~active), "Opacity" doc~activeLayer~opacity"%")

-- ---------------------------------------------------------------- commands
::method repaint                   -- the whole picture from the record, with the count shown
  doc = self~canvas~document
  self~status("Repainting" doc~commandCount "commands from the record ...")
  t = time("R")
  self~canvas~repaint
  self~status("Repainted" doc~commandCount "commands," self~canvas~lastDraws "marks, in" time("E")~format(, 2) "s.")

::method repaintRegion             -- part of the picture from the record, with what it cost shown
  use strict arg region, dirty, what, low = .nil
  if region == .nil then do
    self~status(what": nothing to repaint.")
    return
  end
  t = time("R")
  n = self~canvas~repaintRegion(region, dirty, low)
  self~status(what": repainted" n "commands," self~canvas~lastDraws "marks, in" time("E")~format(, 2) "s.")

::method onUndo                    -- only the region the step touched is repainted
  doc = self~canvas~document
  step = doc~undo
  if step == .nil then do
    self~status("Nothing to undo.")
    return
  end
  region = .nil
  dirty = .set~new
  do pair over step
    cmd = pair[2]
    if cmd~kind == "CLEAR" then do                 -- the layer's earlier paint comes back: everything it drew
      k = doc~indexOf(pair[1])
      dirty~put(k)
      region = paintUnion(region, doc~layerBox(k))
    end
    else if cmd~kind == "STROKE" then do
      dirty~put(doc~indexOf(pair[1]))
      region = paintUnion(region, cmd~bbox)
    end
  end
  self~repaintRegion(region, dirty, "Undone")

::method onDry
  doc = self~canvas~document
  doc~dryAll
  self~status("All layers are dry: new paint will no longer mix with what is there.")

::method onClearLayer
  doc = self~canvas~document
  k = doc~active
  region = doc~layerBox(k)
  doc~record(.array~of(.array~of(doc~activeLayer, .ClearCommand~new)))
  self~repaintRegion(region, .set~of(k), "Cleared")

::method onSave
  filter = "ooPaint pictures (*.oop)" || "00"~x2c || "*.oop" || "00"~x2c
  file = FileNameDialog("painting.oop", self~hwnd, filter, "SAVE", "Save the picture", "oop")
  if file == 0 | file == "" then return
  if self~canvas~document~saveAs(file) then self~status("Saved the record of" self~canvas~document~commandCount "commands to" file".")
  else self~status("Could not write" file".")

::method onOpen
  filter = "ooPaint pictures (*.oop)" || "00"~x2c || "*.oop" || "00"~x2c
  file = FileNameDialog("*.oop", self~hwnd, filter, "LOAD", "Open a picture")
  if file == 0 | file == "" then return
  doc = .PaintDocument~load(file)
  if doc == .nil then do
    self~status(file "is not an ooPaint picture.")
    return
  end
  self~canvas~document = doc
  self~canvas~scrollTo(0, 0)
  self~canvas~measure
  self~fitScrollBars
  self~refreshLayers
  self~repaint

::method onSvg                     -- the same record, drawn by another renderer
  file = "painting.svg"
  svg = .SvgRenderer~new
  self~canvas~document~replay(svg)
  if \svg~saveAs(file) then do
    self~status("Could not write" file".")
    return
  end
  self~canvas~repaint              -- the replay reworked the grids: the screen is redrawn from them too
  self~status("Wrote" file "with" svg~marks~items "marks.")
  if \.oodn~isA(.String) then .oodn~deliver(file, "ooPaint picture", "image/svg+xml")   -- in the browser: hand the file to the user

::method onDemo                    -- a picture made by commands alone: the vector record at work
  doc = self~canvas~document
  .PaintDemo~paint(doc)
  self~refreshLayers
  self~repaint


/* ======================================================================
   The palette: swatches of paint, and the colour on the brush
   ====================================================================== */
::class PaletteView
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::attribute current
::attribute currentName
::method init
  expose win pigments
  use strict arg win, pigments
::method colourOf
  expose pigments
  use strict arg k
  return pigments[k][2]
::method nameOf
  expose pigments
  use strict arg k
  return pigments[k][1]
::method geometry                  -- "width height swatchWidth wellWidth"
  expose win pigments
  r = win~clientRect
  width = r~right - r~left
  height = r~bottom - r~top
  well = width % 5
  return width height ((width - well) % pigments~items) well
::method hit                       -- the swatch at x, y; 0 for none
  expose pigments
  use strict arg x, y
  parse value self~geometry with width height sw well
  if y > height * 0.62 then return 0
  k = x % sw + 1
  if k < 1 | k > pigments~items then return 0
  return k
::method repaint
  expose win
  dc = win~getDC
  self~paintInto(win, dc)
  win~freeDC(dc)
::method paintInto
  expose pigments
  use strict arg drawWin, dc
  parse value self~geometry with width height sw well
  r = .DCRenderer~new(drawWin, dc)
  r~clear(.PaintColour~new(236, 233, 226), width, height)
  top = (height * 0.62) % 1
  k = 0
  do p over pigments
    x = k * sw
    r~box(x + 2, 2, x + sw - 2, top - 2, p[2])
    k = k + 1
  end
  wx = width - well
  r~box(wx + 4, 2, width - 3, height - 3, self~current)              -- the colour on the brush
  r~text(4, top + 2, self~currentName)
  r~release
