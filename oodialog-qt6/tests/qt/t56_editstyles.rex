/* t56: a multi-line edit's NOBORDER and NOWANTRETURN (v0.33.0; the cornerman-teach chat, REQ-00014341).
   upstream's createEdit makes a MULTILINE edit with ES_WANTRETURN unless NOWANTRETURN (oodUser.cpp):
   without it, Enter presses the dialog's default button and Ctrl+Enter puts in a new line, as on Windows.
   NOBORDER takes the frame off a multi-line edit as off a one-line one.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-24. */
d = .EditDlg~new
ret = d~execute("SHOWTOP")
say "t56 ended" ret
return 0
::requires "ooDialog.cls"
::class EditDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 230, 120, "Edit styles")
::method defineDialog
  self~createEdit(100, 5, 5, 220, 25, "MULTILINE")                       -- wants Enter (the default)
  self~createEdit(101, 5, 35, 220, 25, "MULTILINE NOBORDER")
  self~createEdit(102, 5, 65, 220, 25, "MULTILINE NOWANTRETURN")
  self~createEdit(103, 5, 95, 100, 12, "NOBORDER")
  self~createPushButton(IDOK, 125, 95, 50, 14, "DEFAULT", "OK")
  self~createPushButton(IDCANCEL, 175, 95, 50, 14, "", "Cancel")
::method ok
  say "OK pressed"
  do id = 100 to 102
    say "  edit" id "[" || self~newEdit(id)~getText~changeStr("0d0a"x, "|")~changeStr("0a"x, "|") || "]"
  end
  return self~ok:super
