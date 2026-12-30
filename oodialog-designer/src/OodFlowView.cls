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

/* OodFlowView.cls -- how a flow chart looks and what a click on it does:
   the style (colours by kind, state, tier), the view (zoom, pan, hit test,
   painting through any object with ooDialog's drawing calls), and the
   inspectors (plug-ins asked what a click and the pop-up menu do).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   This program and the accompanying materials are made available under the
   terms of the Common Public License v1.0 (file LICENSE), the licence of
   ooDialog itself. A copy is also at https://www.oorexx.org/license.html

   Nothing in this file needs ooDialog: the view draws through the window
   object it is given (getDC, createPen, createBrush, objectToDC, drawLine,
   rectangle, drawPie, createFontEx, fontToDC, fontColor, transparentText,
   writeDirect, getTextExtent, deleteObject), so a test can give it a
   recorder instead.

   Colours are COLORREFs (red + green * 256 + blue * 65536).  Values under 20
   are read by ooDialog as palette indexes, so the style keeps clear of them.
*/

::class OodFlowStyle public
::method rgb class
  use strict arg r, g, b
  return r + g * 256 + b * 65536
::method rgb
  forward to (self~class)
::method background
  return self~rgb(250, 250, 248)
::method fillOf                      -- the node's fill: its own, else by state, else by kind
  use strict arg node
  if node~fill \== .nil then return node~fill
  select
    when node~state == "PAUSED" then return self~rgb(255, 150, 60)
    when node~state == "CURRENT" then return self~rgb(255, 210, 80)
    when node~state == "VISITED" then return self~rgb(205, 235, 205)
    when node~state == "FAILED" then return self~rgb(250, 185, 185)
    otherwise nop
  end
  select
    when node~kind == "START" | node~kind == "END" then return self~rgb(214, 236, 214)
    when node~kind == "DECISION" then return self~rgb(255, 244, 200)
    when node~kind == "IO" then return self~rgb(220, 232, 252)
    when node~kind == "SUB" then return self~rgb(236, 226, 250)
    when node~kind == "NOTE" then return self~rgb(255, 255, 222)
    when node~kind == "TRIGGER" then return self~rgb(255, 228, 200)
    otherwise return self~rgb(255, 255, 255)
  end
::method borderOf                    -- "width colour"
  use strict arg node, selected
  if selected then return 3 self~rgb(40, 90, 210)
  if node~state == "PAUSED" then return 3 self~rgb(200, 70, 0)
  if node~state == "CURRENT" then return 2 self~rgb(190, 120, 0)
  return 1 self~rgb(70, 70, 70)
::method textColour
  use strict arg node
  return self~rgb(25, 25, 25)
::method headerFill                  -- (v0.4) the title band of a table or a class
  use strict arg node
  if node~kind == "CLASS" then return self~rgb(226, 232, 250)
  return self~rgb(220, 238, 226)
::method rowFill                     -- (v0.4) a row's band by its state, or .nil
  use strict arg row
  select
    when row~state == "WRITTEN" then return self~rgb(250, 196, 170)
    when row~state == "READ" then return self~rgb(196, 230, 250)
    when row~state == "CURRENT" then return self~rgb(255, 210, 80)
    when row~state == "VISITED" then return self~rgb(205, 235, 205)
    otherwise return .nil
  end
::method markColour                  -- (v0.4) the marks column: keys and visibility
  return self~rgb(150, 90, 20)
::method typeColour
  return self~rgb(90, 90, 110)
::method edgeOf                      -- "width colour" of an edge
  use strict arg edge
  colour = self~rgb(70, 70, 70)
  select
    when edge~relation == "READS" then colour = self~rgb(40, 130, 200)
    when edge~relation == "WRITES" then colour = self~rgb(205, 80, 40)
    when edge~relation == "FIRES" then colour = self~rgb(215, 120, 20)
    when edge~relation == "FK" | edge~relation == "ER" then colour = self~rgb(60, 110, 80)
    when edge~relation == "CALLS" | edge~relation == "USES" then colour = self~rgb(120, 120, 150)
    otherwise nop
  end
  if edge~tier == "TESTED" then colour = self~rgb(30, 30, 30)
  if edge~tier == "PRIOR" then colour = self~rgb(140, 140, 140)
  if edge~tier == "NONE" then colour = self~rgb(195, 195, 195)
  if edge~state == "TAKEN" then colour = self~rgb(200, 120, 0)
  width = 1
  if edge~weight \== .nil then width = 1 + (edge~weight * 4)~format(, 0)
  if edge~state == "TAKEN" then width = max(width, 3)
  return width colour
::method labelColour
  return self~rgb(60, 60, 120)
::method groupFill                   -- (v0.3) a group's box: a little darker the deeper it is
  use strict arg group
  d = min(group~depth, 3) * 8
  return self~rgb(242 - d, 245 - d, 252 - d)
::method groupBorder
  return self~rgb(150, 160, 195)
::method breakpointColour
  return self~rgb(210, 30, 30)
::method fontName
  return "Arial"
::method fontSize                    -- in points, at scale 1
  return 9

/* An inspector is asked, in turn, what a click and the pop-up menu do.
   Subclass it: answer .true from clicked to say the click is dealt with;
   menuItems answers an array of "command label" strings ("-" for a line
   between); perform does a command.  The view keeps a list of inspectors;
   the first in the list is asked first. */
::class OodFlowInspector public
::method clicked
  use strict arg chart, node, x, y
  return .false
::method menuItems
  use strict arg chart, node
  return .array~new
::method perform
  use strict arg chart, node, command
  return .false
::method clickedEdge                 -- (v0.2) a click on an edge; .true: dealt with
  use strict arg chart, edge, x, y
  return .false
::method edgeMenuItems               -- (v0.2) the menu over an edge
  use strict arg chart, edge
  return .array~new
::method performOnEdge
  use strict arg chart, edge, command
  return .false

/* The inspector every chart has: breakpoints, states, places, Continue, Fit. */
::class OodFlowBreakInspector public subclass OodFlowInspector
::method clicked
  use strict arg chart, node, x, y
  chart~select(node)
  return .true
::method menuItems
  use strict arg chart, node
  items = .array~new
  if chart~pausedAt \== .nil then do
    items~append("continue Continue")
    items~append("step Step to the next node")              -- (v0.5)
  end
  if node \== .nil then do
    if node~breakpoint then items~append("break Remove breakpoint")
    else items~append("break Set breakpoint")
    items~append("-")
    items~append("state.CURRENT Mark as current")
    items~append("state.VISITED Mark as visited")
    items~append("state.FAILED Mark as failed")
    items~append("state. Clear the mark")
    if node~pinned then items~append("unpin Let the layout place it")
    r = chart~view~selectedRow                        -- (v0.5) a method row: watch it run
    if r \== .nil then if r~kind == "METHOD" & r~hasBody & r~data~isA(.Method) then items~append("watch Watch" r~name "run (objects made from now on)")
    items~append("-")
  end
  if chart~watching then items~append("unwatch Stop watching" chart~tracer~row~ref)
  items~append("clearAll Clear all marks")
  if chart~canUndo then items~append("undo Undo the last move")
  items~append("relayout Lay out again (forget places set by hand)")
  items~append("fit Fit to the window")
  return items
::method perform
  use strict arg chart, node, command
  select
    when command == "continue" then chart~resume
    when command == "step" then chart~stepOn
    when command == "watch" then do
      r = chart~view~selectedRow
      if r \== .nil then chart~watch(r)
    end
    when command == "unwatch" then chart~unwatch
    when command == "break" & node \== .nil then node~toggleBreakpoint
    when command~left(6) == "state." & node \== .nil then node~setState(command~substr(7))
    when command == "clearAll" then chart~graph~clearStates
    when command == "fit" then chart~fit
    when command == "unpin" & node \== .nil then node~unpin
    when command == "undo" then chart~undoMove
    when command == "relayout" then do
      chart~graph~unpinAll
      chart~fit
    end
    otherwise return .false
  end
  chart~redraw
  return .true
::method clickedEdge
  use strict arg chart, edge, x, y
  chart~selectEdge(edge)
  return .true
::method edgeMenuItems
  use strict arg chart, edge
  items = .array~new
  if chart~pausedAt \== .nil then items~append("continue Continue")
  items~append("edge.TAKEN Mark as taken")
  items~append("edge. Clear the mark")
  return items
::method performOnEdge
  use strict arg chart, edge, command
  select
    when command == "continue" then chart~resume
    when command~left(5) == "edge." then do
      edge~state = command~substr(6)
      chart~graph~touch
    end
    otherwise return .false
  end
  chart~redraw
  return .true

/* The view: a graph laid out and drawn at a scale and an offset. */
::class OodFlowView public
::attribute graph
::attribute style
::attribute layout
::attribute scale get
::attribute ox get                   -- where the chart's 0 0 is, in pixels of the window
::attribute oy get
::attribute selected                 -- a node, or .nil
::attribute selectedEdge             -- an edge, or .nil
::attribute selectedRow              -- (v0.4) a row of the selected node, or .nil
::attribute crumb                    -- (v0.4) the way down to an opened body ("" at the top): drawn in a band at the top
::attribute laidOut                  -- the graph's version when it was laid out
::method init
  expose graph style layout scale ox oy selected selectedEdge laidOut fonts
  use strict arg graph, style = (.OodFlowStyle~new)
  layout = .OodFlowLayout~new
  scale = 1
  ox = 0
  oy = 0
  selected = .nil
  selectedEdge = .nil
  self~selectedRow = .nil
  self~crumb = ""
  laidOut = -1
  fonts = .directory~new

::method relayout                    -- lay the graph out again, sizes measured by the measurer given
  expose graph layout laidOut
  use strict arg measure = (.OodFlowMeasure~new)
  layout~layout(graph, measure)
  self~applyPins
  laidOut = graph~structure

/* Places set by hand (v0.2).  A pinned node goes back to its place after a
   layout, and every edge that touches a pinned node runs straight between
   the two nodes' nearest sides. */
::method applyPins private
  expose graph
  any = .false
  do n over graph~nodes
    if \n~pinned then iterate
    n~x = n~pinX
    n~y = n~pinY
    any = .true
  end
  if \any then return
  do e over graph~edges
    if e~from~pinned | e~to~pinned then self~reroute(e)
  end
::method moveNode                    -- by dx dy pixels; the node is pinned there
  expose graph scale
  use strict arg node, dx, dy
  node~pinAt(node~x + dx / scale, node~y + dy / scale)
  do e over graph~edges
    if e~from == node | e~to == node then self~reroute(e)
  end
::method placeNode                   -- (v0.3) at x y in chart units, pinned there (undo uses it)
  expose graph
  use strict arg node, cx, cy
  node~pinAt(cx, cy)
  do e over graph~edges
    if e~from == node | e~to == node then self~reroute(e)
  end
::method reroute                     -- an edge straight between its nodes' nearest sides
  use strict arg e
  if e~fromRow \== .nil | e~toRow \== .nil then do      -- (v0.4) side to side at its rows
    .OodFlowLayout~rowRoute(e, 0, self~graph)
    return
  end
  s = e~from
  t = e~to
  if s == t then do
    x1 = s~x + s~w / 2
    e~points = .array~of(x1, s~y - s~h / 4, x1 + 16, s~y - s~h / 4, x1 + 16, s~y + s~h / 4, x1, s~y + s~h / 4)
    return
  end
  dx = t~x - s~x
  dy = t~y - s~y
  if abs(dy) * (s~w + t~w) >= abs(dx) * (s~h + t~h) then do     -- more above or below than beside
    sy = sign(dy)
    e~points = .array~of(s~x, s~y + sy * s~h / 2, t~x, t~y - sy * t~h / 2)
  end
  else do
    sx = sign(dx)
    e~points = .array~of(s~x + sx * s~w / 2, s~y, t~x - sx * t~w / 2, t~y)
  end

::method edgeAt                      -- the edge within 5 pixels of a point, or .nil (the nearest)
  expose graph scale ox oy
  use strict arg px, py
  best = .nil
  bestD = 5.0001
  do e over graph~edges
    p = e~points
    do i = 1 to p~items - 3 by 2
      d = self~segmentDistance(px, py, p[i] * scale + ox, p[i + 1] * scale + oy, p[i + 2] * scale + ox, p[i + 3] * scale + oy)
      if d < bestD then do
        bestD = d
        best = e
      end
    end
  end
  return best
::method segmentDistance private
  use strict arg px, py, x1, y1, x2, y2
  dx = x2 - x1
  dy = y2 - y1
  len2 = dx * dx + dy * dy
  t = 0
  if len2 > 0 then t = max(0, min(1, ((px - x1) * dx + (py - y1) * dy) / len2))
  cx = x1 + t * dx - px
  cy = y1 + t * dy - py
  return .OodFlowMaths~sqrt(cx * cx + cy * cy)
::method needsLayout
  expose graph laidOut
  return laidOut \== graph~structure

::method fit                         -- the whole chart in a window of w x h pixels
  expose graph layout scale ox oy
  use strict arg w, h
  if layout~width <= 0 | layout~height <= 0 then return
  /* (v0.6.1) a label may reach past the chart's left or right side: room for it, 7 to a character */
  left = 0; right = layout~width
  do e over graph~edges
    p = e~points
    if e~label == "" | p~items < 4 then iterate
    lx = p[1] + (p[3] - p[1]) * 0.62
    if p[3] - p[1] < -1 then left = min(left, lx - 9 - 7 * e~label~length)
    else right = max(right, lx + 9 + 7 * e~label~length)
  end
  wide = right - left
  top = 0
  if self~crumb \== "" then top = 22     -- (v0.5) below the band of an opened body
  scale = min(w / wide, (h - top) / layout~height, 1.6)
  scale = max(scale, 0.2)
  ox = (w - wide * scale) / 2 - left * scale
  oy = (h - top - layout~height * scale) / 2
  if oy > 8 then oy = 8 + (oy - 8) / 4    -- (a short chart sits near the top)
  oy = oy + top
::method zoomAt                      -- by a factor, keeping the chart's point under px py where it is
  expose scale ox oy
  use strict arg px, py, factor
  cx = (px - ox) / scale
  cy = (py - oy) / scale
  scale = max(0.2, min(4, scale * factor))
  ox = px - cx * scale
  oy = py - cy * scale
::method restore                     -- (v0.4) a scale and offset kept from before
  expose scale ox oy
  use strict arg scale, ox, oy
::method pan
  expose ox oy
  use strict arg dx, dy
  ox = ox + dx
  oy = oy + dy
::method toChart                     -- "x y" in chart units of a point in pixels
  expose scale ox oy
  use strict arg px, py
  return (px - ox) / scale (py - oy) / scale
::method rowAt                       -- (v0.4) the row under a point in pixels, or .nil
  use strict arg px, py
  n = self~nodeAt(px, py)
  if n == .nil then return .nil
  parse value self~toChart(px, py) with cx cy
  top = n~y - n~h / 2
  best = .nil
  bestD = 1e9
  do r over n~rows
    d = abs(cy - (top + r~offset))
    if d < bestD then do
      bestD = d
      best = r
    end
  end
  if best == .nil then return .nil
  if cy < top + n~titleH then return .nil     -- the title band
  return best
::method nodeAt                      -- the node under a point in pixels, or .nil
  expose graph
  use strict arg px, py
  parse value self~toChart(px, py) with cx cy
  nodes = graph~nodes
  do i = nodes~items to 1 by -1
    if nodes[i]~contains(cx, cy) then return nodes[i]
  end
  return .nil

/* Painting.  win: an object with ooDialog's drawing calls; dc: its DC;
   w h: the window's size in pixels. */
::method paint
  expose graph style scale ox oy selected
  use strict arg win, dc, w, h
  pen = .OodFlowPens~new(win, dc)
  pen~fill(0, 0, w, h, style~background)
  font = self~fontFor(win, scale)
  oldFont = win~fontToDC(dc, font)
  win~transparentText(dc)
  do g over graph~groups                -- (v0.3) the groups' boxes, outer ones first, under the edges and nodes
    self~paintGroup(win, dc, pen, g)
  end
  do e over graph~edges
    self~paintEdge(win, dc, pen, e)
  end
  do n over graph~nodes
    self~paintNode(win, dc, pen, n, n == selected)
  end
  if self~crumb \== "" then do          -- (v0.4) the band: back, and the way down
    pen~fill(0, 0, w, 20, style~rgb(232, 236, 246))
    pen~pen(1, style~groupBorder)
    win~drawLine(dc, 0, 20, w, 20)
    win~fontToDC(dc, self~fontFor(win, 1))   -- (the band's text does not zoom)
    win~fontColor(style~rgb(40, 60, 140), dc)
    win~writeDirect(dc, 6, 3, "< Back    " || self~crumb)
  end
  win~fontToDC(dc, oldFont)
  pen~release

/* (v0.6) A line cut to fit a width in pixels, ending "..."; "" when not even
   that fits.  The font does not shrink below 5 pixels, so a chart zoomed far
   out has text wider than its boxes: cut, it stays inside them. */
::method fitText private
  use strict arg win, dc, text, maxW
  if maxW <= 0 then return ""
  w = win~getTextExtent(dc, text)~width
  if w <= maxW then return text
  dots = win~getTextExtent(dc, "...")~width
  if dots > maxW then return ""
  n = max(0, text~length * (maxW - dots) / w) % 1  -- (a first guess from the widths; then shorter until it fits)
  do while n > 0
    t = text~left(n)~strip("T") || "..."
    if win~getTextExtent(dc, t)~width <= maxW then return t
    n = n - 1
  end
  return "..."

::method fontFor private             -- one font per size, kept
  expose style fonts
  use strict arg win, scale
  size = max(5, (style~fontSize * scale)~format(, 0))
  if \fonts~hasIndex(size) then fonts[size] = win~createFontEx(style~fontName, size)
  return fonts[size]

::method px private                  -- a chart x as a pixel
  expose scale ox
  use strict arg x
  return (x * scale + ox)~format(, 0)
::method py private
  expose scale oy
  use strict arg y
  return (y * scale + oy)~format(, 0)

::method paintGroup private
  expose style
  use strict arg win, dc, pen, g
  if g~x2 <= g~x1 then return
  pen~brush(style~groupFill(g))
  pen~pen(1, style~groupBorder)
  win~rectangle(dc, self~px(g~x1), self~py(g~y1), self~px(g~x2), self~py(g~y2), "FILL")
  win~fontColor(style~labelColour, dc)
  win~writeDirect(dc, self~px(g~x1 + 6), self~py(g~y1 + 4), g~title~changeStr("0a"x, " "))

::method paintEdge private
  expose style scale
  use strict arg win, dc, pen, e
  p = e~points
  if p~items < 4 then return
  parse value style~edgeOf(e) with width colour
  if e == self~selectedEdge then do       -- the selected edge: blue, a little thicker
    width = width + 1
    colour = style~rgb(40, 90, 210)
  end
  width = max(1, (width * min(scale, 1.5))~format(, 0))
  pen~pen(width, colour)
  do i = 1 to p~items - 3 by 2
    win~drawLine(dc, self~px(p[i]), self~py(p[i + 1]), self~px(p[i + 2]), self~py(p[i + 3]))
  end
  -- the arrowhead, on the last segment
  x1 = p[p~items - 3]; y1 = p[p~items - 2]; x2 = p[p~items - 1]; y2 = p[p~items]
  dx = x2 - x1; dy = y2 - y1
  len = .OodFlowMaths~sqrt(dx * dx + dy * dy)
  if e~relation == "FK" | e~relation == "ER" then do       -- (v0.4) crow's feet, not an arrow
    self~erEnds(win, dc, pen, e, width, colour)
    len = 0
  end
  if (e~relation == "INHERITS" | e~relation == "REALIZES") & len > 0 then do   -- a hollow triangle
    ux = dx / len; uy = dy / len
    size = 11
    ax = x2 - ux * size; ay = y2 - uy * size
    nx = -uy * size * 0.55; ny = ux * size * 0.55
    self~polygon(win, dc, pen, .array~of(x2, y2, ax + nx, ay + ny, ax - nx, ay - ny), style~rgb(255, 255, 255), 1, colour)
    len = 0
  end
  if (e~relation == "HAS") & len > 0 then do                 -- a diamond at the start
    fx = p[3] - p[1]; fy = p[4] - p[2]
    fl = .OodFlowMaths~sqrt(fx * fx + fy * fy)
    if fl > 0 then do
      ux = fx / fl; uy = fy / fl
      k = 7
      self~polygon(win, dc, pen, .array~of(p[1], p[2], p[1] + ux * k + -uy * k * 0.5, p[2] + uy * k + ux * k * 0.5, p[1] + ux * 2 * k, p[2] + uy * 2 * k, p[1] + ux * k - -uy * k * 0.5, p[2] + uy * k - ux * k * 0.5), colour, 1, colour)
    end
  end
  if len > 0 then do
    ux = dx / len; uy = dy / len
    size = 8
    ax = x2 - ux * size; ay = y2 - uy * size
    nx = -uy * size * 0.45; ny = ux * size * 0.45
    pen~pen(max(1, width), colour)
    win~drawLine(dc, self~px(x2), self~py(y2), self~px(ax + nx), self~py(ay + ny))
    win~drawLine(dc, self~px(x2), self~py(y2), self~px(ax - nx), self~py(ay - ny))
    win~drawLine(dc, self~px(ax + nx), self~py(ay + ny), self~px(ax - nx), self~py(ay - ny))
  end
  /* The label: 0.62 along the first segment, on its outer side: to the left of a segment that
     goes left, else to the right.  (v0.6.1; at the middle, always to the right, the labels of
     two edges out of one decision ran into each other.  Found, and the placement worked out, by
     Claude (Opus 5.6) in the designer chat, for its OodFlowSvg.) */
  if e~label \== "" then do
    lx = self~px(p[1] + (p[3] - p[1]) * 0.62)
    ly = self~py(p[2] + (p[4] - p[2]) * 0.62 - 6)
    if p[3] - p[1] < -1 then lx = lx - 5 - win~getTextExtent(dc, e~label)~width
    else lx = lx + 5
    if abs(p[4] - p[2]) * 4 < abs(p[3] - p[1]) then     -- a level segment: the label stands on it, not across it
      ly = self~py(p[2] + (p[4] - p[2]) * 0.62) - 2 - win~getTextExtent(dc, e~label)~height
    win~fontColor(style~labelColour, dc)
    win~writeDirect(dc, lx~trunc, ly~trunc, e~label)
  end

/* (v0.4) An erDiagram or foreign key edge's ends: a bar for "one", a ring
   for "zero", a crow's foot for "many".  A foreign key: many at its from,
   one at its to.  An ER edge: as its ends are written, ||--o{ */
::method erEnds private
  use strict arg win, dc, pen, e, width, colour
  p = e~points
  if e~relation == "FK" then do
    leftEnd = "}o"; rightEnd = "||"
    if e~fromRow \== .nil then if e~fromRow~has("UK") | e~fromRow~has("PK") then leftEnd = "|o"
  end
  else do
    parse value e~ends with leftEnd "--" rightEnd
    if rightEnd == "" then parse value e~ends with leftEnd ".." rightEnd
  end
  n = p~items
  self~erMark(win, dc, pen, p[1], p[2], p[3], p[4], leftEnd~reverse, colour)
  self~erMark(win, dc, pen, p[n - 1], p[n], p[n - 3], p[n - 2], rightEnd, colour)
::method erMark private              -- at x y, the line going towards nx ny; mark: two of | o { }
  use strict arg win, dc, pen, x, y, nx, ny, mark, colour
  dx = nx - x; dy = ny - y
  len = .OodFlowMaths~sqrt(dx * dx + dy * dy)
  if len == 0 then return
  ux = dx / len; uy = dy / len
  vx = -uy; vy = ux
  pen~pen(1, colour)
  outer = mark~right(1)               -- the mark at the node
  inner = mark~left(1)
  if outer == "{" | outer == "}" then do              -- many: three lines out of a point 10 along
    fx = x + ux * 10; fy = y + uy * 10
    win~drawLine(dc, self~px(fx), self~py(fy), self~px(x + vx * 6), self~py(y + vy * 6))
    win~drawLine(dc, self~px(fx), self~py(fy), self~px(x), self~py(y))
    win~drawLine(dc, self~px(fx), self~py(fy), self~px(x - vx * 6), self~py(y - vy * 6))
  end
  else if outer == "|" then do
    bx = x + ux * 6; by = y + uy * 6
    win~drawLine(dc, self~px(bx + vx * 5), self~py(by + vy * 5), self~px(bx - vx * 5), self~py(by - vy * 5))
  end
  if inner == "|" then do
    bx = x + ux * 14; by = y + uy * 14
    win~drawLine(dc, self~px(bx + vx * 5), self~py(by + vy * 5), self~px(bx - vx * 5), self~py(by - vy * 5))
  end
  else if inner == "o" then do
    cx = self~px(x + ux * 15); cy = self~py(y + uy * 15)
    r = max(2, (3 * self~scale)~format(, 0))
    pen~brush(self~style~background)
    win~drawPie(dc, cx - r, cy - r, cx + r, cy + r, cx - r, cy - r, cx - r, cy - r)
  end

/* (v0.4) A table or a class: the title band, then a row a line in three
   columns; a line between a class's attributes and its methods; a row's
   band coloured by its state; a small triangle at the right of a row with
   a body (a double click opens it). */
::method paintBoxed private
  expose style scale
  use strict arg win, dc, pen, n, isSelected
  x1 = n~x - n~w / 2; y1 = n~y - n~h / 2; x2 = n~x + n~w / 2; y2 = n~y + n~h / 2
  parse value style~borderOf(n, isSelected) with bw bc
  bw = max(1, (bw * min(scale, 1.5))~format(, 0))
  pen~brush(style~fillOf(n))
  pen~pen(bw, bc)
  win~rectangle(dc, self~px(x1), self~py(y1), self~px(x2), self~py(y2), "FILL")
  head = style~headerFill(n)
  if n~state \== "" then head = style~fillOf(n)
  pen~fill(self~px(x1) + bw, self~py(y1) + bw, self~px(x2) - bw + 1, self~py(y1 + n~titleH), head)
  pen~pen(1, bc)
  win~drawLine(dc, self~px(x1), self~py(y1 + n~titleH), self~px(x2), self~py(y1 + n~titleH))
  win~fontColor(style~textColour(n), dc)
  lines = n~text~makeArray("0a"x)
  ty = self~py(y1) + 5 * scale
  boxW = ((x2 - x1) * scale - 6)~format(, 0)
  do l over lines
    l = self~fitText(win, dc, l, boxW)               -- (v0.6) inside the box
    sz = win~getTextExtent(dc, l)
    if ty + sz~height > self~py(y1 + n~titleH) + 2 then leave
    win~writeDirect(dc, (self~px(n~x) - sz~width / 2)~format(, 0), ty~format(, 0), l)
    ty = ty + sz~height
  end
  parse value n~cols with mw nw yw .
  xm = x1 + 10
  xn = xm
  if mw > 0 then xn = xm + mw + 8
  xt = xn + nw + 14
  last = ""
  do r over n~rows
    ry = y1 + r~offset
    if last \== "" & last \== r~kind then do         -- attributes, then methods
      pen~pen(1, bc)
      sy = ry - 9
      win~drawLine(dc, self~px(x1), self~py(sy), self~px(x2), self~py(sy))
    end
    last = r~kind
    band = style~rowFill(r)
    if r == self~selectedRow then band = style~rgb(200, 215, 250)
    c = r~columns
    sz = win~getTextExtent(dc, c[2])
    hh = sz~height
    if band \== .nil then pen~fill(self~px(x1) + bw, (self~py(ry) - hh / 2 - 1)~format(, 0), self~px(x2) - bw + 1, (self~py(ry) + hh / 2 + 1)~format(, 0), band)
    top = (self~py(ry) - hh / 2)~format(, 0)
    rowPx = 0                                       -- (v0.6) rows closer than the text is tall: bands only
    if n~rows~items > 1 then rowPx = (n~rows[2]~offset - n~rows[1]~offset) * scale
    if n~rows~items > 1 & hh > rowPx + 3 then iterate
    rightX = self~px(x2) - 4
    if c[1] \== "" then do
      win~fontColor(style~markColour, dc)
      win~writeDirect(dc, self~px(xm), top, self~fitText(win, dc, c[1], self~px(xn) - self~px(xm) - 2))
    end
    win~fontColor(style~textColour(n), dc)
    nameEnd = rightX
    if c[3] \== "" then nameEnd = self~px(xt) - 4
    win~writeDirect(dc, self~px(xn), top, self~fitText(win, dc, c[2], nameEnd - self~px(xn)))
    if c[3] \== "" then do
      win~fontColor(style~typeColour, dc)
      win~writeDirect(dc, self~px(xt), top, self~fitText(win, dc, c[3], rightX - self~px(xt)))
    end
    if r~hasBody then do
      k = 3.5
      self~polygon(win, dc, pen, .array~of(x2 - 9, ry - k, x2 - 4, ry, x2 - 9, ry + k), style~rgb(80, 80, 160), 1, style~rgb(80, 80, 160))
    end
  end
  if n~breakpoint then do
    r = max(4, (5 * scale)~format(, 0))
    cx = self~px(x1); cy = self~py(y1)
    pen~brush(style~breakpointColour)
    pen~pen(1, style~rgb(120, 0, 0))
    win~drawPie(dc, cx - r, cy - r, cx + r, cy + r, cx - r, cy - r, cx - r, cy - r)
  end

::method paintNode private
  expose style scale
  use strict arg win, dc, pen, n, isSelected
  if n~boxed then do
    self~paintBoxed(win, dc, pen, n, isSelected)
    return
  end
  x1 = n~x - n~w / 2; y1 = n~y - n~h / 2; x2 = n~x + n~w / 2; y2 = n~y + n~h / 2
  fill = style~fillOf(n)
  parse value style~borderOf(n, isSelected) with bw bc
  bw = max(1, (bw * min(scale, 1.5))~format(, 0))
  select
    when n~kind == "TRIGGER" then do                        -- (v0.4) a hexagon
      k = min(14, n~w / 5)
      self~polygon(win, dc, pen, .array~of(x1 + k, y1, x2 - k, y1, x2, n~y, x2 - k, y2, x1 + k, y2, x1, n~y), fill, bw, bc)
    end
    when n~kind == "DECISION" then self~polygon(win, dc, pen, .array~of(n~x, y1, x2, n~y, n~x, y2, x1, n~y), fill, bw, bc)
    when n~kind == "IO" then do
      k = min(12, n~w / 6)
      self~polygon(win, dc, pen, .array~of(x1 + k, y1, x2, y1, x2 - k, y2, x1, y2), fill, bw, bc)
    end
    when n~kind == "START" | n~kind == "END" then do
      pen~brush(fill)
      pen~pen(bw, bc)
      win~drawPie(dc, self~px(x1), self~py(y1), self~px(x2), self~py(y2), self~px(x1), self~py(y1), self~px(x1), self~py(y1))
    end
    when n~kind == "NOTE" then do
      k = min(10, n~h / 2)
      self~polygon(win, dc, pen, .array~of(x1, y1, x2, y1, x2, y2, x1, y2, x1 + k, n~y), fill, bw, bc)
    end
    otherwise do
      pen~brush(fill)
      pen~pen(bw, bc)
      win~rectangle(dc, self~px(x1), self~py(y1), self~px(x2), self~py(y2), "FILL")
      if n~kind == "SUB" then do
        win~drawLine(dc, self~px(x1 + 6), self~py(y1), self~px(x1 + 6), self~py(y2))
        win~drawLine(dc, self~px(x2 - 6), self~py(y1), self~px(x2 - 6), self~py(y2))
      end
    end
  end
  -- the text, each line centred; (v0.6) cut to fit inside the shape, and only the lines that fit
  win~fontColor(style~textColour(n), dc)
  inner = 0.92
  if n~kind == "DECISION" then inner = 0.62
  if n~kind == "IO" | n~kind == "TRIGGER" then inner = 0.8
  maxW = ((x2 - x1) * scale * inner - 4)~format(, 0)
  maxH = (y2 - y1) * scale - 2
  lines = .array~new
  sizes = .array~new
  total = 0
  do l over n~text~makeArray("0a"x)
    s = win~getTextExtent(dc, l)
    if total + s~height > maxH & lines~items > 0 then leave
    if total + s~height > maxH + s~height / 2 then leave
    l = self~fitText(win, dc, l, maxW)
    s = win~getTextExtent(dc, l)
    lines~append(l)
    sizes~append(s)
    total = total + s~height
  end
  ty = self~py(n~y) - total / 2
  do i = 1 to lines~items
    win~writeDirect(dc, (self~px(n~x) - sizes[i]~width / 2)~format(, 0), ty~format(, 0), lines[i])
    ty = ty + sizes[i]~height
  end
  if n~body \== .nil then do               -- (v0.4) a body: a small triangle at the right
    k = 3.5
    self~polygon(win, dc, pen, .array~of(x2 - 14, n~y - k, x2 - 9, n~y, x2 - 14, n~y + k), style~rgb(80, 80, 160), 1, style~rgb(80, 80, 160))
  end
  if n~breakpoint then do                 -- a red spot at the top left
    r = max(4, (5 * scale)~format(, 0))
    cx = self~px(x1); cy = self~py(y1)
    if n~kind == "DECISION" then do
      cx = self~px(n~x - n~w / 4); cy = self~py(n~y - n~h / 4)
    end
    pen~brush(style~breakpointColour)
    pen~pen(1, style~rgb(120, 0, 0))
    win~drawPie(dc, cx - r, cy - r, cx + r, cy + r, cx - r, cy - r, cx - r, cy - r)
  end

/* A filled polygon from GDI calls every renderer has: the inside is drawn
   row by row with lines, then the outline.  pts: x y pairs in chart units. */
::method polygon private
  use strict arg win, dc, pen, pts, fill, bw, bc
  xs = .array~new; ys = .array~new
  do i = 1 to pts~items by 2
    xs~append(self~px(pts[i])); ys~append(self~py(pts[i + 1]))
  end
  top = ys[1]; bottom = ys[1]
  do y over ys
    top = min(top, y); bottom = max(bottom, y)
  end
  pen~pen(1, fill)
  k = xs~items
  do y = top + 1 to bottom - 1
    cuts = .array~new
    do i = 1 to k
      j = i // k + 1
      ya = ys[i]; yb = ys[j]
      if ya == yb then iterate
      if (y >= min(ya, yb)) & (y < max(ya, yb)) then cuts~append(xs[i] + (y - ya) * (xs[j] - xs[i]) / (yb - ya))
    end
    cuts~sortWith(.OodFlowNumberOrder~new)
    do c = 1 to cuts~items - 1 by 2
      win~drawLine(dc, cuts[c]~format(, 0), y, cuts[c + 1]~format(, 0), y)
    end
  end
  pen~pen(bw, bc)
  do i = 1 to k
    j = i // k + 1
    win~drawLine(dc, xs[i], ys[i], xs[j], ys[j])
  end

/* Pens and brushes made once a colour, and put back at the end. */
::class OodFlowPens public
::method init
  expose win dc pens brushes oldPen oldBrush
  use strict arg win, dc
  pens = .directory~new
  brushes = .directory~new
  oldPen = .nil
  oldBrush = .nil
::method pen
  expose win dc pens oldPen
  use strict arg width, colour
  key = width colour
  if \pens~hasIndex(key) then pens[key] = win~createPen(width, "SOLID", colour)
  old = win~objectToDC(dc, pens[key])
  if oldPen == .nil then oldPen = old
::method brush
  expose win dc brushes oldBrush
  use strict arg colour
  if \brushes~hasIndex(colour) then brushes[colour] = win~createBrush(colour)
  old = win~objectToDC(dc, brushes[colour])
  if oldBrush == .nil then oldBrush = old
::method fill
  expose win dc
  use strict arg x1, y1, x2, y2, colour
  self~brush(colour)
  self~pen(1, colour)
  win~rectangle(dc, x1, y1, x2, y2, "FILL")
::method release
  expose win dc pens brushes oldPen oldBrush
  if oldPen \== .nil then win~objectToDC(dc, oldPen)
  if oldBrush \== .nil then win~objectToDC(dc, oldBrush)
  do p over pens~allItems
    win~deleteObject(p)
  end
  do b over brushes~allItems
    win~deleteObject(b)
  end

::class OodFlowNumberOrder
::method compare
  use strict arg a, b
  if a < b then return -1
  if a > b then return 1
  return 0

::class OodFlowMaths public
::method sqrt class
  use strict arg x
  if x <= 0 then return 0
  g = x
  if g < 1 then g = 1
  do 60
    n = (g + x / g) / 2
    if abs(n - g) < 1e-6 then leave
    g = n
  end
  return g

::requires "OodFlowModel.cls"
::requires "OodFlowLayout.cls"
