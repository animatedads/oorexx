/* t41: up-down acceleration (getAcceleration, setAcceleration), which answered nothing until
   v0.36.0; found by the deeper probe in upstream's upDown.rex.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-10. */
dlg = .Spin~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Spin subclass UserDialog
::method init
  forward class (super) continue
  self~create(20, 20, 160, 80, "Acceleration")
::method defineDialog
  self~createEdit(10, 10, 10, 60, 14, "NUMBER")
  self~createUpDown(11, 0, 0, 12, 14, "AUTOBUDDY SETBUDDYINT RIGHT ARROWKEYS")
  self~createPushButton(20, 90, 10, 60, 14, , "Threes", onThrees)
  self~createStaticText(30, 10, 35, 100, 10, , "")
  self~createPushButton(IDCANCEL, 100, 60, 50, 14, , "Close")
::method initDialog
  ud = self~newUpDown(11)
  ud~setRange(0, 1000)
  ud~setPosition(0)
  a = ud~getAcceleration
  say "default" a~items":" a[1]~seconds a[1]~increment"," a[2]~seconds a[2]~increment"," a[3]~seconds a[3]~increment
  self~newStatic(30)~setText("set")
::method onThrees unguarded
  ud = self~newUpDown(11)
  say "position over 5" (ud~getPosition > 5)
  d = .directory~new
  d~seconds = 0
  d~increment = 3
  say "setAcceleration" ud~setAcceleration(.array~of(d))
  a = ud~getAcceleration
  say "now" a~items":" a[1]~seconds a[1]~increment "a copy" (a[1] \== d)
  self~newStatic(30)~setText("threes")
