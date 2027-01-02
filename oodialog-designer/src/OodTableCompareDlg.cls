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
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class OodTableCompareDlg public subclass UserDialog
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant MOST 3000                      -- rows of the list
::attribute asText get
::method init
  expose nameA nameB a b asText options
  use strict arg nameA, textA, nameB, textB
  a = .OodTable~new(textA); b = .OodTable~new(textB); asText = .false; options = .OodTableOptions~new
  forward class (super) arguments (.array~new) continue
  self~noAutoDetection
  self~create(20, 20, 480, 262, .OodUi~text("tb.title", filespec("name", nameA), filespec("name", nameB)), "CENTER THICKFRAME")
::method defineDialog
  self~createStaticText(101, 4, 5, 472, 10, "", "")
  self~createStaticText(-1, 4, 21, 72, 10, "", .OodUi~text("tb.keyIs"))
  self~createComboBox(102, 78, 19, 120, 120, "LIST VSCROLL")
  self~createCheckBox(103, 206, 20, 84, 11, "", .OodUi~text("tb.numbers"))
  self~createCheckBox(104, 292, 20, 84, 11, "", .OodUi~text("tb.case"))
  self~createCheckBox(105, 378, 20, 98, 11, "", .OodUi~text("tb.blanks"))
  self~createListView(100, 4, 36, 472, 186, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createStaticText(190, 4, 226, 472, 10, "", "")
  self~createPushButton(106, 4, 242, 70, 14, "", .OodUi~text("tb.asText"), "onAsText")
  self~createPushButton(IDCANCEL, 416, 242, 60, 14, "DEFAULT", .OodUi~text("btn.close"))
::method initDialog
  expose nameA nameB a b choices options
  lv = self~newListView(100)
  lv~insertColumn(0, .OodUi~text("tb.col.row"), 110)
  lv~insertColumn(1, .OodUi~text("tb.col.column"), 90)
  lv~insertColumn(2, .OodUi~text("cmp.col.left"), 125)
  lv~insertColumn(3, .OodUi~text("cmp.col.right"), 125)
  self~newStatic(101)~setText(nameA "  |  " nameB)
  c = .OodTableCompare~new(a, b, options)
  guessed = c~keys~makeString("L", ", "); if guessed == "" then guessed = "-"
  choices = .array~of("guess", "order")
  cb = self~newComboBox(102)
  cb~add(.OodUi~text("tb.guess", guessed)); cb~add(.OodUi~text("tb.inOrder"))
  do v over c~columns; choices~append("k" || v[1]); cb~add(v[1]); end
  cb~selectIndex(1)
  self~connectComboBoxEvent(102, "SELCHANGE", "onOption")
  do id over .array~of(103, 104, 105); self~connectButtonEvent(id, "CLICKED", "onOption"); end
  self~show2(c)
::method onOption unguarded
  expose a b choices options
  options = .OodTableOptions~new
  options~numbers = self~newCheckBox(103)~checked; options~ignoreCase = self~newCheckBox(104)~checked
  options~ignoreBlanks = self~newCheckBox(105)~checked
  k = choices[max(1, self~newComboBox(102)~selectedIndex)]
  if k == "order" then options~inOrder = .true
  else if k \== "guess" then options~keys = .array~of(k~substr(2))
  self~show2(.OodTableCompare~new(a, b, options))
  return 0
::method show2 unguarded private
  use strict arg c
  lv = self~newListView(100)
  lv~deleteAll
  n = 0; more = 0
  do x over c~leftColumns; n += 1; lv~addRow(, , "", x, .OodUi~text("tb.only.LEFT"), ""); end
  do x over c~rightColumns; n += 1; lv~addRow(, , "", x, "", .OodUi~text("tb.only.RIGHT")); end
  do r over c~rows
    if n >= self~MOST then do; more += 1; iterate; end
    if r~kind == "CHANGED" then do x over r~cells; n += 1; lv~addRow(, , r~key, x[1], short(x[2]), short(x[3])); end
    else do
      n += 1
      if r~kind == "LEFT" then lv~addRow(, , r~key, "", .OodUi~text("tb.only.LEFT"), "")
      else lv~addRow(, , r~key, "", "", .OodUi~text("tb.only.RIGHT"))
    end
  end
  if n > 0 then do; lv~select(0); lv~focus(0); end
  t = c~state; if more > 0 then t = t .OodUi~text("tb.more", more)
  self~newStatic(190)~setText(t)
::method onAsText unguarded
  expose asText
  asText = .true
  return self~cancel

::routine short                           -- one line of a list
  use strict arg t
  t = t~changeStr("0a"x, " / ")
  if t~length > 200 then t = t~left(200)"..."
  return t

::requires "ooDialog.cls"
::requires "OodUi.cls"
::requires "OodTableCompare.cls"
