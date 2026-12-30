/* t59: a multi-line edit with HSCROLL or AUTOSCROLLH does not wrap its lines (v0.38.0; the designer chat,
   REQ-00016905), as Windows (WS_HSCROLL, ES_AUTOHSCROLL) and the page; without them it wraps at its width.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-29. */
d = .WrapDlg~new
ret = d~execute("SHOWTOP")
say "t59 ended" ret
return 0
::requires "ooDialog.cls"
::class WrapDlg subclass UserDialog
::method init
  forward class (super) continue
  self~noAutoDetection                      -- or the edits are set again, empty, from the data attributes after initDialog
  self~create(10, 10, 120, 130, "Edit wrap")
::method defineDialog
  self~createEdit(100, 5, 5, 110, 30, "MULTILINE")
  self~createEdit(101, 5, 40, 110, 30, "MULTILINE HSCROLL VSCROLL")
  self~createEdit(102, 5, 75, 110, 30, "MULTILINE AUTOSCROLLH")
  self~createPushButton(IDOK, 35, 110, 50, 14, "DEFAULT", "OK")
::method initDialog
  line = "0123456789"~copies(8)             -- 80 columns, as a terminal screen's line
  do id = 100 to 102
    self~newEdit(id)~setText(line || "0d0a"x || line)
  end
