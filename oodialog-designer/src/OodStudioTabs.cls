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

/* OodStudioTabs.cls -- the studio's tabs (v0.60): the project's forms, their
   code and documentation, its documents and its overview, each on a tab, so
   a 20-panel application does not crowd one screen.

   Each tab is a view, with a mode:
     FORM      a form of the project: DESIGN (the form over its code), CODE
               (the code and its chart, the form put away) or DOCS (the form
               with its documentation beside it)
     DOC       a document of the project, the whole width
     OVERVIEW  the project's forms and which opens which, on the chart; a
               click on a form opens its tab
   Every tab of one form shows the one design (OodProject, OodDesign's change
   bus), and every view of one document the one text (OodProjectDoc): a change
   on one tab is on all of them.  A form or document changed and not saved
   has its tab marked "*".

   The studio (OodStudio) inherits this class.  Its splits: centreSplit (the
   form over the code), docsSplit (that, and the documentation beside it),
   codeGraph (the code and its chart).  A pane made too small to use is
   hidden (OodStudioPlacer), so a mode that puts a pane away leaves nothing
   of it on screen; the bar stays, and dragging it brings the pane back.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::class OodStudioTabs public mixinclass Object
::constant IDTABS  196                     -- the tab strip
::constant IDDOCV  190                     -- the documentation editor: its view, proxy and scroll bars
::constant IDDOCP  191
::constant IDDOCVB 192
::constant IDDOCHB 193
::constant IDPLV   197                     -- a plugin view (v0.62): its list, its detail, its input line, its buttons
::constant IDPLD   198
::constant IDPLI   199
::constant IDPLB   240                     -- 240 to 247 (v0.73: eight; six before)
::constant PLBUTTONS 8                     -- (v0.73) the most buttons a plugin view has
::attribute project                        -- the OodProject
::attribute tabs                           -- .array of OodStudioTab, in the strip's order
::attribute tabAt                          -- the tab shown (its index)
::attribute docEditor                      -- the documentation editor (OodRichEdit, Markdown)
::attribute docMarkdown                    -- (v0.64) .array(Markdown's language, its completion), or .nil
::attribute docKitProvider                 -- (v0.64) the editor's completion for the document's own language (a rule's: its plugin's)
::attribute docKitGuard                    -- (v0.64) and its check
::attribute viewGraphShown                 -- (v0.64) a plugin view's graph is on the chart
::attribute pluginDocShown                 -- (v0.64) the documentation editor is in the plugin view's pane, on its row's document
::attribute docView                        -- what it shows: an OodStudioDocView, or .nil
::attribute centreSplit
::attribute docsSplit
::attribute formPaths                      -- a form (entry) -> its file, and whether it had changed, while another is shown
::attribute lastEditor                     -- CODE or DOC: the editor the keyboard was in last (the agent box works on it)
::attribute pluginSplit                    -- the documentation | a plugin view (v0.62)
::attribute pluginRow                      -- the plugin view's chosen row (0: none)
::attribute pluginColumns                  -- how many columns its list has now

/* ---- the start: the project the studio was given, a tab for its first form ---- */
::method tabsProject                       -- the project for a file: a project file, or a program as a project of one form
  use strict arg path, design
  if path~right(8)~caselessEquals(".oodproj") then do
    signal on syntax name notProject
    p = .OodProject~read(path)
    signal off syntax
    if p~forms~items > 0 then return p
  end
  p = .OodProject~new
  e = p~addForm(design, path)
  e~dirty = .false
  p~dirty = .false
  return p
notProject:
  p = .OodProject~new
  p~addForm(design)
  return p
::method tabsDefine                         -- (defineDialog) the strip and the documentation editor
  self~docEditor = .nil; self~docView = .nil; self~tabs = .array~new; self~tabAt = 0; self~lastEditor = "CODE"; self~pluginActions = 0; self~pluginLabels = .array~new
  self~docMarkdown = .nil; self~viewGraphShown = .false; self~pluginDocShown = .false; self~pluginDetailLines = 0
  self~createTab(self~IDTABS, 0, 0, 10, 10, "")
  self~defineRichEdit(self~IDDOCV, self~IDDOCP, 0, 0, 40, 30, "documentation", self~IDDOCVB, self~IDDOCHB)
  self~createListView(self~IDPLV, 0, 0, 10, 10, "REPORT SHOWSELALWAYS SINGLESEL")   -- (a plugin view, v0.62)
  self~createEdit(self~IDPLD, 0, 0, 10, 10, "MULTILINE READONLY VSCROLL HSCROLL")
  self~createEdit(self~IDPLI, 0, 0, 10, 10, "AUTOSCROLLH")
  do i = 1 to self~PLBUTTONS
    self~createPushButton(self~IDPLB + i - 1, 0, 0, 10, 10, "", "", "onPluginAct" || i)
  end
::method tabsStart                          -- (initDialog) the editor, the strip, a tab for the first form
  self~docEditor = self~richEdit(self~IDDOCV, self~IDDOCP, self~IDDOCVB, self~IDDOCHB)
  self~docEditor~listener = self
  self~docEditor~buffer~addListener(.OodStudioDocFeed~new(self))   -- (one listener for good: the buffer keeps its listeners)
  -- (v0.64) a document's language is its kit's (a rule's source: its plugin's), else Markdown
  self~docKitProvider = .OodStudioDocProvider~new
  self~docKitGuard = .OodStudioDocGuard~new
  signal on syntax name noMarkdown
  self~docMarkdown = .array~of(.OodMarkdownLanguage~new, .OodMarkdownCompletion~new)
  self~docEditor~lang = self~docMarkdown[1]
  self~docKitProvider~inner = self~docMarkdown[2]
noMarkdown:
  signal off syntax
  self~docEditor~broker~addFirst(self~docKitProvider)
  self~docEditor~guards~add(self~docKitGuard)
  self~docView = .nil
  self~formPaths = .table~new
  self~tabs = .array~new
  self~tabAt = 0
  self~project~addListener(self)
  self~connectTabEvent(self~IDTABS, "SELCHANGE", "onTabChosen")
  self~connectListViewEvent(self~IDPLV, "SELECTCHANGED", "onPluginRow")
  self~pluginRow = 0; self~pluginColumns = 0
  first = self~project~formOf(self~design)
  if first == .nil then first = self~project~forms[1]
  self~tabs~append(.OodStudioTab~new("FORM", first, "DESIGN"))
  self~tabAt = 1
  self~drawTabs
  self~applyMode
  self~canvasUnits                          -- (v0.94: a screen for Android is drawn to fit)

/* ---- the strip ---- */
::method drawTabs unguarded                 -- every tab's label again, the shown one chosen
  expose tabsBusy
  tabsBusy = .true
  tc = self~newTab(self~IDTABS)
  if tc == .nil then do; tabsBusy = .false; return; end
  tc~deleteAll
  do t over self~tabs
    tc~addSequence(t~label)
  end
  if self~tabAt > 0 then tc~selectIndex(self~tabAt - 1)
  tabsBusy = .false
::method onTabChosen unguarded              -- SELCHANGE: the tab the person chose
  expose tabsBusy
  if var("TABSBUSY") then if tabsBusy then return 0
  i = self~newTab(self~IDTABS)~selectedIndex + 1
  if i >= 1 & i <= self~tabs~items & i \= self~tabAt then self~showTab(i)
  return 0
::method tab unguarded                      -- the tab shown
  if self~tabAt < 1 then return .nil
  return self~tabs[self~tabAt]
::method tabKind unguarded
  t = self~tab
  if t == .nil then return "FORM"
  return t~kind
::method showTab unguarded                  -- a tab shown: its form bound to the studio, its mode laid out
  use strict arg i
  if i < 1 | i > self~tabs~items then return
  was = self~tab
  self~commitCode
  if was \== .nil then if was~kind == "OVERVIEW" then self~leaveOverview
  if was \== .nil then if was~kind == "PLUGIN" then was~item~inputText = self~newEdit(self~IDPLI)~getText   -- (each view its own input)
  if self~viewGraphShown then self~leaveViewGraph
  self~pluginDocShown = .false
  if was \== .nil then self~narrowLeaveTab(was)   -- (v0.97, a narrow window: a view per tab)
  self~tabAt = i
  t = self~tabs[i]
  if t~kind == "FORM" then self~bindForm(t~item)
  if t~kind == "DOC" then self~lastEditor = "DOC"             -- (the agent box works on what the tab shows)
  else if t~kind == "FORM", t~mode \== "DOCS" then self~lastEditor = "CODE"
  self~applyMode
  self~drawTabs
  self~showTitle
  said = .OodUi~text("tabs.shown", t~label~strip("L", "*"))
  if t~kind == "PLUGIN" then said = said t~item~inputCue        -- (what its input line is for)
  self~status(said~strip)
  if was \== .nil then self~narrowEnterTab(t)
  if t~kind == "PLUGIN" then self~focusPluginInput
::method openTab unguarded                  -- a tab onto an item in a mode: the one there is, else a new one; shown
  use strict arg kind, item, mode = ""
  do i = 1 to self~tabs~items
    t = self~tabs[i]
    if t~kind == kind, t~item == item, (mode == "" | t~mode == mode) then do
      self~showTab(i)
      return t
    end
  end
  if mode == "" then mode = "DESIGN"
  t = .OodStudioTab~new(kind, item, mode)
  self~tabs~append(t)
  self~showTab(self~tabs~items)
  return t
::method onNextTab unguarded
  if self~tabs~items < 2 then return
  i = self~tabAt + 1; if i > self~tabs~items then i = 1
  self~showTab(i)
::method onPrevTab unguarded
  if self~tabs~items < 2 then return
  i = self~tabAt - 1; if i < 1 then i = self~tabs~items
  self~showTab(i)
::method onCloseTab unguarded               -- the tab put away (the form or document stays in the project); not the last
  if self~tabs~items < 2 then do; self~status(.OodUi~text("tabs.lastTab")); return; end
  t = self~tab
  self~commitCode
  if t~kind == "OVERVIEW" then self~leaveOverview
  if self~viewGraphShown then self~leaveViewGraph
  if t~kind == "PLUGIN" then call oodTabsClose t~item
  self~tabs~delete(self~tabAt)
  self~tabAt = 0
  self~showTab(min(self~tabs~items, max(1, self~tabAt)))
  if self~tabAt = 0 then self~showTab(1)

/* ---- modes ---- */
::method onModeDesign unguarded
  self~setMode("DESIGN")
::method onModeCode unguarded
  self~setMode("CODE")
::method onModeDocs unguarded
  self~setMode("DOCS")
::method setMode unguarded                  -- the shown form tab's mode
  use strict arg m
  t = self~tab
  if t == .nil then return
  if t~kind \== "FORM" then do; self~status(.OodUi~text("tabs.formOnly")); return; end
  t~mode = m
  self~applyMode
  self~drawTabs
  self~status(.OodUi~text("tabs.mode." || m~lower))
::method applyMode unguarded                -- the splits set for the shown tab's kind and mode, the documentation bound
  t = self~tab
  if t == .nil then return
  cs = self~centreSplit; ds = self~docsSplit
  kind = t~kind; mode = t~mode
  doc = .nil
  if kind == "PLUGIN" then call oodSplitSet self~pluginSplit, 0, 0, 160   -- (the plugin view, or the documentation, in the pane beside the form)
  else call oodSplitSet self~pluginSplit, 1, 120, 0
  select
    when kind == "PLUGIN" then do
      call oodSplitSet cs, 0.55, 80, 80
      call oodSplitSet ds, 0, 0, 160
    end
    when kind == "DOC" then do
      call oodSplitSet cs, 0.55, 80, 80
      call oodSplitSet ds, 0, 0, 120
      doc = t~item
    end
    when kind == "OVERVIEW" then do
      call oodSplitSet cs, 0, 0, 80
      call oodSplitSet ds, 1, 120, 0
      self~showOverview
    end
    when mode == "CODE" then do
      call oodSplitSet cs, 0, 0, 120
      call oodSplitSet ds, 1, 120, 0
    end
    when mode == "DOCS" then do
      call oodSplitSet cs, 0.55, 80, 80
      call oodSplitSet ds, 0.5, 200, 160
      doc = self~project~docFor(t~item)
    end
    otherwise do
      call oodSplitSet cs, 0.55, 80, 80
      call oodSplitSet ds, 1, 120, 0
    end
  end
  if self~narrow == .true then self~splitter~solo = self~narrowPane   -- (v0.96: a narrow window shows this tab's own pane)
  self~splitter~relayout                   -- (laid out first: the editor measures what it is shown in)
  self~bindDoc(doc)
  if kind == "PLUGIN" then do
    self~pluginRow = 0
    self~drawPluginView(t~item)
  end
  self~menuMode(mode, kind)
  self~agentRelabel
::method menuMode unguarded private         -- the View menu's mode checked
  use strict arg mode, kind
  on = 0
  if kind == "FORM" then on = wordPos(mode, "DESIGN CODE DOCS") + 399
  self~menuChecks(.array~of(400, 401, 402), on)

/* ---- forms on tabs ---- */
::method bindForm unguarded                 -- the form's design is the studio's now (its file and changes kept for when it comes back)
  use strict arg e
  if e~design == self~design then return
  old = self~project~formOf(self~design)
  if old \== .nil then self~formPaths[old] = .array~of(self~path, self~dirty)
  self~closeCode
  self~design = e~design; self~bridge~design = e~design
  kept = self~formPaths[e]
  if kept == .nil then kept = .array~of(self~formFile(e), e~dirty)
  self~path = kept[1]
  self~setDirtyQuietly(kept[2])
  self~canvasUnits
  self~canvas~setModel(self~bridge~canvasModel)
  self~showProperties("form")
  self~fillTree
  self~scopeCode
  self~fillFormClasses
::method formFile unguarded                  -- a form's file, if it has been saved, else ""
  use strict arg e
  p = e~path
  if SysFileExists(p) then return p
  return ""
::method setDirtyQuietly unguarded private   -- (no autosave for a form only being shown again)
  use strict arg flag
  self~setDirtyQuiet(flag)
::method newFormTab unguarded               -- a new form in the project, on a tab of its own
  e = self~project~newForm
  return self~openTab("FORM", e, "DESIGN")
::method newAndroidTab unguarded            -- (v0.94) a new screen for Android: a phone's size in dp, less the app's bars
  e = self~project~newForm
  d = e~design
  d~setProp("form", "target", "android")
  d~setProp("form", "w", 360); d~setProp("form", "h", 568)
  d~setProp("form", "title", "My screen")
  return self~openTab("FORM", e, "DESIGN")
::method canvasUnits unguarded              -- a screen is drawn a dp to a pixel, smaller if it must be to fit; a dialog in dialog units
  c = self~canvas
  if self~design~getProp("form", "target") == "android" then do
    k = 1
    if c~link \== .nil then do
      z = c~link~size
      if z[2] > 80 then k = min(1, max(0.4, (z[2] - 56) / self~design~getProp("form", "h")), max(0.4, (z[1] - 24) / self~design~getProp("form", "w")))
    end
    c~unitX = k; c~unitY = k
  end
  else do; c~unitX = 1.5; c~unitY = 1.625; end
::method formTabFor unguarded               -- a design read from a file: its form (a new one, or the one already open), on a tab
  use strict arg d, path
  do e over self~project~forms
    if path \== "", e~path == path then return self~openTab("FORM", e)
  end
  n = d~getProp("form", "name")
  if self~project~formNamed(n) \== .nil then do
    i = 2
    do while self~project~formNamed(n || i) \== .nil; i += 1; end
    d~setProp("form", "name", n || i)
  end
  e = self~project~addForm(d, path)
  if path \== "" then e~dirty = .false
  return self~openTab("FORM", e, "DESIGN")
::method replaceFormDesign unguarded        -- the shown form's design replaced (a recovery, a repository's text)
  use strict arg d
  e = self~project~formOf(self~design)
  if e \== .nil then e~replaceDesign(d)
  self~closeCode
  self~design = d; self~bridge~design = d
  self~canvasUnits
  self~canvas~setModel(self~bridge~canvasModel)
  self~showProperties("form")
  self~fillTree
  self~scopeCode
  self~drawTabs
::method formSaved unguarded                -- (saveTo) the shown form now in that file, nothing unsaved
  use strict arg f
  e = self~project~formOf(self~design)
  if e == .nil then return
  if self~project~path == "" then e~file = f
  else e~file = oodRelativeTo(self~project~folder, f)
  e~dirty = .false
  self~formPaths~remove(e)
  self~drawTabs

/* ---- the project's listener: a tab's mark follows its form's or document's changes ---- */
::method projectChanged unguarded
  use strict arg p, item, what
  if what == "SETTEXT" | self~tabsShow(item) then self~drawTabs
  t = self~tab
  if t \== .nil then if t~kind == "OVERVIEW" then if what \== "SETTEXT" then self~showOverview
::method tabsShow unguarded private         -- does a tab show this item?
  use strict arg item
  do t over self~tabs; if t~item == item then return .true; end
  return .false

/* ---- documents ---- */
::method bindDoc unguarded                  -- the documentation editor shows this document (.nil: none)
  use strict arg doc
  if doc \== .nil then self~docLanguage(doc~kit)
  v = self~docView
  if v \== .nil then do
    if v~doc == doc then return
    v~detach
  end
  self~docView = .nil
  if doc == .nil then return
  self~docView = .OodStudioDocView~new(self, doc)
::method docLanguage unguarded              -- (v0.64) the editor's language, completion and check for a document: its kit's, else Markdown
  use strict arg kit
  e = self~docEditor
  g = .nil; prov = .nil; lang = .nil
  if kit \== .nil then do; lang = kit~language; prov = kit~provider; g = kit~guard; end
  else if self~docMarkdown \== .nil then do; lang = self~docMarkdown[1]; prov = self~docMarkdown[2]; end
  if lang \== .nil then if e~lang \== lang then e~lang = lang
  self~docKitProvider~inner = prov
  self~docKitGuard~inner = g
::method onAddDoc unguarded                 -- a new document in the project, on its tab
  i = self~project~docs~items + 1
  do while self~project~docNamed("Notes" || i) \== .nil; i += 1; end
  n = self~askName(.OodUi~text("tabs.docName"), "Notes" || i)
  if n == "" then return
  signal on syntax name refused
  d = self~project~addDoc(n, n".md", "#" n || "0a"x || "0a"x)
  self~openTab("DOC", d)
  return
refused:
  self~status(oodTabsRefusal(condition("O")))
::method onOpenDocs unguarded               -- the project's documents: one chosen, on its tab
  ds = self~project~docs
  if ds~items == 0 then do; self~onAddDoc; return; end
  names = .array~new
  do d over ds; names~append(d~name); end
  i = self~pickOne(.OodUi~text("tabs.docs"), names)
  if i > 0 then self~openTab("DOC", ds[i])
::method onOpenForms unguarded              -- the project's forms: one chosen, on its tab
  fs = self~project~forms
  names = .array~new
  do f over fs; names~append(f~name); end
  i = self~pickOne(.OodUi~text("tabs.forms"), names)
  if i > 0 then self~openTab("FORM", fs[i])
::method onFormDocs unguarded               -- the shown form's documentation on a tab of its own
  e = self~project~formOf(self~design)
  if e == .nil then return
  self~openTab("DOC", self~project~docFor(e))

/* ---- the overview ---- */
::method onOverview unguarded
  self~openTab("OVERVIEW", self~project)
::method showOverview unguarded             -- the forms and their links on the chart
  signal on syntax name noChart
  self~chart~setGraph(.OodFlowMermaid~read(self~project~overview))
  self~setView("GRAPH")
  return
noChart:
  self~status(oodTabsRefusal(condition("O")))
::method leaveOverview unguarded            -- the chart is the code's again
  self~setView("BOTH")
  self~chart~setGraph(.OodFlowGraph~new)
  if self~codeTarget \== .nil then self~showFlow
::method overviewEvent unguarded            -- a form clicked on the overview: its tab
  use strict arg event, node
  if node == .nil then return
  if event \== "CLICK" & event \== "DOUBLECLICK" then return
  e = self~project~formNamed(node~id)
  if e \== .nil then self~openTab("FORM", e)

/* ---- the agent box on the documentation (v0.60): on a document's tab, and
   beside a form when the documentation was typed in last, the box writes and
   answers about the page.  Write: the page as the task says; Draft:
   the page from the form's program (no task needed); Question: an answer.
   Apply puts the checked page in the editor, and so in the document and every
   view of it; Put back undoes that. ---- */
::method agentOnDocs unguarded              -- is the agent box working on the documentation now?
  if self~docView == .nil then return .false
  if self~tabKind == "DOC" then return .true
  return self~lastEditor == "DOC"
::method agentRelabel unguarded             -- the asks named for what the box works on
  signal on syntax name done
  if self~agentOnDocs then keys = .array~of("studio.agent.write", "studio.agent.fromForm", "studio.agent.question")
  else keys = .array~of("studio.agent.code", "studio.agent.doc", "studio.agent.question")
  ids = .array~of(self~IDASKCODE, self~IDASKDOC, self~IDASKQ)
  do i = 1 to 3; self~newPushButton(ids[i])~setText(.OodUi~text(keys[i])); end
done:
  return
::method docForm unguarded                  -- the form a document documents, or .nil (a project's own document)
  use strict arg doc
  do f over self~project~forms
    if f~docName~caselessEquals(doc~name) then return f
  end
  return self~project~formNamed(doc~name)
::method agentAskPage unguarded             -- an ask about the page: Write (BODY), From the form (DOC), Question (ASK)
  use strict arg kind
  self~commitCode
  doc = self~docView~doc
  task = self~newEdit(self~IDTASK)~getText~strip
  select
    when kind == "BODY" then do
      if task == "" then do; self~status(.OodUi~text("studio.agent.saySomething")); return; end
      kind = "PAGE"
    end
    when kind == "DOC" then kind = "PAGE"
    otherwise kind = "PAGEASK"
  end
  f = self~docForm(doc)
  if f \== .nil then do
    context = self~bridge~class~new(f~design)~agentContext(.nil)   -- (the studio's bridge class, for that form)
    program = oodTabsProgram(f~design)
    name = f~name || ".rex"
  end
  else do                                  -- a project's own document: its forms, as context
    lines = .array~of("The documentation of the ooDialog project" self~project~name || ", whose forms are:")
    do e over self~project~forms; lines~append("  " e~name "(" || e~design~getProp("form", "title") || ")"); end
    context = lines~makeString("L", "0a"x)
    program = ""; name = "program.rex"
  end
  context = context || "0a"x || "The page:" doc~name "(" || doc~file || ")."
  i = self~newComboBox(self~IDAGENT)~selectedIndex
  agentId = ""
  if i > 0 then agentId = self~agentIds[i]
  job = self~agentPlugin~newJob(task, doc~text, context, kind, "", program, name)
  signal on syntax name refused
  self~newListBox(self~IDALOG)~deleteAll
  self~agentTarget = .array~of("PAGE", doc~name)
  self~agentPutBack = .nil
  self~newPushButton(self~IDAPPLY)~setText(.OodUi~text("studio.agent.apply"))
  self~newPushButton(self~IDAPPLY)~disable
  self~newPushButton(self~IDSHOW)~disable
  self~agentRun = self~agentPlugin~ask(job, agentId, self)
  self~agentButtons(.true)
  self~status(.OodUi~text("studio.agent.asking", self~agentRun~agentTitles))
  return
refused:
  why = oodTabsRefusal(condition("O"))
  self~agentSay(why)
  self~status(why)
  return
::method agentApplyPage unguarded           -- the page into the documentation (and every view of it), checked; or put back
  b = self~newPushButton(self~IDAPPLY)
  v = self~docView
  if v == .nil then do; self~status(.OodUi~text("studio.agent.otherPage")); return 0; end
  doc = v~doc
  if \doc~name~caselessEquals(self~agentTarget[2]) | self~agentTarget[1] \== "PAGE" then do
    self~status(.OodUi~text("studio.agent.otherPage"))
    return 0
  end
  if self~agentPutBack \== .nil then do
    if doc~text \== self~agentRun~outcome["CODE"] then do
      self~status(.OodUi~text("studio.agent.typed"))
      return 0
    end
    self~putPage(self~agentPutBack)
    self~agentPutBack = .nil
    b~setText(.OodUi~text("studio.agent.apply"))
    self~status(.OodUi~text("studio.agent.putBack"))
    return 0
  end
  why = self~agentPlugin~mayApply(doc~text)
  if why \== "" then do
    self~agentSay(why)
    self~status(why)
    return 0
  end
  self~agentPutBack = doc~text
  self~putPage(self~agentRun~outcome["CODE"])
  b~setText(.OodUi~text("studio.agent.putBackButton"))
  self~status(.OodUi~text("studio.agent.pageApplied", doc~name))
  return 0
::method putPage unguarded private          -- a text as the shown document's: in the editor, the document, its other views
  use strict arg text
  self~docEditor~setText(text)
  self~docView~typed

/* ---- plugin views (v0.62, OodPluginViews.cls): a plugin's own tab, drawn
   from its data: its list, the chosen row's detail, an input line, its
   buttons.  Tools > Plugin views... opens one. ---- */
::method onPluginViews unguarded
  host = self~plugins
  if host == .nil then do; self~status(.OodUi~text("tabs.noViews")); return; end
  offers = .array~new; names = .array~new
  do l over host~catalogueLines~makeArray("0a"x)
    parse var l id "09"x title "09"x . "09"x provides "09"x .
    if wordPos("view", provides) = 0 then iterate
    p = oodTabsEnable(host, id)
    if p == .nil then iterate
    do v over p~views
      offers~append(.array~of(p, v[1], v[2])); names~append(v[2])
    end
  end
  if offers~items = 0 then do; self~status(.OodUi~text("tabs.noViews")); return; end
  i = self~pickOne(.OodUi~text("tabs.views")~strip("T", "."), names)
  if i < 1 then return
  self~openPluginView(offers[i][1], offers[i][2])
::method openPluginView unguarded           -- a plugin's view on its tab (the one already open, else a new one)
  use strict arg plugin, kind
  do i = 1 to self~tabs~items
    t = self~tabs[i]
    if t~kind == "PLUGIN", t~mode == kind then do; self~showTab(i); return t~item; end
  end
  v = plugin~openView(kind, .OodStudioViewContext~new(self))
  v~listener = self
  t = .OodStudioTab~new("PLUGIN", v, kind)
  self~tabs~append(t)
  self~showTab(self~tabs~items)
  return v
::method drawPluginView unguarded           -- the view's columns, rows, buttons and detail on the controls
  use strict arg v
  lv = self~newListView(self~IDPLV)
  if lv == .nil then return
  lv~deleteAll
  do self~pluginColumns; lv~deleteColumn(0); end
  cols = v~columns
  do i = 1 to cols~items
    lv~insertColumn(i - 1, cols[i][1], cols[i][2])
  end
  self~pluginColumns = cols~items
  do r over v~rows
    a = .array~new
    do c = 1 to r~items; a[c + 2] = r[c]~string; end
    lv~sendWith("addRow", a)
  end
  rows = lv~items
  if self~pluginRow > rows then self~pluginRow = 0
  if self~pluginRow > 0 then lv~select(self~pluginRow - 1)
  acts = v~actions
  labels = .array~new
  do i = 1 to self~PLBUTTONS
    b = self~newPushButton(self~IDPLB + i - 1)
    if i <= acts~items then do; b~setText(acts[i][2]); labels~append(acts[i][2]); end
    else b~setText("")
  end
  self~pluginActions = min(acts~items, self~PLBUTTONS)   -- (a view with more: those past the eighth have no button)
  self~pluginLabels = labels
  self~newEdit(self~IDPLI)~setText(v~inputText)
  self~splitter~relayout
  self~drawPluginDetail(v)
::method drawPluginDetail unguarded
  use strict arg v
  t = v~detail(self~pluginRow)~changeStr("0d0a"x, "0a"x)~changeStr("0a"x, "0d0a"x)
  de = self~newEdit(self~IDPLD)
  self~detailFont(de, v~detailFixed)
  de~setText(t)
  was = self~pluginDetailLines; self~pluginDetailLines = t~countStr("0a"x) + 1
  self~showViewDoc(v)
  if was \= self~pluginDetailLines then self~splitter~relayout   -- (v0.85: its share follows its text)
  self~showViewGraph(v)
::attribute pluginDetailLines              -- (v0.85) the lines of the detail shown: a 24-line screen gets more of the pane than two lines do
::method detailFont unguarded private       -- (v0.85, from lane screen-designer) the detail in a fixed font, or in the dialog's own
  expose detailFonts detailIsFixed
  use strict arg edit, fixed
  if \var("detailFonts") then do           -- (not from edit~getFont: ooDialog/WASM answers the same handle for any)
    detailIsFixed = .false
    if \fixed then return                  -- (never changed: nothing to put back)
    detailFonts = .array~of(self~createFontEx(self~fontName, self~fontSize), self~createFontEx("Courier New", self~fontSize))
  end
  if fixed == detailIsFixed then return
  detailIsFixed = fixed
  edit~setFont(detailFonts[1 + fixed], .true)
::method showViewDoc unguarded              -- (v0.64) the row's document (a rule's source) in the editor above the buttons; none: put away
  use strict arg v
  d = .nil
  signal on syntax name none
  d = v~doc(self~pluginRow)
none:
  signal off syntax
  was = self~pluginDocShown
  if d == .nil then do
    if \was then return
    self~pluginDocShown = .false
    self~bindDoc(.nil)
    self~splitter~relayout
    return
  end
  self~pluginDocShown = .true
  self~bindDoc(d)
  if \was then self~splitter~relayout
::method showViewGraph unguarded            -- (v0.64) the view's graph for its chosen row on the chart beside it, the form put away; none: as it was
  use strict arg v
  signal on syntax name none
  g = v~graph(self~pluginRow)
  signal off syntax
  if g == .nil then do
    if \self~viewGraphShown then return
    self~leaveViewGraph
    call oodSplitSet self~centreSplit, 0.55, 80, 80
    call oodSplitSet self~docsSplit, 0, 0, 160
    self~splitter~relayout
    return
  end
  self~chart~setGraph(g)
  call oodSplitSet self~centreSplit, 0, 0, 80      -- (the chart left, the view right)
  call oodSplitSet self~docsSplit, 0.45, 200, 160
  if \self~viewGraphShown then do
    self~viewGraphShown = .true
    self~setView("GRAPH")
  end
  else self~splitter~relayout
  return
none:
  return
::method leaveViewGraph unguarded           -- the chart is the code's again
  self~viewGraphShown = .false
  self~setView("BOTH")
  self~chart~setGraph(.OodFlowGraph~new)
  if self~codeTarget \== .nil then self~showFlow
::method viewGraphEvent unguarded           -- (the chart, on a plugin's tab) a click: the view says what it is
  use strict arg event, node
  v = self~shownPluginView
  if v == .nil then return
  signal on syntax name failed
  said = v~graphEvent(event, node, self~pluginRow)
  signal off syntax
  if said \== "" then self~status(said)
  self~takeShowDoc(v, said)
  return
failed:
  self~status(oodTabsRefusal(condition("O")))
::method takeShowDoc unguarded              -- (v0.64) a document a view asked for, on its tab, its span chosen
  use strict arg v, said = ""
  sd = v~showDoc
  if sd == .nil then return
  v~showDoc = .nil
  -- (v0.85) .array(doc, start, length, "HERE"): in the view's own editor, when that shows it;
  -- the person stays in the view, the keyboard in its input line
  here = sd[4] == "HERE" & self~pluginDocShown == .true
  if here then if self~docView == .nil then here = .false
  if here then here = (self~docView~doc == sd[1])
  if \here then self~openTab("DOC", sd[1])
  if sd[3] > 0 then do
    signal on syntax name skip
    self~docEditor~select(sd[2], sd[2] + sd[3])
    self~docEditor~after
  end
skip:
  if said \== "" then self~status(said)
  if here then self~focusPluginInput
::attribute pluginActions                  -- how many buttons the shown view has
::attribute pluginLabels                   -- (v0.73) their labels, for the layout: each button as wide as its label
::method shownPluginView unguarded          -- the plugin view on the shown tab, or .nil
  t = self~tab
  if t == .nil then return .nil
  if t~kind \== "PLUGIN" then return .nil
  return t~item
::method onPluginRow unguarded              -- a row chosen: its detail
  v = self~shownPluginView
  if v == .nil then return 0
  self~pluginRow = self~newListView(self~IDPLV)~selected + 1
  self~drawPluginDetail(v)
  return 0
::method pluginAct unguarded private        -- a button: the view acts; what it says on the status line; drawn again
  use strict arg i
  v = self~shownPluginView
  if v == .nil then return 0
  acts = v~actions
  if i > acts~items then return 0
  input = self~newEdit(self~IDPLI)~getText
  signal on syntax name failed
  self~status(.OodUi~text("studio.working", acts[i][2]))   -- (v0.89: a program on MVS takes a while)
  said = v~act(acts[i][1], self~pluginRow, input)
  signal off syntax
  v~inputText = input
  if v~chosenRow > 0 then do; self~pluginRow = v~chosenRow; v~chosenRow = 0; end   -- (what it made, chosen)
  self~drawPluginView(v)
  self~drawTabs
  if v~showDoc \== .nil then do; self~takeShowDoc(v, said); return 0; end   -- (v0.64: Edit, its document on its tab)
  self~status(said)
  self~focusPluginInput                    -- (ready for the next thing typed)
  return 0
failed:
  self~status(oodTabsRefusal(condition("O")))
  return 0
::method pluginEnter unguarded              -- (v0.86) Enter in the input line: .true when the shown view has a button for it
  v = self~shownPluginView
  if v == .nil then return .false
  signal on syntax name no
  if self~getFocus \== self~newEdit(self~IDPLI)~hwnd then return .false
  id = v~enterAct
  if id == "" then return .false
  acts = v~actions
  do i = 1 to acts~items
    if acts[i][1] == id then do; self~pluginAct(i); return .true; end
  end
no:
  return .false
::method focusPluginInput unguarded private -- the input line has the keyboard, its text chosen (typing replaces it)
  signal on syntax name skip
  e = self~newEdit(self~IDPLI)
  e~assignFocus
  e~select(1, e~getText~length + 1)
skip:
  return
::method onPluginAct1 unguarded
  return self~pluginAct(1)
::method onPluginAct2 unguarded
  return self~pluginAct(2)
::method onPluginAct3 unguarded
  return self~pluginAct(3)
::method onPluginAct4 unguarded
  return self~pluginAct(4)
::method onPluginAct5 unguarded
  return self~pluginAct(5)
::method onPluginAct6 unguarded
  return self~pluginAct(6)
::method onPluginAct7 unguarded
  return self~pluginAct(7)
::method onPluginAct8 unguarded
  return self~pluginAct(8)
::method pluginViewChanged unguarded        -- (a view) its data changed: drawn again when it is shown
  use strict arg v
  if self~shownPluginView == v then do
    self~drawPluginView(v)
    self~drawTabs
  end

/* ---- the project's file ---- */
::method onSaveProject unguarded            -- the project file, every changed form and document
  self~commitCode
  p = self~project~path
  if p == "" then do
    p = fileNameDialog(self~project~name".oodproj", self~hwnd, "ooDialog projects (*.oodproj)"'0'x"*.oodproj"'0'x, "SAVE")
    if p == "" | p == 0 then return .false
  end
  return self~saveProjectTo(p)
::method saveProjectTo unguarded
  use strict arg p
  shown = self~project~formOf(self~design)
  if shown \== .nil then self~formPaths[shown] = .array~of(self~path, self~dirty)
  why = self~project~save(p)
  if why \== "" then do; self~status(why); return .false; end
  self~formPaths = .table~new
  if shown \== .nil then do
    self~path = shown~path
    self~setDirtyQuietly(.false)
  end
  self~drawTabs
  self~showTitle
  self~status(.OodUi~text("tabs.projectSaved", p, self~project~forms~items, self~project~docs~items))
  return .true
::method onOpenProject unguarded
  f = fileNameDialog("*.oodproj", self~hwnd, "ooDialog projects (*.oodproj)"'0'x"*.oodproj"'0'x"All files"'0'x"*.*"'0'x, "LOAD")
  if f == "" | f == 0 then return
  self~openProject(f)
::method openProject unguarded              -- a project in place of this one; its first form on a tab
  use strict arg f
  signal on syntax name refused
  p = .OodProject~read(f)
  signal off syntax
  if p~forms~items == 0 then p~newForm
  self~commitCode
  self~bindDoc(.nil)
  self~project~removeListener(self)
  self~project = p
  p~addListener(self)
  self~formPaths = .table~new
  self~tabs = .array~of(.OodStudioTab~new("FORM", p~forms[1], "DESIGN"))
  self~tabAt = 0
  self~design = .nil                         -- (so the first form is bound anew)
  self~showTab(1)
  self~status(.OodUi~text("tabs.projectOpened", f, p~forms~items, p~docs~items))
  return .true
refused:
  self~status(oodTabsRefusal(condition("O")))
  return .false

/* ---- small dialogs ---- */
::method askName unguarded private          -- a name asked for: "" when none is given
  use strict arg prompt, default
  n = .InputBox~new(prompt, .OodUi~text("tabs.title"), default)~execute
  if n == .nil then return ""
  return n~strip
::method pickOne unguarded private          -- one of the names chosen: its index, or 0
  use strict arg title, names
  dlg = .OodPickDlg~new(title, names)
  if dlg~execute("SHOWTOP") \= 1 then return 0
  return dlg~chosen

/* ---- a tab: what it shows and how ---- */
::class OodStudioTab public
::attribute kind get                       -- FORM DOC OVERVIEW PLUGIN
::attribute item get                       -- an OodProjectForm, an OodProjectDoc, the project, or an OodPluginView
::attribute mode                           -- DESIGN CODE DOCS (FORM); the view's kind (PLUGIN)
::method init
  expose kind item
  use strict arg kind, item, mode = "DESIGN"
  self~mode = mode
::method label                             -- its text on the strip: "*" when what it shows has changed
  expose kind item
  select
    when kind == "OVERVIEW" then return .OodUi~text("tabs.overview")
    when kind == "PLUGIN" then t = item~label
    when kind == "DOC" then t = .OodUi~text("tabs.docLabel", item~name)
    when self~mode == "CODE" then t = .OodUi~text("tabs.codeLabel", item~name)
    when self~mode == "DOCS" then t = .OodUi~text("tabs.docsLabel", item~name)
    otherwise t = item~name
  end
  if item~dirty then t = "*" || t
  return t

/* ---- the documentation editor bound to a document: typing changes the
   document; another view's change comes back into the editor ---- */
::class OodStudioDocView public
::attribute doc get
::method init
  expose studio doc loading
  use strict arg studio, doc
  loading = .true
  studio~docEditor~setText(doc~text)
  loading = .false
  doc~addView(self)
::method detach
  expose doc
  doc~removeView(self)
::method typed unguarded                    -- (the feed) typed into: the document's text, and its other views told
  expose studio doc loading
  if loading then return
  doc~setText(studio~docEditor~text, self)
::method docChanged unguarded               -- another view changed it: its text here
  expose studio doc loading
  use strict arg d, by
  loading = .true
  studio~docEditor~setText(doc~text)
  loading = .false

/* ---- (v0.64) the documentation editor's completion and check for the
   document shown: its kit's (a rule's source: its language plugin's), else
   Markdown's completion and no check ---- */
::class OodStudioDocProvider public subclass OodAssistProvider
::attribute inner
::method init
  self~inner = .nil
::method id
  if self~inner == .nil then return "doc"
  return self~inner~id
::method propose
  use strict arg request
  if self~inner == .nil then return .array~new
  return self~inner~propose(request)
::method triggers
  if self~inner == .nil then return ""
  return self~inner~triggers
::method minPrefix
  if self~inner == .nil then return 0
  return self~inner~minPrefix
::method autoFor
  use strict arg request
  if self~inner == .nil then return .false
  return self~inner~autoFor(request)
::class OodStudioDocGuard public subclass OodGuard
::attribute inner
::method init
  self~inner = .nil
::method id
  return "doc"
::method stages
  if self~inner == .nil then return ""
  return self~inner~stages
::method check
  use strict arg text, stage, ctx, buffer = .nil
  if self~inner == .nil then return .array~new
  return self~inner~check(text, stage, ctx, buffer)

/* ---- what a plugin view is given of the studio (no ooDialog in it) ---- */
::class OodStudioViewContext public
::method init
  expose studio
  use strict arg studio
::method design
  expose studio
  return studio~design
::method project
  expose studio
  return studio~project
::method runDialog
  return .local["OOD.RUN.DIALOG"]
::method runFolder
  expose studio
  return studio~runFolder~strip("T", .File~separator)
::method language
  if .OodUi~current~isA(.OodUi) then return .OodUi~current~nlsLanguage~left(2)
  return "en"

/* ---- a plugin view placed: its list over its detail, the input line and
   the buttons along the bottom ---- */
::class OodStudioPluginBox public
::method init
  expose dlg
  use arg dlg
::method placeAt
  expose dlg
  use arg x, y, w, h
  lv = dlg~newListView(dlg~IDPLV); de = dlg~newEdit(dlg~IDPLD); in = dlg~newEdit(dlg~IDPLI)
  bs = .array~new
  do i = 1 to dlg~PLBUTTONS; bs~append(dlg~newPushButton(dlg~IDPLB + i - 1)); end
  if w < 60 | h < 80 then do
    all = .array~of(lv, de, in)
    do b over bs; all~append(b); end
    call oodPark dlg, all
    return
  end
  row = 22
  n = dlg~pluginActions
  if n~dataType("W") = 0 then n = 0
  labels = dlg~pluginLabels
  if \labels~isA(.Array) then labels = .array~new
  -- (v0.73) the foot: the input line and the buttons, each button as wide as its label; on one
  -- row when they fit, else the input line on a row of its own and the buttons in as many rows
  -- as they need.  Before, the buttons shared what was left equally and their labels were cut.
  need = .array~new
  do i = 1 to n
    t = ""; if i <= labels~items then t = labels[i]
    need~append(max(44, 7 * t~length + 18))
  end
  inW = max(110, trunc(w * 0.28))
  sum = 0; do nd over need; sum += nd; end
  lines = .array~new                       -- each: the buttons (indexes) on that row
  if inW + 4 + sum + 3 * max(0, n - 1) <= w then do
    inW = max(inW, w - trunc(sum * 1.3) - 3 * max(0, n - 1) - 4)      -- (v0.89) few buttons: the input line gets the room, not they
    one = .array~new; do i = 1 to n; one~append(i); end
    lines~append(one)
    oneRow = .true
  end
  else do
    oneRow = .false
    cur = .array~new; used = 0
    do i = 1 to n
      add = need[i]; if cur~items > 0 then add += 3
      if cur~items > 0 & used + add > w then do; lines~append(cur); cur = .array~new; used = 0; add = need[i]; end
      cur~append(i); used += add
    end
    if cur~items > 0 then lines~append(cur)
  end
  rows = lines~items; if \oneRow then rows += 1
  if rows < 1 then rows = 1
  foot = rows * row + (rows - 1) * 3
  if dlg~pluginDocShown == .true then do      -- (v0.64) the row's document in the editor, above the buttons
    listH = trunc((h - foot - 9) * 0.22)
    deH = trunc((h - foot - 9) * 0.2)
    many = dlg~pluginDetailLines             -- (v0.85) more for a long detail (a terminal's screen), up to half
    if many~dataType("W") then deH = max(deH, min(many * 17 + 24, trunc((h - foot - 9) * 0.5)))
    lv~moveTo(x, y); lv~resizeTo(w, listH)
    de~moveTo(x, y + listH + 3); de~resizeTo(w, deH)
    ey = y + listH + deH + 6
    call oodPlaceDocEditor dlg, x, ey, w, h - foot - 3 - (ey - y)
  end
  else do
    room = h - foot - 6                     -- (v0.89) a long detail (a terminal) gets what a short list does not need
    many = dlg~pluginDetailLines
    if \many~dataType("W") then many = 0
    listH = max(60, min(trunc(room * 0.55), max(lv~items * 19 + 46, room - many * 17 - 24)))
    lv~moveTo(x, y); lv~resizeTo(w, listH)
    de~moveTo(x, y + listH + 3); de~resizeTo(w, h - listH - foot - 9)
  end
  by = y + h - foot
  placed = .set~new
  if oneRow then do
    in~moveTo(x, by); in~resizeTo(inW, row)
    call oodPlaceButtonLine bs, need, lines[1], x + inW + 4, by, w - inW - 4, row
    do i over lines[1]; placed~put(i); end
  end
  else do
    in~moveTo(x, by); in~resizeTo(w, row)
    ly = by + row + 3
    do line over lines
      call oodPlaceButtonLine bs, need, line, x, ly, w, row
      do i over line; placed~put(i); end
      ly += row + 3
    end
  end
  do i = 1 to bs~items
    if \placed~hasIndex(i) then call oodPark dlg, .array~of(bs[i])
  end
::method hideAll
  self~placeAt(0, 0, 0, 0)

/* ---- the documentation editor's buffer, heard for good: what is typed goes
   to the document shown, if any ---- */
::class OodStudioDocFeed public
::method init
  expose studio
  use strict arg studio
::method bufferLoaded unguarded
::method bufferChanged unguarded
  expose studio
  v = studio~docView
  if v \== .nil then v~typed

/* ---- the documentation editor placed as one item (see OodStudioCodeBox) ---- */
::class OodStudioDocBox public
::method init
  expose dlg
  use arg dlg
::method placeAt
  expose dlg
  use arg x, y, w, h
  if dlg~pluginDocShown == .true then return     -- (v0.64) the plugin view's pane has the editor
  call oodPlaceDocEditor dlg, x, y, w, h
::method hideAll
  self~placeAt(0, 0, 0, 0)

::routine oodPlaceDocEditor public          -- the documentation editor, its bars and its view, in a box (too small: put away)
  use arg dlg, x, y, w, h
  sb = 14
  v = dlg~newPushButton(dlg~IDDOCV)
  vb = dlg~newScrollBar(dlg~IDDOCVB); hb = dlg~newScrollBar(dlg~IDDOCHB)
  if w < 40 | h < 40 then do; call oodPark dlg, .array~of(v, vb, hb); return; end   -- (see OodStudioPlacer)
  v~moveTo(x, y); v~resizeTo(w - sb, h - sb)
  vb~moveTo(x + w - sb, y); vb~resizeTo(sb, h - sb)
  hb~moveTo(x, y + h - sb); hb~resizeTo(w - sb, sb)
  ed = dlg~docEditor
  if ed \== .nil then do
    ed~view~scrollBy(0, 0)                  -- (wider now: back to the first column if the lines fit)
    ed~view~syncBars(.true)
    ed~view~paintAll
  end

/* ---- the studio's placer: a pane made too small to use is put away (no
   size, its drawing erased) ---- */
::class OodStudioPlacer public subclass OodSplitPlacer
::method init
  expose dlg
  use strict arg dlg
::method place unguarded
  expose dlg
  use strict arg item, x, y, w, h
  if item~isA(.OodSplitBar) then forward class (super)
  tiny = w < 6 | h < 6
  if item~hasMethod("PLACEAT") then do
    if tiny then do
      if item~hasMethod("HIDEALL") then item~hideAll
      else item~placeAt(trunc(x), trunc(y), 0, 0)
      return
    end
    forward class (super)
  end
  if tiny then do; call oodPark dlg, .array~of(item); return; end
  forward class (super)

::routine oodPark public                  -- controls put away: one pixel square, and redrawn with erasing
  use strict arg dlg, items                -- (not hidden: the Qt6 renderer showed a control hidden and shown again
  do item over items                       --  empty.  Not 0 by 0: Qt warns of every paint of a control of no size.
    item~moveTo(-40, -40)                  --  (v0.69) and out of the dialog: a scroll bar of one pixel still showed its thumb on the page
    item~resizeTo(1, 1)                    --  Both ooDialog/WASM and the Qt6 renderer keep an owner-drawn control's
    call oodErased dlg, item               --  drawing where it was until it is drawn again: redrawn with erasing at
  end                                      --  one pixel, nothing of it is left)
::routine oodErased
  use strict arg dlg, item
  signal on syntax name skip
  dlg~redrawControl(item~id, .true)
skip:
  return
::routine oodSplitSet                      -- a split's share and its least sizes; placed again at the next layout
  use strict arg sp, ratio, minFirst, minSecond
  sp~minFirst = minFirst; sp~minSecond = minSecond
  sp~ratio = ratio
  sp~position = .nil
::routine oodTabsRefusal                   -- a refusal's own words
  use strict arg c
  a = c~at("ADDITIONAL")
  if a \== .nil, a~items > 0 then return a[1]~string
  return c~at("MESSAGE")
::routine oodTabsProgram                  -- the program a design writes, or "" when it cannot be written now
  use strict arg d
  signal on syntax name none
  return d~generate
none:
  return ""
::routine oodTabsEnable                   -- a plugin enabled, or .nil when it cannot be here
  use strict arg host, id
  signal on syntax name skip
  return host~enable(id)
skip:
  return .nil
::routine oodTabsClose                    -- a plugin view's tab closed: it is told; its failure is its own
  use strict arg v
  signal on syntax name skip
  v~close
skip:
  return
::routine oodRelativeTo                    -- a path relative to a folder, when it is inside it
  use strict arg folder, p
  f = folder~strip("T", .File~separator) || .File~separator
  if p~left(f~length) == f then return p~substr(f~length + 1)
  return p

::requires "ooDialog.cls"                 -- (InputBox, for a new document's name)
::requires "OodStudioDialogs.cls"         -- (OodPickDlg)
::requires "OodProject.cls"
::requires "OodPluginViews.cls"
::requires "OodEditMarkdown.cls"
::requires "OodEditAssist.cls"
::requires "OodEditGuard.cls"
::requires "OodFlowMermaid.cls"
::requires "OodSplitter.cls"

::routine oodPlaceButtonLine               -- (v0.73) a row of buttons across a width: each its label's width, what is left shared out
  use strict arg bs, need, line, x, y, w, row
  sum = 0
  do i over line; sum += need[i]; end
  spare = w - sum - 3 * (line~items - 1)
  if spare < 0 then spare = 0
  each = trunc(spare / max(1, line~items))
  bx = x
  do i over line
    bw = need[i] + each
    bs[i]~moveTo(bx, y); bs[i]~resizeTo(bw, row)
    bx += bw + 3
  end
