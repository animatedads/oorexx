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

/* OodCompareDlg.cls -- the comparison's windows:
     OodCompareDlg        two texts side by side, both to be edited
     OodMergeDlg          two versions of one base, and the result
     OodFolderCompareDlg  two folders; a file of them opens the comparison
     OodArchiveCompareDlg two archives or documents (zip, Word, Excel, PDF, ...), to read
     OodCompareOptionsDlg what counts as a difference
     OodCompareWhatDlg    which files or folders to compare
   oodCompareFiles and oodCompareFolders open them for names; the studio's
   Tools menu and oodcompare.rex (the command line) use those.
   Design: docs/COMPARE.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* One side: its name, its text, and where a changed text goes.  keeper: an
   object with keepCompared(side, text) that answers "" or why not; .nil: the
   side is to read only. */
::class OodCompareSide public
::attribute name
::attribute text
::attribute keeper
::attribute lang
::method init
  expose name text keeper lang
  use strict arg name, text, keeper = .nil, lang = ""
  if lang == "" then lang = .OodLanguages~forFile(name)

/* a file on the disk as a side; its line ends are kept as they were */
::class OodCompareFile public subclass OodCompareSide
::attribute path get
::method "path="                          -- what is written goes there; what was there before nobody has read
  expose path bytes
  use strict arg path
  bytes = .nil
::method init
  expose path crlf bytes textSet
  use strict arg path
  bytes = oodReadFile(path)
  textSet = .OodTextSet~detect(bytes)     -- (v0.110: compared as characters, written back in the set it is in)
  text = textSet~decode(bytes)
  crlf = text~pos("0d0a"x) > 0
  forward class (super) array (path, text, self)
::method isChangedOutside                 -- (v0.108) not any more as it was read, or last written here
  expose path bytes
  if bytes == .nil then return .false
  if \SysFileExists(path) then return .true
  return oodReadFile(path) \== bytes
::method keepCompared
  expose crlf
  use strict arg side, text
  if crlf then text = text~changeStr("0a"x, "0d0a"x)
  return self~keepExactly(text)
::method keepExactly                      -- (v0.108) this text, its line ends as they are in it
  expose textSet
  use strict arg text
  text = textSet~encode(text); if text == .nil then return textSet~why
  return self~keepBytes(text)
::method keepBytes                        -- (v0.110)
  expose path bytes
  use strict arg text
  signal on syntax name unwritten
  signal on notready name unwritten
  s = .stream~new(path)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .OodUi~text("cmp.notWritten", path)
  s~charOut(text)
  s~close
  bytes = text
  return ""
unwritten:
  return .OodUi~text("cmp.notWritten", path)

/* what the windows with editors have in common */
::class OodCompareWindow public subclass UserDialog inherit OodRichEditHost OodSurfaceHost OodSplitterHost
::method cancel unguarded
  if self~richEditTookEscape then return 0
  return self~closing
::method closing unguarded
  return self~cancelNow2
::method cancelNow2 unguarded private
  forward message "CANCEL" class (super)
::method say2 unguarded                   -- the status line
  use strict arg text
  self~newStatic(190)~setText(text)
::method editorPane unguarded             -- an editor's surface and bars as a split pane
  use strict arg name, ed, id, vbarId, hbarId
  p = .OodSplitPane~new(name)
  p~fill(.OodEditorBox~new(self, ed, id, vbarId, hbarId), 2)
  return p

::class OodEditorBox public               -- an editor placed with its scroll bars
::method init unguarded
  expose dlg ed id vbarId hbarId
  use strict arg dlg, ed, id, vbarId, hbarId
::method placeAt unguarded
  expose dlg ed id vbarId hbarId
  use strict arg x, y, w, h
  sb = 14
  if w < 40 | h < 30 then return
  v = dlg~newPushButton(id); vb = dlg~newScrollBar(vbarId); hb = dlg~newScrollBar(hbarId)
  v~moveTo(x, y); v~resizeTo(w - sb, h - sb)
  vb~moveTo(x + w - sb, y); vb~resizeTo(sb, h - sb)
  hb~moveTo(x, y + h - sb); hb~resizeTo(w - sb, sb)
  ed~view~clampTop
  ed~view~syncBars(.true)
  ed~view~paintAll

/* the map: where the differences are in the whole; a click goes there */
::class OodCompareMap public subclass OodSurfaceControl
::method init unguarded
  expose pair
  use strict arg pair
  self~init:super
::method showsFocus unguarded
  return .false
::method paint unguarded
  expose pair h
  use strict arg gfx, w, h
  gfx~fill(0, 0, w, h, 16316664)
  n = max(1, pair~rowCount)
  do m over pair~mapMarks
    y0 = trunc((m[1] - 1) * h / n)
    y1 = max(y0 + 2, trunc((m[1] - 1 + m[2]) * h / n))
    select case m[3]
      when "CHANGED" then c = 3374847      -- (255, 126, 51)
      when "LEFT" then c = 5263615         -- (255, 80, 80)
      otherwise c = 5287936                -- (0, 176, 80)
    end
    gfx~fill(2, y0, w - 4, y1 - y0, c)
  end
  v = pair~left~view
  y0 = trunc((v~topRow - 1) * h / n)
  gfx~frame(0, y0, w, max(4, trunc(min(v~rows, n) * h / n)), 8421504)
::method mouseDown unguarded
  expose pair h
  use strict arg x, y, keys
  pair~gotoRow(trunc(y * pair~rowCount / max(1, h)) + 1)

/* ---- two texts ---- */
::class OodCompareDlg public subclass OodCompareWindow
::attribute asCodeLast class              -- the last window's choice: the next one opens with it
::method init class
  self~init:super
  self~asCodeLast = .false
::attribute pair get
::method init
  expose sides options pair
  use strict arg left, right, options = (.OodCompareOptions~new)
  forward class (super) arguments (.array~new) continue
  sides = .array~of(left, right)
  pair = .nil
  self~create(10, 10, 540, 300, .OodUi~text("cmp.title", shortName(left~name), shortName(right~name)), "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(191, 4, 4, 230, 10, "", "")
  self~createStaticText(192, 240, 4, 230, 10, "", "")
  self~defineRichEdit(200, 201, 4, 16, 220, 230, "left", 202, 203)
  self~defineRichEdit(210, 211, 230, 16, 220, 230, "right", 212, 213)
  self~defineSurface(220, 460, 16, 10, 230, "map")
  self~defineSplitBar(221, "middle")
  self~createStaticText(190, 4, 252, 470, 10, "", "")
  x = 4
  do b over self~buttons
    self~createPushButton(b[1], x, 266, b[4], 14, b[5], .OodUi~text(b[2]), b[3])
    x += b[4] + 3
  end
::method buttons private
  return .array~of(.array~of(230, "cmp.prev", "onPrevious", 46, ""), .array~of(231, "cmp.next", "onNext", 40, "DEFAULT"), -
                   .array~of(232, "cmp.toRight", "onToRight", 58, ""), .array~of(233, "cmp.toLeft", "onToLeft", 58, ""), -
                   .array~of(234, "cmp.only", "onOnly", 62, ""), .array~of(238, "cmp.asCode", "onAsCode", 42, ""), .array~of(239, "cmp.parts", "onParts", 38, ""), .array~of(235, "cmp.options", "onOptions", 46, ""), -
                   .array~of(236, "cmp.save", "onSave", 38, ""), .array~of(237, "cmp.report", "onReport", 42, ""), -
                   .array~of(IDCANCEL, "btn.close", "cancel", 40, ""))
::method initDialog
  expose sides options pair map
  l = self~richEdit(200, 201, 202, 203); r = self~richEdit(210, 211, 212, 213)
  eds = .array~of(l, r)
  do i = 1 to 2
    .OodLanguages~use(eds[i], sides[i]~lang)
    eds[i]~setText(sides[i]~text)
    eds[i]~readOnly = (sides[i]~keeper == .nil)
  end
  self~showNames
  pair = .OodComparePair~new(l, r, options)
  pair~listener = self
  do i = 1 to 2
    pair~names[i] = sides[i]~name
    if sides[i]~lang == "rexx" then pair~names[i] = "x.rex"   -- (a text of the studio's has no file's name)
  end
  map = .OodCompareMap~new(pair)
  self~attachSurface(220, map)
  two = .OodSplit~new("V", self~editorPane("left", l, 200, 202, 203), self~editorPane("right", r, 210, 212, 213), 0.5, 221)
  two~minFirst = 80; two~minSecond = 80
  sp = .OodSplitter~new(two)
  sp~margins = "2 24 20 52"
  self~attachSplitter(sp)
  self~connectResize("onSize")
  self~placeRest
  if pair~count > 0 then pair~goto(1)
  self~showState
  r~proxy~focus
::method onSize unguarded
  self~placeRest
  return 0
::method placeRest unguarded private
  r = self~clientRect
  w = r~right; h = r~bottom
  self~newPushButton(220)~moveTo(w - 16, 24); self~newPushButton(220)~resizeTo(14, max(10, h - 76))
  half = (w - 20) % 2
  self~newStatic(191)~moveTo(6, 5); self~newStatic(191)~resizeTo(half - 8, 16)
  self~newStatic(192)~moveTo(half + 4, 5); self~newStatic(192)~resizeTo(half - 8, 16)
  self~newStatic(190)~moveTo(6, h - 48); self~newStatic(190)~resizeTo(w - 12, 16)
  x = 4
  do b over self~buttons
    c = self~newPushButton(b[1]); s = c~getRealSize
    c~moveTo(x, h - 28)
    x += s~width + 4
  end
  self~surfacesMoved
::method showNames unguarded private
  expose sides
  do i = 1 to 2
    t = sides[i]~name
    if sides[i]~keeper == .nil then t = t "(" || .OodUi~text("cmp.readOnly") || ")"
    if self~changedSide(i) then t = "*" t
    self~newStatic(190 + i)~setText(t)
  end
::method changedSide unguarded private
  expose sides pair
  use strict arg i
  if pair == .nil then return .false
  ed = pair~left; if i = 2 then ed = pair~right
  return ed~text \== sides[i]~text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
::method showState unguarded private
  expose pair
  n = pair~count
  c = pair~comparison
  if n = 0 & c~asCode & c~layoutLines[1] + c~layoutLines[2] > 0 then t = .OodUi~text("cmp.sameCode")
  else if n = 0 then t = .OodUi~text("cmp.same")
  else do
    s = pair~comparison~summary
    t = .OodUi~text("cmp.state", pair~current, n, s[4], s[2], s[3])
  end
  if c~asCode then t = t "" .OodUi~text("cmp.codeState", c~codeKind, c~layoutLines[1], c~layoutLines[2])
  if pair~onlyDifferences then t = t "  " || .OodUi~text("cmp.onlyOn")
  self~say2(t)
::method pairNote unguarded               -- (the pair tells) the text or the current difference changed
  expose map
  use arg p, what
  self~showState
  if what == "TEXT" then self~showNames
  map~redraw
::method onPrevious unguarded
  expose pair
  if \pair~previous then self~say2(.OodUi~text("cmp.first"))
  return 0
::method onNext unguarded
  expose pair
  if \pair~next then self~say2(.OodUi~text("cmp.last"))
  return 0
::method onToRight unguarded
  expose pair
  self~copied(pair~copyToRight)
  return 0
::method onToLeft unguarded
  expose pair
  self~copied(pair~copyToLeft)
  return 0
::method copied unguarded private
  expose map pair
  use strict arg done
  if \done then do
    if pair~count > 0 then self~say2(.OodUi~text("cmp.isReadOnly"))
    return
  end
  self~showNames; self~showState
  map~redraw
::method onOnly unguarded
  expose pair map
  pair~onlyDifferences = \pair~onlyDifferences
  if pair~current > 0 then pair~goto(pair~current)
  self~showState
  map~redraw
  return 0
::method onAsCode unguarded               -- read as code, or line by line
  expose pair map
  o = pair~options~copy
  o~asCode = \o~asCode
  pair~options = o
  .OodCompareDlg~asCodeLast = o~asCode
  if pair~count > 0 then pair~goto(1)
  self~showState
  map~redraw
  return 0
::method onParts unguarded                -- (v0.101) by what is in them: methods, classes, functions
  expose pair sides
  d = .OodPartsDlg~new(pair, sides[1]~name, sides[2]~name)
  if d~compared~leftParts~items + d~compared~rightParts~items = 0 then do; self~say2(.OodUi~text("cmp.noParts", d~compared~kind)); return 0; end
  d~execute("SHOWTOP")
  self~showNames; self~showState
  if d~goto == .nil then return 0
  e = d~goto                              -- both sides to that part
  if e~left \== .nil then pair~left~gotoLine(e~left~at)
  if e~right \== .nil then pair~right~gotoLine(e~right~at)
  if e~right \== .nil then do; pair~right~after; pair~right~proxy~focus; end
  else do; pair~left~after; pair~left~proxy~focus; end
  return 0
::method onOptions unguarded
  expose pair map
  d = .OodCompareOptionsDlg~new(pair~options)
  if d~execute("SHOWTOP") \= 1 then return 0
  pair~options = d~chosen
  .OodCompareDlg~asCodeLast = d~chosen~asCode
  self~showState
  map~redraw
  return 0
::method onSave unguarded
  self~keepAll
  return 0
::method keepAll unguarded private        -- every changed side to where it came from: .true if nothing is left
  expose sides pair
  said = ""; ok = .true
  do i = 1 to 2
    if \self~changedSide(i) then iterate
    ed = pair~left; if i = 2 then ed = pair~right
    why = sides[i]~keeper~keepCompared(sides[i], ed~text)
    if why == "" then do; sides[i]~text = ed~text; said = said sides[i]~name; end
    else do; ok = .false; self~say2(why); end
  end
  self~showNames
  if ok then do
    if said == "" then self~say2(.OodUi~text("cmp.nothing"))
    else self~say2(.OodUi~text("cmp.saved", said~strip))
  end
  return ok
::method onReport unguarded               -- .html: the page; else a patch
  expose sides pair
  f = fileNameDialog("compare.html", self~hwnd, .OodUi~text("cmp.reportTypes")~changeStr("|", "0"x), "SAVE")
  if f == "" | f == 0 then return 0
  c = pair~comparison
  if f~lower~right(5) == ".html" | f~lower~right(4) == ".htm" then t = c~report(sides[1]~name, sides[2]~name, pair~onlyDifferences)
  else t = c~patch(sides[1]~name, sides[2]~name)
  signal on notready name unwritten
  s = .stream~new(f)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then signal unwritten
  s~charOut(t); s~close
  self~say2(.OodUi~text("cmp.saved", f))
  return 0
unwritten:
  self~say2(.OodUi~text("cmp.notWritten", f))
  return 0
::method closing unguarded
  if self~changedSide(1) | self~changedSide(2) then do
    a = askDialog(.OodUi~text("cmp.askSave"))
    if a = 1 then if \self~keepAll then return 0
  end
  return self~cancelNow2
::routine shortName
  use strict arg n
  return filespec("name", n~translate("/", "\"))

/* ---- what counts ---- */
::class OodCompareOptionsDlg public subclass UserDialog
::attribute chosen get
::method init
  expose o
  use strict arg o
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  self~create(40, 40, 260, 222, .OodUi~text("cmp.optionsTitle"), "CENTER")
::method defineDialog
  y = 8
  self~createCheckBox(305, 8, y, 244, 11, "", .OodUi~text("cmp.opt.asCode")); y += 13
  self~createCheckBox(306, 18, y, 234, 11, "", .OodUi~text("cmp.opt.comments")); y += 13
  self~createStaticText(-1, 18, y + 2, 98, 10, "", .OodUi~text("cmp.opt.reader"))
  self~createComboBox(314, 118, y, 134, 90, "LIST VSCROLL"); y += 18
  do c over .array~of("300 case", "301 blankChange", "302 blankAll", "303 blankLines", "304 character")
    self~createCheckBox(c~word(1), 8, y, 244, 11, "", .OodUi~text("cmp.opt."c~word(2)))
    y += 13
  end
  do c over .array~of("310 starting", "311 containing", "312 ending", "313 columns")
    self~createStaticText(-1, 8, y + 5, 108, 10, "", .OodUi~text("cmp.opt."c~word(2)))
    self~createEdit(c~word(1), 118, y + 3, 134, 12, "AUTOSCROLLH")
    y += 15
  end
  self~createStaticText(320, 8, y + 5, 244, 10, "", .OodUi~text("cmp.opt.hint"))
  self~createPushButton(IDOK, 130, 202, 58, 14, "DEFAULT", .OodUi~text("btn.ok"))
  self~createPushButton(IDCANCEL, 194, 202, 58, 14, "", .OodUi~text("btn.cancel"))
::method initDialog
  expose o
  if o~asCode then self~newCheckBox(305)~check
  if o~ignoreComments then self~newCheckBox(306)~check
  cb = self~newComboBox(314)
  cb~add(.OodUi~text("cmp.opt.byName"))
  do k over oodSourceKinds(); cb~add(k); end
  i = 0; if o~codeKind \== "" then i = oodSourceKinds()~index(o~codeKind)
  cb~selectIndex(i + 1)
  if o~ignoreCase then self~newCheckBox(300)~check
  if o~ignoreBlanks == "CHANGE" then self~newCheckBox(301)~check
  if o~ignoreBlanks == "ALL" then self~newCheckBox(302)~check
  if o~ignoreBlankLines then self~newCheckBox(303)~check
  if o~byCharacter then self~newCheckBox(304)~check
  self~newEdit(310)~setText(o~ignoreStarting~makeString("L", "; "))
  self~newEdit(311)~setText(o~ignoreContaining~makeString("L", "; "))
  self~newEdit(312)~setText(o~ignoreEnding~makeString("L", "; "))
  self~newEdit(313)~setText(o~columns)
::method ok unguarded
  expose chosen
  n = .OodCompareOptions~new
  n~asCode = self~newCheckBox(305)~checked; n~ignoreComments = self~newCheckBox(306)~checked
  i = self~newComboBox(314)~selectedIndex
  if i > 1 then n~codeKind = oodSourceKinds()[i - 1]
  n~ignoreCase = self~newCheckBox(300)~checked
  if self~newCheckBox(301)~checked then n~ignoreBlanks = "CHANGE"
  if self~newCheckBox(302)~checked then n~ignoreBlanks = "ALL"
  n~ignoreBlankLines = self~newCheckBox(303)~checked
  n~byCharacter = self~newCheckBox(304)~checked
  n~ignoreStarting = listOf(self~newEdit(310)~getText)
  n~ignoreContaining = listOf(self~newEdit(311)~getText)
  n~ignoreEnding = listOf(self~newEdit(312)~getText)
  n~columns = self~newEdit(313)~getText~strip
  why = n~check
  if why \== "" then do; self~newStatic(320)~setText(why); return 0; end
  chosen = n
  return self~ok:super
::routine listOf                          -- "a; b" as an array
  use strict arg t
  out = .array~new
  do while t \== ""
    parse var t w ";" t
    if w~strip \== "" then out~append(w~strip)
  end
  return out

/* ---- a merge ---- */
::class OodMergeDlg public subclass OodCompareWindow
::attribute view get
::method init
  expose base mine theirs target view
  use strict arg base, mine, theirs, target   -- target: a side; its keeper gets the result
  forward class (super) arguments (.array~new) continue
  view = .nil
  self~create(10, 10, 520, 320, .OodUi~text("cmp.mergeTitle", shortName(target~name)), "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(191, 4, 4, 230, 10, "", "")
  self~createStaticText(192, 240, 4, 230, 10, "", "")
  self~defineRichEdit(200, 201, 4, 16, 220, 100, "mine", 202, 203)
  self~defineRichEdit(210, 211, 230, 16, 220, 100, "theirs", 212, 213)
  self~defineRichEdit(240, 241, 4, 130, 450, 120, "result", 242, 243)
  self~defineSplitBar(221, "middle")
  self~defineSplitBar(222, "across")
  self~createStaticText(190, 4, 272, 470, 10, "", "")
  x = 4
  do b over self~buttons
    self~createPushButton(b[1], x, 286, b[4], 14, b[5], .OodUi~text(b[2]), b[3])
    x += b[4] + 3
  end
::method buttons private
  return .array~of(.array~of(230, "cmp.prev", "onPrevious", 48, ""), .array~of(231, "cmp.next", "onNext", 48, ""), -
                   .array~of(232, "cmp.nextConflict", "onNextConflict", 66, "DEFAULT"), .array~of(233, "cmp.takeMine", "onMine", 56, ""), -
                   .array~of(234, "cmp.takeTheirs", "onTheirs", 56, ""), .array~of(235, "cmp.takeBoth", "onBoth", 56, ""), -
                   .array~of(236, "cmp.takeBase", "onBase", 56, ""), .array~of(237, "cmp.save", "onSave", 42, ""), -
                   .array~of(IDCANCEL, "btn.close", "cancel", 42, ""))
::method initDialog
  expose base mine theirs target view pair
  l = self~richEdit(200, 201, 202, 203); r = self~richEdit(210, 211, 212, 213); o = self~richEdit(240, 241, 242, 243)
  do e over .array~of(.array~of(l, mine), .array~of(r, theirs))
    .OodLanguages~use(e[1], e[2]~lang)
    e[1]~setText(e[2]~text)
    e[1]~readOnly = .true
  end
  .OodLanguages~use(o, target~lang)
  self~newStatic(191)~setText(.OodUi~text("cmp.mine") mine~name)
  self~newStatic(192)~setText(.OodUi~text("cmp.theirs") theirs~name)
  pair = .OodComparePair~new(l, r)
  view = .OodMergeView~new(.OodMerge3~new(base~text, mine~text, theirs~text), o, mine~name, theirs~name)
  view~listener = self
  two = .OodSplit~new("V", self~editorPane("mine", l, 200, 202, 203), self~editorPane("theirs", r, 210, 212, 213), 0.5, 221)
  all = .OodSplit~new("H", two, self~editorPane("result", o, 240, 242, 243), 0.45, 222)
  two~minFirst = 80; two~minSecond = 80; all~minFirst = 60; all~minSecond = 60
  sp = .OodSplitter~new(all)
  sp~margins = "2 24 2 52"
  self~attachSplitter(sp)
  self~connectResize("onSize")
  self~placeRest
  if \view~nextConflict then view~goto(1)
  self~showState
  o~proxy~focus
::method onSize unguarded
  self~placeRest
  return 0
::method placeRest unguarded private
  r = self~clientRect
  w = r~right; h = r~bottom
  half = w % 2
  self~newStatic(191)~moveTo(6, 5); self~newStatic(191)~resizeTo(half - 8, 16)
  self~newStatic(192)~moveTo(half + 4, 5); self~newStatic(192)~resizeTo(half - 8, 16)
  self~newStatic(190)~moveTo(6, h - 48); self~newStatic(190)~resizeTo(w - 12, 16)
  x = 4
  do b over self~buttons
    c = self~newPushButton(b[1]); s = c~getRealSize
    c~moveTo(x, h - 28)
    x += s~width + 4
  end
::method showState unguarded private
  expose view
  if view~changes~items = 0 then do; self~say2(.OodUi~text("cmp.mergeSame")); return; end
  k = view~changes[max(1, view~current)]
  self~say2(.OodUi~text("cmp.mergeState", view~current, view~changes~items, .OodUi~text("cmp.kind."k~kind), view~undecided))
::method pairNote unguarded
  expose view pair
  use arg v, what
  self~showState
  if what == "CURRENT" then self~showPlace
::method showPlace unguarded private      -- the two versions at the current change
  expose view pair
  at = .array~of(1, 1)
  k = view~changes[view~current]
  do g over view~merge~regions
    if g == k then leave
    at[1] = at[1] + g~mine~items; at[2] = at[2] + g~theirs~items
  end
  do i = 1 to 2
    ed = pair~left; if i = 2 then ed = pair~right
    ed~moveTo(ed~buffer~offsetOf(min(at[i], ed~buffer~lineCount), 1))
    ed~invalidateAll; ed~after
  end
::method onPrevious unguarded
  expose view
  if \view~previous then self~say2(.OodUi~text("cmp.first"))
  return 0
::method onNext unguarded
  expose view
  if \view~next then self~say2(.OodUi~text("cmp.last"))
  return 0
::method onNextConflict unguarded
  expose view
  if \view~nextConflict then self~say2(.OodUi~text("cmp.noConflict"))
  return 0
::method onMine unguarded
  self~take("MINE")
  return 0
::method onTheirs unguarded
  self~take("THEIRS")
  return 0
::method onBoth unguarded
  self~take("MINE+THEIRS")
  return 0
::method onBase unguarded
  self~take("BASE")
  return 0
::method take unguarded private
  expose view
  use strict arg what
  if view~current = 0 then view~goto(1)
  view~take(what)
::method onSave unguarded
  self~keepResult
  return 0
::method keepResult unguarded private
  expose view target kept
  n = view~marksLeft
  if n > 0 then if askDialog(.OodUi~text("cmp.askMarks", n)) \= 1 then return .false
  t = view~outcome~text
  why = target~keeper~keepCompared(target, t)
  if why \== "" then do; self~say2(why); return .false; end
  kept = t
  self~say2(.OodUi~text("cmp.saved", target~name))
  return .true
::method closing unguarded
  expose view kept
  t = view~outcome~text
  if \var("KEPT") then kept = ""
  if t \== kept then do
    a = askDialog(.OodUi~text("cmp.askSave"))
    if a = 1 then if \self~keepResult then return 0
  end
  return self~cancelNow2

/* ---- two texts by their parts (v0.101) ---- */
::class OodPartsDlg public subclass UserDialog
::attribute compared get
::attribute goto get                      -- the OodPartPair to go to, or .nil
::method init
  expose pair names compared only goto
  use strict arg pair, leftName, rightName
  forward class (super) arguments (.array~new) continue
  names = .array~of(leftName, rightName)
  only = .true; goto = .nil
  self~compareNow
  self~create(20, 20, 460, 260, .OodUi~text("cmp.partsTitle", shortName(leftName), shortName(rightName)), "CENTER THICKFRAME")
::method compareNow unguarded private
  expose pair names compared
  kind = pair~options~codeKind
  if kind == "" then kind = oodSourceKind(pair~names[1], pair~left~text)
  compared = .OodPartsCompare~new(pair~left~text, pair~right~text, pair~options, kind)
::method defineDialog
  self~createListView(100, 4, 4, 452, 210, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 4, 218, 452, 10, "", "")
  self~createPushButton(102, 4, 236, 92, 14, "DEFAULT", .OodUi~text("cmp.partsBoth"), "onBoth")
  self~createPushButton(103, 99, 236, 70, 14, "", .OodUi~text("cmp.partsGo"), "onGo")
  self~createPushButton(104, 172, 236, 74, 14, "", .OodUi~text("cmp.partsAll"), "onAll")
  self~createPushButton(IDCANCEL, 396, 236, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  lv = self~newListView(100)
  lv~insertColumn(0, .OodUi~text("cmp.col.part"), 220)
  lv~insertColumn(1, .OodUi~text("cmp.col.state"), 110)
  lv~insertColumn(2, .OodUi~text("cmp.col.left"), 46)
  lv~insertColumn(3, .OodUi~text("cmp.col.right"), 46)
  self~connectListViewEvent(100, "ACTIVATE", "onBoth")
  self~fill
::method fill unguarded private
  expose compared only shown
  lv = self~newListView(100)
  lv~deleteAll
  shown = .array~new
  do e over compared~entries
    if only & \e~differs then iterate
    shown~append(e)
    t = .OodUi~text("cmp.part."e~state)
    if e~moved then if e~state == "SAME" then t = .OodUi~text("cmp.part.MOVED"); else t = t || "," .OodUi~text("cmp.part.MOVED")
    l = ""; r = ""
    if e~left \== .nil then l = e~left~from"-"e~left~to
    if e~right \== .nil then r = e~right~from"-"e~right~to
    lv~addRow(, , e~name "("e~kind")", t, l, r)
  end
  if shown~items > 0 then do; lv~select(0); lv~focus(0); end
  c = compared
  if c~same then t = .OodUi~text("cmp.partsSame", c~entries~items)
  else t = .OodUi~text("cmp.partsState", c~entries~items, c~count("CHANGED") + c~count("COMMENT"), c~count("RENAMED"), c~count("MOVED"), c~count("LEFT"), c~count("RIGHT"))
  self~newStatic(190)~setText(t)
::method chosenPart unguarded private
  expose shown
  i = self~newListView(100)~selected
  if \i~dataType("W") then return .nil
  if i < 0 | i >= shown~items then return .nil
  return shown[i + 1]
::method onAll unguarded
  expose only
  only = \only
  b = "cmp.partsAll"; if \only then b = "cmp.onlyDifferent"
  self~newPushButton(104)~setText(.OodUi~text(b))
  self~fill
  return 0
::method onGo unguarded
  expose goto
  goto = self~chosenPart
  if goto == .nil then return 0
  return self~ok:super
::method onBoth unguarded                 -- the two alone, side by side; what is saved there goes into the texts
  expose pair names
  e = self~chosenPart
  if e == .nil then return 0
  s = .array~new
  do p over .array~of(.array~of(e~left, pair~left, names[1]), .array~of(e~right, pair~right, names[2]))
    lang = .OodLanguages~forFile(pair~names[s~items + 1])
    if p[1] == .nil then do; s~append(.OodCompareSide~new("-", "", .nil, lang)); iterate; end
    keeper = .nil
    if \p[2]~readOnly then keeper = .OodPartKeeper~new(p[2], p[1])
    s~append(.OodCompareSide~new(p[1]~name "-" shortName(p[3]), p[1]~text || "0a"x, keeper, lang))
  end
  o = pair~options~copy
  if o~codeKind == "" then o~codeKind = self~compared~kind
  .OodCompareDlg~new(s[1], s[2], o)~execute("SHOWTOP")
  self~compareNow
  self~fill
  return 0

/* A part saved goes back to its lines, as one edit that can be undone. */
::class OodPartKeeper
::method init
  expose ed from to last
  use strict arg ed, part
  from = part~from; to = part~to; last = part~text
::method keepCompared
  expose ed from to last
  use strict arg side, text
  text = text~strip("T", "0a"x)
  b = ed~buffer
  a = b~offsetOf(from, 1)
  was = last~countStr("0a"x)              -- (the empty lines at its end stay)
  if b~substr(a, b~offsetOf(from + was, b~line(from + was)~length + 1)) \== last then return .OodUi~text("cmp.partGone")
  ed~edit(a, a + last~length, text)
  ed~after
  last = text
  return ""

/* ---- two folders ---- */
::class OodFolderCompareDlg public subclass UserDialog
::method init
  expose left right options only
  use strict arg left, right, options = .nil
  forward class (super) arguments (.array~new) continue
  only = .true
  self~create(20, 20, 480, 260, .OodUi~text("cmp.title", shortName(left), shortName(right)), "CENTER THICKFRAME")
::method defineDialog
  self~createListView(100, 4, 18, 472, 196, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(101, 4, 5, 472, 10, "", "")
  self~createStaticText(190, 4, 218, 472, 10, "", "")
  self~createPushButton(102, 4, 236, 80, 14, "DEFAULT", .OodUi~text("cmp.open"), "onOpenFile")
  self~createPushButton(103, 87, 236, 70, 14, "", .OodUi~text("cmp.all"), "onAll")
  self~createPushButton(104, 160, 236, 62, 14, "", .OodUi~text("cmp.fileToRight"), "onRight")
  self~createPushButton(105, 225, 236, 62, 14, "", .OodUi~text("cmp.fileToLeft"), "onLeft")
  self~createPushButton(106, 290, 236, 50, 14, "", .OodUi~text("scm.refresh"), "onAgain")
  self~createPushButton(107, 343, 236, 52, 14, "", .OodUi~text("cmp.asCode"), "onAsCode")
  self~createPushButton(IDCANCEL, 416, 236, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose left right
  lv = self~newListView(100)
  lv~insertColumn(0, .OodUi~text("cmp.col.name"), 210)
  lv~insertColumn(1, .OodUi~text("cmp.col.state"), 130)
  lv~insertColumn(2, .OodUi~text("cmp.col.left"), 50)
  lv~insertColumn(3, .OodUi~text("cmp.col.right"), 50)
  self~connectListViewEvent(100, "ACTIVATE", "onOpenFile")
  self~newStatic(101)~setText(left "  |  " right)
  self~compareAgain
::method compareAgain unguarded private
  expose left right options cmp
  cmp = .OodFolderCompare~new(left, right, options)
  self~fill
::method fill unguarded private
  expose cmp only shown
  lv = self~newListView(100)
  lv~deleteAll
  shown = .array~new
  do e over cmp~entries
    if only & (e[2] == "SAME" | e[2] == "LAYOUT") then iterate
    shown~append(e)
    lv~addRow(, , e[1], .OodUi~text("cmp.is."e[2]), e[3], e[4])
  end
  if shown~items > 0 then do; lv~select(0); lv~focus(0); end
  t = .OodUi~text("cmp.folderState", cmp~count("DIFFERENT"), cmp~count("LEFT"), cmp~count("RIGHT"), cmp~count("SAME"))
  if cmp~count("LAYOUT") > 0 then t = t .OodUi~text("cmp.layoutState", cmp~count("LAYOUT"))
  self~newStatic(190)~setText(t)
::method chosenEntry unguarded private
  expose shown
  i = self~newListView(100)~selected
  if \i~dataType("W") then return .nil
  if i < 0 | i >= shown~items then return .nil
  return shown[i + 1]
::method onAll unguarded
  expose only
  only = \only
  b = "cmp.all"; if \only then b = "cmp.onlyDifferent"
  self~newPushButton(103)~setText(.OodUi~text(b))
  self~fill
  return 0
::method onAsCode unguarded               -- files that differ in layout only get a state of their own
  expose options
  if options == .nil then options = .OodCompareOptions~new
  else options = options~copy
  options~asCode = \options~asCode
  self~compareAgain
  return 0
::method onAgain unguarded
  self~compareAgain
  return 0
::method onOpenFile unguarded
  expose left right options
  e = self~chosenEntry
  if e == .nil then return 0
  sep = .File~separator
  a = left || sep || e[1]; b = right || sep || e[1]
  select case e[2]
    when "LEFT" then call oodCompareSides .OodCompareFile~new(a), .OodCompareSide~new(b, "")
    when "RIGHT" then call oodCompareSides .OodCompareSide~new(a, ""), .OodCompareFile~new(b)
    otherwise call oodCompareFiles a, b, options
  end
  self~compareAgain
  return 0
::method onRight unguarded
  self~copyFile(1)
  return 0
::method onLeft unguarded
  self~copyFile(2)
  return 0
::method copyFile unguarded private       -- the chosen file to the other folder, asked before one there is replaced
  expose left right
  use strict arg from
  e = self~chosenEntry
  if e == .nil then return
  sep = .File~separator
  src = left || sep || e[1]; dst = right || sep || e[1]
  if from = 2 then do; t = src; src = dst; dst = t; end
  if \SysFileExists(src) then do; self~newStatic(190)~setText(.OodUi~text("cmp.notThere", src)); return; end
  if SysFileExists(dst) then if askDialog(.OodUi~text("cmp.askReplace", dst)) \= 1 then return
  .File~new(filespec("location", dst))~makeDirs
  if SysFileCopy(src, dst) \= 0 then self~newStatic(190)~setText(.OodUi~text("cmp.notWritten", dst))
  else self~compareAgain

/* ---- two archives or documents (v0.108, OodArchive.cls); two zip files can be changed (v0.110, OodArchiveMerge.cls) ---- */
::class OodArchiveCompareDlg public subclass UserDialog
::attribute asBytes get
::method init                             -- files: two OodCompareFile, where changes are saved; .nil: to read only
  expose nameA nameB cmp kind options only asBytes noText merge files
  use strict arg nameA, a, nameB, b, options = .nil, merge = .nil, files = .nil
  forward class (super) arguments (.array~new) continue
  only = .true; asBytes = .false
  if merge \== .nil then do; if merge~refuses \== "" then merge = .nil; end
  if merge == .nil then cmp = .OodArchiveCompare~new(a, b); else cmp = merge~comparison
  noText = a~why; if noText == "" then noText = b~why
  kind = ""; if a~kind == b~kind & a~kind \== "ZIP" then kind = a~kind
  self~create(20, 20, 480, 260, .OodUi~text("ar.title", shortName(nameA), shortName(nameB)), "CENTER THICKFRAME")
::method defineDialog
  expose merge
  self~createStaticText(101, 4, 5, 472, 10, "", "")
  more = "SINGLESEL"; if merge \== .nil then more = ""
  self~createListView(100, 4, 18, 472, 196, "REPORT SHOWSELALWAYS" more)
  self~createStaticText(190, 4, 218, 472, 10, "", "")
  self~createPushButton(102, 4, 236, 76, 14, "DEFAULT", .OodUi~text("cmp.open"), "onOpenPart")
  self~createPushButton(103, 83, 236, 70, 14, "", .OodUi~text("cmp.all"), "onAll")
  if merge \== .nil then do
    self~createPushButton(105, 156, 236, 62, 14, "", .OodUi~text("tb.toRight"), "onToRight")
    self~createPushButton(106, 221, 236, 62, 14, "", .OodUi~text("tb.toLeft"), "onToLeft")
    self~createPushButton(107, 286, 236, 40, 14, "", .OodUi~text("tb.undo"), "onUndo")
    self~createPushButton(108, 329, 236, 40, 14, "", .OodUi~text("cmp.save"), "onSave")
  end
  self~createPushButton(104, 372, 236, 50, 14, "", .OodUi~text("ar.asBytes"), "onAsBytes")
  self~createPushButton(IDCANCEL, 425, 236, 51, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose cmp only
  lv = self~newListView(100)
  lv~insertColumn(0, .OodUi~text("cmp.col.name"), 210)
  lv~insertColumn(1, .OodUi~text("cmp.col.state"), 130)
  lv~insertColumn(2, .OodUi~text("cmp.col.left"), 50)
  lv~insertColumn(3, .OodUi~text("cmp.col.right"), 50)
  self~connectListViewEvent(100, "ACTIVATE", "onOpenPart")
  if cmp~count("SAME") = cmp~entries~items then only = .false
  if \only then self~newPushButton(103)~setText(.OodUi~text("cmp.onlyDifferent"))
  self~fill
::method fill unguarded private
  expose cmp only shown kind noText merge nameA nameB
  use strict arg at = 1, said = ""
  if merge \== .nil then cmp = merge~comparison
  lv = self~newListView(100)
  lv~deleteAll
  shown = .array~new
  do e over cmp~entries
    if only & e[2] == "SAME" & e[5]~startsWith("2") then iterate   -- (the text and the sheets are always there)
    shown~append(e)
    lv~addRow(, , e[1], .OodUi~text("cmp.is."e[2]), e[3], e[4])
  end
  if shown~items > 0 then do; at = max(1, min(at, shown~items)) - 1; lv~select(at); lv~focus(at); lv~ensureVisible(at); end
  t = said .OodUi~text("ar.state", cmp~count("DIFFERENT"), cmp~count("LEFT"), cmp~count("RIGHT"), cmp~count("SAME"))
  if kind \== "" then if noText == "" then t = t .OodUi~text("ar.hint."kind); else t = t noText
  self~newStatic(190)~setText(t~strip)
  names = .array~of(nameA, nameB)
  if merge \== .nil then do i = 1 to 2; if merge~isChanged(i) then names[i] = "*" names[i]; end
  self~newStatic(101)~setText(names[1] "  |  " names[2])
  if merge == .nil then return
  do b over .array~of(.array~of(105, shown~items > 0), .array~of(106, shown~items > 0), .array~of(107, merge~canUndo), .array~of(108, merge~isChanged(1) | merge~isChanged(2)))
    c = self~newPushButton(b[1]); if b[2] then c~enable; else c~disable
  end
::method chosen unguarded private         -- the chosen lines' numbers
  expose shown
  lv = self~newListView(100); out = .array~new; i = -1
  do shown~items; i = lv~nextSelected(i); if i < 0 then leave; out~append(i + 1); end
  return out
::method onToRight unguarded
  return self~takes(2)
::method onToLeft unguarded
  return self~takes(1)
::method takes unguarded private
  expose merge shown
  use strict arg to
  l = self~chosen; if l~items = 0 then do; self~newStatic(190)~setText(.OodUi~text("tb.nothing")); return 0; end
  e = .array~new; do i over l; e~append(shown[i]); end
  self~fill(l[1], .OodUi~text("tb.taken", merge~take(e, to)))
  self~newListView(100)~assignFocus
  return 0
::method onUndo unguarded
  expose merge
  if merge~undo then self~fill(1, .OodUi~text("tb.undone"))
  return 0
::method onSave unguarded
  self~keepAll
  return 0
::method keepAll unguarded private        -- .true: nothing is left to save
  expose merge files
  said = ""; all = .true
  do i = 1 to 2
    if \merge~isChanged(i) then iterate
    if files[i]~isChangedOutside then if askDialog(.OodUi~text("tb.outside", files[i]~name)) \= 1 then do; all = .false; iterate; end
    why = files[i]~keepBytes(merge~bytes(i))
    if why == "" then do; merge~saved(i); said = (said .OodUi~text("cmp.saved", files[i]~name))~strip; end
    else do; said = (said why)~strip; all = .false; end
  end
  self~fill(1, said)
  return all
::method leaves unguarded private
  expose merge
  if merge == .nil then return .true
  if \merge~isChanged(1) & \merge~isChanged(2) then return .true
  if askDialog(.OodUi~text("cmp.askSave")) = 1 then return self~keepAll
  return .true
::method cancel unguarded
  if \self~leaves then return 0
  return self~cancel:super
::method onAll unguarded
  expose only
  only = \only
  b = "cmp.all"; if \only then b = "cmp.onlyDifferent"
  self~newPushButton(103)~setText(.OodUi~text(b))
  self~fill
  return 0
::method onAsBytes unguarded
  expose asBytes
  if \self~leaves then return 0
  asBytes = .true
  return self~cancel:super
::method onOpenPart unguarded             -- a text or a table in a zip file can be changed there; saved, it is in the zip file, which is saved here
  expose cmp shown nameA nameB options merge
  l = self~chosen; if l~items = 0 then return 0
  e = shown[l[1]]; s = .array~new; names = .array~of(nameA, nameB)
  signal on syntax name refused
  do k = 1 to 2
    name = shortName(names[k])":" e[1]; c = cmp~content(e, k)
    there = e[2] \== word("RIGHT LEFT", k)
    if merge == .nil | \there | oodHolds(c) | oodIsBinary(c) then s~append(.OodCompareSide~new(name, c))
    else s~append(.OodArchivePartSide~new(name, c, merge, k, e[1]))
  end
  signal off syntax
  both = s[1]~isA(.OodArchivePartSide) & s[2]~isA(.OodArchivePartSide); text = .true
  if oodIsTable(e[1]) & e[2] \== "LEFT" & e[2] \== "RIGHT" then do
    if both then d = .OodTableCompareDlg~new(s[1]~name, s[1]~text, s[2]~name, s[2]~text, s[1], s[2])
    else d = .OodTableCompareDlg~new(s[1]~name, s[1]~text, s[2]~name, s[2]~text)
    d~execute("SHOWTOP")
    text = d~asText
    if text & both then do k = 1 to 2; s[k] = s[k]~again; end
  end
  if text then call oodCompareContent s[1], s[2], options
  if merge \== .nil then self~fill(l[1])
  return 0
refused:
  c = condition("O"); t = c~message; if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  self~newStatic(190)~setText(t)
  return 0

/* a text that is a part of a zip file (v0.110): kept in its character set and with its line ends */
::class OodArchivePartSide public subclass OodCompareSide
::method init
  expose merge side part textSet crlf
  use strict arg name, bytes, merge, side, part
  textSet = .OodTextSet~detect(bytes); text = textSet~decode(bytes); crlf = text~pos("0d0a"x) > 0
  self~init:super(name, text, self, .OodLanguages~forFile(part))
::method again
  expose merge side part
  return .OodArchivePartSide~new(self~name, merge~archives[side]~read(part), merge, side, part)
::method isChangedOutside
  return .false
::method keepCompared
  expose crlf
  use strict arg side, text
  if crlf then text = text~changeStr("0a"x, "0d0a"x)
  return self~keepExactly(text)
::method keepExactly
  expose merge side part textSet
  use strict arg text
  b = textSet~encode(text); if b == .nil then return textSet~why
  return merge~put(side, part, b)

/* ---- three folders (v0.107, OodFolderMerge.cls) ---- */
::class OodFolderMergeDlg public subclass UserDialog
::method init
  expose base mine theirs into options only open
  use strict arg base, mine, theirs, into = "", options = .nil
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  only = .true; open = .false
  self~create(20, 20, 490, 262, .OodUi~text("fm.title", shortName(mine)), "CENTER THICKFRAME")
::method defineDialog
  self~createListView(100, 4, 5, 482, 190, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 4, 199, 482, 10, "", "")
  self~createPushButton(102, 4, 214, 60, 14, "DEFAULT", .OodUi~text("fm.open"), "onOpenFile")
  self~createPushButton(104, 68, 214, 76, 14, "", .OodUi~text("cmp.takeMine"), "onMine")
  self~createPushButton(105, 148, 214, 76, 14, "", .OodUi~text("cmp.takeTheirs"), "onTheirs")
  self~createPushButton(103, 228, 214, 90, 14, "", .OodUi~text("cmp.all"), "onAll")
  self~createStaticText(-1, 4, 240, 84, 10, "", .OodUi~text("fm.into"))
  self~createEdit(110, 90, 238, 228, 12, "AUTOSCROLLH")
  self~createPushButton(111, 322, 237, 62, 14, "", .OodUi~text("fm.write"), "onWrite")
  self~createPushButton(IDCANCEL, 424, 237, 62, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose base mine theirs into options merge
  lv = self~newListView(100)
  lv~insertColumn(0, .OodUi~text("cmp.col.name"), 190)
  lv~insertColumn(1, .OodUi~text("cmp.col.state"), 170)
  lv~insertColumn(2, .OodUi~text("fm.col.take"), 90)
  self~connectListViewEvent(100, "ACTIVATE", "onOpenFile")
  self~newEdit(110)~setText(into)
  merge = .OodFolderMerge~new(base, mine, theirs, options)
  self~fill(1)
::method fill unguarded private
  expose merge only shown
  use strict arg at, said = ""
  lv = self~newListView(100)
  lv~deleteAll
  shown = .array~new
  do e over merge~entries
    if only & e~state == "SAME" then iterate
    shown~append(e)
    did = .array~of("", "")
    if e~mine \== "" then did[1] = .OodUi~text("fm.did."e~mine)
    if e~theirs \== "" then did[2] = .OodUi~text("fm.did."e~theirs)
    if e~state == "THEIRS" then did[1] = did[2]
    take = e~take; if e~gone then take = "gone"
    lv~addRow(, , e~name, .OodUi~text("fm.is."e~state, did[1], did[2]), .OodUi~text("fm.take."take))
  end
  at = min(at, shown~items)
  if at > 0 then do; lv~select(at - 1); lv~focus(at - 1); end
  t = .OodUi~text("fm.state", merge~count("MINE"), merge~count("THEIRS"), merge~count("MERGED"), merge~count("CONFLICT"), merge~count("SAME"), merge~undecided~items)
  if said \== "" then t = said
  self~newStatic(190)~setText(t)
::method chosenAt unguarded private       -- 0: none
  expose shown
  i = self~newListView(100)~selected
  if \i~dataType("W") then return 0
  if i < 0 | i >= shown~items then return 0
  return i + 1
::method onAll unguarded
  expose only
  only = \only
  b = "cmp.all"; if \only then b = "cmp.onlyDifferent"
  self~newPushButton(103)~setText(.OodUi~text(b))
  self~fill(1)
  return 0
::method onMine unguarded
  return self~takes("MINE")
::method onTheirs unguarded
  return self~takes("THEIRS")
::method takes unguarded private          -- and on to the next that is not decided
  expose shown open
  use strict arg what
  i = self~chosenAt
  if i = 0 then return 0
  shown[i]~take = what; open = .true
  self~onward(i)
  return 0
::method onward unguarded private
  expose shown
  use strict arg i
  do k over .array~of(i + 1, 1)
    do n = k to shown~items; if shown[n]~take == "" then do; self~fill(n); return; end; end
  end
  self~fill(i)
::method side unguarded private
  expose merge
  use strict arg which, e
  p = merge~path(which, e~name)
  if \merge~has(which, e~name) then return .OodCompareSide~new(p, "")
  return .OodCompareSide~new(p, merge~read(which, e~name))
::method onOpenFile unguarded
  expose merge shown open
  i = self~chosenAt
  if i = 0 then return 0
  e = shown[i]
  both = e~state == "MERGED" | e~state == "CONFLICT"
  if both & \e~binary & e~mine \== "DELETED" & e~theirs \== "DELETED" then do
    target = .OodCompareSide~new(e~name, "", .OodMergeKeeper~new(e), .OodLanguages~forFile(e~name))
    .OodMergeDlg~new(self~side("BASE", e), self~side("MINE", e), self~side("THEIRS", e), target)~execute("SHOWTOP")
    if target~keeper~kept then do; open = .true; self~onward(i); end
    return 0
  end
  l = "BASE"; r = "MINE"
  if e~state == "THEIRS" then r = "THEIRS"
  if both then l = "MINE"
  if both then r = "THEIRS"
  a = self~side(l, e); b = self~side(r, e)
  if oodIsBinary(a~text) | oodIsBinary(b~text) then call oodCompareBytes a~name, .OodBytes~new(a~text), b~name, .OodBytes~new(b~text)
  else call oodCompareSides a, b
  return 0
::method onWrite unguarded
  expose merge open
  into = self~newEdit(110)~getText~strip
  r = merge~write(into)
  if r[1] \== "" then do; self~newStatic(190)~setText(r[1]); return 0; end
  open = .false
  t = .OodUi~text("fm.written", r[2])
  if r[3]~items > 0 then t = t .OodUi~text("fm.kept", r[3]~makeString("L", ", "))
  if r[4]~items > 0 then t = t .OodUi~text("fm.bad", r[4]~makeString("L", ", "))
  self~newStatic(190)~setText(t)
  return 0
::method cancel unguarded
  expose open
  if open then if askDialog(.OodUi~text("fm.askLost")) \= 1 then return 0
  return self~cancel:super
::class OodMergeKeeper                    -- what the merge window saves is this file's result
::attribute kept get
::method init
  expose e kept
  use strict arg e
  kept = .false
::method keepCompared
  expose e kept
  use strict arg side, text
  e~text = text; e~take = "TEXT"; kept = .true
  return ""

/* ---- what to compare ---- */
::class OodCompareWhatDlg public subclass UserDialog
::attribute names get                     -- left, right, base
::method init
  expose names
  use strict arg left = "", right = "", base = ""
  names = .array~of(left, right, base)
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  self~create(40, 40, 320, 108, .OodUi~text("cmp.whatTitle"), "CENTER")
::method defineDialog
  y = 8
  do c over .array~of("100 left", "101 right", "102 base")
    self~createStaticText(-1, 6, y + 2, 50, 10, "", .OodUi~text("cmp.what."c~word(2)))
    self~createEdit(c~word(1), 58, y, 196, 12, "AUTOSCROLLH")
    self~createPushButton(c~word(1) + 10, 258, y - 1, 56, 14, "", .OodUi~text("cmp.browse"), "onBrowse")
    y += 17
  end
  self~createStaticText(190, 6, 60, 308, 22, "", .OodUi~text("cmp.what.hint"))
  self~createPushButton(IDOK, 192, 88, 58, 14, "DEFAULT", .OodUi~text("cmp.compare"))
  self~createPushButton(IDCANCEL, 256, 88, 58, 14, "", .OodUi~text("btn.cancel"))
::method initDialog
  expose names
  do i = 1 to 3; self~newEdit(99 + i)~setText(names[i]); end
::method onBrowse unguarded
  use arg wParam
  id = wParam // 65536
  f = fileNameDialog("", self~hwnd, .OodUi~text("cmp.allFiles")~changeStr("|", "0"x), "LOAD")
  if f \== "" & f \== 0 then self~newEdit(id - 10)~setText(f)
  return 0
::method ok unguarded
  expose names
  do i = 1 to 3; names[i] = self~newEdit(99 + i)~getText~strip; end
  why = oodCompareWhy(names[1], names[2], names[3])
  if why \== "" then do; self~newStatic(190)~setText(why); return 0; end
  return self~ok:super

/* ---- opening them ---- */
::routine oodCompareWhy public            -- "" when the names can be compared, else what is wrong
  use strict arg left, right, base = ""
  do n over .array~of(left, right, base)
    if n == "" then iterate
    if \SysFileExists(n) then return .OodUi~text("cmp.notThere", n)
  end
  if left == "" | right == "" then return .OodUi~text("cmp.two")
  a = .File~new(left)~isDirectory; b = .File~new(right)~isDirectory
  if a \= b then return .OodUi~text("cmp.fileFolder")
  if base \== "" then if .File~new(base)~isDirectory \= a then return .OodUi~text("cmp.noBase")
  return ""
::routine oodCompareNames public          -- files, folders, or two files with their base (the result goes to into, or to left)
  use strict arg left, right, base = "", options = .nil, into = (left)
  why = oodCompareWhy(left, right, base)
  if why \== "" then return why
  signal on syntax name refused
  if base \== "" & .File~new(left)~isDirectory then do
    if into == left then into = ""
    .OodFolderMergeDlg~new(base, left, right, into, options)~execute("SHOWTOP")
  end
  else if base \== "" then do
    target = .OodCompareFile~new(left)
    if into \== left then target~path = into
    target~name = into
    if oodIsTable(left) & oodIsTable(right) & oodIsTable(base) then do   -- (v0.109) cell by cell, if a key says the rows apart
      m = .OodTableMerge3~new(.OodCompareFile~new(base)~text, target~text, .OodCompareFile~new(right)~text)
      if m~refuses == "" then do
        d = .OodTableMergeDlg~new(m, into, target)
        d~execute("SHOWTOP")
        if \d~asText then return ""
      end
    end
    .OodMergeDlg~new(.OodCompareFile~new(base), .OodCompareFile~new(left), .OodCompareFile~new(right), target)~execute("SHOWTOP")
  end
  else if .File~new(left)~isDirectory then .OodFolderCompareDlg~new(left, right, options)~execute("SHOWTOP")
  else call oodCompareFiles left, right, options
  return ""
refused:
  c = condition("O")
  if c~additional \== .nil then if c~additional~items > 0 then return c~additional[1]
  return c~message
::routine oodCompareFiles public
  use strict arg left, right, options = .nil
  a = .OodCompareFile~new(left); b = .OodCompareFile~new(right)
  if oodIsTable(left) & oodIsTable(right) then do   -- (v0.107) cell by cell, unless the person wants the text
    d = .OodTableCompareDlg~new(left, a~text, right, b~text, a, b)
    d~execute("SHOWTOP")
    if \d~asText then return
    a = .OodCompareFile~new(left); b = .OodCompareFile~new(right)   -- (v0.108) what has been saved there
  end
  call oodCompareContent a, b, options
::routine oodCompareContent public        -- (v0.108) two sides as what they hold: archives and documents, bytes, or texts
  use strict arg a, b, options = .nil
  why = ""; l = a~name; r = b~name
  if oodHolds(a~text) & oodHolds(b~text) then do
    two = archives(a~text, b~text)
    if two~isA(.array) then do
      m = .nil; f = .nil                  -- (v0.110: two zip files on the disk can be changed)
      if a~isA(.OodCompareFile) & b~isA(.OodCompareFile) then if two[1]~kind == "ZIP" & two[2]~kind == "ZIP" then do; m = .OodArchiveMerge~new(a~text, b~text); f = .array~of(a, b); end
      d = .OodArchiveCompareDlg~new(l, two[1], r, two[2], options, m, f)
      d~execute("SHOWTOP")
      if \d~asBytes then return
      if f \== .nil then do; a = .OodCompareFile~new(a~path); b = .OodCompareFile~new(b~path); end   -- (what has been saved there)
    end
    else l = l "(" || .OodUi~text("ar.notRead", two~translate("  ", "/\")) || ")"   -- (a slash would end the title's name)
  end
  if oodIsBinary(a~text) | oodIsBinary(b~text) then call oodCompareBytes l, .OodBytes~new(a~text), r, .OodBytes~new(b~text)
  else call oodCompareSides a, b, options
::routine archives                        -- two OodArchive, or why not
  use strict arg x, y
  signal on syntax
  return .array~of(oodHolder(x), oodHolder(y))
syntax:
  c = condition("O"); t = c~message; if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  return t~string
::routine oodCompareBytes public          -- (v0.106) their dumps, lined up (OodByteDiff.cls), the offsets left out
  use strict arg left, a, right, b
  o = .OodCompareOptions~new
  o~columns = "11-58"
  two = oodByteSides(a, b)
  call oodCompareSides .OodCompareSide~new(left, two[1], , "plain"), .OodCompareSide~new(right, two[2], , "plain"), o
::routine oodCompareSides public
  use strict arg a, b, options = .nil
  if options == .nil then do
    options = .OodCompareOptions~new
    options~asCode = .OodCompareDlg~asCodeLast
  end
  .OodCompareDlg~new(a, b, options)~execute("SHOWTOP")

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodCompareParts.cls"
::requires "OodBytes.cls"
::requires "OodTextSet.cls"
::requires "OodByteDiff.cls"
::requires "OodFolderMerge.cls"
::requires "OodTableCompareDlg.cls"
::requires "OodArchive.cls"
::requires "OodArchiveMerge.cls"
::requires "OodPdf.cls"
::requires "OodLanguages.cls"
::requires "OodSplitter.cls"
::requires "OodSurfaceDlg.cls"
::requires "OodRichEditDlg.cls"
::requires "OodCompareView.cls"
