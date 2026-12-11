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
::method defineRichEdit
  use strict arg viewId, proxyId, x, y, cx, cy, name = ""
  self~createEdit(proxyId, x + 1, y + 1, 1, 1, "MULTILINE WANTRETURN AUTOSCROLLH AUTOSCROLLV")
  self~createPushButton(viewId, x, y, cx, cy, "OWNER NOTAB", name)
-- in initDialog: the editor, its events connected
::method richEdit
  use strict arg viewId, proxyId
  surface = self~newPushButton(viewId)
  edit = self~newEdit(proxyId)
  proxy = .OodEditProxy~new(edit)
  ed = .OodEditor~new(surface, proxy)
  t = self~oodreTable
  t["V"viewId] = ed; t["P"proxyId] = ed
  self~connectEditEvent(proxyId, "CHANGE", "oodre_change")
  self~connectDraw(viewId, "oodre_draw")
  edit~connectKeyPress("oodre_key", "ALL")
  m = .Mouse~new(surface)
  t["M"viewId] = m
  m~connectEvent("LBUTTONDOWN", "oodre_down")
  m~connectEvent("MOUSEMOVE", "oodre_move")
  m~connectEvent("LBUTTONUP", "oodre_up")
  m~connectEvent("LBUTTONDBLCLK", "oodre_dbl")
  m~connectEvent("MOUSEWHEEL", "oodre_wheel")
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
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  if ed == .nil then return 0
  if state~caselessPos("lbutton") = 0 then ed~mouseHover(point~x, point~y)   -- no button: a tooltip, maybe
  else ed~mouseMove(point~x, point~y)
  return 0
::method oodre_up unguarded
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  mouse~releaseCapture
  if ed \== .nil then do; ed~mouseUp; ed~proxy~focus; end
  return 0
::method oodre_dbl unguarded
  use arg state, point, mouse
  ed = self~oodreByMouse(mouse)
  if ed \== .nil then do; ed~doubleClick(point~x, point~y); ed~proxy~focus; end
  return 0
::method oodre_wheel unguarded
  use arg state, point, mouse, delta
  ed = self~oodreByMouse(mouse)
  if ed \== .nil then ed~wheel(delta)
  return 0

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


::requires "ooDialog.cls"
::requires "OodRichEdit.cls"
