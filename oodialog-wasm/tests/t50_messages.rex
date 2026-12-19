/* t50: the control methods upstream writes in Rexx as one Win32 message, which
   the page did not answer before v0.40.1 (tools/oodmsgcover.rex lists them).
   Each is called through upstream's own method and its answer printed.
   Edit~undo answered 0 (.false) up to upstream r14159, even when it undid:
   upstream wrote "!= 0", and in ooRexx "!" is a symbol.  Reported (bug #2258)
   and fixed by Josep Maria Blasco in trunk r14160; it now answers 1.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .Msgs~new
d~create(10, 10, 300, 200, "Messages")
rc = d~execute("SHOWTOP")
say "t50 rc" rc
::requires "ooDialog.cls"

::class Msgs subclass UserDialog
::method defineDialog
  self~createEdit(100, 5, 5, 120, 30, "MULTILINE VSCROLL")
  self~createEdit(101, 5, 40, 120, 12)
  self~createComboBox(102, 5, 56, 120, 60, "LIST")
  self~createListBox(103, 130, 5, 80, 40, "MULTI")
  self~createTrackBar(104, 130, 50, 80, 14)
  self~createListView(105, 215, 5, 80, 50, "REPORT")
  self~createTreeView(106, 215, 60, 80, 50)
  self~createDateTimePicker(107, 5, 80, 120, 12)
  self~createMonthCalendar(108, 5, 96, 120, 90)
  self~createPushButton(1, 240, 180, 50, 14, "DEFAULT", "Ok")
::method initDialog
  e = self~newEdit(100)
  e~setText("one" || .endOfLine || "two" || .endOfLine || "three" || .endOfLine || "four" || .endOfLine || "five" || .endOfLine || "six")
  say "t50 first line" e~firstVisibleLine
  e~lineScroll(0, 2)
  say "t50 after scroll" e~firstVisibleLine
  e~setMargins(10, 20)
  m = e~getMargins
  say "t50 margins" m~left m~right
  s = self~newEdit(101)
  s~setText("hello world")
  s~select(1, 6)
  s~copyText
  s~select(12, 12)
  s~pasteText
  say "t50 pasted" s~getText
  s~select(1, 7)
  s~cutText
  say "t50 cut" s~getText
  c = self~newComboBox(102)
  do w over .array~of("pear", "apple", "fig")
    c~add(w)
  end
  say "t50 combo first visible" c~getFirstVisible
  c~setHorizontalExtent(300)
  say "t50 combo extent" c~getHorizontalExtent
  l = self~newListBox(103)
  do w over .array~of("a", "b", "c", "d", "e")
    l~add(w)
  end
  l~selectRange(2, 4)
  say "t50 list selected" l~selectedIndexes
  l~deselectRange(3, 3)
  say "t50 list selected" l~selectedIndexes
  t = self~newTrackBar(104)
  t~initRange(0, 20)
  say "t50 tick set" t~setTickAt(15) t~setTickAt(5) t~setTickAt(99)
  say "t50 ticks" t~countTicks "first" t~getTick(0) "second" t~getTick(1)
  t~clearTicks
  say "t50 ticks cleared" t~countTicks
  v = self~newListView(105)
  v~insertColumn(0, "Name", 70)
  do i = 1 to 12
    v~addRow(i, , "row" i)
  end
  say "t50 hover" v~setHoverTime(400) v~getHoverTime
  say "t50 per page" (v~itemsPerPage > 0) (v~itemsPerPage < 12)
  sp = v~spacing
  say "t50 spacing" (sp > 65536)
  tv = self~newTreeView(106)
  root = tv~root
  do w over .array~of("pear", "apple", "fig")
    tv~add(w)
  end
  say "t50 tree first" tv~itemText(tv~root)
  tv~sortChildren("0xFFFF0000")                -- TVI_ROOT: the top level
  say "t50 tree sorted first" tv~itemText(tv~root)
  tv~indent = 30
  say "t50 tree indent" tv~indent
  say "t50 tree visible" (tv~visibleItems > 0)
  say "t50 version" v~useVersion(5) v~useVersion(6) "unicode" v~usingUnicode
  dtp = self~newDateTimePicker(107)
  f = self~createFontEx("Courier New", 10)
  dtp~setMonthCalFont(f)
  say "t50 dtp font" (dtp~getMonthCalFont == f)
  mc = self~newMonthCalendar(108)
  say "t50 max selection" mc~setMaxSelection(1) mc~setMaxSelection(3)
  say "t50 month delta" mc~setMonthDelta(2) mc~getMonthDelta   -- upstream's setMonthDelta works from r14160
  self~setControlFont(101, f)
  say "t50 ensureVisible" self~ensureVisible
::method ok unguarded
  s = self~newEdit(101)
  say "t50 undo" s~undo "text ["s~getText"]"
  return self~ok:super
