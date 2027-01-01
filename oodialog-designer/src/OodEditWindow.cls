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

/* OodEditWindow.cls -- the editor as a place to work in: the whole screen, many
   texts on tabs, a side pane of tools (files, names, bookmarks, what was found,
   what was copied, macros, templates), a map of the text, a status line.  The
   work is OodEditDesk's; the text's is OodRichEdit's.
     call oodEditFiles .array~of("a.rex", "b.cls")          -- files
     .OodEditWindow~new("Shop", places, start, caret)~execute("SHOWTOP")
   Design: docs/EDITOR.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class OodEditWindow public subclass OodCompareWindow
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-31"
::attribute desk get
::attribute savedSome get                 -- something was saved: the host shows its things again
::attribute isFull get
::attribute openFull                      -- it opens on the whole screen
::method init
  expose title places start caret folder session desk savedSome pane busy sideShown found backs options isFull escAt
  use strict arg title, places = (.array~new), start = .nil, caret = 1, folder = "", session = .false, full = .true   -- folder: where macros, templates and (session) the open files are kept
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~openFull = full
  desk = .nil; savedSome = .false; isFull = .false; pane = "FILES"; busy = .false; sideShown = .true
  found = .OodFindState~new; backs = .array~new; options = .directory~new; escAt = 0
  parse value .DlgUtil~screenSize~makeString("L", " ") with sw sh .   -- dialog units
  if full then self~create(0, 0, sw - 4, sh - 24, title, "THICKFRAME MAXIMIZEBOX")
  else self~create(4, 4, 560, 330, title, "CENTER THICKFRAME MAXIMIZEBOX")
  self~buildMenu
/* ---- the menus: .array~of(text's key, what, key shown); what: an editor's
   command, or "." and a method of this window; "-" a line ---- */
::method menus class
  return .array~of( -
    .array~of("ew.m.file", .array~of("ew.new", ".onNew", "Ctrl+N"), .array~of("ew.openFile", ".onOpen", "Ctrl+O"), .array~of("ew.openFolder", ".onFolder", ""), .array~of("-"), -
      .array~of("ew.save", ".onSave", "Ctrl+S"), .array~of("ew.saveAs", ".onSaveAs", ""), .array~of("ew.saveAll", ".onSaveAll", "Ctrl+Shift+S"), .array~of("ew.reload", ".onReload", ""), .array~of("-"), -
      .array~of("ew.close", ".onCloseText", "Ctrl+F4"), .array~of("ew.exit", ".onExit", "Ctrl+Q")), -
    .array~of("ew.m.edit", .array~of("ew.undo", "undo", "Ctrl+Z"), .array~of("ew.redo", "redo", "Ctrl+Y"), .array~of("ew.all", "selectAll", "Ctrl+A"), .array~of("-"), -
      .array~of("ed.duplicate", "duplicateLines", "Ctrl+Shift+D"), .array~of("ed.deleteLines", "deleteLines", "Ctrl+Shift+K"), .array~of("ed.up", "moveLinesUp", "Alt+Up"), .array~of("ed.down", "moveLinesDown", "Alt+Down"), -
      .array~of("ed.comment", "toggleComment", "Ctrl+/"), .array~of("-"), .array~of("ew.over", "toggleOverwrite", "Ins"), .array~of("ed.column", "columnMode", "Alt+C"), .array~of("ed.numbers", "insertNumbers", ""), -
      .array~of("ed.nextSame", "selectNextSame", "Ctrl+D"), .array~of("ed.allSame", "selectAllSame", "Ctrl+Shift+L"), .array~of("ew.assist", "assist", "Ctrl+Space")), -
    .array~of("ew.m.search", .array~of("ew.find", "find", "Ctrl+F"), .array~of("ew.replace", "replace", "Ctrl+H"), .array~of("ew.findNext", "findNext", "F3"), .array~of("ew.findPrevious", "findPrevious", "Shift+F3"), .array~of("-"), -
      .array~of("ed.findFiles", "findInFiles", "Ctrl+Shift+F"), .array~of("ed.nextResult", "nextResult", "F4"), .array~of("-"), -
      .array~of("ed.definition", "definition", "F12"), .array~of("ed.uses", "uses", "Shift+F12"), .array~of("ed.rename", "rename", "Shift+F6"), .array~of("ed.names", "names", "Ctrl+T"), .array~of("ed.back", "goBack", "Alt+Left"), .array~of("-"), -
      .array~of("ed.goto", "gotoLine", "Ctrl+G"), .array~of("ed.bracket", "gotoBracket", "Ctrl+]"), .array~of("ed.mark", "toggleBookmark", "Ctrl+F2"), .array~of("ed.nextMark", "nextBookmark", "F2")), -
    .array~of("ew.m.lines", .array~of("ed.sort", "sortLines", ""), .array~of("ew.sortDown", "sortLinesDown", ""), .array~of("ew.turn", "reverseLines", ""), .array~of("ed.unique", "uniqueLines", ""), .array~of("ed.join", "joinLines", ""), .array~of("-"), -
      .array~of("ed.trim", "trimLines", ""), .array~of("ew.tabs", "tabsToBlanks", ""), .array~of("ew.upper", "upperCase", ""), .array~of("ew.lower", "lowerCase", ""), .array~of("ew.lineEnds", ".onLineEnds", "")), -
    .array~of("ew.m.view", .array~of("ew.full", ".onFull", "F11"), .array~of("ew.side", ".onSide", "Ctrl+B"), .array~of("ew.beside", ".onBeside", "Ctrl+\"), .array~of("ew.over2", ".onOver", ""), .array~of("ew.otherPane", ".onOtherPane", "F6"), .array~of("ew.nextText", ".onNextText", "Ctrl+PgDn"), .array~of("ew.prevText", ".onPrevText", "Ctrl+PgUp"), .array~of("-"), -
      .array~of("ew.blanks", ".onBlanks", ""), .array~of("ew.margin", ".onMargin", ""), .array~of("ew.lineMark", ".onLineMark", ""), .array~of("ew.same", ".onSame", ""), .array~of("-"), -
      .array~of("ew.larger", "zoomIn", "Ctrl+="), .array~of("ew.smaller", "zoomOut", "Ctrl+-"), .array~of("ew.normal", "zoomNormal", "Ctrl+0"), .array~of("-"), -
      .array~of("ed.fold", "toggleFold", "Alt+["), .array~of("ed.foldAll", "foldAll", "Alt+Shift+["), .array~of("ed.unfoldAll", "unfoldAll", "Alt+Shift+]"), .array~of("ed.matches", "foldMatches", ""), .array~of("-"), .array~of("ew.language", ".onLanguage", "")), -
    .array~of("ew.m.compare", .array~of("ew.cmpSaved", ".onCompareSaved", ""), .array~of("ew.cmpNext", ".onCompareNext", ""), .array~of("ew.cmpFile", ".onCompareFile", "")), -
    .array~of("ew.m.tools", .array~of("ew.spelling", ".onSpelling", "F7"), .array~of("-"), .array~of("ed.record", "recordMacro", "Ctrl+Alt+R"), .array~of("ed.play", "playMacro", "Ctrl+Alt+P"), .array~of("ew.macros", ".onMacros", ""), .array~of("ew.templates", ".onTemplates", "")))
::constant ITEMS 1100
::method buildMenu private
  expose menuBar entries
  menuBar = .UserMenuBar~new(1000, , , .false)
  entries = .array~new; p = 1000; n = self~ITEMS
  all = .OodEditWindow~menus
  do i = 1 to all~items
    p += 1
    last = ""; if i = all~items then last = "END"
    menuBar~addPopup(p, .OodUi~text(all[i][1]), last)
    do k = 2 to all[i]~items
      e = all[i][k]; n += 1; entries[n - self~ITEMS] = e
      last = ""; if k = all[i]~items then last = "END"
      if e[1] == "-" then do; menuBar~addSeparator(n); iterate; end
      t = .OodUi~text(e[1]); if e[3] \== "" then t = t || "09"x || e[3]
      menuBar~addItem(n, t, last, "onMenu")
    end
  end
  menuBar~complete
  menuBar~attachTo(self)
::method ticked unguarded private         -- a menu's tick
  expose menuBar entries
  use strict arg what, on
  do i = 1 to entries~items
    if entries[i][1] == "-" then iterate
    if entries[i][2] \== what then iterate
    if on then menuBar~check(self~ITEMS + i)
    else menuBar~uncheck(self~ITEMS + i)
  end
::method onMenu unguarded
  expose entries act
  use arg id
  what = entries[id - self~ITEMS][2]
  ed = act
  ed~proxy~focus
  if what~left(1) == "." then self~send(what~substr(2))
  else ed~run(what)
  return 0
/* ---- the window ---- */
::method defineDialog
  self~defineRichEdit(200, 201, 110, 16, 420, 270, "text", 202, 203)   -- (first: the keys are its from the start)
  self~defineRichEdit(204, 205, 320, 16, 200, 270, "text2", 206, 207)  -- (v0.101) the same text a second time
  self~defineSplitBar(222, "panes")
  self~createTab(100, 0, 0, 10, 10, "")
  self~createComboBox(110, 0, 0, 100, 90, "LIST VSCROLL")
  self~createEdit(111, 0, 0, 100, 12, "AUTOSCROLLH")
  self~createListView(112, 0, 0, 100, 100, "REPORT SHOWSELALWAYS SINGLESEL NOHEADER")
  self~defineSurface(220, 540, 16, 10, 270, "map")
  self~defineSplitBar(221, "side")
  self~createStaticText(190, 4, 300, 300, 10, "", "")
  self~createStaticText(191, 310, 300, 240, 10, "RIGHT", "")
::method initDialog
  expose desk ed places start caret folder session split sp map side pane options sideShown ed2 act inner paneA mirroring
  ed = self~richEdit(200, 201, 202, 203)
  ed~showFolds = .true
  ed~commands = .OodWindowCommands~new
  .OodWindowCommands~bindTo(ed~keyMap)
  ed2 = self~richEdit(204, 205, 206, 207)
  ed2~showFolds = .true; ed2~commands = ed~commands
  .OodWindowCommands~bindTo(ed2~keyMap)
  act = ed; mirroring = .false
  desk = .OodEditDesk~new(ed, folder)
  ed2~templates = ed~templates
  desk~places = places
  cb = self~newComboBox(110)
  do p over .OodEditDesk~panes; cb~add(.OodUi~text("ew.pane."p)); end
  cb~selectIndex(1)
  self~connectComboBoxEvent(110, "SELCHANGE", "onPane")
  self~connectEditEvent(111, "CHANGE", "onFilter")
  lv = self~newListView(112)
  lv~insertColumn(0, "", 78); lv~insertColumn(1, "", 48)
  self~connectListViewEvent(112, "ACTIVATE", "onRow")
  self~connectTabEvent(100, "SELCHANGE", "onTab")
  map = .OodTextMap~new(ed)
  self~attachSurface(220, map)
  side = .OodSplitPane~new("side")
  side~designW = 220; side~designH = 400
  side~add(cb, 2, 2, 216, 24, "LTR"); side~add(self~newEdit(111), 2, 28, 216, 22, "LTR"); side~add(lv, 2, 54, 216, 344, "LTRB")
  paneA = self~editorPane("text", ed, 200, 202, 203)
  inner = .OodSplit~new("V", paneA, self~editorPane("text2", ed2, 204, 206, 207), 0.5, 222)
  inner~minFirst = 60; inner~minSecond = 60
  split = .OodSplit~new("V", side, inner, 220, 221)
  split~keep = "FIRST"; split~minFirst = 120; split~minSecond = 160
  sp = .OodSplitter~new(split)
  sp~margins = "2 28 18 22"
  self~attachSplitter(sp)
  self~connectResize("onSize")
  self~placeRest
  -- as it was left, or as a person who has not chosen gets it
  options["blanks"] = 0; options["margin"] = 0; options["line"] = 1; options["same"] = 1; options["side"] = 1; options["size"] = 10; options["panes"] = 0
  kept = desk~keptText("session")
  do o over desk~restore(kept, session); parse var o n v; if options~hasIndex(n) & v~dataType("W") then options[n] = v; end
  self~applyOptions
  signal on syntax name unread
  if start \== .nil then do
    do p over start; desk~open(p); end
    ed~moveTo(min(caret, ed~buffer~length + 1))
  end
unread:
  if desk~at = 0 then desk~newText
  if options["side"] = 0 then self~showSide(.false)
  ed~listener = self; ed2~listener = self
  self~showPanes(options["panes"])
  ed~after
  if self~openFull then self~onFull
  self~showAll
  ed~proxy~focus
  return .false                           -- (the focus is where it should be: not on the first control)
::method applyOptions unguarded private
  expose options ed ed2
  do e over .array~of(ed, ed2)
    e~showBlanks = options["blanks"]; e~rightMargin = options["margin"]; e~lineMark = options["line"]; e~markSame = options["same"]
    e~view~fontSize = options["size"]
    e~invalidateAll
  end
  self~ticked(".onBlanks", ed~showBlanks); self~ticked(".onMargin", ed~rightMargin > 0)
  self~ticked(".onLineMark", ed~lineMark); self~ticked(".onSame", ed~markSame); self~ticked(".onSide", options["side"])
  self~ticked(".onBeside", options["panes"] = 1); self~ticked(".onOver", options["panes"] = 2)
::method option unguarded private
  expose options ed ed2
  use strict arg name, value
  options[name] = value
  self~applyOptions
  ed~holdView; ed~after
  if options["panes"] > 0 then do; ed2~holdView; ed2~after; end
  return 0
/* ---- two panes, one text (v0.101) ---- */
::method onBeside unguarded
  expose options
  if options["panes"] = 1 then return self~showPanes(0)
  return self~showPanes(1)
::method onOver unguarded
  expose options
  if options["panes"] = 2 then return self~showPanes(0)
  return self~showPanes(2)
::method onOtherPane unguarded            -- the keys to the other pane; with one pane, two are made
  expose options act ed ed2
  if options["panes"] = 0 then self~showPanes(1)
  if act == ed then act = ed2
  else act = ed
  act~proxy~focus
  self~showPlace
  return 0
::method showPanes unguarded private      -- 0: one; 1: two, side by side; 2: two, one over the other
  expose split sp inner paneA options ed ed2 act seconds
  use strict arg n
  if n \= 1 & n \= 2 then n = 0
  options["panes"] = n
  if n = 0 then do
    split~second = paneA
    act = ed
    ed~twinned = .false
    if var("SECONDS") then seconds[ed2~buffer] = .array~of(ed2~sel~anchor, ed2~sel~caret, ed2~view~topRow)
    ed2~newText
  end
  else do
    split~second = inner
    inner~turn("VH"~substr(n, 1))
    self~shareNow
  end
  do id over .array~of(204, 205, 206, 207, 222)
    c = self~newPushButton(id)
    if n = 0 then c~hide
    else c~show
  end
  sp~relayout
  self~surfacesMoved
  self~option("panes", n)
  act~proxy~focus
  return 0
::method shareNow unguarded private       -- the second pane shows what the first does: another tab or language, or none yet
  expose desk ed ed2 options seconds
  if options["panes"] = 0 then return
  if ed2~buffer == ed~buffer then return
  t = desk~current
  if t == .nil then return
  if \var("SECONDS") then seconds = .identityTable~new   -- where the second pane was in each text
  seconds[ed2~buffer] = .array~of(ed2~sel~anchor, ed2~sel~caret, ed2~view~topRow)
  ed2~newText
  .OodLanguages~use(ed2, t~lang)
  ed2~shareText(ed)
  was = seconds[ed~buffer]
  if was == .nil then ed2~view~setTop(ed~view~topRow, 1)
  else do; ed2~select(was[1], was[2]); ed2~view~setTop(was[3], 1); ed2~view~clampTop; end
  ed2~holdView
  ed2~after
::method oodre_focus unguarded            -- which pane the keys and the menus go to
  expose act
  use arg wParam
  forward class (super) continue
  e = self~richEditFor(wParam // 65536)
  if e \== .nil then do; act = e; self~showPlace; end
  return 0
::method onSize unguarded
  self~placeRest
  return 0
::method placeRest unguarded private
  r = self~clientRect; w = r~right; h = r~bottom
  tc = self~newTab(100); tc~moveTo(2, 2); tc~resizeTo(w - 4, 25)
  self~newPushButton(220)~moveTo(w - 16, 28); self~newPushButton(220)~resizeTo(14, max(10, h - 50))
  half = w % 2
  self~newStatic(190)~moveTo(6, h - 18); self~newStatic(190)~resizeTo(max(10, half - 8), 16)
  self~newStatic(191)~moveTo(half, h - 18); self~newStatic(191)~resizeTo(max(10, w - half - 6), 16)
  self~surfacesMoved
::method onFull unguarded                 -- the whole screen, and back
  expose isFull was
  if \isFull then do
    p = self~getRealPos; s = self~getRealSize
    was = .array~of(p~x, p~y, s~width, s~height)
    if self~openFull then was = .array~of(40, 40, s~width * 4 % 5, s~height * 4 % 5)   -- (it was opened on the whole screen)
    self~moveTo(0, 0); self~resizeTo(.DlgUtil~getSystemMetrics(0), .DlgUtil~getSystemMetrics(1))
  end
  else do; self~moveTo(was[1], was[2]); self~resizeTo(was[3], was[4]); end
  isFull = \isFull
  self~ticked(".onFull", isFull)
  return 0
::method onSide unguarded
  expose sideShown
  return self~showSide(\sideShown)
::method showSide unguarded private
  expose split sp sideShown options sideWas
  use strict arg on
  if on then do; split~minFirst = 120; split~position = max(sideWas, 120); end
  else do; sideWas = split~position; split~minFirst = 0; split~position = 0; end
  sideShown = on
  sp~relayout
  self~surfacesMoved
  return self~option("side", on)
/* ---- what is shown ---- */
::method showAll unguarded private        -- tabs, pane, map, status
  expose pane
  self~shareNow
  self~drawTabs
  if pane \== "FILES" then self~fillPane
  self~showMap
  self~showPlace
::method drawTabs unguarded private
  expose busy desk labels pane
  busy = .true
  now = desk~at
  labels = .array~new
  tc = self~newTab(100)
  tc~deleteAll
  do t over desk~texts; labels~append(t~title); tc~addSequence(t~title); end
  if now > 0 then tc~selectIndex(now - 1)
  busy = .false
  if desk~current \== .nil then self~setTitle(desk~current~label)
  if pane == "FILES" then self~fillPane    -- (its rows have the stars too)
::method onTab unguarded
  expose busy desk
  if busy then return 0
  i = self~newTab(100)~selectedIndex + 1
  if i >= 1 & i <= desk~texts~items then self~showText(i)
  return 0
::method showText unguarded private
  expose desk ed
  use strict arg i
  desk~show(i)
  self~showAll
  ed~proxy~focus
::method showMap unguarded private
  expose map
  map~redraw
::method showPlace unguarded private      -- line, column, what is selected, how it is typed and kept
  expose act desk
  if desk == .nil then return
  if desk~at = 0 then return
  ed = act                                -- (the pane that has the keys)
  t = desk~current
  p = ed~buffer~posOf(ed~sel~caret)
  s = .OodUi~text("ew.at", p[1], p[2], ed~buffer~lineCount)
  n = ed~sel~end - ed~sel~start
  if n > 0 then s = s "  " || .OodUi~text("ew.selected", n)
  if ed~overwrite then s = s "  " || .OodUi~text("ew.OVR")
  if ed~columnMode then s = s "  " || .OodUi~text("ew.COL")
  if ed~recording then s = s "  " || .OodUi~text("ew.REC")
  k = "LF"; if t~crlf then k = "CR LF"
  self~newStatic(191)~setText(s "  "k "  "t~lang)
::method fillPane unguarded private
  expose desk pane shownRows
  filter = self~newEdit(111)~getText~strip
  shownRows = desk~rows(pane, filter)
  lv = self~newListView(112)
  lv~deleteAll
  do r over shownRows; lv~addRow(, , r[1]~left(min(120, r[1]~length)), r[2]); end
  if shownRows~items > 0 then do; lv~select(0); lv~focus(0); end
::method onPane unguarded
  expose pane
  i = self~newComboBox(110)~selectedIndex
  if i > 0 then pane = .OodEditDesk~panes[i]
  self~fillPane
  return 0
::method showPane unguarded private
  expose pane sideShown
  use strict arg name
  pane = name
  self~newEdit(111)~setText("")
  self~newComboBox(110)~selectIndex(.OodEditDesk~panes~index(name))
  if \sideShown then self~showSide(.true)
  self~fillPane
::method onFilter unguarded
  self~fillPane
  return 0
::method onRow unguarded                  -- a row of the pane: opened, gone to, put in, played
  expose desk act shownRows
  ed = act
  i = self~newListView(112)~selected
  if \i~dataType("W") then return 0
  if i < 0 | i >= shownRows~items then return 0
  w = shownRows[i + 1][3]
  select case w[1]
    when "OPEN" then self~openPlace(w[2])
    when "FILE" then self~openPlace(.OodFilePlace~new(w[2]))
    when "GOTO" then self~go(w[2], w[3], w[4], w[5])
    when "INSERT" then do; ed~run("insertText", w[2]); ed~proxy~focus; end
    when "TEMPLATE" then do; ed~expandTemplate(w[2]); ed~after; ed~proxy~focus; end
    when "PLAY" then do; ed~macro = desk~macroNamed(w[2]); ed~run("playMacro"); ed~proxy~focus; end
    otherwise nop
  end
  return 0
::method openPlace unguarded private      -- .true if it is open now
  expose desk ed
  use strict arg p
  signal on syntax name refused
  desk~open(p)
  self~showAll
  ed~proxy~focus
  return .true
refused:
  c = condition("O"); t = c~message
  if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  self~say2(t)
  return .false
::method go unguarded private             -- to a line of a text, open or not; where one was is remembered
  expose desk ed backs
  use strict arg p, line, column = 1, length = 0
  if desk~at > 0 then do
    backs~append(.array~of(desk~current, ed~sel~caret))
    if backs~items > 50 then backs~delete(1)
  end
  if desk~opened(p) \== desk~current then if \self~openPlace(p) then return
  b = ed~buffer
  a = b~offsetOf(min(max(1, line), b~lineCount), max(1, column))
  ed~select(a, min(b~length + 1, a + length))
  ed~after
  ed~proxy~focus
/* ---- the editor tells ---- */
::method editorNote unguarded
  expose desk ed map pane labels found ed2 act options mirroring
  use arg e, what
  if desk == .nil then return
  if desk~at = 0 then return
  if options["panes"] > 0 & what == "TEXT" & \mirroring then do   -- (v0.101) the other pane shows it too
    mirroring = .true
    if e == ed then ed2~mirror
    else ed~mirror
    mirroring = .false
  end
  if e == ed2 then do
    if options["panes"] = 0 then return
    if "CARET TEXT SCROLL BOOKMARK COLUMN OVERWRITE ZOOM COPY MACRO"~wordPos(what) = 0 then   -- (a command of the window's: from where the caret is here)
      ed~select(ed2~sel~anchor, ed2~sel~caret)
  end
  here = e
  select case what
    when "CARET" then self~showPlace
    when "TEXT" then do
      if labels[desk~at] \== desk~current~title then self~drawTabs
      self~showPlace; self~showMap
    end
    when "SCROLL" then self~showMap
    when "BOOKMARK" then do; self~showMap; if pane == "MARKS" then self~fillPane; end
    when "COLUMN", "OVERWRITE", "ZOOM" then do
      self~showPlace
      if what == "ZOOM" then do; self~option("size", here~view~fontSize); self~say2(.OodUi~text("ew.size", here~view~fontSize)); end
    end
    when "COPY" then do; desk~keepClip(here~selectedText); if pane == "CLIPS" then self~fillPane; end
    when "MACRO" then do
      self~showPlace
      if here~recording then self~say2(.OodUi~text("ed.recording"))
      else if here~macro \== .nil then if here~macro~steps~items > 0 then do   -- kept under a name of its own
        n = 1
        do while desk~macroNamed(.OodUi~text("ew.macroName", n)) \== .nil; n += 1; end
        n = .OodUi~text("ew.macroName", n)
        desk~keepMacro(n, here~macro)
        desk~keepMacros
        self~say2(.OodUi~text("ew.macroKept", n))
        if pane == "MACROS" then self~fillPane
      end
    end
    when "FINDINFILES" then self~findInFiles
    when "NEXTRESULT" then self~nextFound(1)
    when "PREVIOUSRESULT" then self~nextFound(-1)
    when "DEFINITION" then self~goDefinition
    when "USES" then self~showUses
    when "RENAME" then self~renameHere
    when "NAMES" then do; self~showPane("NAMES"); self~newEdit(111)~assignFocus; end
    when "BACK" then self~goBack
    otherwise if what~left(1) == "." then self~send(what~substr(2))   -- (OodWindowCommands)
  end
/* ---- files ---- */
::method onNew unguarded
  expose desk ed
  desk~newText
  self~showAll
  ed~proxy~focus
  return 0
::method onOpen unguarded
  f = fileNameDialog("", self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "LOAD", .OodUi~text("studio.whichFile"))
  if f == "" | f == 0 then return 0
  self~openPlace(.OodFilePlace~new(f))
  return 0
::method onFolder unguarded               -- a folder's files in the pane
  expose desk folderShown
  if \var("FOLDERSHOWN") then folderShown = directory()
  d = .OodLineDlg~new(.OodUi~text("ew.folderTitle"), .OodUi~text("ew.folderAsk"), folderShown)
  if d~execute("SHOWTOP") \= 1 then return 0
  signal on syntax name refused
  desk~places = oodFolderPlaces(d~answer, "*")
  folderShown = d~answer
  self~showPane("FILES")
  self~say2(.OodUi~text("ew.folderShown", desk~places~items, d~answer))
  return 0
refused:
  self~say2(.OodUi~text("cmp.notThere", d~answer))
  return 0
::method onSave unguarded
  expose desk
  if desk~at > 0 then self~saveText(desk~at)
  return 0
::method saveText unguarded private       -- .true if it is saved
  expose desk savedSome
  use strict arg i
  t = desk~texts[i]
  if t~place == .nil then return self~saveNamed(i)
  if desk~changedOutside(t) then if askDialog(.OodUi~text("ew.askOutside", t~label)) \= 1 then return .false
  why = desk~save(i)
  if why \== "" then do; self~say2(why); return .false; end
  savedSome = .true
  self~drawTabs; self~showPlace
  self~say2(.OodUi~text("cmp.saved", t~label))
  return .true
::method saveNamed unguarded private
  expose desk savedSome
  use strict arg i
  name = desk~texts[i]~label
  f = fileNameDialog(name, self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "SAVE")
  if f == "" | f == 0 then return .false
  why = desk~saveAs(i, f)
  if why \== "" then do; self~say2(why); return .false; end
  savedSome = .true
  self~showAll
  self~say2(.OodUi~text("cmp.saved", f))
  return .true
::method onSaveAs unguarded
  expose desk
  if desk~at > 0 then self~saveNamed(desk~at)
  return 0
::method onSaveAll unguarded
  self~saveAll
  return 0
::method saveAll unguarded private        -- .true if nothing is left to save
  expose desk
  do i = 1 to desk~texts~items
    if desk~texts[i]~isChanged then if \self~saveText(i) then return .false
  end
  return .true
::method onReload unguarded
  expose desk
  t = desk~current
  if t~place == .nil then return 0
  if t~isChanged then if askDialog(.OodUi~text("ew.askReload", t~label)) \= 1 then return 0
  signal on syntax name gone
  desk~reload(desk~at)
  self~showAll
  return 0
gone:
  self~say2(.OodUi~text("cmp.notThere", t~label))
  return 0
::method onCloseText unguarded
  expose desk ed
  t = desk~current
  if t~isChanged then do
    if askDialog(.OodUi~text("ew.askSave", t~label)) = 1 then if \self~saveText(desk~at) then return 0
  end
  desk~close(desk~at)
  if desk~at = 0 then desk~newText
  self~showAll
  ed~proxy~focus
  return 0
::method onExit unguarded
  self~closing
  return 0
::method closing unguarded
  expose desk session options
  if desk \== .nil then do
    u = desk~unsaved
    do i = u~items to 1 by -1             -- (a text never saved with nothing in it is no loss)
      if u[i]~place == .nil & u[i]~text~strip == "" then u~delete(i)
    end
    if u~items > 0 then if askDialog(.OodUi~text("ew.askSaveAll", u~items)) = 1 then if \self~saveAll then return 0
    kept = .array~new
    do o over options~allIndexes~sort; kept~append(o options[o]); end
    if session then desk~keepText("session", desk~sessionText(kept))
  end
  return self~cancelNow2
::method ok unguarded                     -- Enter in the pane: its chosen row
  self~onRow
  return 0
::method cancel unguarded                 -- Escape is a key of the editor, not a way out
  expose escAt
  if time("F") - escAt < 400000 then return 0
  if self~richEditTookEscape then return 0
  return self~closing
::method oodre_key unguarded
  expose escAt
  use arg code
  if code = 27 then escAt = time("F")
  forward class (super)
::method onNextText unguarded
  expose desk
  if desk~texts~items > 1 then self~showText(desk~at // desk~texts~items + 1)
  return 0
::method onPrevText unguarded
  expose desk
  n = desk~texts~items
  if n > 1 then self~showText((desk~at + n - 2) // n + 1)
  return 0
/* ---- finding ---- */
::method searchPlaces unguarded           -- (OodFindDlg asks) what "the project" is here
  expose desk
  return desk~searchPlaces
::method livePlaces unguarded
  expose desk
  use strict arg p
  return desk~live(p)
::method findInFiles unguarded
  expose found ed desk
  t = ed~selectedText
  if t \== "" & t~pos("0a"x) = 0 then found~options~pattern = t
  d = .OodFindDlg~new(found, self)
  done = d~execute("SHOWTOP")
  if found~finder \== .nil then do; desk~hits = found~finder~hits; self~showPane("FOUND"); end
  self~drawTabs
  if done = 1 & d~goto \== .nil then self~goHit(d~goto)
::method goHit unguarded private
  use strict arg h
  self~go(h~place, h~line, h~column, h~length)
::method nextFound unguarded private
  expose found
  use strict arg by
  h = found~step(by)
  if h == .nil then do; self~say2(.OodUi~text("studio.noResults")); return; end
  self~goHit(h)
  self~say2(.OodUi~text("studio.result", found~at, found~finder~hits~items, h~string))
::method wordHere unguarded private
  expose ed
  p = ed~buffer~posOf(ed~sel~caret)
  a = .OodSymbolIndex~at(ed~buffer~line(p[1]), p[2])
  if a == .nil then self~say2(.OodUi~text("studio.noWord"))
  return a
::method namesHere unguarded private      -- (v0.103) in another language than Rexx: .array~of(OodNameIndex, what the name at the caret may mean); .nil: in Rexx
  expose desk ed
  places = desk~namePlaces
  if places == .nil then return .nil
  p = ed~buffer~posOf(ed~sel~caret)
  x = .OodNameIndex~new(places)
  return .array~of(x, x~entities(desk~current, p[1], p[2]))
::method goDefinition unguarded private
  expose desk
  n = self~namesHere
  if n \== .nil then do
    a = self~wordHere
    if a == .nil then return
    if n[2]~items = 0 then do; self~say2(.OodUi~text("ew.noDefinition", a[1])); return; end
    if n[2]~items = 1 then do; self~goHit(n[1]~hitOf(n[2][1])); return; end
    hits = .array~new; heads = .array~new
    do e over n[2]; hits~append(n[1]~hitOf(e)); heads~append(e~def~string); end
    d = .OodHitsDlg~new(.OodUi~text("studio.definitions", a[1]), hits, heads)
    if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
    return
  end
  a = self~wordHere
  if a == .nil then return
  s = .OodSymbolIndex~new(desk~searchPlaces)~definitions(a[1], a[2])
  if s~items = 0 then do
    folder = "."
    t = desk~current
    if t~place \== .nil then if t~place~isA(.OodFilePlace) then folder = filespec("location", t~place~path)
    s = .OodSymbolIndex~new(desk~live(oodLibraryPlaces(.array~of(t~text), folder)))~definitions(a[1], a[2])
  end
  if s~items = 0 then do; self~say2(.OodUi~text("studio.noDefinition", a[1])); return; end
  if s~items = 1 then do; self~goHit(s[1]~hit); return; end
  hits = .array~new; heads = .array~new
  do x over s; hits~append(x~hit); heads~append(x~string); end
  d = .OodHitsDlg~new(.OodUi~text("studio.definitions", a[1]), hits, heads)
  if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
::method showUses unguarded private
  expose desk
  a = self~wordHere
  if a == .nil then return
  n = self~namesHere
  if n \== .nil then do
    hits = .array~new; heads = .array~new
    if n[2]~items = 0 then hits = n[1]~references(desk~current, a[1])
    else do u over n[1]~uses(n[2][1]); hits~append(u~hit); heads~append(.OodUi~text("ren.why."u~why)); end
    if heads~items = 0 then heads = .nil
    d = .OodHitsDlg~new(.OodUi~text("studio.uses", a[1]), hits, heads)
    if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
    return
  end
  d = .OodHitsDlg~new(.OodUi~text("studio.uses", a[1]), .OodSymbolIndex~new(desk~searchPlaces)~references(a[1]))
  if d~execute("SHOWTOP") = 1 then self~goHit(d~goto)
::method renameHere unguarded private     -- (v0.102) the name at the caret, with what uses it
  expose desk ed
  a = self~wordHere
  if a == .nil then return
  places = desk~namePlaces
  if places == .nil then places = desk~searchPlaces
  p = ed~buffer~posOf(ed~sel~caret)
  d = oodAskRename(places, a[1], a[2], desk~current, p[1], p[2])
  if d == .nil then do; self~say2(.OodUi~text("ren.nothing", a[1])); return; end
  d~execute("SHOWTOP")
  self~showAll
  if d~goto \== .nil then self~goHit(d~goto)
  else ed~proxy~focus
::method goBack unguarded private
  expose backs desk ed
  do while backs~items > 0
    b = backs[backs~items]; backs~delete(backs~items)
    i = desk~texts~index(b[1])
    if i == .nil then iterate             -- (closed since)
    if i \= desk~at then do; desk~show(i); self~showAll; end
    ed~moveTo(min(b[2], ed~buffer~length + 1))
    ed~after
    ed~proxy~focus
    return
  end
  self~say2(.OodUi~text("studio.noBack"))
/* ---- how it is shown ---- */
::method onBlanks unguarded
  expose ed
  return self~option("blanks", \ed~showBlanks)
::method onMargin unguarded               -- 80, and none
  expose ed
  m = 80; if ed~rightMargin > 0 then m = 0
  return self~option("margin", m)
::method onLineMark unguarded
  expose ed
  return self~option("line", \ed~lineMark)
::method onSame unguarded
  expose ed
  return self~option("same", \ed~markSame)
::method onLineEnds unguarded             -- LF or CR LF, when it is saved
  expose desk
  t = desk~current
  t~crlf = \t~crlf
  self~showPlace
  self~say2(.OodUi~text("ew.endsNow"))
  return 0
::method onLanguage unguarded
  expose desk ed
  names = .OodLanguages~names~~append("plain")
  d = .OodChoiceDlg~new(.OodUi~text("ew.languageTitle"), names, names~index(desk~current~lang))
  if d~execute("SHOWTOP") \= 1 then return 0
  desk~setLang(desk~at, d~answer)
  self~showAll
  ed~proxy~focus
  return 0
/* ---- comparing ---- */
::method onCompareSaved unguarded
  expose desk
  t = desk~current
  if t~place == .nil then do; self~say2(.OodUi~text("ew.noName")); return 0; end
  signal on syntax name gone
  self~compareWith(.OodCompareSide~new(.OodUi~text("cmp.savedFile"), t~place~text, , self~compareLang(t)))
  return 0
gone:
  self~say2(.OodUi~text("cmp.notThere", t~label))
  return 0
::method onCompareNext unguarded          -- with the text on the next tab
  expose desk
  if desk~texts~items < 2 then do; self~say2(.OodUi~text("ew.oneText")); return 0; end
  o = desk~texts[desk~at // desk~texts~items + 1]
  self~compareWith(.OodCompareSide~new(o~label, o~text, .OodTextKeeper~new(o), self~compareLang(o)))
  return 0
::method onCompareFile unguarded
  f = fileNameDialog("", self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "LOAD")
  if f == "" | f == 0 then return 0
  self~compareWith(.OodCompareFile~new(f))
  return 0
::method compareLang unguarded private
  use strict arg t
  return t~lang
::method compareWith unguarded private    -- left: the other; right: this text, and what is changed there comes back
  expose desk ed
  use strict arg left
  t = desk~current
  call oodCompareSides left, .OodCompareSide~new(t~label, t~text, .OodTextKeeper~new(t), self~compareLang(t))
  self~showAll
  ed~proxy~focus
/* ---- spelling (v0.104, OodSpell.cls) ---- */
::method onSpelling unguarded
  expose desk ed
  t = desk~current
  d = .OodSpellDlg~new(t, ed~lang, desk~spelling, desk~folder)
  d~execute("SHOWTOP")
  self~showAll
  if d~goto \== .nil then self~goHit(.OodHit~new(t, d~goto[1], d~goto[2], d~goto[3], 1, ""))
  else ed~proxy~focus
  return 0
/* ---- macros and templates are texts, changed here like any other ---- */
::method onMacros unguarded
  expose desk
  if desk~macros~items > 0 & \SysIsFile(desk~keptPath("macros")) then desk~keepMacros
  return self~ownText("macros", desk~macrosText)
::method onTemplates unguarded
  if .resources~OWNTEMPLATE == .nil then return 0
  return self~ownText("templates", .resources~OWNTEMPLATE~makeString("L", "0a"x) || "0a"x)
::method ownText unguarded private
  expose desk
  use strict arg name, first
  if desk~folder == "" then do; self~say2(.OodUi~text("ew.notKept")); return 0; end
  if \SysIsFile(desk~keptPath(name)) then if \desk~keepText(name, first) then do; self~say2(.OodUi~text("cmp.notWritten", desk~keptPath(name))); return 0; end
  self~openPlace(.OodFilePlace~new(desk~keptPath(name)))
  return 0

/* The window's own keys: commands the editor hands on. */
::class OodWindowCommands public subclass OodEditCommands
::method bindTo class
  use strict arg map
  do b over .array~of("78+C deskNew", "79+C deskOpen", "83+C deskSave", "83+S+C deskSaveAll", "115+C deskClose", "122 deskFull", "66+C deskSide", "34+C deskNext", "33+C deskPrevious", "81+C deskExit", "220+C deskBeside", "117 deskOtherPane", "118 deskSpelling")
    map~bind(b~word(1), b~word(2))
  end
::method deskNew;      use arg ed; ed~tellHost(".onNew")
::method deskOpen;     use arg ed; ed~tellHost(".onOpen")
::method deskSave;     use arg ed; ed~tellHost(".onSave")
::method deskSaveAll;  use arg ed; ed~tellHost(".onSaveAll")
::method deskClose;    use arg ed; ed~tellHost(".onCloseText")
::method deskFull;     use arg ed; ed~tellHost(".onFull")
::method deskSide;     use arg ed; ed~tellHost(".onSide")
::method deskExit;     use arg ed; ed~tellHost(".onExit")
::method deskBeside;   use arg ed; ed~tellHost(".onBeside")
::method deskOtherPane; use arg ed; ed~tellHost(".onOtherPane")
::method deskSpelling; use arg ed; ed~tellHost(".onSpelling")
::method deskNext;     use arg ed; ed~tellHost(".onNextText")
::method deskPrevious; use arg ed; ed~tellHost(".onPrevText")

/* a side of a comparison that is an open text */
::class OodTextKeeper
::method init
  expose t
  use strict arg t
::method keepCompared
  expose t
  use strict arg side, text
  return t~put(text)

/* The map: the text small, bookmarks, what is found, where the window is. */
::class OodTextMap public subclass OodSurfaceControl
::method init unguarded
  expose ed
  use strict arg ed
  self~init:super
::method showsFocus unguarded
  return .false
::method paint unguarded
  expose ed h
  use strict arg g, w, h
  g~fill(0, 0, w, h, .OodGfx~rgb(248, 248, 248))
  v = ed~view
  if v == .nil then return
  n = max(1, v~rowCount); step = 3
  tall = min(h, n * step)                 -- (a short text is not blown up)
  do y = 0 to tall - step by step
    line = v~lineAt(y * n % max(1, tall) + 1)
    if line = 0 then iterate
    t = ed~buffer~line(line)
    a = t~verify(" ")
    if a = 0 then iterate
    c = .OodGfx~rgb(170, 175, 185)
    s = t~substr(a, 2)
    if s == "::" then c = .OodGfx~rgb(128, 0, 128)
    else if s == "/*" | s == "--" | s == "//" then c = .OodGfx~rgb(120, 180, 120)
    x = min(w - 3, a % 8)
    g~fill(x, y, max(1, min(w - x, (t~length - a) % 7 + 1)), 2, c)
  end
  do m over ed~bookmarks; g~fill(0, (v~rowOf(m) - 1) * tall % n, w, 3, .OodGfx~rgb(60, 120, 255)); end
  top = (v~topRow - 1) * tall % n
  g~frame(0, top, w, max(5, min(v~rows, n) * tall % n), .OodGfx~rgb(110, 110, 110))
::method mouseDown unguarded
  expose ed h
  use strict arg x, y, keys
  v = ed~view; n = max(1, v~rowCount); tall = max(1, min(h, n * 3))
  v~scrollBy(max(1, y * n % tall + 1 - v~rows % 2) - v~topRow, 0)
  v~syncBars
::method mouseMove unguarded
  use strict arg x, y, keys, down = .false
  if down then self~mouseDown(x, y, keys)

/* one line asked for */
::class OodLineDlg public subclass UserDialog
::attribute answer get
::method init
  expose question answer
  use strict arg title, question, answer = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(40, 40, 280, 54, title, "CENTER")
::method defineDialog
  expose question
  self~createStaticText(-1, 6, 6, 268, 10, "", question)
  self~createEdit(100, 6, 18, 268, 12, "AUTOSCROLLH")
  self~createPushButton(IDOK, 152, 35, 58, 14, "DEFAULT", .OodUi~text("btn.ok"))
  self~createPushButton(IDCANCEL, 216, 35, 58, 14, "", .OodUi~text("btn.cancel"))
::method initDialog
  expose answer
  self~newEdit(100)~setText(answer)
  self~newEdit(100)~assignFocus
::method ok unguarded
  expose answer
  answer = self~newEdit(100)~getText~strip
  return self~ok:super
/* one of a list */
::class OodChoiceDlg public subclass UserDialog
::attribute answer get
::method init
  expose choices at answer
  use strict arg title, choices, at = 1
  if at == .nil then at = 1
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(40, 40, 140, 150, title, "CENTER")
::method defineDialog
  self~createListBox(100, 6, 6, 128, 120, "VSCROLL NOTIFY")
  self~createPushButton(IDOK, 12, 131, 58, 14, "DEFAULT", .OodUi~text("btn.ok"))
  self~createPushButton(IDCANCEL, 76, 131, 58, 14, "", .OodUi~text("btn.cancel"))
::method initDialog
  expose choices at
  lb = self~newListBox(100)
  do c over choices; lb~add(c); end
  lb~selectIndex(at)
  self~connectListBoxEvent(100, "DBLCLK", "ok")
::method ok unguarded
  expose choices answer
  i = self~newListBox(100)~selectedIndex
  if i < 1 then return 0
  answer = choices[i]
  return self~ok:super

/* files, in a window of their own; without any: those open the last time */
::routine oodEditFiles public
  use strict arg names = (.array~new), folder = (.OodEditDesk~keptFolder), full = .true
  start = .array~new; places = .array~new
  do n over names
    if SysIsFileDirectory(n) then places~appendAll(oodFolderPlaces(n, "*"))
    else if \SysIsFile(n) then do          -- a file that is not there yet: made when it is saved
      s = .stream~new(n); s~open("WRITE REPLACE"); s~close
      start~append(.OodFilePlace~new(n))
    end
    else start~append(.OodFilePlace~new(n))
  end
  w = .OodEditWindow~new(.OodUi~text("ew.title"), places, start, 1, folder, names~items = 0, full)
  w~execute("SHOWTOP")
  return w

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodEditDesk.cls"
::requires "OodFindDlg.cls"
::requires "OodRenameDlg.cls"
::requires "OodSpellDlg.cls"
::requires "OodCompareDlg.cls"

::resource OWNTEMPLATE
== hello [rexx] : an example of a template of your own
/* ${1:name}.rex -- ${2:what it does} */
say "${1}"
${0}
::END
