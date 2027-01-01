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

/* OodSpellDlg.cls -- the spelling of one text: each word that the dictionary has not, how
   often it is there, what it may have been; changed everywhere, left, or kept as a word
   of the person's own.
     d = .OodSpellDlg~new(text, language, kept)     -- text: an OodPlace (text, put); kept: an OodSpellKept
     d~execute("SHOWTOP");  d~changed;  d~goto      -- goto: .array~of(line, column, length) or .nil
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */

::class OodSpellDlg public subclass UserDialog
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute changed get
::attribute goto get
::method init
  expose text lang kept changed goto all ignored rows
  use strict arg text, lang, kept, folder = ""
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  changed = .false; goto = .nil; ignored = .set~new; rows = .array~new
  all = .OodDictionaries~all(folder)
  self~create(30, 30, 430, 250, .OodUi~text("sp.title", text~label), "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(-1, 6, 8, 56, 10, "", .OodUi~text("sp.dictionary"))
  self~createComboBox(103, 64, 6, 120, 90, "LIST VSCROLL")
  self~createListView(140, 6, 24, 268, 184, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(-1, 282, 24, 142, 10, "", .OodUi~text("sp.to"))
  self~createEdit(100, 282, 36, 142, 12, "AUTOSCROLLH")
  self~createListBox(141, 282, 54, 142, 112, "VSCROLL NOTIFY")
  self~createPushButton(150, 282, 172, 68, 14, "DEFAULT", .OodUi~text("sp.change"), "onChange")
  self~createPushButton(151, 356, 172, 68, 14, "", .OodUi~text("find.goThere"), "onGo")
  self~createPushButton(152, 282, 190, 68, 14, "", .OodUi~text("sp.leave"), "onLeave")
  self~createPushButton(153, 356, 190, 68, 14, "", .OodUi~text("sp.mine"), "onMine")
  self~createStaticText(190, 6, 213, 418, 11, "", "")
  self~createPushButton(IDCANCEL, 362, 230, 62, 14, "", .OodUi~text("btn.close"))
::method initDialog
  expose all kept
  lv = self~newListView(140)
  lv~insertColumn(0, .OodUi~text("sp.col.word"), 78)
  lv~insertColumn(1, .OodUi~text("sp.col.times"), 30)
  lv~insertColumn(2, .OodUi~text("find.col.line"), 28)
  lv~insertColumn(3, .OodUi~text("find.col.text"), 124)
  self~connectListViewEvent(140, "SELECTCHANGED", "onRow")
  self~connectListViewEvent(140, "ACTIVATE", "onGo")
  self~connectListBoxEvent(141, "SELCHANGE", "onSuggestion")
  self~connectListBoxEvent(141, "DBLCLK", "onChange")
  cb = self~newComboBox(103)
  do a over all; cb~add(a[1]); end
  at = 0
  do i = 1 to all~items; if all[i][1] == kept~dictionary then at = i; end
  if at = 0 then at = .OodDictionaries~likeliest(all)
  if at = 0 then do
    self~newStatic(190)~setText(.OodUi~text("sp.none"))
    do id over .array~of(150, 151, 152, 153); self~newPushButton(id)~disable; end
    return .true
  end
  cb~selectIndex(at)
  self~connectComboBoxEvent(103, "SELCHANGE", "onDictionary")
  self~read(at)
  return .true
::method onDictionary unguarded
  expose all kept
  i = self~newComboBox(103)~selectedIndex
  if i < 1 then return 0
  kept~dictionary = all[i][1]; kept~keep
  self~read(i)
  return 0
::method read unguarded private
  expose all speller kept
  use strict arg i
  self~newStatic(190)~setText(.OodUi~text("sp.reading", all[i][1]))
  signal on syntax name unread
  speller = oodSpellerOf(all[i][2])
  signal off syntax
  self~look(1)
  return
unread:
  self~newStatic(190)~setText(.OodUi~text("sp.unread", all[i][2]))
::method look unguarded private           -- the text, as it is now
  expose text lang speller kept ignored rows
  use strict arg at, said = ""
  known = .directory~new; byWord = .directory~new; rows = .array~new; n = 0
  mine = .set~new; do w over kept~words; mine~put(w); end
  do w over oodSpellWords(text~text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x), lang)
    n += 1; k = w~word
    if \known~hasIndex(k) then known[k] = speller~known(k) | mine~hasIndex(k) | mine~hasIndex(oodLower(k)) | ignored~hasIndex(k)
    if known[k] then iterate
    if \byWord~hasIndex(k) then do; byWord[k] = .array~new; rows~append(.array~of(k, byWord[k])); end
    byWord[k]~append(w)
  end
  lines = text~text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  lv = self~newListView(140); lv~deleteAll
  do r over rows
    l = lines[r[2][1]~line]~strip
    lv~addRow(, , r[1], r[2]~items, r[2][1]~line, l~left(min(160, l~length)))
  end
  t = .OodUi~text("sp.state", rows~items, n)
  if said \== "" then t = said t
  self~newStatic(190)~setText(t)
  at = min(at, rows~items)
  do id over .array~of(150, 151, 152, 153); if at > 0 then self~newPushButton(id)~enable; else self~newPushButton(id)~disable; end
  if at > 0 then do; lv~select(at - 1); lv~focus(at - 1); self~offer(at); end
  else do; self~newListBox(141)~deleteAll; self~newEdit(100)~setText(""); end
::method offer unguarded private          -- what a word may have been
  expose rows speller shown
  use strict arg i
  if i < 1 | i > rows~items then return
  w = rows[i][1]
  if var("SHOWN") then if shown == w then return
  shown = w
  lb = self~newListBox(141); lb~deleteAll
  s = speller~suggest(w, 10)
  do x over s; lb~add(x); end
  if s~items > 0 then self~newEdit(100)~setText(s[1]); else self~newEdit(100)~setText(w)
::method chosen unguarded private
  i = self~newListView(140)~selected
  if \i~dataType("W") then return 0
  return i + 1
::method onRow unguarded
  self~offer(self~chosen)
  return 0
::method onSuggestion unguarded
  lb = self~newListBox(141)
  if lb~selectedIndex > 0 then self~newEdit(100)~setText(lb~selected)
  return 0
::method onChange unguarded               -- everywhere it was found
  expose text rows changed shown
  i = self~chosen
  if i < 1 | i > rows~items then return 0
  new = self~newEdit(100)~getText; old = rows[i][1]
  if new == "" | new == old then return 0
  was = text~text
  now = oodSpellChanged(was, rows[i][2], new)
  if now == .nil then do; self~newStatic(190)~setText(.OodUi~text("sp.gone")); return 0; end
  why = text~put(now)
  if why~isA(.String) then if why \== "" & why \== 0 & why \== 1 then do; self~newStatic(190)~setText(why); return 0; end
  changed = .true; n = rows[i][2]~items; drop shown
  self~look(i, .OodUi~text("sp.changed", old, new, n))
  return 0
::method onLeave unguarded
  expose ignored rows shown
  i = self~chosen
  if i < 1 | i > rows~items then return 0
  ignored~put(rows[i][1]); drop shown
  self~look(i)
  return 0
::method onMine unguarded
  expose rows kept shown
  i = self~chosen
  if i < 1 | i > rows~items then return 0
  why = kept~add(rows[i][1]); drop shown
  self~look(i, why)
  return 0
::method onGo unguarded
  expose rows goto
  i = self~chosen
  if i < 1 | i > rows~items then return 0
  w = rows[i][2][1]
  goto = .array~of(w~line, w~column, w~word~length)
  return self~ok:super

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodSpell.cls"
