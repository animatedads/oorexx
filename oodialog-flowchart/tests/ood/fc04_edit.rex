/* fc04: the flow chart control, v0.2: a node dragged to a new place stays
   there (MOVED), an edge is clicked (EDGE) and marked from its menu, and the
   chart is saved as JSON with the place set by hand and read back.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .FlowEdit~new
d~execute("SHOWTOP")
say "fc04 ended"
::requires "OodFlowChart.cls"
::class FlowEdit subclass UserDialog inherit OodFlowChartHost
::attribute fc
::method init
  forward class (super) continue
  self~create(10, 10, 320, 236, "Flow chart: places and edges")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 312, 184)
  self~createStaticText(101, 4, 192, 312, 10, "", "")
  self~createStaticText(102, 4, 206, 230, 10, "", "ready")
  self~createPushButton(103, 240, 202, 36, 14, , "Save", "onSave")
  self~createPushButton(1, 280, 202, 36, 14, "DEFAULT", "Close")
::method initDialog
  text = .array~of("flowchart TD", ,
    "  S([Start]) --> R[/Read order/]", ,
    "  R --> V{Valid?}", ,
    "  V -->|yes| P[Price it]", ,
    "  V -- no --> F[Reject]; F --> E([End])", ,
    "  P --> E")
  self~fc = self~flowChart(100, .OodFlowMermaid~read(text))
  self~fc~listener = self
  self~start("probe")
::method probe unguarded            -- where nodes and the first edge's middle are, in the control's pixels
  do 100 while self~fc~view~needsLayout
    call SysSleep 0.1
  end
  call SysSleep 0.2
  v = self~fc~view
  s = v~scale
  out = "probes:"
  do n over self~fc~graph~nodes
    cx = (n~x * s + v~ox)~format(, 0)
    cy = (n~y * s + v~oy)~format(, 0)
    fy = ((n~y - n~h / 2) * s + v~oy + 5)~format(, 0)
    out = out n~id cx cy fy";"
  end
  e = self~fc~graph~edges[1]
  p = e~points
  out = out "e" (((p[1] + p[3]) / 2) * s + v~ox)~format(, 0) (((p[2] + p[4]) / 2) * s + v~oy)~format(, 0) "0;"
  self~newStatic(101)~setText(out)
::method onSave unguarded
  self~fc~saveFile("chart.json")
  g = .OodFlowJson~readFile("chart.json")
  p = g~node("P")
  q = self~fc~graph~node("P")
  same = abs(p~pinX - q~pinX) < 0.1 & abs(p~pinY - q~pinY) < 0.1     -- (places are written to one decimal)
  say "saved and read: P pinned" p~pinned "at the same place" same "taken" g~edges[1]~state
  self~newStatic(102)~setText("saved")
::method flowEvent unguarded
  use arg chart, event, node, detail
  id = ""
  if node~isA(.OodFlowNode) then id = node~id
  if event == "CLICK" then detail = ""
  if event == "MOVED" then do
    detail = ""
    self~probe
  end
  say "event" event id detail
  self~newStatic(102)~setText(event id detail)
