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

/* OodStudio.cls -- the designer's native front end: a main window in
   ooDialog with a menu bar, the palette, the form (OodFormCanvas) and its
   properties (OodPropertyGrid), split by bars (OodSplitter).  It calls the
   same design model the browser page uses (OodDesign, OodDesigner.cls);
   the model does not change.  See docs/NATIVE_PLAN.md and docs/STUDIO.md.
   Phase 2: the tree of events and methods, and the code editor (OodRichEdit).
   The tree names events in words (Click, not CLICKED); an event or method
   with code is bold, with its number of lines, and follows the typing.
   Phase 3: the open method's flow chart (OodFlowChart, from OodCodeFlow.cls);
   Run and Trace in this interpreter, on a thread of their own; breakpoints,
   which stop a traced program in a dialog of their own; and the trace's
   steps walked afterwards, each lit on the chart, its variables in the grid.
   The class explorer (under the grid): the form's classes, ooDialog's and
   ooRexx's, each class's methods shown when it is chosen, with signatures
   (OodClassExplorer.cls); a form method chosen there opens its code.
   The agent box (under the explorer, v0.49): the coding agent the person
   uses (Claude Code, Codex, Gemini CLI, or the estate's Cornerman
   Code-Assist) asked about the open code, through the agentbox plugin
   (plugins/agentbox).  It speaks when asked, a line at a time in its list;
   it never changes the code: Apply puts a checked proposal in the editor,
   Put back undoes that.
   Tabs (v0.60, docs/TABS.md, OodStudioTabs.cls): the project's forms, each
   form's code and its documentation, the project's documents and its
   overview, each on a tab with its mode; every tab of one form shows the one
   design (OodDesign's change bus, OodProject), so a change on one is on all.
   Code, Portability... (v0.52): the portable plugin's report on the
   program: what ties it to Windows or to Unix, what the other platforms
   have instead, and the portable library it would need.

     studio = .OodStudio~new(file)          -- file: a designer program, or "" for a new form
     studio~execute("SHOWTOP")
   or run oodstudio.rex [file].

   OodStudioBridge (OodStudioBridge.cls; no dialog, tested by t18_studio.rex) turns the design
   into the canvas's items and the grid's properties, and a grid or canvas
   change back into the design's own calls.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
::requires "ooDialog.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodStudioBridge.cls"
::requires "OodRichEditDlg.cls"
::requires "OodEditRexx.cls"
::requires "OodCodeFlow.cls"
::requires "OodClassExplorer.cls"
::requires "OodStudioDialogs.cls"
::requires "OodFlowChart.cls"
::requires "OodPlugins.cls"
::requires "OodComponents.cls"           -- components from the plugins (v0.57)
::requires "OodStudioTabs.cls"            -- the tabs: forms, code, documentation, overview (v0.60)
::requires "OodLayout.cls"                -- code layout (v0.63)
::requires "OodCompareDlg.cls"            -- the comparison (v0.90)
::requires "OodFindDlg.cls"
::requires "OodDesignCompareDlg.cls"
::requires "OodRenameDlg.cls"
::requires "OodStudioNarrow.cls"            -- a narrow window: one pane at a time (v0.96)
::requires "OodAndroidWire.cls"             -- the emulated phone under the app's android.cls (v0.95)
::requires "OodEditWindow.cls"               -- finding (v0.91)

/* ---- the main window ---- */
::class OodStudio public subclass UserDialog inherit OodSurfaceHost OodSplitterHost OodPropertyGridHost OodRichEditHost OodFlowChartHost OodStudioTabs OodStudioNarrow
::method module_version class
  return "0.12.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.12.0"
::method module_lastChanged
  return "2026-12-12"
::attribute design get
::method "design=" unguarded              -- its history starts as it is shown (v0.84)
  expose design
  use strict arg design
  if design~isA(.OodDesign) then design~history
::attribute bridge
::attribute canvas
::attribute grid
::attribute splitter
::attribute path                          -- the file the design was read from and is saved to ("" new)
::attribute dirty get
::method "dirty="                           -- a change: the recovery file is written soon after it (v0.56)
  expose dirty
  use strict arg dirty
  if dirty then self~autosaveSoon
::method setDirtyQuiet unguarded            -- (a form only shown again on its tab: no autosave)
  expose dirty
  use strict arg dirty
::method menuChecks unguarded               -- these items unchecked, then one checked (0: none)
  expose menuBar
  use strict arg ids, on
  signal on syntax name done
  do id over ids; menuBar~uncheck(id); end
  if on > 0 then menuBar~check(on)
done:
  return
::attribute kinds                         -- the palette's types, in its order
::attribute editor                        -- the code editor (OodRichEdit), phase 2
::attribute codeTarget                    -- what the editor holds: .nil, or .array("EVENT", control, event) / .array("METHOD", name)
::attribute treeMap                       -- a tree node's handle -> .array(what, name, event)
::attribute icons                         -- the tree's pictures: name -> index in its image list (empty: none)
::attribute chart                         -- the open method's flow chart (OodFlowChart), phase 3
::attribute flow                          -- the open method's OodCodeFlow, or .nil
::attribute sink                          -- the trace run's OodTraceSink: its steps and breakpoints
::attribute running                       -- .true while a run's program is going
::attribute traceAt                       -- the trace step shown (0: none)
::attribute liveNode                      -- the block a running trace is at, on the chart
::constant IDTREE  140
::attribute exampleFolder                 -- where File, Open an example finds the examples
::constant IDGRAPH 160
::constant IDCLASSES 170
::attribute explorer                      -- the class explorer's model (OodClassExplorer)
::attribute classMap                      -- the explorer tree's handle -> .array(what, class, method, filled)
::constant IDPREV  131
::constant IDNEXT  132
::constant IDCODE  150
::constant IDPAL   200
::constant IDSTAT  130
::constant IDOUT   134                    -- the run's output (v0.52)
::constant IDSLIDE 133                    -- the trace's step slider (v0.52)
::constant IDFIND  135                    -- the plugins' findings on the open code (v0.54)
::constant IDAGENT 180                    -- the agent box: the agent, the task, Code, Comment, Question, Stop, its lines, Apply, Show
::constant IDTASK  181
::constant IDASKCODE 182
::constant IDASKDOC  183
::constant IDASKQ    184
::constant IDSTOP  185
::constant IDALOG  186
::constant IDAPPLY 187
::constant IDSHOW  188
::attribute agentPlugin                   -- the agentbox plugin, or .nil when it cannot be had here
::attribute codeGraph                     -- the editor and graph split (Code, Graph, Both: v0.52)
::attribute viewMode                      -- CODE GRAPH BOTH
::attribute askPlugin                     -- the assist plugin asked last (Ask chooses it again), v0.54
::attribute repoPlugin                    -- the source-control plugin used last (v0.55)
::attribute repoCurrent                   -- what was opened from a repository: .nil or .array(plugin, path, ref, text) (v0.55)
::attribute labRoot                       -- the Database Lab's disposable root (a test sets it; else one per studio, made under TMPDIR)
::attribute agentIds                      -- the agents in the box's list, in its order
::attribute agentRun                      -- the last ask (AgentRun), or .nil
::attribute agentTarget                   -- what the editor held when it was asked
::attribute agentPutBack                  -- the code before Apply, while Put back can undo it (.nil: not)
::attribute pluginHost                    -- the plugins' host (OodPluginHost), or .nil when there is none here (v0.52)
::method init
  use strict arg path = ""
  forward class (super) arguments (.array~new) continue
  self~path = path; self~dirty = .false
  self~pluginHost = .nil; self~exampleFolder = .nil
  d = .nil                                 -- (an attribute never set answers its own name, not .nil: started with no file, v0.50)
  if path \== "" then d = self~readDesign(path)
  if d == .nil then do; d = .OodDesign~new; self~path = ""; end
  self~design = d
  self~project = self~tabsProject(path, d)   -- a project file, or a program as a project of one form (v0.60)
  if self~project~formOf(d) == .nil then do
    d = self~project~forms[1]~design; self~design = d
    self~path = self~formFile(self~project~forms[1])
  end
  self~bridge = .OodStudioBridge~new(self~design)
  self~running = .false; self~traceAt = 0; self~liveNode = .nil
  self~create(10, 10, 480, 320, "ooDialog Designer", "CENTER THICKFRAME")
::method readDesign private               -- the design in a designer program, or .nil
  use strict arg p
  signal on notready name unread
  signal on syntax name unread
  s = .stream~new(p)
  s~open("READ")
  text = s~charIn(1, s~chars)
  s~close
  return .OodDesign~fromSource(text)
unread:
  return .nil
::method defineDialog
  self~defineSurface(100, 0, 0, 10, 10, "canvas", 101)   -- (v0.98) the first, so that the form has the keys at the start: a list box given them by the window chooses its first row on Qt6
  self~createListBox(self~IDPAL, 0, 0, 10, 10, "VSCROLL NOTIFY")
  self~definePropertyGrid(110, 0, 0, 10, 10, 111, 112, 113, 114, "grid")
  self~defineSplitBar(120, "bar1")
  self~defineSplitBar(121, "bar2")
  self~defineSplitBar(122, "bar3")
  self~defineSplitBar(123, "bar4")
  self~defineSplitBar(124, "bar5")
  self~defineSplitBar(127, "bar8")
  self~defineSplitBar(125, "bar6")
  self~defineSplitBar(126, "bar7")
  self~createTreeView(self~IDCLASSES, 0, 0, 10, 10, "LINES BUTTONS ATROOT SHOWSELALWAYS")
  self~defineFlowChart(self~IDGRAPH, 0, 0, 10, 10)
  self~createTreeView(self~IDTREE, 0, 0, 10, 10, "LINES BUTTONS ATROOT SHOWSELALWAYS")
  self~defineRichEdit(self~IDCODE, 151, 0, 0, 40, 30, "code", 152, 153)
  self~createStaticText(self~IDSTAT, 4, 308, 380, 10, "", "")
  self~createEdit(self~IDOUT, 0, 0, 10, 10, "MULTILINE READONLY VSCROLL HSCROLL")
  self~createTrackBar(self~IDSLIDE, 0, 0, 10, 10, "HORIZONTAL BOTTOM")
  self~createListBox(self~IDFIND, 0, 0, 10, 10, "VSCROLL NOTIFY")
  self~defineSplitBar(128, "bar9")
  self~defineSplitBar(129, "bar10")        -- the form | its documentation (v0.60)
  self~defineSplitBar(136, "bar11")        -- the documentation / a plugin view (v0.62)
  self~tabsDefine
  self~createPushButton(self~IDPREV, 388, 306, 40, 12, "", .OodUi~text("studio.stepPrev"), "onTracePrev")
  self~createPushButton(self~IDNEXT, 432, 306, 40, 12, "", .OodUi~text("studio.stepNext"), "onTraceNext")
  self~createComboBox(self~IDAGENT, 0, 0, 10, 60, "LIST VSCROLL")
  self~createEdit(self~IDTASK, 0, 0, 10, 10, "MULTILINE WANTRETURN AUTOSCROLLV")
  self~createPushButton(self~IDASKCODE, 0, 0, 10, 10, "", .OodUi~text("studio.agent.code"), "onAgentCode")
  self~createPushButton(self~IDASKDOC, 0, 0, 10, 10, "", .OodUi~text("studio.agent.doc"), "onAgentDoc")
  self~createPushButton(self~IDASKQ, 0, 0, 10, 10, "", .OodUi~text("studio.agent.question"), "onAgentQuestion")
  self~createPushButton(self~IDSTOP, 0, 0, 10, 10, "", .OodUi~text("studio.agent.stop"), "onAgentStop")
  self~createListBox(self~IDALOG, 0, 0, 10, 10, "VSCROLL")
  self~createPushButton(self~IDAPPLY, 0, 0, 10, 10, "", .OodUi~text("studio.agent.apply"), "onAgentApply")
  self~createPushButton(self~IDSHOW, 0, 0, 10, 10, "", .OodUi~text("studio.agent.show"), "onAgentShow")
  self~narrowDefine                        -- (v0.96) a narrow window: one pane at a time
::method initDialog
  self~buildMenu
  self~kinds = self~paletteEntries
  lb = self~newListBox(self~IDPAL)
  do t over self~kinds; lb~add(self~paletteLabel(t)); end
  self~connectListBoxEvent(self~IDPAL, "SELCHANGE", "onPalette")
  self~connectListBoxEvent(self~IDPAL, "DBLCLK", "onPaletteDouble")
  self~canvas = .OodFormCanvas~new(self~bridge~canvasModel)
  self~canvas~listener = self
  self~grid = .OodPropertyGrid~new(self~bridge~properties("form"))
  self~grid~listener = self
  self~attachSurface(100, self~canvas, 101)
  self~attachPropertyGrid(110, self~grid)
  self~editor = self~richEdit(self~IDCODE, 151, 152, 153)
  self~editor~buffer~addListener(self)
  self~editor~showFolds = .true
  self~editor~listener = self
  self~scopeCode
  self~treeMap = .table~new
  self~classMap = .table~new
  self~treeImages
  self~explorer = .OodClassExplorer~new
  signal on syntax name noDialogLib
  self~explorer~addLibrary(.UserDialog~package)
noDialogLib:
  signal off syntax
  self~connectTreeViewEvent(self~IDTREE, "SELCHANGED", "onTree")
  self~connectTreeViewEvent(self~IDCLASSES, "SELCHANGED", "onClasses")
  self~fillTree
  self~fillClasses
  self~chart = self~flowChart(self~IDGRAPH)
  self~chart~listener = self
  self~sink = .OodTraceSink~new
  self~sink~listener = self
  pal = .OodSplitPane~new("palette"); pal~fill(lb, 2)
  cv = .OodSplitPane~new("canvas"); cv~fill(self~newPushButton(100), 2)
  gp = .OodSplitPane~new("grid"); gp~fill(.OodStudioGridBox~new(self, 110, 114), 2)
  tp = .OodSplitPane~new("tree"); tp~fill(self~newTreeView(self~IDTREE), 2)
  ep = .OodSplitPane~new("code"); ep~fill(.OodStudioCodeBox~new(self, self~IDCODE, 152, 153), 2)
  fp = .OodSplitPane~new("graph"); fp~fill(.OodStudioChartBox~new(self, self~IDGRAPH), 2)
  edg = .OodSplit~new("V", ep, fp, 0.6, 124)
  edg~minFirst = 120; edg~minSecond = 80
  self~codeGraph = edg; self~viewMode = "BOTH"
  op = .OodSplitPane~new("output"); op~fill(self~newEdit(self~IDOUT), 2)
  fdp = .OodSplitPane~new("findings"); fdp~fill(self~newListBox(self~IDFIND), 2)
  bottom = .OodSplit~new("V", op, fdp, 0.5, 128)  -- the run's output | the plugins' findings (v0.54)
  bottom~minFirst = 40; bottom~minSecond = 40
  run = .OodSplit~new("H", edg, bottom, 0.8, 127)   -- the run's output under the code and its graph (v0.52)
  run~minFirst = 100; run~minSecond = 30
  code = .OodSplit~new("V", tp, run, 150, 123)
  code~keep = "FIRST"; code~minFirst = 80; code~minSecond = 120
  centre = .OodSplit~new("H", cv, code, 0.55, 122)
  centre~minFirst = 80; centre~minSecond = 80
  self~centreSplit = centre
  dp = .OodSplitPane~new("docs"); dp~fill(.OodStudioDocBox~new(self), 2)
  pp = .OodSplitPane~new("pluginView"); pp~fill(.OodStudioPluginBox~new(self), 2)
  side = .OodSplit~new("H", dp, pp, 0.5, 136)      -- the documentation, or a plugin view's tab (v0.62)
  side~ratio = 1; side~position = .nil; side~minFirst = 120; side~minSecond = 0
  self~pluginSplit = side
  docs = .OodSplit~new("V", centre, side, 0.5, 129)   -- the documentation beside the form (v0.60: tabs' DOCS mode)
  docs~minFirst = 120; docs~minSecond = 0
  docs~ratio = 1; docs~position = .nil             -- (put away until a tab asks for it; a position of 1 would be a pixel)
  self~docsSplit = docs
  xp = .OodSplitPane~new("classes"); xp~fill(self~newTreeView(self~IDCLASSES), 2)
  ap = .OodSplitPane~new("agent"); ap~fill(.OodStudioAgentBox~new(self), 2)
  lower = .OodSplit~new("H", xp, ap, 0.4, 126)
  lower~minFirst = 40; lower~minSecond = 130
  right = .OodSplit~new("H", gp, lower, 0.42, 125)
  right~minFirst = 60; right~minSecond = 170
  inner = .OodSplit~new("V", docs, right, 0.66, 121)
  inner~keep = "SECOND"; inner~minSecond = 140
  outer = .OodSplit~new("V", pal, inner, 120, 120)
  outer~keep = "FIRST"; outer~minFirst = 80
  self~splitter = .OodSplitter~new(outer)
  self~splitter~placer = .OodStudioPlacer~new(self)   -- a pane put away is hidden (v0.60)
  self~splitter~margins = "2 28 2 22"            -- (the tabs along the top, v0.60)
  self~attachSplitter(self~splitter)
  self~narrowStart                         -- (v0.96) the layout for this window's width
  self~connectResize("onStudioResize")
  self~connectTrackBarEvent(self~IDSLIDE, "ENDTRACK", "onSlider")
  self~connectListBoxEvent(self~IDFIND, "DBLCLK", "onFinding")
  self~connectTrackBarEvent(self~IDSLIDE, "DRAG", "onSlider")
  self~placeStatus
  self~tabsStart
  self~showTitle
  self~agentBoxStart
  self~askPlugin = ""; self~repoPlugin = ""; self~repoCurrent = .nil
  self~status(.OodUi~text("studio.ready"))
  if self~path \== "" then do              -- unsaved work newer than the design, kept from before (v0.56)
    r = self~recoveryFile
    newer = .false                         -- (v0.97: the design's file may be gone; then what was kept is all there is)
    if SysFileExists(r) then do
      if \SysFileExists(self~path) then newer = .true
      else newer = .File~new(r)~lastModified > .File~new(self~path)~lastModified
    end
    if newer then self~status(.OodUi~text("studio.recoveryNewer", .File~new(r)~lastModified~string~left(19), r))
  end
  else do                                  -- a form never saved: the same, when it was left unsaved (v0.81)
    r = self~recoveryFile
    if SysFileExists(r) then self~status(.OodUi~text("studio.recoveryNewer", .File~new(r)~lastModified~string~left(19), r))
  end
::method placeStatus private              -- the status line along the bottom, the step buttons at its right; the tabs along the top
  r = self~clientRect
  tc = self~newTab(self~IDTABS)
  if tc \== .nil then do; tc~moveTo(2, 2); tc~resizeTo(r~right - 4, 24); end
  if self~narrow == .true then do          -- (v0.96) narrow: the status line has the width, two lines; the trace's row over it on Output only
    s = self~newStatic(self~IDSTAT); s~moveTo(4, r~bottom - 34); s~resizeTo(r~right - 8, 32)
    t = self~newTrackBar(self~IDSLIDE); p = self~newPushButton(self~IDPREV); n = self~newPushButton(self~IDNEXT)
    if self~narrowView == "OUTPUT" then do
      y = r~bottom - 36 - 30; bw = 72
      t~moveTo(2, y + 3); t~resizeTo(max(40, r~right - 2 * (bw + 4) - 6), 24)
      p~moveTo(r~right - 2 * (bw + 4), y); p~resizeTo(bw, 28)
      n~moveTo(r~right - (bw + 4), y); n~resizeTo(bw, 28)
    end
    else do c over .array~of(t, p, n); c~moveTo(-80, -80); c~resizeTo(1, 1); end
    return
  end
  bw = 64
  sw = 120                                -- the trace's step slider, left of the step buttons
  s = self~newStatic(self~IDSTAT)
  s~moveTo(6, r~bottom - 18); s~resizeTo(r~right - 12 - 2 * (bw + 4) - sw - 4, 16)
  t = self~newTrackBar(self~IDSLIDE); t~moveTo(r~right - 2 * (bw + 4) - sw - 4, r~bottom - 21); t~resizeTo(sw, 20)
  b = self~newPushButton(self~IDPREV); b~moveTo(r~right - 2 * (bw + 4), r~bottom - 20); b~resizeTo(bw, 18)
  b = self~newPushButton(self~IDNEXT); b~moveTo(r~right - (bw + 4), r~bottom - 20); b~resizeTo(bw, 18)
::method onStudioResize unguarded
  self~narrowDecide                        -- (v0.96) narrow or wide, by the width now
  self~placeStatus
  if self~design~getProp("form", "target") == "android" then do; self~canvasUnits; self~canvas~redraw; end   -- (a screen is drawn to fit)
  return 0
::method buildMenu private
  T = .OodMenuLabels~new                   -- (it records each item's key, so the designer's language can relabel them, v0.55)
  m = .OodLabelledMenuBar~new(300, , , .false)
  m~labels = T
  m~addPopup(301, T~text("studio.menu.file"))
  m~addItem(310, T~text("studio.new"), "", "onNew")
  m~addItem(480, T~text("studio.newAndroid"), "", "onNewAndroid")
  m~addItem(311, T~text("studio.open"), "", "onOpen")
  m~addItem(312, T~text("studio.save"), "", "onSave")
  m~addItem(313, T~text("studio.saveAs"), "", "onSaveAs")
  m~addSeparator(418)
  m~addItem(416, T~text("tabs.openProject"), "", "onOpenProject")
  m~addItem(417, T~text("tabs.saveProject"), "", "onSaveProject")
  m~addSeparator(419)
  m~addItem(316, T~text("studio.example"), "", "onExample")
  m~addItem(317, T~text("studio.wire"), "", "onWire")
  m~addItem(318, T~text("studio.repository"), "", "onRepository")
  m~addItem(319, T~text("studio.recover"), "", "onRecover")
  m~addSeparator(314)
  m~addItem(315, T~text("studio.exit"), "END", "onExit")
  m~addPopup(302, T~text("studio.menu.edit"))
  m~addItem(322, T~text("studio.undo"), "", "onUndo")
  m~addItem(323, T~text("studio.redo"), "", "onRedo")
  m~addSeparator(324)
  m~addItem(320, T~text("studio.delete"), "", "onDelete")
  m~addItem(321, T~text("studio.selectAll"), "END", "onSelectAll")
  m~addPopup(326, T~text("studio.menu.editor"))   -- the programmer's tools (v0.90): OodStudio~editorCommands
  last = self~editorCommands~items
  do i = 1 to last
    c = self~editorCommands[i]
    if c[1] == "-" then do; m~addSeparator(429 + i); iterate; end
    o = ""; if i = last then o = "END"
    m~addItem(429 + i, T~text(c[1]), o, "onEditorCommand")
  end
  m~addPopup(303, T~text("studio.menu.layout"))
  m~addItem(330, T~text("studio.alignLeft"), "", "onAlignLeft")
  m~addItem(331, T~text("studio.alignTop"), "", "onAlignTop")
  m~addItem(332, T~text("studio.alignRight"), "", "onAlignRight")
  m~addItem(333, T~text("studio.alignBottom"), "", "onAlignBottom")
  m~addItem(334, T~text("studio.sameWidth"), "", "onSameWidth")
  m~addItem(335, T~text("studio.sameHeight"), "", "onSameHeight")
  m~addSeparator(336)
  m~addItem(337, T~text("studio.grid"), "CHECKED END", "onGrid")
  m~addPopup(306, T~text("studio.menu.code"))
  m~addItem(360, T~text("studio.insertAction"), "", "onInsert")
  m~addItem(361, T~text("studio.threadToggle"), "", "onThread")
  m~addSeparator(362)
  m~addItem(363, T~text("studio.allCode"), "", "onAllCode")
  m~addItem(364, T~text("studio.program"), "", "onProgram")
  m~addItem(365, T~text("studio.portability"), "", "onPortability")
  m~addItem(384, T~text("layout.title") || "...", "", "onLayoutDialog")   -- (v0.63)
  m~addItem(385, T~text("layout.apply"), "", "onLayoutCode")
  m~addItem(386, T~text("layout.applyAll"), "", "onLayoutAll")
  m~addItem(390, T~text("studio.ask"), "", "onAsk")
  m~addItem(391, T~text("studio.check"), "", "onCheck")
  m~addItem(392, T~text("studio.fix"), "", "onFinding")
  m~addSeparator(393)
  m~addItem(394, T~text("studio.blockInsert"), "", "onBlockInsert")
  m~addItem(395, T~text("studio.blockChange"), "", "onBlockChange")
  m~addItem(396, T~text("studio.blockWrap"), "", "onBlockWrap")
  m~addItem(397, T~text("studio.blockDelete"), "", "onBlockDelete")
  m~addSeparator(369)
  m~addItem(366, T~text("studio.viewCode"), "", "onViewCode")
  m~addItem(367, T~text("studio.viewGraph"), "", "onViewGraph")
  m~addItem(368, T~text("studio.viewBoth"), "CHECKED", "onViewBoth")
  m~addSeparator(486)
  m~addItem(487, T~text("narrow.menu.auto"), "", "onNarrowAuto")   -- (v0.96) one pane at a time, for a narrow window
  m~addItem(488, T~text("narrow.menu.on"), "", "onNarrowOn")
  m~addItem(489, T~text("narrow.menu.off"), "END", "onNarrowOff")
  m~addPopup(309, T~text("tabs.menu.view"))  -- the tabs and their modes (v0.60)
  m~addItem(400, T~text("tabs.modeDesign"), "CHECKED", "onModeDesign")
  m~addItem(401, T~text("tabs.modeCode"), "", "onModeCode")
  m~addItem(402, T~text("tabs.modeDocs"), "", "onModeDocs")
  m~addSeparator(403)
  m~addItem(404, T~text("tabs.next"), "", "onNextTab")
  m~addItem(405, T~text("tabs.prev"), "", "onPrevTab")
  m~addItem(406, T~text("tabs.close"), "", "onCloseTab")
  m~addSeparator(407)
  m~addItem(408, T~text("tabs.forms"), "", "onOpenForms")
  m~addItem(409, T~text("tabs.formDocs"), "", "onFormDocs")
  m~addItem(410, T~text("tabs.docs"), "", "onOpenDocs")
  m~addItem(411, T~text("tabs.overview"), "END", "onOverview")
  m~addPopup(307, T~text("studio.menu.project"))
  m~addItem(412, T~text("tabs.newForm"), "", "onNew")
  m~addItem(413, T~text("tabs.newDoc"), "", "onAddDoc")
  m~addSeparator(414)
  m~addItem(370, T~text("studio.variables"), "", "onVariables")
  m~addItem(371, T~text("studio.shared"), "", "onShared")
  m~addItem(372, T~text("studio.requires"), "", "onRequires")
  m~addSeparator(378)
  m~addItem(373, T~text("studio.strings"), "", "onStrings")
  m~addItem(374, T~text("studio.nextLang"), "", "onNextLanguage")
  m~addSeparator(377)
  m~addItem(375, T~text("studio.componentSetup"), "", "onComponentSetup")
  m~addItem(376, T~text("studio.dataMap"), "END", "onDataMap")
  m~addPopup(308, T~text("studio.menu.tools"))
  m~addItem(387, T~text("studio.compare"), "", "onCompare")       -- (v0.90)
  m~addItem(481, T~text("studio.androidApp.menu"), "", "onAndroidApp")   -- (v0.94)
  m~addItem(388, T~text("studio.compareSaved"), "", "onCompareSaved")
  m~addItem(482, T~text("studio.compareForm"), "", "onCompareForm")      -- (v0.102)
  m~addSeparator(389)
  m~addItem(380, T~text("studio.dblab"), "", "onDatabaseLab")
  m~addItem(381, T~text("studio.plugins"), "", "onPlugins")
  m~addItem(382, T~text("studio.libraries"), "", "onLibraries")
  m~addItem(383, T~text("tabs.views"), "END", "onPluginViews")   -- (v0.62)
  m~addPopup(305, T~text("studio.menu.run"))
  m~addItem(350, T~text("studio.run"), "", "onRun")
  m~addItem(351, T~text("studio.trace"), "", "onTrace")
  m~addItem(359, T~text("studio.stop"), "", "onStop")
  m~addSeparator(352)
  m~addItem(353, T~text("studio.toggleBreak"), "", "onToggleBreak")
  m~addItem(354, T~text("studio.clearBreaks"), "", "onClearBreaks")
  m~addSeparator(355)
  m~addItem(356, T~text("studio.prevStep"), "", "onTracePrev")
  m~addItem(357, T~text("studio.nextStep"), "", "onTraceNext")
  m~addItem(358, T~text("studio.endTrace"), "END", "onTraceEnd")
  m~addPopup(304, T~text("studio.menu.help"), "END")
  m~addItem(341, T~text("studio.uiLang"), "", "onUiLanguage")
  m~addItem(340, T~text("studio.about"), "END", "onAbout")
  m~complete
  m~attachTo(self)
  self~setMenuBar(m)
  self~menuLabels = T~used
::method setMenuBar private
  expose menuBar
  use arg menuBar
::attribute menuLabels                    -- .array of .array(id, key): the menu's items and their texts' keys
::method relabelMenu private              -- every item's text again, in the designer's language now
  expose menuBar
  do l over self~menuLabels
    self~relabelItem(menuBar, l[1], .OodUi~text(l[2]))
  end
::method relabelItem private               -- (a runner without setText for an item keeps the old text)
  use arg bar, id, text
  signal on syntax name skip
  bar~setText(id, text)
skip:
  return
::method status unguarded
  use strict arg text
  self~newStatic(self~IDSTAT)~setText(text)
::method showTitle unguarded
  t = .OodUi~text("studio.title", self~design~getProp("form", "name"))
  if self~project \== .nil then if self~project~path \== "" then t = t "-" self~project~name   -- (v0.60)
  if self~path \== "" then t = t "-" filespec("name", self~path)
  if self~dirty then t = t "*"
  self~setTitle(t)
::method changed unguarded private        -- the design changed: the canvas and the tree follow, the title shows it
  use strict arg treeToo = .true
  self~dirty = .true
  self~design~noteChange                   -- a step for Undo (v0.84)
  self~bridge~syncModel(self~canvas~model)
  self~canvas~refresh
  if treeToo then self~fillTree
  self~showTitle

/* ---- the palette ---- */
::method onPalette unguarded
  i = self~newListBox(self~IDPAL)~selectedIndex
  if i < 1 then return 0
  t = self~kinds[i]
  if t~left(10) == "COMPONENT:" then do     -- a component: its members are placed where the form is clicked (v0.57)
    self~canvas~placeKind = t
    self~status(.OodUi~text("studio.place", self~paletteLabel(t)))
    self~narrowShow("DESIGN")              -- (v0.96, a narrow window: to the form, where the next touch places it)
    return 0
  end
  if .OodCatalog~kind(t)~nonvisual then do  -- a menu item or a timer: no place on the form
    self~addKind(t, 0, 0)
    return 0
  end
  self~canvas~placeKind = t
  self~status(.OodUi~text("studio.place", self~bridge~kindLabel(t)))
  self~narrowShow("DESIGN")
  return 0
::method onPaletteDouble unguarded         -- added at the form's top left, below the last one
  i = self~newListBox(self~IDPAL)~selectedIndex
  if i < 1 then return 0
  self~canvas~placeKind = ""
  self~addKind(self~kinds[i], 8, 8)
  return 0
::method addKind unguarded
  use strict arg type, x, y
  if type~left(10) == "COMPONENT:" then return self~placeComponent(type~substr(11), x, y)
  signal on syntax name refused
  name = self~design~addControl(type, x, y)
  self~changed
  it = self~canvas~model~item(name)
  if it \== .nil then self~canvas~select(it)
  else self~showProperties(name)
  self~status(.OodUi~text("studio.added", name))
  return name
refused:
  self~status(condition("O")~message)
  return ""

/* ---- the canvas ---- */
::method canvasDrop unguarded
  use arg cv, kind, x, y
  self~addKind(kind, x, y)
::method canvasChanging unguarded         -- the design decides: setGeometry keeps controls in the form
  use arg cv, what, changes
  return .true
::method canvasChanged unguarded
  use arg cv, what, changes
  if what == "FORM" then do
    c = changes[1]
    self~bridge~apply("form", "w", c[3][3])
    self~bridge~apply("form", "h", c[3][4])
  end
  else do c over changes
    r = c[3]
    self~design~setGeometry(c[1]~id, r[1], r[2], r[3], r[4])
  end
  self~changed(.false)
  sel = self~canvas~selection
  if sel~items = 1 then self~showProperties(sel[1]~id)
  else self~showProperties("form")
  self~status(.OodUi~text("studio.moved", changes~items))
::method canvasSelected unguarded
  use arg cv, sel
  if sel~items = 1 then self~showProperties(sel[1]~id)
  else self~showProperties("form")
  if sel~items > 1 then self~status(.OodUi~text("studio.selected", sel~items))
::method canvasDelete unguarded
  use arg cv, items
  do it over items
    self~design~removeControl(it~id)
  end
  self~changed
  self~showProperties("form")
  self~status(.OodUi~text("studio.deleted", items~items))
::method canvasTrayChosen unguarded      -- a timer or menu item chosen in the tray: its properties (v0.52)
  use arg cv, id
  self~showProperties(id)
  self~status(.OodUi~text("studio.chosen", id))
  if self~design~getProp(id, "type") == "COMPONENT" then self~chosenComponent = id
::method canvasMarkChosen unguarded      -- a code mark: the control's first event with code, in the editor (DrDialog's)
  use arg cv, id
  d = self~design
  first = ""
  do ev over d~eventNames(id)~makeArray(" ")
    if ev \== "" then if d~getEventCode(id, ev) \== "" then do; first = ev; leave; end
  end
  it = cv~model~item(id)
  if it \== .nil then cv~select(it)
  if first == "" then return
  self~openCode(.array~of("EVENT", id, first))
::method canvasOpen unguarded             -- the code of the control's first event, in the editor
  use arg cv, item
  evs = self~design~eventNames(item~id)
  if evs == "" then do; self~status(.OodUi~text("studio.noEvents", item~id)); return; end
  self~openCode(.array~of("EVENT", item~id, evs~word(1)))
  self~editor~proxy~focus
::method showProperties unguarded
  use strict arg name
  self~grid~setProperties(self~bridge~properties(name))

/* ---- the grid ---- */
::method propertyChanging unguarded       -- the design decides; its reason is shown under the rows
  use arg grid, prop, new
  why = self~bridge~apply(prop~data, prop~name, new)
  if why \== "" then return why
  return .true
::method propertyChanged unguarded
  use arg grid, prop, old
  name = prop~data
  if prop~name == "name" & \name~caselessEquals("form") then do   -- renamed: the canvas item and the grid follow
    it = self~canvas~model~item(name)
    if it \== .nil then do; it~id = prop~value; it~data = prop~value; end
    name = prop~value
  end
  self~changed
  self~showProperties(name)
  if \name~caselessEquals("form") then self~grid~selectName(prop~name)
  self~status(.OodUi~text("studio.set", prop~name, name))

/* ---- code (phase 2): the tree of the form, its controls, their events and
   the form's methods; the editor holds one event's or method's code ---- */
::method fillTree unguarded               -- the tree built again from the design (and the explorer's form classes)
  expose treeItems treeShown
  if self~classMap~items > 0 then self~fillFormClasses
  tv = self~newTreeView(self~IDTREE)
  tv~deleteAll
  self~treeMap = .table~new
  treeItems = .table~new                  -- "EVENT|CTL|EV" or "METHOD|NAME" -> the item's handle
  treeShown = .table~new                  -- handle -> the label and weight it shows ("BOLD text")
  d = self~design
  self~treeOwner("form", .OodUi~text("studio.tree.form", d~getProp("form", "name")), "form")
  do c over d~controls
    self~treeOwner(c~name, .OodUi~text("studio.tree.control", c~name, self~bridge~kindLabel(c~type)), "control")
  end
  i = self~icon("methods")
  top = self~treeAdd(1, .OodUi~text("studio.tree.methods"), i, "EXPANDED")
  self~treeMap[top] = .array~of("METHODS", "", "")
  do m over d~methodNames~makeArray(" ")
    if m == "" then iterate
    parse value self~treeLabel(m, d~getMethod(m)) with weight label
    h = self~treeAdd(2, label, self~icon("method"), weight)
    self~treeMap[h] = .array~of("METHOD", m, "")
    treeItems["METHOD|"m~upper] = h
    treeShown[h] = weight label
  end
  h = self~treeAdd(2, .OodUi~text("studio.tree.newMethod"), self~icon("newMethod"), "")
  self~treeMap[h] = .array~of("NEWMETHOD", "", "")
::method treeOwner private               -- a form or control, its events under it (opened when one has code)
  expose treeItems treeShown
  use strict arg name, label, picture
  tv = self~newTreeView(self~IDTREE)
  d = self~design
  evs = d~eventNames(name)
  flags = ""
  do ev over evs~makeArray(" ")
    if ev \== "" then if d~getEventCode(name, ev) \== "" then flags = "EXPANDED"
  end
  top = self~treeAdd(1, label, self~icon(picture), flags)
  self~treeMap[top] = .array~of("OWNER", name, "")
  do ev over evs~makeArray(" ")
    if ev == "" then iterate
    parse value self~treeLabel(self~eventLabel(ev), d~getEventCode(name, ev)) with weight label
    h = self~treeAdd(2, label, self~eventIcon(weight), weight)
    self~treeMap[h] = .array~of("EVENT", name, ev)
    treeItems["EVENT|"name~upper"|"ev~upper] = h
    treeShown[h] = weight label
  end
::method treeImages private              -- the tree's pictures (tools/icons.rex draws them) in an image list; none if they cannot be read
  self~icons = .directory~new
  signal on syntax name noImages
  loc = filespec("location", .context~package~name)
  names = .array~of("form", "control", "event", "eventEmpty", "methods", "method", "newMethod", "library", "class")
  il = .ImageList~create(.Size~new(16, 16), .Image~toID(ILC_COLOR32), names~items, 0)
  found = .directory~new
  do n over names
    img = .Image~getImage(loc"icons/"n".ico", .Image~toID(IMAGE_ICON), .Size~new(16, 16), .Image~toID(LR_LOADFROMFILE))
    if img~isNull then return
    il~addIcon(img)
    found[n] = found~items
  end
  self~newTreeView(self~IDTREE)~setImageList(il, .Image~toID(TVSIL_NORMAL))
  self~newTreeView(self~IDCLASSES)~setImageList(il, .Image~toID(TVSIL_NORMAL))
  self~icons = found
noImages:
  return
::method treeAdd unguarded private       -- add(text at a level, picture, picture when selected, options): the picture left out when there is none
  use strict arg level, text, picture, opts
  a = .array~new
  a[level] = text
  if picture \== .nil then do; a[level + 1] = picture; a[level + 2] = picture; end
  if opts \== "" then a[level + 3] = opts
  return self~newTreeView(self~IDTREE)~sendWith("ADD", a)
::method icon unguarded                   -- a picture's index, or nothing (the tree shows none)
  use strict arg name
  i = self~icons[name]
  if i == .nil then return .nil
  return i
::method eventIcon unguarded              -- an event's picture by its weight: BOLD has code
  use strict arg weight
  if weight == "BOLD" then return self~icon("event")
  return self~icon("eventEmpty")
::method eventLabel unguarded             -- an event's name in words: Click, not CLICKED
  use strict arg ev
  t = .OodUi~text("studio.ev."ev~upper)
  if t~left(1) == "<" then t = ev~left(1)~upper || ev~substr(2)~lower
  return t
::method treeLabel unguarded              -- "BOLD label (n lines)" for code, "NOTBOLD label" for none
  use strict arg label, code
  code = code~changeStr("0d0a"x, "0a"x)
  if code~strip == "" then return "NOTBOLD" label
  do while code~right(1) == "0a"x
    code = code~left(code~length - 1)
  end
  n = code~countStr("0a"x) + 1
  if n = 1 then return "BOLD" .OodUi~text("studio.tree.line", label)
  return "BOLD" .OodUi~text("studio.tree.lines", label, n)
::method markTree unguarded               -- the open event's or method's item shown as the editor's code is now
  expose treeItems treeShown
  t = self~codeTarget
  if t == .nil | \var("TREEITEMS") then return
  if t[1] == "EVENT" then do
    h = treeItems["EVENT|"t[2]~upper"|"t[3]~upper]
    label = self~eventLabel(t[3])
  end
  else do
    h = treeItems["METHOD|"t[2]~upper]
    label = t[2]
  end
  if h == .nil then return
  shown = self~treeLabel(label, self~editor~text)
  if treeShown[h] == shown then return
  treeShown[h] = shown
  parse var shown weight text
  signal on syntax name unmarked
  if t[1] == "EVENT" then i = self~eventIcon(weight)
  else i = self~icon("method")
  a = .array~new
  a[1] = h; a[2] = text
  if i \== .nil then do; a[3] = i; a[4] = i; end
  a[5] = weight
  self~newTreeView(self~IDTREE)~sendWith("MODIFY", a)
unmarked:
  return
::method bufferLoaded unguarded           -- the editor's buffer: a new text (opened)
::method bufferChanged unguarded          -- the editor's buffer: typed into; the tree follows
  self~markTree
::method onTree unguarded
  use arg id, old, oldData, new
  w = self~treeMap[new]
  if w == .nil then return 0
  select
    when w[1] == "EVENT" then do            -- its control selected on the form too (the grid shows it)
      it = self~canvas~model~item(w[2])
      if it \== .nil then self~canvas~select(it)
      self~openCode(.array~of("EVENT", w[2], w[3]))
      if self~narrowView == "tree" then self~narrowShow("CODE")   -- (v0.96, a narrow window: from the outline to the code)
    end
    when w[1] == "METHOD" then do
      self~openCode(.array~of("METHOD", w[2]))
      if self~narrowView == "tree" then self~narrowShow("CODE")
    end
    when w[1] == "OWNER" then do            -- its events shown, and it selected on the form
      self~newTreeView(self~IDTREE)~expand(new)
      if w[2]~caselessEquals("form") then self~canvas~select(.nil)
      else do
        it = self~canvas~model~item(w[2])
        if it \== .nil then self~canvas~select(it)
        else self~showProperties(w[2])
      end
    end
    when w[1] == "NEWMETHOD" then self~newMethod
    otherwise nop
  end
  return 0
::method newMethod unguarded              -- a name asked for, then its (empty) code opened
  name = .InputBox~new(.OodUi~text("studio.newMethodPrompt"), .OodUi~text("studio.tree.newMethod"))~execute
  if name == "" | name == .nil then return
  name = name~strip
  signal on syntax name refused
  self~design~setMethod(name, "return")
  self~changed
  self~openCode(.array~of("METHOD", name))
  return
refused:
  self~status(condition("O")~message)
::method openCode unguarded               -- the editor holds this event's or method's code (the one before kept)
  use strict arg target
  self~commitCode
  d = self~design
  if target[1] == "EVENT" then do
    code = d~getEventCode(target[2], target[3])
    args = d~eventArgs(target[2], target[3])
    head = "::method" d~methodName(target[2], target[3])
    if args \== "" then head = head "-- use arg" args
    if d~getEventThread(target[2], target[3]) == "background" then head = head .OodUi~text("studio.tree.ownThread")
  end
  else do
    code = d~getMethod(target[2])
    head = "::method" target[2]
  end
  self~codeTarget = target
  self~editor~setText(code)
  self~editor~after
  self~showFlow
  self~checkCode                           -- the plugins' findings on it (v0.54)
  self~status(head)
  self~narrowLoad                          -- (v0.96, a narrow window: its plain field shows the same)
::method commitCode unguarded             -- what the editor holds, kept in the design: .true if kept
  t = self~codeTarget
  if t == .nil then return .true
  self~narrowTyped                         -- (v0.96, a narrow window: what was typed in its plain field)
  code = self~editor~text
  d = self~design
  signal on syntax name refused
  if t[1] == "EVENT" then do
    if code == d~getEventCode(t[2], t[3]) then return .true
    d~setEventCode(t[2], t[3], code)
  end
  else do
    if code == d~getMethod(t[2]) then return .true
    d~setMethod(t[2], code)
  end
  self~dirty = .true
  self~design~noteChange
  self~showTitle
  self~bridge~chrome(self~canvas~model)    -- the code marks follow (v0.52)
  self~canvas~redraw
  self~checkCode                           -- and the findings (v0.54)
  return .true
refused:
  self~status(condition("O")~message)
  return .false
::method closeCode unguarded              -- the editor emptied, nothing open (a new or another design)
  self~commitCode
  self~codeTarget = .nil
  self~editor~setText("")
  self~editor~after
  self~narrowLoad                          -- (v0.97: the narrow window's plain field is emptied with it)
  self~flow = .nil
  self~chart~setGraph(.OodFlowGraph~new)
  self~traceAt = 0
::method scopeCode unguarded private      -- the editor knows ooRexx, and the form's own methods for completion
  expose codeScope
  codeScope = oodUseRexx(self~editor)
  signal on syntax name noScope
  codeScope~read(self~design~generate)
noScope:
  return

/* ---- the page's panels, as dialogs: Program, All code, Insert, the thread,
   Variables, Shared scope, Libraries (::requires), the examples ---------- */
::method onProgram unguarded              -- the ooRexx this design writes, to read
  if \self~commitCode then return
  d = self~design
  .OodTextViewDlg~new(d~getProp("form", "name")".rex", d~generate, "rexx")~execute("SHOWTOP")
::method onAllCode unguarded              -- every event and method, to read straight through
  if \self~commitCode then return
  t = ""
  do line over self~design~allCode~makeArray("0a"x)
    if line~left(2) == "@@" then do
      parse var line "@@" "09"x what "09"x owner "09"x ev "09"x meth "09"x thread
      head = "::method" meth
      if what == "EVENT" then do
        head = head "  --" owner ev
        if thread == "background" then head = head .OodUi~text("studio.tree.ownThread")
      end
      if t \== "" then t = t || "0a"x
      t = t || head || "0a"x
    end
    else t = t || "  " || line || "0a"x
  end
  .OodTextViewDlg~new(.OodUi~text("studio.allCode.title"), t, "rexx")~execute("SHOWTOP")
::method onInsert unguarded               -- an action on a control, at the caret
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  names = .array~of("form")
  do c over self~design~controls
    names~append(c~name)
  end
  first = 1
  if self~codeTarget[1] == "EVENT" then do i = 1 to names~items
    if names[i]~caselessEquals(self~codeTarget[2]) then first = i
  end
  dlg = .OodInsertDlg~new(self~design, names, first)
  dlg~execute("SHOWTOP")
  code = dlg~chosen
  if code == "" then return
  ed = self~editor                        -- as a line of its own, as the page inserts it
  s = ed~sel
  a = s~start
  atLineStart = (a = 1)
  if \atLineStart then atLineStart = (ed~buffer~text~substr(a - 1, 1) == "0a"x)
  if \atLineStart then code = "0a"x || code
  ed~edit(s~start, s~end, code || "0a"x)
  ed~after
  ed~proxy~focus
  self~status(.OodUi~text("studio.inserted", code~changeStr("0a"x, " ")))
::method onThread unguarded               -- the open event on its own thread, or back on the dialog's
  t = self~codeTarget
  if t == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  if t[1] \== "EVENT" then do; self~status(.OodUi~text("studio.threadEventsOnly")); return; end
  if \self~commitCode then return
  d = self~design
  if d~getEventCode(t[2], t[3]) == "" then do; self~status(.OodUi~text("err.thread.noCode")); return; end
  now = "background"
  if d~getEventThread(t[2], t[3]) == "background" then now = "ui"
  signal on syntax name refused
  got = d~setEventThread(t[2], t[3], now)
  self~dirty = .true
  self~showTitle
  if got == "timer" then self~status(.OodUi~text("studio.threadTimer"))
  else if now == "background" then self~status(.OodUi~text("thread.nowBg", t[2], t[3]))
  else self~status(.OodUi~text("thread.nowUi", t[2], t[3]))
  return
refused:
  self~status(condition("O")~message)
::method onVariables unguarded            -- the dialog's attributes: name = first value
  m = .OodStudioListModel~new(self~design, "setVar", "removeVar", "varNames")
  .OodNameValueDlg~new(.OodUi~text("side.variables") .OodUi~text("side.variables.hint"), m, .OodUi~text("var.value.tip"))~execute("SHOWTOP")
  if m~changed then self~changed
::method onShared unguarded               -- sharedScope: name = a Rexx expression, made once in init
  m = .OodStudioListModel~new(self~design, "setShared", "removeShared", "sharedNames")
  .OodNameValueDlg~new(.OodUi~text("side.shared") "(expose sharedScope)", m, .OodUi~text("shared.value.tip"))~execute("SHOWTOP")
  if m~changed then self~changed
::method onRequires unguarded             -- the program's ::requires besides ooDialog.cls
  m = .OodStudioListModel~new(self~design, "addRequire", "removeRequire", "requireNames")
  .OodNameValueDlg~new(.OodUi~text("side.libraries") "(::requires)", m, .OodUi~text("studio.requires.hint"), .true)~execute("SHOWTOP")
  if m~changed then do
    self~changed
    self~fillClasses
  end
::method onWire unguarded                 -- a Wire application, in the Wire studio (the wire plugin)
  f = fileNameDialog("*.wire", self~hwnd, "Wire definitions (*.wire;*.xml)"'0'x"*.wire;*.xml"'0'x"All files"'0'x"*.*"'0'x, "LOAD")
  if f == "" | f == 0 then return
  self~openWire(f)
::method openWire unguarded               -- the Wire studio's class is loaded only now: the designer needs no Wire to start
  use strict arg f
  signal on syntax name noWire
  pkg = .context~package~loadPackage("OodWireStudio.cls")
  w = pkg~findClass("OodWireStudio")~new(f)
  signal off syntax
  self~status(.OodUi~text("studio.wireOpened", f))
  w~execute("SHOWTOP")
  return .true
noWire:
  c = condition("O")
  why = c~at("MESSAGE")
  a = c~at("ADDITIONAL")
  if c~at("CODE") == 88.900 & a \== .nil then why = a~makeString("L", " ")
  self~status(.OodUi~text("studio.noWire", why))
  return .false
::method onExample unguarded              -- one of the examples, opened as a new design (Save asks where)
  names = .array~of("Calculator", "Threads", "Contacts", "Gadgets", "ContactsDE", "People", "Mover", "Platformer")
  keys = .array~of("calculator", "threads", "contacts", "gadgets", "contactsDE", "people", "mover", "platformer")
  labels = .array~new
  do k over keys
    labels~append(.OodUi~text("ex."k))
  end
  dlg = .OodPickDlg~new(.OodUi~text("studio.example.title"), labels)
  dlg~execute("SHOWTOP")
  i = dlg~chosen
  if i = 0 then return
  folder = self~exampleFolder
  if folder == .nil then do                -- beside the studio (as the page has them), else the site's (the source)
    here = filespec("location", .context~package~name)
    folder = here"examples/"
    if \SysFileExists(folder || names[i]".rex") then folder = here"../site/examples/"
  end
  f = folder || names[i]".rex"
  if \self~openFile(f) then return
  self~path = ""
  self~dirty = .true
  self~showTitle
  with = self~exampleFiles(folder)
  if with == "" then self~status(.OodUi~text("studio.exampleOpened", labels[i]))
  else self~status(.OodUi~text("studio.exampleFiles", labels[i], with, self~runFolder))
-- what an example runs with (a bound form's class, the SQL its database is made
-- from) put where it will run, never over a file that is there; the names put (v0.81)
::method exampleFiles unguarded private
  use strict arg folder
  need = .array~new
  of = self~design~getProp("form", "objectfile")
  if of \== "" then need~append(of)
  do spec over self~design~getProp("form", "databases")~space~makeArray(" ")
    parse var spec "=" path
    if path~pos("/") = 0 & path~pos("\") = 0 & path~pos(":") = 0 then need~append(path".sql")
  end
  out = .array~new
  dir = self~runFolder
  do f over need
    if SysFileExists(dir || f) then iterate
    from = folder || f
    if \SysFileExists(from) then from = folder"../../data/"f    -- (the source: its data/)
    if SysFileExists(from) then if SysFileCopy(from, dir || f) = 0 then out~append(f)
  end
  return out~makeString("L", ", ")

/* ---- the class explorer ---- */
::method fillClasses unguarded private    -- every group: this form's classes, each library's, ooRexx's
  expose formGroup
  tv = self~newTreeView(self~IDCLASSES)
  tv~deleteAll
  self~classMap = .table~new
  self~explorer~readForm(self~formProgram)
  do g over self~explorer~groups
    pic = "library"
    flags = ""
    if g["KEY"] == "FORM" then do; pic = "form"; flags = "EXPANDED"; end
    h = self~classAdd("ROOT", "LAST", g["LABEL"], pic, flags)
    if g["KEY"] == "FORM" then formGroup = h
    self~classMap[h] = .array~of("GROUP", g["LABEL"], "", .true)
    do c over g["CLASSES"]
      k = self~classAdd(h, "LAST", self~classLabel(g, c), "class", "")
      self~classMap[k] = .array~of("CLASS", c, "", .false)
    end
  end
::method fillFormClasses unguarded private   -- this form's group built again (its program changed)
  expose formGroup
  tv = self~newTreeView(self~IDCLASSES)
  signal on syntax name rebuild
  tv~delete(formGroup)
  self~explorer~readForm(self~formProgram)
  g = self~explorer~groups[1]
  formGroup = self~classAdd("ROOT", "FIRST", g["LABEL"], "form", "EXPANDED")
  self~classMap[formGroup] = .array~of("GROUP", g["LABEL"], "", .true)
  do c over g["CLASSES"]
    k = self~classAdd(formGroup, "LAST", self~classLabel(g, c), "class", "")
    self~classMap[k] = .array~of("CLASS", c, "", .false)
  end
  return
rebuild:
  self~fillClasses
::method classLabel unguarded private     -- a form class with what it subclasses: "Shop (UserDialog)"
  use strict arg group, name
  if group["KEY"] \== "FORM" then return name
  info = self~explorer~classInfo(name)
  if info == .nil then return name
  if info["SUPER"] == "" then return name
  return .OodUi~text("studio.cx.from", name, info["SUPER"])
::method formProgram unguarded private    -- the design's program, or "" if it cannot be generated now
  signal on syntax name none
  return self~design~generate
none:
  return ""
::method classAdd unguarded private      -- insert(parent, after, text, picture, picture, options), the picture left out when there is none
  use strict arg parent, after, text, picture, opts
  a = .array~new
  a[1] = parent; a[2] = after; a[3] = text
  i = self~icon(picture)
  if i \== .nil then do; a[4] = i; a[5] = i; end
  if opts \== "" then a[6] = opts
  return self~newTreeView(self~IDCLASSES)~sendWith("INSERT", a)
::method onClasses unguarded             -- SELCHANGED in the explorer: a class shows its methods; a method its signature (a form method opens)
  use arg id, old, oldData, new
  w = self~classMap[new]
  if w == .nil then return 0
  x = self~explorer
  select
    when w[1] == "GROUP" then do
      self~newTreeView(self~IDCLASSES)~expand(new)
      self~status(w[2])
    end
    when w[1] == "CLASS" then do
      info = x~classInfo(w[2])
      if info == .nil then return 0
      if \w[4] then do                   -- its methods, the first time it is chosen
        w[4] = .true
        do m over x~methodsOf(w[2])
          pic = "method"
          k = self~classAdd(new, "LAST", self~methodLabel(m), pic, "")
          self~classMap[k] = .array~of("METHOD", w[2], m, .true)
        end
        self~newTreeView(self~IDCLASSES)~expand(new)
      end
      self~status(.OodUi~text("studio.cx.from", info["TEXT"], info["FROM"]))
    end
    when w[1] == "METHOD" then do
      m = w[3]
      sig = w[2]"~"m["SIG"]
      if m["KIND"] == "CLASS" then sig = "."w[2]"~"m["SIG"]
      t = .nil
      if m["LINE"] > 0 then t = self~targetOf(m["NAME"])
      if t \== .nil then do
        self~openCode(t)
        self~status(sig)
      end
      else if m["LINE"] > 0 then self~status(.OodUi~text("studio.cx.generated", sig))
      else self~status(sig)
    end
    otherwise nop
  end
  return 0
::method methodLabel unguarded private   -- name, or name (class), or name (attribute)
  use strict arg m
  select
    when m["KIND"] == "CLASS" then return m["NAME"] .OodUi~text("studio.cx.classMethod")
    when m["KIND"] == "ATTRIBUTE" then return m["NAME"] .OodUi~text("studio.cx.attribute")
    otherwise return m["NAME"]
  end

/* ---- run and trace (phase 3) ---- */
::method openMethod unguarded             -- the generated method name of what the editor holds, or ""
  t = self~codeTarget
  if t == .nil then return ""
  if t[1] == "EVENT" then return self~design~methodName(t[2], t[3])
  return t[2]
::method targetOf unguarded               -- a generated method's name -> what the editor would hold, or .nil
  use strict arg where
  d = self~design
  do c over d~controls
    do ev over d~eventNames(c~name)~makeArray(" ")
      if ev \== "" then if d~methodName(c~name, ev)~caselessEquals(where) then return .array~of("EVENT", c~name, ev)
    end
  end
  do ev over d~eventNames("form")~makeArray(" ")
    if ev \== "" then if d~methodName("form", ev)~caselessEquals(where) then return .array~of("EVENT", "form", ev)
  end
  do m over d~methodNames~makeArray(" ")
    if m~caselessEquals(where) then return .array~of("METHOD", m)
  end
  return .nil
::method showFlow unguarded               -- the chart of the code the editor holds, its breakpoints marked
  if self~codeTarget == .nil then return
  m = self~openMethod
  f = .OodCodeFlow~new(self~editor~text, m)
  self~flow = f
  do b over self~sink~breaksIn(m)
    n = f~graph~node(b)
    if n \== .nil then if \n~breakpoint then n~toggleBreakpoint
  end
  self~liveNode = .nil
  self~chart~setGraph(f~graph)
  if f~error \== "" then self~status(f~error)
::method flowEvent unguarded              -- the chart's listener: a click goes to the block's line; a breakpoint is kept
  use arg chart, event, node, detail
  if self~tabKind == "OVERVIEW" then return self~overviewEvent(event, node)   -- (a form on the overview, v0.60)
  if self~tabKind == "PLUGIN" then do                                         -- (a plugin view's graph, v0.64)
    if self~viewGraphShown then self~viewGraphEvent(event, node)
    return
  end
  if node == .nil | self~flow == .nil then return
  if \datatype(node~id, "W") then return
  select
    when event == "CLICK" then do
      line = self~flow~lineOf(node~id)
      if line > 0 then self~editor~gotoLine(line)
      self~status(.OodUi~text("studio.block", node~id, line))
    end
    when event == "COMMAND" & detail == "break" then do     -- (the chart toggles the node itself after telling)
      on = self~sink~toggle(self~openMethod, node~id)
      self~breakStatus(on, node~id)
    end
    otherwise nop
  end
::method breakStatus private
  use strict arg on, id
  line = self~flow~lineOf(id)
  if on then self~status(.OodUi~text("studio.breakSet", id, line))
  else self~status(.OodUi~text("studio.breakGone", id, line))
::method onToggleBreak unguarded           -- the block chosen on the chart, else the one on the caret's line
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  self~commitCode
  if self~flow == .nil | self~flow~source~code \== self~editor~text then self~showFlow
  id = 0
  sel = self~chart~selected
  if sel \== .nil then if datatype(sel~id, "W") then id = sel~id
  if id = 0 then do
    ed = self~editor
    line = ed~buffer~posOf(ed~sel~caret)[1]
    id = self~flow~blockAt(line)
    if id = 0 then do; self~status(.OodUi~text("studio.noBlock", line)); return; end
  end
  on = self~sink~toggle(self~openMethod, id)
  n = self~flow~graph~node(id)
  if n \== .nil then if n~breakpoint \== on then n~toggleBreakpoint
  self~chart~redraw
  self~breakStatus(on, id)
::method onClearBreaks unguarded
  self~sink~clearBreaks
  if self~flow \== .nil then do n over self~flow~graph~nodes
    if n~breakpoint then n~toggleBreakpoint
  end
  self~chart~redraw
  self~status(.OodUi~text("studio.breaksCleared"))
/* ---- components (v0.57; docs/PREPACKAGED.md): prepackaged elements from the
   plugins -- a logon panel, a mainframe screen -- placed as members and an
   object in the tray, set up by their plugins' builders, their endpoints in
   the data map and checked against the form's residency ---- */
::attribute chosenComponent                 -- the component last chosen in the tray ("" none)
::method componentShelf unguarded           -- the shelf of the plugins' components, or .nil
  expose componentShelf
  if var("componentShelf") then return componentShelf
  signal on syntax name noShelf
  componentShelf = .OodComponentShelf~new(self~agentPluginFolder)
  return componentShelf
noShelf:
  componentShelf = .nil
  return .nil
::method paletteEntries unguarded           -- the kinds, then the components ("COMPONENT:id")
  out = self~bridge~paletteKinds
  sh = self~componentShelf
  if sh \== .nil then do e over sh~entries
    out~append("COMPONENT:"e["ID"])
  end
  return out
::method paletteLabel unguarded
  use strict arg t
  if t~left(10) \== "COMPONENT:" then return self~bridge~kindLabel(t)
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage~left(2)
  return .OodUi~text("studio.componentEntry", self~componentShelf~label(t~substr(11), lang))
::method placeComponent unguarded            -- the component's members and object, then its builder
  use strict arg id, x, y
  sh = self~componentShelf
  if sh == .nil then return ""
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage~left(2)
  signal on syntax name refused
  name = sh~place(self~design, id, x, y, lang)
  signal off syntax
  self~changed
  self~chosenComponent = name
  self~showProperties(name)
  self~status(.OodUi~text("studio.componentPlaced", name))
  if sh~entry(id)~hasIndex("BUILDER") then self~openBuilder(name)
  return name
refused:
  self~status(condition("O")~message)
  return ""
::method openBuilder unguarded               -- the component's own builder, from its plugin
  use strict arg name
  id = self~design~getProp(name, "component")
  signal on syntax name refused
  p = self~plugins~enable(self~componentShelf~entry(id)["PLUGIN"])
  dlg = p~builder(self, name)
  signal off syntax
  dlg~execute("SHOWTOP")
  return 0
refused:
  self~status(condition("O")~message)
  return 0
::method componentChanged unguarded          -- (a builder) the component's settings or members changed
  use strict arg name
  self~changed
  self~showProperties(name)
  self~status(.OodUi~text("studio.componentSet", name))
::method componentInFocus unguarded private  -- the component chosen in the tray, else the first one ("" none)
  d = self~design
  c = self~chosenComponent
  if c \== .nil, c \== "CHOSENCOMPONENT", c \== "" then if d~hasControl(c) then return c
  comps = d~components
  if comps~items = 0 then return ""
  return comps[1]~name
::method onComponentSetup unguarded
  name = self~componentInFocus
  if name == "" then do; self~status(.OodUi~text("studio.noComponent")); return 0; end
  return self~openBuilder(name)
::method onDataMap unguarded                 -- every endpoint: what flows, where it goes, how it is protected
  .OodDataMapDlg~new(self~design)~execute("SHOWTOP")
  return 0
::method prepareComponents unguarded private -- the runtimes beside the design's program; the estate's files reachable
  use strict arg dir
  sh = self~componentShelf
  if sh == .nil then return .OodUi~text("studio.noShelf")
  plugins = self~agentPluginFolder
  if \plugins~left(4)~caselessEquals("http") then do
    if value("ESTATE_PACKAGES", , "ENVIRONMENT") == "", SysIsFileDirectory(plugins"/estate") then
      call value "ESTATE_PACKAGES", .File~new(plugins"/estate")~absolutePath, "ENVIRONMENT"
  end
  else do                                    -- the page: each plugin's files written here first, by enabling it
    signal on syntax name refused
    do c over self~design~components
      self~plugins~enable(sh~entry(c~prop("component"))["PLUGIN"])
    end
    signal off syntax
    if value("ESTATE_PACKAGES", , "ENVIRONMENT") == "" then call value "ESTATE_PACKAGES", "/home/rexx/plugins/estate", "ENVIRONMENT"
    sh = .OodComponentShelf~new("/home/rexx/plugins")
  end
  return sh~prepare(self~design, dir)
refused:
  return condition("O")~message

/* ---- libraries from providers (v0.56): the page's Libraries panel.  The shelf is
   the Object Editor's (LibraryProviders.cls); installed files go in lib/ beside
   the design, so a run finds them by its ::requires. ---- */
::method shelf unguarded                   -- the shelf, or .nil (and why, in the status line)
  expose shelf
  if var("shelf") then if shelf \== .nil then return shelf
  signal on syntax name noShelf
  .context~package~loadPackage("LibraryProviders.cls")
  folder = self~runFolder~strip("T", .File~separator)
  shelf = .OxLibraryShelf~new(folder"/lib")
  local = value("OOD_LOCAL_LIBRARIES", , "ENVIRONMENT")    -- your own files first
  if local == "" then local = value("HOME", , "ENVIRONMENT")"/ood-libraries"
  shelf~register(.OxLocalProvider~new("local", .OodUi~text("libs.localTitle"), local))
  estate = value("ESTATE_PACKAGES", , "ENVIRONMENT")       -- an Alchemy checkout on this computer
  if estate \== "" then if SysIsFileDirectory(estate) then
    shelf~register(.OxLocalProvider~new("estate", .OodUi~text("libs.estateTitle"), estate))
  idx = .context~package~findProgram("catalogue/alchemy.idx")
  if idx == .nil then idx = ""
  shelf~register(.OxAlchemyProvider~new(idx))              -- (over the network: where ADDRESS FETCH is)
  return shelf
noShelf:
  self~status(.OodUi~text("studio.noLibraries", condition("O")~message))
  shelf = .nil
  return .nil
::method onLibraries unguarded
  sh = self~shelf
  if sh == .nil then return
  dlg = .OodLibrariesDlg~new(self, sh)
  dlg~execute("SHOWTOP")
::method useLibrary unguarded              -- (the dialog) an installed file's ::requires in the design
  use strict arg path
  req = self~shelf~requiresName(path, self~runFolder~strip("T", .File~separator))
  signal on syntax name refused
  self~design~addRequire(req)
  signal off syntax
  self~dirty = .true
  self~showTitle
  return req
refused:
  c = condition("O")
  if c~message~caselessPos("already") > 0 then return req
  raise propagate
/* ---- graph editing (v0.56): the page's block palette, Change, Wrap in do...end, Delete ---- */
::method chosenBlock private               -- the block chosen on the graph, else the one on the caret's line; 0: none
  self~commitCode
  if self~flow == .nil | self~flow~source~code \== self~editor~text then self~showFlow
  sel = self~chart~selected
  if sel \== .nil then if datatype(sel~id, "W") then return sel~id
  ed = self~editor
  return self~flow~blockAt(ed~buffer~posOf(ed~sel~caret)[1])
::method graphApply private                -- the graph operation's code in the editor (undoable), kept, drawn again
  use strict arg code, done, arg1 = ""
  ed = self~editor
  was = ed~text
  if code \== was then do
    ed~edit(1, ed~buffer~text~length + 1, code)
    ed~after
    a = was~makeArray("0a"x); b = code~makeArray("0a"x)   -- the caret on the first line that changed
    line = 1
    do while line <= a~items & line <= b~items
      if a[line] \== b[line] then leave
      line += 1
    end
    ed~gotoLine(min(line, max(b~items, 1)))
  end
  self~commitCode
  self~showFlow
  self~status(.OodUi~text(done, arg1))
::method graphRefused private
  use strict arg c
  self~status(c~message)
::method onBlockInsert unguarded            -- a block from the page's palette, after the chosen block (else at the end)
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  id = self~chosenBlock
  g = self~flow~source
  if g~error \== "" then do; self~status(.OodUi~text("graph.mendFirst")); return; end
  parent = 0; slot = "body"; index = g~children(0, "body")~items + 1
  if id > 0 then do                       -- after it; inside it, at the end, when it takes no neighbour (a THEN's DO)
    n = g~nodes[id]
    if \g~isBody(n["PARENT"], n["SLOT"]) & g~isBody(id, "body") then do
      parent = id; slot = "body"; index = g~children(id, "body")~items + 1
    end
    else do
      parent = n["PARENT"]; slot = n["SLOT"]
      index = g~children(parent, slot)~index(id) + 1
    end
  end
  dlg = .OodBlockDlg~new(id)
  dlg~execute("SHOWTOP")
  text = dlg~chosen
  if text == "" then return
  signal on syntax name refused
  code = g~insertCode(parent, slot, index, text)
  signal off syntax
  self~graphApply(code, "graph.inserted")
  return
refused:
  self~graphRefused(condition("O"))
::method onBlockChange unguarded            -- a new text for the chosen block's header
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  id = self~chosenBlock
  if id = 0 then do; self~status(.OodUi~text("studio.noBlockHere")); return; end
  g = self~flow~source
  dlg = .OodBlockDlg~new(id, g~headerText(id)~strip)
  dlg~execute("SHOWTOP")
  text = dlg~chosen
  if text == "" then return
  signal on syntax name refused
  code = g~replaceCode(id, text)
  signal off syntax
  self~graphApply(code, "graph.changed")
  return
refused:
  self~graphRefused(condition("O"))
::method onBlockWrap unguarded              -- a THEN or ELSE's one instruction made a do...end block
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  id = self~chosenBlock
  if id = 0 then do; self~status(.OodUi~text("studio.noBlockHere")); return; end
  g = self~flow~source
  n = g~nodes[id]
  if wordpos(n["KIND"], "if when") > 0 then do   -- an IF or WHEN chosen (its line): its THEN, else its ELSE, not yet a DO
    do s over .array~of("then", "else")
      k = g~children(id, s)
      if k~items > 0 then if g~nodes[k[1]]["KIND"] \== "do" then do
        id = k[1]; n = g~nodes[id]; leave
      end
    end
  end
  if wordpos(n["SLOT"], "then else") = 0 | n["KIND"] == "do" then do
    self~status(.OodUi~text("graph.wrap.tip")); return
  end
  signal on syntax name refused
  code = g~wrapCode(id)
  signal off syntax
  self~graphApply(code, "graph.wrapped")
  return
refused:
  self~graphRefused(condition("O"))
::method onBlockDelete unguarded
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.noCode")); return; end
  id = self~chosenBlock
  if id = 0 then do; self~status(.OodUi~text("studio.noBlockHere")); return; end
  signal on syntax name refused
  code = self~flow~source~deleteCode(id)
  signal off syntax
  self~graphApply(code, "graph.deleted")
  return
refused:
  self~graphRefused(condition("O"))
/* ---- the database side (v0.51): the database plugin, loaded only when wanted ---- */
::method databasePlugin unguarded         -- the plugin, or .nil (and why, in the status line)
  expose dbPlugin
  if var("dbPlugin") then if dbPlugin \== .nil then return dbPlugin
  signal on syntax name noPlugin
  pkg = .context~package~loadPackage("DatabasePlugin.cls")
  dbPlugin = pkg~findClass("DatabasePlugin")~new("database")
  return dbPlugin
noPlugin:
  self~status(.OodUi~text("studio.noDatabase", condition("O")~at("MESSAGE")))
  return .nil
::method runFolder unguarded              -- where a run's program is: beside the design's file, or here
  if self~path \== "" then return .File~new(self~path)~absoluteFile~parent || .File~separator
  return directory() || .File~separator
::method onDatabaseLab unguarded          -- ChatGPT's native Database Lab, on a disposable root
  p = self~databasePlugin
  if p == .nil then return
  root = self~labRoot
  if root == "LABROOT" | root == .nil | root == "" then do
    tmp = value("TMPDIR", , "ENVIRONMENT")
    if tmp == "" then tmp = "/tmp"
    root = SysTempFileName(tmp"/ood-dblab-?????")
    self~labRoot = root
  end
  signal on syntax name noLab
  dlg = p~labDialog(root)
  signal off syntax
  self~status(.OodUi~text("studio.dblabOpened", root))
  dlg~execute("SHOWTOP")
  return
noLab:
  c = condition("O")
  why = c~at("MESSAGE")
  a = c~at("ADDITIONAL")
  if c~at("CODE") == 88.900 & a \== .nil then why = a~makeString("L", " ")
  self~status(.OodUi~text("studio.noDatabase", why))
/* ---- Code, Graph, Both (v0.52): the page's three views of the open method ---- */
::method onViewCode unguarded
  self~setView("CODE")
::method onViewGraph unguarded
  self~setView("GRAPH")
::method onViewBoth unguarded
  self~setView("BOTH")
::method setView unguarded
  expose menuBar
  use strict arg mode
  sp = self~codeGraph
  select
    when mode == "CODE" then do; sp~minSecond = 0; sp~minFirst = 120; sp~ratio = 1; end
    when mode == "GRAPH" then do; sp~minFirst = 0; sp~minSecond = 80; sp~ratio = 0; end
    otherwise do; sp~minFirst = 120; sp~minSecond = 80; sp~ratio = 0.6; end
  end
  sp~position = .nil
  self~viewMode = mode
  self~splitter~relayout
  signal on syntax name noCheck
  do id over .array~of(366, 367, 368); menuBar~uncheck(id); end
  menuBar~check(wordPos(mode, "CODE GRAPH BOTH") + 365)
noCheck:
  self~status(.OodUi~text("studio.view." || mode~lower))
/* ---- languages (v0.55: the page's Strings panel, its language view, the
   designer's own language) ---- */
::method designChanged unguarded           -- (the Strings dialog) the design's texts or languages changed
  self~changed
::method onStrings unguarded
  self~commitCode
  .OodStringsDlg~new(self)~execute("SHOWTOP")
  return 0
::method onNextLanguage unguarded          -- the form shown, and run, in the design's next language
  langs = self~design~languages
  if langs~items < 2 then do; self~status(.OodUi~text("studio.noLangs")); return 0; end
  cur = self~bridge~lang
  if cur == .nil | cur == "LANG" then cur = ""
  i = langs~index(cur)
  if i == .nil then i = 1
  i = i // langs~items + 1
  if i = 1 then self~bridge~lang = ""
  else self~bridge~lang = langs[i]
  self~bridge~syncModel(self~canvas~model)
  self~canvas~refresh
  if i = 1 then self~status(.OodUi~text("studio.shownBase", langs[1]))
  else self~status(.OodUi~text("studio.shownIn", langs[i]))
  return 0
::method onUiLanguage unguarded            -- the designer's own language: the next it has
  have = .OodUi~languages~space~makeArray(" ")
  cur = .OodUi~current~nlsLanguage~left(2)
  i = have~index(cur)
  if i == .nil then i = 0
  next = have[i // have~items + 1]
  .OodUi~use(next)
  self~relabelMenu
  lb = self~newListBox(self~IDPAL)
  lb~deleteAll
  do t over self~kinds; lb~add(self~paletteLabel(t)); end
  self~newPushButton(self~IDPREV)~setText(.OodUi~text("studio.stepPrev"))
  self~newPushButton(self~IDNEXT)~setText(.OodUi~text("studio.stepNext"))
  self~fillTree
  self~showProperties("form")
  self~bridge~syncModel(self~canvas~model)
  self~canvas~refresh
  self~showTitle
  self~status(.OodUi~text("studio.uiLangSet", next))
  return 0

/* ---- the repository (v0.55: the page's Repository...) ---- */
::method onRepository unguarded
  self~commitCode
  signal on syntax name noHost
  host = self~plugins
  signal off syntax
  if host~enabledFor("scm") == "" then do; self~status(.OodUi~text("studio.repoNoPlugin")); return 0; end
  .OodRepoDlg~new(self, host)~execute("SHOWTOP")
  return 0
noHost:
  self~status(refusalText(condition("O")))
  return 0
::method repoText unguarded               -- (the Repository dialog) the program the design writes
  self~commitCode
  return self~design~generate
::method repoOpen unguarded               -- (the Repository dialog) a text from the repository as the design: .true if it is one
  use strict arg name, text
  signal on syntax name notDesign
  d = .OodDesign~fromSource(text)
  signal off syntax
  e = self~project~formNamed(d~getProp("form", "name"))   -- (v0.60) a version of a form the project has: in its place, on its tab;
  if e \== .nil then do                        -- another form: on a tab of its own
    self~openTab("FORM", e)
    self~replaceFormDesign(d)
  end
  else self~formTabFor(d, "")
  self~setDirtyQuiet(.false)
  self~showTitle
  self~status(.OodUi~text("studio.repoOpened", name))
  return .true
notDesign:
  return .false

/* ---- the programmer's tools and the comparison (v0.90) ---- */
::method editorCommands                   -- the Editor menu: a text's key and the editor's command; "-": a line
  return .array~of(.array~of("ed.full", "FULL"), .array~of("ed.findFiles", "findInFiles"), .array~of("ed.nextResult", "nextResult"), .array~of("ed.definition", "definition"), -
    .array~of("ed.uses", "uses"), .array~of("ed.rename", "rename"), .array~of("ed.names", "names"), .array~of("ed.back", "goBack"), .array~of("ed.file", "FILE"), .array~of("-"), -
    .array~of("ed.goto", "gotoLine"), .array~of("ed.bracket", "gotoBracket"), -
    .array~of("ed.duplicate", "duplicateLines"), .array~of("ed.deleteLines", "deleteLines"), .array~of("ed.up", "moveLinesUp"), -
    .array~of("ed.down", "moveLinesDown"), .array~of("ed.join", "joinLines"), .array~of("ed.comment", "toggleComment"), -
    .array~of("ed.sort", "sortLines"), .array~of("ed.unique", "uniqueLines"), .array~of("ed.trim", "trimLines"), .array~of("-"), -
    .array~of("ed.column", "columnMode"), .array~of("ed.numbers", "insertNumbers"), .array~of("ed.nextSame", "selectNextSame"), -
    .array~of("ed.allSame", "selectAllSame"), .array~of("ed.fold", "toggleFold"), .array~of("ed.foldAll", "foldAll"), -
    .array~of("ed.unfoldAll", "unfoldAll"), .array~of("ed.matches", "foldMatches"), .array~of("-"), .array~of("ed.mark", "toggleBookmark"), -
    .array~of("ed.nextMark", "nextBookmark"), .array~of("ed.record", "recordMacro"), .array~of("ed.play", "playMacro"))
::method onEditorCommand unguarded        -- on the editor the person was in last
  use arg id
  c = self~editorCommands[id - 429]
  if c[2] == "FILE" then return self~editFile
  if c[2] == "FULL" then return self~editFull
  ed = self~editor
  if self~lastEditor == "DOC" then ed = self~docEditor
  ed~proxy~focus
  ed~run(c[2])
  return 0
::method editorNote unguarded             -- (an editor tells) column mode, a macro
  use arg ed, what
  select
    when what == "COLUMN" then do
      if ed~columnMode then self~status(.OodUi~text("ed.columnOn"))
      else self~status(.OodUi~text("ed.columnOff"))
    end
    when what == "MACRO" then do
      if ed~recording then self~status(.OodUi~text("ed.recording"))
      else if ed~macro \== .nil then self~status(.OodUi~text("ed.recorded", ed~macro~steps~items))
    end
    when what == "FINDINFILES" then self~findInFiles(ed)
    when what == "NEXTRESULT" then self~nextResult(1)
    when what == "PREVIOUSRESULT" then self~nextResult(-1)
    when what == "DEFINITION" then self~goDefinition(ed)
    when what == "USES" then self~showUses(ed)
    when what == "RENAME" then self~renameHere(ed)
    when what == "NAMES" then self~showNames
    when what == "BACK" then self~goBack
    when what == "FULLSCREEN" then self~editFull
    otherwise nop
  end
/* finding (v0.91): in the project or a folder, a name's definition and uses */
::method finding unguarded                -- what was asked and found last
  expose findState
  if \var("FINDSTATE") then do
    f = "."
    if self~path \== "" then f = filespec("location", self~path)
    if f == "" then f = "."
    findState = .OodFindState~new(f)
  end
  return findState
::method findInFiles unguarded
  use strict arg ed
  self~commitCode
  st = self~finding
  t = ed~selectedText
  if t \== "" & t~pos("0a"x) = 0 then st~options~pattern = t
  st~changed = .false
  d = .OodFindDlg~new(st, self~project)
  done = d~execute("SHOWTOP")
  if st~changed then self~codeReplaced
  if done = 1 & d~goto \== .nil then self~goHit(d~goto)
::method codeReplaced unguarded private   -- code changed behind the editor: shown again as it is
  t = self~codeTarget
  self~codeTarget = .nil
  self~dirty = .true
  self~design~noteChange
  self~fillTree
  self~showTitle
  if t \== .nil then self~openCode(t)
  self~drawTabs
::method nextResult unguarded
  use strict arg by
  h = self~finding~step(by)
  if h == .nil then do; self~status(.OodUi~text("studio.noResults")); return; end
  self~goHit(h)
  self~status(.OodUi~text("studio.result", self~finding~at, self~finding~finder~hits~items, h~string))
::method herePlace unguarded private      -- where the person is: .array~of(kind, entry or document, code target, offset)
  if self~lastEditor == "DOC" & self~docView \== .nil then return .array~of("DOC", self~docView~doc, .nil, self~docEditor~sel~caret)
  if self~codeTarget == .nil then return .nil
  return .array~of("CODE", self~project~formOf(self~design), self~codeTarget, self~editor~sel~caret)
::method goHit unguarded                  -- to a hit, wherever it is; the place left is remembered
  expose backs
  use strict arg h
  here = self~herePlace
  if here \== .nil then do
    if \var("BACKS") then backs = .array~new
    backs~append(here)
    if backs~items > 50 then backs~delete(1)
  end
  p = h~place
  select case p~kind
    when "CODE" then do
      self~openTab("FORM", p~form)
      self~openCode(p~target)
      self~showSpot(self~editor, h)
    end
    when "DOC" then do
      self~openTab("DOC", p~doc)
      self~showSpot(self~docEditor, h)
    end
    otherwise do
      signal on syntax name unread
      .OodFileEditDlg~new(p~path, h~line, h~column, h~length)~execute("SHOWTOP")
    end
  end
  return
unread:
  self~status(.OodUi~text("cmp.notThere", p~label))
  return
::method showSpot unguarded private
  use strict arg ed, h
  b = ed~buffer
  a = b~offsetOf(min(h~line, b~lineCount), h~column)
  ed~select(a, min(b~length + 1, a + h~length))
  ed~proxy~focus
  ed~after
::method goBack unguarded
  expose backs
  if \var("BACKS") then backs = .array~new
  if backs~items = 0 then do; self~status(.OodUi~text("studio.noBack")); return; end
  b = backs[backs~items]; backs~delete(backs~items)
  if b[1] == "DOC" then do; self~openTab("DOC", b[2]); ed = self~docEditor; end
  else do
    if b[2] \== .nil then self~openTab("FORM", b[2])
    self~openCode(b[3])
    ed = self~editor
  end
  ed~moveTo(min(b[4], ed~buffer~length + 1))
  ed~proxy~focus
  ed~after
::method nameHere unguarded private       -- .array~of(name, kind) at the caret; .nil, and said, when there is none
  use strict arg ed
  p = ed~buffer~posOf(ed~sel~caret)
  a = .OodSymbolIndex~at(ed~buffer~line(p[1]), p[2])
  if a == .nil then self~status(.OodUi~text("studio.noWord"))
  return a
::method goDefinition unguarded
  use strict arg ed
  a = self~nameHere(ed)
  if a == .nil then return
  self~commitCode
  s = .OodSymbolIndex~new(oodProjectPlaces(self~project))~definitions(a[1], a[2])
  if s~items = 0 then do                   -- not in the project: in what its programs require
    folder = "."; if self~path \== "" then folder = filespec("location", self~path)
    texts = .array~new
    do f over self~project~forms; texts~append(f~design~generate); end
    s = .OodSymbolIndex~new(oodLibraryPlaces(texts, folder))~definitions(a[1], a[2])
  end
  select
    when s~items = 0 then self~status(.OodUi~text("studio.noDefinition", a[1]))
    when s~items = 1 then self~goHit(s[1]~hit)
    otherwise do
      hits = .array~new; heads = .array~new
      do x over s; hits~append(x~hit); heads~append(x~string); end
      d = .OodHitsDlg~new(.OodUi~text("studio.definitions", a[1]), hits, heads)
      if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
    end
  end
::method showUses unguarded
  use strict arg ed
  a = self~nameHere(ed)
  if a == .nil then return
  self~commitCode
  h = .OodSymbolIndex~new(oodProjectPlaces(self~project))~references(a[1])
  d = .OodHitsDlg~new(.OodUi~text("studio.uses", a[1]), h)
  if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
::method renameHere unguarded             -- (v0.102) the name at the caret, with what uses it in the project
  use strict arg ed
  a = self~nameHere(ed)
  if a == .nil then return
  self~commitCode
  places = oodProjectPlaces(self~project)
  here = .nil; t = self~codeTarget; e = self~project~formOf(self~design)
  if t \== .nil then do p over places
    if p~kind == "CODE" then if p~form == e & p~target~makeString("L", " ") == t~makeString("L", " ") then here = p
  end
  d = oodAskRename(places, a[1], a[2], here, 1)
  if d == .nil then do; self~status(.OodUi~text("ren.nothing", a[1])); return; end
  d~execute("SHOWTOP")
  if d~changed then do
    if t \== .nil then if t[1] == "METHOD" then if self~design~getMethod(t[2]) == "" then self~codeTarget = .array~of("METHOD", d~newName)
    self~codeReplaced
  end
  if d~goto \== .nil then self~goHit(d~goto)
::method showNames unguarded
  self~commitCode
  hits = .array~new; heads = .array~new
  do x over .OodSymbolIndex~new(oodProjectPlaces(self~project))~symbols; hits~append(x~hit); heads~append(x~string); end
  d = .OodHitsDlg~new(.OodUi~text("studio.names"), hits, heads)
  if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
::method editFull unguarded                -- (v0.93) the project's texts in the editor's own window; what is shown here is shown there
  self~commitCode
  places = oodProjectPlaces(self~project)
  here = self~herePlace; start = .array~new; caret = 1
  if here \== .nil then do p over places
    if here[1] == "DOC" & p~kind == "DOC" then if p~doc == here[2] then do; start~append(p); caret = here[4]; end
    if here[1] == "CODE" & p~kind == "CODE" then if p~form == here[2] & p~target~makeString("L", " ") == here[3]~makeString("L", " ") then do; start~append(p); caret = here[4]; end
  end
  w = .OodEditWindow~new(self~project~name, places, start, caret, .OodEditDesk~keptFolder)
  w~execute("SHOWTOP")
  if w~savedSome then self~codeReplaced
  return 0
::method editFile unguarded
  f = fileNameDialog("", self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "LOAD", .OodUi~text("studio.whichFile"))
  if f == "" | f == 0 then return 0
  signal on syntax name unread
  .OodFileEditDlg~new(f)~execute("SHOWTOP")
  return 0
unread:
  self~status(.OodUi~text("cmp.notThere", f))
  return 0
::method onCompare unguarded
  self~commitCode
  d = .OodCompareWhatDlg~new(self~path)
  if d~execute("SHOWTOP") \= 1 then return 0
  why = oodCompareNames(d~names[1], d~names[2], d~names[3])
  if why \== "" then self~status(why)
  return 0
::method onCompareForm unguarded          -- (v0.102) this form beside the one in a file, as they look: control by control
  self~commitCode
  f = fileNameDialog(self~path, self~hwnd, "Rexx programs (*.rex)"'0'x"*.rex"'0'x"All files"'0'x"*.*"'0'x, "LOAD", .OodUi~text("studio.compareFormWith"))
  if f == "" | f == 0 then return 0
  return self~compareFormWith(f)
::method compareFormWith unguarded
  use strict arg f
  d = self~readDesign(f)
  if d == .nil then do; self~status(.OodUi~text("studio.notDesign", f)); return 0; end
  now = .OodDesign~fromSource(self~design~generate)   -- (a copy: what is shown there is not the one being edited)
  call oodCompareDesigns d, now, f, .OodUi~text("cmp.now"), .OodDesignFile~new(f), self
  return 0
::method keepDesign unguarded             -- (the comparison, v0.103) the form as it was made there: one step for Undo
  use strict arg d
  design = self~design
  t = self~codeTarget; self~codeTarget = .nil
  design~takeState(d~state)
  self~shownAgain(t)
  return ""
::method onCompareSaved unguarded         -- the saved program beside the one the design writes now
  self~commitCode
  if self~path == "" then do; self~status(.OodUi~text("cmp.noSaved")); return 0; end
  if \SysFileExists(self~path) then do; self~status(.OodUi~text("cmp.notThere", self~path)); return 0; end
  call oodCompareSides .OodCompareSide~new(self~path, oodReadFile(self~path)), .OodCompareSide~new(.OodUi~text("cmp.now"), self~design~generate, , "rexx")
  return 0

/* ---- code layout (v0.63, OodLayout.cls): the layout the project or the
   person chose (Code > Code layout...), on the open code or on all of it;
   undoable in the editor, and refused if it would change what the code means ---- */
::method onLayoutDialog unguarded
  .OodLayoutDlg~new(self)~execute("SHOWTOP")
::method layoutChanged unguarded           -- (the dialog) said on the status line; the tabs' marks (the project's file changed)
  use strict arg said
  self~drawTabs
  self~status(said)
::method layoutNow unguarded               -- the layout in force here
  return .OodLayout~chosen(self~project)[1]
::method onLayoutCode unguarded            -- the open code laid out, as one edit (Undo takes it back)
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.agent.noCode")); return; end
  l = self~layoutNow
  ed = self~editor
  old = ed~text
  signal on syntax name refused
  new = l~format(old)
  signal off syntax
  if new == old then do; self~status(.OodUi~text("layout.unchanged", l~name)); return; end
  ed~edit(1, old~length + 1, new)
  self~commitCode
  self~markTree
  self~status(.OodUi~text("layout.done", l~name))
  return
refused:
  self~status(refusalText(condition("O")))
::method onLayoutAll unguarded             -- every event's and method's code laid out (each refused one left as it was)
  self~commitCode
  t = self~codeTarget                       -- (the editor closed first: it would put back what it holds; opened again after)
  self~closeCode
  l = self~layoutNow
  n = l~formatDesign(self~design)      -- (the model's, v0.71: the page does the same)
  if t \== .nil then self~openCode(t)       -- the open code shown as it is now
  self~changed
  self~status(.OodUi~text("layout.doneAll", n, l~name))

/* ---- plugins, findings, Ask (v0.54: the page's Plugins..., its findings
   under the code with their fixes, and Ask...) ---- */
::method plugins unguarded                -- the plugin host, made on first use (its folder: agentPluginFolder)
  if self~pluginHost \== .nil & self~pluginHost \== "PLUGINHOST" then return self~pluginHost
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage
  self~pluginHost = .OodPluginHost~new(self~agentPluginFolder, lang)
  return self~pluginHost
::method onPlugins unguarded
  signal on syntax name noHost
  host = self~plugins
  signal off syntax
  .OodPluginsDlg~new(host)~execute("SHOWTOP")
  self~status(.OodUi~text("studio.pluginsOn", host~enabledIds))
  self~checkCode
  return 0
noHost:
  self~status(refusalText(condition("O")))
  return 0
::method onCheck unguarded
  self~commitCode
  self~checkCode
  self~status(.OodUi~text("studio.checked", self~findings~items))
  return 0
::method findings unguarded               -- the findings shown: .array of .array(plugin, rule, line, column, severity, fixId, message)
  expose findingRows
  if \var("FINDINGROWS") then findingRows = .array~new
  return findingRows
::method checkCode unguarded              -- the open code read by every plugin that diagnoses; the findings under the code
  expose findingRows
  findingRows = .array~new
  lb = self~newListBox(self~IDFIND)
  lb~deleteAll
  if self~codeTarget == .nil | self~pluginHost == .nil | self~pluginHost == "PLUGINHOST" then return
  if self~pluginHost~enabledFor("diagnose") == "" then return
  signal on syntax name failed
  out = self~pluginHost~diagnose(self~editor~text, self~openMethod)
  signal off syntax
  do l over out~makeArray("0a"x)
    if l == "" then iterate
    parse var l pl "09"x rule "09"x line "09"x col "09"x sev "09"x fixId "09"x msg
    findingRows~append(.array~of(pl, rule, line, col, sev, fixId, msg))
    t = .OodUi~text("studio.finding", line, msg)
    if fixId \== "" then t = t .OodUi~text("studio.findingFix")
    lb~add(t)
  end
  return
failed:
  lb~add(refusalText(condition("O")))
::method onFinding unguarded              -- a finding double-clicked: its fix, if it has one, in the code
  rows = self~findings
  i = self~newListBox(self~IDFIND)~selectedIndex
  if i < 1 | i > rows~items then do        -- (Code, Fix a finding, with none chosen: the first that has a fix)
    i = 0
    do j = 1 to rows~items
      if rows[j][6] \== "" then do; i = j; leave; end
    end
    if i = 0 then do; self~status(.OodUi~text("studio.noFixes")); return 0; end
  end
  f = rows[i]
  if f[6] == "" then do; self~status(.OodUi~text("studio.noFix", f[2])); return 0; end
  signal on syntax name failed
  fixed = self~pluginHost~fix(f[1], self~editor~text, f[6])
  signal off syntax
  self~editor~setText(fixed)
  self~commitCode
  self~status(.OodUi~text("studio.fixed", f[2], f[3]))
  return 0
failed:
  self~status(refusalText(condition("O")))
  return 0
::method onAsk unguarded                  -- an assist plugin asked about the open code; its proposal, applied if the person says
  if self~codeTarget == .nil then do; self~status(.OodUi~text("studio.askOpenFirst")); return 0; end
  self~commitCode
  signal on syntax name noHost
  host = self~plugins
  signal off syntax
  if host~enabledFor("assist") == "" then do; self~status(.OodUi~text("studio.askNoPlugin")); return 0; end
  dlg = .OodAskDlg~new(host, self~editor~text, self~openMethod, self~askPlugin)
  dlg~execute("SHOWTOP")
  if dlg~used \== "" then self~askPlugin = dlg~used
  if dlg~applied \== .nil then do
    self~editor~setText(dlg~applied)
    self~commitCode
    self~status(.OodUi~text("studio.askApplied"))
  end
  return 0
noHost:
  self~status(refusalText(condition("O")))
  return 0
::method onRun unguarded
  self~startRun(.false)
::method onTrace unguarded
  self~startRun(.true)
::method startRun unguarded private        -- the program generated and run here, on a thread of its own
  use strict arg traced
  self~narrowShow("OUTPUT")                -- (v0.96, a narrow window: what the program says)
  if self~running then do; self~status(.OodUi~text("studio.runGoing")); return; end
  if \self~commitCode then return
  d = self~design
  why = d~catchRefusal
  if why \== "" then do; self~status(why); return; end
  name = d~getProp("form", "name")".rex"
  if d~isBound then do                     -- a bound design: its class and databases ready where it runs (the database plugin, v0.51)
    dir = self~runFolder
    p = self~databasePlugin
    if p == .nil then return
    why = p~prepareBound(d, dir)
    if why \== "" then do; self~status(why); return; end
    name = dir || name                     -- the program's own name places its databases (oodBeside) and finds its class
  end
  if d~components~items > 0 then do       -- components: their runtimes beside it, where it runs (v0.57)
    dir = self~runFolder
    why = self~prepareComponents(dir)
    if why \== "" then do; self~status(why); return; end
    if name~pos(dir) \= 1 then name = dir || name
  end
  signal on syntax name refused
  if d~getProp("form", "target") == "android" then self~project~joinScreens   -- (v0.100)
  if traced then src = d~generate(.OodTraceFilter~new)
  else src = d~generate(.OodStopFilter~new)   -- Stop can end it, even in a loop (v0.52)
  if d~getProp("form", "target") == "android" then do   -- (v0.94) on the phone its own views; anywhere else an emulated phone
    why = .OodAndroidGen~new(d)~problems
    if why~items > 0 then self~newEdit(self~IDOUT)~setText(why~makeString("L", "0d0a"x))
    wired = "android.cls"
    if \self~isAndroidHere then do
      wired = self~androidOnWire           -- (v0.95) the app's own android.cls, on the emulated phone's wire
      if wired \== "" then do
        src = src~changeStr('::requires "android.cls"', '::requires "'wired'"')
        .OodPhoneWire~begin
      end
      else do                              -- that file is not here: .Android as it was at 0.1-dev14
        if .OodAndroidGen~new(d)~needsNew then do; self~status(.OodUi~text("st.android.noCls")); return; end
        src = src~changeStr('::requires "android.cls"', '::requires "OodAndroidPreview.cls"')
        .context~package~loadPackage("OodAndroidPreview.cls")~findClass("Android")~reset
        wired = "OodAndroidPreview.cls"
      end
    end
    src = self~screensBeside(d, src, wired)
  end
  .local["OOD.STOP"] = 0
  self~running = .true
  if d~getProp("form", "target") \== "android" then self~newEdit(self~IDOUT)~setText("")
  self~traceEnd
  self~sink~restart
  if traced then .local["OOD.TRACE"] = self~sink
  self~showFlow
  if traced then self~status(.OodUi~text("studio.tracing", name))
  else self~status(.OodUi~text("studio.running", name))
  lang = self~bridge~lang                 -- the language the form is shown in: the run's too (v0.55)
  if lang == .nil | lang == "LANG" then lang = ""
  self~start("runProgram", src, name, traced, lang)
  return
refused:
  self~running = .false
  self~status(condition("O")~message)
::method runProgram unguarded             -- on the run's own thread: the program's main code, then what it left
  use strict arg src, name, traced, lang = ""
  rc = ""
  lines = src~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  do i = 1 to lines~items                 -- the program's dialog, known to Stop (v0.52): after its "dlg = .Form~new"
    if lines[i]~strip~left(7) == "dlg = ." then do
      lines[i] = lines[i] "; .local['OOD.RUN.DIALOG'] = dlg"
      leave
    end
  end
  out = .OodRunOutput~new(self)           -- its say and its errors, in the output pane (v0.52)
  if .output~isA(.Monitor) then .output~destination(out)   -- (a library may have put its own object there: left alone)
  if .error~isA(.Monitor) then .error~destination(out)
  signal on halt name halted
  signal on syntax name failed
  r = .Routine~new(name, lines)
  if lang == "" then rc = r~call
  else rc = r~call(lang)
  if rc == .nil then rc = ""
  hadDialog = .local~hasIndex("OOD.RUN.DIALOG")
  self~runOutputEnd
  text = .OodUi~text("studio.ended", name, rc)   -- (v0.98) the number only where it tells something: 1 and 2 are a dialog's OK and Cancel (or its X)
  if rc == "" | rc == 0 | (hadDialog & (rc == 1 | rc == 2)) then text = .OodUi~text("studio.endedPlain", name)
  self~runEnded(name, traced, text, src, self~newEdit(self~IDOUT)~getText)
  return
halted:
  self~runOutputEnd
  self~runEnded(name, traced, .OodUi~text("studio.stopped", name))
  return
failed:
  self~runOutputEnd
  c = condition("O")
  if c~at("RC") = 4 then do                -- Stop's HALT, raised in the probe, arrives as Error 4
    self~runEnded(name, traced, .OodUi~text("studio.stopped", name))
    return
  end
  msg = c~at("MESSAGE")
  if msg == .nil then msg = c~at("ERRORTEXT")
  at = c~at("POSITION"); said = ""
  if at~dataType("W") then if at >= 1 & at <= lines~items then said = at "*-*" lines[at]~strip || "0a"x || "Error" c~at("CODE")":" msg
  self~runEnded(name, traced, .OodUi~text("studio.runFailed", name, "Error" c~at("CODE") "line" at":" msg), src, said)
::method runOutputEnd unguarded private   -- the console again; the dialog forgotten
  if .output~isA(.Monitor) then .output~destination
  if .error~isA(.Monitor) then .error~destination
  .local~remove("OOD.RUN.DIALOG")
  .OodPhoneWire~close                      -- (v0.95) the emulated phone's window, if the run had one
::method appendOutput unguarded           -- (OodRunOutput) text from the run, at the end of the pane
  use strict arg text
  e = self~newEdit(self~IDOUT)
  t = e~getText || text~changeStr("0a"x, "0d0a"x)~changeStr("0d0d0a"x, "0d0a"x)
  if t~length > 20000 then t = t~right(16000)  -- the last of a long run
  e~setText(t)
  e~select(t~length + 1, t~length + 1)
  e~ensureCaretVisibility
::method onStop unguarded                 -- the run's dialog ended (Cancel, without its code): the page's Stop
  if \self~running then do; self~status(.OodUi~text("studio.notRunning")); return; end
  self~status(.OodUi~text("studio.stopping"))   -- said first (v0.80): the run may end at once, and its "was stopped" must be the last word
  .local["OOD.STOP"] = 1                   -- its next step raises HALT (OodStopFilter's probe)
  d = .local["OOD.RUN.DIALOG"]
  if d == .nil then return
  signal on syntax name gone
  if d~hasMethod("ENDEXECUTION") then d~endExecution(.false)   -- and its dialog ends, if it is waiting in one
  else d~cancel                            -- (ooDialog/WASM has no endExecution: Cancel, with the program's own Cancel code)
  return
gone:
  self~status(.OodUi~text("studio.notRunning"))
::method runEnded unguarded private
  use strict arg name, traced, text, src = "", said = ""
  if traced then .local~remove("OOD.TRACE")
  self~running = .false
  self~liveNode = .nil
  if traced & self~sink~count > 0 then do
    self~showStep(self~sink~count)
    self~status(text "" self~stepText(self~sink~count))
  end
  else self~status(text)
  if said~pos("*-*") > 0 then self~showError(src, said)
::method showError unguarded private       -- (v0.88) an error in the person's own code: its event open, its line chosen, both said
  use strict arg src, said
  at = self~design~placeOfError(src, said)
  if at == "" then return
  parse var at kind "09"x ctl "09"x ev "09"x line "09"x msg
  if kind == "EVENT" then self~openCode(.array~of("EVENT", ctl, ev))
  else self~openCode(.array~of("METHOD", ev))
  self~editor~gotoLine(line)
  what = ev; if kind == "EVENT" then what = ctl ev
  self~status(.OodUi~text("st.errorAt", what, line, msg))
::method traceStep unguarded              -- the sink, on the program's thread: the block lit on the chart if its method is open
  use arg sink, n
  st = sink~steps[n]
  if \st["WHERE"]~caselessEquals(self~openMethod) then return
  node = self~chart~graph~node(st["NODE"])
  if node == .nil then return
  if self~liveNode \== .nil & self~liveNode \== node then self~liveNode~setState("VISITED")
  node~setState("CURRENT")
  self~liveNode = node
  self~chart~redraw
::method tracePaused unguarded            -- the sink, at a breakpoint, on the program's thread: it waits for the dialog
  use arg sink, n
  self~status(.OodUi~text("studio.paused") self~stepText(n))
  .OodTraceBreakDlg~new(sink, n, self~stepText(n))~execute("SHOWTOP")
  self~status(.OodUi~text("studio.resumed"))
::method stepText unguarded               -- "Step n of m: method, block b (line l)"
  use strict arg n
  st = self~sink~steps[n]
  t = .OodUi~text("studio.step", n, self~sink~count, st["WHERE"], st["NODE"])
  if st["THREAD"] == "background" then t = t .OodUi~text("studio.ownThread")
  if self~sink~dropped > 0 then t = t .OodUi~text("studio.dropped", self~sink~dropped)
  return t
::method showStep unguarded               -- a step shown: its method opened, its block lit and its line found, its variables in the grid
  use strict arg n
  if n < 1 | n > self~sink~count then return
  self~traceAt = n
  self~sliderTo(n)
  st = self~sink~steps[n]
  where = st["WHERE"]
  if \where~caselessEquals(self~openMethod) then do
    t = self~targetOf(where)
    if t \== .nil then self~openCode(t)
  end
  g = self~chart~graph
  g~clearStates
  if where~caselessEquals(self~openMethod) then do
    do k = 1 to n - 1
      s = self~sink~steps[k]
      if s["WHERE"]~caselessEquals(where) then do
        node = g~node(s["NODE"])
        if node \== .nil then node~setState("VISITED")
      end
    end
    node = g~node(st["NODE"])
    if node \== .nil then node~setState("CURRENT")
    if self~flow \== .nil then do
      line = self~flow~lineOf(st["NODE"])
      if line > 0 then self~editor~gotoLine(line)
    end
  end
  self~chart~redraw
  ps = .OodPropertySet~new
  changed = self~sink~changedAt(n)
  do v over st["VARS"]
    parse var v name "=" val
    cat = .OodUi~text("studio.vars")
    if changed~hasIndex(name) then cat = .OodUi~text("studio.varsChanged")
    p = .OodProperty~new(name, name, "TEXT", val, cat)
    p~readOnly = .true
    p~data = "-TRACE"
    ps~add(p)
  end
  self~grid~setProperties(ps)
  self~status(self~stepText(n))
::method sliderTo unguarded private       -- the step slider over the trace's steps, at step n
  use strict arg n
  t = self~newTrackBar(self~IDSLIDE)
  if t~getMax \= self~sink~count then t~initRange(1, max(1, self~sink~count))
  if t~pos \= n then t~setPos(n)
::method onSlider unguarded               -- the slider moved by the user: that step shown
  if self~running | self~sink~count = 0 then return 0
  n = self~newTrackBar(self~IDSLIDE)~pos
  if n >= 1 & n <= self~sink~count & n \= self~traceAt then self~showStep(n)
  return 0
::method onTracePrev unguarded
  if self~running then return
  if self~traceAt < 2 then do; self~noTrace; return; end
  self~showStep(self~traceAt - 1)
::method onTraceNext unguarded
  if self~running then return
  if self~traceAt = 0 | self~traceAt >= self~sink~count then do; self~noTrace; return; end
  self~showStep(self~traceAt + 1)
::method noTrace private
  if self~sink~count = 0 then self~status(.OodUi~text("studio.noTrace"))
  else self~status(self~stepText(max(1, self~traceAt)))
::method onTraceEnd unguarded
  self~traceEnd
  self~status(.OodUi~text("studio.traceEnded"))
::method traceEnd unguarded private      -- the steps' marks cleared, the grid back to the form
  if self~traceAt = 0 then return
  self~traceAt = 0
  self~chart~restart
  self~showProperties("form")

/* ---- the menu ---- */
::method onNew unguarded                    -- a new form in the project, on its own tab (v0.60)
  self~newFormTab
  self~showTitle
  self~status(.OodUi~text("studio.newDone"))
::method onNewAndroid unguarded             -- (v0.94) a screen for the oorexx_android app
  self~newAndroidTab
  self~showTitle
  self~status(.OodUi~text("studio.newAndroidDone"))
::method androidOnWire unguarded private  -- oorexx_android's android.cls made to stand on OodAndroidWire.cls, in a file for this run: its name, "" when there is none
  signal on syntax name none
  from = oodAndroidClsFile()
  if from == "" then return ""
  text = oodAndroidFor(oodReadFile(from))
  name = self~tempFolder || .File~separator || "OodAndroidOnWire.cls"
  if SysIsFile(name) then if oodReadFile(name) == text then return name
  call SysFileDelete name
  f = .stream~new(name)
  if f~open("WRITE REPLACE") \== "READY:" then return ""
  f~charout(text); f~close
  return name
none:
  return ""
::method screensBeside unguarded private    -- (v0.100) the screens this one opens, as they are now in the project, in files for this run; the source with their places
  use strict arg d, src, wired
  forms = self~project~screensOf(d)
  if forms~items = 0 then return src
  dir = SysTempFileName(self~tempFolder || .File~separator || "oodscr???")
  call SysMkDir dir
  names = .array~new
  do f over forms; names~append(filespec("name", f~file)); end
  texts = .array~new
  do f over forms; texts~append(f~design~generate(.OodStopFilter~new)); end
  src = self~requiresFrom(src, names, dir)
  do i = 1 to forms~items
    t = self~requiresFrom(texts[i], names, dir)~changeStr('::requires "android.cls"', '::requires "'wired'"')
    s = .stream~new(dir || .File~separator || names[i])
    s~open("WRITE REPLACE"); s~charOut(t); s~close
  end
  return src
::method requiresFrom unguarded private     -- the source with these files required from a folder
  use strict arg src, names, dir
  do n over names
    src = src~changeStr('::requires "'n'"', '::requires "'dir || .File~separator || n'"')
  end
  return src
::method tempFolder unguarded private
  dir = value("TMPDIR", , "ENVIRONMENT")
  if dir == "" then dir = value("TEMP", , "ENVIRONMENT")
  if dir == "" then dir = "/tmp"
  return dir
::method isAndroidHere unguarded            -- is this the phone itself?
  signal on syntax name no
  return .rexxinfo~platform~upper~pos("ANDROID") > 0
no:
  return .false
::method onAndroidApp unguarded             -- the screen as an application for the phone: Name.rxa beside the form, or its folder when there is no zip
  self~commitCode
  d = self~design
  if d~getProp("form", "target") \== "android" then do; self~status(.OodUi~text("studio.notAndroid")); return 0; end
  nm = d~getProp("form", "name")
  dir = "."; if self~path \== "" then dir = filespec("location", self~path)~strip("T", .File~separator)
  if dir == "" then dir = "."
  root = dir || .File~separator || nm".rxa.d"
  signal on syntax name unwritten
  signal on notready name unwritten
  self~project~joinScreens
  others = .array~new                      -- (v0.100) the screens it opens go with it
  do s over self~project~screensOf(d); others~append(s~design); end
  do f over .OodAndroidGen~new(d)~rxaFiles(others)
    p = root || .File~separator || f[1]~changeStr("/", .File~separator)
    .File~new(filespec("location", p))~makeDirs
    s = .stream~new(p); s~open("WRITE REPLACE"); s~charOut(f[2]); s~close
  end
  out = .File~new(dir || .File~separator || nm".rxa")~absolutePath
  call SysFileDelete out
  signal on failure name noZip             -- (v0.95: where there is no shell, as in the browser, the command fails: not an error to show)
  signal on error name noZip
  trace off                                -- (and not traced into the output pane)
  address system 'cd "'root'" && zip -q -r "'out'" RXA-INF *.rex' with output stem o. error stem e.
  if SysIsFile(out) then do; self~status(.OodUi~text("studio.androidApp", out)); return 0; end
noZip:
  self~status(.OodUi~text("studio.androidFolder", root))
  return 0
unwritten:
  self~status(.OodUi~text("cmp.notWritten", root))
  return 0
::method onOpen unguarded
  f = fileNameDialog("*.rex", self~hwnd, "Rexx programs (*.rex)"'0'x"*.rex"'0'x"All files"'0'x"*.*"'0'x, "LOAD")
  if f == "" | f == 0 then return
  self~openFile(f)
::method openFile unguarded
  use strict arg f
  if f~right(8)~caselessEquals(".oodproj") then return self~openProject(f)   -- (v0.60)
  d = self~readDesign(f)
  if d == .nil then do; self~status(.OodUi~text("studio.notDesign", f)); return .false; end
  self~formTabFor(d, f)                     -- a form of the project, on its own tab (v0.60)
  self~showTitle
  self~status(.OodUi~text("studio.opened", f))
  return .true
::method onSave unguarded
  self~commitCode
  if self~path == "" then return self~onSaveAs
  return self~saveTo(self~path)
::method onSaveAs unguarded
  self~commitCode
  f = fileNameDialog(self~design~getProp("form", "name")".rex", self~hwnd, "Rexx programs (*.rex)"'0'x"*.rex"'0'x, "SAVE")
  if f == "" | f == 0 then return .false
  return self~saveTo(f)
::method saveTo unguarded
  use strict arg f
  signal on syntax name unsaved
  signal on notready name unsaved
  src = self~design~generate
  s = .stream~new(f)
  s~open("WRITE REPLACE")
  s~charOut(src)
  s~close
  if self~design~components~items > 0 then do   -- components: their runtimes beside the saved program (v0.57)
    why = self~prepareComponents(filespec("location", .File~new(f)~absolutePath))
    if why \== "" then self~status(why)
  end
  self~forgetRecovery                     -- (the one for the name it had, if it had one)
  self~path = f; self~dirty = .false
  self~forgetRecovery
  self~formSaved(f)                         -- (its tab and the project, v0.60)
  self~showTitle
  self~status(.OodUi~text("studio.saved", f))
  return .true
unsaved:
  self~status(.OodUi~text("studio.notSaved", f))
  return .false
::method oodre_focus unguarded              -- an editor took the keyboard: the agent box works on the one used last (v0.60)
  use arg wParam
  id = wParam // 65536
  if id == self~IDDOCP | id == self~IDDOCV then self~lastEditor = "DOC"
  else if id == 151 | id == self~IDCODE then self~lastEditor = "CODE"
  self~agentRelabel
  forward class (super)
::method ok unguarded                     -- Enter in a one-line field: in a plugin view's input line, the view's own button for it (v0.86); the studio stays
  if self~pluginEnter then return 0
  return 0
::method cancel unguarded                 -- Escape: the code editor, the canvas or the grid first (a list, an editor, a drag, a selection)
  if self~richEditTookEscape then return 0
  if self~surfaceTookEscape then return 0
  forward class (super)
::method onExit unguarded
  if \self~dirty then self~forgetRecovery     -- (unsaved work stays in its recovery file)
  self~cancelNow
/* ---- autosave (v0.56): the page keeps the last design in the browser; here, a
   recovery file beside the design (<file>.recovery), or in the temporary folder
   for a design with no file.  Written 1.5 s after a change; gone when the design
   is saved, or when the designer ends with nothing unsaved. ---- */
::method recoveryFile unguarded
  if self~path \== "" then return self~path".recovery"
  t = value("TMPDIR", , "ENVIRONMENT")
  if t == "" then t = value("TEMP", , "ENVIRONMENT")
  if t == "" then t = "/tmp"
  return t || .File~separator || "ood-designer-untitled.recovery"
::method autosaveSoon unguarded
  expose saveDue
  if var("saveDue") then if saveDue == .true then return   -- a write is coming already
  saveDue = .true
  self~start("autosaveWrite")
::method autosaveWrite unguarded             -- (its own thread)
  expose saveDue
  call SysSleep 1.5
  saveDue = .false
  signal on syntax name skip
  signal on notready name skip
  src = self~design~generate
  s = .stream~new(self~recoveryFile)
  s~open("WRITE REPLACE")
  s~charOut(src)
  s~close
skip:
  return
::method forgetRecovery unguarded
  r = self~recoveryFile
  if SysFileExists(r) then call SysFileDelete r
::method onRecover unguarded                 -- the unsaved work in the recovery file, as the design (to be saved)
  r = self~recoveryFile
  d = .nil
  if SysFileExists(r) then d = self~readDesign(r)
  if d == .nil then do; self~status(.OodUi~text("studio.noRecovery", r)); return; end
  self~replaceFormDesign(d)                 -- (the form's tabs show it, v0.60)
  self~dirty = .true
  self~showTitle
  self~status(.OodUi~text("studio.recovered", r))
-- Undo and Redo (v0.84): the design's own history; the code in the editor is kept
-- first, and shown again as the design then has it
::method onUndo unguarded
  self~historyStep("UNDO")
  return 0
::method onRedo unguarded
  self~historyStep("REDO")
  return 0
::method historyStep unguarded private
  use strict arg way
  if \self~commitCode then return
  d = self~design
  if way == "UNDO" then what = d~undo
  else what = d~redo
  if what == "" then do
    if way == "UNDO" then self~status(.OodUi~text("undo.none"))
    else self~status(.OodUi~text("undo.noneRedo"))
    return
  end
  t = self~codeTarget
  self~codeTarget = .nil                   -- (what the editor holds is the state undone: not to be kept)
  self~shownAgain(t)
  if way == "UNDO" then self~status(.OodUi~text("undo.undone", what))
  else self~status(.OodUi~text("undo.redone", what))
::method shownAgain unguarded private      -- a design that is another one now; t: the code that was open
  use strict arg t
  d = self~design
  self~changed
  self~showProperties("form")
  open = .false
  if t \== .nil then do
    signal on syntax name noTarget         -- its control or method may be gone
    if t[1] == "EVENT" then do             -- (| would ask for the control "form", which refuses: fixed in v0.97)
      if t[2]~caselessEquals("form") then open = .true
      else open = d~control(t[2]) \== .nil
    end
    else open = (" "d~methodNames" ")~caselessPos(" "t[2]" ") > 0
  end
noTarget:
  signal off syntax
  if open then self~openCode(t)
  else if t \== .nil then self~closeCode
::method canvasUndo unguarded             -- Ctrl+Z, Ctrl+Y on the form
  use arg cv, way
  self~historyStep(way)
::method onDelete unguarded
  sel = self~canvas~selection
  if sel~items > 0 then self~canvasDelete(self~canvas, sel~copy)
::method onSelectAll unguarded
  self~canvas~selectAll
::method onAlignLeft unguarded
  self~align("LEFT")
::method onAlignTop unguarded
  self~align("TOP")
::method onAlignRight unguarded
  self~align("RIGHT")
::method onAlignBottom unguarded
  self~align("BOTTOM")
::method onSameWidth unguarded
  self~align("WIDTH")
::method onSameHeight unguarded
  self~align("HEIGHT")
::method align unguarded private
  use strict arg how
  if \self~canvas~align(how) then self~status(.OodUi~text("studio.alignNeeds"))
::method onGrid unguarded
  expose menuBar
  self~canvas~showGrid = \self~canvas~showGrid
  if self~canvas~showGrid then self~canvas~grid = 4
  else self~canvas~grid = 0
  signal on syntax name noCheck
  if self~canvas~showGrid then menuBar~check(337)
  else menuBar~uncheck(337)
noCheck:
  self~canvas~redraw
::method onAbout unguarded
  call infoDialog .OodUi~text("studio.aboutText", .OodDesign~module_version)

/* ---- portability (v0.52): the portable plugin's report on the program ---- */
::method onPortability unguarded          -- what in the program ties it to Windows or to Unix, and what the others have
  if \self~commitCode then return 0
  signal on syntax name noPlugin
  host = self~plugins                     -- (v0.80: made here when there is none; before, the reason it could not be was lost)
  p = host~enable("portable")
  signal off syntax
  d = self~design
  name = d~getProp("form", "name") || ".rex"
  r = p~report(self~formProgram)
  out = r~lines(.OodUi~text("studio.portTitle", name, p~targets))
  pl = r~plan
  if r~items~items > 0 then do
    out~append("")
    out~append(.OodUi~text("studio.portPlan"))
    do w over .array~of("YES", "PARTLY", "NO")
      do l over pl[w]
        out~append("  " || w~lower~left(7) l)
      end
    end
  end
  self~status(.OodUi~text("studio.portFound", r~items~items))
  .OodTextViewDlg~new(.OodUi~text("studio.portWindow"), out~makeString("L", "0a"x), "text")~execute("SHOWTOP")
  return 0
noPlugin:
  self~status(refusalText(condition("O")))
  return 0

/* ---- the agent box (v0.49): the agentbox plugin, asked about the open code ---- */
::method agentBoxStart unguarded private  -- the plugin enabled, its agents listed; else the box says why, once
  self~agentIds = .array~new
  self~agentRun = .nil; self~agentTarget = .nil; self~agentPutBack = .nil
  self~agentButtons(.false)
  folder = self~agentPluginFolder
  signal on syntax name noPlugin
  lang = "en"
  if .OodUi~current~isA(.OodUi) then lang = .OodUi~current~nlsLanguage
  host = self~pluginHost                  -- one host for the studio: plugins switched on before the dialog opens stay on (v0.55)
  if host == .nil | host == "PLUGINHOST" then do
    host = .OodPluginHost~new(folder, lang)
    self~pluginHost = host
  end
  self~agentPlugin = host~enable("agentbox")
  signal off syntax
  cb = self~newComboBox(self~IDAGENT)
  chosen = self~agentPlugin~setting("agent", "claude-code")
  do l over self~agentPlugin~agentLines~makeArray("0a"x)
    parse var l agentId "09"x title "09"x .
    self~agentIds~append(agentId)
    cb~add(title)
    if agentId == chosen then cb~selectIndex(self~agentIds~items)
  end
  self~connectComboBoxEvent(self~IDAGENT, "SELCHANGE", "onAgentChosen")
  if self~agentPlugin~onPage then self~agentSay(self~agentPlugin~nls("err.page"))   -- (v0.80) said at once, not at the first ask
  return
noPlugin:
  self~agentPlugin = .nil
  why = refusalText(condition("O"))
  self~agentSay(.OodUi~text("studio.agent.none", why))
  return
::method agentPluginFolder unguarded private   -- OOD.PLUGINS, OOD_PLUGINS, plugins/ beside the studio, site/plugins (built), plugins/ (the source)
  if .local~hasIndex("OOD.PLUGINS") then return .local["OOD.PLUGINS"]
  f = value("OOD_PLUGINS", , "ENVIRONMENT")
  if f \== "" then return f
  here = filespec("location", .context~package~name)
  if SysFileExists(here || "plugins/index.txt") then return here || "plugins"   -- (v0.80) laid out in one folder, as the studio page is: no plugin was found there
  root = here || ".."
  if SysFileExists(root || "/site/plugins/index.txt") then return root || "/site/plugins"
  return root || "/plugins"
::method agentButtons unguarded private   -- Stop while an ask runs; the asks when none does
  use strict arg runningNow
  do id over .array~of(self~IDASKCODE, self~IDASKDOC, self~IDASKQ)
    b = self~newPushButton(id)
    if runningNow then b~disable
    else b~enable
  end
  b = self~newPushButton(self~IDSTOP)
  if runningNow then b~enable
  else b~disable
::method agentSay unguarded               -- one line in the box, the last shown
  use strict arg text
  lb = self~newListBox(self~IDALOG)
  lb~add(text)
  lb~selectIndex(lb~items)
::method onAgentChosen unguarded          -- the agent chosen: kept, and said if it cannot run here
  i = self~newComboBox(self~IDAGENT)~selectedIndex
  if self~agentPlugin == .nil | i < 1 then return 0
  agentId = self~agentIds[i]
  self~agentPlugin~setSetting("agent", agentId)
  why = self~agentPlugin~adapter(agentId)~unavailable
  if why \== "" then self~agentSay(why)
  self~focusControl(self~IDTASK)            -- the person chose an agent: next they say what they want
  return 0
::method onAgentCode unguarded
  self~agentAsk("BODY")
::method onAgentDoc unguarded
  self~agentAsk("DOC")
::method onAgentQuestion unguarded
  self~agentAsk("ASK")
::method agentAsk unguarded private       -- an ask: the open code, the task, the context, the program
  use strict arg kind
  if self~agentPlugin == .nil then do
    self~status(.OodUi~text("studio.agent.noPlugin"))
    return
  end
  if self~agentOnDocs then do; self~agentAskPage(kind); return; end   -- (the documentation, v0.60)
  if \self~commitCode then return
  target = self~codeTarget
  if target == .nil, kind \== "ASK" then do
    self~status(.OodUi~text("studio.agent.noCode"))
    return
  end
  code = ""
  if target \== .nil then code = self~editor~text
  task = self~newEdit(self~IDTASK)~getText~strip
  i = self~newComboBox(self~IDAGENT)~selectedIndex
  agentId = ""
  if i > 0 then agentId = self~agentIds[i]
  d = self~design
  job = self~agentPlugin~newJob(task, code, self~bridge~agentContext(target), kind, self~bridge~agentMember(target), self~formProgram, d~getProp("form", "name") || ".rex")
  signal on syntax name refused
  self~newListBox(self~IDALOG)~deleteAll
  self~agentTarget = target
  self~agentPutBack = .nil
  self~newPushButton(self~IDAPPLY)~setText(.OodUi~text("studio.agent.apply"))
  self~newPushButton(self~IDAPPLY)~disable
  self~newPushButton(self~IDSHOW)~disable
  self~agentRun = self~agentPlugin~ask(job, agentId, self)
  self~agentButtons(.true)
  self~status(.OodUi~text("studio.agent.asking", self~agentRun~agentTitles))
  return
refused:
  why = refusalText(condition("O"))
  self~agentSay(why)
  self~status(why)
  return
::method agentLine unguarded              -- the run, as the agent works: one line in the box
  use strict arg run, text
  self~agentSay(text)
::method agentEnded unguarded             -- the run, at its end: its notes (three lines), what can be done, the buttons
  use strict arg run
  o = run~outcome
  self~agentButtons(.false)
  if o == .nil then do                     -- stopped, or out of time: its last line says so
    if run~lines~items > 0 then self~status(run~lines~lastItem~subWord(2))
    return
  end
  n = 0
  if o~hasIndex("SAID") then do l over o["SAID"]
    n += 1
    if n > self~agentPlugin~noteLines then do
      self~agentSay(.OodUi~text("studio.agent.more"))
      leave
    end
    self~agentSay(l)
  end
  if o["STATUS"] \== "failed" then do l over o["NOTES"]
    if o["STATUS"] \== "evidence" then self~agentSay(l)
  end
  select
    when o["STATUS"] == "ok" then do
      self~newPushButton(self~IDAPPLY)~enable
      self~newPushButton(self~IDSHOW)~enable
      self~status(.OodUi~text("studio.agent.ready"))
    end
    when o["STATUS"] == "refused" then do
      if o["CODE"] \== "" then self~newPushButton(self~IDSHOW)~enable
      self~status(.OodUi~text("studio.agent.refused"))
    end
    when o["STATUS"] == "answer" then do
      self~newPushButton(self~IDSHOW)~enable
      self~status(.OodUi~text("studio.agent.answered"))
    end
    when o["STATUS"] == "evidence" then self~status(.OodUi~text("studio.agent.evidence"))
    otherwise do
      if o["NOTES"]~items > 0 then self~status(o["NOTES"]~lastItem)
    end
  end
::method onAgentStop unguarded
  if self~agentPlugin == .nil then return 0
  self~agentPlugin~stop
  return 0
::method onAgentApply unguarded           -- the proposal into the editor, checked; or, after Apply, the code put back
  if self~agentPlugin == .nil | self~agentRun == .nil then return 0
  if self~agentRun~job~isPage then return self~agentApplyPage   -- (a documentation page, v0.60)
  ed = self~editor
  b = self~newPushButton(self~IDAPPLY)
  if self~agentPutBack \== .nil then do
    if ed~text \== self~agentRun~outcome["CODE"] then do
      self~status(.OodUi~text("studio.agent.typed"))
      return 0
    end
    ed~setText(self~agentPutBack)
    self~agentPutBack = .nil
    b~setText(.OodUi~text("studio.agent.apply"))
    self~markTree
    self~showFlow
    self~status(.OodUi~text("studio.agent.putBack"))
    return 0
  end
  if \sameTarget(self~codeTarget, self~agentTarget) then do
    self~status(.OodUi~text("studio.agent.otherCode"))
    return 0
  end
  why = self~agentPlugin~mayApply(ed~text)
  if why \== "" then do
    self~agentSay(why)
    self~status(why)
    return 0
  end
  self~agentPutBack = ed~text
  ed~setText(self~agentRun~outcome["CODE"])
  b~setText(.OodUi~text("studio.agent.putBackButton"))
  self~markTree
  self~showFlow
  self~status(.OodUi~text("studio.agent.applied"))
  return 0
::method onAgentShow unguarded            -- the proposal, or the answer, to read (asked for: a window of its own)
  if self~agentRun == .nil then return 0
  o = self~agentRun~outcome
  if o == .nil then return 0
  text = o["CODE"]
  if text == "" then text = o["ANSWER"]
  lang = "rexx"
  if self~agentRun~job~isPage then lang = "markdown"        -- (v0.60)
  .OodTextViewDlg~new(.OodUi~text("studio.agent.showTitle"), text, lang)~execute("SHOWTOP")
  return 0

/* the agent box placed: the agent, the task, the asks and Stop, its lines, Apply and Show */
::class OodStudioAgentBox public
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"
::method init
  expose dlg
  use arg dlg
::method hideAll                            -- (v0.96) put away whole: a narrow window shows one pane at a time
  expose dlg
  all = .array~of(dlg~newComboBox(dlg~IDAGENT), dlg~newEdit(dlg~IDTASK), dlg~newListBox(dlg~IDALOG))
  do id over .array~of(dlg~IDASKCODE, dlg~IDASKDOC, dlg~IDASKQ, dlg~IDSTOP, dlg~IDAPPLY, dlg~IDSHOW); all~append(dlg~newPushButton(id)); end
  call oodPark dlg, all
::method placeAt
  expose dlg
  use arg x, y, w, h
  if w < 6 | h < 6 then do; self~hideAll; return; end
  row = 22
  c = dlg~newComboBox(dlg~IDAGENT); c~moveTo(x, y); c~resizeTo(w, 160)
  e = dlg~newEdit(dlg~IDTASK); e~moveTo(x, y + row + 3); e~resizeTo(w, 36)
  by = y + row + 42
  bw = (w - 6) % 4
  bx = x
  do id over .array~of(dlg~IDASKCODE, dlg~IDASKDOC, dlg~IDASKQ, dlg~IDSTOP)
    b = dlg~newPushButton(id); b~moveTo(bx, by); b~resizeTo(bw, row)
    bx = bx + bw + 2
  end
  ly = by + row + 3
  lh = max(h - (ly - y) - row - 3, 20)
  l = dlg~newListBox(dlg~IDALOG); l~moveTo(x, ly); l~resizeTo(w, lh)
  bw = (w - 2) % 2
  b = dlg~newPushButton(dlg~IDAPPLY); b~moveTo(x, ly + lh + 3); b~resizeTo(bw, row)
  b = dlg~newPushButton(dlg~IDSHOW); b~moveTo(x + bw + 2, ly + lh + 3); b~resizeTo(bw, row)

/* the code editor, its proxy and scroll bars placed as one item */
::class OodStudioCodeBox public
::method init
  expose dlg id vbarId hbarId
  use arg dlg, id, vbarId, hbarId
::method placeAt
  expose dlg id vbarId hbarId
  use arg x, y, w, h
  sb = 14
  v = dlg~newPushButton(id)
  vb = dlg~newScrollBar(vbarId); hb = dlg~newScrollBar(hbarId)
  if w < 40 | h < 40 then do; call oodPark dlg, .array~of(v, vb, hb); return; end   -- the graph only (v0.52): no editor (put away: OodStudioPlacer, v0.60)
  v~moveTo(x, y); v~resizeTo(w - sb, h - sb)
  vb~moveTo(x + w - sb, y); vb~resizeTo(sb, h - sb)
  hb~moveTo(x, y + h - sb); hb~resizeTo(w - sb, sb)
  ed = dlg~editor
  if ed \== .nil then do
    ed~view~syncBars(.true)
    ed~view~paintAll
  end

/* the flow chart placed: moved, fitted and drawn again (the page and Qt do not
   repaint an owner-drawn control that moved) */
::class OodStudioChartBox public
::method init
  expose dlg id
  use arg dlg, id
::method placeAt
  expose dlg id
  use arg x, y, w, h
  b = dlg~newPushButton(id)
  if w < 12 | h < 12 then do; call oodPark dlg, .array~of(b); return; end   -- the code only (v0.52): no graph (put away: OodStudioPlacer, v0.60)
  b~moveTo(x, y); b~resizeTo(w, h)
  c = dlg~chart
  if c \== .nil then do
    c~fit
    c~redraw
  end

/* A breakpoint reached: shown by the traced program's own thread, which waits
   until it closes.  Continue (Enter or Escape), or run to the end with no
   more stops. */
::class OodTraceBreakDlg public subclass UserDialog
::method init
  expose sink n text
  use strict arg sink, n, text
  forward class (super) arguments (.array~new) continue
  self~create(40, 40, 240, 150, .OodUi~text("studio.breakTitle"), "CENTER")
::method defineDialog
  expose text
  self~createStaticText(10, 6, 6, 228, 18, "", text)
  self~createListBox(11, 6, 26, 228, 96, "VSCROLL")
  self~createPushButton(1, 6, 130, 70, 14, "DEFAULT", .OodUi~text("studio.continue"))
  self~createPushButton(12, 82, 130, 80, 14, "", .OodUi~text("studio.toEnd"), "onToEnd")
::method initDialog
  expose sink n
  lb = self~newListBox(11)
  changed = sink~changedAt(n)
  do v over sink~steps[n]["VARS"]
    parse var v name "=" val
    mark = "  "
    if changed~hasIndex(name) then mark = "* "
    lb~add(mark || name "=" val)
  end
::method onToEnd unguarded
  expose sink
  sink~runToEnd = .true
  self~ok

/* The model OodNameValueDlg edits, over three of the design's methods:
   put (setVar, setShared, addRequire), remove and the rows.  It answers ""
   or the design's reason, and remembers whether anything changed. */
::class OodStudioListModel public
::attribute changed
::method init
  expose design putMsg removeMsg rowsMsg
  use strict arg design, putMsg, removeMsg, rowsMsg
  self~changed = .false
::method rows
  expose design rowsMsg
  return design~send(rowsMsg)
::method put
  expose design putMsg
  use strict arg name, value
  signal on syntax name refused
  if putMsg~caselessEquals("addRequire") then design~send(putMsg, name)
  else design~send(putMsg, name, value)
  self~changed = .true
  return ""
refused:
  return condition("O")~message
::method remove
  expose design removeMsg
  use strict arg name
  signal on syntax name refused
  design~send(removeMsg, name)
  self~changed = .true
  return ""
refused:
  return condition("O")~message

/* the grid and its scroll bar placed as one item */
::class OodStudioGridBox public
::method init
  expose dlg id barId
  use arg dlg, id, barId
::method hideAll                            -- (a mode that puts it away, v0.60)
  expose dlg id barId
  call oodPark dlg, .array~of(dlg~newPushButton(id), dlg~newScrollBar(barId))
::method placeAt
  expose dlg id barId
  use arg x, y, w, h
  g = dlg~newPushButton(id); g~moveTo(x, y); g~resizeTo(w - 14, h)
  grid = dlg~surfaceControl(id)
  if grid \== .nil then grid~clientOrigin = .array~of(x, y)   -- (mapWindowPoints to a dialog with a menu bar is off in the page)
  b = dlg~newScrollBar(barId); b~moveTo(x + w - 14, y); b~resizeTo(14, h)

-- the same code target: both .nil, or the same kind, name and event
::routine sameTarget
  use strict arg a, b
  if a == .nil | b == .nil then return a == b
  if a~items \= b~items then return .false
  do i = 1 to a~items
    if \a[i]~caselessEquals(b[i]) then return .false
  end
  return .true

-- code laid out, or as it was when the layout refuses it
-- a refusal's own words: 93.900's text as given (its message adds a full stop)
::routine refusalText
  use strict arg c
  a = c~at("ADDITIONAL")
  if a \== .nil, a~items > 0 then return a[1]~string
  if c~at("MESSAGE") \== .nil then return c~at("MESSAGE")
  return c~at("ERRORTEXT")

/* the run's .output and .error: each line to the studio's output pane (v0.52) */
::class OodRunOutput public
::method init
  expose studio
  use strict arg studio
::method lineout unguarded
  expose studio
  use arg text = ""
  studio~appendOutput(text || "0a"x)
  return 0
::method say unguarded
  forward message "LINEOUT"
::method charout unguarded
  expose studio
  use arg text = ""
  studio~appendOutput(text)
  return 0
::method arrayout unguarded
  use arg lines
  do l over lines; self~lineout(l); end
  return 0
::method flush unguarded
  return 0

/* the menu's texts, recorded as they are asked for: id -> key (v0.55) */
::class OodMenuLabels public
::attribute used
::attribute last
::method init
  self~used = .array~new
::method text
  use strict arg key, ...
  self~last = key
  forward to (.OodUi)
::class OodLabelledMenuBar public subclass UserMenuBar   -- each popup's and item's id with the key of its text
::attribute labels
::method addPopup
  use arg id
  self~labels~used~append(.array~of(id, self~labels~last))
  forward class (super)
::method addItem
  use arg id
  self~labels~used~append(.array~of(id, self~labels~last))
  forward class (super)
