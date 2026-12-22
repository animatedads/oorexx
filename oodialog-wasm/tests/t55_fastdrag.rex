/* t55_fastdrag.rex -- a drag made faster than the page's 30 ms mouse-move throttle.
   A pointer that hovers to a place, presses and moves on within 30 ms: the move made with
   the button down must reach the program (it was dropped until v0.43.0, so a fast drag
   was seen as a click).  Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  22 Dec 2026. */
dlg = .FastDrag~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class FastDrag subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 180, 90, "t55 fast drag")
::method defineDialog
  self~createStaticText(100, 10, 10, 160, 40, "BORDER", "pad")
  self~createStaticText(101, 10, 56, 160, 10, , "waiting")
  self~createPushButton(IDOK, 120, 70, 50, 14, "DEFAULT", "Close")
::method initDialog
  expose log
  log = ""
  m = .Mouse~new(self~newStatic(100))
  m~connectEvent("LBUTTONDOWN", onDown, .true)
  m~connectEvent("MOUSEMOVE", onMove, .true)
  m~connectEvent("LBUTTONUP", onUp, .true)
::method note private
  expose log
  use strict arg what
  log = log what
  self~newStatic(101)~setText("seen:" || log)
::method onDown unguarded
  use arg state, pt, mouse
  self~note("down")
  return 0
::method onMove unguarded
  use arg state, pt, mouse
  if state~caselessPos("lButton") > 0 then self~note("drag")   -- hover moves are not counted
  return 0
::method onUp unguarded
  use arg state, pt, mouse
  self~note("up")
  say "seen:" || self~newStatic(101)~getText~substr(6)
  return 0
