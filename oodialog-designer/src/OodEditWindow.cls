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

::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodEditWindow public subclass OodCompareWindow inherit OodHexHost
::constant module_version "0.2.0"
::constant module_lastChanged "2027-01-01"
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
      .array~of("ed.trim", "trimLines", ""), .array~of("ew.tabs", "tabsToBlanks", ""), .array~of("ew.upper", "upperCase", ""), .array~of("ew.lower", "lowerCase", ""), .array~of("ew.lineEnds", ".onLineEnds", ""), .array~of("-"), .array~of("ew.readAs", ".onReadAs", ""), .array~of("ew.writeAs", ".onWriteAs", "")), -
    .array~of("ew.m.view", .array~of("ew.full", ".onFull", "F11"), .array~of("ew.side", ".onSide", "Ctrl+B"), .array~of("ew.beside", ".onBeside", "Ctrl+\"), .array~of("ew.over2", ".onOver", ""), .array~of("ew.otherPane", ".onOtherPane", "F6"), .array~of("ew.nextText", ".onNextText", "Ctrl+PgDn"), .array~of("ew.prevText", ".onPrevText", "Ctrl+PgUp"), .array~of("-"), -
      .array~of("ew.blanks", ".onBlanks", ""), .array~of("ew.margin", ".onMargin", ""), .array~of("ew.lineMark", ".onLineMark", ""), .array~of("ew.same", ".onSame", ""), .array~of("-"), -
      .array~of("ew.larger", "zoomIn", "Ctrl+="), .array~of("ew.smaller", "zoomOut", "Ctrl+-"), .array~of("ew.normal", "zoomNormal", "Ctrl+0"), .array~of("-"), -
      .array~of("ed.fold", "toggleFold", "Alt+["), .array~of("ed.foldAll", "foldAll", "Alt+Shift+["), .array~of("ed.unfoldAll", "unfoldAll", "Alt+Shift+]"), .array~of("ed.matches", "foldMatches", ""), .array~of("-"), .array~of("ew.language", ".onLanguage", "")), -
    .array~of("ew.m.compare", .array~of("ew.cmpSaved", ".onCompareSaved", ""), .array~of("ew.cmpNext", ".onCompareNext", ""), .array~of("ew.cmpFile", ".onCompareFile", "")), -
    .array~of("ew.m.tools", .array~of("ew.spelling", ".onSpelling", "F7"), .array~of("-"), .array~of("ed.record", "recordMacro", "Ctrl+Alt+R"), .array~of("ed.play", "playMacro", "Ctrl+Alt+P"), .array~of("ew.macros", ".onMacros", ""), .array~of("ew.templates", ".onTemplates", "")), -
    .array~of("ew.m.bytes", .array~of("ew.asBytes", ".onAsBytes", "Ctrl+F7"), .array~of("-"), .array~of("ew.values", ".onValues", ""), .array~of("ew.layout", ".onLayout", ""), .array~of("ew.nextRecord", ".onNextRecord", "Alt+PgDn"), .array~of("ew.previousRecord", ".onPreviousRecord", "Alt+PgUp"), .array~of("-"), .array~of("ew.fill", ".onFill", ""), .array~of("ew.insertBytes", ".onInsertBytes", ""), .array~of("ew.turnWords", ".onTurnWords", ""), .array~of("ew.convert", ".onConvert", ""), .array~of("-"), .array~of("ew.words", ".onWords", ""), .array~of("ew.charset", ".onCharset", ""), .array~of("ew.perRow", ".onPerRow", "")))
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
  self~toText
  if what~left(1) == "." then self~send(what~substr(2))
  else if self~inBytes then self~hexNow(what)
  else ed~run(what)
  return 0
::method inBytes unguarded private        -- (v0.105) is the tab shown one of bytes?
  expose desk
  if desk == .nil then return .false
  if desk~current == .nil then return .false
  return desk~current~isBytes
::method inLarge unguarded private        -- (v0.106) a text too large for what reads all of it: said
  expose desk
  if \desk~current~isLarge then return .false
  self~say2(.OodUi~text("ew.tooLarge"))
  return .true
::method showsBytes unguarded
  return self~inBytes
::method toText unguarded private         -- the keys to what is shown
  expose act
  if self~inBytes then self~hexFocus
  else act~proxy~focus
/* ---- the window ---- */
::method defineDialog
  self~defineHexView(230, 231, 110, 16, 420, 270, "bytes", 232)   -- (v0.105) bytes: the one of these two that is enabled has the keys from the start
  self~defineRichEdit(200, 201, 110, 16, 420, 270, "text", 202, 203)   -- (the next: a text)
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
  expose desk ed places start caret folder session split sp map side pane options sideShown ed2 act inner paneA mirroring hex hexPane hexShown hexTyped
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
    side = .OodSplitPane~new("side")
  side~designW = 220; side~designH = 400
  side~add(cb, 2, 2, 216, 24, "LTR"); side~add(self~newEdit(111), 2, 28, 216, 22, "LTR"); side~add(lv, 2, 54, 216, 344, "LTRB")
  paneA = self~editorPane("text", ed, 200, 202, 203)
  inner = .OodSplit~new("V", paneA, self~editorPane("text2", ed2, 204, 206, 207), 0.5, 222)
  inner~minFirst = 60; inner~minSecond = 60
  hex = .OodHexView~new(self)
  keys = .OodEditKeyMap~new; .OodWindowCommands~bindTo(keys); hex~bindKeys(keys)
  self~attachHexView(hex, 230, 231, 232)
  map = .OodTextMap~new(ed, self, hex)
  self~attachSurface(220, map)
  hexPane = .OodSplitPane~new("bytes")
  hexPane~fill(.OodHexBox~new(self, hex, 230, 232), 2)
  hexShown = .nil                         -- (the first showMode decides)
  do id over .array~of(230, 231, 232); self~shown(id, .false); end
  hexTyped = .directory~new; hexTyped["WHAT"] = ""; hexTyped["NEW"] = ""; hexTyped["AS"] = 1
  split = .OodSplit~new("V", side, inner, 220, 221)
  split~keep = "FIRST"; split~minFirst = 120; split~minSecond = 160
  sp = .OodSplitter~new(split)
  sp~margins = "2 28 18 22"
  self~attachSplitter(sp)
  self~connectResize("onSize")
  self~placeRest
  -- as it was left, or as a person who has not chosen gets it
  options["blanks"] = 0; options["margin"] = 0; options["line"] = 1; options["same"] = 1; options["side"] = 1; options["size"] = 10; options["panes"] = 0; options["charset"] = 1; options["row"] = 16; options["words"] = 1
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
  if self~inBytes then nop                -- (showMode leaves the panes as they should be)
  else self~showPanes(options["panes"])
  ed~after
  if self~openFull then self~onFull
  self~showAll
  self~toText
  return .false                           -- (the focus is where it should be: not on the first control)
::method applyOptions unguarded private
  expose options ed ed2 hex
  hex~charset = .OodCharSet~of(max(1, min(.OodCharSet~names~items, options["charset"]))); hex~perRow = options["row"]; w = hexWords()[max(1, min(7, options["words"]))]; hex~words(w~word(1), w~word(2)); hex~fontSize = options["size"]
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
  if self~inBytes then do; self~showPlace; return 0; end
  ed~holdView; ed~after
  if options["panes"] > 0 then do; ed2~holdView; ed2~after; end
  return 0
/* ---- bytes (v0.105, OodHexView.cls) ---- */
::method showMode unguarded private       -- the editor's panes, or the bytes
  expose hex hexPane hexShown split sp inner paneA options desk ed ed2
  on = self~inBytes
  if on then hex~show(desk~current~doc)
  else hex~show(.nil)
  if on = hexShown then do; if on then self~hexSync; return; end
  hexShown = on
  if on then split~second = hexPane
  else if options["panes"] = 0 then split~second = paneA
  else split~second = inner
  do id over .array~of(230, 231, 232); self~shown(id, on); end
  do id over .array~of(200, 201, 202, 203); self~shown(id, \on); end
  do id over .array~of(204, 205, 206, 207, 222); self~shown(id, \on & options["panes"] > 0); end
  sp~relayout
  self~surfacesMoved
  self~ticked(".onAsBytes", on)
  if on then self~hexSync
  else do
    ed~view~paintAll
    if options["panes"] > 0 then ed2~view~paintAll
  end
::method shown unguarded private
  use strict arg id, on
  c = self~newPushButton(id)
  if id = 222 | id = 230 then self~surfaceShown(id, on)
  else if on then c~show
  else c~hide
  if "201 230 231 232"~wordPos(id) > 0 then do          -- (hidden: it must not be the first that could have the keys)
    if on then c~enable
    else c~disable
  end
  return
::method hexEscape unguarded              -- (Escape among the bytes is no way out either)
  expose escAt
  escAt = time("F")
::method hexNow unguarded private         -- a menu's command, for the bytes
  expose hex
  use strict arg what
  hex~command(what)
::method hexNote unguarded                -- the view tells
  expose hex desk labels pane map ed
  use strict arg what
  if \self~inBytes then return
  select case what
    when "CARET", "MODE" then do; self~hexSync; self~showPlace; if pane == "VALUES" then self~fillPane; else if pane == "FIELDS" then self~showField; self~showMap; end
    when "BYTES" then do
      self~hexSync
      if labels[desk~at] \== desk~current~title then self~drawTabs
      self~showPlace; if pane == "VALUES" then self~fillPane; else if pane == "FIELDS" then do; self~fillPane; self~showField; end; self~showMap
    end
    when "MARKS" then do; self~showMap; if pane == "MARKS" then self~fillPane; end
    when "ZOOM" then do; self~option("size", hex~fontSize); self~say2(.OodUi~text("ew.size", hex~fontSize)); end
    when "SAY" then self~say2(hex~said)
    when "find", "replace", "findNext", "findPrevious" then self~hexFind
    when "gotoLine" then self~hexGoto
    when "goBack" then self~goBack
    when "findInFiles" then self~findInFiles
    when "nextResult" then self~nextFound(1)
    when "previousResult" then self~nextFound(-1)
    when "recordMacro", "playMacro", "assist", "showTip", "cancelAssist" then nop
    otherwise do
      if what~left(1) == "." then self~send(what~substr(2))
      else if \ed~commands~hasMethod(what) then self~notForBytes
      else if what~left(4) \== "desk" then self~notForBytes
      else ed~commands~send(what, self)   -- (OodWindowCommands: it answers with tellHost)
    end
  end
::method tellHost unguarded
  use strict arg what
  self~hexNote(what)
::method notForBytes unguarded
  self~say2(.OodUi~text("ew.notBytes"))
  return 0
::method hexFind unguarded private
  expose hex hexTyped
  .OodHexFindDlg~new(hex, hexTyped)~execute("SHOWTOP")
  self~toText
::method hexGoto unguarded private
  expose hex
  d = .OodLineDlg~new(.OodUi~text("hex.goto"), .OodUi~text("hex.gotoAsk"), "")
  if d~execute("SHOWTOP") = 1 then do
    at = oodOffsetTyped(d~answer, hex~doc~caret, hex~doc~bytes~length)
    if at == .nil then self~say2(.OodUi~text("hex.noPlace", d~answer))
    else hex~moveTo(at)
  end
  self~toText
::method onAsBytes unguarded              -- the tab's file as bytes, or as text again
  expose desk
  t = desk~current
  if t~isChanged then if t~place \== .nil then do
    if askDialog(.OodUi~text("ew.askSave", t~label)) \= 1 then return 0
    if \self~saveText(desk~at) then return 0
  end
  why = desk~turn(desk~at)
  if why \== "" then do; self~say2(why); return 0; end
  self~showAll
  self~toText
  return 0
::method onValues unguarded
  if \self~inBytes then return self~onlyBytes
  self~showPane("VALUES")
  return 0
/* records (v0.111): a COBOL copybook says what the bytes are, from the caret on */
::method onLayout unguarded
  expose desk
  if \self~inBytes then return self~onlyBytes
  n = .array~new; found = .array~new      -- the open texts that hold a layout; or a file
  do t over desk~texts
    if t~isBytes | t~isLarge then iterate
    if \t~text~caselessContains("PIC") then iterate
    n~append(n~items + 1". "t~title); found~append(t)
  end
  f = ""; text = .nil
  if n~items > 0 then do
    n~append(.OodUi~text("hex.fromFile"))
    d = .OodChoiceDlg~new(.OodUi~text("hex.layout"), n, 1)
    if d~execute("SHOWTOP") \= 1 then do; self~toText; return 0; end
    i = n~index(d~answer); if i <= found~items then do; text = found[i]~text; f = found[i]~title; end
  end
  if text == .nil then do
    f = fileNameDialog("", self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "LOAD")
    if f == "" | f == 0 then do; self~toText; return 0; end
    signal on syntax name unread
    text = .OodFilePlace~new(f)~text
    signal off syntax
  end
  c = .OodCopybook~new(text); r = .nil
  records = .array~new; do q over c~records; if q~length > 0 then records~append(q); end
  if records~items = 0 then do; self~say2(.OodUi~text("hex.noLayout", filespec("name", f))); return 0; end
  if records~items = 1 then r = records[1]
  else do
    n = .array~new; do i = 1 to records~items; n~append(i || ". " || records[i]~name || ", " || records[i]~length); end
    d = .OodChoiceDlg~new(.OodUi~text("hex.layout"), n, 1)
    if d~execute("SHOWTOP") = 1 then r = records[n~index(d~answer)]
  end
  if r \== .nil then do
    d = desk~current~doc; d~layout = r; d~first = min(d~caret, d~anchor)
    self~showPane("FIELDS"); self~showField
    if c~problems~items = 0 then self~say2(.OodUi~text("hex.layoutIs", r~name, r~length))
    else self~say2(.OodUi~text("hex.layoutBut", r~name, r~length, c~problems~items, c~problems[1]))
  end
  self~toText
  return 0
unread:
  self~say2(condition("O")~message)
  return 0
::method onNextRecord unguarded
  return self~recordOn(1)
::method onPreviousRecord unguarded
  return self~recordOn(-1)
::method recordOn unguarded private
  expose desk hex
  use strict arg way
  if \self~inBytes then return self~onlyBytes
  d = desk~current~doc
  if d~layout == .nil then do; self~say2(.OodUi~text("hex.layoutFirst")); return 0; end
  at = min(d~caret, d~anchor) + way * d~layout~length
  if at >= d~first & at <= d~bytes~length then hex~moveTo(at)
  return 0
::method showField unguarded private      -- the pane at the field of the caret
  expose desk hex shownRows shownRecord
  d = desk~current~doc
  if d~layout == .nil then return
  at = min(d~caret, d~anchor); rec = d~recordAt(at)
  if shownRecord \== (rec hex~charset~short hex~little) then self~fillPane
  n = d~layout~fieldAt(at - rec); if n = 0 then return
  f = d~layout~fields[n]
  do i = 1 to shownRows~items
    if shownRows[i][3][2] \== f then iterate
    lv = self~newListView(112); lv~select(i - 1); lv~focus(i - 1); lv~ensureVisible(i - 1)
    leave
  end
::method setField unguarded private       -- a field selected, its value typed anew
  expose hex desk
  use strict arg f, at
  if f~length = 0 then return
  hex~select(at, f~length)
  if f~isGroup then do; self~toText; return; end
  had = hex~doc~bytes~read(at, f~length)
  d = .OodLineDlg~new(f~name, f~about || ", " || .OodUi~text("hex.valueAsk", oodOffset(at)), f~read(had, hex~charset, hex~little))
  if d~execute("SHOWTOP") = 1 then do
    b = f~write(d~answer, had, hex~charset, hex~little)
    if b == .nil then self~say2(.OodUi~text("hex.badValue", d~answer))
    else if b \== had then hex~setBytes(at, b)
  end
  self~toText
::method onlyBytes unguarded private
  self~say2(.OodUi~text("ew.onlyBytes"))
  return 0
::method onFill unguarded
  expose hex
  if \self~inBytes then return self~onlyBytes
  if hex~selected = 0 then do; self~say2(.OodUi~text("hex.selectFirst")); return 0; end
  d = .OodLineDlg~new(.OodUi~text("hex.fill"), .OodUi~text("hex.fillAsk", hex~selected), "00")
  if d~execute("SHOWTOP") = 1 then do
    t = oodHexTyped(d~answer)
    if t == "" | t~length // 2 = 1 | \t~dataType("X") then self~say2(.OodUi~text("hex.badNew"))
    else hex~fill(t~x2c)
  end
  self~toText
  return 0
::method onInsertBytes unguarded
  expose hex
  if \self~inBytes then return self~onlyBytes
  d = .OodLineDlg~new(.OodUi~text("hex.insert"), .OodUi~text("hex.insertAsk"), "16 00")
  if d~execute("SHOWTOP") = 1 then do
    parse value d~answer with n t
    t = oodHexTyped(t); if t == "" then t = "00"
    if \n~dataType("W") | t~length // 2 = 1 | \t~dataType("X") then self~say2(.OodUi~text("hex.badNew"))
    else hex~insert(n, t~x2c)
  end
  self~toText
  return 0
::method onCharset unguarded
  expose options
  if \self~inBytes then return self~onlyBytes
  d = .OodChoiceDlg~new(.OodUi~text("hex.charset"), .OodCharSet~names, options["charset"])
  if d~execute("SHOWTOP") = 1 then self~option("charset", .OodCharSet~names~index(d~answer))
  self~toText
  return 0
::method onPerRow unguarded
  expose options
  if \self~inBytes then return self~onlyBytes
  n = .array~of("8", "16", "24", "32")
  d = .OodChoiceDlg~new(.OodUi~text("hex.perRow"), n, n~index(options["row"]~string))
  if d~execute("SHOWTOP") = 1 then self~option("row", d~answer)
  self~toText
  return 0
::method onWords unguarded                -- (v0.111) 2, 4 or 8 bytes shown as one number, in either order
  expose options
  if \self~inBytes then return self~onlyBytes
  n = .array~new; do w over hexWords(); n~append(wordText(w)); end
  d = .OodChoiceDlg~new(.OodUi~text("hex.words"), n, options["words"])
  if d~execute("SHOWTOP") = 1 then self~option("words", n~index(d~answer))
  self~toText
  return 0
::method onTurnWords unguarded            -- little end first made big end first, or back
  expose hex
  if \self~inBytes then return self~onlyBytes
  if hex~selected = 0 then do; self~say2(.OodUi~text("hex.selectFirst")); return 0; end
  n = .array~new; do w over .array~of(2, 4, 8); n~append(.OodUi~text("hex.bits", w * 8)); end
  d = .OodChoiceDlg~new(.OodUi~text("hex.turn"), n, max(1, "2 4 8"~wordPos(hex~unit)))
  if d~execute("SHOWTOP") = 1 then hex~turnWords(word("2 4 8", n~index(d~answer)))
  self~toText
  return 0
::method onConvert unguarded              -- the selection's characters: EBCDIC made ASCII, and back
  expose hex
  if \self~inBytes then return self~onlyBytes
  if hex~selected = 0 then do; self~say2(.OodUi~text("hex.selectFirst")); return 0; end
  n = .array~new; sets = .array~new
  do a over .array~of("2 1", "3 1", "1 2", "1 3", "2 3", "3 2")
    sets~append(a); n~append(.OodUi~text("hex.fromTo", setName(a~word(1)), setName(a~word(2))))
  end
  d = .OodChoiceDlg~new(.OodUi~text("hex.convert"), n, 1)
  if d~execute("SHOWTOP") = 1 then do; a = sets[n~index(d~answer)]; hex~convert(.OodCharSet~of(a~word(1)), .OodCharSet~of(a~word(2))); end
  self~toText
  return 0
::method setValue unguarded private       -- a value of the pane, typed anew
  expose hex
  use strict arg kind
  at = hex~start
  had = hex~doc~bytes~read(at, 16)
  if kind~word(1) == "T" then do; self~say2(.OodUi~text("hex.onlyShown")); return; end
  d = .OodLineDlg~new(.OodUi~text("hex.k."kind~word(1)), .OodUi~text("hex.valueAsk", oodOffset(at)), .OodByteValues~read(kind, had))
  if d~execute("SHOWTOP") = 1 then do
    b = .OodByteValues~write(kind, d~answer, had)
    if b == .nil then self~say2(.OodUi~text("hex.badValue", d~answer))
    else if b~length > had~length then self~say2(.OodUi~text("hex.pastEnd"))
    else hex~setBytes(at, b)
  end
  self~toText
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
  if self~inBytes then return self~notForBytes
  if options["panes"] = 0 then self~showPanes(1)
  if act == ed then act = ed2
  else act = ed
  self~toText
  self~showPlace
  return 0
::method showPanes unguarded private      -- 0: one; 1: two, side by side; 2: two, one over the other
  expose split sp inner paneA options ed ed2 act seconds
  use strict arg n
  if n \= 1 & n \= 2 then n = 0
  if self~inBytes then do; self~notForBytes; return 0; end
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
    self~shown(id, n > 0)
  end
  sp~relayout
  self~surfacesMoved
  self~option("panes", n)
  self~toText
  return 0
::method shareNow unguarded private       -- the second pane shows what the first does: another tab or language, or none yet
  expose desk ed ed2 options seconds
  if options["panes"] = 0 | self~inBytes then return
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
  self~showMode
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
  self~toText
::method showMap unguarded private
  expose map
  map~redraw
::method showPlace unguarded private      -- line, column, what is selected, how it is typed and kept
  expose act desk hex
  if desk == .nil then return
  if desk~at = 0 then return
  ed = act                                -- (the pane that has the keys)
  t = desk~current
  if t~isBytes then do
    d = t~doc; at = min(d~caret, d~anchor); n = abs(d~caret - d~anchor)
    s = .OodUi~text("hex.at", oodOffset(at), at - 1, d~bytes~length)
    if n > 0 then s = s "  " || .OodUi~text("ew.selected", n)
    if hex~overwrite then s = s "  " || .OodUi~text("ew.OVR")
    else s = s "  " || .OodUi~text("hex.INS")
    if hex~side == "TEXT" then s = s "  " || .OodUi~text("hex.chars")
    if hex~unit > 1 then s = s "  " || (hex~unit * 8) .OodUi~text("hex.order."substr("BL", hex~little + 1, 1))
    self~newStatic(191)~setText(s "  "hex~charset~short)
    return
  end
  p = ed~buffer~cellOf(ed~sel~caret)
  s = .OodUi~text("ew.at", p[1], p[2], ed~buffer~lineCount)
  n = ed~sel~end - ed~sel~start
  if n > 0 & n < 1000000 then n = oodCharCount(ed~buffer~substr(ed~sel~start, ed~sel~end))
  if n > 0 then s = s "  " || .OodUi~text("ew.selected", n)
  if ed~overwrite then s = s "  " || .OodUi~text("ew.OVR")
  if ed~columnMode then s = s "  " || .OodUi~text("ew.COL")
  if ed~recording then s = s "  " || .OodUi~text("ew.REC")
  k = "LF"; if t~crlf then k = "CR LF"
  if t~textSet \== .nil then k = k "  " || t~textSet~short
  self~newStatic(191)~setText(s "  "k "  "t~lang)
::method fillPane unguarded private
  expose desk pane shownRows hex shownRecord
  filter = self~newEdit(111)~getText~strip
  shownRows = desk~rows(pane, filter, 500, hex~charset, hex~little)
  if pane == "FIELDS" then do
    d = .nil; if self~inBytes then d = desk~current~doc
    shownRecord = .nil; if d \== .nil then shownRecord = d~recordAt(min(d~caret, d~anchor)) hex~charset~short hex~little
  end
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
  expose desk act shownRows hex
  ed = act
  i = self~newListView(112)~selected
  if \i~dataType("W") then return 0
  if i < 0 | i >= shownRows~items then return 0
  w = shownRows[i + 1][3]
  if self~inBytes & "INSERT TEMPLATE PLAY"~wordPos(w[1]) > 0 then return self~notForBytes
  select case w[1]
    when "OPEN" then self~openPlace(w[2])
    when "FILE" then self~openPlace(.OodFilePlace~new(w[2]))
    when "GOTO" then self~go(w[2], w[3], w[4], w[5])
    when "BYTE" then do; self~openPlace(w[2]); hex~moveTo(w[3]); end
    when "VALUE" then self~setValue(w[2])
    when "FIELD" then self~setField(w[2], w[3])
    when "INSERT" then do; ed~run("insertText", w[2]); self~toText; end
    when "TEMPLATE" then do; ed~expandTemplate(w[2]); ed~after; self~toText; end
    when "PLAY" then do; ed~macro = desk~macroNamed(w[2]); ed~run("playMacro"); self~toText; end
    otherwise nop
  end
  return 0
::method openPlace unguarded private      -- .true if it is open now
  expose desk ed
  use strict arg p
  signal on syntax name refused
  if p~isA(.OodFilePlace) then if desk~isLarge(p~path) then self~say2(.OodUi~text("ew.reading", p~label))   -- (its lines are counted)
  desk~open(p)
  self~showAll
  self~toText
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
    at = ed~sel~caret; if self~inBytes then at = desk~current~doc~caret
    backs~append(.array~of(desk~current, at))
    if backs~items > 50 then backs~delete(1)
  end
  if desk~opened(p) \== desk~current then if \self~openPlace(p) then return
  b = ed~buffer
  a = b~offsetOf(min(max(1, line), b~lineCount), max(1, column))
  ed~select(a, min(b~length + 1, a + length))
  ed~after
  self~toText
/* ---- the editor tells ---- */
::method editorNote unguarded
  expose desk ed map pane labels found ed2 act options mirroring
  use arg e, what
  if desk == .nil then return
  if desk~at = 0 then return
  if self~inBytes then return             -- (the editor behind the bytes has nothing to tell)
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
    when "TOOMUCH" then self~say2(.OodUi~text("ew.tooLarge"))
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
  self~toText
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
  self~toText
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
  if self~inLarge then return 0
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
  if self~inLarge then return 0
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
  if self~inLarge then return 0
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
  else self~toText
::method goBack unguarded private
  expose backs desk ed hex
  do while backs~items > 0
    b = backs[backs~items]; backs~delete(backs~items)
    i = desk~texts~index(b[1])
    if i == .nil then iterate             -- (closed since)
    if i \= desk~at then do; desk~show(i); self~showAll; end
    if b[1]~isBytes then hex~moveTo(b[2])
    else do; ed~moveTo(min(b[2], ed~buffer~length + 1)); ed~after; end
    self~toText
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
  if self~inLarge then return 0
  if self~inBytes then return self~notForBytes
  t = desk~current
  t~crlf = \t~crlf
  self~showPlace
  self~say2(.OodUi~text("ew.endsNow"))
  return 0
::method onReadAs unguarded               -- (v0.110) the file again, in the set that the person says
  return self~chooseSet("ew.readTitle", .true)
::method onWriteAs unguarded              -- and the set it is saved in from now on
  return self~chooseSet("ew.writeTitle", .false)
::method chooseSet unguarded private
  expose desk
  use strict arg title, again
  if self~inLarge then return 0
  if self~inBytes then return self~notForBytes
  t = desk~current
  if t~textSet == .nil then do; self~say2(.OodUi~text("ew.onlyFilesSet")); return 0; end
  if again & t~isChanged then if askDialog(.OodUi~text("ew.askReload", t~label)) \= 1 then return 0
  names = .OodTextSet~names; i = names~index(t~textSet~name); if i == .nil then i = 1
  d = .OodChoiceDlg~new(.OodUi~text(title), names, i)
  if d~execute("SHOWTOP") \= 1 then return 0
  s = .OodTextSet~of(d~answer)
  if again then do; t~place~writeSet = .nil; t~place~textSet = s; desk~reload(desk~at); self~showAll; end
  else do; t~place~writeSet = s; self~showPlace; self~say2(.OodUi~text("ew.writeNow", d~answer)); end
  self~toText
  return 0
::method onLanguage unguarded
  expose desk ed
  if self~inBytes then return self~notForBytes
  names = .OodLanguages~names~~append("plain")
  d = .OodChoiceDlg~new(.OodUi~text("ew.languageTitle"), names, names~index(desk~current~lang))
  if d~execute("SHOWTOP") \= 1 then return 0
  desk~setLang(desk~at, d~answer)
  self~showAll
  self~toText
  return 0
/* ---- comparing ---- */
::method onCompareSaved unguarded
  expose desk
  if self~inLarge then return 0
  t = desk~current
  if t~place == .nil then do; self~say2(.OodUi~text("ew.noName")); return 0; end
  signal on syntax name gone
  if t~isBytes then return self~compareBytes(.OodUi~text("cmp.savedFile"), .OodBytes~ofFile(t~place~path))
  self~compareWith(.OodCompareSide~new(.OodUi~text("cmp.savedFile"), t~place~text, , self~compareLang(t)))
  return 0
gone:
  self~say2(.OodUi~text("cmp.notThere", t~label))
  return 0
::method onCompareNext unguarded          -- with the text on the next tab
  expose desk
  if self~inLarge then return 0
  if desk~texts~items < 2 then do; self~say2(.OodUi~text("ew.oneText")); return 0; end
  o = desk~texts[desk~at // desk~texts~items + 1]
  if o~isLarge then do; self~say2(.OodUi~text("ew.tooLarge")); return 0; end
  if o~isBytes then return self~compareBytes(o~label, o~doc~bytes)
  if self~inBytes then return self~compareBytes(o~label, .OodBytes~new(o~text))
  self~compareWith(.OodCompareSide~new(o~label, o~text, .OodTextKeeper~new(o), self~compareLang(o)))
  return 0
::method onCompareFile unguarded
  if self~inLarge then return 0
  f = fileNameDialog("", self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "LOAD")
  if f == "" | f == 0 then return 0
  if self~inBytes then return self~compareBytes(f, .OodBytes~ofFile(f))
  self~compareWith(.OodCompareFile~new(f))
  return 0
::method compareBytes unguarded private   -- dumps beside each other, only looked at
  expose desk
  use strict arg name, other
  t = desk~current
  if t~isBytes then mine = t~doc~bytes
  else mine = .OodBytes~new(t~text)
  self~say2(.OodUi~text("ew.reading", name))
  call oodCompareBytes name, other, t~label, mine
  self~toText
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
  self~toText
/* ---- spelling (v0.104, OodSpell.cls) ---- */
::method onSpelling unguarded
  expose desk ed
  if self~inLarge then return 0
  if self~inBytes then return self~notForBytes
  t = desk~current
  d = .OodSpellDlg~new(t, ed~lang, desk~spelling, desk~folder)
  d~execute("SHOWTOP")
  self~showAll
  if d~goto \== .nil then self~goHit(.OodHit~new(t, d~goto[1], d~goto[2], d~goto[3], 1, ""))
  else self~toText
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
  do b over .array~of("78+C deskNew", "79+C deskOpen", "83+C deskSave", "83+S+C deskSaveAll", "115+C deskClose", "122 deskFull", "66+C deskSide", "34+C deskNext", "33+C deskPrevious", "81+C deskExit", "220+C deskBeside", "117 deskOtherPane", "118 deskSpelling", "118+C deskTurn", "34+A deskNextRecord", "33+A deskPreviousRecord")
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
::method deskNextRecord;     use arg ed; ed~tellHost(".onNextRecord")
::method deskPreviousRecord; use arg ed; ed~tellHost(".onPreviousRecord")
::method deskTurn;     use arg ed; ed~tellHost(".onAsBytes")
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
  expose ed host hex
  use strict arg ed, host = .nil, hex = .nil
  self~init:super
::method inBytes unguarded private
  expose host
  if host == .nil then return .false
  return host~showsBytes
::method showsFocus unguarded
  return .false
::method paint unguarded
  expose ed h hex
  use strict arg g, w, h
  g~fill(0, 0, w, h, .OodGfx~rgb(248, 248, 248))
  if self~inBytes then do                 -- (v0.105) where the window and the bookmarks are in the bytes
    d = hex~doc; n = d~bytes~length + 1
    do m over d~marks; g~fill(0, (m - 1) * h % n, w, 3, .OodGfx~rgb(60, 120, 255)); end
    tall = min(h, max(8, hex~rowsShown * hex~perRow * h % n))
    g~frame(0, min(h - tall, (d~top - 1) * h % n), w, tall, .OodGfx~rgb(110, 110, 110))
    return
  end
  v = ed~view
  if v == .nil then return
  if ed~buffer~isLarge then do            -- (v0.106) only where the window and the bookmarks are
    n = max(1, v~rowCount)
    do m over ed~bookmarks; g~fill(0, (m - 1) * h % n, w, 3, .OodGfx~rgb(60, 120, 255)); end
    tall = min(h, max(8, v~rows * h % n))
    g~frame(0, min(h - tall, (v~topRow - 1) * h % n), w, tall, .OodGfx~rgb(110, 110, 110))
    return
  end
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
  expose ed h hex
  use strict arg x, y, keys
  if self~inBytes then do; hex~scrollTo(max(0, y * (hex~doc~bytes~length + 1) % max(1, h) % hex~perRow - hex~rowsShown % 2)); self~redraw; return; end
  v = ed~view; n = max(1, v~rowCount); tall = max(1, min(h, n * 3))
  if ed~buffer~isLarge then tall = max(1, h)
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

::routine hexWords                        -- what Bytes, Words offers
  return .array~of("1", "2 L", "2 B", "4 L", "4 B", "8 L", "8 B")
::routine wordText
  use strict arg w
  if w == "1" then return .OodUi~text("hex.oneByOne")
  return .OodUi~text("hex.bits", w~word(1) * 8)", "|| .OodUi~text("hex.first."w~word(2))
::routine setName
  use strict arg n
  return .OodCharSet~names[n]~word(1) .OodCharSet~names[n]~word(2)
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
::requires "OodHexDlg.cls"
::requires "OodCopybook.cls"
::requires "OodCompareDlg.cls"

::resource OWNTEMPLATE
== hello [rexx] : an example of a template of your own
/* ${1:name}.rex -- ${2:what it does} */
say "${1}"
${0}
::END
