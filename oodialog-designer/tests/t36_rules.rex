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

/* t36_rules.rex -- business rules (v0.64): the rules plugin on ChatGPT's
   oorexx_business_rules engine, tested against that package as it is.
   The rule set file read and written; a rule made, its source typed in a
   project document and checked by its language plugin; the editor's kit:
   tokens, a check marked where the plugin says, completion with its span;
   Bind (and the engine's refusal of a kind it has not), Run on typed
   objects, a new revision when the source changed, the graph with the path
   taken, a click on a node and Edit there, Add test and Run tests (one
   passes, one fails as it should), the monitor's tab, a program's own run
   on the shared engine.  Run with the plugins laid out (tools/plugins.rex).
   Architecture: Tom Dyer.  Engine: ChatGPT.  Code: Claude (Opus 5.5).

   usage: rexx t36_rules.rex PLUGINS_LAID_OUT                               */
parse arg plugins
checks = 0; fails = 0
.OodUi~use("en")
if plugins == "" then plugins = filespec("location", .context~package~name)"../site/plugins"
host = .OodPluginHost~new(plugins)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
dir = tmp"/ood-t36-"random(1, 99999)
call SysMkDir dir
pr = .OodProject~new("Loans")
pr~path = dir"/Loans.oodproj"
ctx = .TestContext~new(.OodDesign~new("Shop"), dir, pr)
.local~remove("OOD.RULES.ENGINE"); .local~remove("OOD.RULES.BINDINGS"); .local~remove("OOD.RULES.FILE")

p = host~enable("rules")
call check "the rules plugin offers three views", p~provides == "view" & p~views~items == 3 & p~views[1][2] == "Business rules" & p~views[2][2] == "Rule library" & p~views[3][2] == "Rule runs"
v = p~openView("rules", ctx)
call check "  the engine loaded, shared in .local, with a monitor", v~why == "" & .local["OOD.RULES.ENGINE"] == v~engine & v~engine~monitor \== .nil
call check "  the set is the project's Loans.rules, empty", v~set~path == dir"/Loans.rules" & v~rows~items == 0
call check "  seven buttons (v0.73: Test draft)", v~actions~items == 7 & v~actions[1][2] == "New rule" & v~actions[5][2] == "Test draft"
call check "  a rule needs an id; Run needs a rule chosen", v~act("new", 0, "")~pos("id") > 0 & v~act("run", 0, "")~pos("Choose a rule") > 0
call check "  an unknown language refused, the languages named", v~act("new", 0, "x COBOL/1")~pos("FEEL/1.5-profile2") > 0
call check "  New rule: FEEL by default", v~act("new", 0, "eligible") == "Rule eligible made: FEEL/1.5-profile2, its source in eligible.feel." & v~chosenRow == 1
call check "  its source file and the set file written", SysFileExists(dir"/eligible.feel") & SysFileExists(dir"/Loans.rules")
call check "  empty: INCOMPLETE", v~rows[1][3]~word(1) == "INCOMPLETE"

-- the vocabulary
call check "Bind needs PATH ROOT METHOD", v~act("bind", 0, "customer.age")~pos("PATH ROOT METHOD") > 0
call check "  Bind customer.age", v~act("bind", 0, "customer.age CUSTOMER age") == "Bound customer.age to CUSTOMER~age."
call check "  and customer.debt", v~act("bind", 0, "customer.debt customer debt")~pos("Bound") = 1
call check "  twice refused", v~act("bind", 0, "customer.age CUSTOMER age")~pos("already") > 0
call check "  a kind the engine has not: refused by it", v~act("bind", 0, "customer.name CUSTOMER name STRING")~pos("refused") > 0
call check "  in .local for a program", .local["OOD.RULES.BINDINGS"]~paths~items == 2

-- editing: a project document with the plugin's kit
v~chosenRow = 0
r = v~act("edit", 1, "")
sd = v~showDoc
call check "Edit: a document of the project, asked for on its tab", r~pos("eligible") > 0 & sd \== .nil & pr~docNamed("eligible") == sd[1] & sd[1]~file == "eligible.feel"
d = sd[1]
k = d~kit
call check "  its kit: the FEEL plugin's", k \== .nil & k~plugin~version == "1.5-profile2" & k~language~name == "rules"
src = 'if customer.age >= 18 and customer.debt < 5 then "yes" else "no"'
d~setText(src)
call check "  typed: checked by the plugin as it changes", v~rows[1][3] == "VALID"
runs = k~language~tokens(src)[1]
styles = .array~new; do x over runs; styles~append(x[3]); end
call check "  tokens: if a keyword, the path a directive, 18 a number, a string", runs[1][1] == 1 & runs[1][3] == "keyword" & runs[2][3] == "directive" & styles~hasItem("number") & styles~hasItem("string") & styles~hasItem("operator")
f = k~guard~check('if customer.age >= 18 th', "TYPE", .nil)
call check "  a check: BLOCK where the plugin says, what it expects", f~items == 1 & f[1]~severity == "BLOCK" & f[1]~start == 23 & f[1]~length == 2 & f[1]~message~pos("then") > 0
f = k~guard~check('if customer.age >= 18 and ', "TYPE", .nil)
call check "  an unfinished source: a note, not an error", f~items == 1 & f[1]~severity == "INFO"
call check "  a valid one: nothing", k~guard~check(src, "TYPE", .nil)~items == 0
req = .OodAssistRequest~new('if customer.age >= 18 th', 25, "th", 23, k~language, .nil)
pp = k~provider~propose(req)
call check "  completion: then, replacing th (23 to 25)", pp~items >= 1 & pp[1]~text == "then" & pp[1]~replaceStart == 23 & pp[1]~replaceEnd == 25
req = .OodAssistRequest~new('1 + cust', 9, "cust", 5, k~language, .nil)
pp = k~provider~propose(req)
names = .array~new; do x over pp; names~append(x~text); end
call check "  completion: the vocabulary's paths, as variables", names~hasItem("customer.age") & pp[1]~kind == "VARIABLE"
req = .OodAssistRequest~new('1 + ', 5, "", 5, k~language, .nil)
pp = k~provider~propose(req)
holder = .false; do x over pp; if x~text~left(1) == "<" then holder = .true; end
call check "  placeholders not offered for insertion", \holder

call check "  the row's document, for the editor above the buttons: the same one", v~doc(1) == d & v~doc(0) == .nil
-- the graph
g = v~graph(1)
call check "the graph: the plugin's nodes and edges", g \== .nil & g~nodes~items == 10 & g~title == "eligible"
call check "  if a decision, a path an input, true and false edges", g~node("N10")~kind == "DECISION" & g~node("N1")~kind == "IO" & oodT36Edge(g, "N8")~kind == "YES" & oodT36Edge(g, "N9")~kind == "NO"
call check "  a click: where it is in the source", v~graphEvent("CLICK", g~node("N7"), 1) == "Node N7: and, at 4+40 of the source; Edit opens it there."
v~showDoc = .nil
r = v~graphEvent("CLICK", g~node("N4"), 1)
r = v~act("edit", 1, "")
call check "  Edit after a click: the source, that span chosen", v~showDoc[1] == d & v~showDoc[2] == 27 & v~showDoc[3] == 13
call check "  a click on the background forgets it", v~graphEvent("CLICK", .nil, 1) == "" & v~picked == .nil
call check "  no row, no graph", v~graph(0) == .nil
d~setText(src || " )")
call check "  typed wrong: its last good graph stays on the chart", v~rows[1][3]~word(1) == "INVALID" & v~graph(1) \== .nil & v~graph(1)~title == "eligible"
d~setText(src)

-- run
call check "Run: objects that cannot be read refused", v~act("run", 1, "CUSTOMER")~pos("cannot be read") > 0
r = v~act("run", 1, "CUSTOMER:age=18,debt=4")
call check "  Run: OK yes, revision 2 (the source changed since it was made)", r == "Run eligible: OK yes (revision 2), 9 step(s) traced."
call check "  the revision kept in the set file", v~set~class~read(dir"/Loans.rules")~rule("eligible")~revision == 2
g = v~graph(1)
call check "  the path taken on the graph; the branch not taken not", g~node("N8")~state == "VISITED" & g~node("N9")~state == "" & g~node("N10")~state == "VISITED"
call check "  Run again with the same objects (none typed)", v~act("run", 1, "")~pos("OK yes (revision 2)") > 0
call check "  UNKNOWN when the object is missing", v~act("run", 1, "OTHER:x=1")~pos("UNKNOWN") > 0
g = v~graph(1)
call check "  the failed step marked", oodT36Has(g, "FAILED")
call check "  the detail: check, graph, last run (the source is in the editor)", v~detail(1)~pos("customer.debt < 5") = 0 & v~detail(1)~pos("Check: VALID") > 0 & v~detail(1)~pos("Graph: 10 nodes") > 0 & v~detail(1)~pos("Last run, on OTHER:x=1") > 0

-- tests
call check "Run tests with none: said", v~act("tests", 0, "")~pos("no tests") > 0
call check "  Add test needs NAME STATUS", v~act("test", 1, "adult")~pos("NAME STATUS") > 0
call check "  Add test adult", v~act("test", 1, "adult OK yes CUSTOMER:age=18,debt=4") == "Test adult added to eligible."
call check "  Add test minor (expects the wrong value)", v~act("test", 1, "minor OK yes CUSTOMER:age=17,debt=4")~pos("added") > 0
call check "  Add test missing: UNKNOWN, no value", v~act("test", 1, "missing UNKNOWN - -")~pos("added") > 0
call check "  twice refused", v~act("test", 1, "adult OK yes")~pos("already") > 0
call check "  not run yet", v~rows[1][4] == "3 not run"
mon = v~engine~monitor~snapshot["EVENTS"]~items
r = v~act("tests", 0, "")
call check "  Run tests: 2 passed, 1 failed", r == "Tests: 2 passed, 1 failed." & v~rows[1][4] == "2/3"
call check "  on an engine of their own: the monitor not touched", v~engine~monitor~snapshot["EVENTS"]~items == mon
dt = v~detail(1)
call check "  the detail: PASS adult, FAIL minor with what it got", dt~pos("PASS adult: OK yes") > 0 & dt~pos("FAIL minor: expected OK yes, got OK no") > 0 & dt~pos("PASS missing: UNKNOWN -") > 0

-- (v0.73) the engine's editor session (dev12, dev13): the draft as typed, its checks, its tests
est = v~class~package~findClass("OodRulesEstate")      -- (the plugin's classes: loaded with it, not required here)
checkClass = v~class~package~findClass("OodRuleCheck")
call check "the engine: dev13, which keeps an editor's draft and tests it", est~version == "oorexx_business_rules_v0.1-dev13" & est~sessions
se = k~session
call check "  the rule's kit holds the engine's session of the draft, as typed", se \== .nil & se~source == src & se~revision >= 1
rv = se~revision
call check "  the same text again: UNCHANGED, no new revision", k~sync(src) == "UNCHANGED" & se~revision == rv
c = v~set~rule("eligible")~check
call check "  the rule's check is the session's inspect, at its revision, with its graph", c~isA(checkClass) & c~status == "VALID" & c~revision == rv & c~graph \== .nil
call check "  the detail names the draft revision", v~detail(1)~pos("(draft revision" rv")") > 0
cp = k~completion('if customer.age >= 18 th', 25)   -- (the buffer's text: the draft follows it)
call check "  completion is the session's, on the buffer's text (its revision, LABEL INSERT KIND)", cp \== .nil & cp["REVISION"] == rv + 1 & se~revision == rv + 1 & cp["CANDIDATES"][1]["INSERT"] == "then"
rv = se~revision
saved = v~set~rule("eligible")~revision
src3 = 'if customer.age >= 21 and customer.debt < 5 then "yes" else "no"'
d~setText(src3)
call check "  typed again: one new revision, the session's source the editor's", se~revision == rv + 1 & se~source == src3
call check "  only the changed span was sent (18 -> 21): the session's text is whole", se~source~pos("debt < 5") > 0 & se~source~left(2) == "if"
r = v~act("draft", 1, "")
call check "  Test draft: the tests on the draft (21): adult fails now", r == "Draft of eligible (revision" rv + 1"): 1 passed, 2 failed. Nothing was saved."
dt = v~detail(1)
call check "  the detail: each test's draft result beside its saved one", dt~pos("PASS adult: OK yes") > 0 & dt~pos("draft FAIL (revision" rv + 1"): OK no") > 0
call check "  nothing saved: the rule's revision, its saved tests (2/3)", v~set~rule("eligible")~revision == saved & v~rows[1][4] == "2/3"
d~setText('if customer.age >= 21 th')
call check "  an invalid draft: its tests not run, the code said", v~act("draft", 1, "")~pos("is not valid (") > 0
call check "  longer than the session takes: SOURCE_LIMIT, said as a check", k~inspect(copies("1+", 4200) || "1")~code == "SOURCE_LIMIT" & v~act("draft", 1, "")~pos("8192") = 0
d~setText(src)
call check "  typed back: VALID at a later revision", v~rows[1][3] == "VALID" & se~revision > rv + 1
k~bindings = k~bindings
call check "  a new vocabulary: the session made again (the engine's rule), the draft kept", k~session \== se & k~session~revision == 0 & (k~sync(src) == "OK" | k~sync(src) == "UNCHANGED") & k~session~source == src

-- the set file read again
s2 = v~set~class~read(dir"/Loans.rules")
call check "the set file read again: 2 binds, 1 rule, 3 tests, nothing bad", s2~binds~items == 2 & s2~rules~items == 1 & s2~tests~items == 3 & s2~bad~items == 0
call check "  a bad line said", v~set~class~new("x")~readLine("frob x") \== ""
v2 = p~openView("rules", ctx)
call check "  a new view of it: its source from the project's document", v2~rows[1][3] == "VALID" & v2~set~rule("eligible")~source == src
v2~close

-- a reference language
call check "a rule in NUMERIC-DECISION/1", v~act("new", 0, "adult NUMERIC-DECISION/1")~pos("made") > 0 & SysFileExists(dir"/adult.rule")
r = v~act("edit", 2, "")
d2 = v~showDoc[1]
d2~setText("WHEN customer.age GE 18 THEN APPROVE ELSE REJECT")
call check "  checked by its own plugin", v~rows[2][3] == "VALID"
call check "  its kit has no lex: words, its keywords", d2~kit~language~tokens("WHEN customer.age GE 18")[1]~items >= 2
call check "  Run: APPROVE", v~act("run", 2, "CUSTOMER:age=40")~pos("OK APPROVE") > 0

-- a program's own run, and the monitor's tab
e = .local["OOD.RULES.ENGINE"]
o = .directory~new; o["CUSTOMER"] = .Customer~new(30, 1)
res = e~evaluate("eligible", o, .local["OOD.RULES.BINDINGS"])
call check "a program on .local's engine: the designer's rules", res~status == "OK" & res~value == "yes"
m = p~openView("rulemonitor", ctx)
call check "the Rule runs tab: newest first", m~rows~items >= 5 & m~rows[1][1] == "eligible" & m~rows[1][4] == "OK" & m~rows[2][1] == "adult"
call check "  its detail: the trace", m~detail(1)~pos("Traced: N10") > 0 & m~detail(0)~pos("dropped") > 0
call check "  Clear", m~act("clear", 0, "") == "The monitor emptied." & m~rows~items == 0

v~close
call SysFileTree dir"/*", "f.", "FOS"
do i = 1 to f.0; call SysFileDelete f.i; end
call SysRmDir dir
say "t36_rules:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::routine oodT36Edge                        -- the edge into a node
  use strict arg g, id
  return g~into(g~node(id))[1]
::routine oodT36Has                         -- a node in that state
  use strict arg g, state
  do n over g~nodes; if n~state == state then return .true; end
  return .false

::class TestContext
::attribute design
::attribute runFolder
::attribute project
::method init
  use strict arg d, f, p
  self~design = d; self~runFolder = f; self~project = p
::method runDialog; return .nil
::method language; return "en"
::class Customer
::attribute age get
::attribute debt get
::method init
  expose age debt
  use strict arg age, debt

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodDesigner.cls"
::requires "OodProject.cls"
::requires "OodEditAssist.cls"
