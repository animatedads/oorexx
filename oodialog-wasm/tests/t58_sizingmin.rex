/* t58_sizingmin.rex -- the program's answer to RESIZING is honoured exactly (v0.43.1).
   The sizing corner is dragged in one step to a client area narrower than the title bar
   allows the dialog to be.  The program answers with its minimum size, as upstream's
   dlgAreaUDemoThree does.  The dialog must end at exactly that size.  Until v0.43.1 it could
   end narrower (upstream's sample failed about one run in ten on WebKit).
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  24 Dec 2026.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
dlg = .SizingMin~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class SizingMin subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 260, 120, "t58: a title long enough to keep the dialog wide", "THICKFRAME")
  self~connectResizing("onResizing")
::method defineDialog
  self~createStaticText(101, 10, 10, 200, 10, , "waiting")
  self~createPushButton(IDOK, 200, 100, 50, 14, "DEFAULT", "Close")
::method initDialog
  expose minWidth minHeight asked
  minWidth = self~pixelCX
  minHeight = self~pixelCY
  asked = 0
::method onResizing unguarded
  expose minWidth minHeight asked
  use arg r, direction
  asked += 1
  changed = .false
  if r~right - r~left < minWidth then do; r~right = r~left + minWidth; changed = .true; end
  if r~bottom - r~top < minHeight then do; r~bottom = r~top + minHeight; changed = .true; end
  self~newStatic(101)~setText("asked" asked)
  return changed
