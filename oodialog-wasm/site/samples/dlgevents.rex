/* Demo page sample (the same program as tests/t39_dlgevents): the dialog's HELP, ACTIVATE and RESIZING events, connected but not produced until
   v0.35.0.  The arguments are those of upstream's DLL.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-10. */
dlg = .Main~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Main subclass UserDialog
::method init
  expose other
  forward class (super) continue
  self~create(20, 20, 200, 110, "Main", "THICKFRAME")
  self~connectHelp
  self~connectActivate
  self~connectResizing
  other = .nil
::method defineDialog
  self~createEdit(10, 10, 10, 100, 14)
  self~createPushButton(20, 10, 40, 60, 14, , "Second", onSecond)
  self~createStaticText(30, 80, 43, 100, 10, , "")
  self~createPushButton(IDCANCEL, 140, 90, 50, 14, , "Close")
::method initDialog
  self~newStatic(30)~setText("set")
::method onHelp unguarded
  use arg id, type, x, y, contextId, sender
  say "help" id type x~datatype("W") y~datatype("W") contextId sender~class~id
::method onActivate unguarded
  expose other
  use arg flag, hwnd, hFocus, isMinimized
  who = "nobody"
  if other \== .nil then if hwnd == other~hwnd then who = "second"
  focus = "none"
  if hFocus == self~newEdit(10)~hwnd then focus = "edit"
  say "main activate" flag who focus isMinimized
  return .false
::method onResizing unguarded
  expose told
  use arg r, edge
  if told \== 1 then say "resizing" edge r~class~id "wide" (r~right - r~left > 100)
  told = 1
  if r~right - r~left > 460 then do      -- no wider than 460 pixels
    r~right = r~left + 460
    return .true
  end
  return .false
::method onSecond unguarded
  expose other
  other = .Second~new
  other~popup("SHOWTOP")
  self~newStatic(30)~setText("second")

::class Second subclass UserDialog
::method init
  forward class (super) continue
  self~create(260, 20, 120, 60, "Second")
  self~connectActivate("onAct")
::method defineDialog
  self~createPushButton(IDOK, 60, 40, 50, 14, , "Done")
::method onAct unguarded
  use arg flag, hwnd, hFocus, isMinimized
  -- (says nothing: the two dialogs answer on their own threads, so the order of their lines is not fixed)
  return .false
