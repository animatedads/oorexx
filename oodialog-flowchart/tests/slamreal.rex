/* slamreal.rex -- OodFlowSlamSource and OodFlowSlamInspector against a real
   ooRexx_slam SlamStore (v0.6), no dialog.  Native ooRexx only: SlamStore
   needs Rexx/SQL and SQLite.  Run by slamreal.sh, which makes the database
   with SLAM's own ingest; usage: rexx slamreal.rex DB
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
parse arg db .
if db == "" then do
  say "usage: rexx slamreal.rex DB"
  exit 2
end
.context~package~loadPackage("SlamStore.cls")
store = .context~package~findClass("SlamStore")~new(db)
checks = 0; fails = 0
-- the busiest node: the most ways out
best = 0; centre = 0
do id = 1 to 400
  n = store~successors(id, 50)~items
  if n > best then do
    best = n; centre = id
  end
end
src = .OodFlowSlamSource~new(store, 2, 4)
g = src~build(centre)
cid = .OodFlowSlamSource~idOf(centre)
c = g~node(cid)
call check "the centre is the node asked for, with its text from the store", c \== .nil & c~kind == "START" & c~text~pos(store~canonOf(centre)) > 0
outs = g~outOf(c)
want = ""
do d over store~successors(centre, 4)
  want = want .OodFlowSlamSource~idOf(d["NODE"])
end
have = ""
do e over outs
  have = have e~to~id
end
call check "its ways out are the store's best four, in its order", have~strip == want~strip & outs~items > 0
e1 = outs[1]
call check "an untested way out is PRIOR, its label its score", e1~tier == "PRIOR" & e1~label == (store~successors(centre, 4)[1]["SCORE"] + 0)~format(, 2)
e1~from~breakpoint = .true
chart = .StubChart~new(g)
insp = .OodFlowSlamInspector~new(src)
items = insp~edgeMenuItems(chart, e1)~makeString("L", "|")
call check "the edge menu offers recording, as the store keeps results", items~pos("slam.pass") > 0 & items~pos("slam.fail") > 0
insp~performOnEdge(chart, e1, "slam.pass")
d = store~successors(centre, 50)
row = .nil
do x over d
  if .OodFlowSlamSource~idOf(x["NODE"]) == e1~to~id then row = x
end
call check "a passed test is in the store: TESTED, 1 of 1", row~isA(.Directory) & row["TIER"] == "TESTED" & row["TRIALS"] = 1 & row["PASSES"] = 1
e2 = src~edgeIn(g, cid, e1~to~id)
call check "the chart read the store again: the edge is TESTED, label its new score", e2~tier == "TESTED" & e2~label == (row["SCORE"] + 0)~format(, 2)
call check "the listener was told the new scores", chart~told~pos("TESTED tests 1/1") > 0
insp~performOnEdge(chart, e2, "slam.fail")
row = .nil
do x over store~successors(centre, 50)
  if .OodFlowSlamSource~idOf(x["NODE"]) == e1~to~id then row = x
end
call check "a failed test: 1 of 2", row["TRIALS"] = 2 & row["PASSES"] = 1
call check "breakpoints stay through a refresh", g~node(cid)~breakpoint
store~close
say checks - fails "of" checks "checks pass"
exit (fails > 0)

check:
  use arg what, ok
  checks = checks + 1
  if ok == 1 then say "PASS" what
  else do
    fails = fails + 1
    say "FAIL" what
  end
  return

::requires "../OodFlowSources.cls"
::class StubChart
::attribute graph
::attribute told
::method init
  expose graph told
  use arg graph
  told = ""
::method redraw
::method rebind
::method fit
::method select
::method tell
  expose told
  use arg event, node, detail
  told = told event detail";"
