/* OodFlowChart.cls -- the flow chart as an ooDialog control.  It is drawn on
   an owner-drawn push button (connectDraw, getDC) and takes the mouse
   through the Mouse class, so it runs unchanged on Windows ooDialog,
   ooDialog/WASM and the Linux Qt6 renderer.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   In a dialog (a UserDialog that inherits OodFlowChartHost):
     defineDialog:  self~defineFlowChart(id, x, y, cx, cy)
     initDialog:    fc = self~flowChart(id)           -- an OodFlowChart
   then
     fc~setGraph(.OodFlowMermaid~read(text))          or fc~loadFile(path)
     fc~graph~addNode("A", "STEP", "Read")            the object graph, live
     fc~inspectors~insert(myInspector, .nil)          a plug-in, asked first
     fc~listener = obj                                obj~flowEvent(fc, event, node, detail):
                                                      CLICK, COMMAND (when chosen), PAUSED, RESUMED
     fc~reached("A")                                  from a running program's thread
   The mouse: a click selects a node or an edge (and asks the inspectors);
   the right button opens the inspectors' pop-up menu for a node, an edge or
   the chart (breakpoints, marks, Continue, places); dragging a node moves it
   and pins it there (the layout keeps it); dragging the background moves
   the chart; the wheel zooms; a double click on the background fits it.
   Listener events: CLICK (node or .nil), EDGE (the edge as the node
   argument; detail "fromId toId"), MOVED (detail the new x y in chart
   units), COMMAND, PAUSED, RESUMED, INFO.

   reached(id) is the hook for a program being watched (a SLAM's turns, an
   interpreter's steps): the node becomes CURRENT, the one before VISITED,
   the edge between them TAKEN.  At a node with a breakpoint the calling
   thread waits until Continue is chosen or resume is sent.  So call it from
   the program's own thread, never from the thread that handles the
   dialog's events: that thread must stay free to deliver the Continue.
*/

::class OodFlowChart public
::attribute dialog get
::attribute surface get              -- the owner-drawn button
::attribute view get
::attribute inspectors get           -- asked in order; OodFlowBreakInspector last
::attribute listener                 -- .nil, or an object with flowEvent(chart, event, node, detail)
::attribute pausedAt get             -- the node a program waits at, or .nil
::method init
  expose dialog surface view inspectors listener pausedAt gate current fitPending down
  use strict arg dialog, surface, graph = (.OodFlowGraph~new)
  view = .OodFlowView~new(graph)
  inspectors = .array~of(.OodFlowBreakInspector~new)
  listener = .nil
  pausedAt = .nil
  gate = .OodFlowGate~new
  current = .nil
  fitPending = .true
  down = .nil
::method graph
  expose view
  return view~graph
::method setGraph                    -- a new graph: laid out and fitted when next drawn
  expose view fitPending current pausedAt
  use strict arg graph
  view~graph = graph
  view~laidOut = -1
  view~selected = .nil
  view~selectedEdge = .nil
  current = .nil
  fitPending = .true
  self~redraw
::method loadFile                    -- a chart file: .json in our JSON form, anything else Mermaid
  use strict arg path
  if path~right(5)~lower == ".json" then self~setGraph(.OodFlowJson~readFile(path))
  else self~setGraph(.OodFlowMermaid~readFile(path))
::method saveFile                    -- the chart, places set by hand, breakpoints and marks: .json or Mermaid
  use strict arg path
  if path~right(5)~lower == ".json" then .OodFlowJson~writeFile(self~graph, path)
  else do
    s = .stream~new(path)
    s~open("WRITE REPLACE")
    s~arrayOut(.OodFlowMermaid~write(self~graph))
    s~close
  end
::method selectEdge                  -- an edge, or .nil; a node selected is let go
  expose view
  use strict arg edge
  view~selectedEdge = edge
  view~selected = .nil
::method selectedEdge
  expose view
  return view~selectedEdge
::method select                      -- a node, or .nil; an edge selected is let go
  expose view
  use strict arg node
  view~selectedEdge = .nil
  view~selected = node
::method selected
  expose view
  return view~selected
::method rebind unguarded           -- after the graph was built anew: the current, paused and selected nodes found again by id
  expose current pausedAt view
  if current \== .nil then current = self~graph~node(current~id)
  if view~selected \== .nil then view~selected = self~graph~node(view~selected~id)
::method fit                         -- fitted to the control when next drawn
  expose fitPending
  fitPending = .true
::method size                        -- "width height" of the control, in pixels
  expose surface
  r = surface~clientRect
  return (r~right - r~left) (r~bottom - r~top)

/* ---- drawing (guarded: one thread draws at a time) ---- */
::method paintInto                   -- the whole chart, on a DC of the control
  expose surface view fitPending
  use strict arg dc
  parse value self~size with w h
  if view~needsLayout then do
    view~relayout(.OodFlowDCMeasure~new(surface, dc, view~style))
    fitPending = .true
  end
  if fitPending then do
    view~fit(w, h)
    fitPending = .false
  end
  view~paint(surface, dc, w, h)
::method redraw
  expose surface
  dc = surface~getDC
  if dc == 0 | dc == .nil then return
  self~paintInto(dc)
  surface~freeDC(dc)

/* ---- the mouse ---- */
::method mouseDown unguarded
  expose view down
  use strict arg x, y, mouse
  down = .array~of(x, y, view~nodeAt(x, y), .false)
  mouse~capture
::method mouseMove unguarded
  expose view down
  use strict arg x, y, state
  if down == .nil then return
  if state~caselessPos("lButton") == 0 then return
  if \down[4] then do
    if abs(x - down[1]) + abs(y - down[2]) < 5 then return
    down[4] = .true                      -- a drag, not a click
  end
  if down[3] == .nil then view~pan(x - down[1], y - down[2])   -- the background: the chart moves
  else view~moveNode(down[3], x - down[1], y - down[2])        -- a node: it moves, and stays where it is put
  down[1] = x
  down[2] = y
  self~redraw
::method mouseUp unguarded
  expose view down inspectors
  use strict arg x, y, mouse
  mouse~releaseCapture
  if down == .nil then return
  wasDrag = down[4]
  node = down[3]
  down = .nil
  if wasDrag then do
    if node \== .nil then self~tell("MOVED", node, node~x~format(, 0) node~y~format(, 0))
    return
  end
  node = view~nodeAt(x, y)
  edge = .nil
  if node == .nil then edge = view~edgeAt(x, y)
  if edge \== .nil then do
    do insp over inspectors
      if insp~clickedEdge(self, edge, x, y) then leave
    end
    self~redraw
    self~tell("EDGE", edge, edge~from~id edge~to~id)
    return
  end
  do insp over inspectors
    if insp~clicked(self, node, x, y) then leave
  end
  self~redraw
  self~tell("CLICK", node, x y)
::method doubleClick unguarded
  expose view
  use strict arg x, y
  if view~nodeAt(x, y) \== .nil then return
  self~fit
  self~redraw
::method wheel unguarded             -- x y in the control, or "" for its centre
  expose view
  use strict arg x, y, delta
  if x == "" then do
    parse value self~size with w h .
    x = w / 2; y = h / 2
  end
  if delta > 0 then view~zoomAt(x, y, 1.15)
  else view~zoomAt(x, y, 1 / 1.15)
  self~redraw

/* The pop-up menu: every inspector's items, a line between each one's. */
::method contextMenu unguarded
  expose view inspectors surface dialog
  use strict arg x, y
  node = view~nodeAt(x, y)
  edge = .nil
  if node == .nil then edge = view~edgeAt(x, y)
  if node \== .nil then do
    self~select(node)
    self~redraw
  end
  if edge \== .nil then do
    self~selectEdge(edge)
    self~redraw
  end
  commands = .array~new                   -- id - 1000 -> (inspector, command)
  labels = .array~new                     -- "id label", or "-"
  do insp over inspectors
    if edge \== .nil then items = insp~edgeMenuItems(self, edge)
    else items = insp~menuItems(self, node)
    if items~items == 0 then iterate
    if labels~items > 0 then labels~append("-")
    do item over items
      if item == "-" then do
        labels~append("-")
        iterate
      end
      parse var item command label
      commands~append(.array~of(insp, command))
      labels~append(1000 + commands~items label)
    end
  end
  if commands~items == 0 then return
  menu = .PopupMenu~new(999)
  -- items go in from the last, each before the one put in after it (insertItem puts an item before another)
  before = 0
  do i = labels~items to 1 by -1
    sepId = 2000 + i
    if labels[i] == "-" then do
      if before == 0 then iterate
      menu~insertSeparator(before, sepId)
      before = sepId
      iterate
    end
    parse value labels[i] with id label
    if before == 0 then menu~insertItem(id, id, label)
    else menu~insertItem(before, id, label)
    before = id
  end
  p = .Point~new(x, y)
  surface~client2screen(p)
  chosen = menu~track(p, dialog)
  menu~destroy
  if chosen < 1001 | chosen > 1000 + commands~items then return
  pick = commands[chosen - 1000]
  if edge \== .nil then do
    self~tell("COMMAND", edge, pick[2])   -- (told when chosen, before it is done: a Continue lets the program run at once)
    pick[1]~performOnEdge(self, edge, pick[2])
    return
  end
  self~tell("COMMAND", node, pick[2])
  pick[1]~perform(self, node, pick[2])

/* ---- a program being watched ---- */
::method reached unguarded           -- the program is at a node (its id); waits there at a breakpoint
  expose current pausedAt gate
  use strict arg id
  node = self~graph~node(id)
  if node == .nil then return .false
  if current \== .nil & current \== node then do
    current~setState("VISITED")
    do e over self~graph~outOf(current)
      if e~to == node then e~state = "TAKEN"
    end
  end
  current = node
  node~setState("CURRENT")
  if node~breakpoint then do
    node~setState("PAUSED")
    pausedAt = node
    gate~close
    self~redraw
    self~tell("PAUSED", node, "")
    gate~wait
    pausedAt = .nil
    node~setState("CURRENT")
    self~tell("RESUMED", node, "")
  end
  self~redraw
  return .true
::method resume unguarded            -- a program waiting at a breakpoint goes on
  expose gate
  gate~open
::method restart unguarded           -- every mark cleared, for a new run
  expose current
  current = .nil
  self~graph~clearStates
  self~redraw
::method tell unguarded           -- tell the listener an event (inspectors use it too: INFO)
  expose listener
  use strict arg event, node, detail
  if listener == .nil then return
  signal on syntax name told
  listener~flowEvent(self, event, node, detail)
told:
  return

/* Sizes measured on the control's DC, in the font the view draws with at scale 1. */
::class OodFlowDCMeasure public subclass OodFlowMeasure
::method init
  expose win dc font
  use strict arg win, dc, style
  self~init:super
  font = win~createFontEx(style~fontName, style~fontSize)
::method lineSize
  expose win dc font
  use strict arg line
  if line == "" then line = " "
  old = win~fontToDC(dc, font)
  s = win~getTextExtent(dc, line)
  win~fontToDC(dc, old)
  return s~width s~height

/* The dialog's side: a mixin for a UserDialog. */
::class OodFlowChartHost public mixinclass Object
::method oodfcTable private
  expose oodfcTable
  if \var("OODFCTABLE") then oodfcTable = .directory~new
  return oodfcTable
::method defineFlowChart
  use strict arg id, x, y, cx, cy
  self~createPushButton(id, x, y, cx, cy, "OWNER", "")
::method flowChart                   -- the chart of a control made by defineFlowChart (made the first time)
  use strict arg id, graph = .nil
  t = self~oodfcTable
  if t~hasIndex("V"id) then return t["V"id]
  surface = self~newPushButton(id)
  if graph == .nil then graph = .OodFlowGraph~new
  chart = .OodFlowChart~new(self, surface, graph)
  t["V"id] = chart
  self~connectDraw(id, "oodfc_draw")
  m = .Mouse~new(surface)
  t["M"id] = m
  m~connectEvent("LBUTTONDOWN", "oodfc_down", .true)
  m~connectEvent("MOUSEMOVE", "oodfc_move", .true)
  m~connectEvent("LBUTTONUP", "oodfc_up", .true)
  m~connectEvent("RBUTTONUP", "oodfc_menu", .true)
  m~connectEvent("LBUTTONDBLCLK", "oodfc_dbl", .true)
  m~connectEvent("MOUSEWHEEL", "oodfc_wheel", .true)
  return chart
::method oodfcByMouse private
  use strict arg mouse
  t = self~oodfcTable
  do i over t~allIndexes
    if i~left(1) \== "M" then iterate
    if t[i] == mouse then return t["V"i~substr(2)]
  end
  return .nil
::method oodfc_draw unguarded
  use arg id, lp, drawObj, itemID, flags, dc, r, itemData
  chart = self~oodfcTable["V"id]
  if chart \== .nil then chart~paintInto(dc)
  return .true
::method oodfc_down unguarded
  use arg state, pt, mouse
  chart = self~oodfcByMouse(mouse)
  if chart \== .nil then chart~mouseDown(pt~x, pt~y, mouse)
  return 0
::method oodfc_move unguarded
  use arg state, pt, mouse
  chart = self~oodfcByMouse(mouse)
  if chart \== .nil then chart~mouseMove(pt~x, pt~y, state)
  return 0
::method oodfc_up unguarded
  use arg state, pt, mouse
  chart = self~oodfcByMouse(mouse)
  if chart \== .nil then chart~mouseUp(pt~x, pt~y, mouse)
  return 0
::method oodfc_menu unguarded
  use arg state, pt, mouse
  chart = self~oodfcByMouse(mouse)
  if chart \== .nil then chart~contextMenu(pt~x, pt~y)
  return 0
::method oodfc_dbl unguarded
  use arg state, pt, mouse
  chart = self~oodfcByMouse(mouse)
  if chart \== .nil then chart~doubleClick(pt~x, pt~y)
  return 0
::method oodfc_wheel unguarded       -- the point comes in screen pixels
  use arg state, pt, mouse, delta
  chart = self~oodfcByMouse(mouse)
  if chart == .nil then return 0
  p = .Point~new(pt~x, pt~y)
  if chart~surface~screen2client(p) then chart~wheel(p~x, p~y, delta)
  else chart~wheel("", "", delta)
  return 0

::requires "ooDialog.cls"
::requires "OodFlowModel.cls"
::requires "OodFlowMermaid.cls"
::requires "OodFlowLayout.cls"
::requires "OodFlowView.cls"
::requires "OodFlowSources.cls"
::requires "OodFlowJson.cls"
