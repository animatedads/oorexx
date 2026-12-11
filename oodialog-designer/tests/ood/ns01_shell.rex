/* ns01_shell.rex -- the native designer's three new components together, in
   one dialog, with one set of steps for ooDialog/WASM and the Linux Qt6
   renderer: a form canvas and a property grid side by side, split by a bar.
   A click on the canvas selects a control and the grid shows it; a drag
   moves it and the grid follows; the grid edits its text and the canvas
   follows; the bar is dragged.  The program prints the result at OK.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
d = .Shell~new
d~execute("SHOWTOP")
say "ns01 ended"
::requires "ooDialog.cls"
::requires "OodSurfaceDlg.cls"

::class Shell subclass UserDialog inherit OodSurfaceHost OodSplitterHost OodPropertyGridHost
::attribute canvas
::attribute grid
::attribute splitter
::method cancel unguarded              -- Escape: the editors first
  if self~surfaceTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 340, 210, "Native designer: canvas, grid, splitter", "CENTER")
::method defineDialog
  self~defineSurface(100, 0, 0, 10, 10, "canvas", 101)
  self~definePropertyGrid(110, 0, 0, 10, 10, 111, 112, 113, 114, "grid")
  self~defineSplitBar(120, "bar")
  self~createStaticText(130, 4, 196, 250, 10, "", "ready")
  self~createPushButton(IDOK, 280, 192, 56, 14, "DEFAULT", "OK")
::method initDialog
  expose model
  model = .OodCanvasModel~new(150, 100, "Order")
  model~add(.OodCanvasItem~new("lblName", "STATIC", 8, 10, 40, 10, "Name:"))
  model~add(.OodCanvasItem~new("txtName", "EDIT", 50, 8, 90, 12, ""))
  model~add(.OodCanvasItem~new("chkGift", "CHECKBOX", 8, 30, 70, 10, "Gift wrap"))
  model~add(.OodCanvasItem~new("btnOk", "PUSHBUTTON", 90, 78, 50, 14, "OK"))
  self~canvas = .OodFormCanvas~new(model)
  self~canvas~originX = 12; self~canvas~originY = 34
  self~canvas~listener = self
  self~grid = .OodPropertyGrid~new(.OodPropertySet~new)
  self~grid~listener = self
  self~attachSurface(100, self~canvas, 101)
  self~attachPropertyGrid(110, self~grid)
  left = .OodSplitPane~new("canvas"); left~fill(self~newPushButton(100), 2)
  right = .OodSplitPane~new("grid")
  right~fill(.GridBox~new(self, 110, 114), 2)
  split = .OodSplit~new("V", left, right, 300, 120)
  split~keep = "FIRST"; split~minSecond = 120
  self~splitter = .OodSplitter~new(split)
  self~splitter~margins = "4 4 4 34"
  self~splitter~listener = self
  self~attachSplitter(self~splitter)
::method propsFor private               -- the grid's properties for a canvas item
  use strict arg it
  ps = .OodPropertySet~new
  p = ps~add(.OodProperty~new("id", "Name", "TEXT", it~id)); p~readOnly = .true
  ps~add(.OodProperty~new("text", "Text", "TEXT", it~text))
  ps~add(.OodProperty~new("x", "Left", "NUMBER", it~x))
  ps~add(.OodProperty~new("y", "Top", "NUMBER", it~y))
  ps~add(.OodProperty~new("w", "Width", "NUMBER", it~w))
  ps~add(.OodProperty~new("h", "Height", "NUMBER", it~h))
  do p over ps~items; p~data = it; end
  return ps
::method canvasSelected unguarded
  use arg cv, sel
  if sel~items = 1 then do
    self~grid~setProperties(self~propsFor(sel[1]))
    self~status("selected" sel[1]~id)
  end
  else self~grid~setProperties(.OodPropertySet~new)
::method canvasChanged unguarded
  use arg cv, what, changes
  if self~canvas~selection~items = 1 then do      -- the grid follows a move or a resize
    it = self~canvas~selection[1]
    ps = self~grid~properties
    do n over .array~of("x", "y", "w", "h")
      p = ps~property(n)
      if p \== .nil then p~value = it~send(n)
    end
    self~grid~redraw
  end
  self~status(what~lower changes[1][1]~id changes[1][3]~makeString("L", " "))
::method propertyChanged unguarded
  use arg grid, prop, old
  it = prop~data
  it~send(prop~name"=", prop~value)
  self~canvas~redraw
  self~status("set" prop~name "of" it~id)
::method splitMoved unguarded
  use arg sp, split
  self~status("split at" split~position)
::method status unguarded
  use arg t
  self~newStatic(130)~setText(t)
::method ok
  expose model
  do it over model~items
    say it~id it~x it~y it~w it~h "["it~text"]"
  end
  ps = self~grid~properties
  out = "grid:"
  do p over ps~items; out = out p~name"="p~value; end
  say out
  say "split moved:" (self~splitter~splits[1]~position \= 300)
  return self~ok:super

::class GridBox                          -- the grid and its scroll bar placed as one item
::method init
  expose dlg id barId
  use arg dlg, id, barId
::method placeAt
  expose dlg id barId
  use arg x, y, w, h
  g = dlg~newPushButton(id); g~moveTo(x, y); g~resizeTo(w - 14, h)
  grid = dlg~surfaceControl(id)
  if grid \== .nil then grid~clientOrigin = .array~of(x, y)
  b = dlg~newScrollBar(barId); b~moveTo(x + w - 14, y); b~resizeTo(14, h)
