/* t40: image lists, the remainder of v0.32.0's list.  A list that changes after a control
   was given it is drawn again; a tool bar draws its hot, disabled and pressed lists.
   (small.bmp and state.bmp are those of t35.)
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-10. */
dlg = .More~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class More subclass UserDialog
::method init
  forward class (super) continue
  self~create(20, 20, 220, 130, "More image lists")
::method defineDialog
  self~createToolBar(10, "FLAT")
  self~createListView(11, 10, 30, 120, 60, "REPORT")
  self~createPushButton(20, 140, 30, 60, 14, , "Add", onAdd)
  self~createPushButton(21, 140, 50, 60, 14, , "Remove", onRemove)
  self~createStaticText(30, 140, 70, 70, 10, , "")
  self~createPushButton(IDCANCEL, 160, 110, 50, 14, , "Close")
::method initDialog
  expose list
  size = .Size~new(16, 16)
  flags = .Image~toID("ILC_COLOR24")
  normal = .ImageList~create(size, flags, 3, 0)
  normal~add(.Image~getImage("small.bmp"))
  other = .ImageList~create(size, flags, 3, 0)
  other~add(.Image~getImage("state.bmp"))
  tb = self~newToolBar(10)
  say "tool bar lists" (tb~setImageList(normal) == .nil) (tb~setHotImageList(other) == .nil) (tb~setDisabledImageList(other) == .nil) (tb~getHotImageList == other)
  tb~addButtons(.array~of(.TbButton~new(100, "Go", "BUTTON", "ENABLED", , 0), .TbButton~new(101, "Off", "BUTTON", "", , 1)))
  list = .ImageList~create(size, flags, 1, 0)
  lv = self~newListView(11)
  lv~setImageList(list, "SMALL")
  lv~insertColumn(0, "Name", 100)
  lv~addRow( , 0, "zero")
  lv~addRow( , 2, "two")
  say "count at first" list~getCount
  self~newStatic(30)~setText("set")
::method onAdd unguarded
  expose list
  say "add" list~add(.Image~getImage("small.bmp")) "count" list~getCount
  self~newStatic(30)~setText("added")
::method onRemove unguarded
  expose list
  say "remove" list~remove(0) "count" list~getCount
  self~newStatic(30)~setText("removed")
