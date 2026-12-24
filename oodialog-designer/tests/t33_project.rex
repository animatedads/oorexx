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

/* t33_project.rex -- the tabbed workspace's model (v0.60): the design's change
   bus (each change told once, after it has succeeded; a refused one told to
   nobody; a failing listener skipped), and the project: its forms and
   documents, every view of one document told of another's change, the file
   written and read back, and the overview of which form opens which.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t33_project.rex                                               */
checks = 0; fails = 0
.OodUi~use("en")

-- the change bus
d = .OodDesign~new("Logon")
heard = .OodHeard~new
d~addListener(heard)
b = d~addControl("PUSHBUTTON", 10, 10)
call check "a control added: told once, ADDCONTROL", heard~lines~items == 1 & heard~lines[1]~word(1) == "ADDCONTROL" & d~revision == 1
call check "  the mutator's result is kept", b == "btn1"
heard~clear
d~setProp(b, "name", "btnGo")
call check "a rename by setProp (it renames inside): told once, SETPROP", heard~lines~items == 1 & heard~lines[1]~word(1) == "SETPROP"
heard~clear
signal on syntax name refusedOk
d~setProp("btnGo", "name", "not a name")
call check "a refused change: raised", .false
refusedOk:
signal off syntax
call check "  and told to nobody", heard~lines~items == 0 & d~revision == 2
bad = .OodBadListener~new
d~addListener(bad)
d~setEventCode("btnGo", "CLICKED", "say 'go'")
call check "a failing listener does not stop the change or the others", d~getEventCode("btnGo", "CLICKED") == "say 'go'" & heard~lines~items == 1
d~removeListener(heard); heard~clear
d~setProp("form", "title", "Log on")
call check "a listener removed hears nothing", heard~lines~items == 0

-- the project
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
dir = tmp"/ood-t33-"random(1, 99999)
call SysMkDir dir
p = .OodProject~new("Bank")
ph = .OodHeard~new
p~addListener(ph)
lf = p~addForm(d)
ac = p~addForm(.OodDesign~new("Accounts"))
call check "two forms; each named by its design", p~forms~items == 2 & p~formNamed("accounts") == ac & p~formOf(d) == lf
signal on syntax name twiceOk
p~addForm(.OodDesign~new("Logon"))
call check "a second form of the same name: refused", .false
twiceOk:
signal off syntax
call check "  refused, said why", condition("O")["ADDITIONAL"][1]~pos("Logon") > 0
lf~dirty = .false; ph~clear
ac~design~addControl("EDIT", 4, 4)
call check "a change to a form's design: the form is dirty, the project told", ac~dirty & ph~lines~items == 1 & ph~lines[1]~word(1) == "ADDCONTROL"
-- one document, two views (a form's docs beside it, and the document's own tab)
doc = p~docFor(lf)
call check "a form's documentation made the first time it is asked for", doc~name == "Logon" & lf~docName == "Logon" & doc~text~pos("# Log on") = 1 & p~docFor(lf) == doc
v1 = .OodHeard~new; v2 = .OodHeard~new
doc~addView(v1); doc~addView(v2)
doc~setText("# Log on" || "0a"x || "Who may use it.", v1)
call check "a document changed in one view: the other told, not the one it came from", v2~lines~items == 1 & v1~lines~items == 0
call check "  every view reads the same text", doc~text~pos("Who may use it.") > 0
-- the overview
lf~design~setEventCode("btnGo", "CLICKED", "dlg = .Accounts~new" || "0a"x || "dlg~execute('SHOWTOP')")
call check "the overview: the form whose code opens another, linked to it", p~links~items == 1 & p~links[1][1] == lf & p~links[1][2] == ac
g = .OodFlowMermaid~read(p~overview)
call check "  as a chart: a node a form, an edge a link", g~nodes~items == 2 & g~edges~items == 1 & g~node("Logon") \== .nil
-- written and read back
why = p~save(dir"/bank.oodproj")
call check "the project saved: its file, both programs, the document", why == "" & SysFileExists(dir"/bank.oodproj") & SysFileExists(dir"/Logon.rex") & SysFileExists(dir"/Accounts.rex") & SysFileExists(dir"/Logon.md") & \lf~dirty & \doc~dirty
q = .OodProject~read(dir"/bank.oodproj")
call check "read back: its forms, in order, with their documentation", q~name == "Bank" & q~forms~items == 2 & q~forms[1]~name == "Logon" & q~forms[1]~docName == "Logon"
call check "  the document's text, the forms' code", q~docNamed("Logon")~text~pos("Who may use it.") > 0 & q~formNamed("Logon")~design~getEventCode("btnGo", "CLICKED")~pos(".Accounts~new") > 0
call check "  nothing changed yet", \q~dirty & \q~forms[1]~dirty & \q~docNamed("Logon")~dirty
-- (v0.71) the bundle: the whole project in one text, for the page
p~layout = "oodialog"
tricky = "# Notes" || "0a"x || "== FILE CHARS 3 NAME x.rex" || "0a"x || "-- ooDialog Designer project bundle 1" || "0a"x || "ünïcode, and no line end at the end"
p~addDoc("Notes", "notes.md", tricky)
b = p~bundle
call check "the bundle: one text, its head first", b~left(37) == "-- ooDialog Designer project bundle 1" & b~pos("== PROJECT CHARS") > 0
r = .OodProject~fromBundle(b)
call check "  read back: the project, its layout, its forms in order", r~name == "Bank" & r~layout == "oodialog" & r~forms~items == 2 & r~forms[2]~name == "Accounts" & r~path == ""
call check "  each form's code and documentation", r~formNamed("Logon")~design~getEventCode("btnGo", "CLICKED")~pos(".Accounts~new") > 0 & r~forms[1]~docName == "Logon"
call check "  a document that looks like a bundle comes back as it was", r~docNamed("Notes")~text == tricky & r~docNamed("Logon")~text~pos("Who may use it.") > 0
call check "  nothing changed yet", \r~dirty & \r~forms[1]~dirty
call check "  the same bundle again", r~bundle == b
sm = r~summary~makeArray("0a"x)
call check "the summary: a line a form, a document, a link, and the layout", sm[1]~left(10) == "FORM" || "09"x || "Logon" & sm~items == 6 & sm[5] == "LINK" || "09"x || "Logon" || "09"x || "Accounts" & sm[6] == "LAYOUT" || "09"x || "oodialog"
call check "a text that is not a bundle: refused", oodT33Refused("# just notes")~pos("not a project bundle") > 0
call check "  one cut short: refused, saying where", oodT33Refused(b~left(b~length - 40))~pos("cut short") > 0
call check "  one with a bad part: refused, saying which", oodT33Refused(b~changeStr("== PROJECT CHARS", "== PROJECT COUNT"))~pos("cannot be read at") > 0
call check "  one whose form's program is missing: refused", oodT33Refused(b~changeStr("NAME Accounts.rex", "NAME Other.rex"))~pos("Accounts.rex") > 0
call SysFileTree dir"/*", "f.", "FO"
do i = 1 to f.0; call SysFileDelete f.i; end
call SysRmDir dir

say "t33_project:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::class OodHeard
::attribute lines
::method init; self~lines = .array~new
::method clear; self~lines = .array~new
::method modelChanged
  use arg d, what, args
  self~lines~append(what)
::method projectChanged
  use arg p, item, what
  self~lines~append(what)
::method docChanged
  use arg doc, by
  self~lines~append("DOC")
::class OodBadListener
::method modelChanged
  raise syntax 93.900 array("this listener fails")

::routine oodT33Refused                     -- why a bundle is refused ("" when it is not)
  use strict arg text
  signal on syntax name refused
  r = .OodProject~fromBundle(text)
  return ""
refused:
  c = condition("O")
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then return c["ADDITIONAL"][1]
  return c["MESSAGE"]

::requires "OodProject.cls"
::requires "OodFlowMermaid.cls"
