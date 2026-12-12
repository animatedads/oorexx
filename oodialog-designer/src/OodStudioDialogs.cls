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

/* OodStudioDialogs.cls -- the native designer's smaller dialogs, each a
   page panel's counterpart: a read-only text view (Program, All code), a
   list of name = value entries (Variables, Shared scope, Libraries) and
   Insert an action on a control.  Only upstream ooDialog calls.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */

/* A text to read, in OodRichEdit with its language's colours, read only.
   Ctrl+A and Ctrl+C copy from it as from any editor. */
::class OodTextViewDlg public subclass UserDialog inherit OodRichEditHost
::method init
  expose text lang
  use strict arg title, text, lang = "rexx"
  forward class (super) arguments (.array~new) continue
  self~create(20, 20, 400, 260, title, "CENTER THICKFRAME")
::method cancel unguarded
  if self~richEditTookEscape then return 0
  forward class (super)
::method defineDialog
  self~defineRichEdit(100, 101, 4, 4, 392, 230, "view", 102, 103)
  self~createPushButton(IDOK, 336, 242, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose text lang ed
  ed = self~richEdit(100, 101, 102, 103)
  .OodLanguages~use(ed, lang)
  ed~setText(text)
  ed~readOnly = .true
  ed~proxy~focus
::method editor
  expose ed
  return ed

/* A list of name = value entries: pick one to change it, Add or Change,
   Remove.  The host gives a model: rows (TAB-separated lines), put(name,
   value) and remove(name), each answering "" or why not. */
::class OodNameValueDlg public subclass UserDialog
::attribute model
::method init
  expose model hint valueOnly
  use strict arg title, model, hint = "", valueOnly = .false
  forward class (super) arguments (.array~new) continue
  self~create(30, 30, 280, 170, title, "CENTER")
::method defineDialog
  expose hint valueOnly
  -- the fields first: the first control has the focus when the dialog opens
  if \valueOnly then do
    self~createStaticText(-1, 6, 102, 40, 10, "", .OodUi~text("studio.nv.name"))
    self~createEdit(101, 46, 100, 70, 12, "AUTOSCROLLH")
    self~createStaticText(-1, 122, 102, 30, 10, "", .OodUi~text("studio.nv.value"))
    self~createEdit(102, 152, 100, 122, 12, "AUTOSCROLLH")
  end
  else self~createEdit(102, 6, 100, 268, 12, "AUTOSCROLLH")
  self~createListBox(100, 6, 6, 268, 90, "VSCROLL NOTIFY")
  self~createPushButton(110, 6, 118, 60, 14, "", .OodUi~text("btn.add"), "onPut")
  self~createPushButton(111, 70, 118, 60, 14, "", .OodUi~text("studio.nv.remove"), "onRemove")
  self~createStaticText(112, 6, 136, 268, 16, "", hint)
  self~createPushButton(IDOK, 214, 152, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose valueOnly
  self~connectListBoxEvent(100, "SELCHANGE", "onPick")
  self~fill
::method fill private
  expose model rows
  lb = self~newListBox(100)
  lb~deleteAll
  rows = .array~new
  do r over model~rows~makeArray("0a"x)
    if r == "" then iterate
    rows~append(r)
    parse var r n "09"x v
    if v == "" then lb~add(n)
    else lb~add(n "=" v)
  end
::method onPick unguarded
  expose rows valueOnly
  i = self~newListBox(100)~selectedIndex
  if i < 1 | i > rows~items then return 0
  parse value rows[i] with n "09"x v
  if \valueOnly then self~newEdit(101)~setText(n)
  else v = n
  self~newEdit(102)~setText(v)
  return 0
::method onPut unguarded
  expose model valueOnly
  v = self~newEdit(102)~getText~strip
  if valueOnly then do; n = v; v = ""; end
  else n = self~newEdit(101)~getText~strip
  why = model~put(n, v)
  self~say(why)
  if why == "" then self~fill
  return 0
::method onRemove unguarded
  expose model rows valueOnly
  i = self~newListBox(100)~selectedIndex
  if i < 1 | i > rows~items then return 0
  parse value rows[i] with n "09"x .
  why = model~remove(n)
  self~say(why)
  if why == "" then self~fill
  return 0
::method say private
  expose hint
  use strict arg why
  t = why
  if t == "" then t = hint
  self~newStatic(112)~setText(t)

/* Insert an action on a control (VisPro's drag a control onto the code):
   the controls on the left, the chosen one's actions on the right; Insert
   puts the action's code at the editor's caret.  It opens on the control
   whose event is in the editor, its first action chosen.  The host gives the
   control names and actionsFor (label TAB code lines). */
::class OodInsertDlg public subclass UserDialog
::attribute chosen get                     -- the code chosen, or ""
::method init
  expose design names chosen first
  use strict arg design, names, first = 1
  chosen = ""
  forward class (super) arguments (.array~new) continue
  self~create(30, 30, 300, 170, .OodUi~text("insert.head"), "CENTER")
::method defineDialog
  self~createListBox(100, 6, 6, 100, 140, "VSCROLL NOTIFY")
  self~createListBox(101, 112, 6, 182, 140, "VSCROLL NOTIFY")
  self~createPushButton(IDOK, 168, 152, 60, 14, "DEFAULT", .OodUi~text("studio.insert"))
  self~createPushButton(IDCANCEL, 234, 152, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose names first
  lb = self~newListBox(100)
  do n over names
    lb~add(n)
  end
  self~connectListBoxEvent(100, "SELCHANGE", "onControl")
  self~connectListBoxEvent(101, "DBLCLK", "ok")
  lb~selectIndex(first)                    -- the open event's control, and its first action
  self~onControl
::method onControl unguarded
  expose design names codes
  i = self~newListBox(100)~selectedIndex
  if i < 1 then return 0
  lb = self~newListBox(101)
  lb~deleteAll
  codes = .array~new
  do line over design~actionsFor(names[i])~makeArray("0a"x)
    if line == "" then iterate
    parse var line label "09"x code
    lb~add(label)
    codes~append(code)
  end
  if codes~items > 0 then lb~selectIndex(1)  -- its first action, chosen (Qt calls this again when the control is chosen by program)
  return 0
::method ok unguarded
  expose codes chosen
  i = self~newListBox(101)~selectedIndex
  if var("CODES") then if i >= 1 & i <= codes~items then chosen = codes[i]
  return self~ok:super

/* One of a list, chosen: chosen is its number, 0 if none (Close). */
::class OodPickDlg public subclass UserDialog
::attribute chosen get
::method init
  expose labels chosen
  use strict arg title, labels
  chosen = 0
  forward class (super) arguments (.array~new) continue
  self~create(30, 30, 260, 130, title, "CENTER")
::method defineDialog
  self~createListBox(100, 6, 6, 248, 100, "VSCROLL NOTIFY")
  self~createPushButton(IDOK, 128, 112, 60, 14, "DEFAULT", .OodUi~text("studio.openIt"))
  self~createPushButton(IDCANCEL, 194, 112, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose labels
  lb = self~newListBox(100)
  do l over labels
    lb~add(l)
  end
  lb~selectIndex(1)
  self~connectListBoxEvent(100, "DBLCLK", "ok")
::method ok unguarded
  expose chosen
  chosen = self~newListBox(100)~selectedIndex
  if chosen < 0 then chosen = 0
  return self~ok:super

::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"
::requires "OodLanguages.cls"
::requires "OodUi.cls"
