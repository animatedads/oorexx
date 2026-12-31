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

/* t17_components.rex -- the designer's native components without a dialog:
   OodSplitter (layout, keep rules, limits, nesting, anchors, dragging a bar),
   OodPropertyGrid (rows, folding, keys, in-place editing and its checks,
   the listener's refusal, colours, scrolling) and OodFormCanvas (selecting,
   moving with the grid, resizing by a handle, the band, the form's size,
   keys, aligning, the listener's refusal).  Stand-ins take the dialog's
   place.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t17_components.rex          (REXX_PATH: src and tests)       */
checks = 0
fails = 0

-- 1. the splitter ------------------------------------------------------------
pl = .Recorder~new
a = .Item~new("A"); b = .Item~new("B"); c = .Item~new("C"); d = .Item~new("D")
left = .OodSplitPane~new("left")
left~fill(a, 2)
right = .OodSplitPane~new("right")
right~add(b, 10, 10, 50, 20, "LT")            -- keeps its place and size
right~add(c, 10, 40, 100, 20, "LTR")          -- stretches across
right~add(d, 10, 70, 30, 20, "RB")            -- keeps its distance to the right and the bottom
s = .OodSplit~new("V", left, right, 0.3, 300)
sp = .OodSplitter~new(s)
sp~placer = pl
sp~layoutIn(0, 0, 406, 300)
call check "V split at 0.3 of the room (400): the first part 120 wide", s~position = 120 & s~barRect~makeString("L", " ") == "120 0 6 300"
call check "  a filled item: inset 2 all round", pl~at(a) == "2 2 116 296"
call check "  the second pane starts after the bar", right~rect~makeString("L", " ") == "126 0 280 300"
sp~layoutIn(0, 0, 606, 300)
call check "wider (keep RATIO): the first part 0.3 of 600", s~position = 180
call check "  an LT item keeps its size", pl~at(b) == (186 + 10) "10 50 20"
call check "  an LTR item stretches by the growth (420 - 280)", pl~at(c) == (186 + 10) "40" (100 + 140) "20"
call check "  an RB item moves with the right and bottom", pl~at(d) == (186 + 10 + 140) "70 30 20"
s~keep = "FIRST"
sp~layoutIn(0, 0, 406, 300)
call check "keep FIRST: the first part keeps 180", s~position = 180
s~keep = "SECOND"
sp~layoutIn(0, 0, 506, 300)
call check "keep SECOND: the second part keeps 220", 500 - s~position = 220
s~moveBarTo(5)
call check "a bar moved too far: held at minFirst (30)", s~position = 30
s~moveBarTo(9999)
call check "  and at the room less minSecond", s~position = 500 - 30
-- nested: a lying split in the right part
top = .OodSplitPane~new("top"); bottom = .OodSplitPane~new("bottom")
e = .Item~new("E"); f = .Item~new("F")
top~fill(e); bottom~fill(f)
inner = .OodSplit~new("H", top, bottom, 100, 302)
outer = .OodSplit~new("V", .OodSplitPane~new("tree"), inner, 150, 301)
sp2 = .OodSplitter~new(outer)
sp2~placer = pl
sp2~margins = "0 0 0 30"
sp2~layoutClient(456, 330)
call check "nested: the lying split under the margins (300 high)", inner~rect~makeString("L", " ") == "156 0 300 300" & pl~at(e) == "156 0 300 100" & pl~at(f) == "156 106 300 194"
call check "  splits listed, a bar found by id, a pane by name", sp2~splits~items = 2 & sp2~split(302) == inner & sp2~pane("BOTTOM") == bottom
bar = .OodSplitBar~new(inner, sp2)
lis = .Listener~new
sp2~listener = lis
bar~dragBy(40)
call check "a bar dragged by 40: the top part 140, the listener told", inner~position = 140 & pl~at(e) == "156 0 300 140" & lis~said == "split 302"
sp2~solo = "bottom"                          -- (v0.96) one pane has the whole area; the others have none; the splits keep their places
sp2~layoutClient(456, 330)
call check "solo: the pane named has the whole area, the others none", pl~at(f) == "0 0 456 300" & pl~at(e)~word(3) = 0 & pl~at(e)~word(4) = 0 & inner~position = 140
sp2~solo = "nobody"
sp2~layoutClient(456, 330)
call check "  a name that is no pane: laid out as ever", pl~at(e) == "156 0 300 140"
sp2~solo = .nil
sp2~layoutClient(456, 330)
call check "  solo off: every pane where it was", pl~at(e) == "156 0 300 140" & inner~position = 140
bar~mouseDown(3, 2)
bar~mouseMove(3, -18, "", .true)              -- 20 pixels up
bar~mouseUp(3, -18)
call check "  dragged with the mouse 20 up: 120", inner~position = 120 & \bar~dragging
call check "  OodSplit refuses a direction that is not V or H", raises('.OodSplit~new("X", top, bottom)')

-- 2. the property grid --------------------------------------------------------
props = .OodPropertySet~new
props~add(.OodProperty~new("name", "Name", "TEXT", "btnOk", "Design"))
p = props~add(.OodProperty~new("width", "Width", "NUMBER", 50, "Layout"))
p~min = 1; p~max = 400
props~add(.OodProperty~new("height", "Height", "NUMBER", 14, "Layout"))
props~add(.OodProperty~new("default", "Default", "BOOL", .false, "Look"))
props~add(.OodProperty~new("align", "Align", "CHOICE", "LEFT", "Look", .array~of("LEFT=Left", "CENTER=Centre", "RIGHT=Right")))
props~add(.OodProperty~new("colour", "Colour", "COLOUR", "", "Look"))
ro = props~add(.OodProperty~new("kind", "Kind", "TEXT", "PUSHBUTTON", "Design"))
ro~readOnly = .true
grid = .OodPropertyGrid~new(props)
sf = .Surface3~new(200, 200)
link = .OodSurfaceLink~new(sf, grid)
grid~attach(link)
ed = .FakeControl~new; cb = .FakeControl~new
grid~editControl = ed; grid~comboControl = cb
glis = .Listener~new
grid~listener = glis
grid~redraw
rows = grid~rows
call check "rows: categories in first-seen order, each with its properties", rows~items = 10 & rows[1] == "CAT:Design" & rows[4] == "CAT:Layout" & rows[7] == "CAT:Look"
call check "  painted: names and values written", sf~said("Name") & sf~said("btnOk") & sf~said("Centre") = .false
grid~toggleFold("Layout")
call check "a category folded: its rows hidden", grid~rows~items = 8
grid~toggleFold("Layout")
grid~select(props~property("name"))
grid~key(40)
call check "Down: the next property, past the category (Kind)", grid~selected~name == "kind"
grid~key(40)
call check "  and across a header to Width", grid~selected~name == "width" & glis~said == "selected width"
grid~key(13)
call check "Enter: the Edit over the value cell, holding 50, all selected", grid~editing == p & ed~shown & ed~text == "50" & ed~allSelected
ed~text = "abc"
call check "  a word refused: the editor stays, the reason under the rows", \grid~editKey(13) | (grid~editing == p & grid~message~pos("Not a number") > 0)
ed~text = "999"
grid~editKey(13)
call check "  over the most: refused", grid~editing == p & grid~message~pos("400") > 0
ed~text = "120"
grid~editKey(13)
call check "  120 kept: the value, the listener told, the Edit hidden", p~value = 120 & glis~said == "changed width 50" & \ed~shown & grid~editing == .nil
glis~refuse = "width"
grid~beginEdit; ed~text = "60"; grid~editKey(13)
call check "the listener refuses: the value stays, its reason shown", p~value = 120 & grid~message == "no, not width"
glis~refuse = ""
grid~takeEscape
grid~select(props~property("height"))
grid~beginEdit; ed~text = "77"
call check "Escape (takeEscape): the edit dropped", grid~takeEscape & props~value("height") = 14 & \ed~shown
call check "  and with nothing open, Escape is not taken", \grid~takeEscape
grid~typed("3")
call check "a character typed starts editing with it", grid~editing~name == "height" & ed~text == "3" & \ed~allSelected
ed~text = "30"; grid~editKey(40)
call check "  Down keeps it and moves on", props~value("height") = 30 & grid~selected~name == "default"
grid~key(32)
call check "Space toggles a BOOL", props~value("default") == .true
grid~select(props~property("align"))
grid~beginEdit
call check "a CHOICE: the ComboBox, with the labels, at the current", cb~shown & cb~items~makeString("L", ",") == "Left,Centre,Right" & cb~text == "Left"
cb~text = "Right"; grid~commitEdit
call check "  a label chosen is kept as its value", props~value("align") == "RIGHT" & \cb~shown
grid~doubleClick(150, grid~cellRect(props~property("align"))[2] + 2)
call check "  a double click steps to the next choice (round)", props~value("align") == "LEFT"
grid~select(props~property("colour"))
grid~beginEdit; ed~text = "red"; grid~editKey(13)
call check "a COLOUR: a name becomes #rrggbb", props~value("colour") == "#FF0000"
grid~beginEdit; ed~text = "zz"; grid~editKey(13)
call check "  not a colour: refused", grid~editing \== .nil & grid~message~pos("Not a colour") > 0
grid~cancelEdit
grid~select(ro)
call check "a read-only property: no editor", \grid~beginEdit & grid~editing == .nil
call check "  a COLORREF from #rrggbb", .OodColourEditor~colourRef("#0080FF") = 255 * 65536 + 128 * 256
big = .OodPropertySet~new
do i = 1 to 40; big~add(.OodProperty~new("p"i, "Prop" i, "TEXT", i)); end
grid~setProperties(big)
grid~redraw
vis = grid~visibleRows
grid~scrollEvent(3)
call check "scrolling: a page down by the bar's code", grid~topRow = 1 + vis
grid~wheel(-120)
call check "  the wheel: 3 rows", grid~topRow = 1 + vis + 3
grid~scrollEvent(7)
call check "  to the end: the last row shown", grid~topRow = 40 - vis + 1
grid~select(big~property("p1"))
call check "  selecting a row above brings it into view", grid~topRow = 1

-- 3. the form canvas ----------------------------------------------------------
m = .OodCanvasModel~new(200, 120, "Test form")
btn = m~add(.OodCanvasItem~new("btnOk", "PUSHBUTTON", 140, 100, 50, 14, "OK"))
txt = m~add(.OodCanvasItem~new("txtName", "EDIT", 10, 10, 80, 12, ""))
lbl = m~add(.OodCanvasItem~new("lblName", "STATIC", 10, 30, 60, 10, "Name"))
cv = .OodFormCanvas~new(m)
cv~unitX = 2; cv~unitY = 2; cv~originX = 10; cv~originY = 30
csf = .Surface3~new(600, 400)
cv~attach(.OodSurfaceLink~new(csf, cv))
clis = .Listener~new
cv~listener = clis
cv~redraw
call check "painted: the title and the button's text", csf~said("Test") & csf~said("OK")
call check "units to pixels: the button's box", cv~pixelRect(btn)~makeString("L", " ") == "290 230 100 28"
cv~mouseDown(300, 235); cv~mouseUp(300, 235)
shook = cv~selection[1]; was = shook~rect~toString("L", " ")
shook~setRect(.array~of(shook~x + 1, shook~y + 1, shook~w, shook~h)); off = shook~rect~toString("L", " ")   -- off the grid of 4
cv~mouseDown(300, 235); cv~mouseMove(302, 236, "", .true); cv~mouseUp(302, 236)
call check "(v0.78) a click whose hand shook 2 pixels: a control off the grid stays where it is", shook~rect~toString("L", " ") == off & off \== was
shook~setRect(.array~of(shook~x - 1, shook~y - 1, shook~w, shook~h))
call check "a click selects the top item there; the listener told", cv~selection~items = 1 & cv~selection[1] == btn & clis~said == "selected btnOk"
cv~mouseDown(300, 235)
cv~mouseMove(300 - 13, 235 - 9, "", .true)    -- 6.5 and 4.5 units: snapped to the grid of 4
cv~mouseUp(300 - 13, 235 - 9)
call check "dragged: moved by whole grid steps, offered as MOVE", btn~x = 132 & btn~y = 96 & clis~said == "changed MOVE btnOk 140 100 132 96"
r = cv~pixelRect(btn)
cv~mouseDown(r[1] + r[3], r[2] + r[4])         -- the SE handle
cv~mouseMove(r[1] + r[3] + 16, r[2] + r[4] + 8, "", .true)
cv~mouseUp(r[1] + r[3] + 16, r[2] + r[4] + 8)
call check "the SE handle: the far edges moved 8 and 4 units, onto the grid (192, 116)", btn~w = 60 & btn~h = 20
clis~refuse = .true
cv~mouseDown(r[1] + 5, r[2] + 5); cv~mouseMove(r[1] + 45, r[2] + 5, "", .true); cv~mouseUp(r[1] + 45, r[2] + 5)
call check "the listener refuses a move: put back", btn~x = 132 & btn~y = 96
clis~refuse = .false
cv~mouseDown(20, 40)                           -- the empty form, top left: a band
cv~mouseMove(cv~px(95), cv~py(35), "", .true)
cv~mouseUp(cv~px(95), cv~py(35))
call check "a band selects what it touches (the entry field and the label)", cv~selection~items = 2 & cv~selection~hasItem(txt) & cv~selection~hasItem(lbl)
cv~mouseDown(cv~px(15), cv~py(15), "CONTROL"); cv~mouseUp(cv~px(15), cv~py(15))
call check "Ctrl+click takes one away", cv~selection~items = 1 & cv~selection[1] == lbl
cv~key(39)
call check "Right: moved one unit", lbl~x = 11
cv~key(40, .false, .true)
call check "Ctrl+Down: one grid step", lbl~y = 34
cv~key(39, .true)
call check "Shift+Right: one unit wider", lbl~w = 61
cv~key(65, .false, .true)
call check "Ctrl+A: all", cv~selection~items = 3
cv~select(.array~of(lbl, txt))
cv~align("LEFT")
call check "align LEFT to the primary (the last selected)", lbl~x = txt~x & clis~said~word(2) == "ALIGN"
cv~align("WIDTH")
call check "  same WIDTH", lbl~w = txt~w
call check "  an unknown way raises", raises('cv~align("DIAGONAL")', "cv", cv)
cv~select(txt)
cv~key(9)
call check "Tab: the next item (the label)", cv~selection[1] == lbl
cv~key(9, .true)
call check "  Shift+Tab: back", cv~selection[1] == txt
cv~key(46)
call check "Delete: the listener asked to remove it", clis~said == "delete txtName"
fx = cv~px(m~formW) + 3; fy = cv~py(m~formH) + 3
cv~mouseDown(fx, fy); cv~mouseMove(fx + 40, fy + 20, "", .true); cv~mouseUp(fx + 40, fy + 20)
call check "the form's handle: 20 and 10 units bigger, onto the grid, offered as FORM", m~formW = 220 & m~formH = 132 & clis~said~word(2) == "FORM"
cv~doubleClick(cv~px(12), cv~py(12))
call check "a double click: open", clis~said == "open txtName"
cv~dropKind("CHECKBOX", cv~px(41), cv~py(21))
call check "a kind dropped: the listener gets it at snapped units", clis~said == "drop CHECKBOX 40 20"
cv~setFocused(.true)
cv~select(lbl)
call check "Escape with a selection (focused): cleared", cv~takeEscape & cv~selection~items = 0
locked = m~add(.OodCanvasItem~new("grp", "GROUPBOX", 100, 10, 60, 40, "Group"))
locked~locked = .true
cv~select(locked)
call check "a locked item: no handles, not nudged", cv~handleAt(cv~px(160), cv~py(50)) == "" & \cv~nudge(1, 0) & locked~x = 100

say "t17_components:" checks - fails "of" checks "checks passed"
return fails <> 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

raises: procedure
  use arg code, name = "", obj = .nil
  if name \== "" then call value name, obj
  signal on syntax name raised
  interpret code
  return .false
raised:
  return .true

::requires "OodSplitter.cls"
::requires "OodPropertyGrid.cls"
::requires "OodFormCanvas.cls"
::requires "OodTestStandIns.cls"

::class Item
::attribute name
::method init
  use arg name
  self~name = name
::method placeAt
  return 0

::class Recorder                          -- a placer that writes down where things went
::method init
  expose placed
  placed = .directory~new
::method place
  expose placed
  use arg item, x, y, w, h
  if item~hasMethod("NAME") then k = item~name
  else k = "BAR" item~split~barId
  placed[k] = trunc(x) trunc(y) trunc(w) trunc(h)
::method at
  expose placed
  use arg item
  return placed[item~name]

::class Surface3 subclass StandInSurface    -- a surface of a given size, that can draw an ellipse and be moved
::method init
  expose w h
  use arg w, h
  self~init:super
::method clientRect
  expose w h
  return .StandInRect2~new(0, 0, w, h)
::method drawPie
  return 0
::method setRect
  return 0
::method said
  use arg word
  return self~texts~hasIndex(word)

::class FakeControl                       -- an in-place Edit or ComboBox
::attribute text
::attribute shown
::attribute allSelected
::attribute items
::method init
  self~text = ""; self~shown = .false; self~allSelected = .false; self~items = .array~new
::method moveTo
  return 0
::method resizeTo
  return 0
::method setText
  use arg t
  self~text = t
::method getText
  return self~text
::method show
  self~shown = .true
::method hide
  self~shown = .false
::method assignFocus
  return 0
::method select                           -- (Edit) select(1, 0): all; (ComboBox) select(text)
  use arg a, b = .nil
  if b == .nil then do; self~text = a; return; end
  self~allSelected = (a = 1 & (b = 0 | b = self~text~length + 1))
::method deleteAll
  self~items = .array~new
::method add
  use arg t
  self~items~append(t)
::method selected
  return self~text

::class Listener
::attribute said
::attribute refuse
::method init
  self~said = ""; self~refuse = ""
::method splitMoved
  use arg sp, split
  self~said = "split" split~barId
::method propertySelected
  use arg grid, prop
  if prop == .nil then self~said = "selected none"
  else self~said = "selected" prop~name
::method propertyChanging
  use arg grid, prop, new
  if self~refuse == prop~name then return "no, not" prop~name
  return .true
::method propertyChanged
  use arg grid, prop, old
  self~said = "changed" prop~name old
::method canvasSelected
  use arg cv, sel
  out = "selected"
  do it over sel; out = out it~id; end
  self~said = out
::method canvasChanging
  use arg cv, what, changes
  return self~refuse \== .true
::method canvasChanged
  use arg cv, what, changes
  out = "changed" what
  do c over changes
    if c[1] == .nil then out = out "form"
    else out = out c[1]~id c[2][1] c[2][2] c[3][1] c[3][2]
  end
  self~said = out
::method canvasOpen
  use arg cv, item
  self~said = "open" item~id
::method canvasDelete
  use arg cv, items
  out = "delete"
  do it over items; out = out it~id; end
  self~said = out
::method canvasDrop
  use arg cv, kind, x, y
  self~said = "drop" kind x y
