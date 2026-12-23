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

/* OodFlowSvg.cls -- a flow chart graph as SVG text (v0.76).

   svg(graph) lays an OodFlowGraph out with OodFlowLayout and draws it with
   OodFlowStyle's colours, as OodFlowView draws it on a device context: the
   same shapes, places and arrows.  The page designer puts the text into a
   plugin view's panel; a program can write it to a file.

   Each node is a <g class="fnode" data-node="ID">, so a page can tell which
   was clicked.  Every text and id is escaped (oodSvgText): a graph's words
   come from a person's rules and code.  Text sizes are OodFlowMeasure's
   guess, 7 units a character, a little wide for the 12 unit font used.

   Not drawn: a node's or row's body, which the chart opens with a double
   click (its triangle is left out too).

   Nothing in this file needs ooDialog.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  The layout, model and
   style: OodFlowChart, Claude (Opus 5.5), ooDialog/WASM chat.             */

::class OodFlowSvg public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-23"
::attribute style
::attribute measure
::method init
  use strict arg style = (.OodFlowStyle~new), measure = (.OodFlowMeasure~new)
  self~style = style; self~measure = measure
::method svg                               -- the graph as an <svg> element; selected: a node's id, or ""
  expose out
  use strict arg graph, selected = ""
  out = .array~new
  .OodFlowLayout~new~layout(graph, self~measure)
  x1 = 0; y1 = 0; x2 = 40; y2 = 20         -- the box round everything drawn (an edge may pass outside the nodes)
  do n over graph~nodes
    x1 = min(x1, n~x - n~w / 2); x2 = max(x2, n~x + n~w / 2)
    y1 = min(y1, n~y - n~h / 2); y2 = max(y2, n~y + n~h / 2)
  end
  do g over graph~groups
    x1 = min(x1, g~x1); x2 = max(x2, g~x2); y1 = min(y1, g~y1); y2 = max(y2, g~y2)
  end
  do e over graph~edges
    p = e~points
    if \p~isA(.Array) then iterate
    do i = 1 to p~items - 1 by 2
      x1 = min(x1, p[i]); x2 = max(x2, p[i]); y1 = min(y1, p[i + 1]); y2 = max(y2, p[i + 1])
    end
    if p~items >= 4 & e~label \== "" then do
      parse value self~labelAt(p) with lx . anchor
      if anchor == "end" then x1 = min(x1, lx - 7 * e~label~length)
      else x2 = max(x2, lx + 7 * e~label~length)
    end
  end
  x1 -= 10; y1 -= 10; x2 += 10; y2 += 10
  w = oodSvgNum(x2 - x1); h = oodSvgNum(y2 - y1)
  self~add("<svg xmlns=""http://www.w3.org/2000/svg""" || self~at("width", w) || self~at("height", h) || self~at("viewBox", oodSvgNum(x1) oodSvgNum(y1) w h) || self~at("font-family", self~style~fontName", sans-serif") || self~at("font-size", 12) || ">")
  if graph~title~string \== "" then self~add("<title>" || oodSvgText(graph~title) || "</title>")
  do g over graph~groups; self~group(g); end
  do e over graph~edges; self~edge(e); end
  do n over graph~nodes
    self~add("<g class=""fnode""" || self~at("data-node", n~id) || ">")
    if n~boxed then self~boxed(n, n~id == selected)
    else self~node(n, n~id == selected)
    if n~breakpoint == .true then do
      cx = n~x - n~w / 2; cy = n~y - n~h / 2
      if n~kind == "DECISION" then do; cx = n~x - n~w / 4; cy = n~y - n~h / 4; end
      self~circle(cx, cy, 5, self~style~breakpointColour, 1, self~style~rgb(120, 0, 0))
    end
    self~add("</g>")
  end
  self~add("</svg>")
  return out~makeString("L", "0a"x)

/* ---- the pieces ---- */
::method add private
  expose out
  use strict arg t
  out~append(t)
::method at private                        -- one attribute
  use strict arg name, value
  return " " || name || "=""" || oodSvgText(value) || """"
::method line private
  use strict arg ax, ay, bx, by, width, colour
  self~add("<line" || self~at("x1", oodSvgNum(ax)) || self~at("y1", oodSvgNum(ay)) || self~at("x2", oodSvgNum(bx)) || self~at("y2", oodSvgNum(by)) || self~at("stroke", oodSvgColour(colour)) || self~at("stroke-width", width) || "/>")
::method shape private                     -- a polygon; pts: x y pairs
  use strict arg pts, fill, width, colour
  self~add("<polygon" || self~at("points", oodSvgPoints(pts)) || self~at("fill", oodSvgColour(fill)) || self~at("stroke", oodSvgColour(colour)) || self~at("stroke-width", width) || "/>")
::method rect private
  use strict arg ax, ay, w, h, fill, width, colour
  self~add("<rect" || self~at("x", oodSvgNum(ax)) || self~at("y", oodSvgNum(ay)) || self~at("width", oodSvgNum(w)) || self~at("height", oodSvgNum(h)) || self~at("fill", oodSvgColour(fill)) || self~at("stroke", oodSvgColour(colour)) || self~at("stroke-width", width) || "/>")
::method circle private
  use strict arg cx, cy, r, fill, width, colour
  self~add("<circle" || self~at("cx", oodSvgNum(cx)) || self~at("cy", oodSvgNum(cy)) || self~at("r", r) || self~at("fill", oodSvgColour(fill)) || self~at("stroke", oodSvgColour(colour)) || self~at("stroke-width", width) || "/>")
::method text private                      -- a line of text, its middle height at y; anchor start or middle
  use strict arg tx, ty, t, colour, anchor = "start"
  self~add("<text" || self~at("x", oodSvgNum(tx)) || self~at("y", oodSvgNum(ty + 4)) || self~at("fill", oodSvgColour(colour)) || self~at("text-anchor", anchor) || ">" || oodSvgText(t) || "</text>")
::method group private
  use strict arg g
  self~rect(g~x1, g~y1, g~x2 - g~x1, g~y2 - g~y1, self~style~groupFill(g), 1, self~style~groupBorder)
  self~text(g~x1 + 6, g~y1 + 8, g~title, self~style~labelColour)
::method node private
  use strict arg n, chosen
  st = self~style
  ax = n~x - n~w / 2; ay = n~y - n~h / 2; bx = n~x + n~w / 2; by = n~y + n~h / 2
  fill = st~fillOf(n)
  parse value st~borderOf(n, chosen) with bw bc
  select
    when n~kind == "TRIGGER" then do
      k = min(14, n~w / 5)
      self~shape(.array~of(ax + k, ay, bx - k, ay, bx, n~y, bx - k, by, ax + k, by, ax, n~y), fill, bw, bc)
    end
    when n~kind == "DECISION" then self~shape(.array~of(n~x, ay, bx, n~y, n~x, by, ax, n~y), fill, bw, bc)
    when n~kind == "IO" then do
      k = min(12, n~w / 6)
      self~shape(.array~of(ax + k, ay, bx, ay, bx - k, by, ax, by), fill, bw, bc)
    end
    when n~kind == "START" | n~kind == "END" then self~add("<ellipse" || self~at("cx", oodSvgNum(n~x)) || self~at("cy", oodSvgNum(n~y)) || self~at("rx", oodSvgNum(n~w / 2)) || self~at("ry", oodSvgNum(n~h / 2)) || self~at("fill", oodSvgColour(fill)) || self~at("stroke", oodSvgColour(bc)) || self~at("stroke-width", bw) || "/>")
    when n~kind == "NOTE" then do
      k = min(10, n~h / 2)
      self~shape(.array~of(ax, ay, bx, ay, bx, by, ax, by, ax + k, n~y), fill, bw, bc)
    end
    otherwise do
      self~rect(ax, ay, n~w, n~h, fill, bw, bc)
      if n~kind == "SUB" then do
        self~line(ax + 6, ay, ax + 6, by, 1, bc)
        self~line(bx - 6, ay, bx - 6, by, 1, bc)
      end
    end
  end
  lines = n~text~makeArray("0a"x)
  ty = n~y - (lines~items - 1) * 7.5
  do l over lines
    self~text(n~x, ty, l, st~textColour(n), "middle")
    ty += 15
  end
::method boxed private                     -- a table or a class: a title band, then its rows
  use strict arg n, chosen
  st = self~style
  ax = n~x - n~w / 2; ay = n~y - n~h / 2; bx = n~x + n~w / 2
  parse value st~borderOf(n, chosen) with bw bc
  self~rect(ax, ay, n~w, n~h, st~fillOf(n), bw, bc)
  head = st~headerFill(n)
  if n~state \== "" then head = st~fillOf(n)
  self~rect(ax, ay, n~w, n~titleH, head, 1, bc)
  ty = ay + 12.5
  do l over n~text~makeArray("0a"x)
    self~text(n~x, ty, l, st~textColour(n), "middle")
    ty += 15
  end
  parse value n~cols with mw nw .
  cn = ax + 10
  if mw > 0 then cn = ax + 10 + mw + 8
  last = ""
  do r over n~rows
    ry = ay + r~offset
    if last \== "" & last \== r~kind then self~line(ax, ry - 9, bx, ry - 9, 1, bc)
    last = r~kind
    band = st~rowFill(r)
    if band \== .nil then self~rect(ax + 1, ry - 8, n~w - 2, 16, band, 0, band)
    c = r~columns
    if c[1] \== "" then self~text(ax + 10, ry, c[1], st~markColour)
    self~text(cn, ry, c[2], st~textColour(n))
    if c[3] \== "" then self~text(cn + nw + 14, ry, c[3], st~typeColour)
  end
::method edge private
  use strict arg e
  p = e~points
  if \p~isA(.Array) then return
  if p~items < 4 then return
  st = self~style
  parse value st~edgeOf(e) with width colour
  self~add("<polyline" || self~at("points", oodSvgPoints(p)) || self~at("fill", "none") || self~at("stroke", oodSvgColour(colour)) || self~at("stroke-width", width) || "/>")
  k = p~items
  ex = p[k - 1]; ey = p[k]
  dx = ex - p[k - 3]; dy = ey - p[k - 2]
  len = .OodFlowMaths~sqrt(dx * dx + dy * dy)
  select
    when e~relation == "FK" | e~relation == "ER" then self~erEnds(e, colour)
    when len = 0 then nop
    when e~relation == "INHERITS" | e~relation == "REALIZES" then self~head(ex, ey, dx / len, dy / len, 11, 0.55, st~rgb(255, 255, 255), colour)
    otherwise self~head(ex, ey, dx / len, dy / len, 8, 0.45, colour, colour)
  end
  if e~relation == "HAS" then do           -- a diamond at the start
    fx = p[3] - p[1]; fy = p[4] - p[2]
    fl = .OodFlowMaths~sqrt(fx * fx + fy * fy)
    if fl > 0 then do
      ux = fx / fl * 7; uy = fy / fl * 7
      self~shape(.array~of(p[1], p[2], p[1] + ux - uy / 2, p[2] + uy + ux / 2, p[1] + 2 * ux, p[2] + 2 * uy, p[1] + ux + uy / 2, p[2] + uy - ux / 2), colour, 1, colour)
    end
  end
  if e~label \== "" then do
    parse value self~labelAt(p) with lx ly anchor
    self~text(lx, ly, e~label, st~labelColour, anchor)
  end
::method labelAt private                   -- "x y anchor": two thirds along the first segment, on its outer side (at the middle, as the
  use strict arg p                         -- chart has it, the labels of edges out of one node run into each other)
  dx = p[3] - p[1]
  lx = p[1] + dx * 0.62; ly = p[2] + (p[4] - p[2]) * 0.62
  if dx < -1 then return lx - 5 ly "end"
  return lx + 5 ly "start"
::method head private                      -- an arrowhead at ex ey, going ux uy
  use strict arg ex, ey, ux, uy, size, half, fill, colour
  bx = ex - ux * size; by = ey - uy * size
  nx = -uy * size * half; ny = ux * size * half
  self~shape(.array~of(ex, ey, bx + nx, by + ny, bx - nx, by - ny), fill, 1, colour)
::method erEnds private                    -- as OodFlowView: | one, o zero, a crow's foot for many
  use strict arg e, colour
  p = e~points
  if e~relation == "FK" then do
    leftEnd = "}o"; rightEnd = "||"
    if e~fromRow \== .nil then if e~fromRow~has("UK") | e~fromRow~has("PK") then leftEnd = "|o"
  end
  else do
    parse value e~ends with leftEnd "--" rightEnd
    if rightEnd == "" then parse value e~ends with leftEnd ".." rightEnd
  end
  k = p~items
  self~erMark(p[1], p[2], p[3], p[4], leftEnd~reverse, colour)
  self~erMark(p[k - 1], p[k], p[k - 3], p[k - 2], rightEnd, colour)
::method erMark private
  use strict arg ax, ay, nx, ny, mark, colour
  dx = nx - ax; dy = ny - ay
  len = .OodFlowMaths~sqrt(dx * dx + dy * dy)
  if len = 0 then return
  ux = dx / len; uy = dy / len
  outer = mark~right(1); inner = mark~left(1)
  if outer == "{" | outer == "}" then do
    do side over .array~of(6, 0, -6)
      self~line(ax + ux * 10, ay + uy * 10, ax - uy * side, ay + ux * side, 1, colour)
    end
  end
  else if outer == "|" then self~line(ax + ux * 6 - uy * 5, ay + uy * 6 + ux * 5, ax + ux * 6 + uy * 5, ay + uy * 6 - ux * 5, 1, colour)
  if inner == "|" then self~line(ax + ux * 14 - uy * 5, ay + uy * 14 + ux * 5, ax + ux * 14 + uy * 5, ay + uy * 14 - ux * 5, 1, colour)
  else if inner == "o" then self~circle(ax + ux * 15, ay + uy * 15, 3, self~style~background, 1, colour)

::routine oodSvgText public                -- a text safe in SVG, as content or in an attribute; control characters are left out
  use strict arg t
  t = t~string~changeStr("&", "&amp;")~changeStr("<", "&lt;")~changeStr(">", "&gt;")~changeStr('"', "&quot;")~changeStr("'", "&#39;")
  return t~translate(" ", xrange("00"x, "1f"x), " ")
::routine oodSvgNum public
  use strict arg v
  return v~format(, 1)~strip
::routine oodSvgPoints
  use strict arg pts
  s = ""
  do i = 1 to pts~items - 1 by 2
    s = s oodSvgNum(pts[i]) || "," || oodSvgNum(pts[i + 1])
  end
  return s~strip
::routine oodSvgColour public              -- a COLORREF (red + green * 256 + blue * 65536) as #rrggbb
  use strict arg c
  return "#" || (c // 256)~d2x(2)~lower || (c % 256 // 256)~d2x(2)~lower || (c % 65536 // 256)~d2x(2)~lower

::requires "OodFlowView.cls"
