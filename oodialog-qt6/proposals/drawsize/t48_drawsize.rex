/* t48: an owner-drawn button sized again by the program (resizeTo) is drawn again, as
   Windows sends WM_DRAWITEM after the control is invalidated.  REQ-00010393 point 2 (the
   Designer chat): the draw method was asked only when the dialog was shown.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-12. */
dlg = .Owner~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Owner subclass UserDialog
::attribute last
::method init
  forward class (super) continue
  self~last = ""
  self~create(20, 20, 200, 120, "Drawn again")
::method defineDialog
  self~createPushButton(10, 10, 10, 60, 20, "OWNER")
  self~createPushButton(20, 130, 10, 60, 14, , "Grow", onGrow)
  self~createPushButton(21, 130, 30, 60, 14, , "Move", onMove)
  self~createPushButton(IDCANCEL, 130, 95, 60, 14, , "Close")
  self~connectDraw(10, "drawIt", .true)
::method drawIt unguarded
  use arg id, lp, drawObj, itemID, flags, dc, r, itemData
  size = (r~right - r~left) (r~bottom - r~top)
  if self~last == "" then say "drawn when shown"
  else if size \== self~last then say "drawn at" size
  self~last = size
  return .true
::method onGrow unguarded
  self~newPushButton(10)~resizeTo(.Size~new(200, 60))
::method onMove unguarded            -- a move alone changes nothing drawn: no new size is said
  self~newPushButton(10)~moveTo(.Point~new(30, 120))
