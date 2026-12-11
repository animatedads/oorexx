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

/* OodStudio.cls -- the designer's native front end, phase 1: a main window in
   ooDialog with a menu bar, the palette, the form (OodFormCanvas) and its
   properties (OodPropertyGrid), split by bars (OodSplitter).  It calls the
   same design model the browser page uses (OodDesign, OodDesigner.cls);
   the model does not change.  See docs/NATIVE_PLAN.md and docs/STUDIO.md.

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

/* ---- the main window ---- */
::class OodStudio public subclass UserDialog inherit OodSurfaceHost OodSplitterHost OodPropertyGridHost OodRichEditHost
::attribute design
::attribute bridge
::attribute canvas
::attribute grid
::attribute splitter
::attribute path                          -- the file the design was read from and is saved to ("" new)
::attribute dirty
::attribute kinds                         -- the palette's types, in its order
::attribute editor                        -- the code editor (OodRichEdit), phase 2
::attribute codeTarget                    -- what the editor holds: .nil, or .array("EVENT", control, event) / .array("METHOD", name)
::attribute treeMap                       -- a tree node's handle -> .array(what, name, event)
::constant IDTREE  140
::constant IDCODE  150
::constant IDPAL   200
::constant IDSTAT  130
::method init
  use strict arg path = ""
  forward class (super) arguments (.array~new) continue
  self~path = path; self~dirty = .false
  if path \== "" then self~design = self~readDesign(path)
  if self~design == .nil then do; self~design = .OodDesign~new; self~path = ""; end
  self~bridge = .OodStudioBridge~new(self~design)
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
  self~createListBox(self~IDPAL, 0, 0, 10, 10, "VSCROLL NOTIFY")
  self~defineSurface(100, 0, 0, 10, 10, "canvas", 101)
  self~definePropertyGrid(110, 0, 0, 10, 10, 111, 112, 113, 114, "grid")
  self~defineSplitBar(120, "bar1")
  self~defineSplitBar(121, "bar2")
  self~defineSplitBar(122, "bar3")
  self~defineSplitBar(123, "bar4")
  self~createTreeView(self~IDTREE, 0, 0, 10, 10, "LINES BUTTONS ATROOT SHOWSELALWAYS")
  self~defineRichEdit(self~IDCODE, 151, 0, 0, 40, 30, "code", 152, 153)
  self~createStaticText(self~IDSTAT, 4, 308, 400, 10, "", "")
::method initDialog
  self~buildMenu
  self~kinds = self~bridge~paletteKinds
  lb = self~newListBox(self~IDPAL)
  do t over self~kinds; lb~add(self~bridge~kindLabel(t)); end
  self~connectListBoxEvent(self~IDPAL, "SELCHANGE", "onPalette")
  self~connectListBoxEvent(self~IDPAL, "DBLCLK", "onPaletteDouble")
  self~canvas = .OodFormCanvas~new(self~bridge~canvasModel)
  self~canvas~listener = self
  self~grid = .OodPropertyGrid~new(self~bridge~properties("form"))
  self~grid~listener = self
  self~attachSurface(100, self~canvas, 101)
  self~attachPropertyGrid(110, self~grid)
  self~editor = self~richEdit(self~IDCODE, 151, 152, 153)
  self~scopeCode
  self~treeMap = .table~new
  self~connectTreeViewEvent(self~IDTREE, "SELCHANGED", "onTree")
  self~fillTree
  pal = .OodSplitPane~new("palette"); pal~fill(lb, 2)
  cv = .OodSplitPane~new("canvas"); cv~fill(self~newPushButton(100), 2)
  gp = .OodSplitPane~new("grid"); gp~fill(.OodStudioGridBox~new(self, 110, 114), 2)
  tp = .OodSplitPane~new("tree"); tp~fill(self~newTreeView(self~IDTREE), 2)
  ep = .OodSplitPane~new("code"); ep~fill(.OodStudioCodeBox~new(self, self~IDCODE, 152, 153), 2)
  code = .OodSplit~new("V", tp, ep, 150, 123)
  code~keep = "FIRST"; code~minFirst = 80; code~minSecond = 120
  centre = .OodSplit~new("H", cv, code, 0.55, 122)
  centre~minFirst = 80; centre~minSecond = 80
  inner = .OodSplit~new("V", centre, gp, 0.66, 121)
  inner~keep = "SECOND"; inner~minSecond = 140
  outer = .OodSplit~new("V", pal, inner, 120, 120)
  outer~keep = "FIRST"; outer~minFirst = 80
  self~splitter = .OodSplitter~new(outer)
  self~splitter~margins = "2 2 2 22"
  self~attachSplitter(self~splitter)
  self~connectResize("onStudioResize")
  self~placeStatus
  self~showTitle
  self~status(.OodUi~text("studio.ready"))
::method placeStatus private              -- the status line along the bottom
  r = self~clientRect
  s = self~newStatic(self~IDSTAT)
  s~moveTo(6, r~bottom - 18); s~resizeTo(r~right - 12, 16)
::method onStudioResize unguarded
  self~placeStatus
  return 0
::method buildMenu private
  T = .OodUi
  m = .UserMenuBar~new(300, , , .false)
  m~addPopup(301, T~text("studio.menu.file"))
  m~addItem(310, T~text("studio.new"), "", "onNew")
  m~addItem(311, T~text("studio.open"), "", "onOpen")
  m~addItem(312, T~text("studio.save"), "", "onSave")
  m~addItem(313, T~text("studio.saveAs"), "", "onSaveAs")
  m~addSeparator(314)
  m~addItem(315, T~text("studio.exit"), "END", "onExit")
  m~addPopup(302, T~text("studio.menu.edit"))
  m~addItem(320, T~text("studio.delete"), "", "onDelete")
  m~addItem(321, T~text("studio.selectAll"), "END", "onSelectAll")
  m~addPopup(303, T~text("studio.menu.layout"))
  m~addItem(330, T~text("studio.alignLeft"), "", "onAlignLeft")
  m~addItem(331, T~text("studio.alignTop"), "", "onAlignTop")
  m~addItem(332, T~text("studio.alignRight"), "", "onAlignRight")
  m~addItem(333, T~text("studio.alignBottom"), "", "onAlignBottom")
  m~addItem(334, T~text("studio.sameWidth"), "", "onSameWidth")
  m~addItem(335, T~text("studio.sameHeight"), "", "onSameHeight")
  m~addSeparator(336)
  m~addItem(337, T~text("studio.grid"), "CHECKED END", "onGrid")
  m~addPopup(304, T~text("studio.menu.help"), "END")
  m~addItem(340, T~text("studio.about"), "END", "onAbout")
  m~complete
  m~attachTo(self)
  self~setMenuBar(m)
::method setMenuBar private
  expose menuBar
  use arg menuBar
::method status unguarded
  use strict arg text
  self~newStatic(self~IDSTAT)~setText(text)
::method showTitle unguarded
  t = .OodUi~text("studio.title", self~design~getProp("form", "name"))
  if self~path \== "" then t = t "-" filespec("name", self~path)
  if self~dirty then t = t "*"
  self~setTitle(t)
::method changed unguarded private        -- the design changed: the canvas and the tree follow, the title shows it
  use strict arg treeToo = .true
  self~dirty = .true
  self~bridge~syncModel(self~canvas~model)
  self~canvas~refresh
  if treeToo then self~fillTree
  self~showTitle

/* ---- the palette ---- */
::method onPalette unguarded
  i = self~newListBox(self~IDPAL)~selectedIndex
  if i < 1 then return 0
  t = self~kinds[i]
  if .OodCatalog~kind(t)~nonvisual then do  -- a menu item or a timer: no place on the form
    self~addKind(t, 0, 0)
    return 0
  end
  self~canvas~placeKind = t
  self~status(.OodUi~text("studio.place", self~bridge~kindLabel(t)))
  return 0
::method onPaletteDouble unguarded         -- added at the form's top left, below the last one
  i = self~newListBox(self~IDPAL)~selectedIndex
  if i < 1 then return 0
  self~canvas~placeKind = ""
  self~addKind(self~kinds[i], 8, 8)
  return 0
::method addKind unguarded
  use strict arg type, x, y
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
::method fillTree unguarded               -- the tree built again from the design; its marks: * has code
  tv = self~newTreeView(self~IDTREE)
  tv~deleteAll
  self~treeMap = .table~new
  d = self~design
  self~treeOwner("form", .OodUi~text("studio.tree.form", d~getProp("form", "name")))
  do c over d~controls
    self~treeOwner(c~name, c~name "("self~bridge~kindLabel(c~type)")")
  end
  top = tv~add(.OodUi~text("studio.tree.methods"), , , "EXPANDED")
  self~treeMap[top] = .array~of("METHODS", "", "")
  do m over d~methodNames~makeArray(" ")
    if m == "" then iterate
    h = tv~add( , m)
    self~treeMap[h] = .array~of("METHOD", m, "")
  end
  h = tv~add( , .OodUi~text("studio.tree.newMethod"))
  self~treeMap[h] = .array~of("NEWMETHOD", "", "")
::method treeOwner private
  use strict arg name, label
  tv = self~newTreeView(self~IDTREE)
  d = self~design
  evs = d~eventNames(name)
  flags = ""
  if evs \== "" then flags = "EXPANDED"
  top = tv~add(label, , , flags)
  self~treeMap[top] = .array~of("OWNER", name, "")
  do ev over evs~makeArray(" ")
    if ev == "" then iterate
    t = ev
    if d~getEventCode(name, ev) \== "" then t = "*" ev
    h = tv~add( , t)
    self~treeMap[h] = .array~of("EVENT", name, ev)
  end
::method onTree unguarded
  use arg id, old, oldData, new
  w = self~treeMap[new]
  if w == .nil then return 0
  select
    when w[1] == "EVENT" then do            -- its control selected on the form too (the grid shows it)
      it = self~canvas~model~item(w[2])
      if it \== .nil then self~canvas~select(it)
      self~openCode(.array~of("EVENT", w[2], w[3]))
    end
    when w[1] == "METHOD" then self~openCode(.array~of("METHOD", w[2]))
    when w[1] == "OWNER" then do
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
  end
  else do
    code = d~getMethod(target[2])
    head = "::method" target[2]
  end
  self~codeTarget = target
  self~editor~setText(code)
  self~editor~after
  self~status(head)
::method commitCode unguarded             -- what the editor holds, kept in the design: .true if kept
  t = self~codeTarget
  if t == .nil then return .true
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
  self~showTitle
  return .true
refused:
  self~status(condition("O")~message)
  return .false
::method closeCode unguarded              -- the editor emptied, nothing open (a new or another design)
  self~commitCode
  self~codeTarget = .nil
  self~editor~setText("")
  self~editor~after
::method scopeCode unguarded private      -- the editor knows ooRexx, and the form's own methods for completion
  expose codeScope
  codeScope = oodUseRexx(self~editor)
  signal on syntax name noScope
  codeScope~read(self~design~generate)
noScope:
  return

/* ---- the menu ---- */
::method onNew unguarded
  self~closeCode
  self~design = .OodDesign~new
  self~bridge~design = self~design
  self~path = ""; self~dirty = .false
  self~canvas~setModel(self~bridge~canvasModel)
  self~showProperties("form")
  self~fillTree
  self~showTitle
  self~status(.OodUi~text("studio.newDone"))
::method onOpen unguarded
  f = fileNameDialog("*.rex", self~hwnd, "Rexx programs (*.rex)'0'*.rex'0'All files'0'*.*'0'", "LOAD")
  if f == "" | f == 0 then return
  self~openFile(f)
::method openFile unguarded
  use strict arg f
  d = self~readDesign(f)
  if d == .nil then do; self~status(.OodUi~text("studio.notDesign", f)); return .false; end
  self~closeCode
  self~design = d; self~bridge~design = d
  self~path = f; self~dirty = .false
  self~canvas~setModel(self~bridge~canvasModel)
  self~showProperties("form")
  self~fillTree
  self~showTitle
  self~status(.OodUi~text("studio.opened", f))
  return .true
::method onSave unguarded
  self~commitCode
  if self~path == "" then return self~onSaveAs
  return self~saveTo(self~path)
::method onSaveAs unguarded
  self~commitCode
  f = fileNameDialog(self~design~getProp("form", "name")".rex", self~hwnd, "Rexx programs (*.rex)'0'*.rex'0'", "SAVE")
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
  self~path = f; self~dirty = .false
  self~showTitle
  self~status(.OodUi~text("studio.saved", f))
  return .true
unsaved:
  self~status(.OodUi~text("studio.notSaved", f))
  return .false
::method cancel unguarded                 -- Escape: the code editor, the canvas or the grid first (a list, an editor, a drag, a selection)
  if self~richEditTookEscape then return 0
  if self~surfaceTookEscape then return 0
  forward class (super)
::method onExit unguarded
  self~cancelNow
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

/* the code editor, its proxy and scroll bars placed as one item */
::class OodStudioCodeBox public
::method init
  expose dlg id vbarId hbarId
  use arg dlg, id, vbarId, hbarId
::method placeAt
  expose dlg id vbarId hbarId
  use arg x, y, w, h
  sb = 14
  v = dlg~newPushButton(id); v~moveTo(x, y); v~resizeTo(w - sb, h - sb)
  b = dlg~newScrollBar(vbarId); b~moveTo(x + w - sb, y); b~resizeTo(sb, h - sb)
  b = dlg~newScrollBar(hbarId); b~moveTo(x, y + h - sb); b~resizeTo(w - sb, sb)
  ed = dlg~editor
  if ed \== .nil then do
    ed~view~syncBars(.true)
    ed~view~paintAll
  end

/* the grid and its scroll bar placed as one item */
::class OodStudioGridBox public
::method init
  expose dlg id barId
  use arg dlg, id, barId
::method placeAt
  expose dlg id barId
  use arg x, y, w, h
  g = dlg~newPushButton(id); g~moveTo(x, y); g~resizeTo(w - 14, h)
  grid = dlg~surfaceControl(id)
  if grid \== .nil then grid~clientOrigin = .array~of(x, y)   -- (mapWindowPoints to a dialog with a menu bar is off in the page)
  b = dlg~newScrollBar(barId); b~moveTo(x + w - 14, y); b~resizeTo(14, h)
