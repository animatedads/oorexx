/* model.rex -- the flow chart's model, Mermaid reader and writer, layout and
   sources, with no dialog.  Run from the directory above:  rexx tests/model.rex
   Says PASS or FAIL for each check and a count at the end; the return code
   is the number of failures.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
fails = 0; checks = 0
call check "kinds of every Mermaid shape", kinds(), "START IO DECISION STEP SUB NOTE IO END"
call check "labels: |yes|, -- no --, -. maybe .->, == loud ==>", labels(), "yes no maybe loud -"
call check "chains and &", chains(), "A>B B>C A>D B>D C>D"
call check "quotes, <br> and ;", quoted(), "Price; it|two%lines"
call check "style fill and %% ood comments", styled(), "6711039 1 CURRENT"
call check "LR direction read", .OodFlowMermaid~read("graph LR; A-->B")~direction, "LR"
call check "write and read again gives the same chart", roundTrip()
call check "layout: ranks follow the flow", ranks(), "0 1 2 3 3 5 4"
call check "layout: the loop's edge goes back, and only it", backs(), "C>R"
call check "layout: nodes of a rank do not overlap", noOverlap()
call check "layout: an edge over two ranks gets a waypoint between", waypoint(), 4
call check "layout: left to right turns the axes", leftRight()
call check "object source: objects and labelled edges", objects(), "3 2 go"
call check "SLAM source: neighbourhood, scores and tiers", slam(), "#0001 START|#0000>#0001|#0001>#0002 0.83 TESTED|#0001>#0003 0.20 PRIOR"
call check "SLAM source: refresh keeps breakpoints and marks", slamRefresh(), "1 VISITED 0.50"
call check "SLAM source: refresh changes the graph in place", slamInPlace(), "1 0 #0004"
call check "gate: a waiting thread goes on when opened", gate()
call check "graph: state changes do not ask for a new layout", structure()
call check "JSON: written and read again gives the same chart", jsonRoundTrip()
call check "JSON: data, a place set by hand, weight and tier kept", jsonKeeps(), "concept:order 1 120 40 0.83 TESTED 1"
call check "JSON: only id, from and to are needed", jsonMinimal(), "STEP A 1"
call check "Mermaid: a place set by hand is kept", mermaidAt(), "1 120 40"
call check "a moved node is pinned, its edges run straight, and a new layout keeps it", moved(), "1 4 1 1"
call check "unpinAll gives the node back to the layout", unpinned(), "0 1"
call check "an edge is found near its line, not away from it", edgeHit(), "S>R none"
call check "subgraphs: groups, nesting and members", groupsRead(), "B:chk C:chk D:deep chk:3 deep:1:chk"
call check "subgraphs: Mermaid written and read again is the same", groupsMermaid()
call check "subgraphs: JSON keeps groups and members", groupsJson(), "chk deep chk deep"
call check "layout: a group's nodes stay together in each rank", groupsTogether()
call check "layout: a group's box holds its nodes and no other", groupsBoxes()
say checks - fails "of" checks "checks pass"
return fails

check:                                -- check(what, got, want): want is 1 when got is a truth
  use arg what, got, want = 1
  checks = checks + 1
  if got == want then say "PASS" what
  else do
    say "FAIL" what": got ["got"], want ["want"]"
    fails = fails + 1
  end
  return

kinds:
  g = .OodFlowMermaid~read("flowchart TD; S([s]) --> A[/a/]; A --> B{b}; B --> C(c); C --> D[[d]]; D --> N>n]; N --> W[\w\]; W --> E((e))")
  out = ""
  do n over g~nodes; out = out n~kind; end
  return out~strip

labels:
  g = .OodFlowMermaid~read("graph TD; A -->|yes| B; A -- no --> C; A -. maybe .-> D; A == loud ==> E; A --> F")
  out = ""
  do e over g~edges
    if e~label == "" then out = out "-"; else out = out e~label
  end
  return out~strip

chains:
  g = .OodFlowMermaid~read("graph TD; A --> B --> C; A & B & C --> D")
  out = ""
  do e over g~edges; out = out e~from~id">"e~to~id; end
  return out~strip

quoted:
  g = .OodFlowMermaid~read('graph TD; P["Price; it"] --> Q[two<br>lines]')
  return g~node("P")~text"|"g~node("Q")~text~changeStr("0a"x, "%")

styled:
  g = .OodFlowMermaid~read(.array~of("graph TD", "A --> B", "style A fill:#f66", "%% ood: breakpoint B", "%% ood: state A current"))
  return g~node("A")~fill g~node("B")~breakpoint g~node("A")~state

roundTrip:
  src = .array~of("flowchart LR", "S([Go]) --> D{Ok?}", "D -->|yes| T[Do it]", "D -->|no| S", "style T fill:#00ff00", "%% ood: breakpoint T")
  a = .OodFlowMermaid~read(src)
  b = .OodFlowMermaid~read(.OodFlowMermaid~write(a))
  return .OodFlowMermaid~write(a)~makeString("L", "|") == .OodFlowMermaid~write(b)~makeString("L", "|")

order:
  return .OodFlowMermaid~read(.array~of("flowchart TD", "S([Start]) --> R[/Read/]", "R --> V{Valid?}", "V -->|yes| P[Price]", "V -- no --> F[Reject]; F --> E([End])", "P --> C{More?}", "C -->|yes| R", "C -->|no| E"))

ranks:
  g = order()
  .OodFlowLayout~new~layout(g)
  out = ""
  do n over g~nodes; out = out n~rank; end
  return out~strip

backs:
  g = order()
  .OodFlowLayout~new~layout(g)
  out = ""
  do e over g~edges; if e~back then out = out e~from~id">"e~to~id; end
  return out~strip

noOverlap:
  g = order()
  l = .OodFlowLayout~new~layout(g)
  do a over g~nodes
    do b over g~nodes
      if a == b | a~rank \== b~rank then iterate
      if abs(a~x - b~x) < (a~w + b~w) / 2 + l~gapX - 0.01 then return 0
    end
  end
  return 1

waypoint:                             -- F (rank 3) to E (rank 5): start, into and out of one waypoint, end: 4 points
  g = order()
  .OodFlowLayout~new~layout(g)
  do e over g~edges
    if e~from~id == "F" then return e~points~items / 2
  end
  return 0

leftRight:
  g = .OodFlowMermaid~read("graph LR; A --> B --> C")
  .OodFlowLayout~new~layout(g)
  return g~node("A")~x < g~node("B")~x & g~node("B")~x < g~node("C")~x & g~node("A")~y = g~node("C")~y

objects:
  a = .Thing~new("first"); b = .Thing~new("second"); c = .Thing~new("third")
  a~next = .array~of(.array~of(b, "go"), c)
  b~next = .array~of(c)
  g = .OodFlowObjectSource~new~build(a)
  return g~items g~outOf(g~node("O" || a~identityHash))~items g~edges[1]~label

slam:
  g = .OodFlowSlamSource~new(.StandInStore~new, 1)~build(1)
  out = g~node("#0001")~id g~node("#0001")~kind
  do e over g~edges
    out = out"|"e~from~id">"e~to~id
    if e~tier \== "" then out = out e~label e~tier
  end
  return out

slamRefresh:
  store = .StandInStore~new
  src = .OodFlowSlamSource~new(store, 1)
  g = src~build(1)
  g~node("#0002")~breakpoint = .true
  g~node("#0002")~state = "VISITED"
  store~score = 0.5                     -- the store is written to while the chart is open
  src~refresh(g)
  e = g~outOf(g~node("#0001"))[1]
  return g~node("#0002")~breakpoint g~node("#0002")~state e~label

slamInPlace:                          -- the same node objects; a node gone is taken out, a new one put in
  store = .StandInStore~new
  src = .OodFlowSlamSource~new(store, 1)
  g = src~build(1)
  two = g~node("#0002")
  store~third = 4
  src~refresh(g)
  return (g~node("#0002") == two) (g~node("#0003") \== .nil) g~outOf(g~node("#0001"))[2]~to~id

gate:
  gt = .OodFlowGate~new
  gt~close
  w = .Waiter~new(gt)
  w~start("go")
  do 50 while gt~waiting == 0; call SysSleep 0.02; end
  before = w~done
  gt~open
  do 50 while \w~done; call SysSleep 0.02; end
  return before == 0 & w~done == 1

structure:
  g = order()
  s = g~structure
  g~node("P")~setState("CURRENT")
  g~node("P")~toggleBreakpoint
  same = (g~structure == s)
  g~node("P")~text = "Price it"
  return same & g~structure > s

jsonRoundTrip:
  a = order()
  a~node("P")~breakpoint = .true
  a~node("C")~pinAt(300, 200)
  t1 = .OodFlowJson~write(a)
  t2 = .OodFlowJson~write(.OodFlowJson~read(t1))
  return t1 == t2

jsonKeeps:
  g = .OodFlowGraph~new
  d = .directory~new
  d["concept"] = "order"
  n = g~addNode("A", "STEP", "Read")
  n~data = d
  n~pinAt(120, 40)
  n~breakpoint = .true
  e = g~addEdge("A", "B", "")
  e~weight = 0.83
  e~tier = "TESTED"
  b = .OodFlowJson~read(.OodFlowJson~write(g))
  m = b~node("A")
  x = b~edges[1]
  return "concept:"m~data["concept"] m~pinned m~pinX m~pinY x~weight x~tier m~breakpoint

jsonMinimal:
  g = .OodFlowJson~read('{"nodes": [{"id": "A"}], "edges": [{"from": "A", "to": "B"}]}')
  return g~node("A")~kind g~node("A")~text g~edges~items

mermaidAt:
  g = .OodFlowMermaid~read(.array~of("graph TD", "A --> B", "%% ood: at A 120 40"))
  b = .OodFlowMermaid~read(.OodFlowMermaid~write(g))
  return b~node("A")~pinned b~node("A")~pinX b~node("A")~pinY

moved:                                -- the view moves R by 200 pixels at scale 1; a later layout puts it back there
  g = order()
  v = .OodFlowView~new(g)
  v~relayout
  r = g~node("R")
  x0 = r~x
  v~moveNode(r, 200, 0)
  e = g~into(r)[1]
  straight = e~points~items
  g~addNode("Z", "STEP", "new")       -- the structure changes: the next layout runs
  v~relayout
  return r~pinned straight (r~x = x0 + 200) (v~needsLayout = 0)

unpinned:
  g = order()
  v = .OodFlowView~new(g)
  v~relayout
  v~moveNode(g~node("R"), 200, 0)
  g~unpinAll
  return g~node("R")~pinned v~needsLayout

edgeHit:
  g = order()
  v = .OodFlowView~new(g)
  v~relayout
  e = g~outOf(g~node("S"))[1]
  p = e~points
  mx = (p[1] + p[3]) / 2; my = (p[2] + p[4]) / 2
  near = v~edgeAt(mx + 3, my)
  far = v~edgeAt(mx + 300, my + 300)
  out = "none"
  if near \== .nil then out = near~from~id">"near~to~id
  f = "none"
  if far \== .nil then f = far~from~id">"far~to~id
  return out f

grouped:
  return .OodFlowMermaid~read(.array~of("flowchart TD", "S --> A", "S --> X", "S --> W", "subgraph chk [Checks]", "  A --> B{Ok?}", "  B --> C", "  subgraph deep [Deep check]", "    C --> D", "  end", "end", "X --> Y", "W --> Y", "Y --> D", "D --> E"))

groupsRead:
  g = grouped()
  out = ""
  do id over .array~of("B", "C", "D")
    out = out id":"g~node(id)~group~id
  end
  out = out "chk:"g~membersOf(g~group("chk"))~items "deep:"g~membersOf(g~group("deep"))~items":"g~group("deep")~parent~id
  return out~strip

groupsMermaid:
  a = .OodFlowMermaid~write(grouped())
  b = .OodFlowMermaid~write(.OodFlowMermaid~read(a))
  return a~makeString("L", "|") == b~makeString("L", "|")

groupsJson:
  g = .OodFlowJson~read(.OodFlowJson~write(grouped()))
  return g~node("B")~group~id g~node("D")~group~id g~group("deep")~parent~id g~groups[2]~id

groupsTogether:                        -- in each rank, no node of another group comes between two of chk
  g = grouped()
  .OodFlowLayout~new~layout(g)
  chk = g~group("chk")
  do r = 0 to 6
    xs = .array~new; others = .array~new
    do n over g~nodes
      if n~rank \== r then iterate
      if n~groups~index(chk) \== .nil then xs~append(n~x); else others~append(n~x)
    end
    if xs~items < 2 then iterate
    lo = 1e9; hi = -1e9
    do x over xs; lo = min(lo, x); hi = max(hi, x); end
    do o over others
      if o > lo & o < hi then return 0
    end
  end
  return 1

groupsBoxes:                           -- every member inside its groups' boxes; no other node overlaps a box
  g = grouped()
  .OodFlowLayout~new~layout(g)
  do x over g~groups
    do n over g~nodes
      inside = n~x - n~w / 2 >= x~x1 & n~x + n~w / 2 <= x~x2 & n~y - n~h / 2 >= x~y1 & n~y + n~h / 2 <= x~y2
      apart = n~x + n~w / 2 <= x~x1 | n~x - n~w / 2 >= x~x2 | n~y + n~h / 2 <= x~y1 | n~y - n~h / 2 >= x~y2
      member = (n~groups~index(x) \== .nil)
      if member & \inside then return 0
      if \member & \apart then return 0
    end
  end
  return 1

::class Thing
::attribute name
::attribute next
::method init
  expose name next
  use arg name
  next = .array~new
::method flowText
  expose name
  return name
::method flowNext
  expose next
  return next

::class StandInStore                   -- answers as SlamStore does: successors, entriesInto, canonOf
::attribute score
::attribute third
::method init
  expose score third
  score = 0.83
  third = 3
::method successors
  expose score third
  use arg node, k
  if node \== 1 then return .array~new
  return .array~of(self~edge(2, score, "TESTED"), self~edge(third, 0.2, "PRIOR"))
::method entriesInto
  use arg node, k
  if node \== 1 then return .array~new
  return .array~of(self~edge(0, 0.9, ""))
::method edge private
  use arg other, score, tier
  d = .directory~new
  d["NODE"] = other; d["FREQ"] = 3; d["TRIALS"] = 2; d["PASSES"] = 2
  if tier \== "" then do
    d["SCORE"] = score; d["TIER"] = tier
  end
  return d
::method canonOf
  use arg id
  return "call step" id

::class Waiter
::attribute done unguarded
::method init
  expose gt done
  use arg gt
  done = 0
::method go unguarded                   -- (guarded, it would hold the Waiter while it waits, and done could not be read)
  expose gt done
  gt~wait
  done = 1

::requires "OodFlowModel.cls"
::requires "OodFlowMermaid.cls"
::requires "OodFlowLayout.cls"
::requires "OodFlowSources.cls"
::requires "OodFlowJson.cls"
