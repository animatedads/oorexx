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

/* OodDesignCompareDlg.cls -- two forms beside each other as they look, what
   differs framed: red only on the left, green only on the right, blue moved or
   sized, orange changed; below, every difference.  A difference chosen chooses
   its control on both; one of code opens the two codes side by side.  A difference,
   or all, can be taken over from one form to the other (v0.103), and saved.
     call oodCompareDesigns leftDesign, rightDesign, leftName, rightName, leftKeeper, rightKeeper
   A keeper: keepDesign(design) answers "" or why it could not be kept; .nil: that form
   is only looked at.  OodDesignFile keeps one in its program.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
::routine oodCompareDesigns public
  use strict arg left, right, leftName, rightName, leftKeeper = .nil, rightKeeper = .nil
  .OodDesignCompareDlg~new(left, right, leftName, rightName, leftKeeper, rightKeeper)~execute("SHOWTOP")

::class OodDesignCompareDlg public subclass UserDialog inherit OodSurfaceHost
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method init
  expose designs names compared canvases keepers taking
  use strict arg left, right, leftName, rightName, leftKeeper = .nil, rightKeeper = .nil
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  designs = .array~of(left, right); names = .array~of(leftName, rightName); canvases = .array~new
  keepers = .array~of(leftKeeper, rightKeeper)
  taking = .OodDesignTake~new(left, right)
  compared = taking~compared
  self~create(8, 8, 540, 320, .OodUi~text("dcmp.title", leftName, rightName), "CENTER THICKFRAME")
::method defineDialog
  expose keepers
  self~createStaticText(191, 4, 4, 260, 10, "", "")
  self~createStaticText(192, 272, 4, 260, 10, "", "")
  self~defineSurface(200, 4, 16, 264, 170, "left", 201)
  self~defineSurface(210, 272, 16, 264, 170, "right", 211)
  self~createListView(140, 4, 190, 532, 94, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 4, 288, 532, 11, "", "")
  self~createPushButton(150, 4, 302, 96, 14, "DEFAULT", .OodUi~text("dcmp.both"), "onCode")
  if keepers[1] \== .nil then self~createPushButton(151, 104, 302, 82, 14, "", .OodUi~text("dcmp.toLeft"), "onToLeft")
  if keepers[2] \== .nil then self~createPushButton(152, 190, 302, 82, 14, "", .OodUi~text("dcmp.toRight"), "onToRight")
  if keepers[1] \== .nil | keepers[2] \== .nil then do
    self~createCheckBox(153, 276, 303, 66, 12, "", .OodUi~text("dcmp.all"))
    self~createPushButton(154, 346, 302, 60, 14, "", .OodUi~text("dcmp.undo"), "onUndo")
    self~createPushButton(155, 410, 302, 60, 14, "", .OodUi~text("dcmp.save"), "onSave")
  end
  self~createPushButton(IDCANCEL, 474, 302, 62, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose designs names compared canvases colours
  colours = .directory~new
  colours["LEFT"] = .OodGfx~rgb(200, 40, 40); colours["RIGHT"] = .OodGfx~rgb(0, 140, 70); colours["MOVED"] = .OodGfx~rgb(40, 110, 220); colours["CHANGED"] = .OodGfx~rgb(240, 140, 0)
  do i = 1 to 2
    self~newStatic(190 + i)~setText(names[i])
    cv = .OodFormCanvas~new(self~framed(i))
    cv~listener = self; cv~showGrid = .false
    canvases~append(cv)
    self~attachSurface(190 + 10 * i, cv, 191 + 10 * i)
    self~fit(cv)
  end
  lv = self~newListView(140)
  lv~insertColumn(0, .OodUi~text("dcmp.col.name"), 120)
  lv~insertColumn(1, .OodUi~text("dcmp.col.what"), 130)
  lv~insertColumn(2, .OodUi~text("cmp.col.left"), 134)
  lv~insertColumn(3, .OodUi~text("cmp.col.right"), 134)
  self~connectListViewEvent(140, "SELECTCHANGED", "onRow")
  self~connectListViewEvent(140, "ACTIVATE", "onCode")
  self~fill(1)
::method framed unguarded private         -- a form for its canvas, what differs framed
  expose designs compared colours
  use strict arg i
  m = .OodStudioBridge~new(designs[i])~canvasModel
  marks = compared~marks(i)
  do n over marks~allIndexes; m~tints[n] = colours[marks[n]]; end
  do it over m~items; it~locked = .true; end
  return m
::method fill unguarded private           -- the list, and what can be done; at: the difference to choose
  expose compared taking keepers
  use strict arg at, said = ""
  lv = self~newListView(140)
  lv~deleteAll
  do e over compared~entries
    n = e~name; if e~name \== e~other then n = n "->" e~other
    lv~addRow(, , n, self~said(e), cell(e, e~left), cell(e, e~right))
  end
  t = .OodUi~text("dcmp.state", compared~entries~items)
  if compared~same then t = .OodUi~text("dcmp.same")
  if said \== "" then t = said t
  self~newStatic(190)~setText(t)
  at = min(at, compared~entries~items)
  if at > 0 then do; lv~select(at - 1); lv~focus(at - 1); self~showEntry(at); end
  else self~newPushButton(150)~disable
  do side = 1 to 2
    if keepers[side] == .nil then iterate
    if compared~same then self~newPushButton(150 + side)~disable
    else self~newPushButton(150 + side)~enable
  end
  if keepers[1] \== .nil | keepers[2] \== .nil then do
    if taking~canUndo then self~newPushButton(154)~enable; else self~newPushButton(154)~disable
    if taking~changed(1) | taking~changed(2) then self~newPushButton(155)~enable; else self~newPushButton(155)~disable
  end
::method again unguarded private          -- both forms and the list as they are now
  expose compared taking canvases
  use strict arg at, said = ""
  compared = taking~compared
  do i = 1 to 2
    canvases[i]~setModel(self~framed(i))
    self~fit(canvases[i])
  end
  self~fill(at, said)
/* ---- taking over (v0.103) ---- */
::method onToLeft unguarded
  return self~takeOver("RIGHT")
::method onToRight unguarded
  return self~takeOver("LEFT")
::method takeOver unguarded private
  expose compared taking
  use strict arg from
  at = self~chosen
  if self~newCheckBox(153)~checked then do
    r = taking~takeAll(from)
    said = .OodUi~text("dcmp.taken", r[1])
    if r[2]~items > 0 then said = said .OodUi~text("find.not", r[2]~items, r[2][1])
    self~again(1, said)
    return 0
  end
  if at < 1 | at > compared~entries~items then return 0
  why = taking~take(compared~entries[at], from)
  if why \== "" then self~newStatic(190)~setText(why)
  else self~again(at)
  return 0
::method onUndo unguarded
  expose taking
  if taking~undo \== "" then self~again(max(1, self~chosen))
  return 0
::method onSave unguarded
  self~saveBoth
  return 0
::method saveBoth unguarded private       -- .true when what was changed is kept
  expose taking keepers designs names
  said = ""
  do side = 1 to 2
    if \taking~changed(side) then iterate
    why = keepers[side]~keepDesign(designs[side])
    if why \== "" then do; self~newStatic(190)~setText(why); return .false; end
    taking~kept(side)
    said = (said .OodUi~text("cmp.saved", names[side]))~strip
  end
  self~fill(max(1, self~chosen), said)
  return .true
::method cancel unguarded
  expose taking
  if taking~changed(1) | taking~changed(2) then do
    a = askDialog(.OodUi~text("dcmp.askSave"))
    if a = 1 then if \self~saveBoth then return 0
  end
  return self~cancel:super
::method fit unguarded private            -- the whole form in sight, as large as it goes, never larger than it is
  use strict arg cv
  z = cv~link~size; m = cv~model
  ux = 1.5; uy = 1.625
  if m~screen then do; ux = 1; uy = 1; end
  k = min(1, max(0.3, (z[1] - 24) / (m~formW * ux)), max(0.3, (z[2] - 60) / (m~formH * uy)))
  cv~unitX = ux * k; cv~unitY = uy * k
  cv~redraw
::method said unguarded private
  use strict arg e
  if e~kind == "PLACE" then return .OodUi~text("dcmp."e~what)
  select case e~what
    when "THERE" then do
      side = "RIGHT"; if e~right == .nil then side = "LEFT"
      return .OodUi~text("dcmp."e~kind) || ":" .OodUi~text("cmp.part."side)
    end
    when "NAME", "CODE", "THREAD", "VALUE", "PLACE", "SIZE", "ORDER", "REQUIRES", "TEXTS", "OTHER" then return .OodUi~text("dcmp."e~kind) || ":" .OodUi~text("dcmp."e~what)
    otherwise return .OodUi~text("dcmp."e~kind) || ":" .OodStudioBridge~labelOf(e~what)
  end
::method chosen unguarded private
  i = self~newListView(140)~selected
  if \i~dataType("W") then return 0
  return i + 1
::method onRow unguarded
  i = self~chosen
  if i > 0 then self~showEntry(i)
  return 0
::method showEntry unguarded private      -- its control chosen on both sides
  expose compared canvases
  use strict arg i
  if i < 1 | i > compared~entries~items then return
  e = compared~entries[i]
  do side = 1 to 2
    n = e~name; if side = 2 then n = e~other
    if e~kind == "EVENT" then parse var n n "."
    if wordPos(e~kind, "CONTROL PLACE EVENT") = 0 then n = ""
    if canvases[side]~model~item(n) == .nil then canvases[side]~select(.nil)
    else canvases[side]~selectId(n)
  end
  if e~isCode then self~newPushButton(150)~enable
  else self~newPushButton(150)~disable
::method canvasSelected unguarded         -- a control chosen on a canvas: its first difference in the list
  expose compared canvases
  use arg cv, items
  if items~items \= 1 then return
  side = canvases~index(cv); if side == .nil then return
  n = items[1]~id
  do i = 1 to compared~entries~items
    e = compared~entries[i]
    if wordPos(e~kind, "CONTROL PLACE EVENT") = 0 then iterate
    x = e~name; if side = 2 then x = e~other
    parse var x x "."
    if \x~caselessEquals(n) then iterate
    at = self~chosen
    if at > 0 then do                     -- (the one shown is this control's already)
      y = compared~entries[at]~name; if side = 2 then y = compared~entries[at]~other
      parse var y y "."
      if y~caselessEquals(n) then return
    end
    self~newListView(140)~select(i - 1)
    return
  end
::method canvasChanging unguarded         -- nothing is changed here
  return .false
::method onCode unguarded
  expose compared names
  i = self~chosen
  if i < 1 | i > compared~entries~items then return 0
  e = compared~entries[i]
  if \e~isCode then return 0
  l = e~left; if l == .nil then l = ""
  r = e~right; if r == .nil then r = ""
  call oodCompareSides .OodCompareSide~new(e~name "-" names[1], l || "0a"x, , "rexx"), .OodCompareSide~new(e~other "-" names[2], r || "0a"x, , "rexx")
  return 0
/* a form kept in the program the designer wrote of it */
::class OodDesignFile public
::method init
  expose path
  use strict arg path
::method design                           -- what the program holds, or .nil
  expose path
  signal on syntax name none
  signal on notready name none
  return .OodDesign~fromSource(oodReadFile(path))
none:
  return .nil
::method keepDesign
  expose path
  use strict arg design
  signal on syntax name unwritten
  signal on notready name unwritten
  is = oodReadFile(path)
  if plain(.OodDesign~fromSource(is)~generate) \== plain(is) then return .OodUi~text("dcmp.more", path)       -- (the person's own lines would be lost)
  text = design~generate
  if is~pos("0d0a"x) > 0 then text = text~changeStr("0d0a"x, "0a"x)~changeStr("0a"x, "0d0a"x)
  s = .stream~new(path)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .OodUi~text("cmp.notWritten", path)
  s~charOut(text)
  s~close
  return ""
unwritten:
  return .OodUi~text("cmp.notWritten", path)
::routine plain
  use strict arg t
  return t~changeStr("0d0a"x, "0a"x)~strip("T", "0a"x)
::routine cell
  use strict arg e, v
  if v == .nil then return ""
  if e~isCode then return .OodUi~text("dcmp.lines", v~makeArray("0a"x)~items)
  v = v~string~translate(" ", "0a0d09"x)
  return v~left(min(80, v~length))
::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodDesignCompare.cls"
::requires "OodDesignTake.cls"
::requires "OodStudioBridge.cls"
::requires "OodFormCanvas.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodCompareDlg.cls"
