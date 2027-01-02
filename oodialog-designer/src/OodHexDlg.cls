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

/* OodHexDlg.cls -- OodHexView bound to an ooDialog dialog, and the window that looks for
   bytes and replaces them.
     ::class MyDialog subclass UserDialog inherit OodSurfaceHost OodHexHost
     defineDialog:  self~defineHexView(id, proxyId, x, y, cx, cy, "bytes", vbarId)
     initDialog:    self~attachHexView(view, id, proxyId, vbarId)
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class OodHexHost public mixinclass Object
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method defineHexView unguarded
  use strict arg id, proxyId, x, y, cx, cy, name = "", vbarId = 0
  w = cx; if vbarId > 0 then w -= 9
  self~createEdit(proxyId, x + 1, y + 1, 1, 1, "MULTILINE WANTRETURN AUTOSCROLLH AUTOSCROLLV")
  self~createPushButton(id, x, y, w, cy, "OWNER NOTAB", name)
  if vbarId > 0 then self~createScrollBar(vbarId, x + w, y, 9, cy, "VERTICAL")
::method attachHexView unguarded
  expose hxView hxEdit hxHeld hxCut hxEcho hxCopy
  use strict arg view, id, proxyId, vbarId = 0
  hxView = view; hxHeld = ""; hxCut = .false; hxEcho = ""; hxCopy = .false
  link = self~attachSurface(id, view)
  hxEdit = self~newEdit(proxyId)
  link~proxy = hxEdit                     -- (a press on the surface gives the keys to it)
  self~connectEditEvent(proxyId, "CHANGE", "hx_change")
  self~connectEditEvent(proxyId, "GOTFOCUS", "hx_focus")
  self~connectEditEvent(proxyId, "LOSTFOCUS", "hx_blur")
  hxEdit~connectKeyPress("hx_key", "ALL")
  if vbarId > 0 then do
    view~bar = self~newScrollBar(vbarId)
    self~connectAllSBEvents(vbarId, "hx_scroll", 0, 0, 0)
  end
  return link
::method hexFocus unguarded
  expose hxEdit
  hxEdit~assignFocus
/* The key proxy.  While bytes are selected it holds what Ctrl+C should take, all of it
   selected; what is typed or pasted replaces that.  Otherwise what is typed stays in it,
   and what is new since the last time is what was typed: emptied after each character,
   it would lose the one typed meanwhile (the browser does not wait). */
::method hexSync unguarded                -- after anything that changed the selection
  expose hxView hxEdit hxHeld hxCopy
  use strict arg force = .false
  t = hxView~copyText
  if t == "" & \hxCopy & \force & hxHeld~length < 1000 then return
  if t == hxHeld & hxCopy & \force then return
  hxHeld = t; hxCopy = (t \== "")
  hxEdit~setText(t)
  if hxCopy then hxEdit~select(1, 0)
::method hx_change unguarded
  expose hxView hxEdit hxHeld hxCut hxEcho hxCopy
  use arg wParam
  now = hxEdit~getText~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  if now == hxHeld then return 0
  cut = hxCut; hxCut = .false
  if hxCopy then do
    if now == "" then do                  -- taken away: cut, or a Backspace that has done its work already
      if cut then hxView~cut
      self~hexSync(.true)
      return 0
    end
    t = now
    if now~left(hxHeld~length) == hxHeld then t = now~substr(hxHeld~length + 1)
  end
  else do                                 -- between what is the same in front and behind (the arrow keys move in here too)
    n = min(now~length, hxHeld~length)
    a = now~compare(hxHeld) - 1; if a < 0 | a > n then a = n
    b = 0
    do while b < n - a
      if now~subchar(now~length - b) \== hxHeld~subchar(hxHeld~length - b) then leave
      b += 1
    end
    t = now~substr(a + 1, now~length - a - b)
  end
  hxHeld = now; hxCopy = .false
  if hxEcho \== "" then if t~left(1) == hxEcho then t = t~substr(2)   -- (Tab and Enter did their work as keys; what is typed next may come with it)
  hxEcho = ""
  if t \== "" then hxView~typed(t)
  self~hexSync
  return 0
::method hx_key unguarded
  expose hxView hxCut hxEcho
  use arg code, shift, control, alt
  if code \= 17 & code \= 16 then hxCut = (control & code = 88)
  if code = 9 then hxEcho = "09"x
  if code = 13 then hxEcho = "0a"x
  if code = 27 then if self~hasMethod("HEXESCAPE") then self~hexEscape
  if \hxView~focused then hxView~setFocused(.true)   -- (a host may leave out the event)
  hxView~key(code, shift, control, alt)
  if code = 9 & \control & \alt then self~hexFocus     -- (a browser's Tab goes on to the next control)
  if control & \alt & (code = 90 | code = 89) then self~hexSync(.true)   -- (the key proxy has undone something of its own: not ours)
  return 0
::method hx_focus unguarded
  expose hxView
  hxView~setFocused(.true)
  return 0
::method hx_blur unguarded
  expose hxView
  hxView~setFocused(.false)
  return 0
::method hx_scroll unguarded
  expose hxView
  use arg wParam, lParam
  hxView~scrollEvent(wParam // 65536, wParam % 65536)
  return 0

::class OodHexBox public                  -- the view and its bar in a split pane
::method init unguarded
  expose dlg id vbarId view
  use strict arg dlg, view, id, vbarId
::method placeAt unguarded
  expose dlg id vbarId view
  use strict arg x, y, w, h
  sb = 14
  if w < 40 | h < 20 then return
  v = dlg~newPushButton(id); b = dlg~newScrollBar(vbarId)
  v~moveTo(x, y); v~resizeTo(w - sb, h)
  b~moveTo(x + w - sb, y); b~resizeTo(sb, h)
  view~redraw

/* Bytes looked for and replaced: digits ("??" for any byte) or characters. */
::class OodHexFindDlg public subclass UserDialog
::method init
  expose view typed
  use strict arg view, typed              -- typed: a directory: WHAT, AS, NEW; kept by the caller
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(40, 30, 300, 100, .OodUi~text("hex.find"), "CENTER")
::method defineDialog
  self~createStaticText(-1, 6, 8, 60, 10, "", .OodUi~text("hex.what"))
  self~createEdit(100, 68, 6, 226, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 6, 24, 60, 10, "", .OodUi~text("hex.new"))
  self~createEdit(102, 68, 22, 226, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 6, 40, 60, 10, "", .OodUi~text("hex.as"))
  self~createComboBox(101, 68, 38, 226, 120, "LIST VSCROLL")
  self~createPushButton(150, 6, 62, 70, 14, "DEFAULT", .OodUi~text("hex.next"), "onNext")
  self~createPushButton(151, 79, 62, 70, 14, "", .OodUi~text("hex.previous"), "onPrevious")
  self~createPushButton(152, 152, 62, 70, 14, "", .OodUi~text("hex.replace"), "onReplace")
  self~createPushButton(153, 225, 62, 70, 14, "", .OodUi~text("hex.replaceAll"), "onAll")
  self~createStaticText(190, 6, 84, 216, 10, "", "")
  self~createPushButton(IDCANCEL, 225, 81, 70, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose view typed
  cb = self~newComboBox(101)
  do k over .array~of("hex.asHex", "hex.asText", "hex.asAnyCase"); cb~add(.OodUi~text(k, view~charset~short)); end
  do k over numberKinds()                 -- (v0.111) a number, as it is kept
    w = "hex.asWhole"; if k~word(1) == "F" then w = "hex.asFloat"
    cb~add(.OodUi~text(w, k~word(2) * 8, .OodUi~text("hex.first."k~word(3))))
  end
  n = view~selected
  if n > 0 & n <= 64 then do              -- what is selected is looked for
    if typed["AS"] > 3 then typed["WHAT"] = .OodByteValues~read(numberKinds()[typed["AS"] - 3], view~selectedBytes)
    else if view~side == "HEX" then do; typed["WHAT"] = oodSpacedHex(view~selectedBytes); typed["AS"] = 1; end
    else do; typed["WHAT"] = view~copyText; if typed["AS"] = 1 then typed["AS"] = 2; end
  end
  cb~selectIndex(typed["AS"])
  self~newEdit(100)~setText(typed["WHAT"]); self~newEdit(102)~setText(typed["NEW"])
  self~newEdit(100)~select(1, 0)
  self~newEdit(100)~assignFocus
  return .false
::method say2 unguarded private
  use strict arg t
  self~newStatic(190)~setText(t)
::method pattern unguarded private        -- .nil: said why not
  expose view typed
  typed["WHAT"] = self~newEdit(100)~getText; typed["NEW"] = self~newEdit(102)~getText
  typed["AS"] = self~newComboBox(101)~selectedIndex
  if typed["AS"] = 1 then p = .OodBytePattern~hex(typed["WHAT"])
  else if typed["AS"] > 3 then do
    b = self~numberOf(typed["WHAT"])
    if b == .nil then return .nil
    p = .OodBytePattern~text(b)
  end
  else do
    b = view~charset~bytesOf(typed["WHAT"]); p = .nil
    if b \== .nil then do
      if typed["AS"] = 3 then p = .OodBytePattern~text(b, view~charset)
      else p = .OodBytePattern~text(b)
    end
  end
  if p == .nil then self~say2(.OodUi~text("hex.badWhat"))
  else view~pattern = p
  return p
::method numberOf unguarded private       -- .nil: said why not
  expose typed
  use strict arg t
  k = numberKinds()[typed["AS"] - 3]
  b = .OodByteValues~write(k, t)
  if b == .nil & k~word(1) == "I" then b = .OodByteValues~write("U" k~subWord(2), t)
  if b == .nil then self~say2(.OodUi~text("hex.badNumber", t, k~word(2) * 8))
  return b
::method newBytes unguarded private
  expose view typed
  if typed["AS"] > 3 then do; if typed["NEW"]~strip == "" then return ""; return self~numberOf(typed["NEW"]); end
  if typed["AS"] = 1 then do
    t = oodHexTyped(typed["NEW"])
    if t == "" then return ""
    if t~length // 2 = 1 | \t~dataType("X") then do; self~say2(.OodUi~text("hex.badNew")); return .nil; end
    return t~x2c
  end
  b = view~charset~bytesOf(typed["NEW"])
  if b == .nil then self~say2(.OodUi~text("hex.noChar", view~charset~name))
  return b
::method look unguarded private
  expose view
  use strict arg backwards
  if self~pattern == .nil then return 0
  view~findFrom(backwards)
  self~say2(view~said)
  return 0
::method onNext unguarded
  return self~look(.false)
::method onPrevious unguarded
  return self~look(.true)
::method ok unguarded                     -- Enter
  return self~look(.false)
::method onReplace unguarded              -- what is selected, if it is that; then the next
  expose view
  p = self~pattern
  if p == .nil then return 0
  new = self~newBytes
  if new == .nil then return 0
  if view~selected = p~length then if p~firstIn(view~selectedBytes) = 1 then do
    at = view~start
    view~doc~bytes~edit(at, p~length, new)
    view~select(at, new~length)
    view~tell2("BYTES")
    if new == "" then view~moveTo(at)
  end
  view~findFrom(.false)
  self~say2(view~said)
  return 0
::method onAll unguarded
  expose view
  p = self~pattern
  if p == .nil then return 0
  new = self~newBytes
  if new == .nil then return 0
  n = view~doc~bytes~replaceAll(p, new)
  if n > 0 then do; view~moveTo(view~doc~caret); view~tell2("BYTES"); end
  t = .OodUi~text("hex.replaced", n)
  if n > 0 & new~length \= p~length then t = t .OodUi~text("hex.longer", n * (new~length - p~length))
  self~say2(t)
  return 0

::routine numberKinds
  return .array~of("I 2 L", "I 2 B", "I 4 L", "I 4 B", "I 8 L", "I 8 B", "F 4 L", "F 4 B", "F 8 L", "F 8 B")

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodHexView.cls"
