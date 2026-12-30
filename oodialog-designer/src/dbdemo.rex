/* dbdemo.rex -- the flow chart control, v0.4: a database design and a
   flow chart side by side.

   On the left, SQL (CREATE TABLE and CREATE TRIGGER), or Mermaid's
   erDiagram or classDiagram, or our JSON: Draw puts it in the right-hand
   chart.  In the middle, an order process as a flow chart; each step says
   which columns it reads and writes (%% ood: reads / writes lines).  Click
   a step, or Run the process, and those columns light up on the right:
   blue read, red written.

   Double-click a trigger (the hexagon) to open its body as a flow chart;
   click the band at the top, or press Backspace, to go back.  Classes
   shows the flow chart's own model classes, read live from ooRexx; double
   click a method to see its flow.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html */
d = .DbDemo~new
d~execute("SHOWTOP")
::requires "OodFlowChart.cls"

::class DbDemo subclass UserDialog inherit OodFlowChartHost
::attribute flow
::attribute db
::attribute running
::attribute stopping
::method sql class
  return .array~of( ,
    "-- an order book", ,
    "CREATE TABLE customer (", ,
    "  id INTEGER PRIMARY KEY,", ,
    "  name VARCHAR(80) NOT NULL,", ,
    "  email TEXT UNIQUE);", ,
    "CREATE TABLE orders (", ,
    "  id INTEGER PRIMARY KEY,", ,
    "  customer_id INTEGER NOT NULL", ,
    "    REFERENCES customer(id),", ,
    "  status TEXT DEFAULT 'new',", ,
    "  total DECIMAL(10,2) DEFAULT 0);", ,
    "CREATE TABLE item (", ,
    "  id INTEGER PRIMARY KEY,", ,
    "  price DECIMAL(8,2),", ,
    "  stock INTEGER);", ,
    "CREATE TABLE line (", ,
    "  order_id INTEGER REFERENCES orders,", ,
    "  item_id INTEGER REFERENCES item(id),", ,
    "  qty INTEGER CHECK (qty > 0),", ,
    "  PRIMARY KEY (order_id, item_id));", ,
    "CREATE TRIGGER line_added", ,
    "AFTER INSERT ON line", ,
    "WHEN NEW.qty > 0 BEGIN", ,
    "  UPDATE item SET stock = stock - NEW.qty", ,
    "    WHERE id = NEW.item_id;", ,
    "  UPDATE orders SET total = total +", ,
    "    NEW.qty * (SELECT price FROM item", ,
    "    WHERE id = NEW.item_id)", ,
    "    WHERE id = NEW.order_id;", ,
    "END;")
::method process class
  return .array~of("flowchart TD", ,
    "  S([New order]) --> C[/Find the customer/]", ,
    "  C --> O[Open the order]", ,
    "  O --> L[Add a line]", ,
    "  L --> M{More lines?}", ,
    "  M -->|yes| L", ,
    "  M -->|no| T[Close the order]", ,
    "  T --> E([Done])", ,
    "%% ood: reads C customer.id customer.name", ,
    "%% ood: writes O orders.customer_id orders.status", ,
    "%% ood: writes L line.order_id line.item_id line.qty", ,
    "%% ood: reads L item.price item.stock", ,
    "%% ood: reads T orders.total", ,
    "%% ood: writes T orders.status")
::method init
  forward class (super) continue
  self~running = .false
  self~stopping = .false
  self~create(10, 10, 600, 290, "Flow chart: a database and the process that uses it")
::method defineDialog
  self~createEdit(110, 4, 4, 150, 246, "MULTILINE VSCROLL HSCROLL WANTRETURN", "sqlText")
  self~defineFlowChart(100, 158, 4, 140, 246)
  self~defineFlowChart(101, 302, 4, 294, 246)
  self~createPushButton(111, 4, 254, 40, 14, , "Draw", "onDraw")
  self~createPushButton(112, 48, 254, 40, 14, , "Run", "onRun")
  self~createPushButton(113, 92, 254, 40, 14, , "Stop", "onStop")
  self~createPushButton(114, 136, 254, 44, 14, , "Classes", "onClasses")
  self~createPushButton(115, 184, 254, 44, 14, , "As JSON", "onJson")
  self~createStaticText(103, 4, 274, 540, 10, "", "")
  self~createPushButton(1, 556, 272, 40, 14, "DEFAULT", "Close")
::method initDialog
  self~sqlText = self~class~sql~makeString("L", "0d0a"x)    -- (the edit's data attribute: ooDialog puts it in the edit after initDialog)
  self~flow = self~flowChart(100, .OodFlowMermaid~read(self~class~process))
  self~db = self~flowChart(101, .OodFlowSql~read(self~class~sql))
  self~flow~listener = self
  self~db~listener = self
  self~link
  self~status(self~summary(self~db~graph) "Click a step in the middle.")
::method link unguarded              -- the process's steps light the database's rows
  self~flow~map = .OodFlowMap~new(self~flow~graph, self~db~graph)
  self~flow~mapView = self~db
::method summary unguarded
  use strict arg g
  tables = 0; triggers = 0; classes = 0; keys = 0
  do n over g~nodes
    if n~kind == "TABLE" then tables = tables + 1
    if n~kind == "TRIGGER" then triggers = triggers + 1
    if n~kind == "CLASS" then classes = classes + 1
  end
  do e over g~edges
    if e~relation == "FK" | e~relation == "ER" then keys = keys + 1
  end
  if classes > 0 then return classes "classes."
  return tables "tables," keys "keys," triggers "triggers."
::method onDraw unguarded
  text = self~newEdit(110)~getText~changeStr("0d"x, "")
  t = text~strip
  select
    when t~left(1) == "{" then g = .OodFlowJson~read(text)
    when wordPos(.OodFlowMermaid~kindOf(text~makeArray("0a"x)), "ER CLASS") > 0 then g = .OodFlowMermaid~read(text)
    otherwise g = .OodFlowSql~read(text)
  end
  self~db~setGraph(g)
  self~link
  self~status(self~summary(g))
::method onClasses unguarded         -- the flow chart's own model, read live
  g = .OodFlowRexx~classes(.OodFlowGraph~package)
  self~db~setGraph(g)
  self~link
  self~status(self~summary(g) "Double-click a method to see its flow.")
::method onJson unguarded
  self~newEdit(110)~setText(.OodFlowJson~write(self~db~graph))
  self~status("The right-hand chart as JSON (ood-flow/1). Draw reads it back.")
::method onRun unguarded
  if self~running then return
  self~running = .true
  self~stopping = .false
  self~start("walk")
::method onStop unguarded
  self~stopping = .true
  self~flow~resume
::method walk unguarded              -- the process, walked: two lines, then close
  fc = self~flow
  fc~restart
  g = fc~graph
  lines = 0
  n = g~node("S")
  steps = 0
  do while n \== .nil & \self~stopping & steps < 40
    steps = steps + 1
    fc~reached(n~id)
    call SysSleep 0.6
    outs = g~outOf(n)
    if outs~items == 0 then leave
    if n~kind == "DECISION" then do
      lines = lines + 1
      want = "no"
      if lines < 2 then want = "yes"
      next = outs[1]~to
      do e over outs
        if e~label == want then next = e~to
      end
      n = next
    end
    else n = outs[1]~to
  end
  self~running = .false
  self~status("Ran" steps "steps.")
::method flowEvent unguarded
  use arg chart, event, node, detail
  select
    when event == "CLICK" & node \== .nil & chart == self~flow then do
      t = node~text~changeStr("0a"x, " ")
      if node~touches~items > 0 then t = t":" node~touches~makeString("L", "; ")~lower
      self~status(t)
    end
    when event == "ROW" & chart == self~db then do
      ref = node~id"."detail
      steps = self~flow~map~stepsFor(ref)
      t = ref
      if steps~items > 0 then do
        t = t "is used by"
        do s over steps
          t = t s~text~changeStr("0a"x, " ")";"
        end
      end
      self~status(t)
    end
    when event == "OPENED" then self~status("Opened" detail". Click the band at the top, or Backspace, to go back.")
    when event == "CLOSED" then self~status("Back from" detail".")
    when event == "PAUSED" then self~status("Paused at" node~text~changeStr("0a"x, " ")".")
    otherwise nop
  end
::method status unguarded
  use strict arg text
  self~newStatic(103)~setText(text)
