/* t57_sbarend.rex -- a scroll bar key at the end of the range still sends its code (v0.43.1).
   The program owns the position: Wine's scroll bar sends the code for every key without looking
   at it (dlls/win32u/scroll.c, handle_kbd_event), and the Qt6 renderer does the same.  Until
   v0.43.0 the page sent nothing for a key that had nowhere to go.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  24 Dec 2026.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
dlg = .Main~new
dlg~create(30, 30, 240, 60, "Scroll bar ends", "CENTER")
dlg~execute("SHOWTOP")
say "codes:" dlg~log
return 0

::requires "ooDialog.cls"

::class Main subclass UserDialog
::attribute log
::method defineDialog
  self~createScrollBar(100, 10, 10, 200, 12, "HORIZONTAL")
  self~createStaticText(110, 10, 30, 200, 10, , "none")
  self~createPushButton(1, 185, 40, 50, 14, "DEFAULT", "Close")
::method initDialog
  self~log = ""
  self~connectAllSBEvents(100, onScroll, 0, 10, 0)
::method onScroll unguarded
  use arg wParam, lParam
  code = .DlgUtil~loWord(wParam)
  self~log = self~log code
  if code == 8 then return
  bar = self~newScrollBar(100)
  pos = bar~determinePosition(wParam, 1, 5)
  self~newStatic(110)~setText("code" code "position" pos "count" self~log~words)
