/* t63: v0.45.0: resizeTo takes the window along, smaller and larger, and a user can still size it after; also with a menu, and without a sizing border.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026-2027 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Found by: the ooDialog Designer chat (REQ-00018299).  Coding: Claude (Opus 5.6), 2027-01-01. */
.SizedDlg~new("With a border", "THICKFRAME", .false)~execute("SHOWTOP")
.SizedDlg~new("With a menu", "THICKFRAME", .true)~execute("SHOWTOP")
.SizedDlg~new("Fixed", "", .false)~execute("SHOWTOP")
say "t63 ended"
return 0
::requires "ooDialog.cls"
::class SizedDlg subclass UserDialog
::method init
  expose menu
  use arg title, opts, menu
  forward class (super) array () continue
  self~noAutoDetection
  self~create(20, 10, 200, 120, title, opts)
::method defineDialog
  self~createPushButton(10, 5, 5, 50, 14, , "Lower", onLower)
  self~createPushButton(12, 60, 5, 50, 14, , "Higher", onHigher)
  self~createPushButton(IDCANCEL, 5, 30, 50, 14, , "Close")
::method initDialog
  expose menu
  if menu then do
    bar = .UserMenuBar~new(500, , , .false)
    bar~addPopup(200, "&File")
    bar~addItem(203, "E&xit", "END")
    bar~complete
    bar~attachTo(self)
  end
  self~told("at first")
::method told unguarded
  use arg when
  s = self~getRealSize; r = self~clientRect
  say when "window" s~width "by" s~height "inside" r~right "by" r~bottom
::method onLower unguarded
  s = self~getRealSize
  self~resizeTo(s~width, s~height - 60)
  call sysSleep 0.3
  self~told("lower")
::method onHigher unguarded
  s = self~getRealSize
  self~resizeTo(s~width + 40, s~height + 100)
  call sysSleep 0.3
  self~told("higher")
