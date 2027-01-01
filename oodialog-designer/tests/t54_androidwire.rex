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
/* t54_androidwire.rex -- (v0.95) the emulated phone under the .Android class
   of the oorexx_android app: the two routines of its wire (AndroidBatch,
   AndroidEvent), record by record; then, when the estate is there, that
   package's own android.cls on it: its samples, and a screen made here with a
   tab strip, a list view, a tree, a date and a menu, worked by a finger.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).                        */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x; fs = "1F"x; rs = "1E"x
h = .Still~new
.OodPhone~headless = h
.OodPhoneWire~begin

/* the wire, record by record */
a = AndroidBatch("view.new" || fs || 1 || fs || "button" || fs || rs || "view.place" || fs || 1 || fs || "10" || fs || "20" || fs || "120" || fs || "48" || rs || "view.text" || fs || 1 || fs || "Go" || rs || "view.get" || fs || 1 || fs || "text" || rs || "view.get" || fs || 1 || fs || "size")
call ok "a batch: an answer a record", a~changeStr(rs, "|"), "|||Go|120 48"
call ok "  the view is on the phone", .OodPhone~views~items .OodPhone~views[1]~kind .OodPhone~views[1]~text, "1 button Go"
call ok "no event waits", AndroidEvent(0) == "", 1
call AndroidBatch "view.on" || fs || 1 || fs || "click"
.OodPhone~tap(.OodPhone~views[1])
call ok "a tap is an event's record", AndroidEvent(0)~changeStr(fs, "|"), "1|click|"
call AndroidBatch "view.new" || fs || 2 || fs || "check" || fs
.OodPhone~tap(.OodPhoneWire~views[2])
call ok "an event not asked for is not sent", (AndroidEvent(0) == "") AndroidBatch("view.get" || fs || 2 || fs || "checked"), "1 1"
a = AndroidBatch("view.text" || fs || 77 || fs || "x" || rs || "view.get" || fs || 1 || fs || "text")
call ok "an error: 01 and why; the batch goes on", (a~left(1) == "01"x) a~substr(2)~changeStr(rs, "|"), "1 there is no view 77|Go"
call ok "an operation not known here answers nothing", AndroidBatch("view.sparkle" || fs || 1) == "", 1
call AndroidBatch "view.text" || fs || 1 || fs || "a" || "1D"x || "b" || rs || "view.text" || fs || 2 || fs
call ok "1D is a 1F in a value; an empty last field", (.OodPhoneWire~views[1]~text == "a" || fs || "b") (.OodPhoneWire~views[2]~text == ""), "1 1"
call AndroidBatch "view.new" || fs || 3 || fs || "table" || fs || rs || "view.columns" || fs || 3 || fs || "Item" || "09"x || "180" || fs || "Price" || "09"x || "90" || rs || -
  "view.rows" || fs || 3 || fs || "Apple" || "09"x || "0.40" || fs || "Saw" || "09"x || "12.00" || rs || "view.on" || fs || 3 || fs || "select" || rs || "view.place" || fs || 3 || fs || 0 || fs || 100 || fs || 300 || fs || 200
t = .OodPhoneWire~views[3]
call ok "a table: its columns and rows", t~titles~makeString("L", ",") t~widths~makeString("L", ",") t~rowList~items t~rowList[2][2], "Item,Price 180,90 2 12.00"
.OodPhone~choose(t, 2)
call ok "  a row chosen", AndroidEvent(0)~changeStr(fs, "|") AndroidBatch("view.get" || fs || 3 || fs || "selected"), "3|select|2 2"
call AndroidBatch "view.new" || fs || 4 || fs || "panel" || fs || rs || "view.new" || fs || 5 || fs || "label" || fs || 4 || rs || "view.gravity" || fs || 5 || fs || "center" || fs || "middle" || rs || "view.show" || fs || 4 || fs || 0
call ok "a view in a panel; its text in the middle; hidden with its panel", (.OodPhoneWire~views[5]~parent == .OodPhoneWire~views[4]) .OodPhoneWire~views[5]~across .OodPhoneWire~views[5]~isVisible, "1 center 0"
call AndroidBatch "device.menu" || fs || "About" || fs || "Close"
.OodPhone~menuChosen(2)
call ok "the app's menu: a choice is the screen's event", .OodPhone~menuItems~items AndroidEvent(0)~changeStr(fs, "|"), "2 0|menu|2 Close"
call AndroidBatch "device.dialog" || fs || 9 || fs || "Title" || fs || "Sure?" || fs || "Yes" || fs || "No" || fs
call ok "a box: its answer is the screen's event, with its token", AndroidEvent(0)~changeStr(fs, "|") .OodPhone~said[1], "0|dialog|9 2 box: Sure?"
call AndroidBatch "device.date" || fs || 10 || fs || "2027-01-01" || rs || "view.popup" || fs || 1 || fs || 11 || fs || "One" || fs || "Two"
call ok "a date, a menu at a view", AndroidEvent(0)~changeStr(fs, "|") AndroidEvent(0)~changeStr(fs, "|"), "0|date|10 2027-02-03 0|popup|11 2"
parse value AndroidBatch("root.size") with w hh
.OodPhone~turn
call ok "the root's size; turned: an event", w hh AndroidEvent(0)~changeStr(fs, "|"), "360 568 0|resize|640 288"
call ok "the device's facts, by the app's names", AndroidBatch("device.info")~makeArray(nl)~makeString("L", " ")~contains("widthPx=640"), 1
call AndroidBatch "view.remove" || fs || 4 || rs || "root.clear"
call ok "cleared", .OodPhone~views~items .OodPhone~menuItems~items, "0 0"
call ok "a script with no more to do ends a waiting program", stuck(), 1

/* their android.cls on it */
from = oodAndroidClsFile()
if from == "" then say "  SKIP the oorexx_android package is not here (ESTATE_PACKAGES, or ANDROID_CLS): its android.cls and its samples are not run"
else do
  theirs = oodReadFile(from)
  mine = oodAndroidFor(theirs)
  call ok "their android.cls: only its two external routines are taken out", theirs~makeArray(nl)~items - mine~makeArray(nl)~items + 1 mine~contains(" external ") mine~contains('::requires "OodAndroidWire.cls"'), "2 0 1"
  f = .File~new(.File~temporaryPath~string || "/t54" || random(1, 999999))~absolutePath
  .File~new(f)~makeDirs
  call put f"/android.cls", mine
  samples = filespec("location", from) || "../../samples/"
  do name over .array~of("nativehello", "nativekit", "nativepaint", "nativeapp")
    if \SysIsFile(samples || name".rex") then do; say "  SKIP their" name".rex is not in this package"; iterate; end
    call put f"/"name".rex", oodReadFile(samples || name".rex")
    call sample f, name
  end
  /* a screen made here, with what the package has had since 0.1-dev21 */
  d = .OodDesign~new("Shop"); d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568); d~setProp("form", "title", "Shop")
  t = d~addControl("TAB", 0, 0); d~setGeometry(t, 0, 0, 360, 500); d~setProp(t, "tabs", "Stock|Groups|Order"); d~setProp(t, "anchor", "LEFT RIGHT TOP BOTTOM")
  lv = d~addControl("LISTVIEW", 16, 60); d~setProp(lv, "page", t":1"); d~setProp(lv, "anchor", "LEFT RIGHT TOP BOTTOM")
  call ok "a list view on a screen: sized for a finger, its columns in dp", d~control(lv)~w d~control(lv)~h d~getProp(lv, "columns"), "328 200 Name:180|Value:140"
  d~setProp(lv, "columns", "Item:180|Price:90")
  tv = d~addControl("TREEVIEW", 16, 60); d~setProp(tv, "page", t":2"); d~setProp(tv, "nodes", "Fruit|.Apple|.Pear|Tools|.Saw")
  st = d~addControl("STATIC", 16, 60); d~setProp(st, "page", t":3"); d~setProp(st, "text", "Wanted on"); d~setProp(st, "opts", "RIGHT")
  dt = d~addControl("DATETIME", 16, 100); d~setProp(dt, "page", t":3")
  o = d~addControl("STATIC", 16, 520); d~setGeometry(o, 16, 520, 328, 24); d~setProp(o, "anchor", "LEFT RIGHT BOTTOM"); d~setProp(o, "text", "-")
  m1 = d~addControl("MENUITEM", 0, 0); d~setProp(m1, "text", "&About")
  ms = d~addControl("MENUITEM", 0, 0); d~setProp(ms, "text", "-")
  m2 = d~addControl("MENUITEM", 0, 0); d~setProp(m2, "text", "Close")
  d~setEventCode("form", "INIT", 'self~'lv'~rows = .array~of(.array~of("Apple", "0.40"), .array~of("Saw", "12.00"))')
  d~setEventCode(lv, "SELECTCHANGED", 'use arg view, row' || nl || '.local~t54 = .local~t54 "row" row')
  d~setEventCode(tv, "SELCHANGED", 'use arg tree, node' || nl || '.local~t54 = .local~t54 "node" node~text')
  d~setEventCode(t, "SELCHANGE", 'use arg tabs, n' || nl || '.local~t54 = .local~t54 "tab" n')
  d~setEventCode(dt, "DATETIMECHANGE", 'use arg view, chosen' || nl || '.local~t54 = .local~t54 "date" chosen view~text')
  d~setEventCode(m1, "CLICKED", '.local~t54 = .local~t54 "about" .Android~messageBox("A shop.", "About", "Fine", "Hm")')
  d~setEventCode(m2, "CLICKED", 'self~close')
  g = .OodAndroidGen~new(d)
  text = d~generate
  call ok "nothing a screen cannot have; it needs the newer android.cls", g~problems~items g~needsNew, "0 1"
  call ok "written: tabs, pages as parents, a table, a tree, a date, a menu, a label to the right", -
    text~contains('self~'t' = .AndroidTabs~new') text~contains('self~'lv' = .Android~view("table", self~'t'~panel(1))') text~contains('self~'lv'~columns(.array~of("Item", "Price"), .array~of(180, 90))') -
    text~contains('self~'tv' = .AndroidTree~new(self~'t'~panel(2))') text~contains('at[2] = self~'tv'~add("Pear", at[1])') text~contains('self~'dt'~on("click", self, "oodPickDate")') -
    text~contains('.Android~menu(.array~of("About", "Close"))') text~contains('self~'st'~gravity("right")'), "1 1 1 1 1 1 1 1"
  call ok "  a view on a page is placed in the page, and grows with it", text~contains("self~"lv"~place(16, 16, max(8, 328 + dw), max(8, 200 + dh))") text~contains("self~"dt"~place(16, 56, 160, 48)"), "1 1"
  d2 = .OodDesign~fromSource(text)
  call ok "  read again: the same program", d2~generate == text, 1
  call put f"/Shop.rex", text
  .local~t54 = ""
  shop = .Shopper~new; .OodPhone~headless = shop; .OodPhoneWire~begin
  call (f"/Shop.rex")
  call ok "the screen on the phone: a table's rows, the tree's rows, a label to the right", shop~seen~makeString("L", "; "), "2 Item,Price; + Fruit/+ Tools; - Fruit/       Apple/       Pear/+ Tools; right; 16 240 608 24"
  call ok "  what its events saw", .local~t54~space, "row 2 tab 2 node Fruit node Pear tab 3 date 2027-02-03 2027-02-03 about 2"
  plain = .OodDesign~new("Old"); plain~setProp("form", "target", "android"); plain~addControl("PUSHBUTTON", 5, 5)
  call ok "a screen of buttons and lists needs no newer android.cls", .OodAndroidGen~new(plain)~needsNew, 0
  do x over .array~of("android.cls", "Shop.rex", "nativehello.rex", "nativekit.rex", "nativepaint.rex", "nativeapp.rex"); call SysFileDelete f"/" || x; end
  call SysRmDir f
end
say "t54_androidwire:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0

::requires "OodDesigner.cls"
::requires "OodAndroidWire.cls"
::requires "OodCompare.cls"
::routine ok
  use strict arg what, got, want
  .local~t.n += 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad += 1
  say "  FAIL" what": got ["got"], wanted ["want"]"
::routine put
  use strict arg name, text
  call SysFileDelete name
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text); s~close
::routine sample                           -- one of their samples, with a finger on every view
  use strict arg f, name
  all = .Everything~new; .OodPhone~headless = all; .OodPhoneWire~begin
  .output~destination(.Quiet~new)
  signal on syntax name sampleFailed
  call (f"/"name".rex")
  .output~destination
  call ok "their" name".rex runs here: views made, a finger on each, closed", (all~made > 3) (all~done >= all~made % 2) .OodPhone~views~items, "1 1 0"
  return
sampleFailed:
  .output~destination
  c = condition("O")
  call ok "their" name".rex runs here", c~message "line" c~position, ""
  return
::routine stuck
  signal on syntax name yes
  call AndroidEvent 200
  return 0
yes:
  return condition("O")~message~contains("no more to do")
::class Quiet                              -- (their samples say what they do: not into this test's lines)
::method say
::method lineout
::method charout
::class Still                              -- a phone nobody touches
::method idle; return .false
::method boxAnswer; return 2
::method dateAnswer; return "2027-02-03"
::method popupAnswer; return 2
::class Everything                         -- a finger on every view once, then Close
::attribute made get
::attribute done get
::method init; expose n made done; n = 0; made = 0; done = 0
::method boxAnswer; return 1
::method idle
  expose n todo made done
  P = .OodPhone
  if n = 0 then do
    todo = .array~new; made = P~views~items
    do v over P~views
      select case v~kind
        when "button" then if \v~text~caselessContains("close") then todo~append(.array~of("tap", v))
        when "check", "radio" then todo~append(.array~of("tap", v))
        when "edit", "memo" then do; todo~append(.array~of("tap", v)); todo~append(.array~of("type", v)); end
        when "list", "combo", "table" then todo~append(.array~of("choose", v))
        when "slider" then todo~append(.array~of("slide", v))
        when "canvas" then todo~append(.array~of("touch", v))
        otherwise nop
      end
    end
    todo~append(.array~of("turn")); todo~append(.array~of("menu"))
  end
  n += 1
  if n <= todo~items then do
    a = todo[n]; done += 1
    select case a[1]
      when "tap" then if a[2]~isVisible then P~tap(a[2])
      when "type" then P~type("ab", a[2])
      when "choose" then if a[2]~isVisible then P~choose(a[2], min(2, a[2]~rowCount))
      when "slide" then P~slide(a[2], 42)
      when "touch" then do; P~touch(a[2], "down 10 10"); P~touch(a[2], "move 40 30"); P~touch(a[2], "up 40 30"); end
      when "turn" then P~turn
      otherwise if P~menuItems~items > 0 then P~menuChosen(1)
    end
    return .true
  end
  do v over P~views
    if v~kind == "button" & v~text~caselessContains("close") & v~isVisible then do; P~tap(v); return .true; end
  end
  if P~menuItems~items > 0 then do i = 1 to P~menuItems~items
    if P~menuItems[i]~caselessContains("close") then do; P~menuChosen(i); return .true; end
  end
  return .false
::class Shopper                            -- through the shop
::attribute seen get
::method init; expose n seen; n = 0; seen = .array~new
::method boxAnswer; return 2
::method dateAnswer; return "2027-02-03"
::method find
  use arg kind, text = ""
  do v over .OodPhone~views
    if v~kind == kind & v~isVisible then if text == "" | v~text == text then return v
  end
  return .nil
::method idle
  expose n seen
  P = .OodPhone; n += 1
  select case n
    when 1 then do; t = self~find("table"); seen~append(t~rowList~items t~titles~makeString("L", ",")); P~choose(t, 2); end
    when 2 then P~tap(self~find("button", "Groups"))
    when 3 then do; l = self~find("list"); seen~append(l~itemList~makeString("L", "/")); P~choose(l, 1); end
    when 4 then do; l = self~find("list"); seen~append(l~itemList~makeString("L", "/")); P~choose(l, 3); end
    when 5 then P~tap(self~find("button", "Order"))
    when 6 then do
      seen~append(self~find("label", "Wanted on")~across)
      do v over P~views; if v~kind == "button" & v~text~pos("-") > 0 & v~isVisible then b = v; end
      P~tap(b)
    end
    when 7 then P~turn
    when 8 then do
      do v over P~views; if v~kind == "label" & v~parent == P~views[1] then seen~append(v~rect~makeString("L", " ")); end
      P~menuChosen(1)
    end
    when 9 then P~menuChosen(2)
    otherwise return .false
  end
  return .true
