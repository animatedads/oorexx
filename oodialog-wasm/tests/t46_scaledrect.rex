/* t46: a dialog wider than the window is scaled down to fit it (v0.38.2).
   A control's clientRect is still in the dialog's own pixels, as the
   canvas it draws on is, and screen2client and client2screen undo each
   other through the scale.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .Wide~new
d~execute("SHOWTOP")
say "t46 ended"
::requires "ooDialog.cls"
::class Wide subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 700, 200, "Wider than the window")
::method defineDialog
  self~createPushButton(100, 10, 10, 400, 150, "OWNER", "")
  self~createStaticText(101, 420, 10, 270, 12, "", "")
  self~createPushButton(1, 650, 180, 40, 14, "DEFAULT", "Close")
::method initDialog
  self~connectDraw(100, "onDraw")
  self~start("measure")
::method onDraw unguarded
  return .true
::method measure unguarded
  call SysSleep 0.5
  b = self~newPushButton(100)
  r = b~clientRect
  p = .Point~new(30, 40)
  b~client2screen(p)
  b~screen2client(p)
  self~newStatic(101)~setText("rect" r~right r~bottom "back" p~x p~y)
