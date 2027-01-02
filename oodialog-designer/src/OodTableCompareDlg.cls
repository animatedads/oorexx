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

/* OodTableCompareDlg.cls -- two tables cell by cell, in a window (OodTableCompare.cls).
     d = .OodTableCompareDlg~new(name1, text1, name2, text2);  d~execute("SHOWTOP")
     d~asText                               -- .true: the person wants the two texts side by side
   (v0.108) With file1 and file2, two OodCompareFile, as fifth and sixth argument, what differs can
   be taken over from one to the other (OodTableMerge.cls), and saved.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class OodTableCompareDlg public subclass UserDialog
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant MOST 3000                      -- rows of the list
::attribute asText get
::method init
  expose nameA nameB merge asText files shown
  use strict arg nameA, textA, nameB, textB, fileA = .nil, fileB = .nil
  merge = .OodTableMerge~new(textA, textB); asText = .false; files = .array~of(fileA, fileB); shown = .array~new
  if fileA == .nil | fileB == .nil then files = .nil
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(20, 20, 480, 262, .OodUi~text("tb.title", filespec("name", nameA), filespec("name", nameB)), "CENTER THICKFRAME")
::method defineDialog
  expose files
  self~createStaticText(101, 4, 5, 472, 10, "", "")
  self~createStaticText(-1, 4, 21, 72, 10, "", .OodUi~text("tb.keyIs"))
  self~createComboBox(102, 78, 19, 120, 120, "LIST VSCROLL")
  self~createCheckBox(103, 206, 20, 84, 11, "", .OodUi~text("tb.numbers"))
  self~createCheckBox(104, 292, 20, 84, 11, "", .OodUi~text("tb.case"))
  self~createCheckBox(105, 378, 20, 98, 11, "", .OodUi~text("tb.blanks"))
  self~createListView(100, 4, 36, 472, 186, "REPORT SHOWSELALWAYS")
  self~createStaticText(190, 4, 226, 472, 10, "", "")
  if files \== .nil then do
    self~createPushButton(107, 4, 242, 74, 14, "", .OodUi~text("tb.toRight"), "onToRight")
    self~createPushButton(108, 82, 242, 74, 14, "", .OodUi~text("tb.toLeft"), "onToLeft")
    self~createPushButton(109, 160, 242, 58, 14, "", .OodUi~text("tb.undo"), "onUndo")
    self~createPushButton(110, 222, 242, 58, 14, "", .OodUi~text("cmp.save"), "onSave")
    self~createPushButton(111, 284, 242, 54, 14, "", .OodUi~text("tb.all"), "onAll")
  end
  self~createPushButton(106, 342, 242, 70, 14, "", .OodUi~text("tb.asText"), "onAsText")
  self~createPushButton(IDCANCEL, 416, 242, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose merge choices
  lv = self~newListView(100)
  lv~insertColumn(0, .OodUi~text("tb.col.row"), 110)
  lv~insertColumn(1, .OodUi~text("tb.col.column"), 90)
  lv~insertColumn(2, .OodUi~text("cmp.col.left"), 125)
  lv~insertColumn(3, .OodUi~text("cmp.col.right"), 125)
  c = merge~comparison
  guessed = c~keys~makeString("L", ", "); if guessed == "" then guessed = "-"
  choices = .array~of("guess", "order")
  cb = self~newComboBox(102)
  cb~add(.OodUi~text("tb.guess", guessed)); cb~add(.OodUi~text("tb.inOrder"))
  do v over c~columns; choices~append("k" || v[1]); cb~add(v[1]); end
  cb~selectIndex(1)
  self~connectComboBoxEvent(102, "SELCHANGE", "onOption")
  do id over .array~of(103, 104, 105); self~connectButtonEvent(id, "CLICKED", "onOption"); end
  self~show2
::method onOption unguarded
  expose merge choices
  options = .OodTableOptions~new
  options~numbers = self~newCheckBox(103)~checked; options~ignoreCase = self~newCheckBox(104)~checked
  options~ignoreBlanks = self~newCheckBox(105)~checked
  k = choices[max(1, self~newComboBox(102)~selectedIndex)]
  if k == "order" then options~inOrder = .true
  else if k \== "guess" then options~keys = .array~of(k~substr(2))
  merge~options = options
  self~show2
  return 0
::method show2 unguarded private           -- at: the line that is chosen then; said: put before the state
  expose merge shown files nameA nameB
  use strict arg at = 1, said = ""
  c = merge~comparison
  lv = self~newListView(100)
  lv~deleteAll
  shown = .array~new; more = 0            -- (what a line stands for, as OodTableMerge~take wants it)
  do x over c~leftColumns; shown~append(x); lv~addRow(, , "", x, .OodUi~text("tb.only.LEFT"), ""); end
  do x over c~rightColumns; shown~append(x); lv~addRow(, , "", x, "", .OodUi~text("tb.only.RIGHT")); end
  do r over c~rows
    if shown~items >= self~MOST then do; more += 1; iterate; end
    if r~kind == "CHANGED" then do i = 1 to r~cells~items
      x = r~cells[i]; shown~append(.array~of(r, i)); lv~addRow(, , r~key, x[1], short(x[2]), short(x[3]))
    end
    else do
      shown~append(r)
      if r~kind == "LEFT" then lv~addRow(, , r~key, "", .OodUi~text("tb.only.LEFT"), "")
      else lv~addRow(, , r~key, "", "", .OodUi~text("tb.only.RIGHT"))
    end
  end
  if shown~items > 0 then do; at = max(1, min(at, shown~items)) - 1; lv~select(at); lv~focus(at); lv~ensureVisible(at); end
  t = said c~state; if more > 0 then t = t .OodUi~text("tb.more", more)
  if files \== .nil & merge~refuses \== "" then t = t merge~refuses
  self~newStatic(190)~setText(t~strip)
  names = .array~of(nameA, nameB)
  do i = 1 to 2; if merge~isChanged(i) then names[i] = "*" names[i]; end
  self~newStatic(101)~setText(names[1] "  |  " names[2])
  if files == .nil then return
  do b over .array~of(.array~of(107, shown~items > 0 & merge~refuses == ""), .array~of(108, shown~items > 0 & merge~refuses == ""), -
                      .array~of(109, merge~canUndo), .array~of(110, merge~isChanged(1) | merge~isChanged(2)))
    c = self~newPushButton(b[1]); if b[2] then c~enable; else c~disable
  end
::method onToRight unguarded
  return self~takes(2)
::method onToLeft unguarded
  return self~takes(1)
::method takes unguarded private          -- every line that is chosen
  expose merge shown
  use strict arg to
  lv = self~newListView(100); items = .array~new; first = 0; i = -1
  do while items~items < shown~items
    i = lv~nextSelected(i); if i < 0 then leave
    if first = 0 then first = i + 1
    items~append(shown[i + 1])
  end
  if items~items = 0 then do; self~newStatic(190)~setText(.OodUi~text("tb.nothing")); return 0; end
  self~show2(first, .OodUi~text("tb.taken", merge~take(items, to)))
  lv~assignFocus
  return 0
::method onAll unguarded
  expose shown
  lv = self~newListView(100)
  do i = 0 to shown~items - 1; lv~select(i); end
  lv~assignFocus
  return 0
::method onUndo unguarded
  expose merge
  if merge~undo then self~show2(1, .OodUi~text("tb.undone"))
  return 0
::method onSave unguarded
  self~keepAll
  return 0
::method keepAll unguarded private        -- .true: nothing is left to save
  expose merge files
  said = ""; all = .true
  do i = 1 to 2
    if \merge~isChanged(i) then iterate
    if files[i]~isChangedOutside then
      if askDialog(.OodUi~text("tb.outside", files[i]~name)) \= 1 then do; all = .false; iterate; end
    why = files[i]~keepExactly(merge~text(i))
    if why == "" then do; merge~saved(i); said = (said .OodUi~text("cmp.saved", files[i]~name))~strip; end
    else do; said = (said why)~strip; all = .false; end
  end
  self~show2(1, said)
  return all
::method onAsText unguarded
  expose asText
  if \self~leaves then return 0
  asText = .true
  return self~cancel:super
::method cancel unguarded
  if \self~leaves then return 0
  return self~cancel:super
::method leaves unguarded private         -- what is not saved is asked about first
  expose merge files
  if files == .nil then return .true
  if \merge~isChanged(1) & \merge~isChanged(2) then return .true
  if askDialog(.OodUi~text("cmp.askSave")) = 1 then return self~keepAll
  return .true

/* three tables (v0.109): what one side alone changed is decided, the rest the person decides */
::class OodTableMergeDlg public subclass UserDialog
::constant MOST 3000
::attribute asText get
::method init
  expose merge target name only shown asText saved
  use strict arg merge, name, target      -- target: an OodCompareFile, where the result goes
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  only = merge~count("CONFLICT") > 0; asText = .false; shown = .array~new; saved = .nil
  self~create(20, 20, 500, 262, .OodUi~text("tb.title3", filespec("name", name)), "CENTER THICKFRAME")
::method defineDialog
  self~createListView(100, 4, 5, 492, 212, "REPORT SHOWSELALWAYS")
  self~createStaticText(190, 4, 222, 492, 10, "", "")
  self~createPushButton(102, 4, 240, 78, 14, "", .OodUi~text("cmp.takeMine"), "onMine")
  self~createPushButton(103, 86, 240, 78, 14, "", .OodUi~text("cmp.takeTheirs"), "onTheirs")
  self~createPushButton(104, 168, 240, 74, 14, "", .OodUi~text("tb.everything"), "onOnly")
  self~createPushButton(105, 246, 240, 58, 14, "", .OodUi~text("cmp.save"), "onSave")
  self~createPushButton(106, 364, 240, 66, 14, "", .OodUi~text("tb.asText"), "onAsText")
  self~createPushButton(IDCANCEL, 434, 240, 62, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  lv = self~newListView(100)
  i = 0
  do c over .array~of("tb.col.row 76", "tb.col.column 76", "tb.col.base 92", "tb.col.mine 92", "tb.col.theirs 92", "tb.col.take 50")
    lv~insertColumn(i, .OodUi~text(c~word(1)), c~word(2)); i += 1
  end
  self~fill(1)
::method fill unguarded private
  expose merge only shown
  use strict arg at, said = ""
  lv = self~newListView(100); lv~deleteAll; shown = .array~new; more = 0
  do e over merge~entries
    if only & e~state \== "CONFLICT" then iterate
    if shown~items >= self~MOST then do; more += 1; iterate; end
    shown~append(e); v = .array~new
    do x over .array~of(e~base, e~mine, e~theirs)
      if x == .nil then v~append(.OodUi~text("tb.notThere"))
      else if e~key == "" | e~column == "" then v~append(.OodUi~text("tb.there"))
      else v~append(short(x))
    end
    lv~addRow(, , e~key, e~column, v[1], v[2], v[3], .OodUi~text("tb.take."e~take))
  end
  if shown~items > 0 then do; at = max(1, min(at, shown~items)) - 1; lv~select(at); lv~focus(at); lv~ensureVisible(at); end
  t = said .OodUi~text("tb.state3", merge~undecided~items, merge~count("MINE"), merge~count("THEIRS"), merge~count("CONFLICT"))
  if more > 0 then t = t .OodUi~text("tb.more", more)
  self~newStatic(190)~setText(t~strip)
  b = "tb.conflicts"; if only then b = "tb.everything"
  self~newPushButton(104)~setText(.OodUi~text(b))
::method onMine unguarded
  return self~takes("MINE")
::method onTheirs unguarded
  return self~takes("THEIRS")
::method takes unguarded private          -- the chosen lines; then on to the next that is not decided
  expose shown
  use strict arg what
  lv = self~newListView(100); i = -1; last = 0
  do shown~items
    i = lv~nextSelected(i); if i < 0 then leave
    shown[i + 1]~take = what; last = i + 1
  end
  if last = 0 then do; self~newStatic(190)~setText(.OodUi~text("tb.nothing")); return 0; end
  next = last; do k = 1 to shown~items; j = (last + k - 1) // shown~items + 1; if shown[j]~take == "" then do; next = j; leave; end; end
  self~fill(next)
  lv~assignFocus
  return 0
::method onOnly unguarded
  expose only
  only = \only
  self~fill(1)
  return 0
::method onSave unguarded
  self~keep
  return 0
::method keep unguarded private
  expose merge target saved
  n = merge~undecided~items
  if n > 0 then if askDialog(.OodUi~text("tb.askMine", n)) \= 1 then return .false
  if target~isChangedOutside then if askDialog(.OodUi~text("tb.outside", target~name)) \= 1 then return .false
  t = merge~text; why = target~keepExactly(t)
  if why \== "" then do; self~newStatic(190)~setText(why); return .false; end
  saved = t
  self~newStatic(190)~setText(.OodUi~text("cmp.saved", target~name))
  return .true
::method onAsText unguarded
  expose asText
  asText = .true
  return self~cancel:super
::method cancel unguarded
  expose merge saved
  if merge~text \== saved then if askDialog(.OodUi~text("cmp.askSave")) = 1 then if \self~keep then return 0
  return self~cancel:super

::routine short                           -- one line of a list
  use strict arg t
  t = t~changeStr("0a"x, " / ")
  if t~length > 200 then t = t~left(200)"..."
  return t

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodTableMerge.cls"
