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
  if node~boxed then return self~boxSize(node)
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
    when node~kind == "TRIGGER" then w = w + 24
    when node~kind == "START" | node~kind == "END" then w = w + 10
    otherwise nop
  end
  return w~format(, 0) h~format(, 0)

/* (v0.4) A node of rows: a title band, then a line a row in three columns
   (marks, name, type), with a gap where a class's attributes end and its
   methods begin.  Sets the node's titleH and cols and each row's offset. */
::method boxSize
  use strict arg node
  tw = 0; th = 0
  do l over node~text~makeArray("0a"x)
    parse value self~lineSize(l) with lw lh .
    tw = max(tw, lw); th = th + lh
  end
  if th == 0 then parse value self~lineSize(" ") with . th .
  titleH = th + 10
  mw = 0; nw = 0; yw = 0
  parse value self~lineSize("Xg") with . rowH .
  rowH = rowH + 3
  y = titleH + 3
  last = ""
  do r over node~rows
    c = r~columns
    if c[1] \== "" then mw = max(mw, word(self~lineSize(c[1]), 1))
    nw = max(nw, word(self~lineSize(c[2]), 1))
    if c[3] \== "" then yw = max(yw, word(self~lineSize(c[3]), 1))
    if last \== "" & last \== r~kind then y = y + 6
    last = r~kind
    r~offset = y + rowH / 2
    y = y + rowH
  end
  node~titleH = titleH
  node~cols = mw nw yw
  inner = nw
  if mw > 0 then inner = inner + mw + 8
  if yw > 0 then inner = inner + yw + 14
  w = max(tw + 24, inner + 20, 80)
  h = y + 5
  if node~rows~items == 0 then h = titleH + 12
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
::attribute groupGap                 -- (v0.3) more room between ranks when there are groups
::attribute width get                -- of the whole chart, in chart units, after layout
::attribute height get
::method init
  expose gapX gapY margin width height
  gapX = 28
  gapY = 44
  self~groupGap = 0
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
  deep = 0                              -- (v0.3) groups need room above for their titles
  do g over graph~groups
    deep = max(deep, g~depth + 1)
  end
  self~groupGap = 0
  if deep > 0 then self~groupGap = 14 * deep + 6
  self~adjacency(graph, nodes)
  self~findBackEdges(graph, nodes)
  ranks = self~rankNodes(graph, nodes)
  ranks = self~addWaypoints(graph, ranks)
  self~orderRanks(graph, ranks)
  self~placeRanks(graph, ranks)
  self~clearGroups(graph, ranks)
  self~routeEdges(graph, ranks)
  if lr then self~turn(graph)
  self~orientEdges(graph)
  self~groupBoxes(graph)
  return self

/* (v0.4) The layout works on each edge's tail and head: its from and to,
   save for an edge that points up (a foreign key, a subclass to its
   superclass), whose to is placed above.  outs and ins hold each node's
   edges by tail and head. */
::method adjacency private
  expose outs ins
  use strict arg graph, nodes
  outs = .identityTable~new
  ins = .identityTable~new
  do n over nodes
    outs[n] = .array~new
    ins[n] = .array~new
  end
  do e over graph~edges
    outs[e~tail]~append(e)
    ins[e~head]~append(e)
  end
::method outs private
  expose outs
  use strict arg n
  return outs[n]
::method ins private
  expose ins
  use strict arg n
  return ins[n]

/* (v0.4) Edges were routed tail to head; one that points up is turned
   round, so its arrow is at its to.  Then an edge with a row at either end
   is routed again, side to side at the rows' heights. */
::method orientEdges
  expose width height
  use strict arg graph
  lane = 0
  do e over graph~edges
    if e~upward then do
      p = e~points
      q = .array~new
      do i = p~items - 1 to 1 by -2
        q~append(p[i]); q~append(p[i + 1])
      end
      e~points = q
    end
    if e~fromRow \== .nil | e~toRow \== .nil then do
      lane = lane + 1
      self~class~rowRoute(e, lane, graph)
    end
  end
  minX = 1e9; maxX = 0; maxY = 0        -- a lane may lie left of the margin or right of the chart
  do e over graph~edges
    p = e~points
    do i = 1 to p~items by 2
      minX = min(minX, p[i]); maxX = max(maxX, p[i]); maxY = max(maxY, p[i + 1])
    end
  end
  if minX < 6 then do
    d = 6 - minX
    do n over graph~nodes
      n~x = n~x + d
    end
    do e over graph~edges
      p = e~points
      do i = 1 to p~items by 2
        p[i] = p[i] + d
      end
    end
    width = width + d
    maxX = maxX + d
  end
  width = max(width, maxX + 10)
  height = max(height, maxY + 10)

/* An edge from a row to a row: out of the side that faces the other node,
   at the row's height, along, and in at the other's side.  Two nodes one
   above the other: round their right sides, or their left when that is
   nearer, each edge in a lane of its own, the lane moved past any other
   node it would cross. */
::method rowRoute class
  use strict arg e, lane = 0, graph = .nil
  s = e~from
  t = e~to
  sy = s~y
  if e~fromRow \== .nil then sy = s~y - s~h / 2 + e~fromRow~offset
  ty = t~y
  if e~toRow \== .nil then ty = t~y - t~h / 2 + e~toRow~offset
  sl = s~x - s~w / 2; sr = s~x + s~w / 2
  tl = t~x - t~w / 2; tr = t~x + t~w / 2
  select
    when s \== t & sr + 24 <= tl then do
      mid = (sr + tl) / 2 + (lane // 3 - 1) * 4
      e~points = .array~of(sr, sy, mid, sy, mid, ty, tl, ty)
    end
    when s \== t & tr + 24 <= sl then do
      mid = (tr + sl) / 2 + (lane // 3 - 1) * 4
      e~points = .array~of(sl, sy, mid, sy, mid, ty, tr, ty)
    end
    otherwise do
      off = 14 + 7 * (lane // 6)
      rx = self~clearLane(graph, max(sr, tr) + off, sy, ty, s, t, 1)
      lx = self~clearLane(graph, min(sl, tl) - off, sy, ty, s, t, -1)
      if rx - max(sr, tr) <= min(sl, tl) - lx then e~points = .array~of(sr, sy, rx, sy, rx, ty, tr, ty)
      else e~points = .array~of(sl, sy, lx, sy, lx, ty, tl, ty)
    end
  end

::method clearLane class private     -- x moved (by side, 1 right, -1 left) past every other node a lane there would cross
  use strict arg graph, x, y1, y2, s, t, side
  if graph == .nil then return x
  lo = min(y1, y2) - 2; hi = max(y1, y2) + 2
  do 20
    moved = .false
    do n over graph~nodes
      if n == s | n == t then iterate
      if n~y + n~h / 2 < lo | n~y - n~h / 2 > hi then iterate
      if x > n~x - n~w / 2 - 6 & x < n~x + n~w / 2 + 6 then do
        if side > 0 then x = n~x + n~w / 2 + 10
        else x = n~x - n~w / 2 - 10
        moved = .true
      end
    end
    if \moved then leave
  end
  return x

/* (v0.3) Each group's box: round its nodes and the groups inside it, 10
   apart, with 14 above for the title.  Inner groups first. */
::method groupBoxes
  expose width height
  use strict arg graph, final = .true
  list = graph~groups
  if list~items == 0 then return
  byDepth = .array~new
  do g over list
    byDepth~append(.array~of(-g~depth, byDepth~items + 1, g))
  end
  byDepth~sortWith(.OodFlowKeyOrder~new)
  do item over byDepth
    g = item[3]
    x1 = 1e9; y1 = 1e9; x2 = -1e9; y2 = -1e9
    do n over graph~membersOf(g)
      x1 = min(x1, n~x - n~w / 2); y1 = min(y1, n~y - n~h / 2)
      x2 = max(x2, n~x + n~w / 2); y2 = max(y2, n~y + n~h / 2)
    end
    do inner over list
      if inner~parent \== g then iterate
      x1 = min(x1, inner~x1); y1 = min(y1, inner~y1)
      x2 = max(x2, inner~x2); y2 = max(y2, inner~y2)
    end
    if x1 > x2 then do                   -- an empty group: nothing to put round
      g~x1 = 0; g~y1 = 0; g~x2 = 0; g~y2 = 0
      iterate
    end
    g~x1 = x1 - 10; g~y1 = y1 - 24; g~x2 = x2 + 10; g~y2 = y2 + 10
    if final then do
      width = max(width, g~x2 + 10)
      height = max(height, g~y2 + 10)
    end
  end
  if \final then return
  shiftX = 0; shiftY = 0                 -- a box may now start left of or above the margin
  do g over list
    shiftX = max(shiftX, 6 - g~x1)
    shiftY = max(shiftY, 6 - g~y1)
  end
  if shiftX > 0 | shiftY > 0 then do
    do n over graph~nodes
      n~x = n~x + shiftX; n~y = n~y + shiftY
    end
    do e over graph~edges
      p = e~points
      do i = 1 to p~items by 2
        p[i] = p[i] + shiftX; p[i + 1] = p[i + 1] + shiftY
      end
    end
    do g over list
      g~x1 = g~x1 + shiftX; g~x2 = g~x2 + shiftX; g~y1 = g~y1 + shiftY; g~y2 = g~y2 + shiftY
    end
    width = width + shiftX; height = height + shiftY
  end

/* 1: a depth-first walk; an edge to a node on the walk's path is a back edge */
::method findBackEdges
  expose discovered
  use strict arg graph, nodes
  colour = .identityTable~new          -- absent: not seen; 1: on the path; 2: done
  discovered = .identityTable~new      -- node -> the order it was first reached
  count = 0
  do e over graph~edges              -- (v0.4) what a step reads and writes does not place it: routed as a back edge
    e~back = (e~relation == "READS" | e~relation == "WRITES")
  end
  roots = .array~new
  do n over nodes
    if n~kind == "START" then roots~append(n)
  end
  do n over nodes
    if self~ins(n)~items == 0 then if roots~index(n) == .nil then roots~append(n)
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
    stack~append(.array~of(root, self~outs(root), 1))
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
      if e~back then iterate
      t = e~head
      if \colour~hasIndex(t) then do
        colour[t] = 1
        count = count + 1
        discovered[t] = count
        stack~append(.array~of(t, self~outs(t), 1))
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
    if \e~back then if e~tail \== e~head then indeg[e~head] = indeg[e~head] + 1
  end
  queue = .queue~new
  do n over nodes
    if indeg[n] == 0 then queue~queue(n)
  end
  do while queue~items > 0
    n = queue~pull
    do e over self~outs(n)
      if e~back | e~head == n then iterate
      t = e~head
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
    a = e~tail~rank
    b = e~head~rank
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
      if i == 1 then out~append(e~tail); else out~append(list[i - 1])
    end
    else do
      if i == list~items then out~append(e~head); else out~append(list[i + 1])
    end
    return out
  end
  if side == "UP" then do
    do e over self~ins(item)
      if e~back then iterate
      list = ways[e]
      if list~items > 0 then out~append(list[list~items]); else if e~tail~rank == item~rank - 1 then out~append(e~tail)
    end
  end
  else do
    do e over self~outs(item)
      if e~back then iterate
      list = ways[e]
      if list~items > 0 then out~append(list[1]); else if e~head~rank == item~rank + 1 then out~append(e~head)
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
  self~clusterKeys(keys)
  keys~sortWith(.OodFlowKeyOrder~new)
  do i = 1 to keys~items
    rank[i] = keys[i][3]
    rank[i]~order = i
  end

/* (v0.3) The nodes of a group stay together in a rank: each item is sorted
   first by the mean key of its outermost group's items in the rank, then by
   that of the next group in, and so on, and last by its own key. */
::method clusterKeys
  use strict arg keys
  deep = 0
  chains = .array~new
  do key over keys
    item = key[3]
    if item~isA(.OodFlowNode) then c = item~groups; else c = .array~new
    chains~append(c)
    deep = max(deep, c~items)
  end
  if deep == 0 then return
  sums = .identityTable~new
  counts = .identityTable~new
  do i = 1 to keys~items
    do g over chains[i]
      if \sums~hasIndex(g) then do
        sums[g] = 0; counts[g] = 0
      end
      sums[g] = sums[g] + keys[i][1]
      counts[g] = counts[g] + 1
    end
  end
  do i = 1 to keys~items
    k = keys[i][1]
    c = chains[i]
    lead = .array~new
    do level = 1 to deep
      if level <= c~items then lead~append(sums[c[level]] / counts[c[level]])
      else lead~append(k)
    end
    keys[i] = .array~of(lead, keys[i][2], keys[i][3], k)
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
    y = y + tall + gapY + self~groupGap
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
  gaps = .array~new                     -- (v0.3) gaps[i]: between item i-1 and item i; wider across group boxes
  do i = 2 to r~items
    gaps[i] = gapX + 12 * self~boxesBetween(r[i - 1], r[i])
  end
  do i = 2 to r~items
    least = a[i - 1] + r[i - 1]~w / 2 + gaps[i] + r[i]~w / 2
    if a[i] < least then a[i] = least
  end
  do i = r~items - 1 to 1 by -1
    most = b[i + 1] - r[i + 1]~w / 2 - gaps[i + 1] - r[i]~w / 2
    if b[i] > most then b[i] = most
  end
  do i = 1 to r~items
    r[i]~x = (a[i] + b[i]) / 2
  end
  do i = 2 to r~items                  -- the mean can bring two too close again: push right
    least = r[i - 1]~x + r[i - 1]~w / 2 + gaps[i] + r[i]~w / 2
    if r[i]~x < least then r[i]~x = least
  end

/* (v0.3) A node that is not in a group but lies in its box is moved out
   sideways, with the items beyond it in its rank; a few passes, as each
   move can change the boxes. */
::method clearGroups
  use strict arg graph, ranks
  if graph~groups~items == 0 then return
  do pass = 1 to 8
    self~groupBoxes(graph, .false)
    moved = .false
    do r over ranks
      do i = 1 to r~items
        n = r[i]
        if \n~isA(.OodFlowNode) then iterate
        chain = n~groups
        do g over graph~groups
          if g~x2 <= g~x1 | chain~index(g) \== .nil then iterate
          if n~y + n~h / 2 <= g~y1 | n~y - n~h / 2 >= g~y2 then iterate
          if n~x + n~w / 2 <= g~x1 - 8 | n~x - n~w / 2 >= g~x2 + 8 then iterate
          if n~x >= (g~x1 + g~x2) / 2 then do
            d = g~x2 + 8 - (n~x - n~w / 2)
            do j = i to r~items
              r[j]~x = r[j]~x + d
            end
          end
          else do
            d = (n~x + n~w / 2) - (g~x1 - 8)
            do j = 1 to i
              r[j]~x = r[j]~x - d
            end
          end
          moved = .true
        end
      end
    end
    if \moved then leave
  end

::method boxesBetween                 -- how many group box sides lie between two neighbours in a rank
  use strict arg a, b
  ca = .array~new; cb = .array~new
  if a~isA(.OodFlowNode) then ca = a~groups
  if b~isA(.OodFlowNode) then cb = b~groups
  shared = 0
  do i = 1 to min(ca~items, cb~items)
    if ca[i] \== cb[i] then leave
    shared = i
  end
  return (ca~items - shared) + (cb~items - shared)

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
  lane = 0                              -- back edges each get their own lane on the right (or left)
  needShift = 0
  do e over graph~edges
    s = e~tail
    t = e~head
    pts = .array~new
    if s == t then do                   -- a loop to itself: round its right side
      x1 = s~x + s~w / 2
      pts~appendAll(.array~of(x1, s~y - s~h / 4, x1 + 16, s~y - s~h / 4, x1 + 16, s~y + s~h / 4, x1, s~y + s~h / 4))
    end
    else if e~back then do
      lane = lane + 1
      lo = min(s~rank, t~rank); hi = max(s~rank, t~rank)
      edgeX = 0
      leftX = 1e9
      do ri = lo + 1 to hi + 1
        do item over ranks[ri]
          if item~isA(.OodFlowNode) then do
            edgeX = max(edgeX, item~x + item~w / 2)
            leftX = min(leftX, item~x - item~w / 2)
          end
        end
      end
      -- (v0.4) round the left when a node beside either end is in the way on the right, and none on the left
      if self~blocked(ranks, s, 1) | self~blocked(ranks, t, 1) then useLeft = \(self~blocked(ranks, s, -1) | self~blocked(ranks, t, -1))
      else useLeft = .false
      if useLeft then do
        laneX = leftX - 14 * lane
        pts~appendAll(.array~of(s~x - s~w / 2, s~y, laneX, s~y, laneX, t~y, t~x - t~w / 2, t~y))
        shiftLeft = max(0, margin - laneX + 4)
        if shiftLeft > 0 then needShift = max(needShift, shiftLeft)
      end
      else do
        laneX = edgeX + 14 * lane
        pts~appendAll(.array~of(s~x + s~w / 2, s~y, laneX, s~y, laneX, t~y, t~x + t~w / 2, t~y))
        right = max(right, laneX)
      end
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
  if needShift > 0 then do              -- (v0.4) a lane on the left went past the margin: everything moves right
    do r over ranks
      do item over r
        item~x = item~x + needShift
      end
    end
    do e over graph~edges
      p = e~points
      do i = 1 to p~items by 2
        p[i] = p[i] + needShift
      end
    end
    right = right + needShift
  end
  width = right + margin + 10
  height = bottom + margin

::method blocked private              -- is there a node beside n in its rank, on the side (1 right, -1 left)?
  use strict arg ranks, n, side
  do item over ranks[n~rank + 1]
    if item == n | \item~isA(.OodFlowNode) then iterate
    if side > 0 & item~x > n~x then return .true
    if side < 0 & item~x < n~x then return .true
  end
  return .false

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
    s = e~tail; d = e~head
    if \e~back & s \== d & p~items >= 4 then do
      p[1] = s~x + s~w / 2; p[2] = s~y
      p[p~items - 1] = d~x - d~w / 2; p[p~items] = d~y
    end
  end
  t = width; width = height; height = t

::class OodFlowKeyOrder               -- by key (a number, or an array of numbers in turn), then by place: a stable sort
::method compare
  use strict arg a, b
  if a[1]~isA(.Array) then do
    do i = 1 to a[1]~items
      if a[1][i] < b[1][i] then return -1
      if a[1][i] > b[1][i] then return 1
    end
    if a[4] < b[4] then return -1
    if a[4] > b[4] then return 1
  end
  else do
    if a[1] < b[1] then return -1
    if a[1] > b[1] then return 1
  end
  if a[2] < b[2] then return -1
  if a[2] > b[2] then return 1
  return 0

::requires "OodFlowModel.cls"
