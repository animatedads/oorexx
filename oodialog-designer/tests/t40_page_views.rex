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

/* t40_page_views.rex -- plugin views on the page (v0.75): what the page
   draws of a view comes from OodPluginHost as text (viewLines, viewOpen,
   viewData, viewAct, viewDocText, viewChanged, viewClose).  Tested with the
   rules plugin on ChatGPT's engine, as the page uses it: a rule made with a
   button, its source typed in the row's document and checked as typed, a
   field with a TAB and line ends kept whole.  Run with the plugins laid out.
   Architecture: Tom Dyer.  Engine: ChatGPT.  Code: Claude (Fable 5.2).

   usage: rexx t40_page_views.rex PLUGINS_LAID_OUT                          */
parse arg plugins
checks = 0; fails = 0
.OodUi~use("en")
if plugins == "" then plugins = filespec("location", .context~package~name)"../site/plugins"
host = .T40Host~new(plugins)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
dir = tmp"/ood-t40-"random(1, 99999)
call SysMkDir dir
pr = .OodProject~new("Loans")
pr~path = dir"/Loans.oodproj"
pr~addForm(.OodDesign~new("Shop"))
.local~remove("OOD.RULES.ENGINE"); .local~remove("OOD.RULES.BINDINGS"); .local~remove("OOD.RULES.FILE")
tab = "09"x; lf = "0a"x

call check "a field: backslash, TAB and line ends escaped, on one line", oodPageField("a\b" || tab || "c" || "0d0a"x || "d" || lf) == "a\\b\tc\nd\n"
call check "no plugin on: no views", host~viewLines == ""
host~enable("bostoncrab")
call check "a plugin without views adds none", host~viewLines == ""
host~enable("rules")
vl = host~viewLines~makeArray(lf)
call check "the rules plugin's three views listed: plugin, kind, label", vl~items == 3 & vl[1] == "rules" || tab || "rules" || tab || "Business rules" & vl[3]~pos("rules" || tab || "rulemonitor" || tab) == 1
key = host~viewOpen("rules", "rules", pr)
call check "a view opened: its key; opened again, the same view", key == "rules/rules" & host~viewOpen("rules", "rules", pr) == key
d = oodT40Data(host~viewData(key, 0))
call check "  its data: label, cue, columns with widths, seven buttons, no rows", d["label"] == "Business rules" & d["cue"] \== "" & d["col"]~items >= 4 & d["col"][1]~word(2)~dataType("W") & d["act"]~items == 7 & d["row"]~items == 0
call check "  the buttons carry id and label", d["act"][1] == "new" || tab || "New rule" & d["act"][5] == "draft" || tab || "Test draft"
call check "  no row chosen: chosen 0, no document", d["chosen"][1] == 0 & d["doc"]~items == 0
r = host~viewAct(key, "new", 0, "eligible")
call check "a button: the row to choose and the status text", r == 1 || tab || "Rule eligible made: FEEL/1.5-profile2, its source in eligible.feel."
d = oodT40Data(host~viewData(key, 1))
call check "  the row is there, chosen, INCOMPLETE", d["row"]~items == 1 & d["chosen"][1] == 1 & d["row"][1]~makeArray(tab)[1] == "eligible" & d["row"][1]~pos("INCOMPLETE") > 0
call check "  a refusal comes back as the status text, the row kept", host~viewAct(key, "new", 1, "") ~pos("id") > 0 & host~viewAct(key, "new", 1, "")~word(1) == 1
call check "  Edit: the rule's document is the row's", host~viewAct(key, "edit", 1, "")~pos("eligible") > 0 & oodT40Data(host~viewData(key, 1))["doc"]~items == 1
src = 'if customer.age >= 18 then "yes" else "no"'
call check "typed into the row's document: taken (1); the same again: not (0)", host~viewDocText(key, 1, src) == 1 & host~viewDocText(key, 1, src) == 0
call check "  Bind through the page: said, the row kept", host~viewAct(key, "bind", 1, "customer.age CUSTOMER age") == 1 || tab || "Bound customer.age to CUSTOMER~age."
d = oodT40Data(host~viewData(key, 1))
call check "  the view checked it as typed: VALID, the document's text the typed one", d["row"][1]~makeArray(tab)[3]~word(1) == "VALID" & d["doc"][1] == "eligible" || tab || src
svg = host~viewChart(key, 1)
nodes = svg~countStr('class="fnode"')
call check "(v0.76) the rule's chart as SVG: a node for each of the engine's, a diamond for the if", svg~left(5) == "<svg " & svg~right(6) == "</svg>" & nodes = 6 & svg~countStr("<polygon") > 1
call check "  the rule's quotes in it are escaped", svg~pos("&quot;yes&quot;") > 0
parse var svg 'data-node="' id '"' .
said = host~viewNode(key, 1, id)
call check "  a click on a node: the view says where it is in the source", said~pos(id) > 0
call check "  the picked node marked (the style's blue, 3 wide)", host~viewChart(key, 1, id)~pos('stroke="#285ad2" stroke-width="3"') > 0 & svg~pos("#285ad2") = 0
parse value host~viewAct(key, "edit", 1, "") with to (tab) txt (tab) from (tab) len
call check "  Edit then: the place in the document, start and length", to == 1 & txt \== "" & from~dataType("W") & len~dataType("W") & len > 0 & from + len - 1 <= src~length
call check "  a button that shows no place answers two fields", host~viewAct(key, "tests", 1, "")~makeArray(tab)~items == 2
call check "  no row: no chart; a node that is not there: nothing said", host~viewChart(key, 0) == "" & host~viewNode(key, 1, id) == ""
bad = .OodFlowGraph~new
bad~title = "</title><script>"
bad~addNode('"><script>', "STEP", "<img onerror='x'>&")
call check "  words and ids that are markup: only ever text", .OodFlowSvg~new~svg(bad)~pos("<script") = 0 & .OodFlowSvg~new~svg(bad)~pos("<img") = 0
two = "if customer.age >= 18" || lf || tab || 'then "yes" else "no"'
host~viewDocText(key, 1, two)
d = oodT40Data(host~viewData(key, 1))
call check "  a text of two lines with a TAB: one field out, whole when unescaped", d["doc"][1] == "eligible" || tab || "if customer.age >= 18\n\tthen ""yes"" else ""no""" & oodT40Un(d["doc"][1]~makeArray(tab)[2]) == two
host~viewDocText(key, 1, "if customer.age >= 18 th")
d = oodT40Data(host~viewData(key, 1))
call check "  an invalid text: the row says so, the detail says where", d["row"][1]~makeArray(tab)[3]~word(1) \== "VALID" & d["detail"][1]~pos("\n") > 0
call check "  the page's own changes are not told back to it", host~viewChanged(key) == 0
v = pr~docs[1]
v~setText(src, .nil)
call check "  the document changed elsewhere (the project's page): the view asks to be drawn, once", host~viewChanged(key) == 1 & host~viewChanged(key) == 0
call check "  a row past the end: none chosen", oodT40Data(host~viewData(key, 9))["chosen"][1] == 0
k2 = host~viewOpen("rules", "rulemonitor", pr)
call check "a second view beside it, with its own data", k2 == "rules/rulemonitor" & oodT40Data(host~viewData(k2, 0))["label"] \== "Business rules"
ctx = .OodPageViewContext~new(host, pr)
call check "the page's context: the project, its first form's design, no running dialog, the language", ctx~project == pr & ctx~design == pr~forms[1]~design & ctx~runDialog == .nil & ctx~language == "en" & ctx~runFolder == host~folder
had = SysFileExists(host~folder"/index.txt")
call check "(v0.77) a file for a view: a plugins file is never written over; a path or a hidden file refused", had & host~viewFile(k2, "index.txt", "x")~left(1) == tab & host~viewFile(k2, "../a.cls", "x")~left(1) == tab & host~viewFile(k2, ".a", "x")~left(1) == tab & host~viewFile(k2, "", "x")~left(1) == tab & .stream~new(host~folder"/index.txt")~chars > 1
r = host~viewFile(k2, "t40 file.cls", "::class A40" || lf)
call check "  taken: its name, what is said; given again, replaced", r~makeArray(tab)[1] == "t40 file.cls" & host~viewFile(k2, "t40 file.cls", "::class B40")~pos("t40 file.cls") = 1 & .stream~new(host~folder"/t40 file.cls")~chars = 11
call SysFileDelete host~folder"/t40 file.cls"
host~viewClose(key)
call oodT40Refused host, key
call check "closed: asked for again, refused with its key", result~pos(key) > 0
call oodT40Refused2 host
call check "a plugin without views: refused by name", result~pos("bostoncrab") > 0

pr~addDoc("other", "other.txt", "elsewhere")
hv = .T40View~new(ctx)
host~takeView("t40/here", hv)
call check "(v0.86) Enter presses no button of a view that names none", d["enter"]~items == 1 & d["enter"][1] == ""
call check "(v0.85) a place with HERE: the page is told to keep the keyboard in the input line", host~viewAct("t40/here", "here", 1, "") == 1 || tab || "said" || tab || 2 || tab || 3 || tab || "HERE"
call check "  without HERE: the place alone, as before", host~viewAct("t40/here", "plain", 1, "") == 1 || tab || "said" || tab || 2 || tab || 3
call check "  a place in another document than the row's: none is chosen in the row's", host~viewAct("t40/here", "other", 1, "") == 1 || tab || "said"
say "t40_page_views:" checks - fails "of" checks "checks passed"
call SysFileDelete dir"/eligible.feel"; call SysFileDelete dir"/Loans.rules"; call SysRmDir dir
exit fails

check: procedure expose checks fails
  use arg what, ok
  checks += 1
  if ok \== .true then do; fails += 1; say "  FAIL" what; end
  else say "  ok  " what
  return

::routine oodT40Data                        -- viewData's lines by their first word: a directory of arrays (the rest of each line)
  use strict arg text
  d = .directory~new
  do w over .array~of("label", "cue", "enter", "col", "act", "row", "chosen", "detail", "doc")
    d[w] = .array~new
  end
  do l over text~makeArray("0a"x)
    parse var l w "09"x rest
    if w == "col" then rest = rest~translate(" ", "09"x)
    d[w]~append(rest)
  end
  d["label"] = d["label"][1]; d["cue"] = d["cue"][1]
  return d
::routine oodT40Un                          -- a field as the page reads it
  use strict arg t
  out = ""
  do while t \== ""
    parse var t before "\" +1 c +1 t
    out = out || before
    if c == "n" then out = out || "0a"x
    else if c == "t" then out = out || "09"x
    else out = out || c
  end
  return out
::routine oodT40Refused
  use strict arg host, key
  signal on syntax name said
  host~viewData(key, 0)
  return ""
said:
  return condition("O")~message
::routine oodT40Refused2
  use strict arg host
  signal on syntax name said
  host~viewOpen("bostoncrab", "x")
  return ""
said:
  return condition("O")~message

::class T40Host subclass OodPluginHost
::method takeView
  use strict arg key, v
  self~pageViews[key] = v
::class T40View subclass OodPluginView
::method rows
  return .array~of(.array~of("a"))
::method doc
  use strict arg n
  return self~context~project~docs[1]
::method act
  use strict arg id, n, input
  docs = self~context~project~docs
  select case id
    when "here" then self~showDoc = .array~of(docs[1], 2, 3, "HERE")
    when "plain" then self~showDoc = .array~of(docs[1], 2, 3)
    otherwise self~showDoc = .array~of(docs[docs~items], 2, 3)
  end
  return "said"

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodFlowSvg.cls"
::requires "OodDesigner.cls"
::requires "OodProject.cls"
::requires "OodEditAssist.cls"
