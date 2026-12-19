/* rexxwatch.rex -- the flow chart control, v0.5: a running ooRexx method
   watched in its flow chart.

   The chart starts with a class diagram of two small classes, read live
   from ooRexx.  Watch opens Basket~total as a flow chart and puts a traced
   copy of it in the class (OodFlowTracer), with a breakpoint on the "big
   line?" decision.  Run makes a basket on a thread of its own and totals
   it: each clause lights its node, and the method waits at the breakpoint.
   Step (F6) goes to the next node and waits there; Continue (F5) runs on.
   Stop watching puts the method back as it was.

   Right-click a method row in the class diagram to watch any method;
   right-click a node to set or clear a breakpoint.

   Only objects made after Watch run the traced copy: that is ooRexx's
   define (see OodFlowTracer).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html */
d = .RexxWatch~new
d~execute("SHOWTOP")
::requires "OodFlowChart.cls"

::class RexxWatch subclass UserDialog inherit OodFlowChartHost
::attribute chart
::attribute classes
::attribute running
::method init
  forward class (super) continue
  self~running = .false
  self~create(10, 10, 440, 280, "Flow chart: a running method, watched")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 432, 226)
  self~createStaticText(103, 4, 234, 432, 10, "", "")
  self~createPushButton(110, 4, 250, 56, 14, , "Watch total", "onWatch")
  self~createPushButton(111, 64, 250, 40, 14, , "Run", "onRun")
  self~createPushButton(112, 108, 250, 40, 14, , "Step", "onStep")
  self~createPushButton(113, 152, 250, 44, 14, , "Continue", "onContinue")
  self~createPushButton(114, 200, 250, 64, 14, , "Stop watching", "onUnwatch")
  self~createPushButton(115, 268, 250, 44, 14, , "Classes", "onClasses")
  self~createPushButton(1, 396, 250, 40, 14, "DEFAULT", "Close")
::method initDialog
  self~classes = .OodFlowRexx~classes(.array~of(.Basket, .Item))
  self~chart = self~flowChart(100, self~classes)
  self~chart~listener = self
  self~status("Two classes, read live. Watch total, then Run.")
::method onClasses unguarded
  self~chart~setGraph(self~classes)
  self~status("Two classes. Right-click a method to watch it.")
::method onWatch unguarded
  row = self~classes~node("Basket")~row("total")
  g = self~chart~watch(row)~graph
  do n over g~nodes                    -- the breakpoint: the "big line?" decision
    if n~text~pos("line > 100") > 0 then n~breakpoint = .true
  end
  self~chart~redraw
::method onRun unguarded
  if self~running then return
  self~running = .true
  self~start("runBasket")
::method runBasket unguarded         -- on a thread of its own: a method waiting at a breakpoint holds its thread
  b = .Basket~new                    -- (made after Watch: it runs the traced copy)
  b~add(.Item~new(30, 5))
  b~add(.Item~new(10, 2))
  t = b~total
  self~running = .false
  say "run total" t
  self~status("total" t)
::method onStep unguarded
  if self~chart~pausedAt \== .nil then self~chart~stepOn
::method onContinue unguarded
  self~chart~resume
::method onUnwatch unguarded
  self~chart~unwatch
::method flowEvent unguarded
  use arg chart, event, node, detail
  select
    when event == "WATCHING" then do
      say "event WATCHING" detail
      self~status("Watching" detail". Run makes a basket and totals it.")
    end
    when event == "UNWATCHED" then do
      say "event UNWATCHED" detail
      self~status("Stopped watching" detail".")
    end
    when event == "PAUSED" then do
      t = node~text~changeStr("0a"x, " ")
      say "event PAUSED" t
      self~status("Paused at" t". Step (F6) or Continue (F5).")
    end
    when event == "TRACE" & detail~word(1) \== "left" then self~newStatic(103)~setText("Result:" detail)
    otherwise nop
  end
::method status unguarded
  use strict arg text
  self~newStatic(103)~setText(text)

/* The classes watched. */
::class Basket
::method init
  expose items
  items = .array~new
::method add
  expose items
  use strict arg item
  items~append(item)
::method total
  expose items
  use arg vatRate = 20
  sum = 0
  do item over items
    if item~qty <= 0 then iterate
    line = item~price * item~qty
    if line > 100 then line = line * 0.9      -- ten off a big line
    sum = sum + line
  end
  select
    when sum = 0 then return 0
    when sum > 500 then sum = sum - 25
    otherwise nop
  end
  return format(sum * (1 + vatRate / 100), , 2)

::class Item
::attribute price
::attribute qty
::method init
  expose price qty
  use strict arg price, qty
