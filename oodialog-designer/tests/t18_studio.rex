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

/* t18_studio.rex -- the native designer's bridge (OodStudioBridge), with no
   dialog: the design as the canvas's items and the grid's properties, and
   changes back as the design's own calls.  Architecture: Tom Dyer.  Code:
   Claude (Opus 5.5).

   usage: rexx t18_studio.rex          (REXX_PATH: src and tests)            */
checks = 0
fails = 0
.OodUi~use("")
d = .OodDesign~new("Order")
b = .OodStudioBridge~new(d)
btn = d~addControl("PUSHBUTTON", 100, 80)
txt = d~addControl("EDIT", 10, 10)
mnu = d~addControl("MENUITEM", 0, 0)
m = b~canvasModel
call check "the canvas model: the form's size and title, the visual controls only", m~formW = 200 & m~formH = 120 & m~items~items = 2 & m~item(mnu) == .nil
it = m~item(btn)
call check "  an item: the control's place, kind and text (no &)", it~x = 100 & it~y = 80 & it~kind == "PUSHBUTTON" & it~text == "Button" & it~data == btn
call check "palette: the catalogue's order, a kind's label", b~paletteKinds[1] == "PUSHBUTTON" & b~kindLabel("EDIT")~length > 0
ps = b~properties(btn)
call check "a control's properties: name first, then x y w h as numbers", ps~items[1]~name == "name" & ps~property("x")~kind == "NUMBER" & ps~property("w")~value = 50
call check "  role is a choice of three; the kind shown, read only", ps~property("role")~kind == "CHOICE" & ps~property("role")~choices~items = 3 & ps~property("type")~readOnly
call check "  labels: the designer's own texts", ps~property("w")~label == "width"
call check "  each property knows its control", ps~property("text")~data == btn
fs = b~properties("form")
call check "the form's properties: resizable is a yes/no", fs~property("resizable")~kind == "BOOL" & fs~property("resizable")~value == .false & fs~property("title")~value == "My Dialog"
call check "apply: a text", b~apply(btn, "text", "OK") == "" & d~getProp(btn, "text") == "OK"
call check "apply: x through setGeometry", b~apply(btn, "x", 120) == "" & d~getProp(btn, "x") = 120
call check "  kept inside the form (200 wide, 50 wide button)", b~apply(btn, "x", 190) == "" & d~getProp(btn, "x") = 150
call check "apply: the form's width (v0.67: not taken for a control named form)", b~apply("form", "w", 260) == "" & d~getProp("form", "w") = 260
call check "  and its height", b~apply("form", "h", 140) == "" & d~getProp("form", "h") = 140
call check "  a control inside still fits", b~apply(btn, "x", 205) == "" & d~getProp(btn, "x") = 205
call check "  (back where the checks below expect it)", b~apply(btn, "x", 150) == "" & b~apply("form", "w", 200) == "" & d~getProp(btn, "x") = 150
call check "apply: a yes/no as 1 or 0", b~apply("form", "resizable", .true) == "" & d~getProp("form", "resizable") = 1
why = b~apply(btn, "name", "not a name")
call check "apply: a bad name refused, with the design's reason", why \== "" & d~control(btn) \== .nil
call check "apply: rename", b~apply(btn, "name", "btnOk") == "" & d~control("btnOk") \== .nil
call check "  a role", b~apply("btnOk", "role", "OK") == "" & d~getProp("btnOk", "role") == "OK"
b~syncModel(m)
call check "syncModel: the renamed item replaced, its new text", m~item(btn) == .nil & m~item("btnOk")~text == "OK" & m~item("btnOk")~x = 150
d~removeControl(txt)
chk = d~addControl("CHECKBOX", 20, 40)
d~setProp("form", "w", 260)
b~syncModel(m)
call check "  a control gone, one added, the form's width", m~item(txt) == .nil & m~item(chk) \== .nil & m~formW = 260 & m~items~items = 2

-- the agent box's context and member (v0.49): what an agent is told
ring = d~addControl("PUSHBUTTON", 20, 60)
d~setEventCode(ring, "CLICKED", "self~total")
d~setMethod("total", "return 1")
ctx = b~agentContext(.array~of("EVENT", ring, "CLICKED"))
call check "agentContext: the form, its controls, its methods, the open method", ctx~pos("An ooDialog UserDialog") = 1 & ctx~pos(ring "(PUSHBUTTON)") > 0 & ctx~pos("Its other methods: total") > 0 & ctx~pos("The code is the method on_" || ring || "_clicked, run on CLICKED of" ring || ".") > 0
call check "agentMember: Class.method, as the generated program has it", b~agentMember(.array~of("EVENT", ring, "CLICKED")) == d~getProp("form", "name") || ".on_" || ring || "_clicked" & b~agentMember(.array~of("METHOD", "total")) == d~getProp("form", "name") || ".total"
call check "agentMember: none with nothing open", b~agentMember(.nil) == ""

-- the page's form chrome (v0.52): the menu bar from the menu items, the tray, the code marks
d2 = .OodDesign~new("Chrome")
m1 = d2~addControl("MENUITEM", 0, 0); d2~setProp(m1, "popup", "&File"); d2~setProp(m1, "text", "&Open")
m2 = d2~addControl("MENUITEM", 0, 0); d2~setProp(m2, "popup", "&File"); d2~setProp(m2, "text", "-")
m3 = d2~addControl("MENUITEM", 0, 0); d2~setProp(m3, "popup", "&Help"); d2~setProp(m3, "text", "About")
tm = d2~addControl("TIMER", 0, 0); d2~setProp(tm, "interval", 5)
bt = d2~addControl("PUSHBUTTON", 10, 10)
d2~setEventCode(bt, "CLICKED", "say 1")
d2~setEventCode(m1, "CLICKED", "say 2")
b2 = .OodStudioBridge~new(d2)
cm = b2~canvasModel
call check "chrome: the menu bar's popups, in order, each once", cm~menuBar~items = 2 & cm~menuBar[1] == "&File" & cm~menuBar[2] == "&Help"
call check "  the tray: the menu items and the timer, labelled", cm~tray~items = 4 & cm~tray[1][2] == "Menu" m1": File > Open" & cm~tray[2][2]~pos("----") > 0 & cm~tray[4][2] == "Timer" tm "(5 s)"
call check "  the code marks: how many events have code", cm~marks[bt~upper] = 1 & cm~marks[m1~upper] = 1 & \cm~marks~hasIndex(tm~upper)
d2~setEventCode(bt, "CLICKED", "")
b2~syncModel(cm)
call check "  followed by syncModel: code gone, mark gone", \cm~marks~hasIndex(bt~upper)

-- the Repository's Changes (v0.55): a line diff
df = oodLineDiff(.array~of("a", "b", "c"), .array~of("a", "x", "c", "d"))
call check "oodLineDiff: kept, gone, added, in order", df~items = 5 & df[1][1] == " " & df[2][1] == "-" & df[2][2] == "b" & df[3][1] == "+" & df[3][2] == "x" & df[5][1] == "+" & df[5][2] == "d"
-- the form in another language (v0.55)
d3 = .OodDesign~new("Till")
b3 = d3~addControl("PUSHBUTTON", 10, 10)
d3~setLanguages("en de")
d3~setString("de", b3".text", "&Klingeln")
d3~setString("de", "form.title", "Kasse")
br3 = .OodStudioBridge~new(d3)
m3 = br3~canvasModel
call check "the form in its base language", m3~item(b3)~text == "Button" & m3~title == "My Dialog"
br3~lang = "de"
br3~syncModel(m3)
call check "  and in de: its texts and its title", m3~item(b3)~text == "Klingeln" & m3~title == "Kasse"
br3~lang = ""
br3~syncModel(m3)
call check "  and back", m3~item(b3)~text == "Button"
call check "  nothing changed: every line kept", oodLineDiff(.array~of("p", "q"), .array~of("p", "q"))~items = 2 & oodLineDiff(.array~new, .array~of("n"))[1][1] == "+"
say "t18_studio:" checks - fails "of" checks "checks passed"
return fails <> 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::requires "OodStudioBridge.cls"
