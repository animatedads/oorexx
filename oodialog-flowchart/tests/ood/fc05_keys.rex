/* fc05: the flow chart control, v0.3: a Mermaid subgraph drawn as a box,
   the keyboard (a click gives the chart the focus; Down selects the next
   node below), and undo (a node dragged away goes back with Ctrl+Z).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .FlowKeys~new
d~execute("SHOWTOP")
say "fc05 ended"
::requires "OodFlowChart.cls"
::class FlowKeys subclass UserDialog inherit OodFlowChartHost
::attribute fc
::method init
  forward class (super) continue
  self~create(10, 10, 320, 236, "Flow chart: groups, keys, undo")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 312, 184)
  self~createStaticText(101, 4, 192, 312, 10, "", "")
  self~createStaticText(102, 4, 206, 230, 10, "", "ready")
  self~createPushButton(1, 280, 202, 36, 14, "DEFAULT", "Close")
::method initDialog
  text = .array~of("flowchart TD", ,
    "  S([Start]) --> R[/Read order/]", ,
    "  subgraph chk [Checks]", ,
    "    R --> V{Valid?}", ,
    "    V -->|yes| P[Price it]", ,
    "  end", ,
    "  V -->|no| F[Reject]", ,
    "  P --> E([End]); F --> E")
  self~fc = self~flowChart(100, .OodFlowMermaid~read(text))
  self~fc~listener = self
  self~start("probe")
::method probe unguarded
  do 100 while self~fc~view~needsLayout
    call SysSleep 0.1
  end
  call SysSleep 0.2
  v = self~fc~view
  s = v~scale
  out = "probes:"
  do n over self~fc~graph~nodes
    out = out n~id (n~x * s + v~ox)~format(, 0) (n~y * s + v~oy)~format(, 0) ((n~y - n~h / 2) * s + v~oy + 5)~format(, 0)";"
  end
  g = self~fc~graph~group("chk")       -- a point in the box's title band, right of the title
  out = out "g" ((g~x2 - 6) * s + v~ox)~format(, 0) ((g~y1 + 6) * s + v~oy)~format(, 0) ((g~y1 + 6) * s + v~oy)~format(, 0)";"
  self~newStatic(101)~setText(out)
::method flowEvent unguarded
  use arg chart, event, node, detail
  id = ""
  if node~isA(.OodFlowNode) then id = node~id
  if event == "CLICK" | event == "MOVED" then detail = ""
  if event == "UNDONE" then detail = "pinned" node~pinned
  say "event" event id detail
  self~newStatic(102)~setText(event id detail)
