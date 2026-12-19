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

/* RulesPlugin.cls -- business rules on a tab of the studio (v0.64), on
   ChatGPT's oorexx_business_rules engine and its language plugins, used as
   they are: every check, completion, graph and result is the language
   plugin's, never the designer's own parse.

   Business rules (a tab): the project's rule set (RulesSet.cls): each rule
   with its language, its check and its tests.  The chosen rule's graph (the
   plugin's) is on the chart, with the path its last run took; a click on a
   node says where it is in the source, and Edit then opens the source with
   it chosen.  The chosen rule's source is in an editor above the buttons,
   with the plugin's highlighting, completion and checks as it is typed (the
   input line takes only a name, objects, a binding or a test).  New rule,
   Edit (the source on its own tab, the whole width), Run (on the objects
   typed in the input line), Run tests (the engine's RuleTestSuite, on an
   engine of their own), Bind (a path of the vocabulary), Add test.
   Rule runs (a tab): the engine's RuleMonitor, newest first.

   A program run in the studio uses the same engine, rules and vocabulary:
     .local["OOD.RULES.ENGINE"]     the engine (with its monitor)
     .local["OOD.RULES.BINDINGS"]   the vocabulary, as RuleBindings
     .local["OOD.RULES.FILE"]       the rule set file to use (else the
                                    project's NAME.rules beside it, or
                                    rules.rules in the run folder)

   Architecture: Tom Dyer.  Business rules engine: ChatGPT.  This plugin:
   Claude (Opus 5.5).                                                         */

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodFlowModel.cls"
::requires "RulesSet.cls"
::requires "RulesLibrary.cls"

::class RulesPlugin public subclass OodPlugin
::method resources
  return .resources
::method provides
  return "view"
::method init
  use strict arg id = "rules"
  self~init:super(id)
  self~language("")
::method views
  return .array~of(.array~of("rules", self~nls("r.label")), .array~of("rulelibrary", self~nls("l.label")), .array~of("rulemonitor", self~nls("m.label")))
::method openView
  use strict arg kind, context
  if kind == "rulemonitor" then return .OodRuleMonitorView~new(self, context)
  if kind == "rulelibrary" then return .OodRuleLibraryView~new(self, context)
  return .OodRulesView~new(self, context)
::method estate                            -- the engine loaded (once): "" or why not
  dir = ""
  if self~host \== .nil then dir = self~host~folder
  return .OodRulesEstate~load(dir)

/* ---- the rule set on a tab ---- */
::class OodRulesView public subclass OodPluginView
::attribute plugin
::attribute set                            -- the OodRuleSet
::attribute engine                         -- the shared engine
::attribute why                            -- why there is no engine ("" there is)
::attribute kits                           -- rule id -> OodRulesKit
::attribute docs                           -- rule id -> the project document it is edited in
::attribute picked                         -- the node last clicked on the chart: .array(rule id, start, length), or .nil
::attribute shown                          -- rule id -> the last graph given to the chart
::method init
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("r.label")
  self~kits = .directory~new; self~docs = .directory~new; self~picked = .nil; self~shown = .directory~new
  self~set = .nil; self~engine = .nil
  self~why = plugin~estate
  if self~why \== "" then return
  self~engine = .OodRulesEstate~shared
  self~open(self~setPath)
::method setPath                           -- the rule set's file
  return oodRulesSetPath(self~context)
::method open                              -- the shared set of a file, its sources read, checked, given to the engine
  use strict arg path
  self~set = .OodRuleSet~shared(path)
  self~set~listen(self)
  self~source
  self~renew
::method source private                    -- the sources not read yet: from the project's document, else the file
  do r over self~set~rules
    if r~sourced then iterate
    d = self~docOf(r)
    if d \== .nil then r~source = d~text
    else r~source = self~set~readSource(r)
    r~revSource = r~source; r~sourced = .true
  end
::method setChanged unguarded              -- (the set) another view changed it: read and checked again
  use strict arg s
  self~source
  self~renew
  self~changed
::method renew private                     -- the vocabulary and every rule checked again; the engine given them
  b = self~set~apply(self~engine)
  do k over self~kits~allItems; k~bindings = b; end
  do r over self~set~rules; self~recheck(r); end
::method recheck                           -- one rule's check: (v0.73) its kit's session of the engine inspects its draft
  use strict arg r
  k = self~kitOf(r)
  if k == .nil then do; r~check = "NO_PLUGIN"; return; end
  signal on syntax name failed
  r~check = k~inspect(r~source)
  return
failed:
  r~check = "PLUGIN_FAILURE"
::method settle private                    -- before a run: a changed source is a new revision, kept in the set
  changed = .false
  do r over self~set~rules
    if r~source \== r~revSource then do
      r~revision = r~revision + 1; r~revSource = r~source; changed = .true
      if self~docs[r~id] == .nil then why = self~set~writeSource(r, r~source)
    end
  end
  self~engine~library = self~set~library
  if \changed then return ""
  why = self~set~save
  self~set~tell(self)
  return why
::method docOf                             -- the project's document a rule is edited in, or .nil
  use strict arg r
  d = self~docs[r~id]
  if d \== .nil then return d
  pr = .nil
  if self~context \== .nil then pr = self~context~project
  if pr == .nil then return .nil
  want = self~set~sourceFile(r)
  do d over pr~docs
    if pr~fileOf(d~file) == want then do
      self~adopt(r, d)
      return d
    end
  end
  return .nil
::method adopt private                     -- a document is a rule's: its kit given, its changes heard
  use strict arg r, d
  self~docs[r~id] = d
  d~kit = self~kitOf(r)
  d~addView(self)
::method kitOf                             -- the editor's kit for a rule's language (.nil: no plugin)
  use strict arg r
  k = self~kits[r~id]
  if k \== .nil then if k~plugin == self~engine~plugin(r~language, r~version) then return k
  p = self~engine~plugin(r~language, r~version)
  if p == .nil then return .nil
  k = .OodRulesKit~new(p, .local["OOD.RULES.BINDINGS"])
  self~kits[r~id] = k
  return k
::method docChanged unguarded              -- (a rule's document) typed into: checked again, drawn again
  use strict arg d, by
  do id over self~docs~allIndexes
    if self~docs[id] == d then do
      r = self~set~rule(id)
      if r == .nil then iterate
      r~source = d~text
      self~recheck(r)
    end
  end
  self~changed
::method close
  do d over self~docs~allItems; d~removeView(self); end
  if self~set \== .nil then self~set~unlisten(self)

::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("r.col.rule"), 40), .array~of(p~nls("r.col.language"), 55), -
    .array~of(p~nls("r.col.check"), 70), .array~of(p~nls("r.col.tests"), 25), .array~of(p~nls("r.col.revision"), 22), .array~of(p~nls("r.col.kind"), 45))
::method rows
  out = .array~new
  if self~set == .nil then return out
  do r over self~set~rules
    out~append(.array~of(r~id, r~languageName, self~checkWord(r), self~testsWord(r), r~revision, r~kind))
  end
  return out
::method checkWord                         -- a rule's check in a word or two
  use strict arg r
  c = r~check
  if c == .nil then return "-"
  if c~isA(.String) then return c
  if c~status == "VALID" then return "VALID"
  return c~status c~code
::method testsWord
  use strict arg r
  ts = self~set~testsOf(r~id)
  if ts~items == 0 then return "-"
  run = 0; passed = 0
  do t over ts
    if t~outcome == .nil then iterate
    run += 1
    if t~outcome["PASS"] then passed += 1
  end
  if run == 0 then return ts~items "not run"
  return passed"/"ts~items
::method detail
  use strict arg n
  p = self~plugin
  if self~why \== "" then return p~nls("r.noEngine", self~why)
  nl = "0a"x
  if n < 1 | n > self~set~rules~items then do
    t = p~nls("r.howTo") || nl || nl || p~nls("r.file", self~set~path) || nl || p~nls("r.vocabulary")
    if self~set~binds~items == 0 then t = t || nl || "  " || p~nls("r.none")
    do bd over self~set~binds; t = t || nl || "  " || bd[1] "=" bd[2] || "~" || bd[3] "(" || bd[4] || ")"; end
    do bl over self~set~bad; t = t || nl || p~nls("r.bad", bl); end
    do bl over self~set~refused; t = t || nl || p~nls("r.refused", bl); end
    return t
  end
  r = self~set~rules[n]
  t = p~nls("r.rule", r~id, r~languageName, r~revision, r~file) || nl
  if self~docs[r~id] == .nil then t = t || r~source || nl     -- (else it is in the editor above)
  t = t || nl
  c = r~check
  select
    when c == .nil then t = t || p~nls("r.check", "-")
    when c~isA(.String) then t = t || p~nls("r.check", c)
    when c~status == "VALID" then t = t || p~nls("r.check", "VALID") || oodRulesDraftWord(p, c)
    otherwise t = t || p~nls("r.checkAt", oodRulesSaid(c), c~start, c~length) || oodRulesDraftWord(p, c)
  end
  g = self~graphData(r)
  if g \== .nil then t = t || nl || p~nls("r.graph", g["NODES"]~items, g["EDGES"]~items)
  if r~lastRun \== .nil then do
    lr = r~lastRun
    t = t || nl || p~nls("r.lastRun", r~lastFixture, lr~status, oodRulesValue(lr~value), lr~revision, lr~trace~makeString("L", " "))
  end
  ts = self~set~testsOf(r~id)
  if ts~items > 0 then t = t || nl || p~nls("r.tests")
  do x over ts
    o = x~outcome
    if o == .nil then t = t || nl || "  " || p~nls("r.test.notRun", x~name, x~status, x~value, x~fixture)
    else if o["PASS"] then t = t || nl || "  PASS" x~name":" o["ACTUAL_STATUS"] oodRulesValue(o["ACTUAL_VALUE"])
    else t = t || nl || "  FAIL" x~name":" p~nls("r.test.got", x~status, x~value, o["ACTUAL_STATUS"], oodRulesValue(o["ACTUAL_VALUE"]))
    dr = x~draft                           -- (v0.73) the last Test draft
    if dr \== .nil then do
      w = "FAIL"; if dr["PASS"] then w = "PASS"
      t = t || nl || "    " || p~nls("r.test.draft", w, x~draftRevision, dr["ACTUAL_STATUS"], oodRulesValue(dr["ACTUAL_VALUE"]))
    end
  end
  return t
::method actions
  p = self~plugin
  if self~why \== "" then return .array~new
  return .array~of(.array~of("new", p~nls("r.act.new")), .array~of("edit", p~nls("r.act.edit")), .array~of("run", p~nls("r.act.run")), -
    .array~of("tests", p~nls("r.act.tests")), .array~of("draft", p~nls("r.act.draft")), .array~of("bind", p~nls("r.act.bind")), -
    .array~of("test", p~nls("r.act.test")))
::method inputCue
  return self~plugin~nls("r.cue")
::method refresh
  if self~set == .nil then return
  self~set~reload
  self~open(self~set~path)
  self~set~tell(self)

::method act
  use strict arg id, n, input
  p = self~plugin
  if self~why \== "" then return p~nls("r.noEngine", self~why)
  input = input~strip
  r = .nil
  if n >= 1 & n <= self~set~rules~items then r = self~set~rules[n]
  select
    when id == "new" then return self~newRule(input)
    when id == "bind" then return self~bind(input)
    when id == "tests" then return self~runTests
    when r == .nil then return p~nls("r.chooseRule")
    when id == "edit" then do
      pk = self~picked
      if pk \== .nil then if pk[1] == r~id then return self~edit(r, pk[2], pk[3])
      return self~edit(r)
    end
    when id == "run" then return self~run(r, input)
    when id == "test" then return self~addTest(r, input)
    when id == "draft" then return self~draftTests(r)
    otherwise return ""
  end
::method newRule private
  use strict arg input
  p = self~plugin
  parse var input rid lv kd .
  if rid == "" then return p~nls("r.needId")
  if \rid~datatype("S") | rid~pos(".") > 0 then return p~nls("r.badId", rid)
  if self~set~rule(rid) \== .nil then return p~nls("r.twice", rid)
  if lv == "" then lv = "FEEL/1.5-profile2"
  parse var lv lang "/" ver
  if self~engine~plugin(lang, ver) == .nil then return p~nls("r.noPlugin", lv, self~languages)
  if kd == "" then kd = "Rule"
  if self~set~ruleClass(kd) == .nil then return p~nls("r.noKind", kd)
  ext = ".rule"
  if lang~caselessEquals("FEEL") then ext = ".feel"
  if lang~caselessEquals("DATALOG") then ext = ".dl"
  r = .OodRuleEntry~new(rid, lang, ver, rid || ext, 1, oodRulesKindName(kd))
  why = self~set~writeSource(r, "")
  if why \== "" then return why
  self~set~rules~append(r)
  r~revSource = ""
  why = self~set~save
  if why \== "" then return why
  r~sourced = .true
  self~recheck(r)
  self~engine~library = self~set~library
  self~set~tell(self)
  self~chosenRow = self~set~rules~items
  return p~nls("r.made", rid, r~languageName, r~file)
::method languages                         -- the registered languages, for a refusal
  out = ""
  do c over .array~of("FeelExpressionPlugin", "FeelDecisionPlugin", "NumericDecisionPlugin", "LiteralDecisionPlugin")
    pl = .OodRulesEstate~cls(c)~new
    out = out pl~language || "/" || pl~version
  end
  return out~strip
::method edit private                      -- the source on its own tab
  use strict arg r, start = 0, len = 0
  p = self~plugin
  d = self~docFor(r)
  if d == .nil then return p~nls("r.noProject")
  self~showDoc = .array~of(d, start, len)
  return p~nls("r.editing", r~id)
::method docFor                            -- the project's document for a rule's source, made the first time (.nil: no project)
  use strict arg r
  pr = .nil
  if self~context \== .nil then pr = self~context~project
  if pr == .nil then return .nil
  d = self~docOf(r)
  if d \== .nil then do
    if d~kit == .nil then d~kit = self~kitOf(r)
    return d
  end
  name = r~id
  i = 1
  do while pr~docNamed(name) \== .nil; i += 1; name = r~id || i; end
  f = self~set~sourceFile(r)
  if pr~path \== "" then if f~left(length(pr~folder) + 1) == pr~folder"/" then f = f~substr(length(pr~folder) + 2)
  d = pr~addDoc(name, f, r~source)
  d~dirty = .false
  self~adopt(r, d)
  return d
::method doc                               -- (the studio) row n's source, edited in the pane above the buttons
  use strict arg n
  if self~set == .nil then return .nil
  if n < 1 | n > self~set~rules~items then return .nil
  return self~docFor(self~set~rules[n])

::method run private                       -- the rule on the objects typed (or the last ones)
  use strict arg r, input
  p = self~plugin
  spec = input
  if spec == "" then spec = r~lastFixture
  if spec == "" then do                    -- none typed, none before: its first test's objects
    ts = self~set~testsOf(r~id)
    if ts~items > 0 then spec = ts[1]~fixture
  end
  f = .OodRuleFixture~new(spec)
  why = f~check
  if why \== "" then return p~nls("r.badFixture", why)
  why = self~settle
  if why \== "" then return why
  signal on syntax name failed
  res = self~engine~evaluate(r~id, f~makeObjects, .local["OOD.RULES.BINDINGS"])
  signal off syntax
  if res == .nil then return p~nls("r.noRule", r~id)
  r~lastRun = res; r~lastFixture = f~spec
  return p~nls("r.ran", r~id, res~status, oodRulesValue(res~value), res~revision, res~trace~items)
failed:
  c = condition("O")
  return p~nls("r.runFailed", r~id, c["MESSAGE"])
::method runTests private                  -- every test, on an engine of their own (no monitor)
  p = self~plugin
  if self~set~tests~items == 0 then return p~nls("r.noTests")
  why = self~settle
  if why \== "" then return why
  e = .OodRulesEstate~engine
  e~library = self~set~library
  suite = .OodRulesEstate~cls("RuleTestSuite")~new
  do t over self~set~tests
    suite~add(.OodRulesEstate~cls("RuleTestCase")~new(t~name, t~rule, .OodRuleFixture~new(t~fixture), t~status, t~expected))
  end
  report = suite~run(e, self~set~bindings)
  cases = report["CASES"]
  do i = 1 to cases~items
    self~set~tests[i]~outcome = cases[i]
  end
  return p~nls("r.tested", report["PASSED"], report["FAILED"])
::method draftTests private               -- (v0.73) the rule's tests on its draft as it is typed: the engine's session runs them
  use strict arg r                         -- in an engine of its own; nothing is saved, the library is not changed
  p = self~plugin
  ts = self~set~testsOf(r~id)
  if ts~items == 0 then return p~nls("r.noTests")
  k = self~kitOf(r)
  if k == .nil then return p~nls("r.noPlugin", r~languageName, self~languages)
  if k~session == .nil then return p~nls("r.draftOld", .OodRulesEstate~version)
  said = k~sync(r~source)
  if said == "SOURCE_LIMIT" then return p~nls("r.draftLong")
  se = k~session
  suite = .OodRulesEstate~cls("RuleTestSuite")~new
  do t over ts
    suite~add(.OodRulesEstate~cls("RuleTestCase")~new(t~name, t~rule, .OodRuleFixture~new(t~fixture), t~status, t~expected))
  end
  report = se~runTests(se~revision, r~id, suite)
  st = report["STATUS"]
  if st == "INVALID_DRAFT" then return p~nls("r.draftInvalid", r~id, report["CODE"])
  if st \== "COMPLETE" then return p~nls("r.draftNot", r~id, st)
  cases = report["TESTS"]["CASES"]
  do i = 1 to cases~items
    ts[i]~draft = cases[i]; ts[i]~draftRevision = report["REVISION"]
  end
  return p~nls("r.drafted", r~id, report["REVISION"], report["TESTS"]["PASSED"], report["TESTS"]["FAILED"])
::method bind private
  use strict arg input
  p = self~plugin
  parse var input path root meth kind .
  if meth == "" then return p~nls("r.needBind")
  if kind == "" then kind = "NUMBER"
  do b over self~set~binds
    if b[1] == path then return p~nls("r.boundTwice", path)
  end
  probe = .OodRulesEstate~cls("RuleBindings")~new
  if meth~pos(",") > 0 then do             -- (v0.68) a chain of getters, for a rule's result: value,items
    ok = .false
    if probe~hasMethod("DECLAREPATH") then ok = probe~declarePath(path, oodRulesRoot(root), meth~makeArray(","), kind~upper)
  end
  else ok = probe~declare(path, oodRulesRoot(root), meth, kind~upper)
  if \ok then return p~nls("r.bindRefused", path, kind~upper)
  self~set~binds~append(.array~of(path, oodRulesRoot(root), meth, kind~upper))
  why = self~set~save
  if why \== "" then return why
  self~renew
  self~set~tell(self)
  return p~nls("r.bound", path, oodRulesRoot(root), meth)
::method addTest private
  use strict arg r, input
  p = self~plugin
  parse var input name status value fixture .
  if status == "" then return p~nls("r.needTest")
  if value == "" then value = "-"
  if fixture == "" then fixture = "-"
  why = .OodRuleFixture~new(fixture)~check
  if why \== "" then return p~nls("r.badFixture", why)
  do t over self~set~tests
    if t~name~caselessEquals(name) then return p~nls("r.testTwice", name)
  end
  self~set~tests~append(.OodRuleTest~new(name, r~id, status, value, fixture))
  why = self~set~save
  if why \== "" then return why
  return p~nls("r.testAdded", name, r~id)

/* ---- the graph on the chart ---- */
::method graphData                         -- the plugin's graph of a valid rule, or .nil
  use strict arg r
  c = r~check
  if c == .nil then return .nil
  if c~isA(.String) then return .nil
  if c~status \== "VALID" then return .nil
  return c~graph                           -- (v0.73) the session's inspect gave it
::method graph
  use strict arg n
  if self~set == .nil then return .nil
  if n < 1 | n > self~set~rules~items then return .nil
  r = self~set~rules[n]
  g = self~graphData(r)
  if g == .nil then return self~shown[r~id]  -- (while it is typed wrong: its last good graph, so the chart stays)
  out = .OodFlowGraph~new
  out~title = r~id
  self~shown[r~id] = out
  paths = .set~new
  do x over self~set~binds; paths~put(x[1]); end
  do nd over g["NODES"]
    kind = "STEP"
    if nd[2] == "if" then kind = "DECISION"
    else if paths~hasIndex(nd[2]) then kind = "IO"
    out~addNode(nd[1], kind, nd[2])
  end
  do e over g["EDGES"]
    ed = out~addEdge(e[1], e[2], e[3])
    if e[3] == "true" then ed~kind = "YES"
    if e[3] == "false" then ed~kind = "NO"
  end
  lr = r~lastRun
  if lr \== .nil then if lr~revision == r~revision then do
    last = .nil
    do id over lr~trace
      nd = out~node(id)
      if nd == .nil then iterate
      nd~state = "VISITED"; last = nd
    end
    if last \== .nil & lr~status \== "OK" then last~state = "FAILED"
  end
  out~touch
  return out
::method graphEvent                        -- a click on a node: where it is in the source; Edit opens it there
  use strict arg event, node, n
  p = self~plugin
  if event \== "CLICK" then return ""
  self~picked = .nil
  if node == .nil then return ""
  if n < 1 | n > self~set~rules~items then return ""
  r = self~set~rules[n]
  g = self~graphData(r)
  if g == .nil then return ""
  sp = .nil
  if g["SPANS"] \== .nil then sp = g["SPANS"][node~id~upper]
  if sp == .nil then return p~nls("r.node", node~id, node~text)
  self~picked = .array~of(r~id, sp[1], sp[2])
  return p~nls("r.nodeAt", node~id, node~text, sp[1], sp[2])

/* ---- the engine's monitor on a tab ---- */
::class OodRuleMonitorView public subclass OodPluginView
::attribute plugin
::attribute why
::attribute engine
::method init
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("m.label")
  self~engine = .nil
  self~why = plugin~estate
  if self~why == "" then self~engine = .OodRulesEstate~shared
::method events                            -- the monitor's events, newest first
  out = .array~new
  if self~engine == .nil then return out
  m = self~engine~monitor
  if m == .nil then return out
  ev = m~snapshot["EVENTS"]
  do i = ev~items to 1 by -1; out~append(ev[i]); end
  return out
::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("r.col.rule"), 40), .array~of(p~nls("r.col.revision"), 22), .array~of(p~nls("r.col.language"), 55), -
    .array~of(p~nls("m.col.status"), 30), .array~of(p~nls("m.col.steps"), 20))
::method rows
  out = .array~new
  do e over self~events
    out~append(.array~of(e["RULE"], e["REVISION"], e["LANGUAGE"], e["STATUS"], e["TRACE"]~items))
  end
  return out
::method detail
  use strict arg n
  p = self~plugin
  if self~why \== "" then return p~nls("r.noEngine", self~why)
  ev = self~events
  dropped = 0
  if self~engine~monitor \== .nil then dropped = self~engine~monitor~snapshot["DROPPED"]
  if n < 1 | n > ev~items then return p~nls("m.howTo", ev~items, dropped)
  e = ev[n]
  return p~nls("m.event", e["RULE"], e["REVISION"], e["LANGUAGE"], e["STATUS"]) || "0a"x || p~nls("m.trace", e["TRACE"]~makeString("L", " "))
::method actions
  p = self~plugin
  if self~why \== "" then return .array~new
  return .array~of(.array~of("refresh", p~nls("m.act.refresh")), .array~of("clear", p~nls("m.act.clear")))
::method act
  use strict arg id, n, input
  p = self~plugin
  if self~why \== "" then return p~nls("r.noEngine", self~why)
  if id == "clear" then do
    self~engine~monitor = .OodRulesEstate~cls("RuleMonitor")~new(200)
    return p~nls("m.cleared")
  end
  return p~nls("m.refreshed", self~events~items)

::resource strings.en
r.label = Business rules
m.label = Rule runs
r.col.rule = Rule
r.col.language = Language
r.col.check = Check
r.col.tests = Tests
r.col.revision = Rev.
r.col.kind = Kind
m.col.status = Status
m.col.steps = Steps
r.noEngine = The business rules engine cannot be used here: %1
r.howTo = Choose a rule: its source is in the editor above the buttons, checked as it is typed; its check, last run and tests are here, and its graph is on the chart.  New rule takes the id typed in the input line (and LANGUAGE/VERSION, FEEL/1.5-profile2 when none, and a rule class, Rule when none); Edit opens its source on a tab, checked as it is typed; Run runs it on the objects typed (ROOT:name=value,name=value;ROOT2:...), else the last ones, else its first test's; Bind takes PATH ROOT METHOD; Add test takes NAME STATUS VALUE FIXTURE.  A program run in the studio finds the engine in .local["OOD.RULES.ENGINE"] and the vocabulary in .local["OOD.RULES.BINDINGS"].
r.file = The rule set: %1
r.vocabulary = Its vocabulary:
r.none = (none)
r.bad = Not read: line %1
r.refused = Refused: %1
r.noKind = No rule class %1: Rule, EligibilityRule, PricingRule, ConstraintRule, InferenceRule, ObligationRule, ProhibitionRule, DecisionRule, or one of the application's (a subclass of Rule).
r.rule = Rule %1, %2, revision %3, in %4:
r.check = Check: %1
r.checkAt = Check: %1, at %2+%3
r.graph = Graph: %1 nodes, %2 edges, on the chart.
r.lastRun = Last run, on %1: %2 %3 (revision %4); visited %5
r.tests = Tests:
r.test.notRun = not run %1: %2 %3 on %4
r.test.got = expected %1 %2, got %3 %4
r.act.new = New rule
r.act.edit = Edit
r.act.run = Run
r.act.tests = Run tests
r.act.draft = Test draft
r.draftOld = Test draft needs the business rules engine v0.1-dev13 or later; this one is %1.
r.draftLong = The draft is longer than the engine's editor takes (8192 characters).
r.draftInvalid = The draft of %1 is not valid (%2): its tests were not run.
r.draftNot = The tests of %1's draft were not run: %2.
r.drafted = Draft of %1 (revision %2): %3 passed, %4 failed. Nothing was saved.
r.test.draft = draft %1 (revision %2): %3 %4
r.draftRev = (draft revision %1)
r.act.bind = Bind
r.act.test = Add test
r.cue = The input line: a new rule's id, the objects to run on, a binding or a test.
r.chooseRule = Choose a rule first.
r.needId = Type the new rule's id in the input line.
r.badId = %1 cannot be a rule's id: a word of letters, digits and _.
r.twice = There is a rule %1 already.
r.noPlugin = No language plugin %1; there are: %2
r.made = Rule %1 made: %2, its source in %3.
r.noProject = Edit needs the studio's project.
r.editing = The source of %1 on its tab.
r.badFixture = The objects cannot be read: %1
r.noRule = The engine has no rule %1.
r.ran = Run %1: %2 %3 (revision %4), %5 step(s) traced.
r.runFailed = Run %1 failed: %2
r.noTests = There are no tests: Add test makes one.
r.tested = Tests: %1 passed, %2 failed.
r.needBind = Type PATH ROOT METHOD in the input line (customer.age CUSTOMER age).
r.boundTwice = %1 is bound already.
r.bindRefused = The engine refused %1 (kind %2).
r.bound = Bound %1 to %2~%3.
r.needTest = Type NAME STATUS VALUE FIXTURE in the input line (adult OK yes CUSTOMER:age=18).
r.testTwice = There is a test %1 already.
r.testAdded = Test %1 added to %2.
r.node = Node %1: %2.
r.nodeAt = Node %1: %2, at %3+%4 of the source; Edit opens it there.
m.howTo = %1 run(s) the monitor kept, newest first; %2 dropped.  A run of Business rules, or of a program in the studio on .local["OOD.RULES.ENGINE"], is added here.
m.event = Rule %1, revision %2, %3: %4
m.trace = Traced: %1
m.act.refresh = Refresh
m.act.clear = Clear
m.cleared = The monitor emptied.
m.refreshed = %1 run(s).
l.label = Rule library
l.needDev6 = The rule library needs the business rules engine's dev6 or later (rules on classes, rule classes, groups); this is %1.
l.col.class = Class
l.col.parents = Subclass of
l.col.status = Status
l.col.rules = Rules
l.col.lineage = Rule class
l.col.group = Group
l.col.members = Its rules
l.noKind = no rule class %1
l.howTo.classes = Classes: the application's classes and the rules that apply to each, as the engine resolves them.  Choose a class for every slot, the rule selected, each candidate with where it was declared, its state and why; its hierarchy is on the chart.  Classes file takes a package of the application's classes (they are loaded, not changed); Associate takes CLASS SLOT RULE [overridable] [overrides] (-CLASS SLOT takes one away); Run object runs every rule that applies to a new object of the class (or to the object a program put in .local under the name typed).
l.howTo.kinds = Kinds: each rule's native rule class, independent of its language.  Kind takes RULE KIND (or KIND for the rule chosen).  The chart: the rule classes and their rules.
l.howTo.groups = Groups: the organisational library; a rule can be in several groups.  Group takes PATH RULE (Finance/Credit age-check; -PATH RULE takes it out).  The chart: the engine's group graph.
l.howTo.languages = Languages: the rules by language and version, with what each language plugin says of itself.
l.noClasses = No classes file yet: Classes file takes one.
l.classesFile = Classes: %1
l.group = Group %1:
l.class = Class %1 (subclass of %2): %3; %4 rule(s) apply: %5
l.noSlots = No rule is associated with it or its ancestors.
l.slot = Slot %1: %2
l.slotConflict = Slot %1: %2, %3; no rule of this class runs
l.code.protected_rule = a rule above may not be overridden
l.code.override_not_declared = a subclass's rule replaces one without declaring the override
l.code.ambiguous_inheritance = two inheritance branches disagree
l.code.ok = resolved
l.mandatory = mandatory
l.overridable = overridable
l.declares = declares an override
l.candidate = %1, on %2: %3 (%4)
l.lastRun = Run on %1: %2
l.rule = Rule %1: %2; %3
l.ruleSlots = For classes: %1
l.ruleGroups = In groups: %1
l.language = %1: implementation %2, contract %3; can %4
l.inLanguage = Rules: %1
l.alsoIn = also in %1
l.mode.classes = Classes
l.mode.kinds = Kinds
l.mode.groups = Groups
l.mode.languages = Languages
l.node = %1
l.act.show = Show %1
l.act.classes = Classes file
l.act.associate = Associate
l.act.group = Group
l.act.kind = Kind
l.act.run = Run object
l.cue = The input line: a classes file, CLASS SLOT RULE, PATH RULE, RULE KIND, CONSUMER PREREQUISITE, objects, or the .local name of an object to run.
l.showing = Showing %1: %2.
l.needClasses = Type the file of the application's classes in the input line (beside the rule set).
l.classesTwice = %1 is used already.
l.classesRefused = %1 cannot be loaded: %2
l.classesUsed = Classes from %1: %2 class(es).
l.needAssociate = Type CLASS SLOT RULE [overridable] [overrides] in the input line.
l.noClass = No class %1 in the classes files.
l.noRule = The rule set has no rule %1.
l.assocRefused = The engine refused %1 %2 %3: that slot has a rule for the class already.
l.associated = %1 is %2's %3 (%4).
l.unassociated = %1 has no %2 rule of its own now.
l.noAssoc = %1 has no %2 rule of its own.
l.ungrouped = %1 is out of %2.
l.notGrouped = %1 is not in %2.
l.needGroup = Type PATH RULE in the input line (Finance/Credit age-check).
l.groupRefused = The engine refused %2 in %1: an unknown rule, a bad path, or there already.
l.grouped = %1 is in %2.
l.needKind = Type RULE KIND in the input line (or KIND, a rule chosen under Kinds).
l.kindSet = %1 is %2.
l.runClasses = Run object works on Classes: Show them first.
l.chooseClass = Choose a class first.
l.noLocal = There is no %1 in .local.
l.notA = .local[%1] is not a %2.
l.aNew = a new %1
l.ranConflict = Run on %1: CONFLICT; the engine runs no rule while a slot is in conflict.
l.ran = Run on %1: %2, %3 rule(s).
l.cannotMake = A %1 cannot be made without arguments (%2): put one in .local and type its name.
l.col.needs = Needs
l.col.neededBy = Needed by
l.col.plan = Plan
l.mode.dependencies = Dependencies
l.howTo.dependencies = Dependencies: which rule needs another rule's result first, whatever their languages.  Choose a rule for the engine's plan: the order it and its prerequisites run in, or what stops it.  Depend takes CONSUMER PREREQUISITE (-CONSUMER PREREQUISITE takes it away); the consumer reads the result through a binding whose root is RULE:PREREQUISITE (Bind, on Business rules: age RULE:age value).  Run plan runs the chosen rule and all it needs on the objects typed.  The chart: the engine's dependency graph.
l.plan = Plan for %1, in order: %2
l.planBad = Plan for %1: %2, %3; nothing runs
l.plan.cycle = the rules need each other in a circle
l.plan.unknown_rule = a rule it needs is not in the library
l.plan.invalid_targets = the rule cannot be planned
l.plan.ok = in order
l.planResidual = Cannot be ordered: %1
l.planMissing = Not in the library: %1
l.blockedBy = (blocked by %1)
l.diagnostic = %1: %2
l.act.depend = Depend
l.act.plan = Run plan
l.needDepend = Type CONSUMER PREREQUISITE in the input line (final age).
l.dependRefused = The engine refused %1 needing %2: an unknown rule, itself, or there already.
l.depended = %1 needs %2; the plan: %3
l.dependedBad = %1 needs %2, but the plan is %3: %4.  -%1 %2 takes it away.
l.undepended = %1 no longer needs %2.
l.noDepend = %1 does not need %2.
l.planNotRun = Plan for %1: %2; nothing ran.
l.planRan = Plan for %1: %2; %1 is %3 %4; %5 rule(s) in the run.
::END
::resource strings.de
r.label = Geschäftsregeln
m.label = Regelläufe
r.col.rule = Regel
r.col.language = Sprache
r.col.check = Prüfung
r.col.tests = Tests
r.col.revision = Rev.
r.col.kind = Art
m.col.status = Status
m.col.steps = Schritte
r.noEngine = Die Regel-Engine kann hier nicht verwendet werden: %1
r.howTo = Eine Regel wählen: ihre Quelle steht im Editor über den Knöpfen, beim Schreiben geprüft; ihre Prüfung, ihr letzter Lauf und ihre Tests stehen hier, und ihr Graph ist im Diagramm.  Neue Regel nimmt die in die Eingabezeile geschriebene Kennung (und SPRACHE/VERSION, sonst FEEL/1.5-profile2, und eine Regelklasse, sonst Rule); Bearbeiten öffnet ihre Quelle auf einer Karte, beim Schreiben geprüft; Ausführen führt sie auf den geschriebenen Objekten aus (WURZEL:name=wert,name=wert;WURZEL2:...), sonst den letzten, sonst denen ihres ersten Tests; Binden nimmt PFAD WURZEL METHODE; Test hinzufügen nimmt NAME STATUS WERT OBJEKTE.  Ein im Studio laufendes Programm findet die Engine in .local["OOD.RULES.ENGINE"] und das Vokabular in .local["OOD.RULES.BINDINGS"].
r.file = Der Regelsatz: %1
r.vocabulary = Sein Vokabular:
r.none = (keines)
r.bad = Nicht gelesen: Zeile %1
r.refused = Abgelehnt: %1
r.noKind = Keine Regelklasse %1: Rule, EligibilityRule, PricingRule, ConstraintRule, InferenceRule, ObligationRule, ProhibitionRule, DecisionRule oder eine der Anwendung (eine Unterklasse von Rule).
r.rule = Regel %1, %2, Revision %3, in %4:
r.check = Prüfung: %1
r.checkAt = Prüfung: %1, bei %2+%3
r.graph = Graph: %1 Knoten, %2 Kanten, im Diagramm.
r.lastRun = Letzter Lauf, auf %1: %2 %3 (Revision %4); besucht %5
r.tests = Tests:
r.test.notRun = nicht gelaufen %1: %2 %3 auf %4
r.test.got = erwartet %1 %2, erhalten %3 %4
r.act.new = Neue Regel
r.act.edit = Bearbeiten
r.act.run = Ausführen
r.act.tests = Tests ausführen
r.act.draft = Entwurf testen
r.draftOld = Entwurf testen braucht die Business-Rules-Engine v0.1-dev13 oder neuer; diese ist %1.
r.draftLong = Der Entwurf ist länger, als der Editor der Engine annimmt (8192 Zeichen).
r.draftInvalid = Der Entwurf von %1 ist nicht gültig (%2): seine Tests wurden nicht ausgeführt.
r.draftNot = Die Tests des Entwurfs von %1 wurden nicht ausgeführt: %2.
r.drafted = Entwurf von %1 (Revision %2): %3 bestanden, %4 nicht bestanden. Nichts wurde gespeichert.
r.test.draft = Entwurf %1 (Revision %2): %3 %4
r.draftRev = (Entwurfsrevision %1)
r.act.bind = Binden
r.act.test = Test hinzufügen
r.cue = Die Eingabezeile: die Kennung einer neuen Regel, die Objekte für einen Lauf, eine Bindung oder ein Test.
r.chooseRule = Zuerst eine Regel wählen.
r.needId = Die Kennung der neuen Regel in die Eingabezeile schreiben.
r.badId = %1 kann keine Regelkennung sein: ein Wort aus Buchstaben, Ziffern und _.
r.twice = Es gibt schon eine Regel %1.
r.noPlugin = Kein Sprach-Plugin %1; es gibt: %2
r.made = Regel %1 angelegt: %2, ihre Quelle in %3.
r.noProject = Bearbeiten braucht das Projekt des Studios.
r.editing = Die Quelle von %1 auf ihrer Karte.
r.badFixture = Die Objekte können nicht gelesen werden: %1
r.noRule = Die Engine hat keine Regel %1.
r.ran = Lauf %1: %2 %3 (Revision %4), %5 Schritt(e) verfolgt.
r.runFailed = Lauf %1 gescheitert: %2
r.noTests = Es gibt keine Tests: Test hinzufügen legt einen an.
r.tested = Tests: %1 bestanden, %2 nicht bestanden.
r.needBind = PFAD WURZEL METHODE in die Eingabezeile schreiben (customer.age CUSTOMER age).
r.boundTwice = %1 ist schon gebunden.
r.bindRefused = Die Engine hat %1 abgelehnt (Art %2).
r.bound = %1 an %2~%3 gebunden.
r.needTest = NAME STATUS WERT OBJEKTE in die Eingabezeile schreiben (adult OK yes CUSTOMER:age=18).
r.testTwice = Es gibt schon einen Test %1.
r.testAdded = Test %1 zu %2 hinzugefügt.
r.node = Knoten %1: %2.
r.nodeAt = Knoten %1: %2, bei %3+%4 der Quelle; Bearbeiten öffnet sie dort.
m.howTo = %1 Lauf/Läufe vom Monitor behalten, neueste zuerst; %2 verworfen.  Ein Lauf aus Geschäftsregeln oder eines Programms im Studio auf .local["OOD.RULES.ENGINE"] erscheint hier.
m.event = Regel %1, Revision %2, %3: %4
m.trace = Verfolgt: %1
m.act.refresh = Auffrischen
m.act.clear = Leeren
m.cleared = Der Monitor ist geleert.
m.refreshed = %1 Lauf/Läufe.
l.label = Regelbibliothek
l.needDev6 = Die Regelbibliothek braucht dev6 oder später der Regel-Engine (Regeln an Klassen, Regelklassen, Gruppen); dies ist %1.
l.col.class = Klasse
l.col.parents = Unterklasse von
l.col.status = Status
l.col.rules = Regeln
l.col.lineage = Regelklasse
l.col.group = Gruppe
l.col.members = Ihre Regeln
l.noKind = keine Regelklasse %1
l.howTo.classes = Klassen: die Klassen der Anwendung und die Regeln, die für jede gelten, wie die Engine sie auflöst.  Eine Klasse wählen: jeder Platz, die gewählte Regel, jeder Kandidat mit seiner Herkunft, seinem Zustand und dem Grund; ihre Hierarchie ist im Diagramm.  Klassendatei nimmt ein Paket der Klassen der Anwendung (geladen, nicht verändert); Zuordnen nimmt KLASSE PLATZ REGEL [overridable] [overrides] (-KLASSE PLATZ nimmt eine weg); Objekt ausführen führt jede geltende Regel auf einem neuen Objekt der Klasse aus (oder auf dem, das ein Programm unter dem geschriebenen Namen in .local abgelegt hat).
l.howTo.kinds = Arten: die native Regelklasse jeder Regel, unabhängig von ihrer Sprache.  Art nimmt REGEL ART (oder ART für die gewählte Regel).  Das Diagramm: die Regelklassen und ihre Regeln.
l.howTo.groups = Gruppen: die organisatorische Bibliothek; eine Regel kann in mehreren Gruppen sein.  Gruppe nimmt PFAD REGEL (Finance/Credit age-check; -PFAD REGEL nimmt sie heraus).  Das Diagramm: der Gruppengraph der Engine.
l.howTo.languages = Sprachen: die Regeln nach Sprache und Version, mit dem, was jedes Sprach-Plugin über sich sagt.
l.noClasses = Noch keine Klassendatei: Klassendatei nimmt eine.
l.classesFile = Klassen: %1
l.group = Gruppe %1:
l.class = Klasse %1 (Unterklasse von %2): %3; %4 Regel(n) gelten: %5
l.noSlots = Ihr und ihren Vorfahren ist keine Regel zugeordnet.
l.slot = Platz %1: %2
l.slotConflict = Platz %1: %2, %3; keine Regel dieser Klasse läuft
l.code.protected_rule = eine Regel darüber darf nicht ersetzt werden
l.code.override_not_declared = die Regel einer Unterklasse ersetzt eine, ohne es zu erklären
l.code.ambiguous_inheritance = zwei Vererbungszweige widersprechen sich
l.code.ok = aufgelöst
l.mandatory = verbindlich
l.overridable = ersetzbar
l.declares = erklärt die Ersetzung
l.candidate = %1, an %2: %3 (%4)
l.lastRun = Lauf auf %1: %2
l.rule = Regel %1: %2; %3
l.ruleSlots = Für Klassen: %1
l.ruleGroups = In Gruppen: %1
l.language = %1: Implementierung %2, Vertrag %3; kann %4
l.inLanguage = Regeln: %1
l.alsoIn = auch in %1
l.mode.classes = Klassen
l.mode.kinds = Arten
l.mode.groups = Gruppen
l.mode.languages = Sprachen
l.node = %1
l.act.show = Zeige %1
l.act.classes = Klassendatei
l.act.associate = Zuordnen
l.act.group = Gruppe
l.act.kind = Art
l.act.run = Objekt ausführen
l.cue = Die Eingabezeile: eine Klassendatei, KLASSE PLATZ REGEL, PFAD REGEL, REGEL ART oder der .local-Name eines Objekts.
l.showing = %1: %2.
l.needClasses = Die Datei mit den Klassen der Anwendung in die Eingabezeile schreiben (neben dem Regelsatz).
l.classesTwice = %1 wird schon verwendet.
l.classesRefused = %1 kann nicht geladen werden: %2
l.classesUsed = Klassen aus %1: %2 Klasse(n).
l.needAssociate = KLASSE PLATZ REGEL [overridable] [overrides] in die Eingabezeile schreiben.
l.noClass = Keine Klasse %1 in den Klassendateien.
l.noRule = Der Regelsatz hat keine Regel %1.
l.assocRefused = Die Engine hat %1 %2 %3 abgelehnt: dieser Platz hat schon eine Regel für die Klasse.
l.associated = %1 ist %3 von %2 (%4).
l.unassociated = %1 hat jetzt keine eigene Regel %2.
l.noAssoc = %1 hat keine eigene Regel %2.
l.ungrouped = %1 ist nicht mehr in %2.
l.notGrouped = %1 ist nicht in %2.
l.needGroup = PFAD REGEL in die Eingabezeile schreiben (Finance/Credit age-check).
l.groupRefused = Die Engine hat %2 in %1 abgelehnt: eine unbekannte Regel, ein falscher Pfad oder schon dort.
l.grouped = %1 ist in %2.
l.needKind = REGEL ART in die Eingabezeile schreiben (oder ART, eine Regel unter Arten gewählt).
l.kindSet = %1 ist %2.
l.runClasses = Objekt ausführen gilt unter Klassen: zuerst diese zeigen.
l.chooseClass = Zuerst eine Klasse wählen.
l.noLocal = Es gibt kein %1 in .local.
l.notA = .local[%1] ist kein %2.
l.aNew = ein neues %1
l.ranConflict = Lauf auf %1: CONFLICT; die Engine führt keine Regel aus, solange ein Platz im Konflikt ist.
l.ran = Lauf auf %1: %2, %3 Regel(n).
l.cannotMake = Ein %1 lässt sich nicht ohne Argumente anlegen (%2): eines in .local ablegen und seinen Namen schreiben.
l.col.needs = Braucht
l.col.neededBy = Gebraucht von
l.col.plan = Plan
l.mode.dependencies = Abhängigkeiten
l.howTo.dependencies = Abhängigkeiten: welche Regel zuerst das Ergebnis einer anderen braucht, gleich in welchen Sprachen.  Eine Regel wählen für den Plan der Engine: die Reihenfolge, in der sie und ihre Voraussetzungen laufen, oder was ihn verhindert.  Abhängig nimmt VERBRAUCHER VORAUSSETZUNG (-VERBRAUCHER VORAUSSETZUNG nimmt sie weg); der Verbraucher liest das Ergebnis über eine Bindung mit der Wurzel RULE:VORAUSSETZUNG (Binden, unter Geschäftsregeln: age RULE:age value).  Plan ausführen führt die gewählte Regel und alles, was sie braucht, auf den geschriebenen Objekten aus.  Das Diagramm: der Abhängigkeitsgraph der Engine.
l.plan = Plan für %1, der Reihe nach: %2
l.planBad = Plan für %1: %2, %3; nichts läuft
l.plan.cycle = die Regeln brauchen einander im Kreis
l.plan.unknown_rule = eine gebrauchte Regel ist nicht in der Bibliothek
l.plan.invalid_targets = die Regel lässt sich nicht planen
l.plan.ok = der Reihe nach
l.planResidual = Nicht zu ordnen: %1
l.planMissing = Nicht in der Bibliothek: %1
l.blockedBy = (blockiert von %1)
l.diagnostic = %1: %2
l.act.depend = Abhängig
l.act.plan = Plan ausführen
l.needDepend = VERBRAUCHER VORAUSSETZUNG in die Eingabezeile schreiben (final age).
l.dependRefused = Die Engine hat abgelehnt, dass %1 %2 braucht: eine unbekannte Regel, sie selbst oder schon vorhanden.
l.depended = %1 braucht %2; der Plan: %3
l.dependedBad = %1 braucht %2, aber der Plan ist %3: %4.  -%1 %2 nimmt es weg.
l.undepended = %1 braucht %2 nicht mehr.
l.noDepend = %1 braucht %2 nicht.
l.planNotRun = Plan für %1: %2; nichts lief.
l.planRan = Plan für %1: %2; %1 ist %3 %4; %5 Regel(n) im Lauf.
::END

::routine oodRulesDraftWord                -- (v0.73) " (draft revision n)" when the engine's session checked it
  use strict arg p, c
  if \c~isA(.OodRuleCheck) then return ""
  if c~revision == "" then return ""
  return " " || p~nls("r.draftRev", c~revision)
