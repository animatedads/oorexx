/* t62: v0.44.0: a resizable dialog's clientRect before it is shown; the step "exercise"; a dialog named by its title.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026-2027 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6), 2027-01-01. */
.MainDlg~new~execute("SHOWTOP")
say "t62 ended"
return 0
::requires "ooDialog.cls"
::class MainDlg subclass UserDialog
::method init
  forward class (super) continue
  self~noAutoDetection
  self~create(10, 10, 160, 90, "First window", "THICKFRAME")
::method defineDialog
  self~createEdit(100, 5, 5, 60, 12)
  self~createCheckBox(101, 5, 22, 60, 10, , "Tick")
  self~createComboBox(102, 5, 36, 60, 60, "LIST")
  self~createPushButton(103, 80, 5, 60, 14, , "Second", second)
  self~createStaticText(104, 5, 70, 60, 10, , "nothing yet")
  self~createPushButton(IDCANCEL, 80, 70, 60, 14, , "Close")
::method initDialog
  expose early
  r = self~clientRect; early = r~right r~bottom
  self~connectEditEvent(100, "CHANGE", typed)
  self~connectButtonEvent(101, "CLICKED", ticked)
  c = self~newComboBox(102); c~add("one"); c~add("two"); c~selectIndex(1)
  self~connectComboBoxEvent(102, "SELCHANGE", picked)
::method typed unguarded
  expose early
  r = self~clientRect
  say "the size before it was shown is its size:" (early == r~right r~bottom)
  say "typed" self~newEdit(100)~getText
::method ticked unguarded
  say "ticked" self~newCheckBox(101)~getCheckState
::method picked unguarded
  say "picked" self~newComboBox(102)~selected
::method second unguarded
  say "second opens"
  self~newStatic(104)~setText("second was opened")
  .SecondDlg~new~execute("SHOWTOP")
::class SecondDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 100, 50, "Second window")
::method defineDialog
  self~createPushButton(200, 5, 5, 60, 14, , "Ask", ask)
  self~createPushButton(IDCANCEL, 5, 28, 60, 14, , "Close")
::method ask unguarded
  say "asked"
  call messageDialog "Is it so?", self~hwnd, "A question", "YESNO"
  say "answered" result
