/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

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
   units), UNDONE, SELECT (by a key), COMMAND, PAUSED, RESUMED, INFO;
   (v0.4) ROW (detail the row's name), OPENED and CLOSED (detail the body's name).
   (v0.5) WATCHING, UNWATCHED (detail the method), TRACE (a result, or "left NAME").
   watch(row) and unwatch: a running method in its flow (OodFlowTracer).
   stepOn: a program waiting goes on to the next node and waits there.
   Keys, when the chart has the focus (v0.3): arrows select the next node
   that way, Home fits, + and - zoom, F5 is Continue, F6 is Step (v0.5), Shift+F10 or the menu
   key opens the menu, Ctrl+Z undoes the last move.  Mermaid subgraphs are
   drawn as boxes round their nodes.

   v0.4: tables, classes and triggers.  A node may have rows (columns,
   attributes, methods): a click on one selects it (ROW, detail the row's
   name).  A double click on a row or a node with a body (a method, a
   trigger) opens the body in the chart: a band at the top says where it
   is; a click on the band, Backspace or back goes up again (OPENED,
   CLOSED).  Enter opens the selected row or node.  map: an OodFlowMap;
   when a step is reached or clicked its rows in mapView's chart are lit.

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
::attribute map                      -- (v0.4) an OodFlowMap, or .nil: its flow's steps light its db's rows
::attribute stepping                 -- (v0.5) .true: a program waits at every node it reaches, not only at breakpoints
::attribute mapView                  -- (v0.4) the chart that shows the map's db graph: redrawn when lit
::method init
  expose dialog surface view inspectors listener pausedAt gate current fitPending down undos stack keepPlace tracer
  use strict arg dialog, surface, graph = (.OodFlowGraph~new)
  undos = .array~new
  stack = .array~new
  tracer = .nil
  keepPlace = .false
  self~map = .nil
  self~mapView = .nil
  self~stepping = .false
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
::method setGraph                    -- a new graph: laid out and fitted when next drawn (any bodies opened are closed)
  expose view fitPending current pausedAt stack
  use strict arg graph
  stack~empty
  view~crumb = ""
  self~show(graph)
::method show private unguarded
  expose view fitPending current
  use strict arg graph
  view~selectedRow = .nil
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
  expose surface view fitPending keepPlace
  use strict arg dc
  parse value self~size with w h
  if view~needsLayout then do
    view~relayout(.OodFlowDCMeasure~new(surface, dc, view~style))
    if \keepPlace then fitPending = .true
  end
  keepPlace = .false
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
    if down[3] \== .nil then self~rememberPlace(down[3])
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
  if view~crumb \== "" & y < 20 then do  -- (v0.4) the band: back up
    self~back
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
  row = .nil
  if node \== .nil then row = view~rowAt(x, y)
  view~selectedRow = row
  if node \== .nil then self~lightMap(node)
  self~redraw
  self~tell("CLICK", node, x y)
  if row \== .nil then self~tell("ROW", node, row~name)
::method doubleClick unguarded
  expose view
  use strict arg x, y
  node = view~nodeAt(x, y)
  if node \== .nil then do             -- (v0.4) a row or a node with a body: opened
    row = view~rowAt(x, y)
    if row \== .nil then if row~hasBody then return self~openRow(row)
    if node~body \== .nil then return self~open(node~body, node~id)
    return
  end
  if view~crumb \== "" & y < 20 then return
  self~fit
  self~redraw

/* ---- bodies (v0.4) ---- */
::method openRow unguarded           -- a row's body, made from its method the first time
  use strict arg row
  if row~body == .nil then row~body = .OodFlowRexx~bodyFor(row)
  if row~body == .nil then return .false
  return self~open(row~body, row~ref)
::method open unguarded              -- a body shown in the chart; back goes up again
  expose stack view current
  use strict arg graph, name
  stack~append(.array~of(view~graph, name, view~scale, view~ox, view~oy, view~selected, current))
  self~show(graph)
  view~crumb = self~crumbText
  self~redraw
  self~tell("OPENED", .nil, name)
  return .true
::method back unguarded              -- up from a body; .false at the top
  expose stack view current fitPending keepPlace
  if stack~items == 0 then return .false
  top = stack[stack~items]
  stack~delete(stack~items)
  view~graph = top[1]
  view~laidOut = -1
  view~restore(top[3], top[4], top[5])
  view~selected = top[6]
  view~selectedEdge = .nil
  view~selectedRow = .nil
  current = top[7]
  fitPending = .false
  keepPlace = .true
  view~crumb = self~crumbText
  self~redraw
  self~tell("CLOSED", .nil, top[2])
  return .true
::method depth unguarded             -- how many bodies down the chart is
  expose stack
  return stack~items
::method crumbText private unguarded
  expose stack
  if stack~items == 0 then return ""
  t = ""
  do s over stack
    if t \== "" then t = t || " > "
    t = t || s[2]
  end
  return t
/* ---- a running method, watched (v0.5): OodFlowTracer ---- */
::method watch unguarded             -- a METHOD row's method traced in its flow; the flow opened
  expose tracer
  use strict arg row
  if tracer == .nil then tracer = .OodFlowTracer~new(self)
  g = tracer~watch(row)
  if self~graph \== g then self~open(g, row~ref)
  self~tell("WATCHING", .nil, row~ref)
  return tracer
::method unwatch unguarded           -- the method as it was
  expose tracer
  if tracer == .nil then return .false
  if \tracer~watching then return .false
  ref = tracer~row~ref
  tracer~unwatch
  if self~pausedAt \== .nil then self~resume       -- (a method waiting goes on)
  self~tell("UNWATCHED", .nil, ref)
  return .true
::method tracer unguarded            -- the tracer, or .nil
  expose tracer
  return tracer
::method watching unguarded
  expose tracer
  if tracer == .nil then return .false
  return tracer~watching

::method lightMap unguarded          -- (v0.4) the rows a step touches lit in the map's chart
  use strict arg node
  if self~map == .nil then return 0
  if self~map~flow \== self~graph then return 0
  hit = self~map~light(node)
  if self~mapView \== .nil then self~mapView~redraw
  return hit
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
    view~selectedRow = view~rowAt(x, y)     -- (v0.5) the menu can act on the row under the mouse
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

/* ---- undo for places set by hand (v0.3) ---- */
::method rememberPlace private unguarded
  expose undos
  use strict arg n
  undos~append(.array~of(n, n~pinned, n~pinX, n~pinY, n~x, n~y))
  if undos~items > 50 then undos~delete(1)
::method canUndo unguarded
  expose undos
  return undos~items > 0
::method undoMove unguarded          -- the last node moved by hand goes back where it was
  expose undos view
  if undos~items == 0 then return .false
  u = undos[undos~items]
  undos~delete(undos~items)
  n = u[1]
  if self~graph~node(n~id) \== n then return .false     -- (gone from the graph since)
  if u[2] then view~placeNode(n, u[3], u[4])
  else do
    view~placeNode(n, u[5], u[6])      -- back to where the layout had it, and the layout places it again
    n~unpin
  end
  self~redraw
  self~tell("UNDONE", n, "")
  return .true

/* ---- the keyboard (v0.3), when the chart has the focus ----
   Arrows: the next node that way is selected.  Home: fit.  + and -: zoom.
   F5: Continue.  F6 (v0.5): Step.  Shift+F10 or the menu key: the pop-up menu for the
   selected node.  Ctrl+Z: undo the last move. */
::method key unguarded
  expose view
  use strict arg key, shift, ctrl
  select
    when key >= 37 & key <= 40 then do          -- (v0.4) up and down a node's rows first (Rexx's & does not stop early)
      done = .false
      if key == 38 | key == 40 then done = self~rowStep(key)
      if \done then self~step(key)
    end
    when key == 36 then do
      self~fit
      self~redraw
    end
    when key == 107 | key == 187 then self~wheel("", "", 120)
    when key == 109 | key == 189 then self~wheel("", "", -120)
    when key == 116 then self~resume
    when key == 117 then if self~pausedAt \== .nil then self~stepOn     -- (v0.5) F6: step
    when key == 93 | (key == 121 & shift) then do
      n = view~selected
      if n == .nil then do
        parse value self~size with w h .
        self~contextMenu(w % 2, h % 2)
      end
      else self~contextMenu((n~x * view~scale + view~ox)~format(, 0), (n~y * view~scale + view~oy)~format(, 0))
    end
    when key == 90 & ctrl then self~undoMove
    when key == 8 then self~back                 -- (v0.4) Backspace: up from a body
    when key == 13 then do                       -- (v0.4) Enter: the selected row's or node's body
      if view~selectedRow \== .nil then do
        if view~selectedRow~hasBody then self~openRow(view~selectedRow)
      end
      else if view~selected \== .nil then if view~selected~body \== .nil then self~open(view~selected~body, view~selected~id)
    end
    otherwise nop
  end
::method rowStep private unguarded    -- (v0.4) Up or Down within the selected node's rows; .false at an end
  expose view
  use strict arg key
  n = view~selected
  if n == .nil then return .false
  rows = n~rows
  if rows~items == 0 then return .false
  r = view~selectedRow
  if r == .nil then i = 0; else i = rows~index(r)
  if key == 40 then i = i + 1; else i = i - 1
  if i < 1 | i > rows~items then do
    if i < 1 & r \== .nil then do      -- up from the first row: the node itself
      view~selectedRow = .nil
      self~redraw
      self~tell("SELECT", n, "key")
      return .true
    end
    return .false
  end
  view~selectedRow = rows[i]
  self~redraw
  self~tell("ROW", n, rows[i]~name)
  return .true
::method step private unguarded       -- the nearest node in the arrow's way
  expose view
  use strict arg key
  n = view~selected
  nodes = self~graph~nodes
  if nodes~items == 0 then return
  if n == .nil then do
    n = nodes[1]
    do x over nodes
      if x~kind == "START" then do
        n = x
        leave
      end
    end
  end
  else do
    select
      when key == 37 then parse value "-1 0" with dx dy
      when key == 38 then parse value "0 -1" with dx dy
      when key == 39 then parse value "1 0" with dx dy
      otherwise parse value "0 1" with dx dy
    end
    best = .nil
    bestScore = 1e9
    do x over nodes
      if x == n then iterate
      along = (x~x - n~x) * dx + (x~y - n~y) * dy
      if along <= 0 then iterate
      across = abs((x~x - n~x) * dy) + abs((x~y - n~y) * dx)
      score = along + 2 * across
      if score < bestScore then do
        bestScore = score
        best = x
      end
    end
    if best == .nil then return
    n = best
  end
  self~select(n)
  view~selectedRow = .nil
  parse value self~size with w h .     -- brought into sight if it is out of it
  px = n~x * view~scale + view~ox
  py = n~y * view~scale + view~oy
  if px < 0 | px > w | py < 0 | py > h then view~pan(w / 2 - px, h / 2 - py)
  self~redraw
  self~tell("SELECT", n, "key")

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
  self~lightMap(node)
  if node~breakpoint | self~stepping then do       -- (v0.5) a breakpoint, or stepping: wait here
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
::method resume unguarded            -- a program waiting at a breakpoint goes on (and stepping stops)
  expose gate
  self~stepping = .false
  gate~open
::method stepOn unguarded            -- (v0.5) a program waiting goes on to the next node and waits there
  expose gate
  self~stepping = .true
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
  if \t~hasIndex("KEYS") then do       -- (v0.3) once for the dialog: the chart with the focus takes them
    self~connectKeyPress("oodfc_key", "37, 38, 39, 40, 36, 93, 107, 109, 116, 117, 121, 187, 189, 90, 8, 13")
    t["KEYS"] = .true
  end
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
::method oodfc_key unguarded
  use arg key, shift, ctrl, alt, info
  focus = self~getFocus
  t = self~oodfcTable
  do i over t~allIndexes
    if i~left(1) \== "V" then iterate
    if t[i]~surface~hwnd == focus then do
      t[i]~key(key, shift, ctrl)
      leave
    end
  end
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
::requires "OodFlowDiagrams.cls"
::requires "OodFlowSql.cls"
::requires "OodFlowRexx.cls"
