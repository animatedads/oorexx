/* t56_lastmove.rex -- the last move of a quick drag reaches the program (v0.43.1).
   The page thins mouse moves to one in 30 ms.  A move it holds back must still arrive:
   when its 30 ms are up, and in any case before the button's release.  Until v0.43.1 it
   was dropped, so a program that places things in its MOUSEMOVE handler left them short
   of the release (found by the designer chat on WebKit, REQ-00014535).
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  24 Dec 2026.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
dlg = .LastMove~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class LastMove subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 180, 90, "t56 last move")
::method defineDialog
  self~createStaticText(100, 10, 10, 160, 40, "BORDER", "pad")
  self~createStaticText(101, 10, 56, 160, 10, , "waiting")
  self~createPushButton(IDOK, 120, 70, 50, 14, "DEFAULT", "Close")
::method initDialog
  expose drags lastX lastY
  drags = 0; lastX = -1; lastY = -1
  m = .Mouse~new(self~newStatic(100))
  m~connectEvent("MOUSEMOVE", onMove, .true)
  m~connectEvent("LBUTTONUP", onUp, .true)
::method onMove unguarded
  expose drags lastX lastY
  use arg state, pt, mouse
  if state~caselessPos("lButton") == 0 then return 0       -- hover moves are not counted
  drags += 1; lastX = pt~x; lastY = pt~y
  self~newStatic(101)~setText("drags:" drags)
  return 0
::method onUp unguarded
  expose drags lastX lastY
  use arg state, pt, mouse
  say "drag moves" drags "last move at the release:" (lastX == pt~x & lastY == pt~y)
  self~newStatic(101)~setText("released")
  return 0
