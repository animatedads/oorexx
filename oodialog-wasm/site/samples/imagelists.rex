/* Demo page sample (the same program as tests/t35_imagelists): the rest of image lists.  The mask colour of addMasked; the icon, small icon and list
   views of a list-view; the STATE image list of a list-view with check boxes and of a
   tree-view.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-07. */
dlg = .Lists~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Lists subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 300, 190, "Image lists")
::method defineDialog
  self~createListView(10, 10, 10, 150, 70, "ICON")
  self~createListView(11, 170, 10, 120, 70, "REPORT")
  self~createTreeView(12, 170, 90, 120, 60, "LINES BUTTONS ATROOT")
  self~createPushButton(20, 10, 90, 35, 14, , "Icon", onView)
  self~createPushButton(21, 48, 90, 35, 14, , "Small", onView)
  self~createPushButton(22, 86, 90, 35, 14, , "List", onView)
  self~createPushButton(23, 124, 90, 35, 14, , "Report", onView)
  self~createStaticText(30, 10, 160, 150, 10, , "")
  self~createPushButton(IDCANCEL, 240, 170, 50, 14, , "Close")
  self~connectListViewEvent(11, "CHECKBOXCHANGED", onCheck)
::method initDialog
  magenta = 255 + 255 * 65536
  small = .ImageList~create(.Size~new(16, 16), .Image~toID("ILC_COLOR24"), 3, 0)
  large = .ImageList~create(.Size~new(32, 32), .Image~toID("ILC_COLOR24"), 3, 0)
  say "addMasked" small~addMasked(.Image~getImage("small.bmp"), magenta) large~addMasked(.Image~getImage("large.bmp"), magenta) "count" small~getCount large~getCount
  list = self~newListView(10)
  list~setImageList(small, "SMALL")
  list~setImageList(large, "NORMAL")
  list~insertColumn(0, "Name", 60)
  names = .array~of("red", "green", "blue", "red two", "green two", "blue two", "red three", "green three", "blue three", "red four")
  do i = 1 to names~items
    list~addRow( , (i - 1) // 3, names[i])
  end
  say "view" list~getView
  state = .ImageList~create(.Size~new(16, 16), .Image~toID("ILC_COLOR24"), 3, 0)
  say "state pictures" state~add(.Image~getImage("state.bmp")) state~getCount
  checks = self~newListView(11)
  checks~addExtendedStyle("CHECKBOXES")
  checks~setImageList(state, "STATE")
  checks~insertColumn(0, "Task", 80)
  checks~addRow( , , "first")
  checks~addRow( , , "second")
  checks~check(1)
  say "checked" checks~isChecked(0) checks~isChecked(1)
  tree = self~newTreeView(12)
  tree~setImageList(state, "STATE")
  root = tree~add("Root")
  child = tree~add( , "Child")
  tree~expand(root)
  say "tree state" tree~setStateImage(root, 2) tree~setStateImage(child, 1) tree~getStateImage(root) tree~getStateImage(child)
  copy = small~duplicate
  say "remove" small~remove(0) small~getCount "copy" copy~getCount
  self~newStatic(30)~setText("set")
::method onView unguarded
  use arg id
  view = "ICON SMALLICON LIST REPORT"~word(id - 19)
  list = self~newListView(10)
  list~setView(view)
  say "view" list~getView
  self~newStatic(30)~setText(view)
::method onCheck unguarded
  use arg id, index, state
  say "check" index state self~newListView(11)~isChecked(index)
