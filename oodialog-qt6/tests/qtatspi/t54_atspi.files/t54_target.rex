/* t54_target: the ooDialog program t54_atspi drives from outside over AT-SPI (v0.31.0).
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22. */
d = .TargetDlg~new
d~execute("SHOWTOP")
say "target: ended"
return 0
::requires "ooDialog.cls"
::class TargetDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 200, 70, "AT-SPI target")
::method defineDialog
  expose menuBar
  self~createStaticText(101, 5, 7, 40, 10, "", "Name:")
  self~createEdit(100, 50, 5, 145, 12, "AUTOSCROLLH")
  self~createCheckBox(102, 5, 25, 80, 12, "", "&Loud")
  self~createPushButton(110, 5, 45, 60, 14, "", "&Press me", "pressed")
  self~createPushButton(IDCANCEL, 135, 45, 60, 14, "", "Close")
  menuBar = .UserMenuBar~new(200)
  menuBar~addPopup(210, "&Tools")
  menuBar~addItem(211, "&Upper case", "CHECK")
  menuBar~addSeparator(212)
  menuBar~addItem(213, "&Say hello" || "09"x || "Ctrl+H", "END")
  menuBar~addPopup(220, "&Help", "END")
  menuBar~addItem(221, "&About", "END")
::method initDialog
  expose menuBar
  menuBar~attachTo(self)
  menuBar~connectCommandEvent(211, "upper", self)
  menuBar~connectCommandEvent(213, "hello", self)
::method pressed
  say "target: Press me, name [" || self~newEdit(100)~getText || "]" "loud" self~newCheckBox(102)~checked
::method upper
  expose menuBar
  e = self~newEdit(100)
  e~setText(e~getText~upper)
  menuBar~check(211)
  say "target: Upper case, name [" || e~getText || "]"
::method hello
  say "target: Say hello"
