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

/* OodFlowSources.cls -- flow charts made from objects: any object graph,
   and the graph of a SLAM store.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog.

   OodFlowObjectSource walks objects from roots.  Subclass it, or give the
   objects these methods, which it asks for when they are there:
     flowKind   START END STEP DECISION IO SUB NOTE   (else STEP)
     flowText   the text in the box                   (else the object's string)
     flowNext   an array of the objects that follow; an item may be an
                array (object, label) for a labelled edge (else none)
   Each node's data is its object, so an inspector can open it.

   OodFlowSlamSource reads the graph of a SLAM store (ooRexx_slam's
   SlamStore, or any object answering the same messages):
     successors(node, k)   entriesInto(node, k)   canonOf(id)
   The first two answer arrays of directories with NODE, SCORE, TIER, FREQ,
   TRIALS, PASSES, as SlamStore~edges does.  The chart shows the
   neighbourhood of a node: its ways in, and its ways out to a depth.  An
   edge's thickness is its score; its colour its tier (TESTED dark, PRIOR
   grey).  refresh reads the store again and changes the graph in place, so
   its nodes keep their breakpoints and marks and the chart follows a store
   that is being written to.

   OodFlowSlamInspector, an inspector for such a chart, adds to the pop-up
   menu: Centre on this node (the neighbourhood of that node is shown) and
   Show its ways out (each edge's score, tier, tests and count, told to the
   chart's listener as INFO); over an edge, Show this edge's scores.
*/

::class OodFlowObjectSource public
::attribute limit                    -- the most nodes a walk makes
::method init
  expose limit
  use strict arg limit = 200
::method build                       -- a graph from one root or an array of roots
  expose limit
  use strict arg roots, graph = (.OodFlowGraph~new)
  if \roots~isA(.Array) then roots = .array~of(roots)
  seen = .identityTable~new
  queue = .queue~new
  do r over roots
    if \seen~hasIndex(r) then do
      seen[r] = self~nodeFor(graph, r)
      queue~queue(r)
    end
  end
  do while queue~items > 0
    obj = queue~pull
    do nx over self~nextOf(obj)
      label = ""
      if nx~isA(.Array) then do
        label = nx[2]
        nx = nx[1]
      end
      if \seen~hasIndex(nx) then do
        if seen~items >= limit then iterate
        seen[nx] = self~nodeFor(graph, nx)
        queue~queue(nx)
      end
      graph~addEdge(seen[obj], seen[nx], label)
    end
  end
  return graph
::method nodeFor private
  use strict arg graph, obj
  n = graph~addNode(self~idOf(obj), self~kindOf(obj), self~textOf(obj))
  n~data = obj
  return n
::method idOf                        -- a node id for an object
  use strict arg obj
  return "O" || obj~identityHash
::method kindOf
  use strict arg obj
  if obj~hasMethod("FLOWKIND") then return obj~flowKind
  return "STEP"
::method textOf
  use strict arg obj
  if obj~hasMethod("FLOWTEXT") then return obj~flowText
  t = obj~string
  if t~length > 40 then t = t~left(37) || "..."
  return t
::method nextOf
  use strict arg obj
  if obj~hasMethod("FLOWNEXT") then return obj~flowNext
  return .array~new

::class OodFlowSlamSource public
::attribute store
::attribute depth                    -- how far out from the centre
::attribute fanOut                   -- the most ways out (or in) shown for one node, best first
::attribute textWidth
::attribute centre get
::method init
  expose store depth fanOut textWidth centre
  use strict arg store, depth = 2, fanOut = 5
  textWidth = 26
  centre = .nil
::method idOf class                   -- SLAM's display id: four hex digits after #
  use strict arg n
  return "#" || n~d2x~right(4, "0")
::method build                       -- the neighbourhood of a node (its number, or a display id #00EF)
  expose store depth fanOut centre
  use strict arg node, graph = (.OodFlowGraph~new)
  if node~left(1) == "#" then node = node~substr(2)~x2d
  centre = node
  graph~clear
  graph~title = "SLAM node" self~class~idOf(node)
  c = self~nodeFor(graph, node, "START")
  -- the ways in, one step back
  do d over store~entriesInto(node, fanOut)
    n = self~nodeFor(graph, d["NODE"], "STEP")
    self~edgeFor(graph, n, c, d)
  end
  -- the ways out, to the depth
  frontier = .array~of(node)
  done = .set~of(node)
  do level = 1 to depth
    next = .array~new
    do f over frontier
      outs = store~successors(f, fanOut)
      if outs~items > 1 & f \== node then graph~node(self~class~idOf(f))~kind = "DECISION"
      do d over outs
        n = self~nodeFor(graph, d["NODE"], "STEP")
        self~edgeFor(graph, graph~node(self~class~idOf(f)), n, d)
        if \done~hasIndex(d["NODE"]) then do
          done~put(d["NODE"])
          next~append(d["NODE"])
        end
      end
    end
    frontier = next
  end
  return graph
::method refresh                     -- read the store again, changing the graph in place: its nodes keep their breakpoints and marks
  expose centre
  use strict arg graph
  if centre == .nil then return graph
  fresh = self~build(centre, .OodFlowGraph~new)
  do n over graph~nodes                  -- nodes gone from the store's neighbourhood
    if fresh~node(n~id) == .nil then graph~removeNode(n~id)
  end
  do f over fresh~nodes                  -- new nodes; kinds and texts brought up to date
    n = graph~node(f~id)
    if n == .nil then do
      n = graph~addNode(f~id, f~kind, f~text)
      n~data = f~data
    end
    else do
      if n~kind \== f~kind then n~kind = f~kind
      if n~text \== f~text then n~text = f~text
    end
  end
  do e over graph~edges                  -- edges gone
    if self~edgeIn(fresh, e~from~id, e~to~id) == .nil then graph~removeEdge(e)
  end
  do f over fresh~edges                  -- new edges; scores and tiers brought up to date
    e = self~edgeIn(graph, f~from~id, f~to~id)
    if e == .nil then e = graph~addEdge(f~from~id, f~to~id, f~label)
    e~label = f~label
    e~weight = f~weight
    e~tier = f~tier
    e~data = f~data
  end
  graph~title = fresh~title
  graph~touch
  return graph
::method edgeIn                       -- the edge from one id to another in a graph, or .nil (public from v0.6: the inspector uses it)
  use strict arg graph, fromId, toId
  a = graph~node(fromId)
  if a == .nil then return .nil
  do e over graph~outOf(a)
    if e~to~id == toId then return e
  end
  return .nil
::method nodeFor private
  expose store textWidth
  use strict arg graph, number, kind
  id = self~class~idOf(number)
  n = graph~node(id)
  if n \== .nil then return n
  canon = ""
  signal on syntax name noCanon        -- (a store may not know canonOf)
  canon = store~canonOf(number)
noCanon:
  signal off syntax
  canon = canon~space
  if canon~length > textWidth then canon = canon~left(textWidth - 3) || "..."
  text = id
  if canon \== "" then text = id || "0a"x || canon
  n = graph~addNode(id, kind, text)
  n~data = number
  return n
::method edgeFor private
  use strict arg graph, a, b, d
  do e over graph~outOf(a)               -- once: the same edge may be met from both ends
    if e~to == b then return e
  end
  label = ""
  if d~hasIndex("SCORE") then label = (d["SCORE"] + 0)~format(, 2)
  e = graph~addEdge(a, b, label)
  if d~hasIndex("SCORE") then e~weight = max(0, min(1, d["SCORE"] + 0))
  if d~hasIndex("TIER") then e~tier = d["TIER"]
  e~data = d
  return e

::class OodFlowSlamInspector public subclass OodFlowInspector
::attribute source
::method init
  expose source
  use strict arg source
::method menuItems
  use strict arg chart, node
  if node == .nil then return .array~new
  if \node~data~isA(.String) | \datatype(node~data, "W") then return .array~new
  return .array~of("slam.centre Centre on this node", "slam.ways Show its ways out")
::method edgeMenuItems
  expose source
  use strict arg chart, edge
  if \edge~data~isA(.Directory) then return .array~new
  items = .array~of("slam.edge Show this edge's scores")
  if self~canRecord then do              -- (v0.6) a test result, kept in the store
    items~append("slam.pass Record a passed test on this edge")
    items~append("slam.fail Record a failed test on this edge")
  end
  return items
::method canRecord                       -- (v0.6) does the store keep test results?
  expose source
  return source~store~hasMethod("LESSON") | source~store~hasMethod("RECORD")
/* (v0.6) A test result on an edge, written to the store: SlamStore's lesson
   (kept with its reason) when it has one, else record.  The store's TESTED
   tier and score change; the chart reads the store again and shows them. */
::method recordOn
  expose source
  use strict arg chart, edge, passed, reason = "recorded by hand in the flow chart"
  f = edge~from~data
  t = edge~to~data
  store = source~store
  if store~hasMethod("LESSON") then store~lesson(f, t, passed, "", reason, "")
  else store~record(f, t, passed)
  source~refresh(chart~graph)
  chart~redraw
  return self~scoresOf(source~edgeIn(chart~graph, edge~from~id, edge~to~id))
::method scoresOf                        -- an edge's scores as text
  use strict arg edge
  d = edge~data
  text = edge~from~id "to" edge~to~id": score" edge~label
  if d~hasIndex("TIER") then text = text d["TIER"]
  return text "tests" d["PASSES"]"/"d["TRIALS"] "count" d["FREQ"]
::method performOnEdge
  use strict arg chart, edge, command
  if command == "slam.pass" | command == "slam.fail" then do
    text = self~recordOn(chart, edge, command == "slam.pass")
    chart~tell("INFO", edge, text)
    return .true
  end
  if command \== "slam.edge" then return .false
  d = edge~data
  text = edge~from~id "to" edge~to~id": score" edge~label
  if d~hasIndex("TIER") then text = text d["TIER"]
  text = text "tests" d["PASSES"]"/"d["TRIALS"] "count" d["FREQ"]
  chart~tell("INFO", edge, text)
  return .true
::method perform
  expose source
  use strict arg chart, node, command
  select
    when command == "slam.centre" then do
      source~build(node~data, chart~graph)
      chart~rebind
      chart~select(chart~graph~node(node~id))
      chart~fit
      chart~redraw
    end
    when command == "slam.ways" then do
      text = node~id "ways out:"
      do e over chart~graph~outOf(node)
        d = e~data
        if d == .nil then iterate
        text = text e~to~id "score" e~label d["TIER"] "tests" d["PASSES"]"/"d["TRIALS"] "count" d["FREQ"]";"
      end
      chart~tell("INFO", node, text~strip("T", ";"))
    end
    otherwise return .false
  end
  return .true

::requires "OodFlowModel.cls"
::requires "OodFlowView.cls"
