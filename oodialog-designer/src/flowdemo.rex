/* flowdemo.rex -- the flow chart control: write a chart in Mermaid's
   flowchart form on the left, Draw it, set breakpoints with the right
   button, and Run: a program on its own thread walks the chart (at a
   decision it takes a way out at random), stopping at each breakpoint
   until Continue is chosen from the pop-up menu.

   Keys, once the chart has been clicked: arrows move the selection, Home
   fits, + and - zoom, F5 continues, Shift+F10 opens the menu, Ctrl+Z puts
   back the last node moved.

   The mouse: click a node or an edge to select it; right button for the
   menu; drag a node to place it by hand (it stays there); drag the
   background to move the chart; the wheel zooms; double-click the
   background to fit it again.  As JSON puts the chart, with places set by
   hand, into the edit as JSON; Draw reads Mermaid or JSON.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html */
d = .FlowDemo~new
d~execute("SHOWTOP")
::requires "OodFlowChart.cls"

::class FlowDemo subclass UserDialog inherit OodFlowChartHost
::attribute fc
::attribute running
::attribute stopping
::method init
  forward class (super) continue
  self~running = .false
  self~stopping = .false
  self~create(10, 10, 440, 262, "Flow chart: draw, set breakpoints, run")
::method defineDialog
  self~createEdit(110, 4, 4, 150, 214, "MULTILINE VSCROLL HSCROLL WANTRETURN", "mermaidText")
  self~defineFlowChart(100, 160, 4, 276, 214)
  self~createPushButton(111, 4, 222, 40, 14, , "Draw", "onDraw")
  self~createPushButton(112, 48, 222, 40, 14, , "Run", "onRun")
  self~createPushButton(113, 92, 222, 40, 14, , "Stop", "onStop")
  self~createPushButton(114, 136, 222, 40, 14, , "Reset", "onReset")
  self~createPushButton(115, 4, 244, 50, 14, , "As JSON", "onJson")
  self~createStaticText(102, 180, 225, 210, 10, "", "Right button on a node: breakpoints and marks.")
  self~createStaticText(103, 58, 246, 332, 10, "", "")
  self~createPushButton(1, 396, 244, 40, 14, "DEFAULT", "Close")
::method initDialog
  text = .array~of("flowchart TD", ,
    "  S([Start]) --> R[/Read an order/]", ,
    "  R --> V{Valid?}", ,
    "  V -->|no| F[Reject it]", ,
    "  subgraph pricing [Pricing and stock]", ,
    "    V -->|yes| P[Price each line]", ,
    "    P --> C{Stock for all?}", ,
    "    C -->|no| B[Back-order]", ,
    "  end", ,
    "  C -->|yes| D[[Despatch]]", ,
    "  B --> D", ,
    "  D --> M{More orders?}", ,
    "  F --> M", ,
    "  M -->|yes| R", ,
    "  M -->|no| E([End])", ,
    "%% ood: breakpoint C")
  self~mermaidText = text~makeString("L", "0d0a"x)   -- (the edit's data attribute: ooDialog puts it in the edit after initDialog)
  self~fc = self~flowChart(100, .OodFlowMermaid~read(text))
  self~fc~listener = self
::method onDraw unguarded
  if self~running then do
    self~status("Stop the run first.")
    return
  end
  text = self~newEdit(110)~getText~changeStr("0d"x, "")
  if text~strip~left(1) == "{" then g = .OodFlowJson~read(text)    -- JSON (ood-flow/1), as As JSON writes it
  else g = .OodFlowMermaid~read(text)
  self~fc~setGraph(g)
  self~status(g~items "nodes," g~edges~items "edges.")
::method onJson unguarded            -- the chart as JSON in the edit: places set by hand, breakpoints and marks with it
  self~newEdit(110)~setText(.OodFlowJson~write(self~fc~graph))
  self~status("The chart as JSON (ood-flow/1). Draw reads it back.")
::method onRun unguarded
  if self~running then return
  self~running = .true
  self~stopping = .false
  self~start("walk")
::method onStop unguarded
  self~stopping = .true
  self~fc~resume
::method onReset unguarded
  self~onStop
  do 50 while self~running
    call SysSleep 0.05
  end
  self~fc~restart
::method walk unguarded             -- the program being watched
  fc = self~fc
  fc~restart
  g = fc~graph
  n = .nil
  do x over g~nodes
    if x~kind == "START" then do
      n = x
      leave
    end
  end
  if n == .nil then if g~items > 0 then n = g~nodes[1]
  steps = 0
  do while n \== .nil & \self~stopping & steps < 80
    steps = steps + 1
    fc~reached(n~id)
    if self~stopping then leave
    outs = g~outOf(n)
    if outs~items == 0 then leave
    if n~kind == "DECISION" then n = outs[random(1, outs~items)]~to
    else n = outs[1]~to
    call SysSleep 0.5
  end
  self~running = .false
  if self~stopping then self~status("Stopped after" steps "steps.")
  else self~status("Ended after" steps "steps.")
::method flowEvent unguarded
  use arg chart, event, node, detail
  select
    when event == "PAUSED" then self~status("Paused at" node~text~changeStr("0a"x, " ")". Right button: Continue.")
    when event == "RESUMED" then self~status("Running.")
    when event == "CLICK" & node \== .nil then self~status(node~id":" node~kind node~text~changeStr("0a"x, " "))
    when event == "INFO" then self~status(detail)
    otherwise nop
  end
::method status unguarded
  use strict arg text
  self~newStatic(103)~setText(text)
