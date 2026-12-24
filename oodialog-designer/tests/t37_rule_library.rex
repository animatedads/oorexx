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

/* t37_rule_library.rex -- the rule library (v0.65): Tom Dyer's three
   dimensions of a rule, as ChatGPT's engine (dev6 or later) resolves them,
   tested against that package as it is.  The application's classes loaded
   from a classes file (not changed); rules associated with them, inherited,
   overridable and overridden, a protected rule's override refused as a
   CONFLICT that runs no rule, an unrelated slot, mixin parents; the
   resolution's every candidate and why; Run object (evaluateApplicable,
   the object as THIS); rule classes (EligibilityRule < DecisionRule < Rule)
   and Kind; groups (a rule in several), the engine's group graph; languages
   with their plugins' own description; the shared set: the Business rules
   tab hears a change made here, and the set file keeps it.  Run with the
   plugins laid out from an estate with the engine's dev6; with an older
   engine the checks are skipped, and said.
   Architecture: Tom Dyer.  Engine: ChatGPT.  Code: Claude (Opus 5.5).

   usage: rexx t37_rule_library.rex PLUGINS_LAID_OUT                         */
parse arg plugins
checks = 0; fails = 0
.OodUi~use("en")
if plugins == "" then plugins = filespec("location", .context~package~name)"../site/plugins"
host = .OodPluginHost~new(plugins)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
dir = tmp"/ood-t37-"random(1, 99999)
call SysMkDir dir
here = filespec("location", .context~package~name)
call copyFile here"fixtures/rules_customers.cls", dir"/customers.cls"
pr = .OodProject~new("Bank")
pr~path = dir"/Bank.oodproj"
ctx = .TestContext~new(.OodDesign~new("Shop"), dir, pr)
.local~remove("OOD.RULES.ENGINE"); .local~remove("OOD.RULES.BINDINGS"); .local~remove("OOD.RULES.FILE")

p = host~enable("rules")
v = p~openView("rules", ctx)
lib = p~openView("rulelibrary", ctx)
if lib~why \== "" then do
  say "  skip the rule library's checks: " lib~why
  say "t37_rule_library: 0 of 0 checks passed; skipped (the engine is older than dev6)"
  return 0
end
call check "the Rule library: a view of the same set", lib~set == v~set & lib~mode == "CLASSES" & lib~actions~items == 4 & lib~actions[1][2] == "Show Kinds" & lib~actions[4][2] == "Run object"
call check "  no classes yet: said", lib~rows~items == 0 & lib~detail(0)~pos("No classes file yet") > 0

-- rules, made on the Business rules tab
call check "rules made, with their rule classes", v~act("new", 0, "age FEEL/1.5-profile2 EligibilityRule")~pos("made") > 0 & -
  v~act("new", 0, "stdprice LITERAL-DECISION/1 PricingRule")~pos("made") > 0 & v~act("new", 0, "premprice LITERAL-DECISION/1 PricingRule")~pos("made") > 0 & -
  v~act("new", 0, "owners LITERAL-DECISION/1 ConstraintRule")~pos("made") > 0 & v~act("new", 0, "other LITERAL-DECISION/1")~pos("made") > 0
call check "  a rule class the engine has not: refused", v~act("new", 0, "x FEEL/1.5-profile2 Frobnicator")~pos("No rule class Frobnicator") = 1
call check "  the Kind column", v~rows[1][6] == "EligibilityRule" & v~rows[5][6] == "Rule"
call check "  Bind THIS's age", v~act("bind", 0, "subject.age THIS age")~pos("Bound") = 1
call setSource 1, "subject.age >= 18"
call setSource 2, "ACCEPT"
call setSource 3, "DECLINE"
call setSource 4, "ACCEPT"
call setSource 5, "DECLINE"
call check "  all five valid", v~rows[1][3] == "VALID" & v~rows[2][3] == "VALID" & v~rows[5][3] == "VALID"

-- the application's classes
call check "Classes file needs a file; one not there refused", lib~act("classes", 0, "")~pos("Type the file") > 0 & lib~act("classes", 0, "nothere.cls")~pos("cannot be loaded") > 0
call check "  Classes file customers.cls: six classes", lib~act("classes", 0, "customers.cls") == "Classes from customers.cls: 6 class(es)."
names = .array~new; do r over lib~rows; names~append(r[1]); end
call check "  listed by name, with their superclasses", names~makeString("L", " ") == "AUDITED AUDITEDCORPORATE CORPORATECUSTOMER CUSTOMER PERSONALCUSTOMER PREMIUMCUSTOMER" & lib~rows[2][2] == "CORPORATECUSTOMER AUDITED"
call check "  twice refused", lib~act("classes", 0, "customers.cls")~pos("already") > 0

-- associations: the engine resolves them
call check "Associate needs CLASS SLOT RULE; an unknown class or rule refused", lib~act("associate", 0, "Customer")~pos("CLASS SLOT RULE") > 0 & -
  lib~act("associate", 0, "Nobody Age age")~pos("No class Nobody") = 1 & lib~act("associate", 0, "Customer Age nothing")~pos("no rule nothing") > 0
call check "  Customer's Age is age, mandatory", lib~act("associate", 0, "Customer Age age") == "age is Customer's Age (mandatory)."
call check "  Customer's Price is stdprice, overridable", lib~act("associate", 0, "Customer Price stdprice overridable")~pos("overridable") > 0
call check "  PremiumCustomer's Price is premprice, declaring the override", lib~act("associate", 0, "PremiumCustomer Price premprice overrides")~pos("declares an override") > 0
call check "  CorporateCustomer's Ownership is owners", lib~act("associate", 0, "CorporateCustomer Ownership owners")~pos("owners is") = 1
call check "  the same slot twice: refused by the engine, not kept", lib~act("associate", 0, "Customer Age other")~pos("refused") > 0 & lib~set~assocs~items == 4
row = rowOf("PREMIUMCUSTOMER")
call check "PremiumCustomer: OK, age and premprice apply", lib~rows[row][3] == "OK" & lib~rows[row][4] == 2
d = lib~detail(row)
call check "  Age inherited from Customer", d~pos("Slot Age: age") > 0 & d~pos("age, on CUSTOMER: INHERITED (mandatory)") > 0
call check "  Price: premprice LOCAL, stdprice OVERRIDDEN", d~pos("Slot Price: premprice") > 0 & d~pos("premprice, on PREMIUMCUSTOMER: LOCAL (mandatory, declares an override)") > 0 & d~pos("stdprice, on CUSTOMER: OVERRIDDEN (overridable)") > 0
row = rowOf("AUDITEDCORPORATE")
call check "AuditedCorporate (with a mixin): age, stdprice, owners", lib~rows[row][3] == "OK" & lib~rows[row][4] == 3
call check "AUDITED (no rules): none apply", lib~rows[rowOf("AUDITED")][4] == 0 & lib~detail(rowOf("AUDITED"))~pos("No rule is associated") > 0

-- a protected rule overridden: the engine's CONFLICT
call check "PersonalCustomer overrides the mandatory Age", lib~act("associate", 0, "PersonalCustomer Age other overrides")~pos("other is") = 1
row = rowOf("PERSONALCUSTOMER")
call check "  CONFLICT, no rule applies", lib~rows[row][3] == "CONFLICT" & lib~rows[row][4] == 0
call check "  and its subclass too", lib~rows[rowOf("PREMIUMCUSTOMER")][3] == "CONFLICT"
call check "  why: a rule above may not be overridden", lib~detail(row)~pos("Slot Age: PROTECTED_RULE, a rule above may not be overridden") > 0
g = lib~graph(row)
call check "  the chart: the hierarchy, the conflicts failed", g \== .nil & g~nodes~items == 6 & stateOf(g, "PERSONALCUSTOMER") == "FAILED" & stateOf(g, "CUSTOMER") == "VISITED"
r = lib~act("run", row, "")
call check "  Run object: CONFLICT, nothing run", r~pos("CONFLICT") > 0
call check "  -PersonalCustomer Age takes it away", lib~act("associate", 0, "-PersonalCustomer Age") == "PersonalCustomer has no Age rule of its own now." & lib~rows[row][3] == "OK"
call check "  taking away one not there: said", lib~act("associate", 0, "-PersonalCustomer Age")~pos("has no Age rule") > 0

-- Run object
row = rowOf("PREMIUMCUSTOMER")
call check "Run object needs a class chosen", lib~act("run", 0, "")~pos("Choose a class") > 0
r = lib~act("run", row, "")
call check "  a new PremiumCustomer: OK, 2 rules", r == "Run on a new PREMIUMCUSTOMER: OK, 2 rule(s)."
d = lib~detail(row)
call check "  the results in its detail: age OK true, premprice OK DECLINE", d~pos("age OK 1") > 0 & d~pos("premprice OK DECLINE") > 0
.local["T37.YOUNG"] = lib~set~appClass("PremiumCustomer")~new(16)
r = lib~act("run", row, "T37.YOUNG")
call check "  the object a program put in .local: age false (OK, value 0)", r~pos(".local[T37.YOUNG]: OK") > 0 & lib~detail(row)~pos("age OK 0") > 0
call check "  one of another class refused", lib~act("run", rowOf("CORPORATECUSTOMER"), "T37.YOUNG")~pos("is not a CORPORATECUSTOMER") > 0
g = lib~graph(row)
call check "  the chart: PremiumCustomer current, its ancestors visited, not the others", stateOf(g, "PREMIUMCUSTOMER") == "CURRENT" & stateOf(g, "PERSONALCUSTOMER") == "VISITED" & stateOf(g, "CORPORATECUSTOMER") == ""
call check "  the runs on the monitor", .local["OOD.RULES.ENGINE"]~monitor~snapshot["EVENTS"]~items >= 4

-- kinds
r = lib~act("show", 0, "")
call check "Show Kinds", r == "Showing Kinds: 5." & lib~mode == "KINDS" & lib~actions[1][2] == "Show Groups" & lib~actions~items == 2 & lib~actions[2][2] == "Kind"
call check "  each rule's rule class and its ancestry", lib~rows[1][3] == "EligibilityRule < DecisionRule < Rule" & lib~rows[4][3] == "ConstraintRule < Rule" & lib~rows[5][3] == "Rule"
call check "  Kind other InferenceRule", lib~act("kind", 0, "other InferenceRule") == "other is InferenceRule < Rule."
call check "  Kind for the rule chosen: ObligationRule", lib~act("kind", 4, "ObligationRule") == "owners is ObligationRule < Rule."
call check "  a kind there is not: refused", lib~act("kind", 0, "other Frob")~pos("No rule class Frob") = 1
call check "  the Business rules tab heard it", v~rows[5][6] == "InferenceRule"
g = lib~graph(1)
call check "  the chart: the rule classes and their rules", g~node("R:age") \== .nil & g~node("R:age")~state == "CURRENT" & g~nodes~items >= 13
d = lib~detail(2)
call check "  a rule's detail: its classes and groups", d~pos("For classes: Customer.Price") > 0 & d~pos("In groups: (none)") > 0

-- groups
r = lib~act("show", 0, "")
call check "Show Groups: none yet", lib~mode == "GROUPS" & lib~rows~items == 0 & lib~graph(0) == .nil
call check "  Group age in Finance/Credit and Compliance/UK", lib~act("group", 0, "Finance/Credit age") == "age is in Finance/Credit." & lib~act("group", 0, "Compliance/UK age")~pos("is in") > 0
call check "  premprice in Finance/Pricing", lib~act("group", 0, "Finance/Pricing premprice")~pos("is in") > 0
call check "  a bad path or twice: refused by the engine", lib~act("group", 0, "Finance//X age")~pos("refused") > 0 & lib~act("group", 0, "Finance/Credit age")~pos("refused") > 0 & lib~set~groups~items == 3
call check "  three groups", lib~rows~items == 3 & lib~rows[1][1] == "Compliance/UK"
call check "  a group's detail: its rules, and where else they are", lib~detail(2)~pos("age (also in Compliance/UK)") > 0
g = lib~graph(2)
call check "  the chart: the engine's group graph, one node for a rule in two groups", g~nodes~items == 7 & g~node("RULE:age") \== .nil & g~node("GROUP:Finance/Credit")~state == "CURRENT"
call check "  -Compliance/UK age takes it out", lib~act("group", 0, "-Compliance/UK age")~pos("out of") > 0 & lib~rows~items == 2

-- languages
do while lib~mode \== "LANGUAGES"; r = lib~act("show", 0, ""); end   -- (past Dependencies, when the engine has them: t38)
call check "Show Languages: two", lib~mode == "LANGUAGES" & lib~rows~items == 2 & lib~rows[1][1] == "FEEL/1.5-profile2" & lib~rows[2][2] == 4
call check "  the plugin's own description", lib~detail(1)~pos("FEEL/1.5-profile2: implementation") = 1 & lib~detail(1)~pos("TYPED_AST") > 0

-- the set file
s2 = v~set~class~read(dir"/Bank.rules")
call check "the set file keeps classes, kinds, associations and groups", s2~classFiles~items == 1 & s2~assocs~items == 4 & s2~groups~items == 2 & s2~rule("owners")~kind == "ObligationRule" & s2~assocs[2][4] & \s2~assocs[2][5] & s2~bad~items == 0
call check "  a bad associate line said", s2~readLine("associate A B c sometimes") \== ""

-- the library alone (no Business rules tab): it reads the sources itself
lib~close; v~close
v~set~class~forget
lib2 = p~openView("rulelibrary", ctx)
call check "the Rule library opened alone: the sources read, Run object OK", lib2~act("run", rowOf2("PREMIUMCUSTOMER"), "")~pos(": OK, 2 rule(s)") > 0
lib2~close
call SysFileTree dir"/*", "f.", "FOS"
do i = 1 to f.0; call SysFileDelete f.i; end
call SysRmDir dir
say "t37_rule_library:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

setSource:                                    -- a rule's source typed in its project document
  use arg sn, text
  r = v~act("edit", sn, "")
  v~showDoc[1]~setText(text)
  v~showDoc = .nil
  return
rowOf: procedure expose lib
  use arg name
  rs = lib~rows
  do i = 1 to rs~items; if rs[i][1] == name then return i; end
  return 0
rowOf2: procedure expose lib2
  use arg name
  rs = lib2~rows
  do i = 1 to rs~items; if rs[i][1] == name then return i; end
  return 0
stateOf: procedure                            -- the state of a class's node, found by its text
  use arg g, name
  do n over g~nodes; if n~text~word(1) == name then return n~state; end
  return "?"
copyFile: procedure
  use arg a, b
  s = .stream~new(a); t = s~charIn(1, s~chars); s~close
  o = .stream~new(b); o~open("WRITE REPLACE"); o~charOut(t); o~close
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
