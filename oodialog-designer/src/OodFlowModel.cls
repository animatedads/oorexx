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
*/

::class OodFlowNode public
::constant kinds "START END STEP DECISION IO SUB NOTE"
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
::method init
  expose id kind text state breakpoint data fill x y w h rank order graph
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
::method touch private               -- what is drawn has changed
  expose graph
  if graph \== .nil then graph~touch
::method reshape private             -- the layout must be done again
  expose graph
  if graph \== .nil then graph~reshape
::method setState                    -- the state, and the graph is told
  use strict arg s
  self~state = s
  self~touch
::method toggleBreakpoint
  self~breakpoint = \self~breakpoint
  self~touch
  return self~breakpoint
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
::method init
  expose from to label kind weight tier state data back points
  use strict arg from, to, label = ""
  kind = ""
  if label~upper == "YES" | label~upper == "NO" then kind = label~upper
  weight = .nil
  tier = ""
  state = ""
  data = .nil
  back = .false
  points = .array~new
::method string
  expose from to label
  return "OodFlowEdge" from~id "->" to~id '"'label'"'

::class OodFlowGraph public
::attribute version get              -- counts up at every change
::attribute structure get            -- counts up at every change that needs a new layout
::attribute direction                -- TD (top down) or LR (left to right)
::attribute title
::method init
  expose nodes order edges version structure direction title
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
::method clear
  expose nodes order edges
  nodes~empty
  order~empty
  edges~empty
  self~reshape
::method clearStates                 -- every node's and edge's state back to ""
  expose order edges
  do n over order
    n~state = ""
  end
  do e over edges
    e~state = ""
  end
  self~touch
::method items
  expose order
  return order~items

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
