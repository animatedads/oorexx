/* t60_treesort.rex -- tree items inserted with SORT and FIRST, an item set NOTBOLD, and a
   background picture without options, which fills the dialog as on Windows.
   Three faults of the port up to v0.43.2, found by the Qt6 chat (REQ-00018163).
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
dlg = .Tree~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class Tree subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 200, 120, "t60 tree sort")
  self~backgroundBitmap("bmp\goat.bmp")
::method defineDialog
  self~createTreeView(100, 10, 10, 120, 80, "VSCROLL SHOWSELALWAYS")
  self~createStaticText(101, 10, 100, 100, 10, , "waiting")
  self~createPushButton(IDOK, 140, 100, 50, 14, "DEFAULT", "Close")
::method initDialog
  tv = self~newTreeView(100)
  do name over .array~of("pear", "apple", "Mango", "Banana")
    tv~insert("ROOT", "SORT", name)
  end
  say "SORT: " self~names(tv)
  tv~insert("ROOT", "FIRST", "zero")
  tv~insert("ROOT", "LAST", "last")
  tv~insert("ROOT", , "omitted")
  tv~insert("ROOT", "TVI_FIRST", "minus one")
  a = tv~find("apple")
  tv~insert("ROOT", a, "after apple")
  say "then: " self~names(tv)
  tv~modify(a, , , , "BOLD")
  i. = tv~itemInfo(a)
  say "BOLD:    [" || i.!state || "]"
  tv~modify(a, , , , "NOTBOLD")
  i. = tv~itemInfo(a)
  say "NOTBOLD: [" || i.!state || "]"
  self~newStatic(101)~setText("ready")
::method names private
  use arg tv
  list = ""
  h = tv~root
  do while h \== 0
    i. = tv~itemInfo(h)
    list = list || i.!text || ", "
    h = tv~next(h)
  end
  return list~strip("T")~strip("T", ",")
