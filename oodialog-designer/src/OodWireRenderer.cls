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

/* OodWireRenderer.cls -- Wire Direct Linux's renderer, ported from GTK4 to
   ooDialog: the same renderer contract (wire_renderer.h, ABI 4) in ooRexx,
   the semantic UI tree projected into plain upstream ooDialog controls, so a
   Wire application runs on Windows ooDialog, ooDialog/WASM in a page and
   the Linux Qt6 renderer.  As in the GTK renderer, no toolkit object leaves
   it: it reports semantic events (source, trigger, detail) and takes
   properties and list ranges.
   Architecture: Tom Dyer.  Wire Direct Linux and its GTK4 renderer (what
   this follows): ChatGPT.  This port: Claude (Opus 5.5).

   The contract (handles are the loader's numbers):
     create(h, kind, parentH)        setProperty(h, key, value) -> "" | "ENOTSUP"
     remove(h) -> "ENOTSUP" (as GTK)  setDispatch(target): target~wireEvent(
                                      sourceId, trigger, detailKey, detailValue)
     bindList(h, source): source~count and source~range(start, count), which
                answers rows: directories IDENTITY STABLE FROM SUBJECT DATE
     showListRange(h, start, count)  setListRowProperty(h, stableId, key, value)
     run                             the window, modal, until it is closed
   The projection, kind by kind (GTK -> ooDialog):
     Window       the dialog: title, width, height (pixels)
     Split        two parts and a bar the user drags (OodSplitter): GTK's
                  horizontal paned is side by side; position in pixels
     Stack        its children one under another; Label 22 pixels high,
                  Button 28, TextInput 24, the rest share what is left
     Scroll       its child, filling it
     Label, Button, TextInput, Document (a read-only multi-line edit)
     VirtualList  a report list view (Subject, From, Date) holding the
                  resident window, and beside it a scroll bar whose range is
                  the backing collection: moving it reports RangeRequested
                  (start, count); the application's window authority answers
                  with showListRange.  A row chosen reports SelectionChanged
                  (identity = the row's stable application identity).
     Click on a Button reports Click.  A TextInput's text changed by the
     user reports Changed (value = the text): an addition to the GTK
     renderer, which reports none, so the model can hold what was typed.
   Properties: id, text, value, title, width, height, visible, enabled,
   expand, orientation, position; others answer ENOTSUP, as in GTK.
   Limitation of this cut: a Split is placed as the Window's child or a
   Split's part, not inside a Stack or Scroll.                               */

::class OodWireRenderer public
::attribute dialog get                     -- the OodWireDialog while it runs
::attribute dispatch get
::method init
  expose nodes order dispatch dialog
  nodes = .table~new                       -- handle -> directory: KIND PARENT CHILDREN PROPS SOURCE START COUNT ROWS ID
  order = .array~new
  dispatch = .nil
  dialog = .nil
::method node
  expose nodes
  use strict arg h
  return nodes[h]
::method handles
  expose order
  return order~copy
::method create
  expose nodes order
  use strict arg h, kind, parentH = 0
  if .OodWireDefinition~kinds~wordPos(kind) = 0 then raise syntax 88.900 array("WIRE_KIND_UNKNOWN", kind)
  if nodes~hasIndex(h) then raise syntax 88.900 array("WIRE_HANDLE_DUPLICATE", h)
  n = .directory~new
  n["KIND"] = kind; n["H"] = h; n["PARENT"] = parentH; n["CHILDREN"] = .array~new
  n["PROPS"] = .directory~new; n["ID"] = ""; n["ROWS"] = .array~new; n["START"] = 0; n["COUNT"] = 0
  if parentH \= 0 then do
    p = nodes[parentH]
    if p == .nil then raise syntax 88.900 array("WIRE_PARENT_UNKNOWN", parentH)
    if p["KIND"] == "Split" & p["CHILDREN"]~items >= 2 then raise syntax 88.900 array("WIRE_SPLIT_FULL", parentH)
    p["CHILDREN"]~append(h)
  end
  nodes[h] = n
  order~append(h)
  return ""
::method setProperty
  expose nodes dialog
  use strict arg h, key, value
  n = nodes[h]
  if n == .nil then raise syntax 88.900 array("WIRE_HANDLE_UNKNOWN", h)
  if value == .nil then value = ""
  value = value~string
  k = n["KIND"]
  select
    when key == "id" then n["ID"] = value
    when key == "visible" | key == "enabled" | key == "expand" then do
      if wordPos(value, "true false 1 0") = 0 then raise syntax 88.900 array("WIRE_PROPERTY_INVALID", key, value)
    end
    when key == "text" | key == "value" then
      if wordPos(k, "Label Button TextInput Document") = 0 then return "ENOTSUP"
    when key == "title" then if k \== "Window" then return "ENOTSUP"
    when key == "width" | key == "height" then
      if \value~dataType("W") | value <= 0 then raise syntax 88.900 array("WIRE_PROPERTY_INVALID", key, value)
    when key == "orientation" | key == "position" then if k \== "Split" then return "ENOTSUP"
    otherwise return "ENOTSUP"
  end
  n["PROPS"][key] = value
  if dialog \== .nil then dialog~apply(n, key, value)
  return ""
::method remove
  return "ENOTSUP"
::method setDispatch
  expose dispatch
  use strict arg target
  dispatch = target
  return ""
::method bindList
  expose nodes
  use strict arg h, source
  n = nodes[h]
  if n == .nil then raise syntax 88.900 array("WIRE_HANDLE_UNKNOWN", h)
  if n["KIND"] \== "VirtualList" then raise syntax 88.900 array("WIRE_NOT_A_LIST", h)
  n["SOURCE"] = source
  return ""
::method showListRange
  expose nodes dialog
  use strict arg h, start, count
  n = nodes[h]
  if n == .nil then raise syntax 88.900 array("WIRE_HANDLE_UNKNOWN", h)
  if n["KIND"] \== "VirtualList" | n["SOURCE"] == .nil then raise syntax 88.900 array("WIRE_LIST_UNBOUND", h)
  if count < 1 | count > 512 then raise syntax 88.900 array("WIRE_RANGE_INVALID", count)
  total = n["SOURCE"]~count
  start = max(0, min(start, max(0, total - 1)))
  avail = max(0, min(count, total - start))
  rows = .array~new
  if avail > 0 then rows = n["SOURCE"]~range(start, avail)
  if rows~items > avail then raise syntax 88.900 array("WIRE_RANGE_OVERRUN", h)
  n["ROWS"] = rows; n["START"] = start; n["COUNT"] = count; n["TOTAL"] = total
  if dialog \== .nil then dialog~fillList(n)
  return ""
::method setListRowProperty                -- one already-visible row, by its stable identity: from, subject or date
  expose nodes dialog
  use strict arg h, stableId, key, value
  n = nodes[h]
  if n == .nil then raise syntax 88.900 array("WIRE_HANDLE_UNKNOWN", h)
  if wordPos(key~upper, "FROM SUBJECT DATE") = 0 then return "ENOTSUP"
  do i = 1 to n["ROWS"]~items
    r = n["ROWS"][i]
    if r["STABLE"] == stableId then do
      r[key~upper] = value
      if dialog \== .nil then dialog~fillList(n)
      return ""
    end
  end
  return "ESTATE"                          -- not a visible row: nothing fetched, nothing changed
::method report unguarded                  -- from the dialog: a semantic event, to the dispatch target
  expose dispatch
  use strict arg source, trigger, detailKey = "", detailValue = .nil
  if dispatch == .nil then return
  dispatch~wireEvent(source, trigger, detailKey, detailValue)
::method rootWindow
  expose nodes order
  do h over order
    if nodes[h]["KIND"] == "Window" & nodes[h]["PARENT"] = 0 then return nodes[h]
  end
  raise syntax 88.900 array("WIRE_WINDOW_REQUIRED")
::method run
  expose dialog
  win = self~rootWindow
  dialog = self~makeDialog(win)
  dialog~execute("SHOWTOP")
  dialog = .nil
  return ""
::method makeDialog                        -- a subclass may give a subclass of OodWireDialog (tests)
  use strict arg win
  return .OodWireDialog~new(self, win)

/* The window: a UserDialog with a control per element, laid out by the
   tree through OodSplitter. */
::class OodWireDialog public subclass UserDialog inherit OodSurfaceHost OodSplitterHost
::attribute renderer get
::attribute win get
::attribute ctlIds get                     -- handle -> control id (and handle + "SB" -> the list's scroll bar)
::method init
  expose renderer win ctlIds byCtl next
  use strict arg renderer, win
  ctlIds = .table~new
  byCtl = .table~new                      -- control id -> handle
  next = 1000
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  w = win["PROPS"]["width"]; if w == .nil then w = 800
  h = win["PROPS"]["height"]; if h == .nil then h = 600
  t = win["PROPS"]["title"]; if t == .nil then t = "Wire"
  self~create(10, 10, max(120, w * 2 % 3), max(80, h * 8 % 13), t, "CENTER THICKFRAME")
::method newId private
  expose next
  next += 1
  return next
::method defineDialog
  expose renderer ctlIds byCtl
  do h over renderer~handles
    n = renderer~node(h)
    p = n["PROPS"]
    text = p["text"]; if text == .nil then text = ""
    value = p["value"]; if value == .nil then value = ""
    id = 0
    select
      when n["KIND"] == "Label" then do
        id = self~newId; self~createStaticText(id, 0, 0, 10, 10, "", text)
      end
      when n["KIND"] == "Button" then do
        id = self~newId; self~createPushButton(id, 0, 0, 10, 10, "", text, "wireClick")
      end
      when n["KIND"] == "TextInput" then do
        id = self~newId; self~createEdit(id, 0, 0, 10, 10, "AUTOSCROLLH")
      end
      when n["KIND"] == "Document" then do
        id = self~newId; self~createEdit(id, 0, 0, 10, 10, "MULTILINE READONLY VSCROLL")
      end
      when n["KIND"] == "VirtualList" then do
        id = self~newId; self~createListView(id, 0, 0, 10, 10, "REPORT SINGLESEL SHOWSELALWAYS")
        sb = self~newId; self~createScrollBar(sb, 0, 0, 10, 10, "VERTICAL")
        ctlIds[h"SB"] = sb; byCtl[sb] = h
      end
      when n["KIND"] == "Split" then do
        id = self~newId; self~defineSplitBar(id, "bar"h)
      end
      otherwise nop
    end
    if id \= 0 then do; ctlIds[h] = id; byCtl[id] = h; end
  end
::method initDialog
  expose renderer ctlIds win
  do h over renderer~handles
    n = renderer~node(h)
    id = ctlIds[h]
    if n["KIND"] == "VirtualList" then do
      lv = self~newListView(id)
      lv~insertColumn(0, "Subject", 160)   -- Subject first: a narrow pane (a folder list) still shows its rows
      lv~insertColumn(1, "From", 140)
      lv~insertColumn(2, "Date", 80)
      self~connectListViewEvent(id, "SELECTCHANGED", "wireSelect")
      self~connectAllSBEvents(ctlIds[h"SB"], "wireScroll", 0, 0, 0)
      self~fillList(n)
    end
    if n["KIND"] == "TextInput" then self~connectEditEvent(id, "CHANGE", "wireChange")
    if n["KIND"] == "TextInput" | n["KIND"] == "Document" then do
      v = n["PROPS"]["value"]
      if v == .nil then v = n["PROPS"]["text"]
      if v \== .nil then do
        self~setSetting(.true)
        self~newEdit(id)~setText(v~changeStr("0a"x, "0d0a"x))
        self~setSetting(.false)
      end
    end
    do key over .array~of("visible", "enabled")
      if n["PROPS"]~hasIndex(key) then self~apply(n, key, n["PROPS"][key])
    end
  end
  first = win["CHILDREN"]
  if first~items = 0 then return
  sp = .OodSplitter~new(self~part(renderer~node(first[1])))
  sp~margins = "4 4 4 4"
  self~attachSplitter(sp)
::method part private                      -- the layout tree: a Split, or a pane holding the element's box
  expose renderer ctlIds
  use strict arg n
  if n["KIND"] == "Split" then do
    kids = n["CHILDREN"]
    if kids~items = 0 then return .OodSplitPane~new("empty")
    if kids~items = 1 then return self~part(renderer~node(kids[1]))
    dir = "V"
    if n["PROPS"]["orientation"] == "vertical" then dir = "H"
    pos = n["PROPS"]["position"]
    if pos == .nil then pos = 0.5
    s = .OodSplit~new(dir, self~part(renderer~node(kids[1])), self~part(renderer~node(kids[2])), pos, ctlIds[n["H"]])
    s~minFirst = 40; s~minSecond = 40
    return s
  end
  pane = .OodSplitPane~new("p"n["H"])
  pane~fill(.OodWireBox~new(self, n), 0)
  return pane
::method setSetting private
  expose setting
  use strict arg setting
::method controlOf                         -- a handle's control object, or .nil
  expose ctlIds renderer
  use strict arg h
  id = ctlIds[h]
  if id == .nil then return .nil
  k = renderer~node(h)["KIND"]
  select
    when k == "Label" then return self~newStatic(id)
    when k == "Button" then return self~newPushButton(id)
    when k == "TextInput" | k == "Document" then return self~newEdit(id)
    when k == "VirtualList" then return self~newListView(id)
    otherwise return .nil
  end
::method scrollBarOf
  expose ctlIds
  use strict arg h
  return self~newScrollBar(ctlIds[h"SB"])
::method apply unguarded                   -- a property set while the window is up
  use strict arg n, key, value
  c = self~controlOf(n["H"])
  select
    when key == "title" then self~setTitle(value)
    when key == "text" | key == "value" then do
      if c == .nil then return
      if n["KIND"] == "TextInput" | n["KIND"] == "Document" then do
        self~setSetting(.true)
        c~setText(value~changeStr("0a"x, "0d0a"x))
        self~setSetting(.false)
      end
      else c~setText(value)
    end
    when key == "visible" then do
      if c == .nil then return
      if value == "true" | value == "1" then c~show
      else c~hide
    end
    when key == "enabled" then do
      if c == .nil then return
      if value == "true" | value == "1" then c~enable
      else c~disable
    end
    otherwise nop
  end
::method fillList unguarded               -- the resident rows, and the scroll bar over the backing collection
  use strict arg n
  lv = self~controlOf(n["H"])
  if lv == .nil then return
  lv~deleteAll
  do r over n["ROWS"]
    lv~addRow( , , r["SUBJECT"], r["FROM"], r["DATE"])
  end
  sb = self~scrollBarOf(n["H"])
  total = n["TOTAL"]; if total == .nil then total = 0
  top = self~barTop(n)
  sb~setRange(0, top)
  sb~setPos(self~toBar(n, n["START"]))
::method barTop private                    -- a scroll bar's positions are 16-bit: the backing starts, scaled
  use strict arg n
  total = n["TOTAL"]; if total == .nil then total = 0
  last = max(0, total - n["COUNT"])
  return min(last, 65535)
::method toBar private
  use strict arg n, start
  last = max(0, n["TOTAL"] - n["COUNT"])
  if last <= 65535 then return start
  return start * 65535 % last
::method fromBar private
  use strict arg n, pos
  last = max(0, n["TOTAL"] - n["COUNT"])
  if last <= 65535 then return pos
  return pos * last % 65535
::method wireClick unguarded
  use arg wParam, lParam
  h = self~handleOf(wParam // 65536)
  if h == .nil then return 0
  self~renderer~report(self~semanticId(h), "Click")
  return 0
::method wireChange unguarded              -- the user's text, as Changed(value)
  expose setting
  use arg wParam, lParam
  if setting == .true then return 0          -- a property set by the program is not the user's change
  h = self~handleOf(wParam // 65536)
  if h == .nil then return 0
  text = self~controlOf(h)~getText
  self~renderer~node(h)["PROPS"]["value"] = text
  self~renderer~report(self~semanticId(h), "Changed", "value", text)
  return 0
::method wireSelect unguarded              -- (id, item, state): a row chosen -> SelectionChanged(identity)
  use arg id, item, state
  if state~caselessPos("UNSELECTED") > 0 then return 0
  h = self~handleOf(id)
  if h == .nil then return 0
  n = self~renderer~node(h)
  if item < 0 | item >= n["ROWS"]~items then return 0
  stable = n["ROWS"][item + 1]["STABLE"]
  if stable == .nil | stable == "" then return 0
  self~renderer~report(self~semanticId(h), "SelectionChanged", "identity", stable)
  return 0
::method wireScroll unguarded             -- the backing position moved: demand, not a decision
  use arg wParam, lParam
  self~scrollEvent(self~listOfBar(lParam), wParam // 65536, wParam % 65536)
  return 0
::method scrollEvent unguarded             -- (also tests) an SB_ code and position on a list's bar
  use strict arg h, code, pos = 0
  if h == .nil then return
  n = self~renderer~node(h)
  start = n["START"]; count = n["COUNT"]
  last = max(0, n["TOTAL"] - count)
  select
    when code = 0 then want = start - 1
    when code = 1 then want = start + 1
    when code = 2 then want = start - count
    when code = 3 then want = start + count
    when code = 4 | code = 5 then want = self~fromBar(n, pos)
    when code = 6 then want = 0
    when code = 7 then want = last
    otherwise return
  end
  want = max(0, min(want, last))
  if want = start then return
  self~renderer~report(self~semanticId(h), "RangeRequested", "start", want)
::method listOfBar private
  expose ctlIds renderer
  use strict arg lParam
  only = .nil; seen = 0
  do h over renderer~handles
    sbId = ctlIds[h"SB"]
    if sbId == .nil then iterate
    seen += 1; only = h
    if self~sameHandle(self~newScrollBar(sbId)~hwnd, lParam) then return h
  end
  if seen = 1 then return only
  return .nil
::method sameHandle private
  use strict arg a, b
  a = a~string~upper; b = b~string~upper
  if a~left(2) == "0X" then a = a~substr(3)
  if b~left(2) == "0X" then b = b~substr(3)
  return a~strip("L", "0") == b~strip("L", "0")
::method handleOf private
  expose byCtl
  use strict arg id
  return byCtl[id]
::method semanticId                       -- an element's semantic id; its handle if it has none
  use strict arg h
  id = self~renderer~node(h)["ID"]
  if id == "" then return h
  return id

/* An element's place: a box that lays out its control, or its children. */
::class OodWireBox public
::method init
  expose dlg n
  use strict arg dlg, n
::method placeAt unguarded
  expose dlg n
  use strict arg x, y, w, h
  r = dlg~renderer
  k = n["KIND"]
  select
    when k == "Stack" then do
      kids = n["CHILDREN"]
      fixed = 0; flex = 0
      do c over kids
        hh = self~fixedHeight(r~node(c))
        if hh = 0 then flex += 1
        else fixed += hh + 4
      end
      share = 0
      if flex > 0 then share = max(20, (h - fixed) % flex)
      cy = y
      do c over kids
        cn = r~node(c)
        hh = self~fixedHeight(cn)
        if hh = 0 then hh = share
        .OodWireBox~new(dlg, cn)~placeAt(x, cy, w, hh)
        cy += hh + 4
      end
    end
    when k == "Scroll" then do
      do c over n["CHILDREN"]
        .OodWireBox~new(dlg, r~node(c))~placeAt(x, y, w, h)
      end
    end
    when k == "VirtualList" then do
      sb = 16
      lv = dlg~controlOf(n["H"])
      lv~moveTo(x, y); lv~resizeTo(max(10, w - sb), h)
      b = dlg~scrollBarOf(n["H"])
      b~moveTo(x + w - sb, y); b~resizeTo(sb, h)
    end
    otherwise do
      c = dlg~controlOf(n["H"])
      if c \== .nil then do; c~moveTo(x, y); c~resizeTo(max(10, w), max(10, h)); end
    end
  end
::method fixedHeight private               -- a Stack child's height: Labels, Buttons and inputs keep theirs
  use strict arg cn
  hp = cn["PROPS"]["height"]
  if hp \== .nil then return hp
  if cn["PROPS"]["expand"] == "true" then return 0
  select
    when cn["KIND"] == "Label" then return 22
    when cn["KIND"] == "Button" then return 28
    when cn["KIND"] == "TextInput" then return 24
    otherwise return 0
  end

::requires "ooDialog.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodSplitter.cls"
::requires "OodWireDefinition.cls"
