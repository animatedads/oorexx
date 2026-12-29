/* t59_trackbarsel.rex -- a track bar's selection range: setSelStart, setSelEnd, selRange.
   Two faults of upstream's TrackBar class, patched in the port from v0.43.2 (found by the
   Qt6 chat): selRange raised 88.901, and setSelEnd did not set the end.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  29 Dec 2026.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
dlg = .Sel~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class Sel subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 200, 70, "t59 track bar selection")
::method defineDialog
  self~createTrackBar(100, 10, 10, 180, 20, "HORIZONTAL ENABLESELRANGE")
  self~createStaticText(101, 10, 36, 180, 10, , "waiting")
  self~createPushButton(IDOK, 140, 50, 50, 14, "DEFAULT", "Close")
::method initDialog
  tb = self~newTrackBar(100)
  tb~initRange(30, 70)
  tb~setSelStart(40)
  tb~setSelEnd(60)
  say "after setSelStart(40) and setSelEnd(60):" tb~selRange
  say "getSelStart" tb~getSelStart "getSelEnd" tb~getSelEnd
  tb~initSelRange(35, 50)
  say "after initSelRange(35, 50):" tb~selRange
  d = tb~getSelRange
  say "getSelRange:" d["START"] d["END"]
  self~newStatic(101)~setText("ready")
