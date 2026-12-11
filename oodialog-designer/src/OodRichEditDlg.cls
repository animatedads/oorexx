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

/* OodRichEditDlg.cls -- OodRichEdit bound to an ooDialog dialog: the
   controls made in defineDialog, the events (the proxy's CHANGE and keys,
   the surface's draw and mouse) passed to the editor they are for.  It
   requires ooDialog.cls, for the Mouse class; OodRichEdit.cls does not.
   Design: docs/RICHEDIT.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).                                                  */

/* OodRichEditHost: mix into the dialog class (... subclass UserDialog
   inherit OodRichEditHost).  It makes the controls in defineDialog, binds
   them in initDialog, and passes every event to the editor it is for. */
::class OodRichEditHost public mixinclass Object
::method oodreTable private
  expose oodreEditors
  if \var("OODREEDITORS") then oodreEditors = .directory~new
  return oodreEditors
-- in defineDialog: the surface (an owner-drawn push button that takes no
-- Tab stop) and the proxy (a multi-line edit with WANTRETURN, one dialog
-- unit square, under the surface's top-left corner).  Sizes in dialog units.
-- name: the surface button's text.  Never shown (the editor paints over
-- it), it names the editor to an accessibility reader and to a test's steps.
-- vbarId, hbarId: ids for a vertical and a horizontal scroll bar along the
-- right and bottom edges (0: none); the surface is what is left.
::method defineRichEdit
  use strict arg viewId, proxyId, x, y, cx, cy, name = "", vbarId = 0, hbarId = 0
  sb = 9                                  -- a scroll bar's thickness, in dialog units
  w = cx; h = cy
  if vbarId > 0 then w -= sb
  if hbarId > 0 then h -= sb
  self~createEdit(proxyId, x + 1, y + 1, 1, 1, "MULTILINE WANTRETURN AUTOSCROLLH AUTOSCROLLV")
  self~createPushButton(viewId, x, y, w, h, "OWNER NOTAB", name)
  if vbarId > 0 then self~createScrollBar(vbarId, x + w, y, sb, h, "VERTICAL")
  if hbarId > 0 then self~createScrollBar(hbarId, x, y + h, w, sb, "HORIZONTAL")
-- in initDialog: the editor, its events connected
::method richEdit
  use strict arg viewId, proxyId, vbarId = 0, hbarId = 0
  self~oodreGuardCancel
  self~oodreConnectDropFiles
  surface = self~newPushButton(viewId)
  edit = self~newEdit(proxyId)
  proxy = .OodEditProxy~new(edit)
  ed = .OodEditor~new(surface, proxy)
  t = self~oodreTable
  t["V"viewId] = ed; t["P"proxyId] = ed; t["C"viewId] = surface
  self~connectEditEvent(proxyId, "CHANGE", "oodre_change")
  self~connectEditEvent(proxyId, "GOTFOCUS", "oodre_focus")
  self~connectEditEvent(proxyId, "LOSTFOCUS", "oodre_blur")
  vbar = .nil; hbar = .nil
  if vbarId > 0 then do
    vbar = self~newScrollBar(vbarId)
    t["SV"vbarId] = ed
    self~connectAllSBEvents(vbarId, "oodre_vscroll", 0, 0, 0)
  end
  if hbarId > 0 then do
    hbar = self~newScrollBar(hbarId)
    t["SH"hbarId] = ed
    self~connectAllSBEvents(hbarId, "oodre_hscroll", 0, 0, 0)
  end
  self~connectDraw(viewId, "oodre_draw")
  edit~connectKeyPress("oodre_key", "ALL")
  m = .Mouse~new(surface)
  t["M"viewId] = m
  m~connectEvent("LBUTTONDOWN", "oodre_down")
  m~connectEvent("MOUSEMOVE", "oodre_move")
  m~connectEvent("LBUTTONUP", "oodre_up")
  m~connectEvent("LBUTTONDBLCLK", "oodre_dbl")
  m~connectEvent("MOUSEWHEEL", "oodre_wheel")
  ed~setFocused(.false)                  -- until the proxy says it has the keyboard
  ed~setScrollBars(vbar, hbar)
  ed~after
  proxy~focus
  return ed
::method richEditFor                      -- the editor of a control id (view or proxy)
  use strict arg id
  t = self~oodreTable
  if t~hasIndex("V"id) then return t["V"id]
  return t["P"id]
::method oodreByMouse private
  use strict arg mouse
  t = self~oodreTable
  do i over t~allIndexes
    if i~left(1) \== "M" then iterate
    if t[i] == mouse then return t["V"i~substr(2)]
  end
  return .nil
-- Escape in the proxy is also the dialog's IDCANCEL.  A method of the
-- mixin is found after the dialog's superclass's (UserDialog's cancel wins),
-- so richEdit gives this dialog object a cancel of its own (once): an editor that had a list,
-- a tooltip, the find bar or a drag open takes the Escape, and the dialog
-- stays; otherwise the dialog's class cancel runs as before.
::method richEditTookEscape
  t = self~oodreTable
  do i over t~allIndexes
    if i~left(1) == "V" then if t[i]~takeEscape then return .true
  end
  return .false
::method oodreGuardCancel private
  expose oodreCancelSet
  if var("OODRECANCELSET") then return
  oodreCancelSet = .true
  self~oodreTable["-CANCEL"] = self~instanceMethod("CANCEL")   -- the one it had: run when no editor takes the Escape
  self~setMethod("CANCEL", .array~of("if self~richEditTookEscape then return 0", -
    "self~run(self~oodreTable['-CANCEL'], 'A', arg(1, 'A'))", "if var('RESULT') then return result"), "OBJECT")
-- Files dropped from the desktop.  Upstream ooDialog has no such event
-- yet: connectDropFiles is proposed to RexxLA (upstream/ in this package,
-- with the Windows patch), and asked of ooDialog/WASM and the Qt renderer.
-- Where the dialog has it, richEdit connects it once; files dropped on an
-- editor go to its drop handlers, others to the dialog's own onDropFiles,
-- if it has one.  A dialog that connects connectDropFiles itself (its
-- connection is found first) passes them on with richEditDropFiles.
::method oodreConnectDropFiles private
  expose oodreDropsSet
  if var("OODREDROPSSET") then return
  oodreDropsSet = .true
  if \self~hasMethod("CONNECTDROPFILES") then return
  self~connectDropFiles("oodre_dropFiles")
::method oodre_dropFiles unguarded
  use arg files, point, id = 0, control = .nil
  if self~richEditDropFiles(files, point) then return 0
  if self~hasMethod("ONDROPFILES") then return self~onDropFiles(files, point, id, control)
  return 0
::method richEditDropFiles                -- files (an Array of names) at point (dialog client coordinates): .true if an editor took them
  use strict arg files, point
  hit = self~oodreEditorAt(self, point~x, point~y)
  if hit == .nil then return .false
  done = hit[1]~dropAt(hit[2], hit[3], .OodDropPayload~new("FILES", files, "desktop"))
  if done then hit[1]~proxy~focus
  return done
::method oodre_change unguarded
  use arg wParam
  ed = self~richEditFor(wParam // 65536)
  if ed == .nil then return 0
  ed~proxyChanged(ed~proxy~getText)
  return 0
::method oodre_key unguarded
  use arg code, shift, control, alt, info, ctl
  if ctl == .nil then return 0
  ed = self~richEditFor(ctl~id)
  if ed \== .nil then ed~key(code, shift, control, alt)
  return 0
::method oodre_draw unguarded
  use arg id
  ed = self~richEditFor(id)
  if ed \== .nil then if ed~view \== .nil then ed~view~paintAll
  return .true
::method oodre_down unguarded
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  if ed == .nil then return 0
  mouse~capture
  ed~mouseDown(point~x, point~y, state~caselessPos("shift") > 0)
  ed~proxy~focus
  return 0
::method oodre_move unguarded
  expose oodreTarget
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  if ed == .nil then return 0
  if state~caselessPos("lbutton") = 0 then do; ed~mouseHover(point~x, point~y); return 0; end   -- no button: a tooltip, maybe
  if ed~draggingSelection then do         -- the selection dragged: over another editor of the dialog?
    hit = self~oodreEditorAt(self~oodreSurfaceOf(ed), point~x, point~y, ed)
    if \var("OODRETARGET") then oodreTarget = .nil
    if oodreTarget \== .nil then do        -- (Rexx evaluates both sides of |: no hit[1] when hit is .nil)
      gone = (hit == .nil)
      if \gone then gone = (hit[1] \== oodreTarget)
      if gone then oodreTarget~dragLeave
    end
    if hit \== .nil then do
      oodreTarget = hit[1]
      ed~dragLeave
      oodreTarget~dragOver(hit[2], hit[3], ed~selectionPayload)
      return 0
    end
    oodreTarget = .nil
  end
  ed~mouseMove(point~x, point~y)
  return 0
::method oodre_up unguarded
  expose oodreTarget
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  mouse~releaseCapture
  if ed == .nil then return 0
  copy = state~caselessPos("control") > 0
  if ed~draggingSelection then do
    hit = self~oodreEditorAt(self~oodreSurfaceOf(ed), point~x, point~y, ed)
    if hit \== .nil then do               -- dropped on another editor: in there; a move takes it out here
      p = ed~selectionPayload
      p~copy = copy
      done = hit[1]~dropAt(hit[2], hit[3], p)
      ed~endDragOutside(done & \copy)
      if var("OODRETARGET") then oodreTarget = .nil
      hit[1]~proxy~focus
      return 0
    end
  end
  ed~mouseUp(point~x, point~y, copy)
  ed~proxy~focus
  return 0
-- drops from other controls: a program whose own control is dragged (as
-- upstream's dragNdrop drags a list-view row) calls these with the pointer
-- in that control's client coordinates; the editor under it is told.
-- richEditDropAt answers the editor that took the drop, or .nil.
::method richEditDragOver
  expose oodreOver
  use strict arg fromControl, x, y, payload
  hit = self~oodreEditorAt(fromControl, x, y)
  if \var("OODREOVER") then oodreOver = .nil
  if oodreOver \== .nil then do
    gone = (hit == .nil)
    if \gone then gone = (hit[1] \== oodreOver)
    if gone then oodreOver~dragLeave
  end
  if hit == .nil then do; oodreOver = .nil; return .false; end
  oodreOver = hit[1]
  return hit[1]~dragOver(hit[2], hit[3], payload)
::method richEditDragLeave
  expose oodreOver
  if \var("OODREOVER") then return
  if oodreOver \== .nil then oodreOver~dragLeave
  oodreOver = .nil
::method richEditDropAt
  use strict arg fromControl, x, y, payload
  self~richEditDragLeave
  hit = self~oodreEditorAt(fromControl, x, y)
  if hit == .nil then return .nil
  if hit[1]~dropAt(hit[2], hit[3], payload) then return hit[1]
  return .nil
::method oodreSurfaceOf private
  use strict arg ed
  t = self~oodreTable
  do i over t~allIndexes
    if i~left(1) == "V" then if t[i] == ed then return t["C"i~substr(2)]
  end
  return .nil
-- the editor whose surface holds a point given in a control's client
-- coordinates: .array~of(editor, x, y) in that surface's, or .nil
::method oodreEditorAt private
  use strict arg fromControl, x, y, except = .nil
  t = self~oodreTable
  do i over t~allIndexes
    if i~left(1) \== "C" then iterate
    ed = t["V"i~substr(2)]
    if ed == except then iterate
    surface = t[i]
    p = .Point~new(x, y)
    fromControl~mapWindowPoints(surface~hwnd, p)
    r = surface~clientRect
    if p~x >= r~left & p~x < r~right & p~y >= r~top & p~y < r~bottom then return .array~of(ed, p~x, p~y)
  end
  return .nil
::method oodre_dbl unguarded
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  if ed \== .nil then do; ed~doubleClick(point~x, point~y); ed~proxy~focus; end
  return 0
::method oodre_wheel unguarded
  use arg state, point, mouse, delta
  ed = self~oodreByMouse(mouse)
  if ed \== .nil then ed~wheel(delta, state~caselessPos("shift") > 0)
  return 0
::method oodre_focus unguarded
  use arg wParam
  ed = self~richEditFor(wParam // 65536)
  if ed \== .nil then ed~setFocused(.true)
  return 0
::method oodre_blur unguarded
  use arg wParam
  ed = self~richEditFor(wParam // 65536)
  if ed \== .nil then ed~setFocused(.false)
  return 0
-- a scroll bar: wParam is the thumb's position * 65536 + Windows' SB_ code;
-- the bar is found by the editor whose bar it is (one dialog may hold several)
::method oodre_vscroll unguarded
  use arg wParam, lParam
  self~oodreScroll("V", wParam, lParam)
  return 0
::method oodre_hscroll unguarded
  use arg wParam, lParam
  self~oodreScroll("H", wParam, lParam)
  return 0
::method oodreScroll private
  use strict arg which, wParam, lParam
  t = self~oodreTable
  ed = .nil
  do i over t~allIndexes                  -- the bar whose window handle came with the event
    if i~left(2) \== "S"which then iterate
    if self~sameHandle(self~newScrollBar(i~substr(3))~hwnd, lParam) then do; ed = t[i]; leave; end
  end
  if ed == .nil then do                   -- one bar of this kind: it is the one
    do i over t~allIndexes; if i~left(2) == "S"which then do; ed = t[i]; leave; end; end
  end
  if ed \== .nil then ed~scrollEvent(which, wParam // 65536, wParam % 65536)
::method sameHandle private
  use strict arg a, b
  a = a~string~upper; b = b~string~upper
  if a~left(2) == "0X" then a = a~substr(3)
  if b~left(2) == "0X" then b = b~substr(3)
  return a~strip("L", "0") == b~strip("L", "0")

/* OodEditProxy: the input proxy over an ooDialog edit control. */
::class OodEditProxy public
::attribute edit get
::method init
  expose edit
  use strict arg edit
::method setText
  expose edit
  use strict arg text
  edit~setText(text)
::method selectAll                        -- upstream's select(1, 0): EM_SETSEL 0, -1, all of it
  expose edit
  edit~select(1, 0)
::method getText
  expose edit
  return edit~getText
::method focus
  expose edit
  edit~assignFocus
::method caretToEnd                      -- the caret after the last character, nothing selected
  expose edit
  n = edit~getText~length
  edit~select(n + 1, n + 1)


::requires "ooDialog.cls"
::requires "OodRichEdit.cls"
::requires "OodEditSearch.cls"
::requires "OodEditDrop.cls"
