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

/* OodSplitter.cls -- panes a user can resize, in plain ooDialog.

   A layout is a tree: an OodSplit holds two parts (each an OodSplitPane or
   another OodSplit) and the bar between them; a pane holds dialog controls,
   each placed by anchors.  OodSplitter lays the tree out in an area of the
   dialog, moves and sizes the controls (moveTo, resizeTo, in pixels), and lets the
   user drag the bars.  Bars are owner-drawn surfaces (OodSurface.cls).

     sp = .OodSplitter~new(root)            -- root: an OodSplit or a pane
     sp~margins = "4 4 4 30"                -- the area: the client less these
     self~attachSplitter(sp)                -- (OodSplitterHost) bars, resizes
   or, with no dialog (tests), sp~layoutIn(x, y, w, h) with sp~placer set.

   OodSplit~new(direction, first, second, position, barId)
     direction  "V": side by side, the bar upright (drags left and right)
                "H": one above the other, the bar lying (drags up and down)
     position   the first part's size in pixels, or a fraction (0.3) of the
                room left after the bar
     keep       on a resize: FIRST keeps the first part's size, SECOND the
                second's, RATIO the fraction (the default)
     minFirst, minSecond  the smallest sizes a drag or a resize leaves

   OodSplitPane~new(name): add(item, x, y, w, h, anchors) places an item
   (a dialog control, or anything with placeAt(x, y, w, h)) at an offset in the pane; anchors are
   the pane's edges it keeps its distance to: L T R B.  "LTRB" stretches it
   with the pane; the default "LT" keeps its size.  fill(item, margin).

   Listener: splitMoved(splitter, split) after the user lets a bar go.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::requires "OodSurface.cls"

::class OodSplitPane public
::attribute name get
::attribute items get                     -- .array of .array(item, x, y, w, h, anchors)
::attribute rect get                      -- .array(x, y, w, h), set by layout
::attribute designW                       -- the pane's size the offsets were given for
::attribute designH
::method init unguarded
  expose name items rect
  use strict arg name = ""
  items = .array~new
  rect = .array~of(0, 0, 0, 0)
  self~designW = .nil; self~designH = .nil
::method add unguarded
  expose items
  use strict arg item, x, y, w, h, anchors = "LT"
  items~append(.array~of(item, x, y, w, h, anchors~upper))
  return item
::method fill unguarded
  use strict arg item, margin = 0
  return self~add(item, margin, margin, -margin, -margin, "LTRB*")   -- (* : w and h are inset from the far edges)
::method layout unguarded                           -- place the items in (x, y, w, h)
  expose items rect
  use strict arg x, y, w, h, placer
  rect = .array~of(x, y, w, h)
  if self~designW == .nil then do; self~designW = w; self~designH = h; end
  dw = w - self~designW; dh = h - self~designH
  do e over items
    parse value e[2] e[3] e[4] e[5] with ix iy iw ih
    a = e[6]
    if a~pos("*") > 0 then do              -- fill: an inset all round
      ix = x + ix; iy = y + iy
      iw = w + 2 * iw; ih = h + 2 * ih
    end
    else do
      hasL = a~pos("L") > 0; hasR = a~pos("R") > 0
      hasT = a~pos("T") > 0; hasB = a~pos("B") > 0
      select
        when hasL & hasR then iw = iw + dw
        when hasR then ix = ix + dw
        otherwise nop
      end
      select
        when hasT & hasB then ih = ih + dh
        when hasB then iy = iy + dh
        otherwise nop
      end
      ix = x + ix; iy = y + iy
    end
    placer~place(e[1], ix, iy, max(iw, 0), max(ih, 0))
  end
::method panes unguarded
  return .array~of(self)

::class OodSplit public
::attribute direction get
::attribute first get
::attribute second                        -- (v0.101) can be another part: a pane taken away, or put in; then relayout
::attribute position                      -- the first part's size, in pixels, after the first layout
::attribute ratio                         -- the first part's share of the room
::attribute keep                          -- FIRST, SECOND or RATIO
::attribute minFirst
::attribute minSecond
::attribute barSize
::attribute barId get                     -- the bar's dialog id (0: none, a fixed split)
::attribute bar                           -- the OodSplitBar, once attached
::attribute rect get                      -- .array(x, y, w, h), set by layout
::attribute barRect get
::method init unguarded
  expose direction first second rect barRect barId
  use strict arg direction, first, second, position = 0.5, barId = 0
  direction = direction~upper~left(1)
  if direction \== "V" & direction \== "H" then raise syntax 93.900 array ("OodSplit: direction is V or H, not" direction)
  self~barSize = 6
  self~minFirst = 30; self~minSecond = 30
  self~keep = "RATIO"
  self~bar = .nil
  if position < 1 & position > 0 then do; self~ratio = position; self~position = .nil; end
  else do; self~position = position; self~ratio = .nil; end
  rect = .array~of(0, 0, 0, 0); barRect = .array~of(0, 0, 0, 0)
::method turn unguarded                             -- (v0.101) its parts beside each other (V) or one over the other (H); then relayout
  expose direction lastRoom
  use strict arg direction
  drop lastRoom
  self~position = .nil
  if self~ratio == .nil then self~ratio = 0.5
::method room private unguarded                     -- the length along the split, less the bar
  expose direction
  use strict arg w, h
  if direction == "V" then return w - self~barSize
  return h - self~barSize
::method clamp unguarded                            -- a first size the limits allow, in a room
  use strict arg p, room
  p = min(p, room - self~minSecond)
  p = max(p, self~minFirst)
  return max(0, min(trunc(p), room))
::method layout unguarded
  expose direction first second rect barRect lastRoom
  use strict arg x, y, w, h, placer
  rect = .array~of(x, y, w, h)
  room = self~room(w, h)
  select
    when self~position == .nil then p = self~ratio * room
    when \var("LASTROOM") then p = self~position
    when self~keep == "FIRST" then p = self~position
    when self~keep == "SECOND" then p = room - (lastRoom - self~position)
    otherwise do
      if self~ratio == .nil then self~ratio = self~position / max(lastRoom, 1)
      p = self~ratio * room
    end
  end
  p = self~clamp(p, room)
  if room >= self~minFirst + self~minSecond then do   -- (squeezed below its least sizes, as on a tab that puts it away:
    self~position = p                                --  laid out for now, its sizes kept for when it has room again)
    if self~ratio == .nil | self~keep \== "RATIO" then self~ratio = p / max(room, 1)
    lastRoom = room
  end
  b = self~barSize
  if direction == "V" then do
    barRect = .array~of(x + p, y, b, h)
    first~layout(x, y, p, h, placer)
    second~layout(x + p + b, y, room - p, h, placer)
  end
  else do
    barRect = .array~of(x, y + p, w, b)
    first~layout(x, y, w, p, placer)
    second~layout(x, y + p + b, w, room - p, placer)
  end
  if self~bar \== .nil then placer~place(self~bar, barRect[1], barRect[2], barRect[3], barRect[4])
::method moveBarTo unguarded                        -- the bar's start, as a coordinate of the area (the pointer, less the grab)
  expose direction rect lastRoom
  use strict arg at
  if direction == "V" then p = at - rect[1]
  else p = at - rect[2]
  room = self~room(rect[3], rect[4])
  self~position = self~clamp(p, room)
  self~ratio = self~position / max(room, 1)
::method splits unguarded                           -- this split and the ones inside it
  expose first second
  out = .array~of(self)
  do part over .array~of(first, second)
    if part~isA(.OodSplit) then do s over part~splits; out~append(s); end
  end
  return out
::method panes unguarded
  expose first second
  out = .array~new
  do part over .array~of(first, second)
    do p over part~panes; out~append(p); end
  end
  return out

/* A bar: the surface between two parts.  Dragged, it moves the split. */
::class OodSplitBar public subclass OodSurfaceControl
::method showsFocus unguarded                       -- (v0.70) drawn the same with and without the focus
  return .false
::attribute split get
::attribute splitter get
::attribute dragging get
::method init unguarded
  expose split splitter dragging grab hover
  use strict arg split, splitter
  self~init:super
  dragging = .false; grab = 0; hover = .false
  split~bar = self
::method placeAt unguarded                          -- (the placer moves the bar's surface)
  use strict arg x, y, w, h
  if self~link == .nil then return
  self~link~surface~moveTo(x, y)
  self~link~surface~resizeTo(w, h)
::method paint unguarded
  expose split dragging hover
  use strict arg g, w, h
  face = .OodGfx~rgb(225, 225, 225)
  if dragging then face = .OodGfx~rgb(150, 180, 230)
  else if hover then face = .OodGfx~rgb(205, 215, 235)
  g~fill(0, 0, w, h, face)
  dot = .OodGfx~rgb(120, 120, 120)
  if split~direction == "V" then do
    cx = trunc(w / 2) - 1
    do i = -2 to 2; g~fill(cx, trunc(h / 2) + i * 4, 2, 2, dot); end
  end
  else do
    cy = trunc(h / 2) - 1
    do i = -2 to 2; g~fill(trunc(w / 2) + i * 4, cy, 2, 2, dot); end
  end
::method cursorName private unguarded
  expose split
  if split~direction == "V" then return "SIZEWE"
  return "SIZENS"
::method mouseDown unguarded
  expose split dragging grab from start
  use strict arg x, y, keys = ""
  dragging = .true
  from = self~pressedAt(x, y); start = split~barRect
  if self~link \== .nil then self~link~capture   -- the drag goes beyond the bar
  if split~direction == "V" then grab = x
  else grab = y
  if self~link \== .nil then self~link~setCursor(self~cursorName)
  self~redraw
::method mouseMove unguarded
  expose split splitter dragging grab hover from start
  use strict arg x, y, keys = "", down = .false
  if self~link \== .nil then self~link~setCursor(self~cursorName)
  if \dragging then return
  if from \== .nil then do                -- (v0.104) from the press, on the screen: in a browser the bar has moved on by the time a move is told
    now = self~link~mouse~getCursorPos
    if split~direction == "V" then split~moveBarTo(start[1] + now~x - from[1])
    else split~moveBarTo(start[2] + now~y - from[2])
    splitter~relayout
    return
  end
  r = split~barRect                       -- the pointer is in the bar's own pixels
  if split~direction == "V" then split~moveBarTo(r[1] + x - grab)
  else split~moveBarTo(r[2] + y - grab)
  splitter~relayout
::method pressedAt private unguarded       -- where on the screen; .nil: there is no window (a test's)
  use strict arg x, y
  signal on syntax name none
  r = self~link~surface~windowRect
  call length self~link~mouse~getCursorPos~x
  return .array~of(r~left + x, r~top + y)
none:
  return .nil
::method mouseUp unguarded
  expose split splitter dragging hover
  use strict arg x = 0, y = 0, keys = ""
  if \dragging then return
  dragging = .false; hover = .false
  splitter~relayout
  self~redraw
  splitter~tell(split)
::method dragBy unguarded                           -- (tests, keys) the bar moved by n pixels
  expose split splitter
  use strict arg n
  r = split~barRect
  if split~direction == "V" then split~moveBarTo(r[1] + n)
  else split~moveBarTo(r[2] + n)
  splitter~relayout
  splitter~tell(split)

/* The layout's owner: the area, the placer, the bars. */
::class OodSplitter public
::attribute root get
::attribute margins                       -- "left top right bottom", kept out of the dialog's client area
::attribute placer                        -- place(item, x, y, w, h)
::attribute listener
::attribute area get                      -- .array(x, y, w, h) of the last layout
::attribute host                          -- told surfacesMoved after each layout (OodSplitterHost: redraws)
::attribute solo                          -- .nil, or a pane's name: that pane has the whole area and the others are put away (a narrow window). The splits keep their places.
::method init unguarded
  expose root area
  use strict arg root
  self~solo = .nil
  self~margins = "0 0 0 0"
  self~placer = .OodSplitPlacer~new
  self~listener = .nil; self~host = .nil
  area = .nil
::method splits unguarded
  expose root
  if root~isA(.OodSplit) then return root~splits
  return .array~new
::method split unguarded                            -- the split whose bar has this id, or .nil
  use strict arg barId
  do s over self~splits
    if s~barId = barId then return s
  end
  return .nil
::method pane unguarded                             -- a pane by name, or .nil
  expose root
  use strict arg name
  do p over root~panes
    if p~name~caselessEquals(name) then return p
  end
  return .nil
::method layoutIn unguarded
  expose root area
  use strict arg x, y, w, h
  area = .array~of(x, y, w, h)
  one = .nil
  if self~solo \== .nil then one = self~pane(self~solo)
  if one == .nil then root~layout(x, y, w, h, self~placer)
  else do
    do p over root~panes
      if p \== one then p~layout(x, y, 0, 0, self~placer)
    end
    do s over self~splits
      if s~bar \== .nil then self~placer~place(s~bar, -40, -40, 1, 1)
    end
    one~layout(x, y, w, h, self~placer)
  end
  if self~host \== .nil then self~host~surfacesMoved     -- owner-drawn surfaces are not repainted after a move or a resize
::method layoutClient unguarded                     -- the client area (w, h) less the margins
  use strict arg w, h
  parse value self~margins with ml mt mr mb .
  self~layoutIn(ml, mt, w - ml - mr, h - mt - mb)
::method relayout unguarded
  expose area
  if area == .nil then return
  self~layoutIn(area[1], area[2], area[3], area[4])
::method tell unguarded
  use strict arg split
  if self~listener == .nil then return
  if self~listener~hasMethod("SPLITMOVED") then self~listener~splitMoved(self, split)

::class OodSplitPlacer public             -- moves a dialog control (or anything with placeAt) to a rectangle
::method place unguarded
  use strict arg item, x, y, w, h
  if item~hasMethod("PLACEAT") then do; item~placeAt(trunc(x), trunc(y), trunc(w), trunc(h)); return; end
  item~moveTo(trunc(x), trunc(y))          -- (not setRect: an Edit's setRect is its formatting rectangle)
  item~resizeTo(trunc(w), trunc(h))

