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

/* RulesLibrary.cls -- the rule library on a tab of the studio (v0.65): Tom
   Dyer's three independent dimensions of a rule, each shown as the engine
   resolves it, never resolved here.
     Classes    the application's classes (a classes file of the rule set,
                loaded, not changed), each with the rules that apply to it:
                every slot, the rule selected, and every candidate with where
                it was declared and its state (LOCAL, INHERITED, OVERRIDDEN,
                CONFLICT) and why (the engine's RuleClassResolution).  The
                chart: the class hierarchy, the chosen class and its ancestors
                marked, a class in conflict failed.  Run object: the engine
                evaluates every rule that applies to an object of the class
                (evaluateApplicable), the object as THIS.
     Kinds      each rule's native rule class (EligibilityRule < DecisionRule
                < Rule ...), independent of its language; the chart: the
                rule classes and their rules.
     Groups     the organisational library (Finance/Credit), a rule in
                several groups; the chart: the engine's groupGraph.
     Dependencies  (v0.68, the engine's dev7) which rule needs which rule's
                result first, across languages: the engine's plan for the
                chosen rule (its order, or the cycle or unknown rule that
                stops it); the chart: the engine's dependencyGraph, what
                cannot be ordered failed.  Depend, and Run plan
                (evaluatePlan: each rule once, a failed prerequisite blocks
                its consumers, independent branches go on).
     Languages  rules by language and version, with the plugin's own
                description (implementation, contract, capabilities).
   Show cycles them; the other buttons are the mode's own.  Classes file,
   Associate, Group, Kind and Depend change the rule
   set, which every view of it hears.  Needs the engine's dev6 or later
   (RuleLibrary~associate); an older one is said, and the tab shows nothing.

   Architecture: Tom Dyer.  Business rules engine (resolution, rule classes,
   groups): ChatGPT.  This view: Claude (Opus 5.5).                          */

::requires "OodPluginViews.cls"
::requires "OodFlowModel.cls"
::requires "RulesSet.cls"

::class OodRuleLibraryView public subclass OodPluginView
::method modes                             -- Dependencies when the engine plans them (dev7)
  if .OodRulesEstate~dependencies then return "CLASSES KINDS GROUPS DEPENDENCIES LANGUAGES"
  return "CLASSES KINDS GROUPS LANGUAGES"
::attribute plugin
::attribute set
::attribute engine
::attribute why
::attribute mode
::attribute lastPlans                      -- (v0.68) rule id -> .array(the last evaluatePlan report, the objects' words)
::attribute lastRuns                       -- class -> the last evaluateApplicable report and the object's words
::method init
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin
  self~label = plugin~nls("l.label")
  self~mode = "CLASSES"; self~lastRuns = .table~new; self~lastPlans = .directory~new
  self~set = .nil; self~engine = .nil
  self~why = plugin~estate
  if self~why \== "" then return
  if \.OodRulesEstate~hierarchies then do
    self~why = plugin~nls("l.needDev6", .OodRulesEstate~version)
    return
  end
  self~engine = .OodRulesEstate~shared
  self~set = .OodRuleSet~shared(oodRulesSetPath(context))
  self~set~listen(self)
  pr = .nil
  if context \== .nil then pr = context~project
  self~set~source(pr)
  self~set~apply(self~engine)
::method setChanged unguarded              -- (the set) another view changed it
  use strict arg s
  self~set~apply(self~engine)
  self~changed
::method close
  if self~set \== .nil then self~set~unlisten(self)
::method refresh
  if self~set == .nil then return
  self~set~reload
  pr = .nil
  if self~context \== .nil then pr = self~context~project
  self~set~source(pr)
  self~set~apply(self~engine)
  self~set~tell(self)
::method changedSet private                -- the set saved, the engine given it, the other views told: "" or why not
  why = self~set~save
  self~set~apply(self~engine)
  self~set~tell(self)
  return why

/* ---- what is listed ---- */
::method items                             -- the rows' objects for the mode
  if self~set == .nil then return .array~new
  select
    when self~mode == "CLASSES" then return self~set~appClasses
    when self~mode == "KINDS" | self~mode == "DEPENDENCIES" then return self~set~rules
    when self~mode == "GROUPS" then return self~engine~library~groupPaths
    otherwise return self~languages
  end
::method languages private                 -- the languages the rules are in: LANGUAGE/VERSION
  out = .array~new
  do r over self~set~rules; if \out~hasItem(r~languageName) then out~append(r~languageName); end
  return out~sort
::method columns
  p = self~plugin
  select
    when self~mode == "CLASSES" then return .array~of(.array~of(p~nls("l.col.class"), 55), .array~of(p~nls("l.col.parents"), 55), .array~of(p~nls("l.col.status"), 35), .array~of(p~nls("l.col.rules"), 25))
    when self~mode == "KINDS" then return .array~of(.array~of(p~nls("r.col.rule"), 40), .array~of(p~nls("r.col.kind"), 45), .array~of(p~nls("l.col.lineage"), 90), .array~of(p~nls("r.col.language"), 55))
    when self~mode == "DEPENDENCIES" then return .array~of(.array~of(p~nls("r.col.rule"), 40), .array~of(p~nls("l.col.needs"), 70), .array~of(p~nls("l.col.neededBy"), 70), .array~of(p~nls("l.col.plan"), 40))
    when self~mode == "GROUPS" then return .array~of(.array~of(p~nls("l.col.group"), 70), .array~of(p~nls("l.col.rules"), 25), .array~of(p~nls("l.col.members"), 90))
    otherwise return .array~of(.array~of(p~nls("r.col.language"), 70), .array~of(p~nls("l.col.rules"), 25), .array~of(p~nls("l.col.members"), 90))
  end
::method rows
  out = .array~new
  if self~set == .nil then return out
  lib = self~engine~library
  do it over self~items
    select
      when self~mode == "CLASSES" then do
        res = lib~resolveClass(it)
        out~append(.array~of(it~id, oodRulesParents(it), res~status, res~effectiveIds~items))
      end
      when self~mode == "KINDS" then out~append(.array~of(it~id, it~kind, self~lineage(it), it~languageName))
      when self~mode == "DEPENDENCIES" then do
        needs = ""; by = ""
        do x over self~set~deps
          if x[1] == it~id then needs = needs x[2]
          if x[2] == it~id then by = by x[1]
        end
        out~append(.array~of(it~id, needs~strip, by~strip, lib~dependencyPlan(.array~of(it~id))~status))
      end
      when self~mode == "GROUPS" then do
        m = lib~groupRules(it)
        out~append(.array~of(it, m~items, m~makeString("L", " ")))
      end
      otherwise do
        m = self~rulesIn(it)
        out~append(.array~of(it, m~items, m~makeString("L", " ")))
      end
    end
  end
  return out
::method rulesIn private                   -- the rules in a language
  use strict arg lv
  out = .array~new
  do r over self~set~rules; if r~languageName == lv then out~append(r~id); end
  return out
::method lineage                           -- a rule's class and its ancestors up to Rule: EligibilityRule < DecisionRule < Rule
  use strict arg r
  c = self~set~ruleClass(r~kind)
  if c == .nil then return self~plugin~nls("l.noKind", r~kind)
  base = .OodRulesEstate~cls("Rule")
  out = oodRulesKindName(c~id)
  do while c \== base
    up = .nil
    do s over c~superclasses; if s == base | s~isSubclassOf(base) then up = s; end
    if up == .nil then leave
    c = up
    out = out "<" oodRulesKindName(c~id)
  end
  return out

/* ---- the chosen row ---- */
::method detail
  use strict arg n
  p = self~plugin
  if self~why \== "" then return p~nls("r.noEngine", self~why)
  nl = "0a"x
  its = self~items
  if n < 1 | n > its~items then do
    t = p~nls("l.howTo." || self~mode~lower) || nl || nl || p~nls("r.file", self~set~path)
    if self~set~classFiles~items == 0 then t = t || nl || p~nls("l.noClasses")
    do f over self~set~classFiles; t = t || nl || p~nls("l.classesFile", f); end
    do b over self~set~refused; t = t || nl || p~nls("r.refused", b); end
    return t
  end
  it = its[n]
  select
    when self~mode == "CLASSES" then return self~classDetail(it)
    when self~mode == "KINDS" then return self~kindDetail(it)
    when self~mode == "DEPENDENCIES" then return self~planDetail(it)
    when self~mode == "GROUPS" then do
      t = p~nls("l.group", it)
      do id over self~engine~library~groupRules(it)
        t = t || nl || "  " || id || self~alsoIn(id, it)
      end
      return t
    end
    otherwise return self~languageDetail(it)
  end
::method classDetail private               -- the engine's resolution of a class, slot by slot, with every candidate and why
  use strict arg c
  p = self~plugin
  nl = "0a"x
  res = self~engine~library~resolveClass(c)
  ids = res~effectiveIds
  t = p~nls("l.class", c~id, oodRulesParents(c), res~status, ids~items, ids~makeString("L", " "))
  if res~slotNames~items == 0 then t = t || nl || p~nls("l.noSlots")
  do sn over res~slotNames
    sl = res~slot(sn)
    if sl["CODE"] == "OK" then t = t || nl || p~nls("l.slot", sn, sl["SELECTED"])
    else t = t || nl || p~nls("l.slotConflict", sn, sl["CODE"], p~nls("l.code." || sl["CODE"]~lower))
    do cd over sl["CANDIDATES"]
      how = p~nls("l.mandatory")
      if cd["ALLOW_OVERRIDE"] then how = p~nls("l.overridable")
      if cd["DECLARES_OVERRIDE"] then how = how || ", " || p~nls("l.declares")
      t = t || nl || "  " || p~nls("l.candidate", cd["RULE"], cd["OWNER"]~id, cd["STATE"], how)
    end
  end
  lr = self~lastRuns[c]
  if lr \== .nil then do
    t = t || nl || nl || p~nls("l.lastRun", lr[2], lr[1]["STATUS"])
    do o over lr[1]["RESULTS"]
      t = t || nl || "  " || o~ruleId o~status oodRulesValue(o~value)
    end
  end
  return t
::method planDetail private                -- (v0.68) the engine's plan for a rule: its order, or why there is none; its last run
  use strict arg r
  p = self~plugin
  nl = "0a"x
  plan = self~engine~library~dependencyPlan(.array~of(r~id))
  if plan~status == "OK" then t = p~nls("l.plan", r~id, plan~order~makeString("L", " "))
  else do
    t = p~nls("l.planBad", r~id, plan~status, p~nls("l.plan." || plan~status~lower))
    if plan~residual~items > 0 then t = t || nl || p~nls("l.planResidual", plan~residual~makeString("L", " "))
    if plan~missing~items > 0 then t = t || nl || p~nls("l.planMissing", plan~missing~makeString("L", " "))
  end
  lr = self~lastPlans[r~id]
  if lr \== .nil then do
    rep = lr[1]
    t = t || nl || nl || p~nls("l.lastRun", lr[2], rep["STATUS"])
    res = rep["RESULTS"]
    if res \== .nil then do id over rep["ORDER"]
      o = res[id]
      if o == .nil then iterate
      line = "  " || id o~status oodRulesValue(o~value)
      if o~status == "BLOCKED" then line = line p~nls("l.blockedBy", o~trace~makeString("L", " "))
      t = t || nl || line
    end
    dg = rep["DIAGNOSTICS"]
    if dg \== .nil then do id over dg~allIndexes~sort
      t = t || nl || "  " || p~nls("l.diagnostic", id, dg[id])
    end
  end
  return t
::method kindDetail private
  use strict arg r
  p = self~plugin
  nl = "0a"x
  t = p~nls("l.rule", r~id, self~lineage(r), r~languageName)
  slots = ""
  do a over self~set~assocs
    if a[3] == r~id then slots = slots a[1]"."a[2]
  end
  if slots == "" then slots = p~nls("r.none")
  t = t || nl || p~nls("l.ruleSlots", slots~strip)
  gs = ""
  do g over self~set~groups; if g[2] == r~id then gs = gs g[1]; end
  if gs == "" then gs = p~nls("r.none")
  t = t || nl || p~nls("l.ruleGroups", gs~strip)
  return t
::method languageDetail private
  use strict arg lv
  p = self~plugin
  nl = "0a"x
  parse var lv lang "/" ver
  pl = self~engine~plugin(lang, ver)
  if pl == .nil then return p~nls("r.noPlugin", lv, "")
  d = pl~describe
  caps = ""
  if d["CAPABILITIES"]~isA(.array) then caps = d["CAPABILITIES"]~makeString("L", " ")
  t = p~nls("l.language", lv, oodRulesValue(d["IMPLEMENTATION"]), oodRulesValue(d["CONTRACT"]), caps)
  return t || nl || p~nls("l.inLanguage", self~rulesIn(lv)~makeString("L", " "))
::method alsoIn private                     -- the other groups a rule is in, in words
  use strict arg id, but
  out = ""
  do g over self~engine~library~groupPaths
    if g == but then iterate
    if self~engine~library~groupRules(g)~hasItem(id) then out = out g
  end
  if out == "" then return ""
  return " (" || self~plugin~nls("l.alsoIn", out~strip) || ")"

/* ---- the chart ---- */
::method graph
  use strict arg n
  if self~set == .nil then return .nil
  select
    when self~mode == "CLASSES" then return self~classGraph(n)
    when self~mode == "KINDS" then return self~kindGraph(n)
    when self~mode == "GROUPS" then return self~groupGraph(n)
    when self~mode == "DEPENDENCIES" then return self~planGraph(n)
    otherwise return .nil
  end
::method classGraph private                -- every application class and its ancestors (not Object), child to parent
  use strict arg n
  cs = self~set~appClasses
  if cs~items == 0 then return .nil
  g = .OodFlowGraph~new
  g~title = self~plugin~nls("l.mode.classes")
  ids = .table~new
  lib = self~engine~library
  do c over cs
    cg = .OodRulesEstate~cls("RuleClassGraph")~new(c)
    do e over cg~edges
      if e[2] == .Object then iterate
      call oodRulesClassNode g, ids, e[1], lib
      call oodRulesClassNode g, ids, e[2], lib
      g~addEdge(ids[e[1]], ids[e[2]], "")
    end
    call oodRulesClassNode g, ids, c, lib
  end
  do c over ids~allIndexes
    if lib~resolveClass(c)~status \== "OK" then g~node(ids[c])~state = "FAILED"
  end
  if n >= 1 & n <= cs~items then do        -- the chosen class, and what it inherits from
    c = cs[n]
    do a over .OodRulesEstate~cls("RuleClassGraph")~new(c)~nodes
      if ids[a] \== .nil then if g~node(ids[a])~state == "" then g~node(ids[a])~state = "VISITED"
    end
    if g~node(ids[c])~state \== "FAILED" then g~node(ids[c])~state = "CURRENT"
  end
  g~touch
  return g
::method planGraph private                 -- (v0.68) the engine's dependencyGraph: prerequisite to consumer; what cannot be ordered failed
  use strict arg n
  lib = self~engine~library
  dg = lib~dependencyGraph
  if dg["EDGES"]~items == 0 then return .nil
  g = .OodFlowGraph~new
  g~title = self~plugin~nls("l.mode.dependencies")
  do nd over dg["NODES"]; g~addNode("D:" || nd[1], "STEP", nd[3]); end
  do e over dg["EDGES"]; g~addEdge("D:" || e[1], "D:" || e[2], ""); end
  all = lib~dependencyPlan(lib~ruleIds)
  do id over all~residual
    if g~node("D:" || id) \== .nil then g~node("D:" || id)~state = "FAILED"
  end
  if n >= 1 & n <= self~set~rules~items then do
    r = self~set~rules[n]
    plan = lib~dependencyPlan(.array~of(r~id))
    lr = self~lastPlans[r~id]
    do id over plan~order                  -- (its closure: what runs before it; after a run, what did not end OK failed)
      nd = g~node("D:" || id)
      if nd == .nil then iterate
      if nd~state == "" then nd~state = "VISITED"
      if lr \== .nil then if lr[1]["RESULTS"] \== .nil then do
        o = lr[1]["RESULTS"][id]
        if o \== .nil then if o~status \== "OK" then nd~state = "FAILED"
      end
    end
    nd = g~node("D:" || r~id)
    if nd \== .nil then if nd~state \== "FAILED" then nd~state = "CURRENT"
  end
  g~touch
  return g
::method kindGraph private                 -- the rule classes (child to parent) and the rules of each
  use strict arg n
  g = .OodFlowGraph~new
  g~title = self~plugin~nls("l.mode.kinds")
  base = .OodRulesEstate~cls("Rule")
  ids = .table~new
  kinds = .array~new
  do k over "EligibilityRule PricingRule ConstraintRule InferenceRule ObligationRule ProhibitionRule"~makeArray(" ")
    if .OodRulesEstate~has(k) then kinds~append(.OodRulesEstate~cls(k))
  end
  do r over self~set~rules
    c = self~set~ruleClass(r~kind)
    if c \== .nil then if \kinds~hasItem(c) then kinds~append(c)
  end
  do c over kinds
    call oodRulesKindNode g, ids, c
    x = c
    do while x \== base
      up = .nil
      do s over x~superclasses; if s == base | s~isSubclassOf(base) then up = s; end
      if up == .nil then leave
      call oodRulesKindNode g, ids, up
      if g~outOf(g~node(ids[x]))~items == 0 then g~addEdge(ids[x], ids[up], "")
      x = up
    end
  end
  i = 0
  do r over self~set~rules
    i += 1
    c = self~set~ruleClass(r~kind)
    if c == .nil then iterate
    nd = g~addNode("R:" || r~id, "IO", r~id)
    g~addEdge(nd~id, ids[c], "is a")
    if i == n then nd~state = "CURRENT"
  end
  g~touch
  return g
::method groupGraph private                -- the engine's groupGraph
  use strict arg n
  gg = self~engine~library~groupGraph
  if gg["NODES"]~items == 0 then return .nil
  g = .OodFlowGraph~new
  g~title = self~plugin~nls("l.mode.groups")
  do nd over gg["NODES"]
    kind = "STEP"
    if nd[2] == "RULE" then kind = "IO"
    g~addNode(nd[1], kind, nd[3])
  end
  do e over gg["EDGES"]
    g~addEdge(e[1], e[2], "")
  end
  its = self~items
  if n >= 1 & n <= its~items then do
    nd = g~node("GROUP:" || its[n])
    if nd \== .nil then do
      nd~state = "CURRENT"
      do e over g~outOf(nd); e~to~state = "VISITED"; end
    end
  end
  g~touch
  return g
::method graphEvent
  use strict arg event, node, n
  if event \== "CLICK" | node == .nil then return ""
  return self~plugin~nls("l.node", node~text)

/* ---- the buttons ---- */
::method actions                           -- Show, then the mode's own (the studio has six buttons)
  p = self~plugin
  if self~why \== "" then return .array~new
  next = self~nextMode
  a = .array~of(.array~of("show", p~nls("l.act.show", p~nls("l.mode." || next~lower))))
  select
    when self~mode == "CLASSES" then a~appendAll(.array~of(.array~of("classes", p~nls("l.act.classes")), .array~of("associate", p~nls("l.act.associate")), .array~of("run", p~nls("l.act.run"))))
    when self~mode == "KINDS" then a~append(.array~of("kind", p~nls("l.act.kind")))
    when self~mode == "GROUPS" then a~append(.array~of("group", p~nls("l.act.group")))
    when self~mode == "DEPENDENCIES" then a~appendAll(.array~of(.array~of("depend", p~nls("l.act.depend")), .array~of("plan", p~nls("l.act.plan"))))
    otherwise nop
  end
  return a
::method nextMode private
  ms = self~modes
  w = wordPos(self~mode, ms) + 1
  if w > words(ms) then w = 1
  return word(ms, w)
::method inputCue
  return self~plugin~nls("l.cue")
::method act
  use strict arg id, n, input
  p = self~plugin
  if self~why \== "" then return p~nls("r.noEngine", self~why)
  input = input~strip
  select
    when id == "show" then do
      self~mode = self~nextMode
      if self~items~items > 0 then self~chosenRow = 1
      return p~nls("l.showing", p~nls("l.mode." || self~mode~lower), self~items~items)
    end
    when id == "classes" then return self~useClasses(input)
    when id == "associate" then return self~associate(input)
    when id == "group" then return self~group(input)
    when id == "kind" then return self~kind(n, input)
    when id == "run" then return self~runObject(n, input)
    when id == "depend" then return self~depend(input)
    when id == "plan" then return self~runPlan(n, input)
    otherwise return ""
  end
::method useClasses private
  use strict arg f
  p = self~plugin
  if f == "" then return p~nls("l.needClasses")
  if self~set~classFiles~hasItem(f) then return p~nls("l.classesTwice", f)
  why = oodRulesLoad(self~set~classFile(f))
  if \why~isA(.Package) then return p~nls("l.classesRefused", f, why)
  self~set~classFiles~append(f)
  why = self~changedSet
  if why \== "" then return why
  self~mode = "CLASSES"
  return p~nls("l.classesUsed", f, self~set~appClasses~items)
::method associate private                 -- CLASS SLOT RULE [overridable] [overrides]; -CLASS SLOT takes it away
  use strict arg input
  p = self~plugin
  if input~left(1) == "-" then do
    parse var input "-" cn slot .
    do i = 1 to self~set~assocs~items
      a = self~set~assocs[i]
      if a[1]~caselessEquals(cn) & a[2] == slot then do
        self~set~assocs~delete(i)
        why = self~changedSet
        if why \== "" then return why
        return p~nls("l.unassociated", cn, slot)
      end
    end
    return p~nls("l.noAssoc", cn, slot)
  end
  parse var input cn slot rid .
  if rid == "" then return p~nls("l.needAssociate")
  if self~set~appClass(cn) == .nil then return p~nls("l.noClass", cn)
  if self~set~rule(rid) == .nil then return p~nls("l.noRule", rid)
  lib = self~set~library
  nb = self~set~refused~items
  why = self~set~readLine("associate" input)
  if why \== "" then return why
  lib = self~set~library
  a = self~set~assocs~lastItem
  if self~set~refused~items > nb then do
    self~set~assocs~delete(self~set~assocs~last)
    lib = self~set~library                 -- (its refusals as they were)
    return p~nls("l.assocRefused", cn, slot, rid)
  end
  why = self~changedSet
  if why \== "" then return why
  how = p~nls("l.mandatory")
  if a[4] then how = p~nls("l.overridable")
  if a[5] then how = how || ", " || p~nls("l.declares")
  return p~nls("l.associated", rid, cn, slot, how)
::method group private                     -- PATH RULE; -PATH RULE takes it out
  use strict arg input
  p = self~plugin
  if input~left(1) == "-" then do
    parse var input "-" gp rid .
    do i = 1 to self~set~groups~items
      g = self~set~groups[i]
      if g[1] == gp & g[2] == rid then do
        self~set~groups~delete(i)
        why = self~changedSet
        if why \== "" then return why
        return p~nls("l.ungrouped", rid, gp)
      end
    end
    return p~nls("l.notGrouped", rid, gp)
  end
  parse var input gp rid .
  if rid == "" then return p~nls("l.needGroup")
  lib = self~set~library
  nb = self~set~refused~items
  why = self~set~readLine("group" gp rid)
  if why \== "" then return why
  lib = self~set~library
  if self~set~refused~items > nb then do
    self~set~groups~delete(self~set~groups~last)
    lib = self~set~library
    return p~nls("l.groupRefused", gp, rid)
  end
  why = self~changedSet
  if why \== "" then return why
  return p~nls("l.grouped", rid, gp)
::method depend private                    -- (v0.68) CONSUMER PREREQUISITE; -CONSUMER PREREQUISITE takes it away
  use strict arg input
  p = self~plugin
  if input~left(1) == "-" then do
    parse var input "-" cons pre .
    do i = 1 to self~set~deps~items
      x = self~set~deps[i]
      if x[1] == cons & x[2] == pre then do
        self~set~deps~delete(i)
        why = self~changedSet
        if why \== "" then return why
        return p~nls("l.undepended", cons, pre)
      end
    end
    return p~nls("l.noDepend", cons, pre)
  end
  parse var input cons pre .
  if pre == "" then return p~nls("l.needDepend")
  lib = self~set~library
  nb = self~set~refused~items
  self~set~deps~append(.array~of(cons, pre))
  lib = self~set~library
  if self~set~refused~items > nb then do
    self~set~deps~delete(self~set~deps~last)
    lib = self~set~library
    return p~nls("l.dependRefused", cons, pre)
  end
  why = self~changedSet
  if why \== "" then return why
  plan = lib~dependencyPlan(.array~of(cons))
  if plan~status \== "OK" then return p~nls("l.dependedBad", cons, pre, plan~status, p~nls("l.plan." || plan~status~lower))
  return p~nls("l.depended", cons, pre, plan~order~makeString("L", " "))
::method runPlan private                   -- (v0.68) the chosen rule and all it needs, in the engine's order, on the objects typed
  use strict arg n, input
  p = self~plugin
  if n < 1 | n > self~set~rules~items then return p~nls("r.chooseRule")
  r = self~set~rules[n]
  spec = input
  if spec == "" then if self~lastPlans[r~id] \== .nil then spec = self~lastPlans[r~id][2]
  f = .OodRuleFixture~new(spec)
  why = f~check
  if why \== "" then return p~nls("r.badFixture", why)
  signal on syntax name failed
  rep = self~engine~evaluatePlan(.array~of(r~id), f~makeObjects, .local["OOD.RULES.BINDINGS"])
  signal off syntax
  said = f~spec
  if said == "" then said = "-"
  self~lastPlans[r~id] = .array~of(rep, said)
  o = .nil
  if rep["RESULTS"] \== .nil then o = rep["RESULTS"][r~id]
  if o == .nil then return p~nls("l.planNotRun", r~id, rep["STATUS"])
  return p~nls("l.planRan", r~id, rep["STATUS"], o~status, oodRulesValue(o~value), rep["ORDER"]~items)
failed:
  return p~nls("r.runFailed", r~id, condition("O")["MESSAGE"])
::method kind private                      -- a rule's rule class: RULE KIND, or KIND for the rule chosen in Kinds
  use strict arg n, input
  p = self~plugin
  parse var input a b .
  r = .nil; k = ""
  if b \== "" then do; r = self~set~rule(a); k = b; end
  else if self~mode == "KINDS" & n >= 1 & n <= self~set~rules~items then do; r = self~set~rules[n]; k = a; end
  if r == .nil | k == "" then return p~nls("l.needKind")
  if self~set~ruleClass(k) == .nil then return p~nls("r.noKind", k)
  r~kind = oodRulesKindName(k)
  why = self~changedSet
  if why \== "" then return why
  return p~nls("l.kindSet", r~id, self~lineage(r))
::method runObject private                 -- every rule that applies to an object of the chosen class, by the engine
  use strict arg n, input
  p = self~plugin
  if self~mode \== "CLASSES" then return p~nls("l.runClasses")
  cs = self~set~appClasses
  if n < 1 | n > cs~items then return p~nls("l.chooseClass")
  c = cs[n]
  if input \== "" then do                  -- an object a program put in .local
    obj = .local[input]
    if obj == .nil then return p~nls("l.noLocal", input)
    if \obj~isA(c) then return p~nls("l.notA", input, c~id)
    said = ".local[" || input || "]"
  end
  else do
    signal on syntax name noObject
    obj = c~new
    signal off syntax
    said = p~nls("l.aNew", c~id)
  end
  rep = self~engine~evaluateApplicable(obj, .directory~new, .local["OOD.RULES.BINDINGS"])
  self~lastRuns[c] = .array~of(rep, said)
  if rep["STATUS"] == "CONFLICT" then return p~nls("l.ranConflict", said)
  return p~nls("l.ran", said, rep["STATUS"], rep["RESULTS"]~items)
noObject:
  return p~nls("l.cannotMake", c~id, condition("O")["MESSAGE"])

::routine oodRulesParents public            -- a class's superclasses, in words
  use strict arg c
  out = ""
  do s over c~superclasses; out = out s~id; end
  return out~strip
::routine oodRulesClassNode                 -- a class's node on the chart (once)
  use strict arg g, ids, c, lib
  if ids[c] \== .nil then return
  id = "C" || (ids~items + 1)
  ids[c] = id
  n = lib~resolveClass(c)~effectiveIds~items
  g~addNode(id, "STEP", c~id "(" || n || ")")
::routine oodRulesKindNode                  -- a rule class's node (once)
  use strict arg g, ids, c
  if ids[c] \== .nil then return
  id = "K" || (ids~items + 1)
  ids[c] = id
  g~addNode(id, "DECISION", oodRulesKindName(c~id))
