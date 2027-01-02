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

/* OodSurfaceDlg.cls -- the dialog's side of the designer's owner-drawn
   controls: mixins for a UserDialog.  Kept apart from the controls because
   it needs ooDialog.cls (.Mouse, .Point), and the controls are tested
   without a dialog.

     ::class MyDialog subclass UserDialog inherit OodSurfaceHost OodSplitterHost OodPropertyGridHost

   OodSurfaceHost       any OodSurfaceControl (the form canvas, a bar, the grid)
   OodSplitterHost      bars and resizes for an OodSplitter
   OodPropertyGridHost  the grid's surface, in-place Edit and ComboBox, scroll bar

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::requires "ooDialog.cls"
::requires "OodSurface.cls"
::requires "OodSplitter.cls"
::requires "OodPropertyGrid.cls"
::requires "OodFormCanvas.cls"

/* The dialog's side, for a UserDialog:
     ::class MyDialog subclass UserDialog inherit OodSurfaceHost
     defineDialog:  self~defineSurface(id, x, y, cx, cy, "name", proxyId)
     initDialog:    self~attachSurface(id, control, proxyId)
   proxyId 0: the control takes no keys. */
::class OodSurfaceHost public mixinclass Object
::method oodsfTable private unguarded
  expose oodsfTable
  if \var("OODSFTABLE") then oodsfTable = .directory~new
  return oodsfTable
::method defineSurface unguarded
  use strict arg id, x, y, cx, cy, name = "", proxyId = 0
  if proxyId > 0 then self~createEdit(proxyId, x + 1, y + 1, 1, 1, "MULTILINE WANTRETURN AUTOSCROLLH AUTOSCROLLV")
  self~createPushButton(id, x, y, cx, cy, "OWNER NOTAB", name)
::method attachSurface unguarded                    -- answers the control's link
  use strict arg id, control, proxyId = 0
  t = self~oodsfTable
  surface = self~newPushButton(id)
  link = .OodSurfaceLink~new(surface, control)
  t["S"id] = link
  self~connectDraw(id, "oodsf_draw")
  m = .Mouse~new(surface)
  link~mouse = m
  t["M"id] = m
  m~connectEvent("LBUTTONDOWN", "oodsf_down", .true)
  m~connectEvent("MOUSEMOVE", "oodsf_move", .true)
  m~connectEvent("LBUTTONUP", "oodsf_up", .true)
  m~connectEvent("LBUTTONDBLCLK", "oodsf_dbl", .true)
  m~connectEvent("RBUTTONUP", "oodsf_right", .true)
  m~connectEvent("MOUSEWHEEL", "oodsf_wheel", .true)
  if proxyId > 0 then do
    e = self~newEdit(proxyId)
    link~proxy = e
    t["P"proxyId] = link
    self~connectEditEvent(proxyId, "CHANGE", "oodsf_change")
    self~connectEditEvent(proxyId, "GOTFOCUS", "oodsf_focus")
    self~connectEditEvent(proxyId, "LOSTFOCUS", "oodsf_blur")
    e~connectKeyPress("oodsf_key", "ALL")
  end
  control~attach(link)
  return link
::method surfacesMoved unguarded          -- every surface drawn again (after a layout moved or resized them)
  t = self~oodsfTable
  do i over t~allIndexes
    if i~left(1) == "S" then t[i]~redraw
  end
::method surfaceShown unguarded           -- (v0.105) a surface's control shown or hidden
  use strict arg id, on
  link = self~oodsfTable["S"id]
  c = self~newPushButton(id)
  if on then do
    if link \== .nil then link~hidden = .false
    c~show
    return
  end
  if link \== .nil then if \link~hidden then do
    c~moveTo(0, 0); c~resizeTo(1, 1)      -- (what was drawn is a layer of its own in the browser and in Qt6, which stays over the other controls: made one dot first.  Who shows it again places it)
    link~redrawNow
    link~hidden = .true
  end
  c~hide
::method surfaceToClient unguarded                  -- a point of a surface in the dialog's client pixels: .array(x, y)
  use strict arg surface, x, y
  p = .Point~new(x, y)
  surface~mapWindowPoints(self~hwnd, p)
  return .array~of(p~x, p~y)
::method surfaceControl unguarded                   -- the control on a surface id, or .nil
  use strict arg id
  link = self~oodsfTable["S"id]
  if link == .nil then return .nil
  return link~control
-- Escape in a key proxy is also the dialog's IDCANCEL.  A dialog whose
-- controls should take Escape first (an open editor, a drag, a selection)
-- says so in its own cancel:
--     ::method cancel unguarded
--       if self~surfaceTookEscape then return 0
--       forward class (super)
-- (A mixin method is found after UserDialog's cancel, and an object-level
-- cancel that ran the class's one with run() hung ooRexx/WASM: so it is the
-- dialog's own line.)  A menu's Exit calls cancelNow, past the controls.
::method cancelNow unguarded
  self~oodsfTable["-CLOSING"] = .true
  return self~cancel
::method surfaceTookEscape unguarded
  t = self~oodsfTable
  if t["-CLOSING"] == .true then return .false
  do i over t~allIndexes
    if i~left(1) \== "S" then iterate
    if t[i]~control~takeEscape then return .true   -- (each control knows whether it had anything open)
  end
  return .false
::method oodsfByMouse private unguarded
  use strict arg mouse
  t = self~oodsfTable
  do i over t~allIndexes
    if i~left(1) \== "M" then iterate
    if t[i] == mouse then return t["S"i~substr(2)]
  end
  return .nil
::method oodsfKeys private unguarded
  use strict arg state
  k = ""
  if state~caselessPos("shift") > 0 then k = k "SHIFT"
  if state~caselessPos("control") > 0 then k = k "CONTROL"
  return k~strip
::method oodsf_draw unguarded
  use arg id, lp, drawObj, itemID, flags, dc
  link = self~oodsfTable["S"id]
  if link \== .nil then link~paintInto(dc)
  return .true
::method oodsf_down unguarded
  use arg state, pt, mouse
  link = self~oodsfByMouse(mouse)
  if link == .nil then return 0
  link~focus                              -- (no capture here: a control takes the mouse when a drag starts, link~capture)
  .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~pointerDown(pt~x, pt~y, self~oodsfKeys(state)); .OodSurfaceLink~unhold
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_move unguarded
  use arg state, pt, mouse
  link = self~oodsfByMouse(mouse)
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~pointerMove(pt~x, pt~y, self~oodsfKeys(state), state~caselessPos("lbutton") > 0); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_up unguarded
  use arg state, pt, mouse
  link = self~oodsfByMouse(mouse)
  mouse~releaseCapture
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~pointerUp(pt~x, pt~y, self~oodsfKeys(state)); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_dbl unguarded
  use arg state, pt, mouse
  mouse~releaseCapture                    -- (the page: a capture left from the double click's second press blocked the next click elsewhere)
  link = self~oodsfByMouse(mouse)
  if link \== .nil then link~focus        -- (v0.110: as with any press; found by the Qt6 chat)
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~doubleClick(pt~x, pt~y, self~oodsfKeys(state)); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_right unguarded
  use arg state, pt, mouse
  link = self~oodsfByMouse(mouse)
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~rightClick(pt~x, pt~y, self~oodsfKeys(state)); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_wheel unguarded
  use arg state, pt, mouse, delta
  link = self~oodsfByMouse(mouse)
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~wheel(delta, self~oodsfKeys(state)); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_key unguarded
  use arg code, shift, control, alt, info, ctl
  if ctl == .nil then return 0
  link = self~oodsfTable["P"ctl~id]
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~key(code, shift, control, alt); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_change unguarded           -- typed characters: given to the control, then the proxy emptied
  use arg wParam
  link = self~oodsfTable["P"wParam // 65536]
  if link == .nil then return 0
  t = link~proxy~getText
  if t == "" then return 0
  link~proxy~setText("")
  t = t~changeStr("0d"x, "")~changeStr("0a"x, "")~changeStr("09"x, "")
  if t \== "" then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~typed(t); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_focus unguarded
  use arg wParam
  link = self~oodsfTable["P"wParam // 65536]
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~setFocused(.true); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate
::method oodsf_blur unguarded
  use arg wParam
  link = self~oodsfTable["P"wParam // 65536]
  if link \== .nil then do; .OodSurfaceLink~hold; signal on syntax name oodsfEnd; link~control~setFocused(.false); .OodSurfaceLink~unhold; end
  return 0
oodsfEnd:                                 -- (the event failed: its paints are still let go, and the failure passed on)
  .OodSurfaceLink~unhold
  raise propagate

/* The dialog's side, for a UserDialog that inherits OodSurfaceHost and this:
   bars defined with the dialog, a splitter attached after.
     defineDialog:  self~defineSplitBar(barId)          (one per split with a bar)
     initDialog:    self~attachSplitter(splitter)       (lays out, follows resizes) */
::class OodSplitterHost public mixinclass Object      -- with OodSurfaceHost: inherit OodSurfaceHost OodSplitterHost
::method defineSplitBar unguarded                   -- name: the bar's (invisible) text, for tests to find it
  use strict arg id, name = ""
  self~defineSurface(id, 0, 0, 2, 2, name)
::method attachSplitter unguarded
  expose oodspSplitters
  use strict arg splitter
  if \var("OODSPSPLITTERS") then do
    oodspSplitters = .array~new
    self~connectResize("oodsp_resize")
  end
  oodspSplitters~append(splitter)
  splitter~host = self
  do s over splitter~splits
    if s~barId > 0 then self~attachSurface(s~barId, .OodSplitBar~new(s, splitter))
  end
  r = self~clientRect
  splitter~layoutClient(r~right - r~left, r~bottom - r~top)
  return splitter
::method oodsp_resize unguarded
  expose oodspSplitters
  if \var("OODSPSPLITTERS") then return 0
  r = self~clientRect
  do s over oodspSplitters
    s~layoutClient(r~right - r~left, r~bottom - r~top)
  end
  return 0

/* The dialog's side, for a UserDialog that inherits OodSurfaceHost and this. */
::class OodPropertyGridHost public mixinclass Object
::method oodpgTable private unguarded
  expose oodpgTable
  if \var("OODPGTABLE") then oodpgTable = .directory~new
  return oodpgTable
::method definePropertyGrid unguarded               -- at defineDialog; barId 0: no scroll bar (the wheel and keys still scroll)
  use strict arg id, x, y, cx, cy, proxyId, editId, comboId, barId = 0, name = ""
  w = cx
  if barId > 0 then do
    w = cx - 9
    self~createScrollBar(barId, x + w, y, 9, cy, "VERTICAL")
  end
  self~createEdit(editId, x, y, 1, 1, "MULTILINE WANTRETURN AUTOSCROLLH")   -- one line high; MULTILINE so Enter does not press OK
  self~createComboBox(comboId, x, y, 1, 60, "LIST VSCROLL")
  self~defineSurface(id, x, y, w, cy, name, proxyId)
  self~oodpgTable["D"id] = .array~of(proxyId, editId, comboId, barId)
::method attachPropertyGrid unguarded
  use strict arg id, grid
  t = self~oodpgTable
  ids = t["D"id]
  if ids == .nil then raise syntax 93.900 array ("attachPropertyGrid: no definePropertyGrid for" id)
  grid~dialog = self
  e = self~newEdit(ids[2]); e~hide
  c = self~newComboBox(ids[3]); c~hide
  grid~editControl = e; grid~comboControl = c
  t["E"ids[2]] = grid; t["C"ids[3]] = grid
  e~connectKeyPress("oodpg_editKey", "ALL")
  self~connectEditEvent(ids[2], "LOSTFOCUS", "oodpg_editBlur")
  self~connectComboBoxEvent(ids[3], "SELENDOK", "oodpg_comboPick")
  if ids[4] > 0 then do
    grid~scrollBar = self~newScrollBar(ids[4])
    t["B"ids[4]] = grid
    self~connectAllSBEvents(ids[4], "oodpg_scroll", 0, 0, 0)
  end
  self~attachSurface(id, grid, ids[1])
  grid~syncBar
  return grid
::method oodpg_editKey unguarded
  use arg code, shift, control, alt, info, ctl
  if ctl == .nil then return 0
  grid = self~oodpgTable["E"ctl~id]
  if grid \== .nil then grid~editKey(code)
  return 0
::method oodpg_editBlur unguarded         -- the Edit lost the keys: what it holds is kept (if it is valid)
  use arg wParam
  grid = self~oodpgTable["E"wParam // 65536]
  if grid == .nil then return 0
  if grid~editing \== .nil then if grid~editingWith(grid~editControl) then grid~commitEdit
  return 0
::method oodpg_comboPick unguarded
  use arg wParam
  grid = self~oodpgTable["C"wParam // 65536]
  if grid \== .nil then if grid~editing \== .nil then grid~commitEdit
  return 0
::method oodpg_scroll unguarded
  use arg wParam, lParam
  t = self~oodpgTable
  grid = .nil
  do i over t~allIndexes
    if i~left(1) == "B" then grid = t[i]
  end
  if grid \== .nil then grid~scrollEvent(wParam // 65536, wParam % 65536)
  return 0
