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

/* OodPlugins.cls -- optional extras for the ooDialog Designer and the ooRexx
   Object Editor: plugins, none of them loaded until it is switched on.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   A plugin is an ooRexx class, a subclass of OodPlugin, in its own files.
   plugins/index.txt lists the plugins there are:

     plugin bostoncrab
       class = BostonCrabPlugin
       main = bostoncrab/BostonCrabPlugin.cls
       files = bostoncrab/BostonCrabPlugin.cls bostoncrab/PitfallChecker.cls
       provides = diagnose fix
       title.en = Boston Crab: ooRexx pitfalls
       title.de = Boston Crab: ooRexx-Fallen
       summary.en = ...

   The host reads the index, and on enable(id) reads the plugin's files (from
   a folder, or over http(s) in the browser, where it writes them to
   /home/rexx/plugins/ first), loads the main file and makes the plugin.
   What a plugin can do, by the words in "provides":
     diagnose   diagnose(lines, context) -> an array of OodFinding
     fix        fix(lines, fixId) -> the lines fixed
     assist     (code assistance; see its plugin)
     scm        (source control; see its plugin)
   A plugin's settings (settingLines, setSetting) are shown by the page; a
   setting of kind "secret" is never kept by the plugin or the page: it goes
   to the host's secret store (OodSecrets), which the plugin asks by name.
   A plugin's texts are its own ::RESOURCE strings.<language>, read by OodNls,
   in the designer's language. */

::requires "OodNls.cls"

::class OodPlugin public inherit OodNls
::method module_version class
  return "0.8.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.8.0"
::method module_lastChanged
  return "2026-11-15"

-- .true where no program can be started: a browser (v0.81).  Its plugins may have come over
-- http, or as files; ooRexx in WebAssembly under Node has the computer's shell, in a browser none.
::method inBrowser unguarded
  if self~host~isA(.OodPluginHost) then if self~host~base~left(4)~caselessEquals("http") then return .true
  return oodOnWasm() & \SysFileExists("/bin/sh")

::attribute id get
::attribute host
::attribute settings get

::method init
  expose id settings
  use strict arg id
  settings = .directory~new

-- the plugin's own string tables: a subclass answers its package's
::method resources
  return .resources

::method language
  use strict arg lang = ""
  return self~nlsUse(lang, "en", self~resources)

-- what it does: words of diagnose fix assist scm
::method provides
  return ""

-- its settings, one per line: key TAB kind (text, secret, choice:a|b) TAB label
::method settingLines
  return ""

::method setSetting
  expose settings
  use strict arg key, value
  settings[key~upper] = value
  return value

::method setting
  expose settings
  use strict arg key, default = ""
  v = settings[key~upper]
  if v == .nil then return default
  return v

::method diagnose
  use strict arg lines, context = ""
  return .array~new

::method fix
  use strict arg lines, fixId
  return lines


/* One thing a plugin found: where, what, and the fix it offers ("" for none). */
::class OodFinding public
::attribute plugin
::attribute rule
::attribute line
::attribute column
::attribute severity       -- error, warning, note
::attribute message
::attribute fixId
::method init
  expose plugin rule line column severity message fixId
  use strict arg plugin, rule, line, column, severity, message, fixId = ""
::method asLine
  expose plugin rule line column severity message fixId
  return plugin || "09"x || rule || "09"x || line || "09"x || column || "09"x || severity || "09"x || fixId || "09"x || message
::method module_version class
  return "0.8.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.8.0"
::method module_lastChanged
  return "2026-11-15"


/* The secrets plugins may ask for by name (an API key, a token).  They are
   held in this session's memory only: never written to a file, never sent to
   the page again.  OodSecrets is the session provider for the estate's Secret
   Broker (oorexx_secret_broker): acquire(reference) answers the value to a
   trusted consumer; a server-brokered provider sits behind the same names. */
::class OodSecrets public
::attribute provider class           -- the provider used: this class's own, or another
::method module_version class
  return "0.8.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.8.0"
::method module_lastChanged
  return "2026-11-15"
::method init
  expose values
  values = .directory~new
::method put
  expose values
  use strict arg reference, value
  if value == "" then values~remove(reference~upper)
  else values[reference~upper] = value
  return 0
::method has
  expose values
  use strict arg reference
  return values~hasIndex(reference~upper)
::method acquire
  expose values
  use strict arg reference
  v = values[reference~upper]
  if v == .nil then call oodRefuse oodT("plug.err.noSecret", reference)
  return v
-- what the page may see: the names set, never the values
::method referenceLines
  expose values
  return values~allIndexes~sort~makeString("L", "0a"x)


::class OodPluginHost public
::method module_version class
  return "0.8.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.8.0"
::method module_lastChanged
  return "2026-11-15"

::attribute base get
::attribute secrets get
::attribute lang

-- base: the folder or the http(s) address plugins/index.txt is in
::method init
  expose base catalogue order loaded secrets lang
  use strict arg base, lang = "en"
  base = base~strip("T", "/")
  catalogue = .directory~new
  order = .array~new
  loaded = .directory~new
  secrets = .OodSecrets~new
  self~readIndex
  return

::method folder                            -- the folder this session reads the plugins' files from (the page writes them to /home/rexx/plugins)
  expose base
  if base~left(4)~caselessEquals("http") then return "/home/rexx/plugins"
  return base
::method readIndex
  expose catalogue order
  cur = .nil
  do l over self~readText("index.txt")~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    s = l~strip
    if s == "" | s~left(2) == "--" then iterate
    if s~word(1) == "plugin" then do
      cur = .directory~new
      cur["ID"] = s~word(2)
      catalogue[s~word(2)~upper] = cur
      order~append(s~word(2))
      iterate
    end
    if cur == .nil then iterate
    parse var s key "=" value
    cur[key~strip~upper] = value~strip
  end
  return

-- a file of the plugins' folder, as text
::method readText
  expose base
  use strict arg rel
  where = base"/"rel
  if where~left(5)~caselessEquals("http:") | where~left(6)~caselessEquals("https:") then do
    if \.local~hasIndex("OODFETCHLOADED") then do      -- the browser's fetch, only when needed
      call loadFetch
      .local~oodFetchLoaded = .true
    end
    address fetch "TIMEOUT 30"
    address fetch "GET" where "INTO body"
    if rc \= 0 then call oodRefuse oodT("plug.err.read", where, rc)
    return body
  end
  s = .stream~new(where)
  if s~query("exists") == "" then call oodRefuse oodT("plug.err.read", where, "-")
  s~open("read")
  t = s~charIn(1, s~chars)
  s~close
  return t

-- each plugin: id TAB title TAB summary TAB provides TAB enabled
::method catalogueLines
  expose catalogue order loaded lang
  out = .array~new
  do id over order
    e = catalogue[id~upper]
    on = 0
    if loaded~hasIndex(id~upper) then on = 1
    out~append(id || "09"x || self~about(e, "TITLE") || "09"x || self~about(e, "SUMMARY") || "09"x || oodAt2(e, "PROVIDES") || "09"x || on)
  end
  return out~makeString("L", "0a"x)

-- title.<lang> or title.en
::method about
  expose lang
  use strict arg e, what
  v = e[what"."lang~left(2)~upper]
  if v == .nil then v = e[what".EN"]
  if v == .nil then v = ""
  return v

::method enable
  expose catalogue loaded base lang
  use strict arg id
  e = catalogue[id~upper]
  if e == .nil then call oodRefuse oodT("plug.err.none", id)
  if loaded~hasIndex(id~upper) then return loaded[id~upper]
  main = oodAt2(e, "MAIN")
  files = oodAt2(e, "FILES")
  if files == "" then files = main
  -- files = @list.txt: the files are listed in that file, one a line
  if files~left(1) == "@" then do
    list = ""
    do l over self~readText(files~substr(2))~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
      if l~strip \== "" then list = list l~strip
    end
    files = list~strip
  end
  if base~left(4)~caselessEquals("http") then do
    -- over http(s): its files written beside each other, then loaded
    local = "/home/rexx/plugins"
    do f over files~space~makeArray(" ")
      text = self~readText(f)
      call writeFile local"/"f, text
    end
    path = local"/"main
  end
  else path = base"/"main
  signal on syntax name notLoaded
  pkg = .context~package~loadPackage(path)
  signal off syntax
  cls = pkg~findClass(oodAt2(e, "CLASS"))
  if cls == .nil then call oodRefuse oodT("plug.err.class", oodAt2(e, "CLASS"), main)
  p = cls~new(id)
  p~host = self
  p~language(lang)
  loaded[id~upper] = p
  return p
notLoaded:                                -- (v0.80) a folder missing from REXX_PATH is named; before, only the file not found was
  why = condition("O")
  missing = self~missingPaths(oodAt2(e, "PATHS"))
  if missing == "" then raise propagate
  text = why~message
  if text == .nil then text = why~errorText
  call oodRefuse oodT("plug.err.paths", id, text, missing)

-- the folders a plugin needs (index.txt: paths) that REXX_PATH did not have when ooRexx started
::method missingPaths private
  expose base
  use strict arg paths
  has = .File~pathSeparator || value("REXX_PATH", , "ENVIRONMENT") || .File~pathSeparator
  out = ""
  do p over paths~space~makeArray(" ")
    if has~pos(p || .File~pathSeparator) = 0 then out = out base"/"p
  end
  return out~strip

::method disable
  expose loaded
  use strict arg id
  loaded~remove(id~upper)
  return 0

::method plugin
  expose loaded
  use strict arg id
  p = loaded[id~upper]
  if p == .nil then call oodRefuse oodT("plug.err.off", id)
  return p

-- the enabled plugins, in the index's order
::method enabledIds
  expose order loaded
  out = .array~new
  do id over order
    if loaded~hasIndex(id~upper) then out~append(id)
  end
  return out~makeString("L", " ")

::method setLanguage
  expose loaded lang
  use strict arg l
  lang = l
  do p over loaded~allItems
    p~language(l)
  end
  return 0

-- every enabled plugin's findings for the text, one line each (OodFinding~asLine),
-- by line then column
::method diagnose
  expose order loaded
  use strict arg text, context = ""
  lines = text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  all = .array~new
  do id over order
    p = loaded[id~upper]
    if p == .nil then iterate
    if p~provides~wordpos("diagnose") = 0 then iterate
    do f over p~diagnose(lines, context)
      all~append(f)
    end
  end
  return self~findingLines(all)

::method findingLines
  use strict arg all
  out = .array~new
  do f over all~sortWith(.OodFindingOrder~new)
    out~append(f~asLine)
  end
  return out~makeString("L", "0a"x)

-- a proposal from an assist plugin: lines "STATUS ok|refused|failed", "MODEL m",
-- "COST c", "NOTE text" (any number), then a line "CODE" and the code.
-- kind: BODY (a method body) or DOC (an ooRexxDoc comment for a member)
::method assist
  use strict arg id, task, code, context = "", kind = "BODY"
  p = self~plugin(id)
  if p~provides~wordpos("assist") = 0 then call oodRefuse oodT("plug.err.notAssist", id)
  if kind~caselessEquals("BODY") then r = p~propose(task, code, context)
  else r = p~propose(task, code, context, kind)
  out = .array~new
  out~append("STATUS" r["STATUS"])
  out~append("MODEL" r["MODEL"])
  out~append("COST" r["COST"])
  do n over r["NOTES"]
    out~append("NOTE" n)
  end
  out~append("CODE")
  out~append(r["CODE"])
  return out~makeString("L", "0a"x)

-- source control, from a plugin that provides scm.  op: LIST (path TAB note
-- lines), OPEN path (REF line, TEXT line, the text), STATUS path ref (STATE
-- line, NOTE lines), COMMIT path text message ref (ref: as opened, "" for a
-- new file; STATUS, REF, NOTE lines),
-- HISTORY path (ref TAB date TAB who TAB message lines), AT path ref (the
-- text).  What fails is refused, 93.900, with the plugin's reason.
::method scm
  use strict arg id, op, a1 = "", a2 = "", a3 = "", a4 = ""
  p = self~plugin(id)
  if p~provides~wordpos("scm") = 0 then call oodRefuse oodT("plug.err.notScm", id)
  select
    when op~caselessEquals("LIST") then return p~scmList
    when op~caselessEquals("OPEN") then return p~scmOpen(a1)
    when op~caselessEquals("STATUS") then return p~scmStatus(a1, a2)
    when op~caselessEquals("COMMIT") then return p~scmCommit(a1, a2, a3, a4)
    when op~caselessEquals("HISTORY") then return p~scmHistory(a1)
    when op~caselessEquals("AT") then return p~scmAt(a1, a2)
    otherwise call oodRefuse oodT("plug.err.scmOp", op)
  end

/* ---- (v0.75) plugin views on the page: a view's data as text for the page
   to draw (the studio draws the same views with ooDialog).  A view is kept
   by its key, "plugin/kind".  Text goes out as lines of TAB-separated
   fields; in a field "\" is "\\", a TAB "\t", a line end "\n". ---- */
::method pageViews private                 -- key -> the open OodPluginView
  expose pageViews
  if \var("pageViews") then pageViews = .directory~new
  return pageViews
::method pageChanged private               -- the keys of views whose data changed on its own
  expose pageChanged
  if \var("pageChanged") then pageChanged = .set~new
  return pageChanged
::method viewLines                         -- the views the enabled plugins offer: plugin TAB kind TAB label
  expose order loaded
  out = .array~new
  do id over order
    p = loaded[id~upper]
    if p == .nil then iterate
    if p~provides~wordpos("view") = 0 then iterate
    do v over p~views
      out~append(id || "09"x || v[1] || "09"x || oodPageField(v[2]))
    end
  end
  return out~makeString("L", "0a"x)
::method viewOpen                          -- a view opened (or the one already open): its key
  use strict arg id, kind, project = .nil, design = .nil
  key = id"/"kind
  views = self~pageViews
  if views~hasIndex(key) then return key
  p = self~plugin(id)
  if p~provides~wordpos("view") = 0 then call oodRefuse oodT("plug.err.notView", id)
  v = p~openView(kind, .OodPageViewContext~new(self, project, design))
  v~listener = self
  views[key] = v
  return key
::method pageView private
  use strict arg key
  v = self~pageViews[key]
  if v == .nil then call oodRefuse oodT("plug.err.viewClosed", key)
  return v
::method pluginViewChanged unguarded       -- (a view) its data changed on its own: the page asks viewChanged
  use strict arg view
  views = self~pageViews
  do key over views~allIndexes
    if views[key] == view then self~pageChanged~put(key)
  end
::method viewChanged                       -- 1 once after a view's data changed on its own
  use strict arg key
  ch = self~pageChanged
  if \ch~hasIndex(key) then return 0
  ch~remove(key)
  return 1
::method viewData                          -- everything the page draws of a view, row n chosen (0: none)
  use strict arg key, n = 0
  v = self~pageView(key)
  tab = "09"x
  out = .array~new
  out~append("label" || tab || oodPageField(v~label))
  out~append("cue" || tab || oodPageField(v~inputCue))
  out~append("enter" || tab || oodPageField(v~enterAct))    -- (v0.86)
  do c over v~columns
    out~append("col" || tab || oodPageField(c[1]) || tab || c[2])
  end
  do a over v~actions
    out~append("act" || tab || oodPageField(a[1]) || tab || oodPageField(a[2]))
  end
  rows = v~rows
  do r over rows
    line = "row"
    do cell over r
      line = line || tab || oodPageField(cell)
    end
    out~append(line)
  end
  if n > rows~items then n = 0
  out~append("chosen" || tab || n)
  out~append("detail" || tab || oodPageField(v~detail(n)))
  d = self~viewDoc(v, n)
  if d \== .nil then out~append("doc" || tab || oodPageField(d~name) || tab || oodPageField(d~text))
  return out~makeString("L", "0a"x)
::method viewDoc private                   -- the document a view edits for row n, or .nil
  use strict arg v, n
  signal on syntax name none
  return v~doc(n)
none:
  return .nil
::method viewAct                           -- a button: the row to choose now TAB the status line's text
  use strict arg key, actId, n = 0, input = ""
  v = self~pageView(key)
  v~chosenRow = 0
  v~showDoc = .nil
  said = v~act(actId, n, input)
  to = v~chosenRow
  if to~dataType("W") = 0 then to = 0
  if to = 0 then to = n
  self~pageChanged~remove(key)             -- (the page draws it again after every button)
  out = to || "09"x || oodPageField(said)
  sd = v~showDoc                           -- (v0.76) a place in the row's document to choose: TAB start TAB length
  v~showDoc = .nil
  if sd \== .nil then if sd[3] > 0 then if self~viewDoc(v, to) == sd[1] then do   -- (v0.85: only in the document it is about)
    out = out || "09"x || sd[2] || "09"x || sd[3]
    if sd[4] == "HERE" then out = out || "09"x || "HERE"     -- (the keyboard stays in the input line)
  end
  return out
::method pageGraphs private                -- (v0.76) key -> the graph last drawn on the page
  expose pageGraphs
  if \var("pageGraphs") then pageGraphs = .directory~new
  return pageGraphs
::method viewChart                         -- (v0.76) the view's chart for row n as SVG text, node picked marked; "" when it has none
  expose svgClass
  use strict arg key, n = 0, picked = ""
  v = self~pageView(key)
  self~pageGraphs~remove(key)
  g = v~graph(n)
  if g == .nil then return ""
  if g~nodes~items = 0 then return ""
  if \var("svgClass") then svgClass = .context~package~loadPackage("OodFlowSvg.cls")~findClass("OodFlowSvg")   -- (only a page that shows a chart needs it)
  self~pageGraphs[key] = g
  return svgClass~new~svg(g, picked)
::method viewNode                          -- (v0.76) a click on the chart's node: the status line's text
  use strict arg key, n, id
  v = self~pageView(key)
  g = self~pageGraphs[key]
  if g == .nil then return ""
  node = g~node(id)
  if node == .nil then return ""
  return oodPageField(v~graphEvent("CLICK", node, n))
::method viewRefresh
  use strict arg key
  self~pageView(key)~refresh
  return 0
::method viewDocText                       -- the view's document for row n typed into on the page
  use strict arg key, n, text
  v = self~pageView(key)
  d = self~viewDoc(v, n)
  if d == .nil then return 0
  if d~text == text then return 0
  d~setText(text, self)                    -- (by the page: the view itself is told, and checks its rule again)
  self~pageChanged~remove(key)
  return 1
::method viewFile                          -- (v0.77) a file the person gives a view (a page has no folder of its own): put in the
  expose viewFiles                         -- folder its views read; its name TAB the status text ("" for the name: not taken)
  use strict arg key, name, text
  v = self~pageView(key)
  if \var("viewFiles") then viewFiles = .set~new
  tab = "09"x
  if name == "" | name~left(1) == "." | name~length > 100 | name~verify(xrange("ALNUM") || "._- ") > 0 then return tab || oodPageField(oodT("views.file.name", name))
  if text~length > 1000000 then return tab || oodPageField(oodT("views.file.big", name))
  path = v~context~runFolder"/"name
  if \viewFiles~hasIndex(name) then if SysFileExists(path) then return tab || oodPageField(oodT("views.file.taken", name))   -- (never a plugin's file or a rule's)
  st = .stream~new(path)
  if st~open("write replace")~word(1) \== "READY:" then return tab || oodPageField(oodT("views.file.write", name))
  st~charOut(text); st~close
  viewFiles~put(name)
  return name || tab || oodPageField(oodT("views.file.added", name))
::method viewClose
  use strict arg key
  v = self~pageViews~remove(key)
  if v \== .nil then v~close
  self~pageChanged~remove(key)
  self~pageGraphs~remove(key)
  return 0

-- the ids of the enabled plugins that provide a word ("assist", "scm")
::method enabledFor
  expose order loaded
  use strict arg word
  out = ""
  do id over order
    p = loaded[id~upper]
    if p == .nil then iterate
    if p~provides~wordpos(word) > 0 then out = out id
  end
  return out~strip

-- the text with one finding of one plugin fixed
::method fix
  use strict arg id, text, fixId
  lines = text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  return self~plugin(id)~fix(lines, fixId)~makeString("L", "0a"x)

-- one plugin's settings: key TAB kind TAB label TAB value ("(set)" for a secret
-- that is set: its value never comes back)
::method settingLines
  expose secrets
  use strict arg id
  p = self~plugin(id)
  out = .array~new
  do l over p~settingLines~makeArray("0a"x)
    if l == "" then iterate
    parse var l key "09"x kind "09"x label
    if kind == "secret" then do
      v = ""
      if secrets~has(p~setting(key, key)) then v = "(set)"
    end
    else v = p~setting(key)
    out~append(key || "09"x || kind || "09"x || label || "09"x || v)
  end
  return out~makeString("L", "0a"x)

-- a setting; a secret goes to the secret store under the reference the plugin names
::method setSetting
  expose secrets
  use strict arg id, key, value
  p = self~plugin(id)
  kind = ""
  do l over p~settingLines~makeArray("0a"x)
    if l~left(length(key) + 1)~caselessEquals(key || "09"x) then parse var l . "09"x kind "09"x .
  end
  if kind == "secret" then do
    secrets~put(p~setting(key, key), value)
    return ""
  end
  return p~setSetting(key, value)


::class OodFindingOrder public
::method module_version class
  return "0.10.0"
::method module_lastChanged class
  return "2026-11-15"
::method module_version
  return "0.10.0"
::method module_lastChanged
  return "2026-11-15"
::method compare
  use strict arg a, b
  if a~line < b~line then return -1
  if a~line > b~line then return 1
  if a~column < b~column then return -1
  if a~column > b~column then return 1
  return 0

::routine oodAt2
  use strict arg d, key
  v = d[key]
  if v == .nil then return ""
  return v

::routine loadFetch
  .context~package~loadPackage("fetch.cls")      -- ADDRESS FETCH: ooRexx/WASM's
  return

::routine writeFile
  use strict arg path, text
  dir = path~left(path~lastPos("/") - 1)
  call makeDirs dir
  s = .stream~new(path)
  s~open("write replace")
  s~charOut(text)
  s~close
  return

::routine makeDirs
  use strict arg dir
  if dir == "" then return
  if SysIsFileDirectory(dir) then return
  call makeDirs dir~left(dir~lastPos("/") - 1)
  call SysMkDir dir
  return

/* OodPageViewContext (v0.75): what a plugin view is given on the page (the
   studio gives an OodStudioViewContext): the same answers, with no ooDialog. */
::class OodPageViewContext public
::method init
  expose host project design
  use strict arg host, project = .nil, design = .nil
::method project
  expose project
  return project
::method design                            -- the form shown when the view was opened, or the project's first
  expose design project
  if design \== .nil then return design
  if project == .nil then return .nil
  if project~forms~items = 0 then return .nil
  return project~forms[1]~design
::method runDialog                         -- (the page runs a program in a session of its own)
  return .nil
::method runFolder
  expose host
  return host~folder
::method language
  expose host
  return host~lang~left(2)

::routine oodPageField public              -- a text as one field of a line: "\" "\\", TAB "\t", a line end "\n"
  use strict arg t
  t = t~string~changeStr("\", "\\")~changeStr("0d0a"x, "\n")~changeStr("0a"x, "\n")~changeStr("0d"x, "\n")
  return t~changeStr("09"x, "\t")

::requires "OodUi.cls"
