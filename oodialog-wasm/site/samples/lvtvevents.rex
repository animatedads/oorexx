/* Demo page sample (the same program as tests/t37_lvtvevents): list-view and tree-view events that were connected but not produced until v0.33.0:
   BEGINSCROLL, ENDSCROLL, BEGINDRAG, BEGINRDRAG, BEGINEDIT, ENDEDIT, DEFAULTEDIT and
   GETINFOTIP of a list-view; KEYDOWN, BEGINDRAG, BEGINEDIT, ENDEDIT and DEFAULTEDIT of a
   tree-view; dropHighlight and makeFirstVisible.  The arguments are those of upstream's DLL.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-07. */
dlg = .Events~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Events subclass UserDialog
::method init
  forward class (super) continue
  self~create(20, 20, 330, 200, "List and tree events")
::method defineDialog
  self~createListView(10, 10, 10, 150, 70, "REPORT EDIT SHOWSELALWAYS")
  self~createListView(11, 10, 90, 150, 50, "REPORT EDIT SHOWSELALWAYS")
  self~createTreeView(12, 170, 10, 150, 70, "LINES BUTTONS ATROOT EDIT SHOWSELALWAYS")
  self~createTreeView(13, 170, 90, 150, 50, "LINES BUTTONS ATROOT EDIT SHOWSELALWAYS")
  self~createPushButton(20, 10, 150, 60, 14, , "Drop", onDrop)
  self~createStaticText(30, 80, 153, 90, 10, , "")
  self~createPushButton(IDCANCEL, 270, 180, 50, 14, , "Close")
  self~connectListViewEvent(10, "BEGINEDIT", onLvBeginEdit, .true)
  self~connectListViewEvent(10, "ENDEDIT", onLvEndEdit, .true)
  self~connectListViewEvent(10, "BEGINSCROLL", onScroll)
  self~connectListViewEvent(10, "ENDSCROLL", onScroll)
  self~connectListViewEvent(10, "BEGINDRAG", onLvDrag)
  self~connectListViewEvent(10, "BEGINRDRAG", onLvDrag)
  self~connectListViewEvent(10, "GETINFOTIP", onLvTip)
  self~connectListViewEvent(11, "DEFAULTEDIT")
  self~connectTreeViewEvent(12, "KEYDOWN", onTvKey)
  self~connectTreeViewEvent(12, "BEGINDRAG", onTvDrag)
  self~connectTreeViewEvent(12, "BEGINEDIT", onTvBeginEdit)
  self~connectTreeViewEvent(12, "ENDEDIT", onTvEndEdit)
  self~connectTreeViewEvent(13, "DEFAULTEDIT")
::method initDialog
  expose root kid
  lv = self~newListView(10)
  lv~insertColumn(0, "Name", 120)
  do i = 1 to 12
    lv~addRow( , , "row" i)
  end
  lv2 = self~newListView(11)
  lv2~insertColumn(0, "Name", 120)
  lv2~addRow( , , "plain one")
  lv2~addRow( , , "plain two")
  tv = self~newTreeView(12)
  root = tv~add("Root")
  kid = tv~add( , "Kid")
  tv~add( , "Other")
  tv~expand(root)
  tv2 = self~newTreeView(13)
  tv2~add("Alpha")
  tv2~add("Beta")
  self~newStatic(30)~setText("set")
::method onLvBeginEdit unguarded
  use arg id, item, edit, lv
  say "lv beginEdit" id item edit~class~id lv~class~id
  if item == 1 then return .false             -- row 2 may not be edited
  return .true
::method onLvEndEdit unguarded
  use arg id, item, text, lv
  if text == .nil then say "lv endEdit" item "cancelled"
  else say "lv endEdit" item "text" text
  if text == .nil then return .false
  return text \== "bad"
::method onScroll unguarded
  use arg id, dx, dy, lv, isBegin
  if isBegin then say "lv beginScroll" id
  else say "lv endScroll" id "dy>0" (dy > 0)
::method onLvDrag unguarded
  use arg id, item, pt, isLMB, lv
  say "lv drag" id item "left" isLMB "point words" pt~words lv~class~id
::method onLvTip unguarded
  use arg id, item, text, maxLen, lv
  say "lv tip" item maxLen
  return "Tip for row" item + 1
::method onTvKey unguarded
  use arg id, vKey, tv
  if vKey == 40 then say "tv keyDown" id "down"
::method onTvDrag unguarded
  use arg id, item, pt, tv
  say "tv drag" id tv~itemText(item) "point words" pt~words
::method onTvBeginEdit unguarded
  use arg id, item, tv
  say "tv beginEdit" tv~itemText(item)
::method onTvEndEdit unguarded
  use arg id, item, text
  if arg() == 2 then say "tv endEdit cancelled"
  else say "tv endEdit" text
::method onDrop unguarded
  expose root kid
  tv = self~newTreeView(12)
  r = tv~dropHighlight(kid)
  is. = tv~itemInfo(kid)
  say "dropHighlight" r (tv~dropHighlighted == kid) is.!State
  say "after edits" self~newListView(10)~itemText(0) "|" self~newListView(10)~itemText(1) "|" self~newListView(10)~itemText(2) "|" self~newListView(11)~itemText(0) "|" tv~itemText(root) "|" self~newTreeView(13)~itemText(self~newTreeView(13)~root)
  say "endEdit when none" tv~endEdit
  tv~dropHighlight(0)
  say "dropHighlighted after clear" tv~dropHighlighted
  self~newStatic(30)~setText("dropped")
