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

/* OodPropertyGrid.cls -- a property grid in plain ooDialog: rows of name and
   value, grouped by category, each value edited in place by a pluggable
   editor.  Drawn on an owner-drawn surface (OodSurface.cls); the in-place
   editors are an ordinary Edit and ComboBox moved over the cell.

     props = .OodPropertySet~new
     props~add(.OodProperty~new("text", "Text", "TEXT", "OK", "Look"))
     props~add(.OodProperty~new("default", "Default", "BOOL", .false, "Look"))
     props~add(.OodProperty~new("align", "Align", "CHOICE", "LEFT", "Look", -
               .array~of("LEFT=Left", "CENTER=Centre", "RIGHT=Right")))
     grid = .OodPropertyGrid~new(props)
     grid~listener = self             -- propertyChanging / propertyChanged
     -- defineDialog: self~definePropertyGrid(id, x, y, cx, cy, proxyId, editId, comboId, barId)
     -- initDialog:   self~attachPropertyGrid(id, grid)       (OodSurfaceDlg.cls)

   Kinds and their editors (grid~setEditor(kind, editor) replaces one; a new
   kind needs only an editor): TEXT, NUMBER (min, max), CHOICE (choices:
   "value=label" or "value"), BOOL (a check box; a click or Space toggles),
   COLOUR ("#rrggbb" or "", a swatch; typed as hex or a colour's name).
   A property with readOnly set is shown grey and never edited.

   Listener (each optional):
     propertyChanging(grid, prop, newValue) -> .true, or .false / a message: refused
     propertyChanged(grid, prop, oldValue)
     propertySelected(grid, prop)
   Keys: Up, Down, PgUp, PgDn, Home, End; Enter or F2 edits; Space toggles a
   BOOL; Left and Right fold and unfold a category; a character typed starts
   editing with it.  In the editor: Enter keeps, Esc drops, Up and Down keep
   and move.  The divider between names and values can be dragged.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::requires "OodSurface.cls"

::class OodProperty public
::attribute name get
::attribute label
::attribute kind
::attribute value
::attribute category
::attribute choices                       -- .array of "value=label" or "value"
::attribute readOnly
::attribute help
::attribute min
::attribute max
::attribute data                          -- the program's own
::method init unguarded
  use strict arg name, label = (name), kind = "TEXT", value = "", category = "", choices = .nil
  self~setName(name)
  self~label = label; self~kind = kind~upper; self~value = value; self~category = category
  if choices == .nil then choices = .array~new
  self~choices = choices
  self~readOnly = .false; self~help = ""; self~min = .nil; self~max = .nil; self~data = .nil
::method setName private unguarded
  expose name
  use arg name
::method choiceValues unguarded
  out = .array~new
  do c over self~choices
    parse var c v "=" .
    out~append(v)
  end
  return out
::method choiceLabel unguarded                      -- the label of a value, or the value
  use strict arg v
  do c over self~choices
    parse var c cv "=" cl
    if cv == v then do
      if cl == "" then return cv
      return cl
    end
  end
  return v
::method string unguarded
  return "a property" self~name"="self~value

::class OodPropertySet public
::attribute items get
::method init unguarded
  expose items
  items = .array~new
::method add unguarded
  expose items
  use strict arg prop
  items~append(prop)
  return prop
::method property unguarded
  expose items
  use strict arg name
  do p over items
    if p~name~caselessEquals(name) then return p
  end
  return .nil
::method value unguarded
  use strict arg name
  p = self~property(name)
  if p == .nil then return .nil
  return p~value
::method categories unguarded                       -- in the order they first appear
  expose items
  out = .array~new
  seen = .set~new
  do p over items
    if \seen~hasIndex(p~category) then do; seen~put(p~category); out~append(p~category); end
  end
  return out

/* ---- editors ---- */
::class OodPropertyEditor public
::method display unguarded                          -- the value as shown
  use strict arg prop
  return prop~value
::method paintValue unguarded                       -- the value cell
  use strict arg grid, g, prop, x, y, w, h, colour
  g~textIn(self~display(prop), x + 4, y, w - 6, h, colour)
::method click unguarded                            -- a click in the value cell: .true if it did it all (no editor opened)
  use strict arg grid, prop, x
  return .false
::method begin unguarded                            -- open the in-place control over (x, y, w, h); typed: the first characters
  use strict arg grid, prop, x, y, w, h, typed = .nil
  t = self~display(prop)
  if typed \== .nil then t = typed
  grid~showEdit(x, y, w, h, t, typed == .nil)
::method validate unguarded                         -- "" or why the text is refused
  use strict arg prop, text
  return ""
::method parse unguarded                            -- the value of a text
  use strict arg prop, text
  return text

::class OodTextEditor public subclass OodPropertyEditor

::class OodNumberEditor public subclass OodPropertyEditor
::method validate unguarded
  use strict arg prop, text
  t = text~strip
  if \t~datatype("N") then return oodPgT("number", t)
  if prop~min \== .nil then if t < prop~min then return oodPgT("min", prop~min)
  if prop~max \== .nil then if t > prop~max then return oodPgT("max", prop~max)
  return ""
::method parse unguarded
  use strict arg prop, text
  return text~strip + 0

::class OodChoiceEditor public subclass OodPropertyEditor
::method display unguarded
  use strict arg prop
  return prop~choiceLabel(prop~value)
::method begin unguarded
  use strict arg grid, prop, x, y, w, h, typed = .nil
  labels = .array~new
  do v over prop~choiceValues; labels~append(prop~choiceLabel(v)); end
  grid~showCombo(x, y, w, h, labels, prop~choiceLabel(prop~value))
::method parse unguarded                            -- a label back to its value
  use strict arg prop, text
  do v over prop~choiceValues
    if prop~choiceLabel(v) == text then return v
  end
  return text
::method validate unguarded
  use strict arg prop, text
  do v over prop~choiceValues
    if prop~choiceLabel(v) == text then return ""
  end
  return oodPgT("choice", text)

::class OodBoolEditor public subclass OodPropertyEditor
::method display unguarded
  use strict arg prop
  if prop~value == .true then return oodPgT("yes")
  return oodPgT("no")
::method paintValue unguarded
  use strict arg grid, g, prop, x, y, w, h, colour
  s = min(h - 6, 12)
  bx = x + 4; by = y + (h - s) % 2
  g~box(bx, by, s, s, .OodGfx~rgb(255, 255, 255), colour)
  if prop~value == .true then do          -- a tick
    g~line(bx + 2, by + s % 2, bx + s % 2 - 1, by + s - 3, colour, 2)
    g~line(bx + s % 2 - 1, by + s - 3, bx + s - 2, by + 2, colour, 2)
  end
  g~textIn(self~display(prop), bx + s + 6, y, w - s - 12, h, colour)
::method click unguarded
  use strict arg grid, prop, x
  grid~setValue(prop, \(prop~value == .true))
  return .true

::class OodColourEditor public subclass OodPropertyEditor
::method names class unguarded
  d = .directory~new
  list = "BLACK 000000 WHITE FFFFFF RED FF0000 GREEN 008000 BLUE 0000FF YELLOW FFFF00 GREY 808080" -
         "GRAY 808080 ORANGE FFA500 NAVY 000080 TEAL 008080 SILVER C0C0C0 MAROON 800000 PURPLE 800080"
  do while list \= ""
    parse var list n h list
    d[n] = "#"h
  end
  return d
::method colourRef class unguarded                  -- "#rrggbb" as a COLORREF, or .nil
  use strict arg text
  if text~length \= 7 | text~left(1) \== "#" then return .nil
  h = text~substr(2)
  if \h~datatype("X") then return .nil
  return .OodGfx~rgb(h~substr(1, 2)~x2d, h~substr(3, 2)~x2d, h~substr(5, 2)~x2d)
::method paintValue unguarded
  use strict arg grid, g, prop, x, y, w, h, colour
  ref = .OodColourEditor~colourRef(prop~value)
  if ref \== .nil then g~box(x + 4, y + 3, h + 4, h - 6, ref, .OodGfx~rgb(80, 80, 80))
  shown = prop~value
  if shown == "" then shown = oodPgT("default")
  g~textIn(shown, x + h + 12, y, w - h - 14, h, colour)
::method validate unguarded
  use strict arg prop, text
  if self~parse(prop, text) == .nil then return oodPgT("colour", text)
  return ""
::method parse unguarded
  use strict arg prop, text
  t = text~strip
  if t == "" then return ""
  n = .OodColourEditor~names
  if n~hasIndex(t~upper) then return n[t~upper]
  if t~left(1) \== "#" then t = "#"t
  if .OodColourEditor~colourRef(t~upper) == .nil then return .nil
  return t~upper

/* ---- the grid ---- */
::class OodPropertyGrid public subclass OodSurfaceControl
::attribute properties get
::attribute listener
::attribute selected get                  -- an OodProperty, or .nil
::attribute editing get                   -- the property being edited, or .nil
::attribute message get                   -- the line under the rows: help, or why a value was refused
::attribute topRow get
::attribute divider get                   -- the names' column width, in pixels
::attribute editControl                   -- the in-place Edit, set by the host
::attribute comboControl                  -- the in-place ComboBox
::attribute scrollBar                     -- a ScrollBar, or .nil
::attribute dialog                        -- the dialog, for placing the in-place controls
::attribute clientOrigin                  -- .array(x, y): the surface's top left in the dialog's client pixels, set by whoever places it (.nil: asked of the dialog)
::attribute folded get                    -- categories folded away
::method init unguarded
  expose properties editors selected editing message topRow divider folded rowH lastW lastH dragDiv
  use strict arg properties
  self~init:super
  editors = .directory~new
  editors["TEXT"] = .OodTextEditor~new
  editors["NUMBER"] = .OodNumberEditor~new
  editors["CHOICE"] = .OodChoiceEditor~new
  editors["BOOL"] = .OodBoolEditor~new
  editors["COLOUR"] = .OodColourEditor~new
  selected = .nil; editing = .nil; message = ""; topRow = 1; divider = .nil
  folded = .set~new; rowH = 20; lastW = 200; lastH = 200; dragDiv = .false
  self~listener = .nil; self~editControl = .nil; self~comboControl = .nil; self~scrollBar = .nil
  self~dialog = .nil; self~clientOrigin = .nil
::method setEditor unguarded
  expose editors
  use strict arg kind, editor
  editors[kind~upper] = editor
::method editorFor unguarded
  expose editors
  use strict arg prop
  e = editors[prop~kind]
  if e == .nil then e = editors["TEXT"]
  return e
::method setProperties unguarded                    -- a new set: the selection and the view start again
  expose properties selected topRow editing
  use strict arg props
  if editing \== .nil then self~cancelEdit
  properties = props; selected = .nil; topRow = 1
  self~syncBar
  self~redraw
::method rows unguarded                             -- what is shown, top to bottom: .array of an OodProperty or "CAT:name"
  expose properties folded
  out = .array~new
  cats = properties~categories
  headers = cats~items > 1 | (cats~items = 1 & cats[1] \== "")
  do c over cats
    if headers then out~append("CAT:"c)
    if folded~hasIndex(c) then iterate
    do p over properties~items
      if p~category == c then out~append(p)
    end
  end
  return out
::method rowOf private unguarded                    -- the row number of a property, or 0
  use strict arg prop
  r = self~rows
  do i = 1 to r~items
    if r[i] == prop then return i
  end
  return 0
::method rowHeight unguarded
  expose rowH
  return rowH
::method helpHeight unguarded
  expose rowH
  return 2 * rowH
::method visibleRows unguarded
  expose lastH rowH
  return max(1, (lastH - self~helpHeight) % rowH)
::method maxTop unguarded
  return max(1, self~rows~items - self~visibleRows + 1)
::method scrollTo unguarded
  expose topRow
  use strict arg n
  topRow = max(1, min(n, self~maxTop))
  self~placeEditor
  self~syncBar
  self~redraw
::method syncBar unguarded
  expose topRow
  if self~scrollBar == .nil then return
  signal on syntax name noBar
  self~scrollBar~setRange(0, max(0, self~maxTop - 1))
  self~scrollBar~setPos(topRow - 1)
noBar:
  return
::method scrollEvent unguarded                      -- a ScrollBar's SB_ code and position
  expose topRow
  use strict arg code, pos = 0
  select
    when code = 0 then n = topRow - 1
    when code = 1 then n = topRow + 1
    when code = 2 then n = topRow - self~visibleRows
    when code = 3 then n = topRow + self~visibleRows
    when code = 4 | code = 5 then n = pos + 1
    when code = 6 then n = 1
    when code = 7 then n = self~maxTop
    otherwise return
  end
  self~scrollTo(n)
::method ensureVisible private unguarded
  expose topRow
  use strict arg row
  if row < topRow then topRow = row
  else if row >= topRow + self~visibleRows then topRow = row - self~visibleRows + 1
  topRow = max(1, min(topRow, self~maxTop))
  self~syncBar

/* ---- painting ---- */
::method paint unguarded
  expose properties topRow divider rowH lastW lastH selected editing message lastDivW
  use strict arg g, w, h
  lastW = w; lastH = h
  rowH = g~textSize("Mg")[2] + 6
  if divider == .nil | lastDivW \== w then do   -- (v0.96) the names keep their share when the grid's width changes (it was set once, for the width of the first paint)
    if divider == .nil | \var("LASTDIVW") then divider = trunc(w * 0.45)
    else if lastDivW < 80 then divider = trunc(w * 0.45)   -- (it was put away, or too small to mean a share)
    else divider = trunc(divider * w / max(lastDivW, 1))
    lastDivW = w
  end
  divider = max(30, min(divider, w - 30))
  white = .OodGfx~rgb(255, 255, 255); grid = .OodGfx~rgb(220, 220, 220)
  black = 0; grey = .OodGfx~rgb(128, 128, 128)
  catFill = .OodGfx~rgb(235, 235, 235)
  selFill = .OodGfx~rgb(204, 228, 247); selFocus = .OodGfx~rgb(0, 120, 215)
  g~fill(0, 0, w, h, white)
  rows = self~rows
  y = 0
  last = min(rows~items, topRow + self~visibleRows - 1)
  do i = topRow to last
    r = rows[i]
    if r~isA(.String) then do              -- a category
      c = r~substr(5)
      g~fill(0, y, w, rowH, catFill)
      sign = "-"
      if self~folded~hasIndex(c) then sign = "+"
      g~text(4, y + 3, sign, black, "BOLD")
      label = c
      if label == "" then label = oodPgT("other")
      g~textIn(label, 16, y, w - 20, rowH, black, "LEFT", "BOLD")
    end
    else do
      nameFill = white
      if r == selected then do
        nameFill = selFill
        if self~focused then nameFill = selFocus
      end
      g~fill(0, y, divider, rowH, nameFill)
      nc = black
      if r == selected & self~focused then nc = white
      if r~readOnly then nc = grey
      g~textIn(r~label, 12, y, divider - 14, rowH, nc)
      vc = black
      if r~readOnly then vc = grey
      if r \== editing then self~editorFor(r)~paintValue(self, g, r, divider + 1, y, w - divider - 1, rowH, vc)
      g~line(divider, y, divider, y + rowH, grid)
    end
    g~line(0, y + rowH - 1, w, y + rowH - 1, grid)
    y = y + rowH
  end
  hy = h - self~helpHeight                 -- the help line, or the refusal
  g~fill(0, hy, w, self~helpHeight, .OodGfx~rgb(245, 245, 245))
  g~line(0, hy, w, hy, grey)
  t = message; colour = .OodGfx~rgb(180, 0, 0)
  if t == "" then do
    colour = .OodGfx~rgb(70, 70, 70)
    if selected \== .nil then t = selected~help
  end
  g~textIn(t, 4, hy + 2, w - 8, rowH, colour)

/* ---- the mouse ---- */
::method rowAt unguarded                            -- the row number at y, or 0
  expose topRow rowH lastH
  use strict arg y
  if y < 0 | y >= lastH - self~helpHeight then return 0
  n = topRow + y % rowH
  if n > self~rows~items then return 0
  return n
::method mouseDown unguarded
  expose divider dragDiv editing
  use strict arg x, y, keys = ""
  if divider \== .nil then if abs(x - divider) <= 3 then do
    dragDiv = .true
    if self~link \== .nil then self~link~capture
    return
  end
  if editing \== .nil then self~commitEdit
  n = self~rowAt(y)
  if n = 0 then return
  r = self~rows[n]
  if r~isA(.String) then do; self~toggleFold(r~substr(5)); return; end
  already = (r == self~selected)
  self~select(r)
  if x > divider & \r~readOnly then do     -- in the value: a BOOL toggles; else a click on the selected row edits
    ed = self~editorFor(r)
    if ed~isA(.OodBoolEditor) then do; ed~click(self, r, x); return; end
    if already then self~beginEdit
  end
::method mouseMove unguarded
  expose divider dragDiv lastW
  use strict arg x, y, keys = "", down = .false
  if dragDiv then do
    divider = max(30, min(x, lastW - 30))
    self~placeEditor
    self~redraw
    if self~link \== .nil then self~link~setCursor("SIZEWE")
    return
  end
  if divider == .nil | self~link == .nil then return
  if abs(x - divider) <= 3 then self~link~setCursor("SIZEWE")
::method mouseUp unguarded
  expose dragDiv
  use strict arg x = 0, y = 0, keys = ""
  dragDiv = .false
::method doubleClick unguarded
  expose divider
  use strict arg x, y, keys = ""
  n = self~rowAt(y)
  if n = 0 then return
  r = self~rows[n]
  if r~isA(.String) then return             -- (the first click folded it)
  if r~readOnly then return
  ed = self~editorFor(r)
  if ed~isA(.OodBoolEditor) then do; ed~click(self, r, x); return; end
  if r~kind == "CHOICE" then do            -- the next choice, as Visual Basic's grid does
    vals = r~choiceValues
    if vals~items = 0 then return
    i = 0
    do j = 1 to vals~items
      if vals[j] == r~value then i = j
    end
    i = i // vals~items + 1
    if self~editing \== .nil then self~cancelEdit
    self~setValue(r, vals[i])
    return
  end
  self~beginEdit
::method wheel unguarded
  expose topRow
  use strict arg delta, keys = ""
  self~scrollTo(topRow - sign(delta) * 3)
::method toggleFold unguarded
  expose folded
  use strict arg cat
  if folded~hasIndex(cat) then folded~remove(cat)
  else folded~put(cat)
  if self~selected \== .nil then if self~rowOf(self~selected) = 0 then self~select(.nil)
  self~scrollTo(self~topRow)

/* ---- selection and keys ---- */
::method select unguarded
  expose selected message
  use strict arg prop
  if prop == selected then return
  selected = prop
  message = ""
  if prop \== .nil then self~ensureVisible(self~rowOf(prop))
  self~redraw
  self~tellSelected(prop)
::method selectName unguarded                       -- by name: .true if found
  use strict arg name
  p = self~properties~property(name)
  if p == .nil then return .false
  self~select(p)
  return .true
::method moveSelection private unguarded
  use strict arg by
  rows = self~rows
  n = self~rowOf(self~selected)
  if n = 0 then n = 0
  step = sign(by)
  if step = 0 then return
  todo = abs(by)
  i = n
  do while todo > 0
    j = i + step
    if j < 1 | j > rows~items then leave
    i = j
    if \rows[i]~isA(.String) then todo -= 1
  end
  if i >= 1 & i <= rows~items then if \rows[i]~isA(.String) then self~select(rows[i])
::method key unguarded
  expose editing
  use strict arg code, shift = .false, control = .false, alt = .false
  if editing \== .nil then return .false
  p = self~selected
  select
    when code = 38 then self~moveSelection(-1)
    when code = 40 then self~moveSelection(1)
    when code = 33 then self~moveSelection(-self~visibleRows)
    when code = 34 then self~moveSelection(self~visibleRows)
    when code = 36 then self~moveSelection(-9999)
    when code = 35 then self~moveSelection(9999)
    when code = 13 | code = 113 then self~beginEdit
    when code = 32 then do
      if p \== .nil then if \p~readOnly then if self~editorFor(p)~isA(.OodBoolEditor) then self~setValue(p, \(p~value == .true))
    end
    when code = 37 | code = 39 then do      -- fold and unfold the selected property's category
      if p == .nil then return .false
      isFolded = self~folded~hasIndex(p~category)
      if (code = 37) \= isFolded then self~toggleFold(p~category)
    end
    otherwise return .false
  end
  return .true
::method typed unguarded                            -- a character typed on the grid: editing starts with it
  use strict arg text
  p = self~selected
  if p == .nil | self~editing \== .nil then return
  if p~readOnly then return
  ed = self~editorFor(p)
  if ed~isA(.OodBoolEditor) | ed~isA(.OodChoiceEditor) then return
  self~beginEdit(text)
::method takeEscape unguarded
  expose editing
  if editing == .nil then return .false
  self~cancelEdit
  return .true

/* ---- editing ---- */
::method cellRect unguarded                         -- the value cell of a property, in the surface's pixels: .array(x, y, w, h), or .nil
  expose topRow rowH divider lastW
  use strict arg prop
  n = self~rowOf(prop)
  if n < topRow | n >= topRow + self~visibleRows then return .nil
  return .array~of(divider + 1, (n - topRow) * rowH, lastW - divider - 1, rowH)
::method beginEdit unguarded
  expose editing message
  use strict arg typed = .nil
  p = self~selected
  if p == .nil then return .false
  if p~readOnly then return .false
  ed = self~editorFor(p)
  if ed~isA(.OodBoolEditor) then do; ed~click(self, p, 0); return .true; end
  self~ensureVisible(self~rowOf(p))
  r = self~cellRect(p)
  if r == .nil then return .false
  editing = p; message = ""
  self~redraw
  ed~begin(self, p, r[1], r[2], r[3], r[4], typed)
  return .true
::method placeEditor private unguarded              -- after a scroll or a divider drag, the in-place control follows its cell
  expose editing shown
  if editing == .nil then return
  r = self~cellRect(editing)
  if r == .nil then do; self~commitEdit; return; end
  if \var("SHOWN") then return
  c = shown
  if c == .nil then return
  p = self~toDialog(r[1], r[2])
  signal on syntax name noPlace
  c~moveTo(p[1], p[2]); c~resizeTo(r[3], self~controlHeight(c, r[4]))
noPlace:
  return
::method controlHeight private unguarded
  use strict arg c, h
  if c == self~comboControl then return h * 8      -- a combo box's height holds its drop-down list
  return h
::method toDialog unguarded                         -- surface pixels to the dialog's client pixels
  use strict arg x, y
  if self~clientOrigin \== .nil then return .array~of(self~clientOrigin[1] + x, self~clientOrigin[2] + y)
  if self~dialog == .nil | self~link == .nil then return .array~of(x, y)
  return self~dialog~surfaceToClient(self~link~surface, x, y)   -- (OodSurfaceHost: it can make a .Point)
::method showEdit unguarded                         -- (editors) the Edit over the cell, holding text
  expose shown
  use strict arg x, y, w, h, text, selectAll = .true
  e = self~editControl
  shown = e
  if e == .nil then return
  p = self~toDialog(x, y)
  e~moveTo(p[1], p[2]); e~resizeTo(w, h)     -- (an Edit's setRect is its formatting rectangle)
  e~setText(text)
  e~show
  e~assignFocus
  if selectAll then e~select(1, text~length + 1)     -- (select(1, 0) is all on Windows and in the page, not on Qt)
  else e~select(text~length + 1, text~length + 1)
::method showCombo unguarded                        -- (editors) the ComboBox over the cell, its list the labels
  expose shown
  use strict arg x, y, w, h, labels, current
  c = self~comboControl
  shown = c
  if c == .nil then return
  p = self~toDialog(x, y)
  c~deleteAll
  do l over labels; c~add(l); end
  c~moveTo(p[1], p[2]); c~resizeTo(w, h * 8)
  if current \== "" then c~select(current)
  c~show
  c~assignFocus
::method editorText unguarded                       -- what the open in-place control holds
  expose shown
  if \var("SHOWN") then return ""
  if shown == .nil then return ""
  if shown == self~comboControl then return shown~selected
  return shown~getText~changeStr("0d"x, "")~changeStr("0a"x, "")   -- (a MULTILINE edit, so Enter is a key, not the dialog's OK)
::method editingWith unguarded                      -- is this the in-place control open now?
  expose shown
  use strict arg c
  if \var("SHOWN") then return .false
  return shown == c
::method hideEditor private unguarded
  expose shown
  if \var("SHOWN") then return
  if shown \== .nil then shown~hide
  shown = .nil
::method commitEdit unguarded                       -- keep what the editor holds: .true if kept (or nothing open)
  expose editing message
  use strict arg text = (self~editorText)
  p = editing
  if p == .nil then return .true
  ed = self~editorFor(p)
  why = ed~validate(p, text)
  if why \== "" then do
    message = why
    self~redraw
    return .false
  end
  editing = .nil
  self~hideEditor
  ok = self~setValue(p, ed~parse(p, text))
  self~focusGrid
  return ok
::method cancelEdit unguarded
  expose editing message
  if editing == .nil then return
  editing = .nil; message = ""
  self~hideEditor
  self~redraw
  self~focusGrid
::method focusGrid private unguarded
  if self~link \== .nil then self~link~focus
::method editKey unguarded                          -- a key in the in-place control (from the host): .true if used
  use strict arg code
  select
    when code = 13 then self~commitEdit
    when code = 27 then self~cancelEdit
    when code = 38 | code = 40 then do
      if self~commitEdit then do
        if code = 38 then self~moveSelection(-1)
        else self~moveSelection(1)
      end
    end
    otherwise return .false
  end
  return .true
::method setValue unguarded                         -- a new value, asked of the listener first: .true if kept
  expose message
  use strict arg prop, new
  old = prop~value
  if old == new then do; self~redraw; return .true; end
  answer = self~ask(prop, new)
  if answer \== .true then do
    if answer == .false then message = oodPgT("refused", prop~label)
    else message = answer
    self~redraw
    return .false
  end
  prop~value = new
  message = ""
  self~redraw
  self~tellChanged(prop, old)
  return .true
::method ask private unguarded
  use strict arg prop, new
  if self~listener == .nil then return .true
  if \self~listener~hasMethod("PROPERTYCHANGING") then return .true
  answer = self~listener~propertyChanging(self, prop, new)
  if answer == .nil | answer == "" then return .true
  if answer == .true | answer == 1 then return .true
  return answer
::method tellChanged private unguarded
  use strict arg prop, old
  if self~listener == .nil then return
  if self~listener~hasMethod("PROPERTYCHANGED") then self~listener~propertyChanged(self, prop, old)
::method tellSelected private unguarded
  use strict arg prop
  if self~listener == .nil then return
  if self~listener~hasMethod("PROPERTYSELECTED") then self~listener~propertySelected(self, prop)


::routine oodPgT                          -- the grid's words: English, until OodUi takes them
  use strict arg key, a1 = ""
  select
    when key == "number" then return "Not a number:" a1
    when key == "min" then return "The least is" a1
    when key == "max" then return "The most is" a1
    when key == "choice" then return "Not one of the choices:" a1
    when key == "colour" then return "Not a colour (#rrggbb or a name):" a1
    when key == "refused" then return "The change to" a1 "was refused"
    when key == "yes" then return "Yes"
    when key == "no" then return "No"
    when key == "default" then return "(default)"
    when key == "other" then return "Other"
    otherwise return key
  end
