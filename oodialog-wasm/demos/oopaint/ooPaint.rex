/* ooPaint.rex -- a natural-media paint program in ooDialog: layers, wet
   paint that mixes as pigment, bristle brushes that run dry, impasto,
   watercolour that glazes and runs, chalk on a woven canvas.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5); v0.11.0 and v0.12.0
   Claude (Sonnet 5.6); v0.12.1 (these credits) Claude (Opus 5.6).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   The program is plain ooDialog: a UserDialog with a UserMenuBar, owner-drawn
   buttons as the canvas and the palette, the Mouse class, scroll bars, combo
   boxes, a list box, track bars, FileNameDialog, MessageDialog and GDI
   drawing.  It is meant to run unchanged wherever ooDialog runs:
   Windows, the browser (ooDialog/WASM) and Linux (the Qt6 renderer).
   The painting model is in ooPaint.cls and does not need ooDialog.

   The window can be sized; the canvas follows it, and scroll bars move the
   view over a picture larger than the window.  A menu bar holds the file,
   edit and layer commands and the brush, medium and mixing choices.  A
   sketch layer lies over the painting like a tracing on a light box: sepia
   pencil lines that stay in sight while the paint goes on underneath.

   A picture of a line drawing (BMP, PGM, PPM) can be traced into a sketch
   layer: Layer, Import sketch picture.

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
::constant module_version "0.12.1"
::constant module_lastChanged "2027-01-01"
::constant CANVAS_WIDTH 1200               -- the picture's size in pixels: larger than the window
::constant CANVAS_HEIGHT 800
::constant FILTER "ooPaint pictures (*.oop)"
::attribute startWithDemo
::attribute tool                   -- the settings a stroke starts with: brush, medium, mixer, size, colour, colourName, tilt
::attribute paintTool              -- the tool for paint layers, kept while a sketch layer is chosen
::attribute sketchTool             -- the tool for sketch layers: a sepia pencil
::attribute canvas                 -- the CanvasView
::attribute palette                -- the PaletteView
::attribute menu                   -- the UserMenuBar
::attribute fileName               -- where the picture was last opened from or saved to; "" for none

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
  self~createPushButton(137, x, 219, 41, 13, , "Sketch", onNewSketch)
  self~createCheckBox(138, x + 44, 220, 86, 10, , "Show the sketch")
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
  self~connectButtonEvent(138, "CLICKED", onShowSketch)
  self~connectListBoxEvent(120, "SELCHANGE", onLayerPick)
  self~connectListBoxEvent(120, "DBLCLK", onToggleLayer)
  self~connectTrackBarEvent(126, "ENDTRACK", onOpacity)
  self~connectActivate(onActivate)
  if self~hasMethod("CONNECTDROPFILES") then self~connectDropFiles("onDrop")   -- ooDialog/WASM and the Qt6 renderer; Windows' ooDialog has no file drop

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
  self~fileName = ""
  doc = self~newDocument
  self~canvas = .CanvasView~new(ctl, doc)
  self~palette = .PaletteView~new(self~newPushButton(101), .PaintPigments~standard)

  t = .directory~new
  t~brush = "Bristle"
  t~medium = "Oil"
  t~mixer = .PaintRegistry~mixerNames[1]
  t~size = 18
  t~tilt = .false
  t~colour = self~palette~colourOf(6)                    -- Ultramarine
  t~colourName = self~palette~nameOf(6)
  self~paintTool = t
  t = .directory~new
  t~brush = "Round"
  t~medium = "Pencil"
  t~mixer = .PaintRegistry~mixerNames[1]
  t~size = 6
  t~tilt = .false
  t~colour = self~palette~colourOf(13)                   -- Sepia
  t~colourName = self~palette~nameOf(13)
  self~sketchTool = t
  self~tool = self~paintTool

  self~fillCombo(110, .PaintRegistry~brushNames, "BRUSH")
  self~fillCombo(111, .PaintRegistry~mediumNames, "MEDIUM")
  self~fillCombo(112, .PaintRegistry~mixerNames, "MIXER")
  self~newTrackBar(113)~initRange(2, 60)
  self~newTrackBar(126)~initRange(0, 100)
  self~buildMenu
  self~showTool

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

  if self~startWithDemo == .true then .PaintDemo~paint(doc)   -- recorded now; the canvas's draw event paints it
  doc~changed = .false
  self~refreshLayers
  self~showTitle
  self~status("Left button paints. Right button on the canvas picks up its colour." -
              "On the palette: left loads a paint, right mixes it into the brush.")

::method newDocument               -- an empty picture: a ground and a paint layer
  use strict arg width = (self~CANVAS_WIDTH), height = (self~CANVAS_HEIGHT)
  doc = .PaintDocument~new(width, height)
  doc~addLayer("Ground")
  doc~addLayer("Paint")
  doc~changed = .false
  return doc

-- ---------------------------------------------------------------- the menu bar
::method buildMenu
/* File, Edit, Layer and Help are fixed.  Brush, Medium and Mixing are made
   from the registry, as the combo boxes are: a brush registered in ooPaint.cls
   appears in both. */
  m = .UserMenuBar~new(500, , , .false)
  m~addPopup(501, "&File")
  m~addItem(601, "&New...", , onFileNew)
  m~addItem(602, "&Open...", , onFileOpen)
  m~addItem(603, "&Save", , onFileSave)
  m~addItem(604, "Save &as...", , onFileSaveAs)
  m~addSeparator(605)
  m~addItem(606, "&Export SVG...", , onFileExport)
  m~addSeparator(607)
  m~addItem(608, "E&xit", "END", onFileExit)
  m~addPopup(510, "&Edit")
  m~addItem(611, "&Undo", , onUndo)
  m~addSeparator(612)
  m~addItem(613, "&Dry all layers", , onDry)
  m~addItem(614, "&Clear layer", "END", onClearLayer)
  m~addPopup(520, "&Layer")
  m~addItem(621, "New &paint layer", , onNewLayer)
  m~addItem(622, "New &sketch layer", , onNewSketch)
  m~addItem(630, "&Import sketch picture...", , onImportSketch)
  m~addItem(623, "&Delete layer", , onDeleteLayer)
  m~addSeparator(624)
  m~addItem(625, "Move &up", , onLayerUp)
  m~addItem(626, "Move do&wn", , onLayerDown)
  m~addItem(627, "Show or &hide", , onToggleLayer)
  m~addSeparator(628)
  m~addItem(629, "Show the s&ketch", "CHECKED END", onMenuShowSketch)
  self~addChoices(m, 530, "&Brush", 700, .PaintRegistry~brushNames, "BRUSH", onMenuBrush)
  self~addChoices(m, 540, "&Medium", 720, .PaintRegistry~mediumNames, "MEDIUM", onMenuMedium)
  self~addChoices(m, 550, "Mi&xing", 740, .PaintRegistry~mixerNames, "MIXER", onMenuMixer)
  m~addPopup(560, "&Help", "END")
  m~addItem(661, "Paint the &demo", , onDemo)
  m~addItem(662, "&About ooPaint", "END", onAbout)
  m~attachTo(self)
  self~menu = m

::method addChoices                -- a popup of the registry's names, by each class's title
  use strict arg m, popupId, text, firstId, names, family, method
  m~addPopup(popupId, text)
  k = 0
  do name over names
    k = k + 1
    if k == names~items then opts = "END"
    else opts = ""
    m~addItem(firstId + k, self~titleOf(family, name), opts, method)
  end

::method titleOf
  use strict arg family, name
  select
    when family == "BRUSH" then return .PaintRegistry~brush(name)~new(1)~title
    when family == "MEDIUM" then return .PaintRegistry~medium(name)~new~title
    otherwise return .PaintRegistry~mixer(name)~title
  end

::method indexIn                   -- the place of name in names; 1 if it is not there
  use strict arg names, name
  k = 0
  do n over names
    k = k + 1
    if n == name then return k
  end
  return 1

::method fillCombo                 -- a list from the registry, by each class's title
  use strict arg id, names, family
  combo = self~newComboBox(id)
  do name over names
    combo~add(self~titleOf(family, name))
  end

::method showTool                  -- the combo boxes, the menus, the size and the palette show self~tool
  t = self~tool
  b = self~indexIn(.PaintRegistry~brushNames, t~brush)
  m = self~indexIn(.PaintRegistry~mediumNames, t~medium)
  x = self~indexIn(.PaintRegistry~mixerNames, t~mixer)
  self~newComboBox(110)~selectIndex(b)
  self~newComboBox(111)~selectIndex(m)
  self~newComboBox(112)~selectIndex(x)
  self~menu~checkRadio(701, 700 + .PaintRegistry~brushNames~items, 700 + b)
  self~menu~checkRadio(721, 720 + .PaintRegistry~mediumNames~items, 720 + m)
  self~menu~checkRadio(741, 740 + .PaintRegistry~mixerNames~items, 740 + x)
  self~newTrackBar(113)~setPos(t~size)
  if t~tilt then self~newCheckBox(114)~check
  else self~newCheckBox(114)~uncheck
  self~palette~current = t~colour
  self~palette~currentName = t~colourName
  self~palette~repaint

::method status
  use strict arg text
  self~newStatic(102)~setText(text)

::method showTitle                 -- the file's name in the title bar
  name = self~fileName
  if name == "" then name = "untitled"
  else name = filespec("NAME", name)
  self~setTitle("ooPaint -" name)

::method onActivate unguarded      -- shown: check boxes set in initDialog are set again (on the port they do not reach the page)
  expose activated
  use arg flag
  if var("ACTIVATED") then return 0
  activated = .true
  self~showTool
  self~showSketchState
  return 0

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

::method onCanvasPick unguarded    -- the eyedropper: the paint, not the sketch
  use arg state, pt, mouse
  c = self~canvas~pick(pt~x, pt~y)
  self~tool~colour = c
  self~tool~colourName = "Picked from the canvas"
  self~palette~current = c
  self~palette~currentName = self~tool~colourName
  self~palette~repaint
  return 0

::method onPaletteLoad unguarded
  use arg state, pt, mouse
  k = self~palette~hit(pt~x, pt~y)
  if k == 0 then return 0
  self~tool~colour = self~palette~colourOf(k)
  self~tool~colourName = self~palette~nameOf(k)
  self~palette~current = self~tool~colour
  self~palette~currentName = self~tool~colourName
  self~palette~repaint
  return 0

::method onPaletteMix unguarded    -- mixing on the palette: a third of this paint into the brush
  use arg state, pt, mouse
  k = self~palette~hit(pt~x, pt~y)
  if k == 0 then return 0
  mixer = .PaintRegistry~mixer(self~tool~mixer)
  self~tool~colour = mixer~mix(self~tool~colour, self~palette~colourOf(k), 0.33)
  self~tool~colourName = "Mixed with" self~palette~nameOf(k)
  self~palette~current = self~tool~colour
  self~palette~currentName = self~tool~colourName
  self~palette~repaint
  return 0

-- ---------------------------------------------------------------- the tool
::method onBrush
  self~chooseBrush(.PaintRegistry~brushNames[self~newComboBox(110)~selectedIndex])
::method onMenuBrush unguarded
  use arg info
  self~chooseBrush(.PaintRegistry~brushNames[.DlgUtil~loWord(info) - 700])
::method chooseBrush
  use strict arg name
  self~tool~brush = name
  self~showTool

::method onMedium
  self~chooseMedium(.PaintRegistry~mediumNames[self~newComboBox(111)~selectedIndex])
::method onMenuMedium unguarded
  use arg info
  self~chooseMedium(.PaintRegistry~mediumNames[.DlgUtil~loWord(info) - 720])
::method chooseMedium
  use strict arg name
  self~tool~medium = name
  self~showTool
  if name == "Knife" then self~status("The palette knife carries no paint: it drags and smears what is on this layer.")

::method onMixer
  self~chooseMixer(.PaintRegistry~mixerNames[self~newComboBox(112)~selectedIndex])
::method onMenuMixer unguarded
  use arg info
  self~chooseMixer(.PaintRegistry~mixerNames[.DlgUtil~loWord(info) - 740])
::method chooseMixer
  use strict arg name
  self~tool~mixer = name
  self~showTool
  self~status("Mixing as" .PaintRegistry~mixer(name)~title". Try blue over wet yellow with each.")

::method onSize
  self~tool~size = self~newTrackBar(113)~pos
::method onTilt
  self~tool~tilt = (self~newCheckBox(114)~checked == 1)

-- ---------------------------------------------------------------- layers
::method refreshLayers             -- the list shows the top layer first; a sketch says so
  doc = self~canvas~document
  list = self~newListBox(120)
  list~deleteAll
  n = doc~layers~items
  do k = n to 1 by -1
    L = doc~layer(k)
    if L~visible then mark = "[x]"
    else mark = "[ ]"
    if L~isSketch then list~add(mark L~name "(sketch) -" L~opacity"%")
    else list~add(mark L~name "-" L~opacity"%")
  end
  list~selectIndex(n - doc~active + 1)
  self~newTrackBar(126)~setPos(doc~activeLayer~opacity)
  self~showSketchState

::method showSketchState           -- the check box and the menu item say whether the sketch is shown
  doc = self~canvas~document
  k = doc~firstSketch
  shown = .false
  if k > 0 then shown = doc~layer(k)~visible
  if shown then do
    self~newCheckBox(138)~check
    self~menu~check(629)
  end
  else do
    self~newCheckBox(138)~uncheck
    self~menu~unCheck(629)
  end

::method layerOfRow
  use strict arg row
  return self~canvas~document~layers~items - row + 1

::method fitToolToLayer            -- a sketch layer takes the pencil; a paint layer gets its paint tool back
  doc = self~canvas~document
  if doc~activeLayer~isSketch then want = self~sketchTool
  else want = self~paintTool
  if self~tool \== want then do
    self~tool = want
    self~showTool
  end

::method onLayerPick
  doc = self~canvas~document
  row = self~newListBox(120)~selectedIndex
  if row < 1 then return
  doc~active = self~layerOfRow(row)
  self~newTrackBar(126)~setPos(doc~activeLayer~opacity)
  self~fitToolToLayer
  L = doc~activeLayer
  select
    when \L~visible then self~status("Layer" L~name "is hidden: show it to paint on it.")
    when L~isSketch then self~status("Sketching on" L~name": the lines stay over the painting while you paint under them.")
    otherwise self~status("Painting on layer" L~name".")
  end

::method onNewLayer unguarded
  doc = self~canvas~document
  doc~addLayer("Layer" (doc~layers~items + 1))
  self~fitToolToLayer
  self~refreshLayers

::method onNewSketch unguarded     -- the sketch layer: made if there is none, then chosen and shown
  doc = self~canvas~document
  k = doc~firstSketch
  if k == 0 then doc~addLayer("Sketch", "SKETCH")
  else doc~active = k
  L = doc~activeLayer
  if \L~visible then do
    L~visible = .true
    self~repaintRegion(doc~layerBox(doc~active), .set~new, "Sketch shown", doc~active)
  end
  self~fitToolToLayer
  self~refreshLayers
  self~status("Sketching on" L~name": sepia pencil. Choose a paint layer to paint under the sketch.")

::method onShowSketch              -- the check box
  self~showSketch(self~newCheckBox(138)~checked == 1)

::method onMenuShowSketch unguarded
  self~showSketch(\self~menu~isChecked(629))

::method showSketch                -- every sketch layer shown or hidden
  use strict arg shown
  doc = self~canvas~document
  k = doc~firstSketch
  if k == 0 then do
    self~status("There is no sketch yet: Layer, New sketch layer.")
    self~showSketchState
    return
  end
  region = .nil
  do j = k to doc~layers~items
    doc~layer(j)~visible = shown
    region = paintUnion(region, doc~layerBox(j))
  end
  doc~changed = .true
  self~refreshLayers
  if shown then what = "Sketch shown"
  else what = "Sketch hidden"
  self~repaintRegion(region, .set~new, what, k)

::method onDeleteLayer unguarded
  doc = self~canvas~document
  if \doc~removeLayer(doc~active) then do
    self~status("The last layer cannot be deleted.")
    return
  end
  self~fitToolToLayer
  self~refreshLayers
  self~repaint

::method onToggleLayer unguarded
  doc = self~canvas~document
  L = doc~activeLayer
  L~visible = \L~visible
  doc~changed = .true
  self~refreshLayers
  if L~visible then what = "Layer" L~name "shown"
  else what = "Layer" L~name "hidden"
  self~repaintRegion(doc~layerBox(doc~active), .set~new, what, doc~active)   -- its grid is as it was; the layers above it mixed with it

::method onLayerUp unguarded
  doc = self~canvas~document
  if doc~moveLayer(doc~active, 1) then do
    self~refreshLayers
    self~repaint
  end
  else self~status("A sketch stays above the paint, and the top layer cannot go higher.")

::method onLayerDown unguarded
  doc = self~canvas~document
  if doc~moveLayer(doc~active, -1) then do
    self~refreshLayers
    self~repaint
  end
  else self~status("A paint layer stays below the sketch, and the bottom layer cannot go lower.")

::method onOpacity
  doc = self~canvas~document
  doc~activeLayer~opacity = self~newTrackBar(126)~pos
  doc~changed = .true
  self~refreshLayers
  self~repaintRegion(doc~layerBox(doc~active), .set~of(doc~active), "Opacity" doc~activeLayer~opacity"%")

::method onImportSketch unguarded  -- a picture of a line drawing, traced into pencil strokes on a new sketch layer
  nul = "00"~x2c
  filter = "Pictures (*.bmp;*.png;*.jpg;*.jpeg;*.gif;*.webp;*.ppm;*.pgm)" || nul || "*.bmp;*.png;*.jpg;*.jpeg;*.gif;*.webp;*.ppm;*.pgm" || nul || "All files (*.*)" || nul || "*.*" || nul
  file = FileNameDialog("*.bmp", self~hwnd, filter, "LOAD", "Import a sketch picture")
  if file == 0 | file == "" then return
  self~importSketch(file)

::method importSketch              -- trace the picture in file onto a new sketch layer
  use strict arg file, image = .nil                       -- image: the picture when the caller has read it already
  if image == .nil then image = .PaintImage~read(file)
  if \image~isA(.PaintImage) then do
    nl = "0a"~x2c
    text = filespec("NAME", file) "is" image"." || nl || nl || -
           "ooPaint reads BMP, PPM and PGM, and in the browser JPEG, PNG, GIF and WebP too." || nl || -
           "Elsewhere a JPEG or PNG can be turned into a BMP first, for example:" || nl || -
           "magick sketch.jpg sketch.bmp"
    call MessageDialog text, self~hwnd, "Import a sketch picture", "OK", "INFORMATION"
    return
  end
  doc = self~canvas~document
  tracer = .SketchTracer~new
  tracer~log = .StatusLog~new(self)
  t = time("R")
  name = filespec("NAME", file)
  pairs = tracer~trace(image, doc, name, doc~clock)
  if pairs~items == 0 then do
    self~status("No lines found in" name".")
    return
  end
  k = doc~layers~items                                   -- the new sketch layer is the top one
  self~fitToolToLayer
  self~refreshLayers
  how = tracer~kernels~name "kernels"
  if tracer~photo then how = how", a photo of paper"
  what = "Sketch traced from" name "(" || tracer~lines "lines," tracer~hatches "hatching strokes," time("E")~format(, 1) "s," how || ")"
  parse value tracer~area with ax ay aw ah               -- the view goes to the sketch: a tall one is centred, off the window's left
  c = self~canvas
  c~measure
  c~scrollTo(ax + aw / 2 - c~viewWidth / 2, ay + ah / 2 - c~viewHeight / 2)
  self~fitScrollBars
  self~repaintRegion(0 0 doc~width doc~height, .set~of(k), what, k)   -- its strokes have not been drawn yet: no box of their own

-- ---------------------------------------------------------------- edit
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

::method onUndo unguarded          -- only the region the step touched is repainted
  doc = self~canvas~document
  step = doc~undo
  if step == .nil then do
    self~status("Nothing to undo.")
    return
  end
  region = .nil
  dirty = .set~new
  low = .nil                                       -- the lowest layer whose paint changed, when no layer is dirty
  do pair over step
    cmd = pair[2]
    if cmd~kind == "CLEAR" then do                 -- the layer's earlier paint comes back: everything it drew
      k = doc~indexOf(pair[1])
      if doc~undoInPlace(pair[1], cmd) then do         -- its grid put back whole: the layer needs only drawing
        if low == .nil then low = k
        else low = min(low, k)
      end
      else dirty~put(k)
      region = paintUnion(region, doc~layerBox(k))
    end
    else if cmd~kind == "STROKE" then do
      k = doc~indexOf(pair[1])
      if doc~undoInPlace(pair[1], cmd) then do         -- its cells put back: the layer needs no new working, only drawing
        if low == .nil then low = k
        else low = min(low, k)
      end
      else dirty~put(k)
      region = paintUnion(region, cmd~bbox)
    end
    else if cmd~kind == "DRY" then do                  -- the water comes back; no colour changes, so nothing to draw
      if \doc~undoInPlace(pair[1], cmd) then do
        k = doc~indexOf(pair[1])
        dirty~put(k)
        region = paintUnion(region, doc~layerBox(k))
      end
    end
  end
  if region == .nil then if dirty~items == 0 then do
    self~status("Undone: the layers are wet again.")
    return
  end
  self~repaintRegion(region, dirty, "Undone", low)

::method onDry unguarded
  doc = self~canvas~document
  doc~dryAll
  self~status("All layers are dry: new paint will no longer mix with what is there.")

::method onClearLayer unguarded
  doc = self~canvas~document
  k = doc~active
  region = doc~layerBox(k)
  L = doc~activeLayer
  cmd = .ClearCommand~new
  snap = L~grid~snapshot                               -- kept for undo
  prior = L~lastTime
  doc~record(.array~of(.array~of(L, cmd)))
  doc~keepUndo(cmd, .array~of(snap, prior, L~commands~items))
  self~repaintRegion(region, .set~of(k), "Cleared")

-- ---------------------------------------------------------------- file
::method mayDiscard                -- .true when the picture's unsaved work may go: saved, or the user says so
  doc = self~canvas~document
  if \doc~changed then return .true
  answer = MessageDialog("The picture has changes that are not saved. Save them first?", self~hwnd, "ooPaint", "YESNOCANCEL", "QUESTION")
  if answer == 6 then return self~save(self~fileName)    -- IDYES
  if answer == 7 then return .true                       -- IDNO
  return .false                                          -- IDCANCEL

::method save                      -- to file, or ask where when it is ""; answers .true if it was saved
  use strict arg file
  if file == "" then do
    filter = self~FILTER || "00"~x2c || "*.oop" || "00"~x2c
    file = FileNameDialog("painting.oop", self~hwnd, filter, "SAVE", "Save the picture", "oop")
    if file == 0 | file == "" then return .false
  end
  doc = self~canvas~document
  if \doc~saveAs(file) then do
    call MessageDialog "Could not write" file".", self~hwnd, "ooPaint", "OK", "ERROR"
    return .false
  end
  self~fileName = file
  self~showTitle
  self~status("Saved the record of" doc~commandCount "commands to" file".")
  if \.oodn~isA(.String) then .oodn~deliver(file, "ooPaint picture", "text/plain")   -- in the browser: a copy for the user's own computer
  return .true

::method useDocument               -- show another picture from its top left
  use strict arg doc, file
  self~canvas~document = doc
  self~fileName = file
  self~canvas~scrollTo(0, 0)
  self~canvas~measure
  self~fitScrollBars
  self~fitToolToLayer
  self~refreshLayers
  self~showTitle
  self~repaint

::method onFileNew unguarded       -- the size first (Cancel costs nothing), then the question about unsaved work
  doc = self~canvas~document
  d = .NewPictureDialog~new(doc~width doc~height)
  d~execute("SHOWTOP")
  if d~size == "" then return
  if \self~mayDiscard then return
  parse value d~size with w h
  self~useDocument(self~newDocument(w, h), "")
  self~status("A new picture," w "x" h "pixels.")

::method onFileOpen unguarded
  if \self~mayDiscard then return
  filter = self~FILTER || "00"~x2c || "*.oop" || "00"~x2c
  file = FileNameDialog("*.oop", self~hwnd, filter, "LOAD", "Open a picture")
  if file == 0 | file == "" then return
  doc = .PaintDocument~load(file)
  if doc == .nil then do
    call MessageDialog file "is not an ooPaint picture.", self~hwnd, "ooPaint", "OK", "ERROR"
    return
  end
  self~useDocument(doc, file)

::method onDrop unguarded          -- files dropped on the window: an ooPaint picture is opened, a picture is traced to a sketch layer
  use arg files, point, id
  done = 0
  do file over files
    name = filespec("NAME", file)
    s = .stream~new(file)
    first = ""
    if s~open("READ") == "READY:" then do
      first = s~linein~word(1)
      s~close
    end
    if first == "OOPAINT" then do
      if done == 0 then if self~mayDiscard then do          -- one picture can be open: the first dropped
        doc = .PaintDocument~load(file)
        if doc \== .nil then do
          self~useDocument(doc, name)
          self~status("Opened" name", dropped on the window.")
          done = done + 1
        end
      end
    end
    else do
      image = .PaintImage~read(file)
      if image~isA(.PaintImage) then do
        self~importSketch(file, image)
        done = done + 1
      end
      else self~status(name "is" image || ".")
    end
    if file~pos("/drop/") == 1 then call SysFileDelete file   -- the port's copy of the dropped file; the user's own file is not touched
  end

::method onFileSave unguarded
  self~save(self~fileName)

::method onFileSaveAs unguarded
  self~save("")

::method onFileExport unguarded    -- the same record, drawn by another renderer
  filter = "SVG pictures (*.svg)" || "00"~x2c || "*.svg" || "00"~x2c
  file = FileNameDialog("painting.svg", self~hwnd, filter, "SAVE", "Export the picture as SVG", "svg")
  if file == 0 | file == "" then return
  svg = .SvgRenderer~new
  self~canvas~document~replay(svg)
  if \svg~saveAs(file) then do
    call MessageDialog "Could not write" file".", self~hwnd, "ooPaint", "OK", "ERROR"
    return
  end
  self~canvas~repaint              -- the replay reworked the grids: the screen is redrawn from them too
  self~status("Exported" file "with" svg~marks~items "marks.")
  if \.oodn~isA(.String) then .oodn~deliver(file, "ooPaint picture", "image/svg+xml")   -- in the browser: hand the file to the user

::method onFileExit unguarded
  self~ok

::method validate unguarded        -- Close, Exit and Enter come here before the dialog ends
  return self~mayDiscard

::method cancel unguarded          -- Escape and the window's close box
  if \self~mayDiscard then return 0
  return self~cancel:super

-- ---------------------------------------------------------------- help
::method onDemo unguarded          -- a picture made by commands alone: the vector record at work
  doc = self~canvas~document
  .PaintDemo~paint(doc)
  self~refreshLayers
  self~repaint

::method onAbout unguarded
  text = "ooPaint" self~module_version": natural-media painting in plain ooDialog." || "0a"~x2c || "0a"~x2c || -
         "Layers, a sketch over the painting, pigment mixing (Kubelka-Munk), bristle brushes, oil, watercolour, chalk, pencil and the palette knife." || "0a"~x2c || "0a"~x2c || -
         "Raster kernels here:" .PaintKernels~best~name || "." || "0a"~x2c || "0a"~x2c || -
         "Architecture: Tom Dyer.  Code: Claude (Opus 5.5), Claude (Sonnet 5.6)." || "0a"~x2c || -
         "Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0."
  call MessageDialog text, self~hwnd, "About ooPaint", "OK", "INFORMATION"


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


::class StatusLog                  -- progress of a long job, one line at a time, in the dialog's status line
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-11"
::method init
  expose dlg
  use strict arg dlg
::method say
  expose dlg
  use strict arg text
  dlg~status(text)

-- ---------------------------------------------------------------- File, New: the picture's size
::class NewPictureDialog subclass UserDialog
/* Asks the size of a new picture: a list of common sizes, and the width and
   height, which follow the list and can be typed.  After execute, size is
   "width height", or "" when the dialog was cancelled.  A picture is 200 to
   4000 pixels each way: smaller is no room to paint; larger takes a grid of
   1.8 million cells a layer and slow repaints. */
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-30"
::constant MIN 200
::constant MAX 4000
::attribute size get
::method sizes class               -- the list: label, width, height
  return .array~of(.array~of("Landscape, 1200 x 800", 1200, 800), -
                   .array~of("Portrait, 800 x 1200", 800, 1200), -
                   .array~of("Square, 1000 x 1000", 1000, 1000), -
                   .array~of("Screen, 1920 x 1080", 1920, 1080), -
                   .array~of("A4 portrait at 150 dpi, 1240 x 1754", 1240, 1754), -
                   .array~of("A4 landscape at 150 dpi, 1754 x 1240", 1754, 1240))
::method init
  expose size first
  use strict arg first = "1200 800"                       -- the size the dialog starts at: the current picture's
  size = ""
  parse var first data.11 data.12                        -- the boxes' first values, as dialog data: set in initDialog
  forward class (super) array (data.) continue           -- they do not reach the page on ooDialog/WASM
  self~create(40, 30, 220, 92, "New picture", "CENTER")
::method defineDialog
  self~createStaticText(-1, 8, 9, 50, 10, , "Size")
  self~createComboBox(10, 60, 7, 152, 80, "LIST")
  self~createStaticText(-1, 8, 29, 50, 10, , "Width (pixels)")
  self~createEdit(11, 60, 27, 50, 12, "NUMBER")
  self~createStaticText(-1, 8, 47, 50, 10, , "Height (pixels)")
  self~createEdit(12, 60, 45, 50, 12, "NUMBER")
  self~createStaticText(-1, 116, 29, 100, 30, , "200 to 4000 each way")
  self~createPushButton(IDOK, 106, 70, 50, 14, "DEFAULT", "Make it")
  self~createPushButton(IDCANCEL, 162, 70, 50, 14, , "Cancel")
  self~connectComboBoxEvent(10, "SELCHANGE", onSizeChosen)
::method initDialog
  expose first
  combo = self~newComboBox(10)
  pick = 0
  do entry over self~class~sizes
    combo~add(entry[1])
    if entry[2] entry[3] == first then pick = combo~items
  end
  if pick > 0 then combo~selectIndex(pick)
::method onSizeChosen unguarded    -- a size from the list fills the two boxes
  k = self~newComboBox(10)~selectedIndex
  if k < 1 then return 0
  entry = self~class~sizes[k]
  self~newEdit(11)~setText(entry[2])
  self~newEdit(12)~setText(entry[3])
  return 0
::method ok unguarded
  expose size
  w = self~newEdit(11)~getText~strip
  h = self~newEdit(12)~getText~strip
  if \w~dataType("W") | \h~dataType("W") then bad = .true
  else bad = w < self~MIN | w > self~MAX | h < self~MIN | h > self~MAX
  if bad then do
    call MessageDialog "A picture is" self~MIN "to" self~MAX "pixels wide and high.", self~hwnd, "New picture", "OK", "WARNING"
    return 0
  end
  size = (w + 0) (h + 0)
  return self~ok:super
