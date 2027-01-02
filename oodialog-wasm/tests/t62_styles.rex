/* t62_styles.rex -- styles the page did not honour up to v0.44.0: the tick marks and the drawn range of a track bar, a
   vertical one's direction, a tab control that never takes the focus, and the two kinds of list with several selections.
   Found by the Qt6 chat (REQ-00018051); the direction found here.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  2 Jan 2027.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
dlg = .Styles~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class Styles subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 260, 150, "t62 styles")
::method defineDialog
  self~createTrackBar(100, 10, 5, 100, 16, "HORIZONTAL AUTOTICKS ENABLESELRANGE")
  self~createTrackBar(101, 10, 25, 100, 16, "HORIZONTAL")
  self~createTrackBar(102, 10, 45, 100, 16, "HORIZONTAL NOTICKS")
  self~createTrackBar(103, 120, 5, 16, 60, "VERTICAL BOTH")
  self~createListBox(110, 145, 5, 50, 60, "MULTI NOTIFY")
  self~createListBox(111, 200, 5, 50, 60, "EXTSEL NOTIFY")
  self~createTab(120, 10, 70, 110, 30, "FOCUSNEVER")
  self~createTab(121, 130, 70, 110, 30)
  self~createEdit(130, 10, 105, 100, 12)
  self~createStaticText(131, 130, 105, 110, 10, , "waiting")
  self~createPushButton(132, 10, 125, 50, 14, , "Report", onReport)
  self~createPushButton(IDOK, 190, 125, 50, 14, "DEFAULT", "Close")
::method initDialog
  do id = 100 to 103
    self~newTrackBar(id)~initRange(0, 50)
  end
  tb = self~newTrackBar(100)
  say "every one:       " tb~countTicks "first" tb~getTick(0)
  tb~setTickFrequency(10)
  say "every tenth:     " tb~countTicks "first" tb~getTick(0) "last" tb~getTick(3)
  tb~initSelRange(10, 30)
  tb = self~newTrackBar(101)
  tb~setTickFrequency(10)
  say "without AUTOTICKS:" tb~countTicks
  tb~setTickAt(25)
  say "one set:         " tb~countTicks "at" tb~getTick(0)
  say "NOTICKS:         " self~newTrackBar(102)~countTicks
  do id = 110 to 111
    lb = self~newListBox(id)
    do name over .array~of("one", "two", "three", "four")
      lb~add(name)
    end
    say "single selection:" lb~isSingleSelection
  end
  do id = 120 to 121
    self~newTab(id)~addSequence("first", "second")
  end
  self~newEdit(130)~assignFocus
  self~newStatic(131)~setText("ready")
::method onReport unguarded
  say "vertical at" self~newTrackBar(103)~pos
  say "MULTI: " self~selected(110)
  say "EXTSEL:" self~selected(111)
  self~newStatic(131)~setText("reported")
::method selected private
  use arg id
  return self~newListBox(id)~selectedIndexes
