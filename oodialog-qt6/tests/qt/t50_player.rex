/* t50: the renderer's player (Qt only), v0.23.0.  A quoted text="X" reaches list-view rows, tree
   nodes and tabs and matches them exactly (REQ-00010441: "Beta" must not take "Beta2", made
   first); "mouse rclick SELECTOR @ dx dy" is a right click: press, context menu, release
   (REQ-00010375).
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-12. */
d = .PlayerDlg~new
d~execute("SHOWTOP")
say "t50 ended"
return 0

::requires "ooDialog.cls"

::class PlayerDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 260, 150, "Player")
::method defineDialog
  self~createListView(100, 5, 5, 120, 80, "REPORT SHOWSELALWAYS SINGLESEL")
  self~createTreeView(101, 130, 5, 120, 80, "HASLINES HASBUTTONS LINESATROOT SHOWSELALWAYS")
  self~createTab(102, 5, 90, 160, 30)
  self~createPushButton(IDCANCEL, 200, 130, 50, 14, , "Close")
  self~connectListViewEvent(100, "SELECTCHANGED", onRow)
  self~connectTreeViewEvent(101, "SELCHANGED", onNode)
  self~connectTabEvent(102, "SELCHANGE", onTab)
  self~connectNotifyEvent(100, "RCLICK", onRight)
::method initDialog
  lv = self~newListView(100)
  lv~insertColumn(0, "Name", 100)
  lv~addRow( , , "Beta2")
  lv~addRow( , , "Beta")
  tv = self~newTreeView(101)
  tv~add("Gamma2")
  tv~add("Gamma")
  tab = self~newTab(102)
  tab~addSequence("Delta2", "Delta")
::method onRow unguarded                -- (the selection, not the arguments: one line per row chosen)
  lv = self~newListView(100)
  if lv~selected < 0 then return 0
  say "row" lv~itemText(lv~selected)
  return 0
::method onNode unguarded
  tv = self~newTreeView(101)
  say "node" tv~itemText(tv~selected)
  return 0
::method onTab unguarded
  tab = self~newTab(102)
  say "tab" tab~itemInfo(tab~selectedIndex)~text
  return 0
::method onRight unguarded
  say "right click"
  return 0
