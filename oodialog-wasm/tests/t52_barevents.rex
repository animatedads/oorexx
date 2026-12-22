/* t52: the last event keywords upstream invokes (v0.42.0; tools/oodeventcover.rex):
   tool bar CLICK, RCLICK, RDBLCLK, RELEASEDCAPTURE and the customize family
   (BEGINADJUST, QUERYINSERT, INITCUSTOMIZE, QUERYDELETE, GETBUTTONINFO,
   DELETINGBUTTON, TOOLBARCHANGE, CUSTHELP, ENDADJUST) through ToolBar~customize's
   dialog, opened by a double click on a CCS_ADJUSTABLE tool bar; rebar NCHITTEST;
   month calendar VIEWCHANGE with getCurrentView and setCurrentView.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .BarEvents~new
d~create(10, 10, 320, 190, "Bar events")
rc = d~execute("SHOWTOP")
say "t52 rc" rc
::requires "ooDialog.cls"

::class BarEvents subclass UserDialog
::method defineDialog
  self~createToolBar(200, 0, 0, 320, 16, "CCS_ADJUSTABLE FLAT LIST")
  self~createReBar(210, 0, 20, 320, 20, "CCS_NOPARENTALIGN")
  self~createEdit(211, 0, 0, 80, 12)
  self~createMonthCalendar(220, 5, 48, 150, 110)
  self~createPushButton(1, 260, 170, 50, 14, "DEFAULT", "Ok")
::method initDialog
  expose all
  all = .array~of(.TbButton~new(301, "Alpha", "BUTTON", "ENABLED"), .TbButton~new(302, "Beta", "BUTTON", "ENABLED"), .TbButton~new(303, "Gamma", "BUTTON", "ENABLED"), .TbButton~new(304, "Delta", "BUTTON", "ENABLED"))
  tb = self~newToolBar(200)
  tb~addButtons(.array~of(all[1], all[2]))
  do e over .array~of("CLICK", "RCLICK", "RDBLCLK", "RELEASEDCAPTURE", "BEGINADJUST", "ENDADJUST", "QUERYINSERT", -
                      "QUERYDELETE", "INITCUSTOMIZE", "GETBUTTONINFO", "TOOLBARCHANGE", "DELETINGBUTTON", "CUSTHELP")
    self~connectToolBarEvent(200, e)
  end
  say "t52 accepted" self~connectToolBarEvent(200, "DBLCLK") self~connectToolBarEvent(200, "DROPDOWN")
  self~connectButtonEvent(301, "CLICKED", onAlpha)
  signal on syntax name badKeyword
  self~connectToolBarEvent(200, "NOSUCHEVENT")
  say "t52 no error for a wrong keyword"
  signal next
badKeyword:
  say "t52 wrong keyword: error" condition("O")~code
next:
  rb = self~newReBar(210)
  rb~insertBand(.ReBarBandInfo~new(self~newEdit(211), "Band", , , 1, 120))
  self~connectReBarEvent(210, "NCHITTEST", onHit)
  mc = self~newMonthCalendar(220)
  self~connectMonthCalendarEvent(220, "VIEWCHANGE", onView)
  say "t52 view" mc~getCurrentView
  say "t52 set" mc~setCurrentView("Annual") mc~getCurrentView
  mc~setCurrentView("monthly")
::method onAlpha unguarded
  say "t52 command Alpha"
::method onClick unguarded
  use arg id, code, item, pt, tb
  say "t52 click" id code item tb~class~id (pt~x > 0)
  return .false
::method onRClick unguarded
  use arg id, code, item, pt, tb
  say "t52 rclick" id code item
  return .false
::method onRDblClk unguarded
  use arg id, code, item, pt, tb
  say "t52 rdblclk" id code item
  return .false
::method onReleasedCapture unguarded
  use arg id, tb
  say "t52 released" id tb~class~id
::method onBeginAdjust unguarded
  use arg id, code, tb
  say "t52 beginadjust" code tb~buttonCount
::method onEndAdjust unguarded
  use arg id, code, tb
  list = ""
  do i = 1 to tb~buttonCount
    list = list tb~indexToCommand(i)
  end
  say "t52 endadjust" code "buttons" list~strip
::method onQueryInsert unguarded
  use arg id, index, tbb, tb
  say "t52 queryinsert" index tbb~cmdID
  return .true
::method onQueryDelete unguarded
  use arg id, index, tbb, tb
  say "t52 querydelete" index tbb~cmdID
  return tbb~cmdID \== 301
::method onInitCustomize unguarded
  use arg id, tb
  say "t52 initcustomize"
  return .true
::method onGetButtonInfo unguarded
  expose all
  use arg id, index, textLen, tbb, tb
  say "t52 getbuttoninfo" index textLen
  if index > all~items then return .false
  tbb~cmdID = all[index]~cmdID
  tbb~text = all[index]~text
  tbb~style = "BUTTON"
  tbb~state = "ENABLED"
  return .true
::method onToolBarChange unguarded
  use arg id, code, tb
  say "t52 toolbarchange" code tb~buttonCount
::method onDeletingButton unguarded
  use arg id, cmdID, tb
  say "t52 deletingbutton" cmdID
::method onCustHelp unguarded
  use arg id, code, tb
  say "t52 custhelp" code
::method onHit unguarded
  expose hits
  use arg id, band, pt, hit, rb
  if \var("HITS") then hits = 0
  hits = hits + 1
  if hits == 1 then say "t52 nchittest" id band hit rb~class~id
  return 0
::method onView unguarded
  use arg new, old, id, hwnd
  say "t52 viewchange" old "->" new id
::method ok unguarded
  say "t52 calendar view" self~newMonthCalendar(220)~getCurrentView
  return self~ok:super
