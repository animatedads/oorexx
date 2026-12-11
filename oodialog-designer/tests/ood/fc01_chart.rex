/* fc01_chart.rex -- OodFlowChart in a dialog, with one set of steps for
   ooDialog/WASM and the Linux Qt6 renderer.  A chart read from Mermaid text;
   a click on a node is told to the listener; a program on its own thread
   walks the chart with reached(), waits at the breakpoint set in the text,
   and goes on when Continue is chosen from the node's menu; a breakpoint is
   set from the menu.  The program prints the nodes' states at the end.

   The menu is opened by a button that calls the chart's own contextMenu at
   the node (the steps runners have no right button yet: REQ to the Qt lane);
   everything after that is the chart's real menu.

   Based on the ooDialog/WASM chat's page test of the same name.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                      */
d = .FlowCommon~new
d~execute("SHOWTOP")
say "fc01 ended"
::requires "OodFlowChart.cls"
::class FlowCommon subclass UserDialog inherit OodFlowChartHost
::attribute fc
::method init
  forward class (super) continue
  self~create(10, 10, 320, 236, "Flow chart")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 312, 184)
  self~createStaticText(101, 4, 192, 312, 10, "", "")
  self~createStaticText(102, 4, 206, 120, 10, "", "ready")
  self~createPushButton(104, 126, 202, 46, 14, , "Menu on P", "menuP")
  self~createPushButton(105, 174, 202, 46, 14, , "Menu on F", "menuF")
  self~createPushButton(103, 222, 202, 36, 14, , "Run", "onRun")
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
::method at                              -- a node's centre, in the control's pixels
  use arg id
  v = self~fc~view
  n = self~fc~graph~node(id)
  return .array~of((n~x * v~scale + v~ox)~format(, 0), (n~y * v~scale + v~oy)~format(, 0))
::method probe unguarded                 -- once laid out: where each node is (for the steps)
  do 100 while self~fc~view~needsLayout
    call SysSleep 0.1
  end
  call SysSleep 0.2
  out = "probes:"
  do n over self~fc~graph~nodes
    p = self~at(n~id)
    out = out n~id p[1] p[2]";"
  end
  self~newStatic(101)~setText(out)
::method menuP unguarded
  p = self~at("P"); self~fc~contextMenu(p[1], p[2])
::method menuF unguarded
  p = self~at("F"); self~fc~contextMenu(p[1], p[2])
::method onRun unguarded
  self~start("run")
::method run unguarded                   -- the program being watched: S R V P C E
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
  if event == "CLICK" then detail = ""     -- (the point depends on the fonts)
  say "event" event id detail
  self~newStatic(102)~setText(event id detail)
::method ok
  out = "states:"
  do n over self~fc~graph~nodes
    b = ""; if n~breakpoint then b = "*"
    out = out n~id || b"="n~state
  end
  say out
  return self~ok:super
