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
   its control on both; one of code opens the two codes side by side.
     call oodCompareDesigns leftDesign, rightDesign, leftName, rightName
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
::routine oodCompareDesigns public
  use strict arg left, right, leftName, rightName
  .OodDesignCompareDlg~new(left, right, leftName, rightName)~execute("SHOWTOP")

::class OodDesignCompareDlg public subclass UserDialog inherit OodSurfaceHost
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method init
  expose designs names compared canvases
  use strict arg left, right, leftName, rightName
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  designs = .array~of(left, right); names = .array~of(leftName, rightName); canvases = .array~new
  compared = .OodDesignCompare~new(left, right)
  self~create(8, 8, 540, 320, .OodUi~text("dcmp.title", leftName, rightName), "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(191, 4, 4, 260, 10, "", "")
  self~createStaticText(192, 272, 4, 260, 10, "", "")
  self~defineSurface(200, 4, 16, 264, 170, "left", 201)
  self~defineSurface(210, 272, 16, 264, 170, "right", 211)
  self~createListView(140, 4, 190, 532, 94, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 4, 288, 532, 11, "", "")
  self~createPushButton(150, 4, 302, 96, 14, "DEFAULT", .OodUi~text("dcmp.both"), "onCode")
  self~createPushButton(IDCANCEL, 474, 302, 62, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose designs names compared canvases
  colours = .directory~new
  colours["LEFT"] = .OodGfx~rgb(200, 40, 40); colours["RIGHT"] = .OodGfx~rgb(0, 140, 70); colours["MOVED"] = .OodGfx~rgb(40, 110, 220); colours["CHANGED"] = .OodGfx~rgb(240, 140, 0)
  do i = 1 to 2
    self~newStatic(190 + i)~setText(names[i])
    m = .OodStudioBridge~new(designs[i])~canvasModel
    marks = compared~marks(i)
    do n over marks~allIndexes; m~tints[n] = colours[marks[n]]; end
    do it over m~items; it~locked = .true; end
    cv = .OodFormCanvas~new(m)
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
  do e over compared~entries
    n = e~name; if e~name \== e~other then n = n "->" e~other
    lv~addRow(, , n, self~said(e), cell(e, e~left), cell(e, e~right))
  end
  self~connectListViewEvent(140, "SELECTCHANGED", "onRow")
  self~connectListViewEvent(140, "ACTIVATE", "onCode")
  t = .OodUi~text("dcmp.state", compared~entries~items)
  if compared~same then t = .OodUi~text("dcmp.same")
  self~newStatic(190)~setText(t)
  if compared~entries~items > 0 then do; lv~select(0); lv~focus(0); self~showEntry(1); end
  else self~newPushButton(150)~disable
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
::routine cell
  use strict arg e, v
  if v == .nil then return ""
  if e~isCode then return .OodUi~text("dcmp.lines", v~makeArray("0a"x)~items)
  v = v~string~translate(" ", "0a0d09"x)
  return v~left(min(80, v~length))
::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodDesignCompare.cls"
::requires "OodStudioBridge.cls"
::requires "OodFormCanvas.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodCompareDlg.cls"
