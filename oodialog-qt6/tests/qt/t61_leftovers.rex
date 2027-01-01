/* t61: the faults the option audit of v0.42.0 left (v0.43.0; OPTIONS_AUDIT.md): NUMBER on a multi-line edit; the
   modified flag of one; a tree's sortChildren with capitals and small letters alike; a dialog's picture that fills it.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6), 2026-12-31. */
parse source . . here
file = .File~new(here)~parent || .File~separator || "t61.bmp"      -- beside the test: the runner gives each its own folder
red = "0000ff"x; blue = "ff0000"x                       -- 4 by 4 pixels: the left half red, the right half blue
s = .Stream~new(file)
s~open("write replace")
s~charOut("BM" || le(102, 4) || le(0, 4) || le(54, 4) || le(40, 4) || le(4, 4) || le(4, 4) || le(1, 2) || le(24, 2) -
  || le(0, 4) || le(48, 4) || le(2835, 4) || le(2835, 4) || le(0, 4) || le(0, 4) || copies(red || red || blue || blue, 4))
s~close
.LeftDlg~new(file)~execute("SHOWTOP")
.TileDlg~new(file)~execute("SHOWTOP")
call sysFileDelete file
say "t61 ended"
return 0
le: return reverse(d2c(arg(1), arg(2)))
::requires "ooDialog.cls"
::class LeftDlg subclass UserDialog
::method init
  expose file
  use arg file
  forward class (super) array ()  continue
  self~noAutoDetection
  self~create(10, 10, 120, 130, "Leftovers", "THICKFRAME")
::method defineDialog
  expose file
  self~createEdit(100, 5, 10, 110, 25, "MULTILINE NUMBER")
  self~createEdit(101, 5, 40, 110, 25, "MULTILINE")
  self~createTreeView(102, 5, 70, 110, 35)
  self~createPushButton(IDOK, 35, 110, 50, 14, "DEFAULT", "OK")
  self~backgroundBitmap(file)
::method initDialog
  self~newEdit(100)~setText("n1")
  say "setText keeps its text:" self~newEdit(100)~getText
  self~newEdit(100)~setText("")
  self~newEdit(101)~setText("set")
  say "modified by the program:" self~newEdit(101)~isModified
  t = self~newTreeView(102)
  do w over .array~of("pear", "apple", "Mango", "Banana")
    t~insert("ROOT", "LAST", w)
  end
  t~sortChildren("ROOT")
  say "sorted:" self~names(t)
::method names
  use arg t
  n = ""
  h = t~root
  do while h \== 0, h \== .nil
    info. = t~itemInfo(h)
    n = n info.!text
    h = t~next(h)
  end
  return n~strip
::method ok
  say "number" self~newEdit(100)~getText
  e = self~newEdit(101)
  say "text" e~getText "modified by the user:" e~isModified
  e~setModified(.false)
  say "cleared:" e~isModified
  forward class (super)
::class TileDlg subclass UserDialog
::method init
  expose file
  use arg file
  forward class (super) array ()  continue
  self~noAutoDetection
  self~create(10, 10, 120, 60, "Tiled")
::method defineDialog
  expose file
  self~createPushButton(IDOK, 35, 30, 50, 14, "DEFAULT", "OK")
  self~tiledBackgroundBitmap(file)
