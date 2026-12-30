/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* OodFlowModel.cls -- the flow chart's model: nodes, edges, the graph, and
   the gate a running program waits at when it reaches a breakpoint.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog.

   A node has a kind (what shape it is drawn as), a text, a state (what is
   happening to it now), a breakpoint flag, and data: any object the program
   wants kept with it (a SLAM node's scores, a step's own object).  An edge
   has a label, a kind (YES, NO or empty, for a decision's ways out), a weight
   from 0 to 1 (drawn as its thickness: a SLAM edge's score), a tier (TESTED,
   PRIOR, NONE: drawn as its colour) and a state.

   Every change counts up the graph's version, so a view knows when to lay
   it out or draw it again.

   v0.4: a node may carry rows (OodFlowRow): a class's attributes and
   methods, a table's columns.  An edge may start or end at a row (a foreign
   key from its column to the key it points at), and has a relation: "" for
   the flow, FK, ER (an erDiagram relationship), INHERITS, REALIZES, USES,
   HAS, CALLS, FIRES (a table to its trigger), READS, WRITES.  FK, INHERITS
   and REALIZES point up: the layout puts the node pointed at above.  A row
   or a node may have a body: a graph of its own (a method's or a trigger's
   flow) that the chart opens on a double click.  A flow node's touches name
   the table columns it reads and writes; OodFlowMap lights them.
*/

::class OodFlowNode public
::constant kinds "START END STEP DECISION IO SUB NOTE TABLE CLASS TRIGGER"
::attribute id get
::attribute kind get
::attribute text get
::attribute state                    -- "", CURRENT, VISITED, FAILED, PAUSED, or a word of the program's
::attribute breakpoint               -- .true: a program that reaches it waits
::attribute data                     -- the program's own object, or .nil
::attribute fill                     -- a COLORREF that overrides the style's fill, or .nil
::attribute graph                    -- the graph the node is in
::attribute x                        -- placed by the layout: centre, in chart units
::attribute y
::attribute w
::attribute h
::attribute rank                     -- the layout's row (or column, left to right)
::attribute order                    -- the place in the rank
::attribute group                    -- the innermost OodFlowGroup it is in, or .nil (v0.3)
::attribute pinned                   -- .true: placed by hand; the layout keeps it at pinX pinY
::attribute pinX
::attribute pinY
::attribute rows get                 -- (v0.4) an array of OodFlowRow, in order
::attribute body                     -- (v0.4) a graph of its own (a trigger's flow), or .nil
::attribute touches get              -- (v0.4) "READS|WRITES table.column" strings: what the step reads and writes
::attribute titleH                   -- (v0.4) set by the layout: the height of a node with rows' title band
::attribute cols                     -- (v0.4) set by the layout: "marks name type" column widths of its rows
::method init
  expose id kind text state breakpoint data fill x y w h rank order graph pinned pinX pinY rows body touches titleH
  rows = .array~new
  body = .nil
  touches = .array~new
  titleH = 0
  self~cols = "0 0 0"
  use strict arg id, kind = "STEP", text = (id)
  kind = kind~upper
  if self~class~kinds~wordPos(kind) == 0 then kind = "STEP"
  state = ""
  breakpoint = .false
  data = .nil
  fill = .nil
  graph = .nil
  x = 0; y = 0; w = 0; h = 0
  rank = 0; order = 0
  pinned = .false; pinX = 0; pinY = 0
  self~group = .nil
::method "kind="
  expose kind
  use strict arg k
  k = k~upper
  if self~class~kinds~wordPos(k) > 0 then kind = k
  self~reshape
::method "text="
  expose text
  use strict arg text
  self~reshape
::method setState                    -- the state, and the graph is told
  use strict arg s
  self~state = s
  self~touch
::method pinAt                       -- placed by hand at x y (chart units); the layout will keep it there
  expose x y pinned pinX pinY
  use strict arg px, py
  x = px; y = py
  pinned = .true; pinX = px; pinY = py
  self~touch
::method unpin                       -- the layout places it again
  expose pinned graph
  pinned = .false
  if graph \== .nil then graph~reshape
::method toggleBreakpoint
  self~breakpoint = \self~breakpoint
  self~touch
  return self~breakpoint
::method boxed                      -- (v0.4) is it drawn as a box of rows (a table, a class)?
  expose rows kind
  return rows~items > 0 | kind == "TABLE" | kind == "CLASS"
::method addRow                      -- (v0.4) a row: a column, an attribute or a method; the row of that name if there is one
  expose rows
  use strict arg name, type = "", kind = "COLUMN", marks = ""
  r = self~row(name)
  if r == .nil then do
    r = .OodFlowRow~new(self, name, type, kind, marks)
    rows~append(r)
  end
  else do
    if type \== "" then r~type = type
    if marks \== "" then r~addMarks(marks)
  end
  self~reshape
  return r
::method row                         -- the row of a name (caseless), or .nil
  expose rows
  use strict arg name
  do r over rows
    if r~name~caselessEquals(name) then return r
  end
  return .nil
::method touch                       -- (v0.4) public: a row's change is drawn
  expose graph
  if graph \== .nil then graph~touch
::method reshape                     -- (v0.4) public: a row's change is laid out again
  expose graph
  if graph \== .nil then graph~reshape
::method addTouch                    -- (v0.4) READS or WRITES, table.column (or a table alone)
  expose touches
  use strict arg how, what
  t = how~upper what
  if touches~index(t) == .nil then touches~append(t)
  return t
::method groups                      -- its groups, outermost first
  out = .array~new
  g = self~group
  do while g \== .nil
    out~insert(g, .nil)
    g = g~parent
  end
  return out
::method contains                    -- is the point (in chart units) inside the node's box?
  expose x y w h
  use strict arg px, py
  return abs(px - x) <= w / 2 & abs(py - y) <= h / 2
::method string
  expose id kind text
  return "OodFlowNode" id kind '"'text'"'

::class OodFlowEdge public
::attribute from get                 -- an OodFlowNode
::attribute to get
::attribute label
::attribute kind                     -- YES, NO or ""
::attribute weight                   -- 0 to 1; .nil: drawn at the normal width
::attribute tier                     -- TESTED, PRIOR, NONE or ""
::attribute state
::attribute data
::attribute back                     -- set by the layout: the edge goes against the flow (a loop)
::attribute points                   -- set by the layout: an array of x y pairs, in chart units
::attribute fromRow                  -- (v0.4) the row it starts at, or .nil
::attribute toRow                    -- (v0.4) the row it ends at, or .nil
::attribute relation get             -- (v0.4) "" (the flow), FK ER INHERITS REALIZES USES HAS CALLS FIRES READS WRITES
::attribute ends                     -- (v0.4) an erDiagram relationship's ends, as written: ||--o{
::constant relations "FK ER INHERITS REALIZES USES HAS CALLS FIRES READS WRITES"
::method init
  expose from to label kind weight tier state data back points fromRow toRow relation ends
  use strict arg from, to, label = ""
  kind = ""
  fromRow = .nil
  toRow = .nil
  relation = ""
  ends = ""
  if label~upper == "YES" | label~upper == "NO" then kind = label~upper
  weight = .nil
  tier = ""
  state = ""
  data = .nil
  back = .false
  points = .array~new
::method "relation="
  expose relation
  use strict arg r
  r = r~upper
  if r == "" | self~class~relations~wordPos(r) > 0 then relation = r
::method upward                      -- (v0.4) does it point up: the node it goes to placed above?
  expose relation ends from to
  if wordPos(relation, "FK INHERITS REALIZES") > 0 then return .true
  if relation == "ER" then do        -- the one side above the many side
    parse var ends left "--" right
    if left == "" then parse var ends left ".." right
    return left~verify("{}", "M") > 0 & right~verify("{}", "M") == 0
  end
  return .false
::method tail                        -- (v0.4) the end the layout puts above
  expose from to
  if self~upward then return to
  return from
::method head
  expose from to
  if self~upward then return from
  return to
::method string
  expose from to label
  return "OodFlowEdge" from~id "->" to~id '"'label'"'

::class OodFlowGraph public
::attribute version get              -- counts up at every change
::attribute structure get            -- counts up at every change that needs a new layout
::attribute direction                -- TD (top down) or LR (left to right)
::attribute title
::attribute diagram                  -- (v0.4) FLOW, CLASS or ER: what kind of Mermaid it is written back as
::method init
  expose nodes order edges version structure direction title groups groupOrder diagram
  diagram = "FLOW"
  groups = .directory~new              -- id -> group (v0.3)
  groupOrder = .array~new
  nodes = .directory~new               -- id -> node
  order = .array~new                   -- the nodes in the order they were added
  edges = .array~new
  version = 0
  structure = 0
  direction = "TD"
  title = ""
::method touch
  expose version
  version = version + 1
::method reshape
  expose structure
  structure = structure + 1
  self~touch
::method addNode                     -- a new node; or the node of that id, its kind and text set when given
  expose nodes order
  use strict arg id, kind = .nil, text = .nil
  n = nodes[id]
  if n == .nil then do
    if kind == .nil then kind = "STEP"
    if text == .nil then text = id
    n = .OodFlowNode~new(id, kind, text)
    n~graph = self
    nodes[id] = n
    order~append(n)
  end
  else do
    if kind \== .nil then n~kind = kind
    if text \== .nil then n~text = text
  end
  self~reshape
  return n
::method addEdge                     -- from and to: ids or nodes; a missing node is made
  expose edges
  use strict arg from, to, label = ""
  if \from~isA(.OodFlowNode) then from = self~addNode(from)
  if \to~isA(.OodFlowNode) then to = self~addNode(to)
  e = .OodFlowEdge~new(from, to, label)
  edges~append(e)
  self~reshape
  return e
::method addRowEdge                  -- (v0.4) from a node's row to a node's row ("" for the node itself), with a relation
  use strict arg from, fromRow, to, toRow, relation = "FK", label = ""
  e = self~addEdge(from, to, label)
  if fromRow \== "" then e~fromRow = e~from~addRow(fromRow)
  if toRow \== "" then e~toRow = e~to~addRow(toRow)
  e~relation = relation
  return e
::method rowAt                       -- (v0.4) "table.column" (or "table") as a node and a row (.nil when it is the table)
  use strict arg ref
  parse var ref t "." c
  n = self~node(t)
  if n == .nil then do x over self~nodes     -- caseless, as SQL names are
    if x~id~caselessEquals(t) then do
      n = x
      leave
    end
  end
  if n == .nil then return .nil
  if c == "" then return .array~of(n, .nil)
  r = n~row(c)
  if r == .nil then return .nil
  return .array~of(n, r)
::method node                        -- the node of an id, or .nil
  expose nodes
  use strict arg id
  return nodes[id]
::method nodes                       -- the nodes, in the order they were added
  expose order
  return order~copy
::method edges
  expose edges
  return edges~copy
::method outOf                       -- the edges out of a node
  expose edges
  use strict arg n
  out = .array~new
  do e over edges
    if e~from == n then out~append(e)
  end
  return out
::method into
  expose edges
  use strict arg n
  out = .array~new
  do e over edges
    if e~to == n then out~append(e)
  end
  return out
::method removeNode                  -- the node and its edges
  expose nodes order edges
  use strict arg id
  n = nodes[id]
  if n == .nil then return .false
  nodes~remove(id)
  order~removeItem(n)
  do i = edges~items to 1 by -1
    if edges[i]~from == n | edges[i]~to == n then edges~delete(i)
  end
  self~reshape
  return .true
::method removeEdge
  expose edges
  use strict arg e
  i = edges~index(e)
  if i == .nil then return .false
  edges~delete(i)
  self~reshape
  return .true
::method addGroup                    -- a new group (a Mermaid subgraph), or the group of that id
  expose groups groupOrder
  use strict arg id, title = (id), parent = .nil
  g = groups[id]
  if g == .nil then do
    g = .OodFlowGroup~new(id, title, parent)
    groups[id] = g
    groupOrder~append(g)
  end
  self~reshape
  return g
::method group                       -- the group of an id, or .nil
  expose groups
  use strict arg id
  return groups[id]
::method groups                      -- the groups, outer ones before the ones inside them
  expose groupOrder
  return groupOrder~copy
::method membersOf                   -- the nodes in a group, or in a group inside it
  expose order
  use strict arg g
  out = .array~new
  do n over order
    x = n~group
    do while x \== .nil
      if x == g then do
        out~append(n)
        leave
      end
      x = x~parent
    end
  end
  return out
::method clear
  expose nodes order edges groups groupOrder
  groups~empty
  groupOrder~empty
  nodes~empty
  order~empty
  edges~empty
  self~reshape
::method unpinAll                    -- every node placed by the layout again
  expose order
  do n over order
    n~pinned = .false
  end
  self~reshape
::method clearStates                 -- every node's, row's and edge's state back to ""
  expose order edges
  do n over order
    n~state = ""
    do r over n~rows
      r~state = ""
    end
  end
  do e over edges
    e~state = ""
  end
  self~touch
::method items
  expose order
  return order~items

/* OodFlowGroup (v0.3): a box round some nodes, a Mermaid subgraph.  A
   node belongs to its innermost group; a group may be inside another.  The
   layout keeps a group's nodes together in each rank and sets its box. */
::class OodFlowGroup public
::attribute id get
::attribute title
::attribute parent get
::attribute x1
::attribute y1
::attribute x2
::attribute y2
::method init
  expose id title parent x1 y1 x2 y2
  use strict arg id, title = (id), parent = .nil
  x1 = 0; y1 = 0; x2 = 0; y2 = 0
::method depth                       -- 0 for a group in no other
  d = 0
  g = self~parent
  do while g \== .nil
    d = d + 1
    g = g~parent
  end
  return d

/* OodFlowRow (v0.4): a line in a node: a table's column, a class's
   attribute or method.  kind: COLUMN, ATTR or METHOD.  type: what is
   written after the name (INTEGER, String, "(a, b)").  marks: words such as
   PK FK UK NN (a column) or PUBLIC PRIVATE CLASS (a member).  A row may have
   a body: a graph of its own, a method's flow.  The layout sets offset: the
   row's middle, down from the node's top. */
::class OodFlowRow public
::attribute node get
::attribute name get
::attribute type
::attribute kind
::attribute marks get
::attribute state                    -- "", READ, WRITTEN, CURRENT, or a word of the program's
::attribute body                     -- a graph of its own, or .nil
::attribute data
::attribute offset                   -- set by the layout
::method init
  expose node name type kind marks state body data offset
  use strict arg node, name, type = "", kind = "COLUMN", marks = ""
  kind = kind~upper
  marks = marks~upper~space
  state = ""
  body = .nil
  data = .nil
  offset = 0
::method addMarks
  expose marks
  use strict arg more
  do w over more~upper~subwords
    if wordPos(w, marks) == 0 then marks = (marks w)~strip
  end
  self~node~reshape
::method hasBody                     -- a body now, or a method or routine a body can be made from
  expose body data
  if body \== .nil then return .true
  if data == .nil then return .false
  return data~isA(.Method) | data~isA(.Routine)
::method has                         -- does it carry the mark?
  expose marks
  use strict arg mark
  return wordPos(mark~upper, marks) > 0
::method setState
  use strict arg s
  self~state = s
  self~node~touch
::method columns                     -- the three texts it is drawn as: marks, name, type
  expose kind name type marks
  if kind == "COLUMN" then do
    m = ""
    do w over .array~of("PK", "FK", "UK")
      if wordPos(w, marks) > 0 then m = (m w)~strip
    end
    t = type
    if wordPos("NN", marks) > 0 then t = (t "not null")~strip
    return .array~of(m~changeStr(" ", ","), name, t)
  end
  v = "+"
  if wordPos("PRIVATE", marks) > 0 then v = "-"
  if wordPos("PROTECTED", marks) > 0 then v = "#"
  if wordPos("PACKAGE", marks) > 0 then v = "~"
  if wordPos("CLASS", marks) > 0 then v = v"$"
  n = name
  if kind == "METHOD" & type~left(1) \== "(" & n~pos("(") == 0 then n = n"()"
  return .array~of(v, n, type)
::method ref                         -- "node.row"
  expose node name
  return node~id"."name
::method string
  return "OodFlowRow" self~ref

/* OodFlowMap (v0.4): a flow chart's steps against a database chart's
   tables.  Each step's touches (READS or WRITES table.column) name rows of
   the database graph.  light(step) marks the rows the step touches READ or
   WRITTEN and clears the rest; stepsFor(ref) answers the steps that touch a
   row ("table.column") or a table ("table"). */
::class OodFlowMap public
::attribute flow get
::attribute db get
::method init
  expose flow db
  use strict arg flow, db
::method light
  expose db
  use strict arg step                -- a node of the flow graph, or .nil to clear
  do n over db~nodes
    do r over n~rows
      r~state = ""
    end
    if n~kind == "TABLE" then n~state = ""
  end
  hit = 0
  if step \== .nil then do t over step~touches
    parse var t how ref
    at = db~rowAt(ref)
    if at == .nil then iterate
    word = "READ"
    if how == "WRITES" then word = "WRITTEN"
    if at[2] == .nil then do r over at[1]~rows       -- the whole table
      if r~state \== "WRITTEN" then r~state = word
    end
    else if at[2]~state \== "WRITTEN" then at[2]~state = word
    hit = hit + 1
  end
  db~touch
  return hit
::method stepsFor
  expose flow
  use strict arg ref
  parse var ref t "." c
  out = .array~new
  do n over flow~nodes
    do x over n~touches
      parse var x . what
      parse var what wt "." wc
      if \wt~caselessEquals(t) then iterate
      if c == "" | wc == "" | wc~caselessEquals(c) then do
        out~append(n)
        leave
      end
    end
  end
  return out

/* OodFlowGate: where a program waits at a breakpoint.  wait blocks the
   calling thread until open is sent from another thread (the dialog's, when
   the user chooses Continue).  Never wait on the thread that handles the
   dialog's events: nothing could then open the gate. */
::class OodFlowGate public
::method init
  expose open waiting
  open = .true
  waiting = 0
::method close
  expose open
  open = .false
::method wait
  expose open waiting
  waiting = waiting + 1
  guard on when open
  waiting = waiting - 1
::method open
  expose open
  open = .true
::method isOpen
  expose open
  return open
::method waiting
  expose waiting
  return waiting
