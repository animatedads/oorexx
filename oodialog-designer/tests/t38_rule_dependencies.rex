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

/* t38_rule_dependencies.rex -- rule dependencies (v0.68): the Rule library's
   Dependencies mode on ChatGPT's engine (dev7 or later), tested against that
   package as it is.  Three rules in two languages (FEEL, Datalog, FEEL), each
   needing the one before, the engine's own example: bindings whose root is a
   rule's result (RULE:age), one a chain of getters (value,items); Depend and
   its refusals; the engine's plan and its order; the dependency graph on the
   chart; Run plan across the languages; a prerequisite that fails blocks its
   consumers; a cycle: said, what cannot be ordered failed on the chart,
   nothing runs, taken away again; the set file keeps it.  With an older
   engine the checks are skipped, and said.
   Architecture: Tom Dyer.  Engine: ChatGPT.  Code: Claude (Fable 5.2).

   usage: rexx t38_rule_dependencies.rex PLUGINS_LAID_OUT                    */
parse arg plugins
checks = 0; fails = 0
.OodUi~use("en")
if plugins == "" then plugins = filespec("location", .context~package~name)"../site/plugins"
host = .OodPluginHost~new(plugins)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
dir = tmp"/ood-t38-"random(1, 99999)
call SysMkDir dir
pr = .OodProject~new("Plan")
pr~path = dir"/Plan.oodproj"
ctx = .TestContext~new(.OodDesign~new("Shop"), dir, pr)
.local~remove("OOD.RULES.ENGINE"); .local~remove("OOD.RULES.BINDINGS"); .local~remove("OOD.RULES.FILE")

p = host~enable("rules")
v = p~openView("rules", ctx)
lib = p~openView("rulelibrary", ctx)
if lib~why \== "" | wordPos("DEPENDENCIES", lib~modes) = 0 then do
  say "  skip the dependency checks: the engine has no rule dependencies (dev7 or later has)"
  say "t38_rule_dependencies: 0 of 0 checks passed; skipped (the engine is older than dev7)"
  return 0
end
call check "rules in three languages made", v~act("new", 0, "age")~pos("made") > 0 & v~act("new", 0, "infer DATALOG/positive-1 InferenceRule")~pos("made") > 0 & -
  v~act("new", 0, "final")~pos("made") > 0 & v~act("new", 0, "other LITERAL-DECISION/1")~pos("made") > 0
call check "Bind: an object's value", v~act("bind", 0, "input.age INPUT age")~pos("Bound") = 1
call check "  a rule's result: its root keeps the rule's id", v~act("bind", 0, "age RULE:age value") == "Bound age to RULE:age~value."
call check "  a chain of getters into a result", v~act("bind", 0, "answer.count rule:infer value,items")~pos("Bound answer.count to RULE:infer") = 1
call setSource 1, "input.age + 1"
call setSource 2, "external age. eligible(X) :- age(X). ?- eligible(X)."
call setSource 3, 'if answer.count > 0 then "approve" else "refer"'
call setSource 4, "ACCEPT"
call check "  all four valid", v~rows[1][3] == "VALID" & v~rows[2][3] == "VALID" & v~rows[3][3] == "VALID" & v~rows[4][3] == "VALID"

do while lib~mode \== "DEPENDENCIES"; r = lib~act("show", 0, ""); end
call check "Show Dependencies: its own buttons", r == "Showing Dependencies: 4." & lib~actions~items == 3 & lib~actions[2][2] == "Depend" & lib~actions[3][2] == "Run plan"
call check "  none yet: no chart, each rule its own plan", lib~graph(1) == .nil & lib~rows[1][4] == "OK" & lib~detail(3) == "Plan for final, in order: final"
call check "Depend needs CONSUMER PREREQUISITE", lib~act("depend", 0, "infer")~pos("CONSUMER PREREQUISITE") > 0
call check "  infer needs age", lib~act("depend", 0, "infer age") == "infer needs age; the plan: age infer"
call check "  final needs infer", lib~act("depend", 0, "final infer") == "final needs infer; the plan: age infer final"
call check "  twice, itself, an unknown rule: refused by the engine, not kept", lib~act("depend", 0, "final infer")~pos("refused") > 0 & lib~act("depend", 0, "age age")~pos("refused") > 0 & -
  lib~act("depend", 0, "age nothing")~pos("refused") > 0 & lib~set~deps~items == 2
call check "  the rows: needs, needed by", lib~rows[2][2] == "age" & lib~rows[2][3] == "final" & lib~rows[1][3] == "infer" & lib~rows[4][2] == ""
g = lib~graph(3)
call check "the chart: the engine's dependency graph", g~nodes~items == 4 & g~edges~items == 2 & g~node("D:final")~state == "CURRENT" & g~node("D:age")~state == "VISITED" & g~node("D:other")~state == ""
call check "  the edge runs from the prerequisite", g~outOf(g~node("D:age"))[1]~to == g~node("D:infer")

-- run the plan
call check "Run plan needs a rule chosen", lib~act("plan", 0, "")~pos("Choose a rule") > 0
r = lib~act("plan", 3, "INPUT:age=20")
call check "Run plan: across FEEL, Datalog and FEEL", r == "Plan for final: OK; final is OK approve; 3 rule(s) in the run."
d = lib~detail(3)
call check "  the detail: each result in the order run", d~pos("age OK 21") > 0 & d~pos("infer OK 1 answer(s); X=21") > 0 & d~pos("final OK approve") > d~pos("age OK 21") & d~pos("Run on INPUT:age=20: OK") > 0
call check "  again on the same objects (none typed)", lib~act("plan", 3, "")~pos("final is OK approve") > 0
call check "  the monitor has the runs", .local["OOD.RULES.ENGINE"]~monitor~snapshot["EVENTS"]~items >= 6
r = lib~act("plan", 3, "OTHER:x=1")
call check "a prerequisite without its object: its consumers blocked", r~pos("RULE_FAILURE") > 0 & r~pos("final is BLOCKED") > 0
d = lib~detail(3)
call check "  said, with what blocked it", d~pos("infer BLOCKED - (blocked by age)") > 0 & d~pos("final BLOCKED - (blocked by infer)") > 0
g = lib~graph(3)
call check "  on the chart: what did not end OK failed", g~node("D:age")~state == "FAILED" & g~node("D:final")~state == "FAILED" & g~node("D:other")~state == ""
call check "  an independent rule still runs", lib~act("plan", 4, "")~pos("other is OK ACCEPT") > 0

-- a cycle
r = lib~act("depend", 0, "age final")
call check "a circle: kept as a draft, said", r~pos("the plan is CYCLE: the rules need each other in a circle") > 0 & lib~set~deps~items == 3
call check "  the rows and the detail say so", lib~rows[3][4] == "CYCLE" & lib~detail(3)~pos("Cannot be ordered: age final infer") > 0 & lib~rows[4][4] == "OK"
g = lib~graph(4)
call check "  on the chart: the circle failed, the rest not", g~node("D:age")~state == "FAILED" & g~node("D:infer")~state == "FAILED" & g~node("D:other")~state == "CURRENT"
call check "  nothing of it runs", lib~act("plan", 3, "INPUT:age=20") == "Plan for final: CYCLE; nothing ran."
call check "  a rule outside it still runs", lib~act("plan", 4, "")~pos("other is OK ACCEPT") > 0
call check "  -age final takes it away", lib~act("depend", 0, "-age final") == "age no longer needs final." & lib~rows[3][4] == "OK"
call check "  taking away one not there: said", lib~act("depend", 0, "-age final") == "age does not need final."
call check "  and it runs again", lib~act("plan", 3, "INPUT:age=20")~pos("final is OK approve") > 0

-- the set file
s2 = v~set~class~read(dir"/Plan.rules")
call check "the set file keeps the dependencies and the result bindings", s2~deps~items == 2 & s2~deps[1][1] == "infer" & s2~binds[2][2] == "RULE:age" & s2~binds[3][3] == "value,items" & s2~bad~items == 0
call check "  a bad depend line said", s2~readLine("depend onlyone") \== ""
lib~close; v~close
v~set~class~forget
lib2 = p~openView("rulelibrary", ctx)
do while lib2~mode \== "DEPENDENCIES"; r = lib2~act("show", 0, ""); end
call check "opened again from the file: the plan runs", lib2~act("plan", 3, "INPUT:age=20")~pos("final is OK approve") > 0
lib2~close

call SysFileTree dir"/*", "f.", "FOS"
do i = 1 to f.0; call SysFileDelete f.i; end
call SysRmDir dir
say "t38_rule_dependencies:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

setSource:
  use arg sn, text
  r = v~act("edit", sn, "")
  v~showDoc[1]~setText(text)
  v~showDoc = .nil
  return
check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::class TestContext
::attribute design
::attribute runFolder
::attribute project
::method init
  use strict arg d, f, p
  self~design = d; self~runFolder = f; self~project = p
::method runDialog; return .nil
::method language; return "en"

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodDesigner.cls"
::requires "OodProject.cls"
