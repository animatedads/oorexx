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

/* RulesSet.cls -- the business rules plugin's model (v0.64; v0.65 the rule
   hierarchies): a rule set file (its vocabulary, its rules, their kinds,
   their classes and groups, and their tests), the engine made from it,
   fixtures for tests and runs, and what the editor knows about a rule's
   language.  Every language fact (tokens, checks, completion, the graph, the
   result) is the rule language plugin's: nothing here parses a rule.

   The engine: ChatGPT's oorexx_business_rules (BusinessRulesEngine, its
   language plugins, RuleBindings, RuleMonitor, RuleTestSuite; from dev6
   the class applicability, rule classes and groups), loaded from the estate
   when first used (.OodRulesEstate~load): the newest version there.
   Inheritance, overrides and conflicts are resolved by the engine
   (RuleLibrary~resolveClass), never here.

   A rule set file (.rules), a line each:
     bind PATH ROOT METHOD [KIND]      the vocabulary: a path a rule may read,
                                       the object it is read from (ROOT, a key
                                       of the objects given) and its getter;
                                       KIND NUMBER (the engine's only kind now)
     rule ID LANGUAGE VERSION FILE [REVISION [KIND]]
                                       a rule: its language plugin, the file
                                       its source is in (beside the set), and
                                       (v0.65) its native rule class: Rule,
                                       EligibilityRule, PricingRule... or one
                                       of the application's (a subclass of Rule)
     classes FILE                      (v0.65) an ooRexx package of the
                                       application's classes, loaded so rules
                                       can be associated with them; the classes
                                       are not changed
     associate CLASS SLOT RULE [overridable] [overrides]
                                       (v0.65) a rule for a class's slot; a
                                       subclass may replace it only when it is
                                       overridable and the subclass's says
                                       overrides (the engine resolves this)
     group PATH RULE                   (v0.65) a rule in an organisational
                                       group (Finance/Credit); in many at once
     depend CONSUMER PREREQUISITE      (v0.68) a rule needs another's result
                                       first (any languages); the consumer
                                       reads it through a binding whose ROOT is
                                       RULE:PREREQUISITE (bind age RULE:age
                                       value); METHOD may be a chain: value,items
     test NAME RULE STATUS VALUE [FIXTURE]
                                       a test: the status and value expected
                                       ("-": none); FIXTURE the objects it is
                                       run on, ROOT:name=value,name=value;ROOT2:...
   "--" starts a comment line.  Values have no blanks.

   Architecture: Tom Dyer.  Business rules engine: ChatGPT.  This plugin:
   Claude (Opus 5.5).                                                         */

::requires "OodPluginViews.cls"
::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
::requires "OodEditGuard.cls"

/* ---- the engine, from the estate ---- */
::class OodRulesEstate public
::constant versions "oorexx_business_rules_v0.1-dev13 oorexx_business_rules_v0.1-dev12 oorexx_business_rules_v0.1-dev11 oorexx_business_rules_v0.1-dev10 oorexx_business_rules_v0.1-dev6 oorexx_business_rules_v0.1-dev3"   -- newest first
::method load class                        -- the engine's packages loaded (once): "" or why not
  expose packages why version
  use strict arg pluginsDir = ""
  if var("PACKAGES") then return ""
  signal on syntax name refused
  f = ""
  do v over self~versions~makeArray(" ") while f == ""
    f = oodRulesFind(pluginsDir, v)
    if f \== "" then version = v
  end
  if f == "" then f = oodEstateUse(pluginsDir, .array~of(self~versions~word(1)), "business_rules.cls")   -- (refused, saying which)
  dir = f~left(f~lastPos("/") - 1)
  packages = .array~new
  do name over .array~of("business_rules.cls", "feel_rules.cls", "feel_expression.cls", "datalog_rules.cls", "rule_tests.cls", "rule_editor_session.cls")
    if SysFileExists(dir"/"name) then packages~append(.context~package~loadPackage(dir"/"name))
  end
  return ""
refused:
  drop packages
  c = condition("O")
  if c["ADDITIONAL"] \== .nil then if c["ADDITIONAL"]~items > 0 then return c["ADDITIONAL"][1]
  return c["MESSAGE"]
::method version class                     -- the engine package loaded ("" none)
  expose version
  if var("VERSION") then return version
  return ""
::method has class                         -- the engine has a class of that name
  expose packages
  use strict arg name
  if \var("PACKAGES") then return .false
  do p over packages; if p~findClass(name) \== .nil then return .true; end
  return .false
::method sessions class                    -- (v0.73) the engine keeps an editor's draft (dev12) and tests it (dev13)
  if \self~has("RuleEditorSession") then return .false
  signal on syntax name none                -- (Class~method: an error when the class has no such method)
  return self~cls("RuleEditorSession")~method("RUNTESTS")~isA(.Method)
none:
  return .false
::method dependencies class                -- (v0.68) the engine plans rule dependencies (dev7)
  if \self~has("RuleDependencyPlan") then return .false
  return self~cls("RuleLibrary")~new~hasMethod("DEPENDSON")
::method hierarchies class                 -- (v0.65) the engine resolves rules on classes, rule classes and groups (dev6)
  if \self~has("RuleClassResolution") then return .false
  return self~cls("RuleLibrary")~new~hasMethod("ASSOCIATE")
::method cls class                         -- a class of the engine, by name
  expose packages
  use strict arg name
  if \var("PACKAGES") then raise syntax 93.900 array("the business rules engine is not loaded")
  do p over packages
    c = p~findClass(name)
    if c \== .nil then return c
  end
  raise syntax 93.900 array("the business rules engine has no class" name)
::method plugins class                     -- the language plugins' classes this engine has
  return .array~of("FeelExpressionPlugin", "FeelDecisionPlugin", "NumericDecisionPlugin", "LiteralDecisionPlugin", "DatalogPlugin", "DatalogRelationPlugin")
::method engine class                      -- a new engine, every language plugin registered
  e = self~cls("BusinessRulesEngine")~new
  do n over self~plugins
    if self~has(n) then e~register(self~cls(n)~new)
  end
  return e
::method shared class                      -- the engine a program run in the studio uses too, with its monitor
  e = .local["OOD.RULES.ENGINE"]
  if e == .nil then do
    e = self~engine
    e~monitor = self~cls("RuleMonitor")~new(200)
    .local["OOD.RULES.ENGINE"] = e
  end
  else if e~monitor == .nil then e~monitor = self~cls("RuleMonitor")~new(200)
  return e

::routine oodRulesFind                     -- an engine version's business_rules.cls, laid out with the plugins or in the estate ("" none)
  use strict arg pluginsDir, v
  if pluginsDir \== "" then if SysFileExists(pluginsDir"/estate/"v"/business_rules.cls") then return oodEstateUse(pluginsDir, .array~of(v), "business_rules.cls")
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if e \== "" then if SysFileExists(e"/"v"/business_rules.cls") then return oodEstateUse(pluginsDir, .array~of(v), "business_rules.cls")
  return ""

/* ---- a rule of the set ---- */
::class OodRuleEntry public
::attribute id
::attribute language                       -- the plugin's language and version: FEEL 1.5-profile2
::attribute version
::attribute file                           -- its source's file, beside the set
::attribute revision
::attribute source                         -- its source as last read or typed
::attribute check                          -- the plugin's RuleDiagnostic for the source (.nil: not checked)
::attribute lastRun                        -- the last RuleResult of Run, or .nil
::attribute lastFixture                    -- the fixture it was run on
::attribute revSource                      -- the source its revision was given for
::attribute kind                           -- (v0.65) its native rule class's name: Rule, EligibilityRule...
::attribute sourced                        -- (v0.65) its source has been read (the set is shared by the views)
::method init
  use strict arg id, language, version, file, revision = 1, kind = "Rule"
  self~id = id; self~language = language~upper; self~version = version; self~file = file
  self~revision = revision; self~source = ""; self~revSource = ""; self~check = .nil; self~lastRun = .nil; self~lastFixture = ""
  self~kind = kind; self~sourced = .false
::method languageName
  return self~language"/"self~version
::method line
  if self~kind == "Rule" then return "rule" self~id self~language self~version self~file self~revision
  return "rule" self~id self~language self~version self~file self~revision self~kind

::class OodRuleTest public
::attribute name
::attribute rule
::attribute status
::attribute value                          -- "-" none
::attribute fixture                        -- "-" none
::attribute outcome                        -- the runner's Directory for it, after Tests
::attribute draft                          -- (v0.73) its Directory from the last Test draft, and the draft's revision
::attribute draftRevision
::method init
  use strict arg name, rule, status, value = "-", fixture = "-"
  self~name = name; self~rule = rule; self~status = status~upper; self~value = value; self~fixture = fixture
  self~outcome = .nil; self~draft = .nil; self~draftRevision = ""
::method expected                          -- the value the runner compares with
  if self~value == "-" then return .nil
  return self~value
::method line
  return "test" self~name self~rule self~status self~value self~fixture

/* ---- the set ---- */
::class OodRuleSet public
::attribute path                           -- its file
::attribute binds get                      -- .array of .array(path, root, method, kind)
::attribute rules get                      -- .array of OodRuleEntry
::attribute tests get                      -- .array of OodRuleTest
::attribute bad get                        -- lines that could not be read: .array of "n: why"
::attribute classFiles get                 -- (v0.65) the application's class packages: .array of files
::attribute assocs get                     -- (v0.65) .array of .array(class name, slot, rule, overridable, overrides)
::attribute groups get                     -- (v0.65) .array of .array(path, rule)
::attribute deps get                       -- (v0.68) .array of .array(consumer, prerequisite): rule dependencies
::attribute refused get                    -- (v0.65) what the engine refused when the library was made: .array of text
::attribute listeners get                  -- (v0.65) views of this set: told setChanged(set)
::method init
  expose binds rules tests bad classFiles assocs groups refused listeners loaded deps
  use strict arg path
  deps = .array~new
  self~path = path
  binds = .array~new; rules = .array~new; tests = .array~new; bad = .array~new
  classFiles = .array~new; assocs = .array~new; groups = .array~new; refused = .array~new; listeners = .array~new
  loaded = .directory~new                  -- class file -> its Package (or the text of why not)
::method shared class                      -- (v0.65) the one set of a file the views share (read the first time)
  expose sets
  use strict arg path
  if \var("SETS") then sets = .directory~new
  if sets~hasIndex(path) then return sets[path]
  s = self~read(path)
  sets[path] = s
  return s
::method forget class                      -- (tests) the shared sets dropped
  expose sets
  sets = .directory~new
::method reload                            -- its file read again into it
  expose binds rules tests bad classFiles assocs groups deps
  binds~empty; rules~empty; tests~empty; bad~empty; classFiles~empty; assocs~empty; groups~empty; deps~empty
  if \SysFileExists(self~path) then return
  n = 0
  do l over .stream~new(self~path)~arrayIn
    n += 1
    why = self~readLine(l)
    if why \== "" then bad~append(n":" why)
  end
  .stream~new(self~path)~close
::method tell                              -- its views told it changed (by: the one that changed it, not told)
  expose listeners
  use strict arg by = .nil
  do l over listeners~copy; if l \== by then call oodRulesTell l, self; end
::method listen                            -- a view hears its changes
  expose listeners
  use strict arg v
  if \listeners~hasItem(v) then listeners~append(v)
::method unlisten
  expose listeners
  use strict arg v
  i = listeners~index(v)
  if i \== .nil then listeners~delete(i)
::method source                            -- the sources not read yet: from the project's document of that file, else the file
  use strict arg project = .nil
  do r over self~rules
    if r~sourced then iterate
    d = .nil
    if project \== .nil then do x over project~docs
      if project~fileOf(x~file) == self~sourceFile(r) then d = x
    end
    if d \== .nil then r~source = d~text
    else r~source = self~readSource(r)
    r~revSource = r~source; r~sourced = .true
  end
::method apply                             -- the engine given its rules (with their classes and groups) and .local its vocabulary
  use strict arg engine
  b = self~bindings
  .local["OOD.RULES.BINDINGS"] = b
  engine~library = self~library
  return b
::method read class                        -- the set in a file (a new, empty one when it is not there)
  use strict arg path
  s = self~new(path)
  s~reload
  return s
::method readLine                          -- one line taken in: "" or why not
  use strict arg l
  w = l~strip
  if w == "" | w~left(2) == "--" then return ""
  parse var w kind rest
  kind = kind~lower
  select
    when kind == "bind" then do
      parse var rest p r m k .
      if m == "" then return "bind needs PATH ROOT METHOD"
      if k == "" then k = "NUMBER"
      self~binds~append(.array~of(p, oodRulesRoot(r), m, k~upper))
    end
    when kind == "depend" then do
      parse var rest cons pre .
      if pre == "" then return "depend needs CONSUMER PREREQUISITE"
      self~deps~append(.array~of(cons, pre))
    end
    when kind == "rule" then do
      parse var rest id lang ver file rev kd .
      if file == "" then return "rule needs ID LANGUAGE VERSION FILE"
      if rev == "" | \rev~datatype("W") then rev = 1
      if kd == "" then kd = "Rule"
      if self~rule(id) \== .nil then return "rule" id "twice"
      self~rules~append(.OodRuleEntry~new(id, lang, ver, file, rev, kd))
    end
    when kind == "classes" then do
      parse var rest f .
      if f == "" then return "classes needs FILE"
      if \self~classFiles~hasItem(f) then self~classFiles~append(f)
    end
    when kind == "associate" then do
      parse var rest cn slot rid flags
      if rid == "" then return "associate needs CLASS SLOT RULE"
      flags = flags~lower
      if flags~words \= (wordPos("overridable", flags) > 0) + (wordPos("overrides", flags) > 0) then return "associate's flags are overridable and overrides:" flags
      self~assocs~append(.array~of(cn, slot, rid, wordPos("overridable", flags) > 0, wordPos("overrides", flags) > 0))
    end
    when kind == "group" then do
      parse var rest gp rid .
      if rid == "" then return "group needs PATH RULE"
      self~groups~append(.array~of(gp, rid))
    end
    when kind == "test" then do
      parse var rest name rule status value fixture .
      if status == "" then return "test needs NAME RULE STATUS"
      if value == "" then value = "-"
      if fixture == "" then fixture = "-"
      self~tests~append(.OodRuleTest~new(name, rule, status, value, fixture))
    end
    otherwise return "not bind, rule, test, classes, associate, group or depend:" kind
  end
  return ""
::method text                              -- the file's lines
  out = .array~of("-- business rules (ooDialog Designer, the rules plugin): bind, rule and test lines")
  do b over self~binds; out~append("bind" b[1] b[2] b[3] b[4]); end
  do f over self~classFiles; out~append("classes" f); end
  do r over self~rules; out~append(r~line); end
  do a over self~assocs
    l = "associate" a[1] a[2] a[3]
    if a[4] then l = l "overridable"
    if a[5] then l = l "overrides"
    out~append(l)
  end
  do g over self~groups; out~append("group" g[1] g[2]); end
  do x over self~deps; out~append("depend" x[1] x[2]); end
  do t over self~tests; out~append(t~line); end
  return out
::method save                              -- the file written: "" or why not
  signal on notready name refused
  signal on syntax name refused
  call SysFileDelete self~path
  o = .stream~new(self~path)
  if o~open("WRITE REPLACE") \== "READY:" then return "cannot write" self~path
  do l over self~text; o~lineOut(l); end
  o~close
  return ""
refused:
  return "cannot write" self~path
::method folder
  p = self~path
  return p~left(max(0, p~lastPos("/") - 1))
::method rule                              -- by id, or .nil
  use strict arg id
  do r over self~rules; if r~id~caselessEquals(id) then return r; end
  return .nil
::method indexOf                           -- a rule's row (0: none)
  use strict arg id
  do i = 1 to self~rules~items; if self~rules[i]~id~caselessEquals(id) then return i; end
  return 0
::method testsOf                           -- a rule's tests
  use strict arg id
  out = .array~new
  do t over self~tests; if t~rule~caselessEquals(id) then out~append(t); end
  return out
::method bindings                          -- the engine's RuleBindings for the vocabulary; refused lines in why
  use strict arg why = (.array~new)
  b = .OodRulesEstate~cls("RuleBindings")~new
  do d over self~binds
    if d[3]~pos(",") > 0 then do           -- (v0.68) a chain of getters: value,items (the engine's declarePath, dev7)
      ok = .false
      if b~hasMethod("DECLAREPATH") then ok = b~declarePath(d[1], d[2], d[3]~makeArray(","), d[4])
    end
    else ok = b~declare(d[1], d[2], d[3], d[4])
    if \ok then why~append("bind" d[1]": refused by the engine (kind" d[4]")")
  end
  return b
::method sourceFile                        -- a rule's source file, as a path
  use strict arg r
  f = r~file
  if f~left(1) == "/" | f~pos(":") = 2 then return f
  return self~folder"/"f
::method readSource                        -- a rule's source from its file ("" when there is none)
  use strict arg r
  p = self~sourceFile(r)
  if \SysFileExists(p) then return ""
  s = .stream~new(p)
  t = s~charIn(1, s~chars)
  s~close
  return t~strip("T", "0a"x)~strip("T", "0d"x)
::method writeSource                       -- a rule's source written to its file: "" or why not
  use strict arg r, text
  p = self~sourceFile(r)
  signal on notready name refused
  call SysFileDelete p
  o = .stream~new(p)
  if o~open("WRITE REPLACE") \== "READY:" then return "cannot write" p
  o~charOut(text || "0a"x)
  o~close
  return ""
refused:
  return "cannot write" p
::method library                           -- the engine's RuleLibrary of the rules as they are now; what it refused in refused
  expose refused
  refused~empty
  lib = .OodRulesEstate~cls("RuleLibrary")~new
  do r over self~rules
    rc = self~ruleClass(r~kind)
    if rc == .nil then do
      refused~append("rule" r~id": no rule class" r~kind "(a subclass of Rule); made a Rule")
      rc = .OodRulesEstate~cls("Rule")
    end
    lib~add(rc~new(r~id, r~language, r~version, r~source, r~revision))
  end
  if self~deps~items > 0 then do            -- (v0.68) rule dependencies (the engine's dev7)
    if \lib~hasMethod("DEPENDSON") then refused~append("this engine (" || .OodRulesEstate~version || ") has no rule dependencies: dev7 or later has")
    else do x over self~deps
      if \lib~dependsOn(x[1], x[2]) then refused~append("depend" x[1] x[2]": refused by the engine (an unknown rule, itself, or twice)")
    end
  end
  if \.OodRulesEstate~hierarchies then do
    if self~assocs~items + self~groups~items > 0 then refused~append("this engine (" || .OodRulesEstate~version || ") has no classes or groups: dev6 or later has")
    return lib
  end
  do a over self~assocs
    c = self~appClass(a[1])
    if c == .nil then do; refused~append("associate" a[1] a[2]": no class" a[1] "in the classes files"); iterate; end
    if \lib~associate(c, a[2], a[3], a[4], a[5]) then refused~append("associate" a[1] a[2] a[3]": refused by the engine (an unknown rule, or that slot twice)")
  end
  do g over self~groups
    if \lib~addToGroup(g[1], g[2]) then refused~append("group" g[1] g[2]": refused by the engine (an unknown rule, a bad path, or twice)")
  end
  return lib
/* ---- (v0.65) the application's classes, loaded, never changed ---- */
::method classFile                         -- a classes file, as a path
  use strict arg f
  if f~left(1) == "/" | f~pos(":") = 2 then return f
  return self~folder"/"f
::method packages                          -- the class files' packages, loaded once (one that cannot be is said in refused)
  expose loaded refused
  out = .array~new
  do f over self~classFiles
    if \loaded~hasIndex(f) then loaded[f] = oodRulesLoad(self~classFile(f))
    p = loaded[f]
    if p~isA(.Package) then out~append(p)
    else if \refused~hasItem("classes" f":" p) then refused~append("classes" f":" p)
  end
  return out
::method appClass                          -- an application class by name, or .nil
  use strict arg name
  do p over self~packages
    c = p~findClass(name)
    if c \== .nil then return c
  end
  return .nil
::method appClasses                        -- the application's own classes (defined in its class files), by name
  out = .array~new
  seen = .set~new
  do p over self~packages
    do c over p~classes~allItems
      if seen~hasIndex(c) then iterate
      seen~put(c); out~append(c)
    end
  end
  return out~sortWith(.OodRulesClassOrder~new)
::method ruleClass                         -- a rule class by name: the engine's, else the application's (a subclass of Rule); .nil
  use strict arg name
  base = .OodRulesEstate~cls("Rule")
  if name~caselessEquals("Rule") then return base
  c = .nil
  if .OodRulesEstate~has(name) then c = .OodRulesEstate~cls(name)
  else c = self~appClass(name)
  if c == .nil then return .nil
  if \c~isSubclassOf(base) then return .nil
  return c

/* ---- fixtures: the objects a test or a run is given ---- */
/* OodRuleFixture: ROOT:name=value,name=value;ROOT2:name=value.  Each run
   makes fresh objects (the test runner's contract): each a getter a name. */
::class OodRuleFixture public
::attribute spec get
::method init
  expose spec
  use strict arg spec
  if spec == "-" then spec = ""
::method check                             -- "" or why the spec cannot be read
  expose spec
  do part over spec~makeArray(";")
    if part~strip == "" then iterate
    parse var part root ":" pairs
    if root~strip == "" | part~pos(":") = 0 then return "an object needs ROOT:name=value, not" part~strip
    do pv over pairs~makeArray(",")
      if pv~strip == "" then iterate
      parse var pv n "=" v
      if n~strip == "" | pv~pos("=") = 0 then return "not name=value:" pv
      if \n~strip~datatype("S") then return "not a method name:" n
    end
  end
  return ""
::method makeObjects                       -- a Directory: ROOT -> an object with a getter for each name
  expose spec
  objects = .directory~new
  do part over spec~makeArray(";")
    if part~strip == "" then iterate
    parse var part root ":" pairs
    o = .OodRuleObject~new
    do pv over pairs~makeArray(",")
      if pv~strip == "" then iterate
      parse var pv n "=" v
      o~define(n~strip, v~strip)
    end
    objects[root~strip~upper] = o
  end
  return objects
::method string
  expose spec
  return spec

::class OodRuleObject public
::method define                            -- a getter answering a value
  use strict arg name, value
  self~setMethod(name, "return" "'"value~changeStr("'", "''")"'", "OBJECT")

/* ---- the editor: a rule's language for OodRichEdit, from its plugin ---- */
/* OodRulesKit: what the documentation editor is given for a rule's source
   (the studio's OodProjectDoc~kit): its language, completion and check.
   bindings: the set's RuleBindings, renewed when the vocabulary changes. */
::class OodRulesKit public
::attribute plugin
::attribute language get
::attribute provider get
::attribute guard get
::method init
  expose language provider guard bindings session
  use strict arg plugin, bindings
  self~plugin = plugin
  session = .nil
  language = .OodRulesLanguage~new(self)
  provider = .OodRulesCompletion~new(self)
  guard = .OodRulesGuard~new(self)
::method bindings                          -- the vocabulary its rules are checked against
  expose bindings
  return bindings
::method "BINDINGS="                       -- (v0.73) a new vocabulary: the engine's session is made again with it
  expose bindings session
  use strict arg b
  bindings = b
  session = .nil
::method session                           -- (v0.73) the engine's RuleEditorSession of this rule's draft, or .nil (an engine before dev12)
  expose bindings session
  if session \== .nil then return session
  if \.OodRulesEstate~sessions then return .nil
  session = .OodRulesEstate~cls("RuleEditorSession")~new(self~plugin, bindings, "")
  return session
::method sync                              -- (v0.73) the session's draft made the editor's text: OK, UNCHANGED, SOURCE_LIMIT... ("" no session)
  use strict arg text
  se = self~session
  if se == .nil then return ""
  old = se~source
  if old == text then return "UNCHANGED"
  a = 1                                    -- the changed span: what is the same at both ends is kept
  m = min(old~length, text~length)
  do while a <= m
    if old~subchar(a) \== text~subchar(a) then leave
    a += 1
  end
  z = 0
  do while z < m - a + 1
    if old~subchar(old~length - z) \== text~subchar(text~length - z) then leave
    z += 1
  end
  return se~edit(se~revision, a, old~length - z - a + 1, text~substr(a, text~length - z - a + 1))
::method inspect                           -- (v0.73) the text checked: an OodRuleCheck, from the engine's session when it has one
  use strict arg text
  said = self~sync(text)
  if said == "SOURCE_LIMIT" then return .OodRuleCheck~tooLong(text)
  se = self~session
  if se \== .nil then return .OodRuleCheck~new(se~inspect)
  return .OodRuleCheck~validated(self~plugin, text, self~bindings)
::method completion                        -- (v0.73) the candidates at a caret: the session's (LABEL INSERT KIND), or .nil
  use strict arg text, caret
  if self~sync(text) == "SOURCE_LIMIT" then return .nil
  se = self~session
  if se \== .nil then return se~completion(caret)
  signal on syntax name none
  c = self~plugin~complete(text, caret, self~bindings)
  if c == .nil then return .nil
  if c["CANDIDATES"] \== .nil then return c
  cands = .array~new                       -- (an engine before dev12: its ITEMS, as the session gives them)
  do i over c["ITEMS"]
    d = .directory~new; d["LABEL"] = i; d["INSERT"] = i; d["KIND"] = "TOKEN"
    if i~left(1) == "<" then do; d["INSERT"] = .nil; d["KIND"] = "PLACEHOLDER"; end
    cands~append(d)
  end
  c["CANDIDATES"] = cands
  return c
none:
  return .nil
::method keywords                          -- the plugin's keywords
  signal on syntax name none
  k = self~plugin~describe["KEYWORDS"]
  if k~isA(.array) then return k
none:
  return .array~new
::method paths
  signal on syntax name none
  return self~bindings~paths
none:
  return .array~new

/* OodRuleCheck (v0.73): a rule's check as the engine's editor session
   inspects it (STATUS CODE START LENGTH EXPECTED GRAPH REVISION); with an
   engine before dev12, the plugin's validation, in the same shape. */
::class OodRuleCheck public
::attribute status
::attribute code
::attribute start
::attribute length
::attribute expected
::attribute graph                          -- the plugin's graph of a valid draft, or .nil
::attribute revision                       -- the session's draft revision ("" no session)
::method init
  use strict arg d
  self~status = d["STATUS"]; self~code = d["CODE"]; self~start = d["START"]; self~length = d["LENGTH"]
  self~expected = d["EXPECTED"]; self~graph = d["GRAPH"]; self~revision = d["REVISION"]
  if self~expected == .nil then self~expected = .array~new
::method validated class                   -- the plugin's own validation (no session)
  use strict arg plugin, text, bindings
  d = .directory~new; d["REVISION"] = ""; d["GRAPH"] = .nil; d["EXPECTED"] = .array~new
  d["STATUS"] = "PLUGIN_ERROR"; d["CODE"] = "PLUGIN_FAILURE"; d["START"] = 1; d["LENGTH"] = 0
  signal on syntax name failed
  v = plugin~validate(text, bindings)
  d["STATUS"] = v~status; d["CODE"] = v~code; d["START"] = v~start; d["LENGTH"] = v~length; d["EXPECTED"] = v~expected
  if v~status == "VALID" then d["GRAPH"] = plugin~graph(v)
failed:
  return self~new(d)
::method tooLong class                     -- longer than a session takes (8192)
  use strict arg text
  d = .directory~new; d["REVISION"] = ""; d["GRAPH"] = .nil; d["EXPECTED"] = .array~new
  d["STATUS"] = "INVALID"; d["CODE"] = "SOURCE_LIMIT"; d["START"] = 8193; d["LENGTH"] = max(1, text~length - 8192)
  return self~new(d)

/* OodRulesLanguage: a line's runs from the plugin's own tokens (lex); a
   plugin without lex: words, keywords and numbers.  A word that is a path
   of the vocabulary is drawn "directive", a keyword "keyword". */
::class OodRulesLanguage public subclass OodLanguage
::attribute kit
::method init
  use strict arg kit
  self~kit = kit
::method name
  return "rules"
::method keywords
  return self~kit~keywords
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_."
::method tokens
  use strict arg text, stateIn = ""
  runs = .array~new
  p = self~kit~plugin
  if p~hasMethod("LEX") then toks = oodRulesLex(p, text)
  else toks = oodRulesWords(text)
  keys = .set~new
  do k over self~kit~keywords; keys~put(k~lower); end
  paths = .set~new
  do k over self~kit~paths; paths~put(k); end
  do t over toks
    kind = t[1]
    w = t[2]
    style = "text"
    select
      when kind == "STRING" | kind == "OPEN_STRING" | kind == "BAD_STRING" then style = "string"
      when kind == "OPERATOR" then style = "operator"
      when keys~hasIndex(w~lower) then style = "keyword"
      when paths~hasIndex(w) then style = "directive"
      when w~datatype("N") then style = "number"
      otherwise nop
    end
    if style \== "text" then runs~append(.array~of(t[3], t[4], style))
  end
  return .array~of(runs, "")

/* OodRulesGuard: the plugin's check on the whole source, as it is typed: an
   INVALID source marked where the plugin says (red), an INCOMPLETE one where
   it stops (a note), with what the plugin expects there. */
::class OodRulesGuard public subclass OodGuard
::attribute kit
::method init
  use strict arg kit
  self~kit = kit
::method id
  return "rules"
::method stages
  return "TYPE"
::method check
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  signal on syntax name failed
  v = self~kit~inspect(text)               -- (v0.73) the engine's session
  if v~status == "VALID" then return out
  sev = "BLOCK"
  if v~status == "INCOMPLETE" then sev = "INFO"
  at = v~start; len = v~length
  if \at~datatype("W") then at = 1
  if \len~datatype("W") then len = 0
  at = max(1, min(at, text~length + 1))
  len = max(1, min(len, text~length + 1 - at))
  out~append(.OodFinding~new(at, len, sev, v~code, oodRulesSaid(v), "", self~id))
  return out
failed:
  out~append(.OodFinding~new(1, max(1, text~length), "BLOCK", "PLUGIN_FAILURE", "the language plugin failed on this source", "", self~id))
  return out

/* OodRulesCompletion: the plugin's completion at the caret: its candidates,
   each replacing its span; placeholders (<number>) are not inserted. */
::class OodRulesCompletion public subclass OodAssistProvider
::attribute kit
::method init
  use strict arg kit
  self~kit = kit
::method id
  return "rules"
::method minPrefix
  return 1
::method propose
  use strict arg request
  out = .array~new
  signal on syntax name failed
  c = self~kit~completion(request~text, request~caret)   -- (v0.73) the engine's session: LABEL INSERT KIND
  if c == .nil then return out
  a = c["START"]; b = a + c["LENGTH"]
  cands = c["CANDIDATES"]
  do d over cands
    if d["INSERT"] == .nil then iterate
    kind = "KEYWORD"
    if self~kit~paths~hasItem(d["INSERT"]) then kind = "VARIABLE"
    out~append(.OodProposal~new(d["INSERT"], a, b, d["LABEL"], self~id, kind, d["KIND"]~string~lower))
  end
  return out
failed:
  return out

::routine oodRulesValue public              -- a result's value in words
  use strict arg v
  if v == .nil then return "-"
  if v~isA(.array) then do                 -- (v0.68) a relation (Datalog's answers): how many, and the first few
    out = v~items "answer(s)"
    do i = 1 to min(v~items, 3)
      a = v[i]
      if a~isA(.directory) then do
        t = ""
        do k over a~allIndexes~sort; t = t k"="a[k]; end
        out = out || "; " || t~strip
      end
      else out = out || ";" a~string
    end
    if v~items > 3 then out = out || "; ..."
    return out
  end
  return v~string
::routine oodRulesRoot public               -- a binding's root: upper case, but a rule's result (RULE:id) keeps the rule's id as it is
  use strict arg r
  if r~left(5)~upper == "RULE:" then return "RULE:" || r~substr(6)
  return r~upper
::routine oodRulesKindName public          -- a rule class's name as the engine spells it (an application's as typed)
  use strict arg typed
  do k over "Rule DecisionRule EligibilityRule PricingRule ConstraintRule InferenceRule ObligationRule ProhibitionRule"~makeArray(" ")
    if k~caselessEquals(typed) then return k
  end
  return typed
::routine oodRulesSetPath public           -- the rule set's file for a view's context
  use strict arg c
  f = .local["OOD.RULES.FILE"]
  if f \== .nil then return f
  pr = .nil
  if c \== .nil then pr = c~project
  if pr \== .nil then if pr~path \== "" then return pr~folder"/"pr~name".rules"
  if c \== .nil then return c~runFolder"/rules.rules"
  return "rules.rules"
::routine oodRulesLoad public               -- (v0.65) a classes file's package, or why it cannot be loaded
  use strict arg f
  if \SysFileExists(f) then return "not there"
  signal on syntax name refused
  return .context~package~loadPackage(f)
refused:
  return condition("O")["MESSAGE"]
::routine oodRulesTell
  use strict arg l, set
  signal on syntax name failed
  l~setChanged(set)
failed:
  return
::class OodRulesClassOrder                 -- classes by name
::method compare
  use strict arg a, b
  return a~id~caselessCompareTo(b~id)

::routine oodRulesLex                       -- the plugin's tokens of a line: [kind, text, start, length]
  use strict arg p, text
  signal on syntax name failed
  return p~lex(text)
failed:
  return oodRulesWords(text)
::routine oodRulesWords                     -- words of a line, for a plugin without lex
  use strict arg text
  out = .array~new
  i = 1
  do forever
    s = text~verify(" " || "09"x, "N", i)
    if s = 0 then leave
    e = text~verify(" " || "09"x, "M", s)
    if e = 0 then e = text~length + 1
    out~append(.array~of("WORD", text~substr(s, e - s), s, e - s))
    i = e
  end
  return out
::routine oodRulesSaid public               -- a diagnostic in words
  use strict arg v
  said = v~status v~code
  ex = v~expected
  if ex~isA(.array) then if ex~items > 0 then said = said"; expected:" ex~makeString("L", " ")
  return said
