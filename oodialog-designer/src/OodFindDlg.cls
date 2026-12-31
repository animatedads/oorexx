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

/* OodFindDlg.cls -- the windows of finding:
     OodFindDlg       find and replace in the project or a folder
     OodHitsDlg       a list of places to go to: definitions, uses, every name
     OodFileEditDlg   any text file, in the editor
   What was asked and found last is an OodFindState, kept by who opened them.
   Design: docs/FINDING.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

::class OodFindState public
::attribute options                       -- OodSearchOptions
::attribute where                         -- "" (everywhere) CODE COMMENTS STRINGS NAMES: oodLooksIn
::attribute inFolder                      -- .false: the project
::attribute folder
::attribute masks
::attribute deep
::attribute finder                        -- the last OodFindFiles, or .nil
::attribute at                            -- the hit gone to last: its number; 0
::attribute changed                       -- something has been replaced since it was .false
::method init
  expose options where inFolder folder masks deep finder at changed
  use strict arg folder = ""
  options = .OodSearchOptions~new
  where = "ALL"; inFolder = .false; masks = "*.rex *.cls"; deep = .true
  finder = .nil; at = 0; changed = .false
::method step                             -- the hit so many on from the last, round the ends; .nil: there is none
  expose finder at
  use strict arg by
  if finder == .nil then return .nil
  n = finder~hits~items
  if n = 0 then return .nil
  at = (at + by - 1) // n + 1
  if at < 1 then at += n
  return finder~hits[at]

::class OodFindDlg public subclass UserDialog
::attribute goto get                      -- the hit the person wants to go to, or .nil
::constant mostRows 1000
::method init
  expose state project goto
  use strict arg state, project = .nil
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  goto = .nil
  self~create(20, 20, 460, 270, .OodUi~text("find.title"), "CENTER THICKFRAME")
::method defineDialog
  expose project
  self~createStaticText(-1, 6, 8, 50, 10, "", .OodUi~text("find.find"))
  self~createEdit(100, 58, 6, 250, 12, "AUTOSCROLLH")
  self~createStaticText(-1, 6, 24, 50, 10, "", .OodUi~text("find.replace"))
  self~createEdit(101, 58, 22, 250, 12, "AUTOSCROLLH")
  self~createCheckBox(110, 58, 38, 78, 11, "", .OodUi~text("find.case"))
  self~createCheckBox(111, 138, 38, 78, 11, "", .OodUi~text("find.word"))
  self~createCheckBox(112, 218, 38, 92, 11, "", .OodUi~text("find.regex"))
  self~createCheckBox(114, 58, 51, 78, 11, "", .OodUi~text("find.asCode"))
  self~createComboBox(113, 138, 50, 118, 70, "LIST VSCROLL")
  style = "GROUP"; if project == .nil then style = "GROUP DISABLED"
  self~createRadioButton(120, 6, 66, 90, 11, style, .OodUi~text("find.inProject"))
  self~createRadioButton(121, 100, 66, 54, 11, "", .OodUi~text("find.inFolder"))
  self~createEdit(122, 156, 65, 152, 12, "AUTOSCROLLH GROUP")
  self~createStaticText(-1, 58, 83, 96, 10, "", .OodUi~text("find.masks"))
  self~createEdit(123, 156, 81, 90, 12, "AUTOSCROLLH")
  self~createCheckBox(124, 252, 82, 60, 11, "", .OodUi~text("find.deep"))
  self~createPushButton(130, 318, 5, 66, 14, "DEFAULT", .OodUi~text("find.go"), "onFind")
  self~createPushButton(131, 318, 22, 66, 14, "", .OodUi~text("find.stop"), "onStop")
  self~createPushButton(132, 388, 5, 66, 14, "", .OodUi~text("find.goThere"), "onGoThere")
  self~createPushButton(133, 388, 22, 66, 14, "", .OodUi~text("find.see"), "onSee")
  self~createPushButton(134, 318, 45, 66, 14, "", .OodUi~text("find.replaceOne"), "onReplaceOne")
  self~createPushButton(135, 388, 45, 66, 14, "", .OodUi~text("find.replaceAll"), "onReplaceAll")
  self~createPushButton(136, 318, 62, 66, 14, "", .OodUi~text("find.undo"), "onUndo")
  self~createPushButton(IDCANCEL, 388, 62, 66, 14, "", .OodUi~text("btn.close"))
  self~createListView(140, 6, 98, 448, 152, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 6, 254, 448, 11, "", "")
::method initDialog
  expose state project stop
  stop = .false
  o = state~options
  self~newEdit(100)~setText(o~pattern); self~newEdit(101)~setText(o~replacement)
  if o~matchCase then self~newCheckBox(110)~check
  if o~wholeWord then self~newCheckBox(111)~check
  if o~regex then self~newCheckBox(112)~check
  if o~asCode then self~newCheckBox(114)~check
  cb = self~newComboBox(113)
  do w over self~wheres; cb~add(.OodUi~text("find.where."w)); end
  cb~selectIndex(max(1, self~wheres~index(state~where)))
  if state~deep then self~newCheckBox(124)~check
  if state~inFolder | project == .nil then self~newRadioButton(121)~check
  else self~newRadioButton(120)~check
  self~newEdit(122)~setText(state~folder); self~newEdit(123)~setText(state~masks)
  lv = self~newListView(140)
  lv~insertColumn(0, .OodUi~text("find.col.place"), 130)
  lv~insertColumn(1, .OodUi~text("find.col.line"), 34)
  lv~insertColumn(2, .OodUi~text("find.col.text"), 270)
  self~connectListViewEvent(140, "ACTIVATE", "onGoThere")
  if state~finder \== .nil then self~fill
  self~buttons
  self~newEdit(100)~assignFocus
  self~newEdit(100)~select(1, 0)
::method wheres unguarded private
  return .array~of("ALL", "CODE", "NAMES", "STRINGS", "COMMENTS")
::method note unguarded private
  use strict arg text
  self~newStatic(190)~setText(text)
::method buttons unguarded private
  expose state
  some = .false; back = .false
  if state~finder \== .nil then do; some = state~finder~hits~items > 0; back = state~finder~canUndo; end
  do id over .array~of(132, 133, 134, 135); call able self~newPushButton(id), some; end
  call able self~newPushButton(136), back
  call able self~newPushButton(131), .false
::method take unguarded private           -- what the fields say, into the state
  expose state
  o = state~options
  o~pattern = self~newEdit(100)~getText; o~replacement = self~newEdit(101)~getText
  o~matchCase = self~newCheckBox(110)~checked; o~wholeWord = self~newCheckBox(111)~checked
  o~regex = self~newCheckBox(112)~checked
  o~asCode = self~newCheckBox(114)~checked
  i = self~newComboBox(113)~selectedIndex
  state~where = "ALL"
  if i > 0 then state~where = self~wheres[i]
  state~deep = self~newCheckBox(124)~checked
  state~inFolder = self~newRadioButton(121)~checked
  state~folder = self~newEdit(122)~getText~strip; state~masks = self~newEdit(123)~getText~strip
::method onFind unguarded
  expose state project stop
  self~take
  stop = .false
  signal on syntax name refused
  self~note(.OodUi~text("find.looking"))
  if state~inFolder then do
    if state~folder == "" then do; self~note(.OodUi~text("find.noFolder")); return 0; end
    places = oodFolderPlaces(state~folder, state~masks, state~deep)
    if project \== .nil then if project~hasMethod("LIVEPLACES") then places = project~livePlaces(places)   -- (an editor window: what is open there, as it is now)
  end
  else if project~hasMethod("SEARCHPLACES") then places = project~searchPlaces
  else places = oodProjectPlaces(project)
  call able self~newPushButton(131), .true
  state~finder = .OodFindFiles~new(places, state~options~copy, state~where, self)
  state~at = 0
  self~fill
  self~buttons
  return 0
refused:
  self~note(refusalOf(condition("O")))
  self~buttons
  return 0
::method onStop unguarded
  expose stop
  stop = .true
  return 0
::method findProgress unguarded
  expose stop
  use arg n, of, label
  if n // 25 = 0 then self~note(.OodUi~text("find.progress", n, of, label))
  return \stop
::method fill unguarded private
  expose state
  f = state~finder
  lv = self~newListView(140)
  lv~deleteAll
  do i = 1 to min(f~hits~items, self~mostRows)
    h = f~hits[i]
    lv~addRow(, , h~place~label, h~line, h~lineText~strip~left(min(200, h~lineText~strip~length)))
  end
  c = f~count
  t = .OodUi~text("find.found", c[1], c[2])
  if f~stopped then t = t .OodUi~text("find.stopped")
  if c[1] > self~mostRows then t = t .OodUi~text("find.firstRows", self~mostRows)
  if f~skipped~items > 0 then t = t .OodUi~text("find.skipped", f~skipped~items)
  self~note(t)
  if c[1] > 0 then do
    k = min(max(1, state~at), min(c[1], self~mostRows))
    lv~select(k - 1); lv~focus(k - 1); lv~ensureVisible(k - 1)
  end
::method chosen unguarded private         -- the hit of the chosen row, or .nil
  expose state row
  row = self~newListView(140)~selected
  if \row~dataType("W") | state~finder == .nil then return .nil
  if row < 0 | row >= state~finder~hits~items then return .nil
  return state~finder~hits[row + 1]
::method onGoThere unguarded
  expose state goto row
  h = self~chosen
  if h == .nil then return 0
  goto = h
  state~at = row + 1
  return self~ok
::method onSee unguarded                  -- the chosen hit's text, as it is and as it would be
  expose state
  h = self~chosen
  if h == .nil then return 0
  state~finder~options~replacement = self~newEdit(101)~getText
  some = .array~new
  do x over state~finder~hits; if x~place == h~place then some~append(x); end
  new = state~finder~changed(h~place, some)
  if new == .nil then do; self~note(.OodUi~text("find.hasChanged", h~place~label)); return 0; end
  lang = ""; if h~place~isRexx then lang = "rexx"
  call oodCompareSides .OodCompareSide~new(h~place~label, h~place~text, , lang), .OodCompareSide~new(.OodUi~text("find.after"), new, , lang)
  return 0
::method onReplaceOne unguarded
  expose state row
  h = self~chosen
  if h == .nil then return 0
  state~at = row + 1
  self~doReplace(.array~of(h))
  return 0
::method onReplaceAll unguarded
  expose state
  c = state~finder~count
  if askDialog(.OodUi~text("find.askAll", c[1], c[2], self~newEdit(101)~getText)) \= 1 then return 0
  self~doReplace(state~finder~hits)
  return 0
::method doReplace unguarded private
  expose state
  use strict arg some
  f = state~finder
  f~options~replacement = self~newEdit(101)~getText
  state~options~replacement = f~options~replacement
  r = f~replace(some~copy)
  state~changed = .true
  -- one replaced: the places of the others in its text have moved, so it is searched again
  if f~hits~items > 0 then do
    keep = f
    n = .OodFindFiles~new(f~places, f~options, state~where)
    n~takeUndo(keep)
    state~finder = n
    if some~items = 1 then do i = 1 to n~hits~items   -- what was put there fits the pattern too: on to the next one
      h = n~hits[i]
      if h~place \== some[1]~place then iterate
      if h~start = some[1]~start then do; state~at = i // n~hits~items + 1; leave; end
    end
  end
  self~fill
  self~buttons
  t = .OodUi~text("find.replaced", r[1], r[2])
  if r[3]~items > 0 then t = t .OodUi~text("find.not", r[3]~items, r[3][1])
  self~note(t)
::method onUndo unguarded
  expose state
  r = state~finder~undoReplace
  state~changed = .true
  t = .OodUi~text("find.undone", r[1])
  if r[2]~items > 0 then t = t .OodUi~text("find.not", r[2]~items, r[2][1])
  old = state~finder
  state~finder = .OodFindFiles~new(old~places, old~options, state~where)
  self~fill
  self~buttons
  self~note(t)
  return 0
::routine able
  use strict arg control, on
  if on then control~enable
  else control~disable
::routine refusalOf
  use strict arg c
  if c~additional \== .nil then if c~additional~items > 0 then return c~additional[1]
  return c~message

/* ---- a list of places; typing narrows it ---- */
::class OodHitsDlg public subclass UserDialog
::attribute goto get
::method init
  expose title hits heads goto
  use strict arg title, hits, heads = .nil  -- heads: what each row says first (else: the hit's kind)
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection                     -- (else execute's setData, after initDialog, empties what it filled: t50_dialogs)
  goto = .nil
  self~create(30, 30, 420, 230, title, "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(-1, 6, 8, 40, 10, "", .OodUi~text("find.narrow"))
  self~createEdit(100, 48, 6, 200, 12, "AUTOSCROLLH")
  self~createListView(140, 6, 24, 408, 168, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 6, 196, 408, 11, "", "")
  self~createPushButton(IDOK, 290, 211, 60, 14, "DEFAULT", .OodUi~text("find.goThere"))
  self~createPushButton(IDCANCEL, 354, 211, 60, 14, "", .OodUi~text("btn.close"))
::method initDialog
  lv = self~newListView(140)
  lv~insertColumn(0, .OodUi~text("find.col.what"), 120)
  lv~insertColumn(1, .OodUi~text("find.col.place"), 100)
  lv~insertColumn(2, .OodUi~text("find.col.line"), 30)
  lv~insertColumn(3, .OodUi~text("find.col.text"), 145)
  self~connectListViewEvent(140, "ACTIVATE", "ok")
  self~connectEditEvent(100, "CHANGE", "onNarrow")
  self~fill
  self~newEdit(100)~assignFocus
::method onNarrow unguarded
  self~fill
  return 0
::method fill unguarded private
  expose hits heads shown
  want = self~newEdit(100)~getText~strip
  lv = self~newListView(140)
  lv~deleteAll
  shown = .array~new
  do i = 1 to hits~items
    h = hits[i]
    if heads == .nil then head = .OodUi~text("find.is."h~what~changeStr(" ", ""))
    else head = heads[i]
    if want \== "" then if \head~caselessContains(want) & \h~place~label~caselessContains(want) & \h~lineText~caselessContains(want) then iterate
    shown~append(h)
    if shown~items <= 500 then lv~addRow(, , head, h~place~label, h~line, h~lineText~strip~left(min(160, h~lineText~strip~length)))
  end
  t = .OodUi~text("find.shown", shown~items, hits~items)
  if shown~items > 500 then t = t .OodUi~text("find.firstRows", 500)
  self~newStatic(190)~setText(t)
  if shown~items > 0 then do; lv~select(0); lv~focus(0); end
::method ok unguarded
  expose shown goto
  i = self~newListView(140)~selected
  if \i~dataType("W") then return 0
  if i < 0 | i >= shown~items then return 0
  goto = shown[i + 1]
  return self~ok:super

/* ---- a text file in the editor ---- */
::class OodFileEditDlg public subclass OodCompareWindow
::attribute saved get                     -- it was written
::method init
  expose side line column length saved
  use strict arg path, line = 1, column = 1, length = 0
  forward class (super) arguments (.array~new) continue
  side = .OodCompareFile~new(path)
  saved = .false
  self~create(20, 20, 440, 280, path, "CENTER THICKFRAME")
::method defineDialog
  self~defineRichEdit(200, 201, 4, 4, 432, 240, "file", 202, 203)
  self~createStaticText(190, 4, 250, 300, 11, "", "")
  self~createPushButton(230, 314, 262, 58, 14, "", .OodUi~text("cmp.save"), "onSave")
  self~createPushButton(IDCANCEL, 378, 262, 58, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose side line column length ed
  ed = self~richEdit(200, 201, 202, 203)
  .OodLanguages~use(ed, side~lang)
  ed~setText(side~text)
  ed~showFolds = .true
  ed~listener = self
  sp = .OodSplitter~new(self~editorPane("file", ed, 200, 202, 203))
  sp~margins = "2 2 2 52"
  self~attachSplitter(sp)
  self~connectResize("onSize")
  self~onSize
  a = ed~buffer~offsetOf(min(max(1, line), ed~buffer~lineCount), max(1, column))
  ed~select(a, a + length)
  ed~after
  ed~view~scrollBy(max(1, line - ed~view~rows % 3) - ed~view~topRow, 0)
  ed~proxy~focus
::method onSize unguarded
  r = self~clientRect
  self~newStatic(190)~moveTo(6, r~bottom - 46); self~newStatic(190)~resizeTo(max(10, r~right - 12), 16)
  x = r~right - 6
  do id over .array~of(IDCANCEL, 230)
    c = self~newPushButton(id); s = c~getRealSize
    x -= s~width
    c~moveTo(x, r~bottom - 28)
    x -= 6
  end
  return 0
::method isChanged unguarded private
  expose side ed
  return ed~text \== side~text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
::method editorNote unguarded
  expose side
  use arg e, what
  if what \== "TEXT" then return
  t = side~name
  if self~isChanged then t = "*" t
  self~setTitle(t)
::method onSave unguarded
  self~keep
  return 0
::method keep unguarded private
  expose side ed saved
  why = side~keepCompared(side, ed~text)
  if why \== "" then do; self~say2(why); return .false; end
  side~text = ed~text
  saved = .true
  self~setTitle(side~name)
  self~say2(.OodUi~text("cmp.saved", side~name))
  return .true
::method closing unguarded
  if self~isChanged then if askDialog(.OodUi~text("cmp.askSave")) = 1 then if \self~keep then return 0
  return self~cancelNow2

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodCompareDlg.cls"
::requires "OodFindFiles.cls"
