/* t49: text is drawn one glyph per character, as GDI draws it: "->" written whole must give the
   same pixels as "-" and ">" written apart.  In a font with programming ligatures (Fira Code)
   Qt's shaping joins "->" into an arrow; the renderer asks for no shaping (QFont::PreferNoShaping)
   since v0.23.0 (REQ-00010387).  The test needs Fira Code installed (fc-list); oodqt_suite runs
   it only then, and says when it does not.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-12. */
d = .LigDlg~new
d~execute("SHOWTOP")
say "t49 ended"
return 0

::requires "ooDialog.cls"

::class LigDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 200, 100, "No ligatures")
::method defineDialog
  self~createStaticText(100, 5, 5, 190, 60, "", "")
  self~createStaticText(101, 5, 70, 120, 12, "", "waiting")
  self~createPushButton(IDCANCEL, 140, 80, 50, 14, "DEFAULT", "Close")
::method initDialog
  self~start("DRAW")
::method draw unguarded
  call SysSleep 0.3
  ctl = self~newStatic(100)
  dc = ctl~getDC
  font = ctl~createFontEx("Fira Code", 10)        -- 10 points, 13 pixels: Fira Code's advance (1200 of 1950 units) is 8, a whole pixel
  old = ctl~fontToDC(dc, font)
  ctl~transparentText(dc)
  ctl~writeDirect(dc, 10, 10, "->")
  ctl~writeDirect(dc, 10, 50, "-")
  ctl~writeDirect(dc, 18, 50, ">")
  ctl~fontToDC(dc, old)
  ctl~freeDC(dc)
  self~newStatic(101)~setText("drawn")
  say "drawn"
