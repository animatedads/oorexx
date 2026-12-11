/* fc01: the flow chart control in a dialog.  A chart read from Mermaid text
   is drawn with its colours by kind; a program run on its own thread walks
   it with reached(), stops at the breakpoint set in the text, and goes on
   when Continue is chosen from the pop-up menu; a breakpoint set from the
   menu is drawn; a click selects a node and is told to the listener.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .FlowTest~new
d~execute("SHOWTOP")
say "fc01 ended"
::requires "OodFlowChart.cls"
::class FlowTest subclass UserDialog inherit OodFlowChartHost
::attribute fc
::method init
  forward class (super) continue
  self~create(10, 10, 320, 236, "Flow chart")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 312, 184)
  self~createStaticText(101, 4, 192, 312, 10, "", "")
  self~createStaticText(102, 4, 206, 230, 10, "", "ready")
  self~createPushButton(103, 240, 202, 36, 14, , "Run", "onRun")
  self~createPushButton(1, 280, 202, 36, 14, "DEFAULT", "Close")
::method initDialog
  text = .array~of("flowchart TD", ,
    "  S([Start]) --> R[/Read order/]", ,
    "  R --> V{Valid?}", ,
    "  V -->|yes| P[Price it]", ,
    "  V -- no --> F[Reject]; F --> E([End])", ,
    "  P --> C{More lines?}", ,
    "  C -->|yes| R", ,
    "  C -->|no| E", ,
    "  style F fill:#f66", ,
    "%% ood: breakpoint P")
  self~fc = self~flowChart(100, .OodFlowMermaid~read(text))
  self~fc~listener = self
  self~start("probe")
::method probe unguarded            -- once laid out: where each node is, in the control's pixels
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
    bx = ((n~x - n~w / 2) * s + v~ox)~format(, 0)
    by = ((n~y - n~h / 2) * s + v~oy)~format(, 0)
    out = out n~id cx cy fy bx by";"
  end
  self~newStatic(101)~setText(out)
::method onRun unguarded
  self~start("run")
::method run unguarded               -- the program being watched: S R V P C E
  do id over .array~of("S", "R", "V", "P", "C", "E")
    self~fc~reached(id)
    call SysSleep 0.05
  end
  self~newStatic(102)~setText("DONE")
  say "run done"
::method flowEvent unguarded
  use arg chart, event, node, detail
  id = ""
  if node \== .nil then id = node~id
  if event == "CLICK" then detail = ""        -- (the point depends on the fonts)
  say "event" event id detail
  self~newStatic(102)~setText(event id detail)
