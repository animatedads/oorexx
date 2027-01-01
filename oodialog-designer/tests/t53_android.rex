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

/* t53_android.rex -- a screen for Android: the design's target, the program
   written for .Android, and that program run on the emulated phone without
   a window: taps, typing, a list, a slider, the keyboard, the phone turned.
   The oorexx_android package's own samples run on the emulated phone too,
   and its rxa tool checks the application made here, when the estate is there.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).                        */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
d = .OodDesign~new("Greeter")
d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568); d~setProp("form", "title", "Greeter")
call ok "the target is kept", d~getProp("form", "target"), "android"
signal on syntax name refused
d~setProp("form", "target", "toaster"); call ok "another target is refused", 0, 1
refused:
signal off syntax
call ok "another target is refused", d~getProp("form", "target"), "android"
b = d~addControl("PUSHBUTTON", 16, 108)
call ok "a new view has a finger's size", d~control(b)~w d~control(b)~h, "120 48"
d~setProp(b, "text", "Greet")
e = d~addControl("EDIT", 16, 48); d~setGeometry(e, 16, 48, 328, 48); d~setProp(e, "anchor", "LEFT TOP RIGHT"); d~setProp(e, "tip", "name")
c = d~addControl("PUSHBUTTON", 224, 108); d~setProp(c, "text", "Close"); d~setProp(c, "anchor", "TOP RIGHT")
k = d~addControl("CHECKBOX", 16, 168); d~setProp(k, "text", "Loud")
l = d~addControl("LISTBOX", 16, 216); d~setGeometry(l, 16, 216, 328, 150); d~setProp(l, "items", "Hello|Good day")
s = d~addControl("TRACKBAR", 16, 380); d~setProp(s, "max", 10)
o = d~addControl("STATIC", 16, 516); d~setGeometry(o, 16, 516, 328, 40); d~setProp(o, "anchor", "LEFT RIGHT BOTTOM"); d~setProp(o, "text", "")
m = d~addControl("STATIC", 130, 440); d~setGeometry(m, 130, 440, 100, 24); d~setProp(m, "anchor", ""); d~setProp(m, "text", "mid")
d~setEventCode(b, "CLICKED", "expose word times" || nl || "if \var('WORD') then word = 'Hello'" || nl || "t = word',' self~txt1~text'!'" || nl || "if self~chk1~checked then t = t~upper" || nl || "self~lbl1~text = t")
d~setEventCode(l, "SELCHANGE", "expose word" || nl || "use arg view, n" || nl || "word = .array~of('Hello', 'Good day')[n]")
d~setEventCode(s, "DRAG", "use arg view, value" || nl || "self~lbl2~text = 'at' value")
d~setEventCode(c, "CLICKED", "self~close")
d~setEventCode("form", "INIT", ".Android~toast('ready')")
d~setMethod("twice", "use arg n" || nl || "return n * 2")
text = d~generate
call ok "written for .Android", text~contains('::requires "android.cls"') text~contains(".Android~pump") text~contains('self~btn1~on("click", self, "on_btn1_clicked")'), "1 1 1"
call ok "  no ooDialog in it", text~caselessContains("UserDialog") text~contains("ooDialog.cls"), "0 0"
call ok "  anchors: stretched, moved, kept to the middle", text~contains("self~txt1~place(16, 48, max(8, 328 + dw), 48)") text~contains("self~btn2~place(224 + dw, 108, 120, 48)") text~contains("self~lbl2~place(130 + dw % 2, 440 + dh % 2, 100, 24)"), "1 1 1"
d2 = .OodDesign~fromSource(text)
call ok "read again: the same design, the same program", d2~getProp("form", "target") d2~controls~items (d2~generate == text), "android 8 1"
call ok "  its code with it", d2~getEventCode("trk1", "DRAG")~makeArray(nl)[2], "self~lbl2~text = 'at' value"
t = d~addControl("UPDOWN", 10, 10)
g = .OodAndroidGen~new(d)
call ok "a control Android has not: said, and left out", g~problems~items d~generate~contains("-- NOT ON ANDROID:" t), "1 1"
d~removeControl(t)
plain = .OodDesign~new("Plain"); x = plain~addControl("PUSHBUTTON", 5, 5)
call ok "a dialog is still a dialog", plain~generate~contains("subclass UserDialog") plain~control(x)~w, "1 50"

/* run on the emulated phone */
f = .File~new(.File~temporaryPath~string || "/t53" || random(1, 999999))~absolutePath
.File~new(f)~makeDirs
call put f"/Greeter.rex", text~changeStr('::requires "android.cls"', '::requires "OodAndroidPreview.cls"')
h = .Finger~new
.Android~headless = h
call (f"/Greeter.rex")
call ok "the screen: its views, its title, a toast", h~seen[1], "8 Greeter toast: ready"
call ok "typed, with the keyboard up the label stands higher", h~seen[2], "1 256"
call ok "greeted", h~seen[3], "Hello, Tom!"
call ok "a list's item, a check", h~seen[4], "GOOD DAY, TOM!"
call ok "a slider", h~seen[5], "at 7"
call ok "turned: stretched, moved, in the middle", h~seen[6], "640x288 608 504 270"
call ok "a larger phone", h~seen[7], "412x843 380"
call ok "closed", h~seen[8] .Android~views~items, "1 0"

/* an error in a handler does not end the phone */
.Android~reset; .Android~headless = h
v = .Android~view("button"); v~on("click", .Bad~new, "boom")
.Android~tap(v)
call ok "an error in a handler is shown", .Android~toastText~left(5) .Android~said[1]~left(6), "Error error:"
call ok "a kind there is not", noKind(), 1

/* the application for the phone */
files = .OodAndroidGen~new(d)~rxaFiles
call ok "the application's files", files[1][1] files[2][1] files[1][2]~makeArray(nl)[3], "RXA-INF/MANIFEST Greeter.rex Main: Greeter.rex"
estate = value("ESTATE_PACKAGES", , "ENVIRONMENT")
tool = ""
if estate \== "" then do
  call SysFileTree estate"/oorexx_android_v*", "p.", "DO"
  best = ""
  do i = 1 to p.0; if SysIsFile(p.i"/tools/rxa.rex") then if p.i > best then best = p.i; end   -- (the newest that has the tool)
  if best \== "" then tool = best
end
if tool == "" then say "  SKIP the oorexx_android package is not here: its rxa tool and its samples are not run"
else do
  do x over files
    p = f"/app/" || x[1]; .File~new(filespec("location", p))~makeDirs; call put p, x[2]
  end
  address system 'cd "'f'/app" && zip -q -r ../Greeter.rxa RXA-INF Greeter.rex' with output stem zo. error stem ze.
  if rc \= 0 then say "  SKIP no zip here: the .rxa is not made"
  else do
    address system 'rexx "'tool'/tools/rxa.rex" check "'f'/Greeter.rxa"' with output stem co. error stem ce.
    call ok "their rxa tool passes it (rc)", rc, 0
  end
  /* their own samples, on the emulated phone */
  src = oodReadFile(tool"/samples/nativehello.rex")
  call put f"/nativehello.rex", src~changeStr("'android.cls'", "'OodAndroidPreview.cls'")
  .Android~reset; h2 = .Hello~new; .Android~headless = h2
  call (f"/nativehello.rex")
  call ok "their nativehello.rex runs here", h2~seen, "5 Hello, Ann! Greeted 1 time(s)."
end
do x over .array~of("/Greeter.rex", "/nativehello.rex", "/Greeter.rxa", "/app/Greeter.rex", "/app/RXA-INF/MANIFEST"); call SysFileDelete f || x; end
do x over .array~of("/app/RXA-INF", "/app", ""); call SysRmDir f || x; end
-- (v0.98) a group box holds what lies inside it; a list view's rows
d = .OodDesign~new("G"); d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568)
bt = d~addControl("PUSHBUTTON", 40, 120)
g = d~addControl("GROUPBOX", 16, 100); d~setGeometry(g, 16, 100, 328, 200); d~setProp(g, "anchor", "LEFT RIGHT TOP")
g2 = d~addControl("GROUPBOX", 32, 180); d~setGeometry(g2, 32, 180, 280, 100)
e = d~addControl("EDIT", 40, 190); d~setProp(e, "anchor", "LEFT RIGHT TOP")
lv = d~addControl("LISTVIEW", 16, 400); d~setProp(lv, "rows", "Apple;0.40|Saw;12.00")
text = .OodAndroidGen~new(d)~generate~makeString
call ok "a box is made before what stands in it", (text~pos('view("panel")') < text~pos('view("button", self~'g')')), 1
call ok "  a box in a box, a view in that", text~contains('self~'g2' = .Android~view("panel", self~'g')') text~contains('self~'e' = .Android~view("edit", self~'g2')'), "1 1"
call ok "  places are within the box", text~contains('self~'bt'~place(24, 20, 120, 48)') text~contains('self~'e'~place(8, 10, 240, 48)'), "1 1"
call ok "a list view's rows", text~contains('self~'lv'~rows = .array~of(.array~of("Apple", "0.40"), .array~of("Saw", "12.00"))'), 1
-- (v0.99) how a view looks: letters, bold, colours; the screen's background
d = .OodDesign~new("L"); 
call ok "no look on a dialog", d~propNames(d~addControl("STATIC", 0, 0))~wordPos("fontsize") d~propNames("form")~wordPos("back"), "0 0"
d = .OodDesign~new("L"); d~setProp("form", "target", "android"); d~setProp("form", "back", "#FFF8E1")
st = d~addControl("STATIC", 16, 16); d~setProp(st, "fontsize", 22); d~setProp(st, "bold", 1); d~setProp(st, "colour", "#b00020")
bt = d~addControl("PUSHBUTTON", 16, 60); d~setProp(bt, "back", "#1565C0")
cb = d~addControl("CHECKBOX", 16, 120); d~setProp(cb, "bold", 1)
ls = d~addControl("LISTBOX", 16, 170); d~setProp(ls, "fontsize", 12)
gb = d~addControl("GROUPBOX", 16, 400); d~setProp(gb, "back", "#E0F2F1")
pl = d~addControl("STATIC", 16, 540)
text = d~generate
call ok "a look in the program", text~contains('self~oodRoot~color("", "#FFF8E1")') text~contains('self~'st'~font(22, .true)') text~contains('self~'st'~color("#B00020", "")') text~contains('self~'bt'~color("", "#1565C0")'), "1 1 1 1"
call ok "  bold alone, a list's letters, a box's colour once", text~contains('self~'cb'~font(14, .true)') text~contains('self~'ls'~itemFont(12)') text~contains('self~'gb'~color("", "#E0F2F1")') text~contains('#EEEEEE'), "1 1 1 0"
call ok "  nothing given, nothing written", text~contains('self~'pl'~font') text~contains('self~'pl'~color'), "0 0"
d2 = .OodDesign~fromSource(text)
call ok "  read again: the same", d2~getProp("form", "back") d2~getProp(st, "colour") (d2~generate == text), "#FFF8E1 #B00020 1"
bad = 0
do w over .array~of("fontsize 5", "fontsize big", "bold 2", "colour red", "back #12345G")
  parse var w key v
  if refuses(d, st, key, v) then bad += 1
end
call ok "  what is no size and no colour is refused", bad d~getProp(st, "fontsize") d~getProp(st, "colour"), "5 22 #B00020"
d~setProp(st, "colour", ""); call ok "  taken back", d~generate~contains('self~'st'~color'), 0
say "t53_android:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0

::routine refuses
  signal on syntax name yes
  use strict arg d, c, key, v
  d~setProp(c, key, v)
  return .false
yes:
  return .true
::routine noKind
  signal on syntax name no
  v = .Android~view("hologram")
  return 0
no:
  return 1
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
::routine ok
  use strict arg what, got, want
  .local~t.n += 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad += 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::class Bad
::method boom
  raise syntax 93.900 array("boom")
::class Hello                             -- a finger for their sample
::attribute seen
::method pumped
  v = .Android~views
  .Android~tap(v[2]); .Android~type("080808"x || "Ann")
  .Android~tap(v[3])
  self~seen = v~items v[5]~text
  .Android~tap(v[4])
::class Finger                            -- what a person does on the phone
::attribute seen
::method pumped
  A = .Android; v = A~views~section(2); s = .array~new          -- (the first is the panel the others stand on, v0.100)
  -- btn1 txt1 btn2 chk1 lst1 trk1 lbl1 lbl2
  s~append(v~items A~titleText A~said[1])
  A~tap(v[2]); A~type("Tom")
  s~append(A~keyboardUp v[7]~rect[2])
  A~tap(v[1]); s~append(v[7]~text)
  A~choose(v[5], 2); A~tap(v[4]); A~tap(v[1]); s~append(v[7]~text)
  A~slide(v[6], 7); s~append(v[8]~text)
  A~keyboard(.false); A~turn
  s~append(A~rootSize~makeString("L", "x") v[2]~rect[3] v[3]~rect[1] v[8]~rect[1])
  A~turn; A~turn(412, 915); s~append(A~rootSize~makeString("L", "x") v[2]~rect[3])
  A~tap(v[3]); s~append(A~stopped)
  self~seen = s
::requires "OodDesigner.cls"
::requires "OodCompare.cls"
::requires "OodAndroidPreview.cls"
