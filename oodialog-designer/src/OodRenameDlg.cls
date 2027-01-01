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

/* OodRenameDlg.cls -- the window of OodRename: the new name, whose method it
   is, and every place with why it is taken or not.
     d = oodAskRename(places, name, kind, place, line)     -- where the caret is; .nil: nothing of that name here
     d~execute("SHOWTOP");  d~changed;  d~newName;  d~goto
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
::routine oodAskRename public
  use strict arg places, name, kind, place = .nil, line = 1
  index = .OodSymbolIndex~new(places)
  if kind \== "" then if index~definitions(name, kind)~items = 0 then kind = ""
  if kind == "" then do k over .array~of("METHOD", "CLASS", "ROUTINE")
    if index~definitions(name, k)~items > 0 then do; kind = k; leave; end
  end
  if kind == "" then return .nil
  owners = .array~new
  if kind == "METHOD" then do
    owners = .OodRename~owners(places, name)
    if owners~items = 0 then owners~append("")   -- (a method outside every class)
    if place \== .nil then do             -- the class the caret is in comes first, when it has one
      here = .OodRename~ownerAt(place, line)
      do i = 1 to owners~items
        if owners[i]~caselessEquals(here) then do; owners~delete(i); owners~insert(here, .nil); leave; end
      end
    end
  end
  return .OodRenameDlg~new(places, name, kind, owners)

::class OodRenameDlg public subclass UserDialog
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute changed get                   -- texts were changed
::attribute newName get                   -- the name it has now
::attribute oldName get
::attribute goto get                      -- a hit to go to, or .nil
::method init
  expose places oldName newName kind owners changed goto plan whose
  use strict arg places, oldName, kind, owners
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  changed = .false; goto = .nil; newName = oldName; whose = ""
  if owners~items > 0 then whose = owners[1]
  self~create(30, 30, 440, 250, .OodUi~text("ren.title", oldName), "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(-1, 6, 8, 50, 10, "", .OodUi~text("ren.to"))
  self~createEdit(100, 58, 6, 130, 12, "AUTOSCROLLH")
  self~createStaticText(102, 200, 8, 56, 10, "", .OodUi~text("ren.of"))
  self~createComboBox(103, 258, 6, 130, 80, "LIST VSCROLL")
  self~createListView(140, 6, 24, 428, 184, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 6, 213, 428, 11, "", "")
  self~createPushButton(150, 6, 230, 74, 14, "", .OodUi~text("ren.toggle"), "onToggle")
  self~createPushButton(151, 84, 230, 62, 14, "", .OodUi~text("find.goThere"), "onGo")
  self~createPushButton(152, 236, 230, 62, 14, "", .OodUi~text("ren.undo"), "onUndo")
  self~createPushButton(IDOK, 302, 230, 66, 14, "DEFAULT", .OodUi~text("ren.do"))
  self~createPushButton(IDCANCEL, 372, 230, 62, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose owners oldName
  lv = self~newListView(140)
  lv~insertColumn(0, .OodUi~text("ren.col.take"), 32)
  lv~insertColumn(1, .OodUi~text("ren.col.why"), 130)
  lv~insertColumn(2, .OodUi~text("find.col.place"), 90)
  lv~insertColumn(3, .OodUi~text("find.col.line"), 28)
  lv~insertColumn(4, .OodUi~text("find.col.text"), 130)
  self~connectListViewEvent(140, "ACTIVATE", "onToggle")
  cb = self~newComboBox(103)
  do o over owners
    if o == "" then o = .OodUi~text("ren.any")
    cb~add(o)
  end
  if owners~items > 0 then do
    cb~selectIndex(1)
    self~connectComboBoxEvent(103, "SELCHANGE", "onWhose")
  end
  else do; cb~hide; self~newStatic(102)~hide; end
  self~newPushButton(152)~disable
  self~newEdit(100)~setText(oldName)
  self~planNow
  self~newEdit(100)~assignFocus
  self~newEdit(100)~select
  return .false
::method planNow unguarded private
  expose places newName kind whose plan
  plan = .OodRename~new(places, newName, kind, whose, .context~package~importedClasses~allItems)
  self~fill(0)
::method fill unguarded private
  expose plan
  use strict arg at
  lv = self~newListView(140)
  lv~deleteAll
  do u over plan~uses
    t = .OodUi~text("ren.no"); if u~chosen then t = .OodUi~text("ren.yes")
    l = u~hit~lineText~strip
    lv~addRow(, , t, .OodUi~text("ren.why."u~why), u~hit~place~label, u~hit~line, l~left(min(160, l~length)))
  end
  if plan~uses~items > 0 then do; at = min(at, plan~uses~items - 1); lv~select(at); lv~focus(at); end
  self~sayHow
::method sayHow unguarded private
  expose plan
  n = 0
  do u over plan~uses; n += u~chosen; end
  self~newStatic(190)~setText(.OodUi~text("ren.state", n, plan~uses~items))
::method chosenUse unguarded private
  expose plan
  i = self~newListView(140)~selected
  if \i~dataType("W") then return 0
  if i < 0 | i >= plan~uses~items then return 0
  return i + 1
::method onWhose unguarded
  expose owners whose
  i = self~newComboBox(103)~selectedIndex
  if i < 1 then return 0
  whose = owners[i]
  self~planNow
  return 0
::method onToggle unguarded
  expose plan
  i = self~chosenUse
  if i = 0 then return 0
  u = plan~uses[i]
  u~chosen = \u~chosen
  self~fill(i - 1)
  self~newListView(140)~assignFocus
  return 0
::method onGo unguarded
  expose plan goto
  i = self~chosenUse
  if i = 0 then return 0
  goto = plan~uses[i]~hit
  return self~ok:super
::method ok unguarded                     -- Rename
  expose plan newName changed last
  new = self~newEdit(100)~getText~strip
  why = plan~check(new)
  if why \== "" then do; self~newStatic(190)~setText(why); self~newEdit(100)~assignFocus; return 0; end
  r = plan~apply(new)
  t = .OodUi~text("ren.done", r[2], r[1])
  if r[3]~items > 0 then t = t .OodUi~text("find.not", r[3]~items, r[3][1])
  if r[1] > 0 then do
    changed = .true
    last = .array~of(plan, newName)
    newName = new
    self~planNow
    self~newPushButton(152)~enable
  end
  self~newStatic(190)~setText(t)
  return 0
::method onUndo unguarded
  expose last newName
  if \var("LAST") then return 0
  r = last[1]~undo
  newName = last[2]
  self~newEdit(100)~setText(newName)
  self~planNow
  self~newPushButton(152)~disable
  t = .OodUi~text("ren.undone", r[1])
  if r[2]~items > 0 then t = t .OodUi~text("find.not", r[2]~items, r[2][1])
  self~newStatic(190)~setText(t)
  return 0
::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodRename.cls"
