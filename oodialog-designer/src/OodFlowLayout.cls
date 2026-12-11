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

/* OodFlowLayout.cls -- places a flow chart's nodes in rows (or columns) and
   routes its edges.  A layered layout in the manner of Sugiyama:

   1. Loops are found by a depth-first walk from the START nodes (then from
      nodes nothing goes into, then from any left): an edge to a node still
      on the walk's path goes back against the flow.
   2. Each node's rank is its longest way from a root over the forward edges.
   3. An edge that spans more than one rank gets a waypoint in each rank it
      crosses, so it is routed between the nodes, not through them.
   4. The order in each rank is improved by sweeps that put each node at the
      mean place of its neighbours in the rank before (and then after).
   5. Each node moves towards its neighbours, kept apart by the gap.
   6. Forward edges run from the bottom of one node to the top of the next,
      through their waypoints.  Back edges run round the right of the nodes
      they pass.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog.  Sizes come from a measurer: any
   object with size(node) answering "width height" in chart units (the view
   measures the text on a device context; OodFlowMeasure guesses without one).
*/

::class OodFlowMeasure public         -- a size from the count of characters; for tests and as a start
::attribute charW
::attribute lineH
::method init
  expose charW lineH
  use strict arg charW = 7, lineH = 15
::method size
  expose charW lineH
  use strict arg node
  lines = node~text~makeArray("0a"x)
  if lines~items == 0 then lines = .array~of(" ")
  w = 0
  h = 0
  do l over lines
    parse value self~lineSize(l) with lw lh .
    w = max(w, lw)
    h = h + lh
  end
  w = w + 24
  h = h + 16
  select
    when node~kind == "DECISION" then do
      w = w * 1.5 + 10
      h = h * 1.6
    end
    when node~kind == "IO" then w = w + 20
    when node~kind == "START" | node~kind == "END" then w = w + 10
    otherwise nop
  end
  return w~format(, 0) h~format(, 0)

::method lineSize                    -- "width height" of one line of text; a subclass measures it truly
  expose charW lineH
  use strict arg line
  return max(1, line~length) * charW lineH

::class OodFlowWaypoint               -- a place an edge passes in a rank it crosses
::attribute x
::attribute y
::attribute w
::attribute h
::attribute rank
::attribute order
::attribute edge
::method init
  expose x y w h rank order edge
  use strict arg edge, rank
  x = 0; y = 0; w = 12; h = 10; order = 0

::class OodFlowLayout public
::attribute gapX                     -- between nodes in a rank
::attribute gapY                     -- between ranks
::attribute margin
::attribute width get                -- of the whole chart, in chart units, after layout
::attribute height get
::method init
  expose gapX gapY margin width height
  gapX = 28
  gapY = 44
  margin = 20
  width = 0
  height = 0

::method layout
  expose width height
  use strict arg graph, measure = (.OodFlowMeasure~new)
  nodes = graph~nodes
  if nodes~items == 0 then do
    width = 0
    height = 0
    return self
  end
  lr = (graph~direction == "LR")
  do n over nodes                      -- sizes; across and along the flow
    parse value measure~size(n) with w h .
    if lr then do
      n~w = h; n~h = w                 -- laid out top down, turned at the end
    end
    else do
      n~w = w; n~h = h
    end
  end
  self~findBackEdges(graph, nodes)
  ranks = self~rankNodes(graph, nodes)
  ranks = self~addWaypoints(graph, ranks)
  self~orderRanks(graph, ranks)
  self~placeRanks(graph, ranks)
  self~routeEdges(graph, ranks)
  if lr then self~turn(graph)
  return self

/* 1: a depth-first walk; an edge to a node on the walk's path is a back edge */
::method findBackEdges
  expose discovered
  use strict arg graph, nodes
  colour = .identityTable~new          -- absent: not seen; 1: on the path; 2: done
  discovered = .identityTable~new      -- node -> the order it was first reached
  count = 0
  do e over graph~edges
    e~back = .false
  end
  roots = .array~new
  do n over nodes
    if n~kind == "START" then roots~append(n)
  end
  do n over nodes
    if graph~into(n)~items == 0 then if roots~index(n) == .nil then roots~append(n)
  end
  do n over nodes
    roots~append(n)                    -- whatever is still not reached, in the order given
  end
  do root over roots
    if colour~hasIndex(root) then iterate
    -- an explicit stack of (node, its edges, the next edge to follow)
    stack = .array~new
    colour[root] = 1
    count = count + 1
    discovered[root] = count
    stack~append(.array~of(root, graph~outOf(root), 1))
    do while stack~items > 0
      top = stack[stack~items]
      outs = top[2]
      i = top[3]
      if i > outs~items then do
        colour[top[1]] = 2
        stack~delete(stack~items)
        iterate
      end
      top[3] = i + 1
      e = outs[i]
      t = e~to
      if \colour~hasIndex(t) then do
        colour[t] = 1
        count = count + 1
        discovered[t] = count
        stack~append(.array~of(t, graph~outOf(t), 1))
      end
      else if colour[t] == 1 then e~back = .true
    end
  end

/* 2: the longest way from a root over the forward edges */
::method rankNodes
  use strict arg graph, nodes
  indeg = .identityTable~new
  do n over nodes
    indeg[n] = 0
    n~rank = 0
  end
  do e over graph~edges
    if \e~back then if e~from \== e~to then indeg[e~to] = indeg[e~to] + 1
  end
  queue = .queue~new
  do n over nodes
    if indeg[n] == 0 then queue~queue(n)
  end
  do while queue~items > 0
    n = queue~pull
    do e over graph~outOf(n)
      if e~back | e~to == n then iterate
      t = e~to
      t~rank = max(t~rank, n~rank + 1)
      indeg[t] = indeg[t] - 1
      if indeg[t] == 0 then queue~queue(t)
    end
  end
  top = 0
  do n over nodes
    top = max(top, n~rank)
  end
  ranks = .array~new
  do r = 0 to top
    ranks[r + 1] = .array~new
  end
  do n over self~byDiscovery(nodes)
    ranks[n~rank + 1]~append(n)
  end
  return ranks

::method byDiscovery private           -- the nodes in the order the walk reached them
  expose discovered
  use strict arg nodes
  out = .array~new(nodes~items)
  do n over nodes
    out[discovered[n]] = n
  end
  return out~makeArray                 -- (no gaps: every node was reached)

/* 3: waypoints for edges that span more than one rank */
::method addWaypoints
  expose ways
  use strict arg graph, ranks
  ways = .identityTable~new            -- edge -> its waypoints, in order of the flow
  do e over graph~edges
    a = e~from~rank
    b = e~to~rank
    if e~back then do
      lo = min(a, b); hi = max(a, b)
    end
    else do
      lo = a; hi = b
    end
    list = .array~new
    if \e~back then do r = lo + 1 to hi - 1
      wp = .OodFlowWaypoint~new(e, r)
      ranks[r + 1]~append(wp)
      list~append(wp)
    end
    ways[e] = list
  end
  return ranks

/* 4: sweeps by the mean place of the neighbours */
::method orderRanks
  use strict arg graph, ranks
  do r over ranks
    do i = 1 to r~items
      r[i]~order = i
    end
  end
  do sweep = 1 to 4
    do ri = 2 to ranks~items
      self~sortRank(ranks[ri], "UP")
    end
    do ri = ranks~items - 1 to 1 by -1
      self~sortRank(ranks[ri], "DOWN")
    end
  end

::method neighbours                  -- the items an item joins in the rank above (UP) or below (DOWN)
  expose ways
  use strict arg item, side
  out = .array~new
  if item~isA(.OodFlowWaypoint) then do
    e = item~edge
    list = ways[e]
    i = list~index(item)
    if side == "UP" then do
      if i == 1 then out~append(e~from); else out~append(list[i - 1])
    end
    else do
      if i == list~items then out~append(e~to); else out~append(list[i + 1])
    end
    return out
  end
  graph = item~graph
  if side == "UP" then do
    do e over graph~into(item)
      if e~back then iterate
      list = ways[e]
      if list~items > 0 then out~append(list[list~items]); else if e~from~rank == item~rank - 1 then out~append(e~from)
    end
  end
  else do
    do e over graph~outOf(item)
      if e~back then iterate
      list = ways[e]
      if list~items > 0 then out~append(list[1]); else if e~to~rank == item~rank + 1 then out~append(e~to)
    end
  end
  return out

::method sortRank
  use strict arg rank, side
  keys = .array~new
  do i = 1 to rank~items
    item = rank[i]
    nb = self~neighbours(item, side)
    if nb~items == 0 then k = item~order
    else do
      sum = 0
      do n over nb
        sum = sum + n~order
      end
      k = sum / nb~items
    end
    keys~append(.array~of(k, i, item))
  end
  keys~sortWith(.OodFlowKeyOrder~new)
  do i = 1 to keys~items
    rank[i] = keys[i][3]
    rank[i]~order = i
  end

/* 5: coordinates.  Each rank is packed, then each item moves towards the
   mean of its neighbours, kept apart by the gap, a few times over. */
::method placeRanks
  expose gapX gapY margin
  use strict arg graph, ranks
  y = margin
  do r over ranks
    tall = 0
    do item over r
      tall = max(tall, item~h)
    end
    x = margin
    do item over r
      item~x = x + item~w / 2
      item~y = y + tall / 2
      x = x + item~w + gapX
    end
    y = y + tall + gapY
  end
  do pass = 1 to 8
    order = .array~new
    if pass // 2 then do ri = 1 to ranks~items
      order~append(ranks[ri])
    end
    else do ri = ranks~items to 1 by -1
      order~append(ranks[ri])
    end
    do r over order
      want = .array~new
      do item over r
        nb = self~neighbours(item, "UP")
        do n over self~neighbours(item, "DOWN")
          nb~append(n)
        end
        if nb~items == 0 then want~append(item~x)
        else do
          sum = 0
          do n over nb
            sum = sum + n~x
          end
          want~append(sum / nb~items)
        end
      end
      do i = 1 to r~items
        r[i]~x = want[i]
      end
      self~separate(r)
    end
  end
  left = 1e9
  do r over ranks
    do item over r
      left = min(left, item~x - item~w / 2)
    end
  end
  shift = margin - left
  do r over ranks
    do item over r
      item~x = item~x + shift
    end
  end

::method separate                    -- keep each item gapX from the next, moving as little as it can
  expose gapX
  use strict arg r
  if r~items < 2 then return
  -- left to right: push right; right to left: push left; then the mean of the two
  a = .array~new
  b = .array~new
  do i = 1 to r~items
    a[i] = r[i]~x
    b[i] = r[i]~x
  end
  do i = 2 to r~items
    least = a[i - 1] + r[i - 1]~w / 2 + gapX + r[i]~w / 2
    if a[i] < least then a[i] = least
  end
  do i = r~items - 1 to 1 by -1
    most = b[i + 1] - r[i + 1]~w / 2 - gapX - r[i]~w / 2
    if b[i] > most then b[i] = most
  end
  do i = 1 to r~items
    r[i]~x = (a[i] + b[i]) / 2
  end
  do i = 2 to r~items                  -- the mean can bring two too close again: push right
    least = r[i - 1]~x + r[i - 1]~w / 2 + gapX + r[i]~w / 2
    if r[i]~x < least then r[i]~x = least
  end

/* 6: the edges' points */
::method routeEdges
  expose ways gapX width height margin
  use strict arg graph, ranks
  right = 0
  bottom = 0
  do r over ranks
    do item over r
      right = max(right, item~x + item~w / 2)
      bottom = max(bottom, item~y + item~h / 2)
    end
  end
  lane = 0                              -- back edges each get their own lane on the right
  do e over graph~edges
    s = e~from
    t = e~to
    pts = .array~new
    if s == t then do                   -- a loop to itself: round its right side
      x1 = s~x + s~w / 2
      pts~appendAll(.array~of(x1, s~y - s~h / 4, x1 + 16, s~y - s~h / 4, x1 + 16, s~y + s~h / 4, x1, s~y + s~h / 4))
    end
    else if e~back then do
      lane = lane + 1
      lo = min(s~rank, t~rank); hi = max(s~rank, t~rank)
      edgeX = 0
      do ri = lo + 1 to hi + 1
        do item over ranks[ri]
          if item~isA(.OodFlowNode) then edgeX = max(edgeX, item~x + item~w / 2)
        end
      end
      laneX = edgeX + 14 * lane
      pts~appendAll(.array~of(s~x + s~w / 2, s~y, laneX, s~y, laneX, t~y, t~x + t~w / 2, t~y))
      right = max(right, laneX)
    end
    else do
      pts~appendAll(.array~of(s~x, s~y + s~h / 2))
      do wp over ways[e]
        pts~appendAll(.array~of(wp~x, wp~y - wp~h / 2, wp~x, wp~y + wp~h / 2))
      end
      pts~appendAll(.array~of(t~x, t~y - t~h / 2))
    end
    e~points = pts
  end
  width = right + margin + 10
  height = bottom + margin

::method turn                        -- top down into left to right: x and y change places
  expose width height
  use strict arg graph
  do n over graph~nodes
    t = n~x; n~x = n~y; n~y = t
    t = n~w; n~w = n~h; n~h = t
  end
  do e over graph~edges
    p = e~points
    do i = 1 to p~items by 2
      t = p[i]; p[i] = p[i + 1]; p[i + 1] = t
    end
    -- the ends were on a top and a bottom: put them on a left and a right
    s = e~from; d = e~to
    if \e~back & s \== d & p~items >= 4 then do
      p[1] = s~x + s~w / 2; p[2] = s~y
      p[p~items - 1] = d~x - d~w / 2; p[p~items] = d~y
    end
  end
  t = width; width = height; height = t

::class OodFlowKeyOrder               -- by key, then by place (a stable sort)
::method compare
  use strict arg a, b
  if a[1] < b[1] then return -1
  if a[1] > b[1] then return 1
  if a[2] < b[2] then return -1
  if a[2] > b[2] then return 1
  return 0

::requires "OodFlowModel.cls"
