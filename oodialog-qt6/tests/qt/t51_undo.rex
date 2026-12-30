/* t51: an edit's undo (EM_CANUNDO, EM_UNDO, EM_EMPTYUNDOBUFFER) and a month calendar's delta
   (MCM_SETMONTHDELTA, MCM_GETMONTHDELTA), added in v0.28.0.  upstream's Edit~canUndo and ~undo
   always answered false and MonthCalendar~setMonthDelta sent MCM_SETMAXTODAYWIDTH until trunk
   r14160 (bug #2258); with that fix they ask the control, so the control has to answer.  The
   messages are sent here by number, so the test does not depend on which classes are used.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-19. */
d = .UndoDlg~new
d~execute("SHOWTOP")
say "t51 ended"
return 0

::requires "ooDialog.cls"

::class UndoDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 260, 170, "Undo")
::method defineDialog
  self~createEdit(100, 5, 5, 120, 12, "AUTOSCROLLH")
  self~createEdit(101, 5, 22, 120, 40, "MULTILINE WANTRETURN AUTOSCROLLV")
  self~createMonthCalendar(103, 130, 5, 125, 100)
  self~createStaticText(102, 5, 120, 250, 12, "", "waiting")
  self~createPushButton(110, 5, 140, 50, 14, "", "Line", "checkLine")
  self~createPushButton(111, 60, 140, 50, 14, "", "Lines", "checkLines")
  self~createPushButton(112, 115, 140, 50, 14, "", "Delta", "checkDelta")
  self~createPushButton(IDCANCEL, 205, 140, 50, 14, "DEFAULT", "Close")
::method checkLine unguarded
  self~check(self~newEdit(100), "line")
::method checkLines unguarded
  self~check(self~newEdit(101), "lines")
::method check unguarded
  use arg e, name
  say name "typed [" || e~getText || "] canUndo" e~sendWinIntMsg(198, 0, 0)        -- EM_CANUNDO
  say name "undo" e~sendWinIntMsg(199, 0, 0) "now [" || e~getText || "] canUndo" e~sendWinIntMsg(198, 0, 0)
  say name "undo again" e~sendWinIntMsg(199, 0, 0) "now [" || e~getText || "] canUndo" e~sendWinIntMsg(198, 0, 0)   -- one level: undone by itself
  e~setText("set")                                                                   -- WM_SETTEXT empties the undo
  say name "setText canUndo" e~sendWinIntMsg(198, 0, 0) "undo" e~sendWinIntMsg(199, 0, 0) "now [" || e~getText || "]"
  self~newStatic(102)~setText(name "checked")
::method checkDelta unguarded
  mc = self~newMonthCalendar(103)
  say "delta" mc~sendWinIntMsg(4115, 0, 0) "set 3 old" mc~sendWinIntMsg(4116, 3, 0) "now" mc~sendWinIntMsg(4115, 0, 0) "set 0 old" mc~sendWinIntMsg(4116, 0, 0) "now" mc~sendWinIntMsg(4115, 0, 0)
  self~newStatic(102)~setText("delta checked")
