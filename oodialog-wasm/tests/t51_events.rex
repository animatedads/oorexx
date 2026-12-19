/* t51: event keywords upstream accepts that the page did not produce before
   v0.41.0 (tools/oodeventcover.rex lists them): list-view CHANGING, INSERTED,
   DELETE, DELETEALL, KEYDOWNEX, SELECTFOCUS; tree-view SELCHANGING (with a
   veto), DELETE, KEYDOWNEX; tab KEYDOWN; button HOTITEM; list box KEYDOWN;
   track bar keys; status bar CLICK and SIMPLEMODECHANGE; month calendar
   RELEASED.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .Events~new
d~create(10, 10, 320, 210, "Events")
rc = d~execute("SHOWTOP")
say "t51 rc" rc
::requires "ooDialog.cls"

::class Events subclass UserDialog
::method defineDialog
  self~createListView(100, 5, 5, 100, 50, "REPORT SHOWSELALWAYS")
  self~createTreeView(101, 110, 5, 80, 50, "HASBUTTONS SHOWSELALWAYS")
  self~createTab(102, 195, 5, 120, 30)
  self~createPushButton(103, 195, 40, 50, 14, , "Hover")
  self~createListBox(104, 5, 60, 60, 40, "KEYINPUT")
  self~createTrackBar(105, 70, 60, 100, 14)
  self~createMonthCalendar(107, 175, 60, 140, 100)
  self~createPushButton(108, 70, 80, 50, 14, , "Clear", "onClear")
  self~createPushButton(1, 70, 100, 50, 14, "DEFAULT", "Ok")
  self~createStatusBar(106)
::method initDialog
  expose locked
  lv = self~newListView(100)
  lv~insertColumn(0, "Name", 80)
  self~connectListViewEvent(100, "INSERTED", onLvGeneric)
  self~connectListViewEvent(100, "DELETE", onLvGeneric)
  self~connectListViewEvent(100, "DELETEALL", onLvGeneric)
  self~connectListViewEvent(100, "CHANGING", onLvGeneric)
  self~connectListViewEvent(100, "KEYDOWNEX", onKeyEx)
  self~connectListViewEvent(100, "SELECTFOCUS", onSelectFocus)
  do w over .array~of("one", "two", "three")
    lv~addRow(, , w)
  end
  lv~delete(1)
  tv = self~newTreeView(101)
  tv~add("alpha")
  tv~add("beta")
  locked = tv~add("locked")
  self~connectTreeViewEvent(101, "SELCHANGING", onSelChanging, .true)
  self~connectTreeViewEvent(101, "SELCHANGED", onSelChanged, .true)
  self~connectTreeViewEvent(101, "DELETE", onTvDelete, .true)
  self~connectTreeViewEvent(101, "KEYDOWNEX", onKeyEx)
  tab = self~newTab(102)
  tab~addSequence("First", "Second")
  self~connectTabEvent(102, "KEYDOWN", onTabKey)
  self~connectButtonEvent(103, "HOTITEM", onHot)
  lb = self~newListBox(104)
  do w over .array~of("apple", "banana", "cherry")
    lb~add(w)
  end
  self~connectListBoxEvent(104, "KEYDOWN", onLbKey)
  tb = self~newTrackBar(105)
  tb~initRange(0, 10)
  tb~setPos(5)
  do e over .array~of("UP", "DOWN", "PAGEUP", "PAGEDOWN", "TOP", "BOTTOM")
    self~connectTrackBarEvent(105, e, onTrack)
  end
  self~connectStatusBarEvent(106, "CLICK", onSbClick, .true)
  self~connectStatusBarEvent(106, "SIMPLEMODECHANGE", onSimple)
  self~newStatusBar(106)~simple(.true)
  self~connectMonthCalendarEvent(107, "RELEASED", onReleased)
::method onLvGeneric unguarded
  use arg id, hwnd, code, lv
  say "t51 lv" id code lv~class~id
::method onSelectFocus unguarded
  use arg id, item, state
  say "t51 lv selectfocus item" item
::method onKeyEx unguarded
  use arg vKey, shift, control, alt, info, ctl, id
  say "t51 keydownex" id vKey shift control alt ctl~class~id
::method onSelChanging unguarded
  expose locked
  use arg id, old, oldData, new, newData, action, tv, code
  say "t51 tv selchanging to" tv~itemText(new) "code" code
  return new \== locked
::method onSelChanged unguarded
  use arg id, old, oldData, new, newData, action, tv, code
  say "t51 tv selchanged to" tv~itemText(new) "code" code
  return .true
::method onTvDelete unguarded
  use arg id, item, tv, data
  say "t51 tv delete" (item \== 0)
  return .true
::method onTabKey unguarded
  use arg id, vKey, tab
  say "t51 tab keydown" id vKey tab~class~id
::method onHot unguarded
  use arg id, entering, button
  say "t51 hot" id entering button~class~id
::method onLbKey unguarded
  use arg wParam, lParam
  say "t51 listbox key" wParam // 65536 "caret" wParam % 65536
::method onTrack unguarded
  use arg wParam, lParam
  say "t51 track code" wParam // 65536 "pos" wParam % 65536
::method onSbClick unguarded
  use arg id, code, part, point, sb
  say "t51 statusbar click" id code part sb~class~id
  return .true
::method onSimple unguarded
  use arg id, code, sb
  say "t51 statusbar simple" id code sb~isSimple
::method onReleased unguarded
  use arg id, hwnd
  say "t51 calendar released" id
::method onClear unguarded
  self~newListView(100)~deleteAll
  tv = self~newTreeView(101)
  tv~delete(tv~root)
::method ok unguarded
  say "t51 tree selected" self~newTreeView(101)~itemText(self~newTreeView(101)~selected)
  return self~ok:super
