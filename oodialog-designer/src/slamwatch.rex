/* slamwatch.rex -- the flow chart control watching a SLAM graph: the
   neighbourhood of one SLAM node (its ways in, and its ways out to a depth
   of two), each edge as thick as its score and dark when tested, grey when
   only a prior.

   With Live on, the store is read again every second and the chart follows
   it in place: its breakpoints and marks stay.  Run task walks the best way
   out of each node, as a SLAM task's turns do, and stops at breakpoints.
   The right button on a node also gives: Centre on this node, and Show its
   ways out (scores, tiers, tests, counts).

   With no arguments the store is a simulation (SimSlamStore, below) that
   answers the messages ooRexx_slam's SlamStore answers: successors,
   entriesInto, canonOf, record.  Its tests go on while you watch, so
   scores change.

   v0.6: given a SLAM database, it watches the real one (SlamStore needs
   Rexx/SQL and SQLite, so native ooRexx and Qt6, not the browser):
     rexx slamwatch.rex slam.db [#00E6]
   with REXX_PATH and LD_LIBRARY_PATH as ooRexx_slam's integration.json
   gives them.  Make the database with SLAM's own ingest:
     rexx bin/slam.rex ingest slam.db SOURCE-FOLDER
   Right-click an edge: Record a passed (or failed) test on this edge
   writes a lesson to the store, with its reason; the edge turns TESTED and
   its score changes.  Pass best way does that on the centre's best way out.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html */
if arg() > 1 then use arg db, first           -- (called: two arguments)
else parse arg db first .                    -- (from the command line: one string)
if db == "" then d = .SlamWatch~new(.SimSlamStore~new, 1)
else do
  .context~package~loadPackage("SlamStore.cls")     -- (only when asked: the browser has no SlamStore)
  if first == "" then first = 1
  d = .SlamWatch~new(.context~package~findClass("SlamStore")~new(db), first)
end
d~execute("SHOWTOP")
d~live = .false
if d~store~hasMethod("CLOSE") then d~store~close
::requires "OodFlowChart.cls"

::class SlamWatch subclass UserDialog inherit OodFlowChartHost
::attribute fc
::attribute store
::attribute source
::attribute first
::attribute live
::attribute running
::method init
  forward class (super) arguments (.array~new) continue
  use arg store, first
  self~store = store
  self~first = first
  self~live = .false
  self~running = .false
  self~create(10, 10, 420, 262, "SLAM graph: a live neighbourhood")
::method defineDialog
  self~defineFlowChart(100, 4, 4, 412, 214)
  self~createPushButton(111, 4, 222, 50, 14, , "Live: off", "onLive")
  self~createPushButton(112, 58, 222, 50, 14, , "Run task", "onRun")
  self~createPushButton(113, 112, 222, 50, 14, , "Back to start", "onHome")
  self~createPushButton(114, 166, 222, 56, 14, , "Pass best way", "onPassBest")
  self~createStaticText(103, 4, 242, 360, 10, "", "Right button on a node: centre on it, its scores, breakpoints.")
  self~createPushButton(1, 376, 244, 40, 14, "DEFAULT", "Close")
::method initDialog
  self~source = .OodFlowSlamSource~new(self~store, 2, 4)
  self~fc = self~flowChart(100, self~source~build(self~first))
  self~fc~inspectors~insert(.OodFlowSlamInspector~new(self~source), .nil)   -- (first: asked before the breakpoints)
  self~fc~listener = self
::method onLive unguarded
  self~live = \self~live
  if self~live then do
    self~newPushButton(111)~setText("Live: on")
    self~start("follow")
  end
  else self~newPushButton(111)~setText("Live: off")
::method follow unguarded            -- the store is read again every second while Live is on
  do while self~live
    call SysSleep 1
    if \self~live then leave
    if self~store~hasMethod("TICK") then self~store~tick     -- (the simulation's tests go on; a real store is written by SLAM)
    self~source~refresh(self~fc~graph)
    self~fc~redraw
  end
::method onPassBest unguarded        -- (v0.6) a passed test on the centre's best way out, written to the store
  g = self~fc~graph
  c = g~node(.OodFlowSlamSource~idOf(self~source~centre))
  if c == .nil then return
  outs = g~outOf(c)
  if outs~items == 0 then do
    self~status("The centre has no way out.")
    return
  end
  insp = .nil
  do i over self~fc~inspectors
    if i~isA(.OodFlowSlamInspector) then insp = i
  end
  text = insp~recordOn(self~fc, outs[1], .true, "passed by hand: Pass best way in slamwatch")
  self~status(text)
::method onHome unguarded
  self~source~build(self~first, self~fc~graph)
  self~fc~rebind
  self~fc~fit
  self~fc~redraw
::method onRun unguarded
  if self~running then return
  self~running = .true
  self~start("task")
::method task unguarded              -- the best way out of each node, as a task's turns go
  fc = self~fc
  fc~restart
  node = self~source~centre
  seen = .set~new
  do 12 while node \== .nil
    if \fc~reached(.OodFlowSlamSource~idOf(node)) then do   -- out of sight: the chart moves to it
      self~source~build(node, fc~graph)
      fc~rebind
      fc~fit
      fc~reached(.OodFlowSlamSource~idOf(node))
    end
    seen~put(node)
    best = .nil
    do d over self~store~successors(node, 4)
      if seen~hasIndex(d["NODE"]) then iterate
      best = d["NODE"]
      leave
    end
    node = best
    call SysSleep 0.6
  end
  self~running = .false
  self~status("Task ended.")
::method flowEvent unguarded
  use arg chart, event, node, detail
  select
    when event == "PAUSED" then self~status("Paused at" node~id". Right button: Continue.")
    when event == "RESUMED" then self~status("Running.")
    when event == "INFO" then self~status(detail)
    when event == "CLICK" & node \== .nil then self~status(node~text~changeStr("0a"x, ": "))
    otherwise nop
  end
::method status unguarded
  use strict arg text
  self~newStatic(103)~setText(text)

/* A small SLAM store in memory: nodes 1 to 14, edges with counts (priors)
   and tests that go on with each tick. */
::class SimSlamStore
::method init
  expose edges canon
  canon = .array~of("parse arg a, b", "if a = '' then", "return 0", "do i = 1 to n", "x = x + i", "end", ,
    "say x", "call check x", "select", "when x > 9 then", "otherwise nop", "s = s || c", "leave", "exit 0")
  edges = .array~new                  -- (from to freq trials passes)
  links = "1 2 9; 1 4 3; 2 3 4; 2 4 6; 4 5 8; 5 6 8; 6 7 5; 6 4 3; 7 8 4; 8 9 2; 8 13 1; 9 10 3; 9 11 2;" ,
          "10 12 2; 11 14 1; 12 6 1; 3 14 3; 13 14 1; 5 12 2"
  do link over links~makeArray(";")
    parse var link a b f .
    edges~append(.array~of(a, b, f, 0, 0))
  end
::method record                       -- (v0.6) a test result on an edge, as SlamStore's record
  expose edges
  use arg from, to, passed
  do e over edges
    if e[1] = from & e[2] = to then do
      e[4] = e[4] + 1
      if passed then e[5] = e[5] + 1
    end
  end
::method tick                         -- a few more test results
  expose edges
  do 3
    e = edges[random(1, edges~items)]
    e[4] = e[4] + 1
    if random(1, 100) <= 30 + (e[3] * 7) then e[5] = e[5] + 1
  end
::method canonOf
  expose canon
  use arg id
  if id >= 1 & id <= canon~items then return canon[id]
  return ""
::method successors
  use arg node, k = 10
  return self~ranked(self~edgesBy(node, 1), k)
::method entriesInto
  use arg node, k = 10
  return self~ranked(self~edgesBy(node, 2), k)
::method edgesBy private
  expose edges
  use arg node, side
  out = .array~new
  do e over edges
    if e[side] \= node then iterate
    other = e[3 - side]
    total = 0
    do x over edges
      if x[1] = e[1] then total = total + x[3]
    end
    d = .directory~new
    d["NODE"] = other + 0; d["FREQ"] = e[3]; d["TRIALS"] = e[4]; d["PASSES"] = e[5]
    if e[4] > 0 then do
      d["TIER"] = "TESTED"
      d["SCORE"] = self~wilson(e[5] + e[3] / total, e[4] + 1)
    end
    else do
      d["TIER"] = "PRIOR"
      d["SCORE"] = self~wilson(e[3], total)
    end
    out~append(d)
  end
  return out
::method ranked private
  use arg list, k
  list~sortWith(.ByScore~new)
  if list~items > k then list = list~section(1, k)
  return list
::method wilson private                -- the lower bound of the Wilson interval, as SlamStore scores
  use arg k, n
  if n <= 0 then return 0
  z = 1.96
  p = k / n
  centre = p + z * z / (2 * n)
  margin = z * .OodFlowMaths~sqrt(p * (1 - p) / n + z * z / (4 * n * n))
  return max(0, (centre - margin) / (1 + z * z / n))~format(, 3)

::class ByScore
::method compare
  use arg a, b
  if a["TIER"] \== b["TIER"] then do
    if a["TIER"] == "TESTED" then return -1
    return 1
  end
  if a["SCORE"] > b["SCORE"] then return -1
  if a["SCORE"] < b["SCORE"] then return 1
  return 0
