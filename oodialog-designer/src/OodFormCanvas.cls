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

/* OodFormCanvas.cls -- a form designer's surface in plain ooDialog: the form
   drawn with its controls at their places, selected with the mouse or the
   keys, moved, resized and aligned, with a snap grid.  Drawn on an
   owner-drawn surface (OodSurface.cls).

   The canvas does not own the design: every change it would make is offered
   to the listener first, which keeps it (and updates its own model) or
   refuses it.  Items are drawn by painters chosen by kind; OodClassicPainter
   draws the designer's kinds the way Windows draws them, and a program adds
   or replaces one with setPainter(kind, painter).

     model = .OodCanvasModel~new(240, 140)               -- the form, in dialog units
     model~add(.OodCanvasItem~new("btnOk", "PUSHBUTTON", 180, 118, 50, 14, "OK"))
     cv = .OodFormCanvas~new(model)
     cv~listener = self
     -- defineDialog: self~defineSurface(id, x, y, cx, cy, "", proxyId)
     -- initDialog:   self~attachSurface(id, cv, proxyId)

   Listener (each optional):
     canvasChanging(canvas, what, changes) -> .false refuses.  what: MOVE,
         RESIZE, FORM, ALIGN; changes: .array of .array(item, oldRect, newRect),
         a rect being .array(x, y, w, h) in units (FORM: item is .nil)
     canvasChanged(canvas, what, changes)
     canvasSelected(canvas, selection)        selection: .array of items
     canvasOpen(canvas, item)                 a double click
     canvasDelete(canvas, items)              Delete pressed: the listener removes them
     canvasUndo(canvas, "UNDO" | "REDO")      Ctrl+Z; Ctrl+Y or Ctrl+Shift+Z
     canvasMenu(canvas, item, x, y)           the right button (item may be .nil)
     canvasDrop(canvas, kind, x, y)           dropKind: a new control wanted at (x, y) units

   Mouse: a click selects (Ctrl adds or takes away, Shift adds); dragging
   moves the selection; the handles of a single selection resize it; a drag
   on the empty form draws a band that selects what it touches; the handle at
   the form's corner resizes the form.  Keys: arrows move by a unit (Ctrl: a
   grid step), Shift+arrows resize, Delete, Ctrl+A, Tab and Shift+Tab step
   through the items, Escape clears the selection.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::requires "OodSurface.cls"

::class OodCanvasItem public
::attribute id
::attribute kind
::attribute x
::attribute y
::attribute w
::attribute h
::attribute text
::attribute data                          -- the program's own
::attribute locked                        -- .true: not moved or resized by the mouse or keys
::attribute page                          -- "" or "tabId:n": it is drawn only when that tab's page n shows (a screen, v0.98)
::attribute more                          -- a screen's view: its control's properties, for drawing (v0.98); .nil: none
::method init unguarded
  self~page = ""; self~more = .nil
  use strict arg id, kind, x, y, w, h, text = ""
  self~id = id; self~kind = kind~upper
  self~x = x; self~y = y; self~w = w; self~h = h; self~text = text
  self~data = .nil; self~locked = .false
::method rect unguarded
  return .array~of(self~x, self~y, self~w, self~h)
::method setRect unguarded
  use strict arg r
  self~x = r[1]; self~y = r[2]; self~w = r[3]; self~h = r[4]
::method string unguarded
  return self~kind self~id self~x self~y self~w self~h

::class OodCanvasModel public
::attribute items get                     -- bottom first
::attribute menuBar                       -- the form's menu bar: .array of its popups' names, drawn under the title (v0.52)
::attribute tray                          -- what is not on the form (timers, menu items): .array of .array(id, label), under it (v0.52)
::attribute marks                         -- an item's code mark: id -> how many of its events have code (DrDialog's count, v0.52)
::attribute formW                         -- the form's size, in units
::attribute formH
::attribute title
::attribute screen                        -- .true: an Android screen, drawn as the phone draws it (v0.98)
::attribute tints                         -- item id in capitals -> a colour: framed in it (two designs compared, v0.102)
::attribute back                          -- a screen's background, #RRGGBB; "": the phone's own (v0.99)
::attribute shown                         -- a screen's tab strips: id -> the page shown in the design
::method init unguarded
  expose items
  use strict arg formW = 240, formH = 140, title = ""
  items = .array~new
  self~tints = .directory~new; self~screen = .false; self~back = ""; self~shown = .directory~new
  self~formW = formW; self~formH = formH; self~title = title
  self~menuBar = .array~new; self~tray = .array~new; self~marks = .directory~new
::method add unguarded
  expose items
  use strict arg item
  items~append(item)
  return item
::method remove unguarded
  expose items
  use strict arg item
  i = items~index(item)
  if i \== .nil then items~delete(i)
::method item unguarded
  expose items
  use strict arg id
  do it over items
    if it~id~caselessEquals(id) then return it
  end
  return .nil
::method pageOf unguarded                           -- .array(tab item, page number) an item stands on; .nil: on no page
  use strict arg it
  if \self~screen then return .nil
  parse value it~page with tn ":" n
  if tn == "" | \n~dataType("W") then return .nil
  o = self~item(tn)
  if o == .nil then return .nil
  if o == it | o~kind \== "TAB" then return .nil
  pages = 0
  if o~more \== .nil then pages = o~more~at("tabs")~makeArray("|")~items
  if n < 1 | n > pages then return .nil
  return .array~of(o, n)
::method pageShown unguarded                        -- the page a tab strip shows
  use strict arg tab
  n = self~shown[tab~id~upper]
  if n == .nil then return 1
  return n
::method visible unguarded                          -- .false: on a page that does not show
  use strict arg it
  do 8                                              -- (a tab strip can itself stand on a page)
    on = self~pageOf(it)
    if on == .nil then return .true
    if self~pageShown(on[1]) \= on[2] then return .false
    it = on[1]
  end
  return .true
::method reveal unguarded                           -- the pages that show an item are turned to
  use strict arg it
  do 8
    on = self~pageOf(it)
    if on == .nil then return
    self~shown[on[1]~id~upper] = on[2]
    it = on[1]
  end
::method drawn unguarded                            -- the items as they are drawn, bottom first
  expose items
  if \self~screen then return items
  strips = .array~new; boxes = .array~new; rest = .array~new
  do it over items                                  -- a screen's strips and boxes are made before what stands in them
    select
      when it~kind == "TAB" then strips~append(it)
      when it~kind == "GROUPBOX" then do
        i = 1
        do while i <= boxes~items
          if boxes[i]~w * boxes[i]~h < it~w * it~h then leave
          i += 1
        end
        if i > boxes~items then boxes~append(it)
        else boxes~insert(it, boxes~previous(i))
      end
      otherwise rest~append(it)
    end
  end
  return strips~~appendAll(boxes)~~appendAll(rest)
::method itemAt unguarded                           -- the top item at a point in units, or .nil
  use strict arg x, y
  items = self~drawn
  do i = items~items to 1 by -1
    it = items[i]
    if x >= it~x & x < it~x + it~w & y >= it~y & y < it~y + it~h then if self~visible(it) then return it
  end
  return .nil

/* ---- painters ---- */
::class OodItemPainter public
::method paint unguarded                            -- (canvas, gfx, item, x, y, w, h) in pixels
  use strict arg canvas, g, item, x, y, w, h
  g~box(x, y, w, h, .OodGfx~rgb(250, 250, 250), .OodGfx~rgb(120, 120, 120))
  g~textIn(item~kind, x + 2, y, w - 4, h, .OodGfx~rgb(90, 90, 90), "CENTRE")

::class OodClassicPainter public subclass OodItemPainter
::method paint unguarded
  use strict arg canvas, g, item, x, y, w, h
  face = .OodGfx~rgb(240, 240, 240); white = .OodGfx~rgb(255, 255, 255)
  dark = .OodGfx~rgb(160, 160, 160); black = 0; blue = .OodGfx~rgb(0, 120, 215)
  t = item~text
  select
    when item~kind == "PUSHBUTTON" then do
      g~box(x, y, w, h, .OodGfx~rgb(225, 225, 225), .OodGfx~rgb(173, 173, 173))
      g~textIn(t, x + 3, y, w - 6, h, black, "CENTRE")
    end
    when item~kind == "STATIC" then g~textIn(t, x, y, w, h, black, "LEFT")
    when item~kind == "EDIT" | item~kind == "DATETIME" then do
      g~box(x, y, w, h, white, .OodGfx~rgb(122, 122, 122))
      g~textIn(t, x + 3, y, w - 6, h, black, "LEFT")
      if item~kind == "DATETIME" then self~dropButton(g, x + w - h, y, h, h)
    end
    when item~kind == "CHECKBOX" | item~kind == "RADIOBUTTON" then do
      s = min(h - 2, 12)
      by = y + (h - s) % 2
      if item~kind == "CHECKBOX" then g~box(x, by, s, s, white, .OodGfx~rgb(51, 51, 51))
      else g~ellipse(x, by, s, s, white, .OodGfx~rgb(51, 51, 51))
      g~textIn(t, x + s + 4, y, w - s - 4, h, black, "LEFT")
    end
    when item~kind == "GROUPBOX" then do
      th = g~textSize("Mg")[2]
      g~frame(x, y + th % 2, w, h - th % 2, .OodGfx~rgb(220, 220, 220))
      if t \== "" then do
        tw = min(g~textSize(t)[1] + 4, w - 12)
        g~fill(x + 6, y, tw, th, face)
        g~textIn(t, x + 8, y, tw - 2, th, black, "LEFT")
      end
    end
    when item~kind == "LISTBOX" | item~kind == "LISTVIEW" | item~kind == "TREEVIEW" then do
      g~box(x, y, w, h, white, .OodGfx~rgb(130, 135, 144))
      if item~kind == "LISTVIEW" then g~fill(x + 1, y + 1, w - 2, min(14, h - 2), .OodGfx~rgb(245, 245, 245))
      g~textIn(t, x + 3, y + 2, w - 6, min(14, h - 2), dark, "LEFT")
    end
    when item~kind == "COMBOBOX" then do
      ch = min(h, 14)                       -- (the height holds the list; the box is one line)
      g~box(x, y, w, ch, white, .OodGfx~rgb(122, 122, 122))
      g~textIn(t, x + 3, y, w - ch - 4, ch, black, "LEFT")
      self~dropButton(g, x + w - ch, y, ch, ch)
    end
    when item~kind == "PROGRESSBAR" then do
      g~box(x, y, w, h, .OodGfx~rgb(230, 230, 230), .OodGfx~rgb(188, 188, 188))
      g~fill(x + 1, y + 1, (w - 2) * 0.4, h - 2, .OodGfx~rgb(6, 176, 37))
    end
    when item~kind == "TRACKBAR" then do
      my = y + h % 2
      g~fill(x + 4, my - 2, w - 8, 4, .OodGfx~rgb(231, 234, 234))
      g~frame(x + 4, my - 2, w - 8, 4, dark)
      g~fill(x + w * 0.3, y + 1, 6, h - 2, blue)
    end
    when item~kind == "TAB" then do
      tw = min(w % 3, 60)
      do i = 0 to 1
        g~box(x + i * tw, y, tw, h, face, dark)
      end
      g~textIn(t, x + 3, y, tw - 6, h, black, "CENTRE")
      g~line(x, y + h - 1, x + w, y + h - 1, dark)
    end
    when item~kind == "UPDOWN" then do
      g~box(x, y, w, h, .OodGfx~rgb(225, 225, 225), dark)
      g~line(x, y + h % 2, x + w, y + h % 2, dark)
    end
    when item~kind == "MONTHCALENDAR" then do
      g~box(x, y, w, h, white, dark)
      g~fill(x + 1, y + 1, w - 2, min(16, h - 2), .OodGfx~rgb(235, 240, 250))
      if t == "" then t = .DateTime~today~monthName .DateTime~today~year   -- (a calendar has no text of its own)
      g~textIn(t, x + 3, y + 1, w - 6, min(16, h - 2), black, "CENTRE")
      self~monthDays(g, x + 3, y + 18, w - 6, h - 20)
    end
    when item~kind == "DRAWAREA" then do
      g~box(x, y, w, h, white, dark)
      g~line(x, y, x + w, y + h, .OodGfx~rgb(225, 225, 225))
      g~line(x, y + h, x + w, y, .OodGfx~rgb(225, 225, 225))
    end
    otherwise self~paint:super(canvas, g, item, x, y, w, h)
  end
::method monthDays private unguarded                -- (v0.79) this month's days: a row of day names and six weeks, Sunday first
  use strict arg g, x, y, w, h
  if w < 70 | h < 56 then return                    -- too small to read
  today = .DateTime~today
  first = .DateTime~new(today~year, today~month, 1)
  first = first~addDays(-(first~weekDay // 7))      -- (weekDay: Monday 1 to Sunday 7)
  grey = .OodGfx~rgb(150, 150, 150)
  cw = w / 7; rh = h / 7
  names = "Su Mo Tu We Th Fr Sa"
  do c = 0 to 6
    g~textIn(names~word(c + 1), x + c * cw, y, cw, rh, .OodGfx~rgb(85, 85, 85), "CENTRE")
  end
  g~line(x, y + rh, x + w, y + rh, .OodGfx~rgb(208, 208, 208))
  do k = 0 to 41
    day = first~addDays(k)
    cx = x + (k // 7) * cw; cy = y + (k % 7 + 1) * rh
    ink = 0
    if day~month \== today~month then ink = grey
    if day = today then do
      g~fill(cx + 1, cy + 1, cw - 2, rh - 1, .OodGfx~rgb(0, 120, 215))
      ink = .OodGfx~rgb(255, 255, 255)
    end
    g~textIn(day~day, cx, cy, cw, rh, ink, "CENTRE")
  end
::method dropButton private unguarded
  use strict arg g, x, y, w, h
  g~box(x, y, w, h, .OodGfx~rgb(230, 230, 230), .OodGfx~rgb(122, 122, 122))
  cx = x + w % 2; cy = y + h % 2
  g~line(cx - 3, cy - 1, cx, cy + 2, 0)
  g~line(cx, cy + 2, cx + 3, cy - 1, 0)

/* ---- the canvas ---- */
::routine oodHexColour public               -- "#RRGGBB" as ooDialog's number, else the default (v0.99)
  use strict arg text, default
  if text~length \= 7 | text~left(1) \== "#" then return default
  h = text~substr(2)
  if \h~dataType("X") then return default
  return .OodGfx~rgb(h~left(2)~x2d, h~substr(3, 2)~x2d, h~right(2)~x2d)
/* An Android screen's views, as the emulated phone draws them (OodPhoneScreen
   in OodAndroidPhone.cls): the drawing rules are its, so a design looks as the
   program will.  (v0.98)  Code: Claude (Sonnet 5.6). */
::class OodAndroidPainter public subclass OodItemPainter
::method fontOf private unguarded                   -- a font for a size in sp, made once
  use strict arg g, size, scale, bold = .false
  px = max(6, format(size * scale * 0.75, , 0))
  key = "P"px || bold || .false
  if \g~cache~fontSpecs~hasIndex(key) then g~cache~defineFont(key, "MS Shell Dlg", px, bold)
  return key
::method prop private unguarded                     -- a property of the item's control; "" for none
  use strict arg item, name
  if item~more == .nil then return ""
  v = item~more~at(name)
  if v == .nil then return ""
  return v
::method paint unguarded
  use strict arg canvas, g, item, x, y, w, h
  if w <= 0 | h <= 0 then return
  s = canvas~unitX
  opts = " "self~prop(item, "opts")~upper" "
  black = .OodGfx~rgb(33, 33, 33); grey = .OodGfx~rgb(150, 150, 150); accent = .OodGfx~rgb(0, 121, 107)
  white = .OodGfx~rgb(255, 255, 255); line = .OodGfx~rgb(220, 220, 220); pale = .OodGfx~rgb(235, 235, 235)
  if opts~pos(" DISABLED ") > 0 | opts~pos(" READONLY ") > 0 then do; black = grey; accent = .OodGfx~rgb(180, 200, 197); end
  size = self~prop(item, "fontsize"); own = (size \== "")    -- (v0.99) the view's own look
  if \own then size = 14
  heavy = (self~prop(item, "bold") == 1)
  f = self~fontOf(g, size, s, heavy)
  if self~prop(item, "colour") \== "" then black = oodHexColour(self~prop(item, "colour"), black)
  filled = self~prop(item, "back")
  if filled \== "" & item~kind \== "GROUPBOX" then g~fill(x, y, w, h, oodHexColour(filled, white))
  ink = white
  if self~prop(item, "colour") \== "" then ink = black
  face = accent
  if filled \== "" then face = oodHexColour(filled, accent)
  t = item~text
  select case item~kind
    when "STATIC" then do
      tx = x; z = g~textSize(g~fitText(t, w, f), f)
      if opts~pos(" CENTER ") > 0 then tx = x + (w - z[1]) / 2
      if opts~pos(" RIGHT ") > 0 then tx = x + w - z[1]
      g~text(tx, y + 2, g~fitText(t, w, f), black, f)
    end
    when "PUSHBUTTON" then self~button(g, t~upper, x, y, w, h, s, face, self~fontOf(g, min(size, max(8, item~h * 0.45)), s, .true), ink)
    when "DATETIME" then self~button(g, .DateTime~today~isoDate~left(10), x, y, w, h, s, face, self~fontOf(g, min(size, max(8, item~h * 0.45)), s, .true), ink)
    when "EDIT" then do
      c = black
      if t == "" then do; t = self~prop(item, "tip"); c = grey; end
      if opts~pos(" MULTILINE ") > 0 then do
        g~box(x, y, w, h, white, grey)
        g~text(x + 4, y + 4, g~fitText(t, w - 8, f), c, f)
      end
      else do
        g~textIn(t, x + 4, y, w - 8, h - 4 * s, c, "LEFT", f)
        g~fill(x, y + h - 6 * s, w, 1, grey)
      end
    end
    when "CHECKBOX", "RADIOBUTTON" then do
      z = 20 * s; by = y + (h - z) / 2
      checked = self~prop(item, "checked") == 1
      if item~kind == "CHECKBOX" then do
        if checked then do
          g~box(x + 2, by, z, z, accent, accent)
          g~line(x + 2 + z * 0.2, by + z * 0.5, x + 2 + z * 0.42, by + z * 0.72, white, 2)
          g~line(x + 2 + z * 0.42, by + z * 0.72, x + 2 + z * 0.8, by + z * 0.25, white, 2)
        end
        else g~box(x + 2, by, z, z, white, grey)
      end
      else do
        g~ellipse(x + 2, by, z, z, white, accent)
        if checked then g~ellipse(x + 2 + z * 0.25, by + z * 0.25, z * 0.5, z * 0.5, accent, accent)
      end
      g~textIn(t, x + z + 12 * s, y, w - z - 12 * s, h, black, "LEFT", f)
    end
    when "LISTBOX" then self~list(g, self~prop(item, "items")~makeArray("|"), size * own, x, y, w, h, s, f)
    when "TREEVIEW" then do                  -- a node's dots are its depth
      rows = .array~new
      do node over self~prop(item, "nodes")~makeArray("|")
        depth = node~verify(".") - 1
        if depth < 0 then depth = 0
        rows~append(copies("    ", depth) || node~substr(depth + 1))
      end
      self~list(g, rows, 0, x, y, w, h, s, f)
    end
    when "COMBOBOX" then do
      g~textIn("v", x + w - 24 * s, y, 20 * s, h - 4 * s, grey, "CENTRE", self~fontOf(g, 12, s))
      g~fill(x, y + h - 6 * s, w, 1, grey)
    end
    when "LISTVIEW" then do
      g~box(x, y, w, h, white, line)
      rh = 40 * s                            -- (own letters: the rows are as high as they need)
      if own then rh = format(size * 1.9, , 0) * s
      hf = self~fontOf(g, 13, s, .true)
      titles = .array~new; widths = .array~new
      do col over self~prop(item, "columns")~makeArray("|")
        parse var col title ":" width
        if \width~dataType("W") then width = 120
        titles~append(title); widths~append(width * s)
      end
      g~fill(x + 1, y + 1, w - 2, min(rh, h) - 1, .OodGfx~rgb(236, 239, 241))
      rows = self~prop(item, "rows")~makeArray("|")
      do i = 0 to rows~items
        ry = y + i * rh
        if ry + rh > y + h + 1 then leave
        if i > 0 then cells = rows[i]~makeArray(";")
        cx = x
        do c = 1 to titles~items
          if i = 0 then do; cell = titles[c]; cf = hf; end
          else do; cell = cells[c]; cf = f; if cell == .nil then cell = ""; end
          if cx - x < w then g~textIn(cell, cx + 8 * s, ry, min(widths[c], x + w - cx) - 10 * s, rh, black, "LEFT", cf)
          cx += widths[c]
        end
        if i > 0 then g~fill(x + 1, ry + rh, w - 2, 1, pale)
      end
    end
    when "PROGRESSBAR", "TRACKBAR" then do
      my = y + h / 2
      max = self~prop(item, "max"); if \max~dataType("W") then max = 100
      pos = self~prop(item, "pos"); if \pos~dataType("W") then pos = 0
      share = 0
      if max > 0 then share = max(0, min(1, pos / max))
      g~fill(x, my - 2 * s, w, 4 * s, .OodGfx~rgb(200, 220, 217))
      g~fill(x, my - 2 * s, w * share, 4 * s, accent)
      if item~kind == "TRACKBAR" then g~ellipse(x + (w - 16 * s) * share, my - 8 * s, 16 * s, 16 * s, accent, accent)
    end
    when "TAB" then do                       -- a strip of buttons, 44 dp; the page under it
      titles = self~prop(item, "tabs")~makeArray("|")
      th = min(h, 44 * s)
      g~frame(x, y, w, h, line)
      if titles~items = 0 then return
      shown = canvas~model~pageShown(item)
      bw = w / titles~items
      do i = 1 to titles~items
        face = .OodGfx~rgb(236, 239, 241); ink = black
        if i = shown then do; face = accent; ink = white; end
        g~box(x + (i - 1) * bw, y, bw, th, face, line)
        g~textIn(titles[i], x + (i - 1) * bw + 4, y, bw - 8, th, ink, "CENTRE", self~fontOf(g, 13, s, .true))
      end
    end
    when "GROUPBOX" then do
      fill = oodHexColour(filled, .OodGfx~rgb(238, 238, 238))
      g~box(x, y, w, h, fill, fill)
    end
    when "DRAWAREA" then g~box(x, y, w, h, white, line)
    otherwise do                             -- what Android has not: said so on the screen
      g~box(x, y, w, h, .OodGfx~rgb(255, 235, 235), .OodGfx~rgb(200, 30, 30))
      g~textIn(item~kind": not on Android", x + 2, y, w - 4, h, .OodGfx~rgb(200, 30, 30), "CENTRE", self~fontOf(g, 12, s))
    end
  end
::method button private unguarded
  use strict arg g, label, x, y, w, h, s, accent, font, ink
  g~box(x, y + 4 * s, w, h - 8 * s, accent, accent)
  g~textIn(label, x + 4, y, w - 8, h, ink, "CENTRE", font)
::method list private unguarded
  use strict arg g, rows, size, x, y, w, h, s, f
  g~box(x, y, w, h, .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(220, 220, 220))
  rh = 48 * s
  if size > 0 then rh = format(size * 1.9, , 0) * s
  do i = 1 to rows~items
    ry = y + (i - 1) * rh
    if ry + rh > y + h + 1 then leave
    g~textIn(rows[i], x + 12 * s, ry, w - 20 * s, rh, .OodGfx~rgb(33, 33, 33), "LEFT", f)
    g~fill(x + 1, ry + rh, w - 2, 1, .OodGfx~rgb(235, 235, 235))
  end

::class OodFormCanvas public subclass OodSurfaceControl
::method showsFocus unguarded                       -- (v0.70) drawn the same with and without the focus
  return .false
::attribute model get
::attribute listener
::attribute selection get                 -- .array of items, the last one the primary
::attribute unitX                         -- pixels per unit, across
::attribute unitY                         -- pixels per unit, down
::attribute originX                       -- where the form's client area starts, in pixels
::attribute originY
::attribute grid                          -- the snap step, in units (0: none)
::attribute showGrid
::attribute mode get                      -- what the mouse is doing: NONE MOVE RESIZE BAND FORM
::attribute band get                      -- .array(x1, y1, x2, y2) pixels, while banding
::attribute placeKind                     -- a kind to place: the next click on the form drops it there ("" none)
::attribute overflowIds                   -- the items whose text is too long for them, as last painted (v0.52)
::method init unguarded
  expose model painters selection mode band
  use strict arg model
  self~init:super
  painters = .directory~new
  painters["*"] = .OodClassicPainter~new
  self~screenPainter = .OodAndroidPainter~new
  selection = .array~new
  mode = "NONE"; band = .nil
  self~unitX = 1.5; self~unitY = 1.625      -- MS Shell Dlg 8 at 96 dots an inch
  self~originX = 10; self~originY = 30      -- room for a title bar
  self~grid = 4; self~showGrid = .true
  self~listener = .nil; self~placeKind = ""
  self~overflowIds = .array~new; self~trayChosen = ""
::method setPainter unguarded
  expose painters
  use strict arg kind, painter
  painters[kind~upper] = painter
::attribute screenPainter unguarded                 -- draws an Android screen's views (v0.98)
::method painterFor unguarded
  expose painters
  use strict arg kind
  p = painters[kind~upper]
  if p == .nil then p = painters["*"]
  return p
::method setModel unguarded                         -- a new design: the selection goes
  expose model selection mode
  use strict arg m
  model = m; selection = .array~new; mode = "NONE"
  self~redraw
  self~tellSelected
::method refresh unguarded                          -- the model changed outside: drop what is gone, draw again
  expose model selection
  keep = .array~new
  do it over selection
    if model~items~hasItem(it) then keep~append(it)
  end
  changed = keep~items \= selection~items
  selection = keep
  self~redraw
  if changed then self~tellSelected

/* ---- units and pixels ---- */
::method px unguarded
  use strict arg ux
  return trunc(self~originX + ux * self~unitX + 0.5)
::method py unguarded
  use strict arg uy
  return trunc(self~originY + uy * self~unitY + 0.5)
::method ux unguarded                               -- a pixel x as units (not snapped)
  use strict arg x
  return (x - self~originX) / self~unitX
::method uy unguarded
  use strict arg y
  return (y - self~originY) / self~unitY
::method snap unguarded                             -- a unit value to the grid
  use strict arg v
  g = self~grid
  if g <= 0 then return trunc(v + 0.5 * sign(v))
  return trunc(v / g + 0.5 * sign(v)) * g
::method pixelRect unguarded                        -- an item's (or a unit rect's) pixels: .array(x, y, w, h)
  use strict arg r
  if \r~isA(.Array) then r = r~rect
  x1 = self~px(r[1]); y1 = self~py(r[2])
  return .array~of(x1, y1, self~px(r[1] + r[3]) - x1, self~py(r[2] + r[4]) - y1)

/* ---- painting ---- */
::method paint unguarded
  expose model selection band mode trayRects markRects
  use strict arg g, w, h
  outside = .OodGfx~rgb(171, 171, 171)
  g~fill(0, 0, w, h, outside)
  mb = model~menuBar~items > 0
  if mb then self~originY = 48               -- room for the menu bar under the title
  else self~originY = 30
  fx = self~originX; fy = self~originY
  fw = self~px(model~formW) - fx; fh = self~py(model~formH) - fy
  ty = fy - 24
  if mb then ty = fy - 42
  bar = .OodGfx~rgb(255, 255, 255); barText = 0
  if model~screen then do; bar = .OodGfx~rgb(38, 50, 56); barText = .OodGfx~rgb(255, 255, 255); end
  g~fill(fx - 3, ty, fw + 6, 24, bar)                               -- the title bar
  g~textIn(model~title, fx + 4, ty, fw - 8, 24, barText, "LEFT")
  if mb then do                            -- the menu bar, from the menu items, as Windows puts it under the title
    g~fill(fx - 3, fy - 18, fw + 6, 18, .OodGfx~rgb(250, 250, 250))
    mx = fx + 4
    do p over model~menuBar
      t = p~changeStr("&", "")
      tw = g~textSize(t)[1]
      g~textIn(t, mx, fy - 18, tw + 4, 18, 0, "LEFT")
      mx += tw + 14
    end
  end
  g~fill(fx - 3, fy, fw + 6, fh + 3, .OodGfx~rgb(255, 255, 255))
  back = .OodGfx~rgb(240, 240, 240)
  if model~screen then back = oodHexColour(model~back, .OodGfx~rgb(250, 250, 250))
  g~fill(fx, fy, fw, fh, back)
  g~frame(fx - 3, ty, fw + 6, fh + (fy - ty) + 3, .OodGfx~rgb(100, 100, 100))
  if self~showGrid & self~grid > 0 then do   -- faint lines every other grid step: a few dozen calls, not a dot each
    rule = .OodGfx~rgb(228, 228, 228)
    step = self~grid * 2
    do while step * self~unitX < 8; step = step * 2; end
    do gy = step to model~formH - 1 by step
      g~line(fx, self~py(gy), fx + fw - 1, self~py(gy), rule)
    end
    do gx = step to model~formW - 1 by step
      g~line(self~px(gx), fy, self~px(gx), fy + fh - 1, rule)
    end
  end
  do it over model~drawn
    if \model~visible(it) then iterate
    r = self~pixelRect(it)
    if model~screen then self~screenPainter~paint(self, g, it, r[1], r[2], r[3], r[4])
    else self~painterFor(it~kind)~paint(self, g, it, r[1], r[2], r[3], r[4])
  end
  red = .OodGfx~rgb(200, 30, 30)            -- texts too long for their controls: a red underline (v0.52)
  over = .array~new
  do it over model~items
    if model~screen then leave            -- (a screen's texts are in other fonts)
    if it~text == "" | wordPos(it~kind, "PUSHBUTTON STATIC CHECKBOX RADIOBUTTON GROUPBOX") = 0 then iterate
    r = self~pixelRect(it)
    room = r[3] - 6
    if wordPos(it~kind, "CHECKBOX RADIOBUTTON") > 0 then room = r[3] - min(r[4] - 2, 12) - 4
    if g~textSize(it~text)[1] > room then do
      over~append(it~id)
      g~fill(r[1], r[2] + r[4] - 2, r[3], 2, red)
    end
  end
  self~overflowIds = over
  if model~tints~items > 0 then do it over model~items
    c = model~tints[it~id~upper]
    if c == .nil then iterate
    if \model~visible(it) then iterate
    r = self~pixelRect(it)
    do i = 1 to 3; g~frame(r[1] - i, r[2] - i, r[3] + 2 * i, r[4] + 2 * i, c); end
  end
  markRects = .array~new                   -- DrDialog's count: how many of an item's events have code (v0.52)
  do it over model~items
    k = model~marks[it~id~upper]
    if k == .nil then iterate
    if k = 0 then iterate
    r = self~pixelRect(it)
    mw = g~textSize(k)[1] + 6; mh = 13
    mxx = r[1] + r[3] - mw + 3
    if r[3] < 30 then mxx = r[1] + r[3] + 2   -- a narrow control (an up-down): just outside it
    myy = r[2] - 6
    g~box(mxx, myy, mw, mh, .OodGfx~rgb(255, 214, 102), .OodGfx~rgb(150, 110, 0))
    g~textIn(k, mxx, myy, mw, mh, 0, "CENTRE")
    markRects~append(.array~of(it~id, mxx, myy, mw, mh))
  end
  trayRects = .array~new                   -- timers and menu items, under the form (v0.52)
  if model~tray~items > 0 then do
    cx = fx; cy = fy + fh + 10
    do c over model~tray
      tw = g~textSize(c[2])[1] + 10
      if cx + tw > w - 4 & cx > fx then do; cx = fx; cy += 22; end
      sel = .false
      do si over selection; if si~id~caselessEquals(c[1]) then sel = .true; end
      bg = .OodGfx~rgb(255, 255, 255)
      if c[1]~caselessEquals(self~trayChosen) then bg = .OodGfx~rgb(204, 228, 247)
      g~box(cx, cy, tw, 18, bg, .OodGfx~rgb(120, 120, 120))
      g~textIn(c[2], cx + 5, cy, tw - 10, 18, 0, "LEFT")
      trayRects~append(.array~of(c[1], cx, cy, tw, 18))
      cx += tw + 6
    end
  end
  blue = .OodGfx~rgb(0, 120, 215)
  do it over selection                    -- frames; handles on a single selection
    r = self~pixelRect(it)
    g~frame(r[1] - 1, r[2] - 1, r[3] + 2, r[4] + 2, blue)
  end
  if selection~items = 1 then do
    if \selection[1]~locked then do h over self~handles(selection[1])
      g~box(h[2] - 3, h[3] - 3, 7, 7, .OodGfx~rgb(255, 255, 255), blue)
    end
  end
  g~box(fx + fw, fy + fh, 7, 7, .OodGfx~rgb(255, 255, 255), .OodGfx~rgb(100, 100, 100))   -- the form's own handle
  if band \== .nil then do
    parse value band[1] band[2] band[3] band[4] with x1 y1 x2 y2
    g~frame(min(x1, x2), min(y1, y2), abs(x2 - x1) + 1, abs(y2 - y1) + 1, blue)
  end
::method handles unguarded                          -- .array of .array(name, x, y) in pixels
  use strict arg it
  r = self~pixelRect(it)
  x1 = r[1] - 1; y1 = r[2] - 1; x2 = r[1] + r[3]; y2 = r[2] + r[4]
  mx = (x1 + x2) % 2; my = (y1 + y2) % 2
  return .array~of(.array~of("NW", x1, y1), .array~of("N", mx, y1), .array~of("NE", x2, y1), -
    .array~of("E", x2, my), .array~of("SE", x2, y2), .array~of("S", mx, y2), -
    .array~of("SW", x1, y2), .array~of("W", x1, my))
::method handleAt unguarded                         -- the handle of the single selection under (x, y), or ""
  expose selection
  use strict arg x, y
  if selection~items \= 1 then return ""
  if selection[1]~locked then return ""
  do h over self~handles(selection[1])
    if abs(x - h[2]) <= 4 & abs(y - h[3]) <= 4 then return h[1]
  end
  return ""
::method onFormHandle unguarded
  expose model
  use strict arg x, y
  return abs(x - self~px(model~formW) - 3) <= 5 & abs(y - self~py(model~formH) - 3) <= 5

/* ---- selection ---- */
::method select unguarded                           -- these items (an item, an .array, or .nil for none)
  expose selection
  use strict arg what
  if what == .nil then new = .array~new
  else if what~isA(.Array) then new = what~copy
  else new = .array~of(what)
  if self~model~screen then do it over new; self~model~reveal(it); end   -- (its page is turned to)
  if self~sameItems(new, selection) then do
    if self~model~screen then self~redraw
    return
  end
  selection = new
  self~redraw
  self~tellSelected
::method selectId unguarded
  expose model
  use strict arg id
  it = model~item(id)
  self~select(it)
  return it \== .nil
::method sameItems private unguarded
  use strict arg a, b
  if a~items \= b~items then return .false
  do i = 1 to a~items
    if a[i] \== b[i] then return .false
  end
  return .true
::method selectAll unguarded
  expose model
  seen = .array~new
  do it over model~items
    if model~visible(it) then seen~append(it)
  end
  self~select(seen)
::method tellSelected private unguarded
  expose selection
  self~tell("canvasSelected", selection~copy)

/* ---- the mouse ---- */
::attribute trayChosen                    -- the tray chip last chosen (its id), drawn chosen
::method chipAt unguarded                 -- (x, y) on a tray chip or a code mark: .array(TRAY|MARK, id), or .nil
  expose trayRects markRects
  use strict arg x, y
  if var("MARKRECTS") then do r over markRects
    if x >= r[2] & x < r[2] + r[4] & y >= r[3] & y < r[3] + r[5] then return .array~of("MARK", r[1])
  end
  if var("TRAYRECTS") then do r over trayRects
    if x >= r[2] & x < r[2] + r[4] & y >= r[3] & y < r[3] + r[5] then return .array~of("TRAY", r[1])
  end
  return .nil
::method mouseDown unguarded
  expose model selection mode band downX downY before handle started
  use strict arg x, y, keys = ""
  downX = x; downY = y
  started = .false
  hit = self~chipAt(x, y)                  -- a tray chip or a code mark (v0.52); it ends a placing
  if hit \== .nil then do
      self~placeKind = ""
      mode = "NONE"
      if hit[1] == "TRAY" then do
        self~trayChosen = hit[2]
        self~select(.nil)
        self~redraw
        self~tell("canvasTrayChosen", hit[2])
      end
      else self~tell("canvasMarkChosen", hit[2])
      return
  end
  self~trayChosen = ""
  if self~placeKind \== "" then do       -- placing: a click on the form drops the kind there
    k = self~placeKind
    self~placeKind = ""
    mode = "NONE"
    if self~ux(x) >= 0 & self~uy(y) >= 0 & self~ux(x) < model~formW & self~uy(y) < model~formH then self~dropKind(k, x, y)
    return
  end
  if self~onFormHandle(x, y) then do
    mode = "FORM"; before = .array~of(model~formW, model~formH)
    return
  end
  handle = self~handleAt(x, y)
  if handle \== "" then do
    mode = "RESIZE"; before = .array~of(selection[1]~rect)
    return
  end
  it = model~itemAt(self~ux(x), self~uy(y))
  if it == .nil then do
    if keys~wordPos("CONTROL") = 0 & keys~wordPos("SHIFT") = 0 then self~select(.nil)
    mode = "BAND"; band = .array~of(x, y, x, y)
    return
  end
  if model~screen & it~kind == "TAB" & it~more \== .nil then do   -- a touch on the strip turns the page (v0.98)
    n = it~more~at("tabs")~makeArray("|")~items
    if n > 0 & self~uy(y) < it~y + 44 then do
      model~shown[it~id~upper] = min(n, trunc((self~ux(x) - it~x) / (it~w / n)) + 1)
      self~redraw
    end
  end
  if keys~wordPos("CONTROL") > 0 then do    -- toggled; no drag
    s = selection~copy
    i = s~index(it)
    if i == .nil then s~append(it)
    else s~delete(i)
    self~select(s~makeArray)
    mode = "NONE"
    return
  end
  if selection~index(it) == .nil then do
    if keys~wordPos("SHIFT") > 0 then do; s = selection~copy; s~append(it); self~select(s); end
    else self~select(it)
  end
  else do                                 -- already selected: it becomes the primary
    s = selection~copy; s~delete(s~index(it)); s~append(it); selection = s
  end
  mode = "MOVE"
  before = .array~new
  do s over selection; before~append(s~rect); end
::method mouseMove unguarded
  expose model selection mode band downX downY before handle captured started
  use strict arg x, y, keys = "", down = .false
  if mode == "NONE" then do
    if self~link == .nil then return
    if self~placeKind \== "" then self~link~setCursor("CROSS")
    else if self~onFormHandle(x, y) then self~link~setCursor("SIZENWSE")
    else do
      h = self~handleAt(x, y)
      select
        when h == "NW" | h == "SE" then self~link~setCursor("SIZENWSE")
        when h == "NE" | h == "SW" then self~link~setCursor("SIZENESW")
        when h == "N" | h == "S" then self~link~setCursor("SIZENS")
        when h == "E" | h == "W" then self~link~setCursor("SIZEWE")
        otherwise nop
      end
    end
    return
  end
  if \var("STARTED") then started = .false
  if \started then do                      -- (v0.78) a click whose hand shook is not a drag: it put a control on the grid
    if abs(x - downX) < 4 & abs(y - downY) < 4 then return
    started = .true
  end
  if \var("CAPTURED") then captured = .false
  if \captured & self~link \== .nil then do; self~link~capture; captured = .true; end
  dx = (x - downX) / self~unitX; dy = (y - downY) / self~unitY
  select
    when mode == "MOVE" then do
      if self~anyLocked then return
      lead = before[before~items]            -- the primary snaps; the rest keep their places to it
      nx = self~snap(lead[1] + dx) - lead[1]; ny = self~snap(lead[2] + dy) - lead[2]
      do i = 1 to selection~items
        b = before[i]
        selection[i]~setRect(.array~of(b[1] + nx, b[2] + ny, b[3], b[4]))
      end
      self~redraw
    end
    when mode == "RESIZE" then do
      selection[1]~setRect(self~resized(before[1], handle, dx, dy))
      self~redraw
    end
    when mode == "FORM" then do
      model~formW = max(40, self~snap(before[1] + dx)); model~formH = max(30, self~snap(before[2] + dy))
      self~redraw
    end
    when mode == "BAND" then do
      band[3] = x; band[4] = y
      self~redraw
    end
    otherwise nop
  end
::method resized unguarded                          -- a rect after its handle moved by (dx, dy) units, snapped, at least 1x1
  use strict arg r, handle, dx, dy
  x1 = r[1]; y1 = r[2]; x2 = r[1] + r[3]; y2 = r[2] + r[4]
  if handle~pos("W") > 0 then x1 = min(self~snap(x1 + dx), x2 - 1)
  if handle~pos("E") > 0 then x2 = max(self~snap(x2 + dx), x1 + 1)
  if handle~pos("N") > 0 then y1 = min(self~snap(y1 + dy), y2 - 1)
  if handle~pos("S") > 0 then y2 = max(self~snap(y2 + dy), y1 + 1)
  return .array~of(x1, y1, x2 - x1, y2 - y1)
::method anyLocked private unguarded
  expose selection
  do it over selection
    if it~locked then return .true
  end
  return .false
::method mouseUp unguarded
  expose model selection mode band before captured
  use strict arg x = 0, y = 0, keys = ""
  m = mode; mode = "NONE"
  captured = .false                       -- (the host releases the mouse on every button release)
  select
    when m == "MOVE" | m == "RESIZE" then do
      changes = .array~new
      do i = 1 to selection~items
        if i > before~items then leave
        if \self~sameRect(before[i], selection[i]~rect) then changes~append(.array~of(selection[i], before[i], selection[i]~rect))
      end
      if changes~items > 0 then self~offer(m, changes)
    end
    when m == "FORM" then do
      if model~formW \= before[1] | model~formH \= before[2] then
        self~offer("FORM", .array~of(.array~of(.nil, .array~of(0, 0, before[1], before[2]), .array~of(0, 0, model~formW, model~formH))))
    end
    when m == "BAND" then do
      parse value band[1] band[2] band[3] band[4] with x1 y1 x2 y2
      band = .nil
      ux1 = self~ux(min(x1, x2)); ux2 = self~ux(max(x1, x2))
      uy1 = self~uy(min(y1, y2)); uy2 = self~uy(max(y1, y2))
      got = selection~copy
      do it over model~items
        if \model~visible(it) then iterate
        if it~x < ux2 & it~x + it~w > ux1 & it~y < uy2 & it~y + it~h > uy1 then
          if got~index(it) == .nil then got~append(it)
      end
      self~redraw
      self~select(got)
    end
    otherwise nop
  end
::method sameRect private unguarded
  use strict arg a, b
  return a[1] = b[1] & a[2] = b[2] & a[3] = b[3] & a[4] = b[4]
::method doubleClick unguarded
  expose model
  use strict arg x, y, keys = ""
  it = model~itemAt(self~ux(x), self~uy(y))
  if it \== .nil then self~tell("canvasOpen", it)
::method rightClick unguarded
  expose model selection
  use strict arg x, y, keys = ""
  it = model~itemAt(self~ux(x), self~uy(y))
  if it \== .nil then if selection~index(it) == .nil then self~select(it)
  self~tell("canvasMenu", it, x, y)
::method dropKind unguarded                         -- a kind dropped at (x, y) pixels: the listener makes it
  use strict arg kind, x, y
  self~tell("canvasDrop", kind, self~snap(self~ux(x)), self~snap(self~uy(y)))

/* ---- changes: offered, then kept or put back ---- */
::method offer unguarded                            -- .true if the listener kept the changes
  expose model
  use strict arg what, changes
  if self~ask(what, changes) then do
    self~tell("canvasChanged", what, changes)
    self~redraw
    return .true
  end
  do c over changes                       -- refused: as it was
    if c[1] == .nil then do; model~formW = c[2][3]; model~formH = c[2][4]; end
    else c[1]~setRect(c[2])
  end
  self~redraw
  return .false
::method ask private unguarded
  use strict arg what, changes
  l = self~listener
  if l == .nil then return .true
  if \l~hasMethod("CANVASCHANGING") then return .true
  answer = l~canvasChanging(self, what, changes)
  return answer \== .false & answer \== 0
::method tell private unguarded
  use strict arg event, ...
  l = self~listener
  if l == .nil then return
  if \l~hasMethod(event~upper) then return
  a = .array~of(self)
  do i = 2 to arg(); a~append(arg(i)); end
  l~sendWith(event, a)
::method applyTo private unguarded                  -- new rects for the selection (a routine per item), offered as one change
  expose selection
  use strict arg what, rects
  changes = .array~new
  do i = 1 to selection~items
    it = selection[i]
    if it~locked then iterate
    old = it~rect
    if \self~sameRect(old, rects[i]) then do
      it~setRect(rects[i])
      changes~append(.array~of(it, old, rects[i]))
    end
  end
  if changes~items = 0 then return .false
  return self~offer(what, changes)
::method nudge unguarded                            -- the selection moved by (dx, dy) units
  expose selection
  use strict arg dx, dy
  rects = .array~new
  do it over selection; rects~append(.array~of(it~x + dx, it~y + dy, it~w, it~h)); end
  return self~applyTo("MOVE", rects)
::method grow unguarded                             -- the selection's size changed by (dw, dh) units (at least 1x1)
  expose selection
  use strict arg dw, dh
  rects = .array~new
  do it over selection; rects~append(.array~of(it~x, it~y, max(1, it~w + dw), max(1, it~h + dh))); end
  return self~applyTo("RESIZE", rects)
::method align unguarded                            -- LEFT TOP RIGHT BOTTOM HCENTRE VCENTRE WIDTH HEIGHT SIZE, to the primary (the last selected)
  expose selection
  use strict arg how
  if selection~items < 2 then return .false
  p = selection[selection~items]
  how = how~upper
  rects = .array~new
  do it over selection
    r = it~rect
    select
      when how == "LEFT" then r[1] = p~x
      when how == "TOP" then r[2] = p~y
      when how == "RIGHT" then r[1] = p~x + p~w - r[3]
      when how == "BOTTOM" then r[2] = p~y + p~h - r[4]
      when how == "HCENTRE" | how == "HCENTER" then r[1] = p~x + (p~w - r[3]) % 2
      when how == "VCENTRE" | how == "VCENTER" then r[2] = p~y + (p~h - r[4]) % 2
      when how == "WIDTH" then r[3] = p~w
      when how == "HEIGHT" then r[4] = p~h
      when how == "SIZE" then do; r[3] = p~w; r[4] = p~h; end
      otherwise raise syntax 93.900 array ("OodFormCanvas~align: not a way to align:" how)
    end
    rects~append(r)
  end
  return self~applyTo("ALIGN", rects)

/* ---- keys ---- */
::method key unguarded
  expose model selection
  use strict arg code, shift = .false, control = .false, alt = .false
  step = 1
  if control then step = max(1, self~grid)
  select
    when wordPos(code, "37 38 39 40") > 0 then do
      if selection~items = 0 then return .false
      parse value self~arrow(code) with ax ay
      if shift then self~grow(ax * step, ay * step)
      else self~nudge(ax * step, ay * step)
    end
    when code = 46 then do
      if selection~items = 0 then return .false
      self~tell("canvasDelete", selection~copy)
    end
    when code = 65 & control then self~selectAll
    when code = 90 & control & \shift then self~tell("canvasUndo", "UNDO")   -- (v0.84)
    when code = 89 & control | (code = 90 & control) then self~tell("canvasUndo", "REDO")
    when code = 9 then do                   -- Tab, Shift+Tab: the next or previous item
      n = model~items~items
      if n = 0 then return .false
      i = 0
      if selection~items > 0 then i = model~items~index(selection[selection~items])
      if shift then i = (i - 2 + n) // n + 1
      else i = i // n + 1
      self~select(model~items[i])
    end
    otherwise return .false
  end
  return .true
::method arrow private unguarded
  use strict arg code
  if code = 37 then return "-1 0"
  if code = 38 then return "0 -1"
  if code = 39 then return "1 0"
  return "0 1"
::method takeEscape unguarded
  expose selection mode
  if self~placeKind \== "" then do; self~placeKind = ""; return .true; end
  if \self~focused then return .false
  if mode \== "NONE" then do; mode = "NONE"; self~redraw; return .true; end
  if selection~items = 0 then return .false
  self~select(.nil)
  return .true
