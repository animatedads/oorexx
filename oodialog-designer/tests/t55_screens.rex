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
/* t55_screens.rex -- (v0.100) two Android screens and the way between them: the
   project's screens a screen opens, their ::requires, the application's files;
   then both on the emulated phone's wire under oorexx_android's own
   android.cls: opened, back by the Back key and by close, what was typed kept.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
p = .OodProject~new("Two")
a = .OodDesign~new("First"); a~setProp("form", "target", "android"); a~setProp("form", "w", 360); a~setProp("form", "h", 568); a~setProp("form", "title", "First")
ed = a~addControl("EDIT", 16, 16)
go = a~addControl("PUSHBUTTON", 16, 80); a~setProp(go, "text", "Open")
an = a~addControl("STATIC", 16, 140); a~setProp(an, "text", "-")
m = a~addControl("MENUITEM", 0, 0); a~setProp(m, "text", "About")
a~setEventCode(go, "CLICKED", "d = .Second~new" || nl || "d~"'lbl1'"~text = self~"ed"~text")
call ok "a menu entry with no code yet: no SELECT without a WHEN", a~generate~contains("select case number"), 0
a~setEventCode(m, "CLICKED", "self~close")
a~setMethod("returned", "use arg screen" || nl || "self~"an"~text = 'back from' screen~class~id")
b = .OodDesign~new("Second"); b~setProp("form", "target", "android"); b~setProp("form", "w", 360); b~setProp("form", "h", 568); b~setProp("form", "title", "Second"); b~setProp("form", "back", "#E0F2F1")
lb = b~addControl("STATIC", 16, 16)
cl = b~addControl("PUSHBUTTON", 16, 80); b~setProp(cl, "text", "Done")
b~setEventCode(cl, "CLICKED", "self~close")
c = .OodDesign~new("Third"); c~setProp("form", "target", "android")
e = .OodDesign~new("Desk")
fa = p~addForm(a); fb = p~addForm(b); fc = p~addForm(c); fe = p~addForm(e)
call ok "the screens it opens", names(p~screensOf(a)) "|" names(p~screensOf(b)) || "|", "Second | |"
b~setMethod("more", ".Third~new; .Desk~new")
call ok "  and those they open; a dialog is none", names(p~screensOf(a)), "Second Third"
call ok "joined: a ::requires for each; then nothing to add", p~joinScreens a~requires~makeString("L", " ") b~requires~makeString("L", " ") p~joinScreens, "1 Second.rex Third.rex 0"
others = .array~new; do f over p~screensOf(a); others~append(f~design); end
files = .OodAndroidGen~new(a)~rxaFiles(others); s = ""; do f over files; s = s f[1]; end
call ok "the application has them", s~strip, "RXA-INF/MANIFEST First.rex Second.rex Third.rex"
b~setMethod("more", ""); b~removeRequire("Third.rex")
acts = a~actionsFor("form")
call ok "what can be inserted is Android's", acts~contains(".OtherScreen~new") acts~contains("infoDialog") a~actionsFor(ed)~contains("setText") e~actionsFor("form")~contains("infoDialog") e~actionsFor("form")~contains(".Android"), "1 0 0 1 0"
from = oodAndroidClsFile()
if from == "" then say "  SKIP the oorexx_android package is not here (ESTATE_PACKAGES, or ANDROID_CLS): the screens are not run"
else do
  f = .File~new(.File~temporaryPath~string || "/t55" || random(1, 999999))~absolutePath
  .File~new(f)~makeDirs
  call put f"/android.cls", oodAndroidFor(oodReadFile(from))
  call put f"/First.rex", a~generate
  call put f"/Second.rex", b~generate
  h = .Finger~new; .OodPhone~reset; .OodPhone~headless = h; .OodPhoneWire~begin
  call (f"/First.rex")
  s = h~seen
  call ok "the first screen", s[1], "First [Open -] menu 1 back 0"
  call ok "the second over it: its own title, no menu, the Back key its own", s[2], "Second [Done typed] menu 0 back 1"
  call ok "  the Back key: the first again, its text kept, its own method told", s[3], "First [Open back from SECOND] menu 1 back 0 typed"
  call ok "  opened again, closed by its button", s[4] "/" s[5], "Second [Done typed] menu 0 back 1 / First [Open back from SECOND] menu 1 back 0 typed"
  call ok "  the first one closed: the program ends, nothing is left", .OodPhone~views~items, "0"
  do x over .array~of("/android.cls", "/First.rex", "/Second.rex"); call SysFileDelete f || x; end
  call SysRmDir f
end
say "t55_screens:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0
::routine names
  use strict arg forms
  s = ""; do f over forms; s = s f~name; end
  return s~strip
::class Finger
::attribute seen get
::method init; expose n seen; n = 0; seen = .array~new
::method now private                       -- title, the texts of the buttons and labels that show, the menu, whose the Back key is
  P = .OodPhone; bs = ""; l = ""; e = ""
  do v over P~views
    if \v~isVisible then iterate
    if v~kind == "button" then bs = bs v~text
    if v~kind == "label" then l = l v~text
    if v~kind == "edit" then e = " "v~text
  end
  return P~titleText "[" || bs~strip || l"] menu" P~menuItems~items "back" (P~backWanted == .true) || e
::method button
  use strict arg text
  do v over .OodPhone~views; if v~kind == "button" & v~text == text & v~isVisible then return v; end
  return .nil
::method idle
  expose n seen
  P = .OodPhone; n += 1
  select case n
    when 1 then do
      seen~append(self~now~strip)
      do v over P~views; if v~kind == "edit" then P~tap(v); end
      P~type("typed"); P~tap(self~button("Open"))
    end
    when 2 then do; seen~append(self~now); P~fire(.nil, "back", ""); end
    when 3 then do; seen~append(self~now); P~tap(self~button("Open")); end
    when 4 then do; seen~append(self~now); P~tap(self~button("Done")); end
    when 5 then do; seen~append(self~now); P~menuChosen(1); end
    otherwise return .false
  end
  return .true
::routine put
  use strict arg name, text
  call SysFileDelete name
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text); s~close
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then say "  ok  " what
  else do; .local~t.bad = .t.bad + 1; say "  FAIL" what": got ["got"], wanted ["want"]"; end
::requires "OodDesigner.cls"
::requires "OodProject.cls"
::requires "OodAndroidWire.cls"
::requires "OodCompare.cls"
