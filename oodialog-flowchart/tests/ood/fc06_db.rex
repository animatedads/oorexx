/* fc06: the flow chart control, v0.4: a database read from SQL beside a
   flow chart whose steps light the columns they touch; a row clicked; a
   trigger's body opened and closed; a class diagram of live classes, a
   method's flow opened with Enter.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .FlowDb~new
d~execute("SHOWTOP")
say "fc06 ended"
::requires "OodFlowChart.cls"

::class Animal
::attribute name
::method speak
  return "..."
::class Duck subclass Animal
::method quack
  use arg times = 1
  do times
    say "quack"
  end
  if times > 3 then return "loud"
  return "ok"

::class FlowDb subclass UserDialog inherit OodFlowChartHost
::attribute flow
::attribute db
::method init
  forward class (super) continue
  self~create(10, 10, 440, 250, "Flow chart: database and process")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 120, 196)
  self~defineFlowChart(101, 128, 4, 308, 196)
  self~createStaticText(102, 4, 204, 432, 10, "", "")
  self~createStaticText(103, 4, 218, 360, 10, "", "ready")
  self~createPushButton(104, 4, 232, 50, 14, , "Classes", "onClasses")
  self~createPushButton(1, 396, 232, 40, 14, "DEFAULT", "Close")
::method initDialog
  sql = .array~of("CREATE TABLE customer (id INTEGER PRIMARY KEY, name TEXT NOT NULL);", ,
    "CREATE TABLE orders (id INTEGER PRIMARY KEY, customer_id INTEGER REFERENCES customer(id), status TEXT);", ,
    "CREATE TABLE line (order_id INTEGER REFERENCES orders, qty INTEGER);", ,
    "CREATE TRIGGER line_added AFTER INSERT ON line BEGIN UPDATE orders SET status = 'open' WHERE id = NEW.order_id; END;")
  flow = .array~of("flowchart TD", "  C[Find customer] --> O[Open order] --> L[Add line]", ,
    "%% ood: reads C customer.id customer.name", "%% ood: writes O orders.customer_id orders.status", "%% ood: writes L line.order_id line.qty")
  self~flow = self~flowChart(100, .OodFlowMermaid~read(flow))
  self~db = self~flowChart(101, .OodFlowSql~read(sql))
  self~flow~map = .OodFlowMap~new(self~flow~graph, self~db~graph)
  self~flow~mapView = self~db
  self~flow~listener = self
  self~db~listener = self
  self~start("probe")
::method onClasses unguarded
  self~db~setGraph(.OodFlowRexx~classes(.array~of(.Animal, .Duck)))
  self~start("probe")
::method probe unguarded             -- "probes: id x y fy;" for nodes of both charts and the rows of the right one (x 4 in from its left edge)
  do 100 while self~flow~view~needsLayout | self~db~view~needsLayout
    call SysSleep 0.1
  end
  call SysSleep 0.3
  out = "probes:"
  do chart over .array~of(self~flow, self~db)
    v = chart~view
    s = v~scale
    do n over chart~graph~nodes
      out = out n~id (n~x * s + v~ox)~format(, 0) (n~y * s + v~oy)~format(, 0) ((n~y - n~h / 2) * s + v~oy + 5)~format(, 0)";"
      do r over n~rows
        ry = ((n~y - n~h / 2 + r~offset) * s + v~oy)~format(, 0)
        out = out r~ref ((n~x - n~w / 2 + 4) * s + v~ox)~format(, 0) ry ry";"
      end
    end
  end
  self~newStatic(102)~setText(out)
::method flowEvent unguarded
  use arg chart, event, node, detail
  id = ""
  if node~isA(.OodFlowNode) then id = node~id
  if event == "CLICK" then detail = ""
  if event == "ROW" & chart == self~db then do
    steps = ""
    do s over self~flow~map~stepsFor(id"."detail)
      steps = steps s~id
    end
    detail = detail "by" steps~strip
  end
  say "event" event id detail
  self~newStatic(103)~setText(event id detail)
