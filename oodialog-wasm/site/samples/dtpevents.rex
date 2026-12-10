/* Demo page sample (the same program as tests/t38_dtpevents): date and time picker events that were connected but not produced until v0.34.0:
   FORMATQUERY, FORMAT and KEYDOWN of callback fields, USERSTRING (CANPARSE), DROPDOWN,
   CLOSEUP, SETFOCUS, KILLFOCUS; and the format string, SHOWNONE and UPDOWN.  The arguments
   are those of upstream's DLL.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-10. */
dlg = .Pickers~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Pickers subclass UserDialog
::method init
  forward class (super) continue
  self~create(20, 20, 300, 170, "Date and time pickers")
::method defineDialog
  self~createDateTimePicker(10, 10, 10, 280, 14, "LONG")
  self~createDateTimePicker(11, 10, 32, 180, 14, "SHORT CANPARSE")
  self~createDateTimePicker(12, 10, 54, 180, 14, "SHORT SHOWNONE UPDOWN")
  self~createPushButton(20, 10, 80, 60, 14, , "Check", onCheck)
  self~createStaticText(30, 80, 83, 150, 10, , "")
  self~createPushButton(IDCANCEL, 240, 150, 50, 14, , "Close")
  self~connectDateTimePickerEvent(10, "FORMATQUERY", onFormatQuery)
  self~connectDateTimePickerEvent(10, "FORMAT", onFormat)
  self~connectDateTimePickerEvent(10, "KEYDOWN")
  self~connectDateTimePickerEvent(10, "DATETIMECHANGE", onChange)
  self~connectDateTimePickerEvent(11, "USERSTRING", onUserString)
  self~connectDateTimePickerEvent(11, "DROPDOWN", onDrop)
  self~connectDateTimePickerEvent(11, "CLOSEUP", onDrop)
  self~connectDateTimePickerEvent(11, "SETFOCUS", onFocus)
  self~connectDateTimePickerEvent(11, "KILLFOCUS", onFocus)
  self~connectDateTimePickerEvent(11, "DATETIMECHANGE", onChange)
  self~connectDateTimePickerEvent(12, "DATETIMECHANGE", onChange)
::method initDialog
  expose quarter
  quarter = 1
  dtp = self~newDateTimePicker(10)
  dtp~setDateTime(.DateTime~fromIsoDate("2026-03-15T09:30:00.000000"))
  say "setFormat" dtp~setFormat("XX 'quarter, from' MMM d',' yyyy 'at' HH':'mm")
  self~newDateTimePicker(11)~setDateTime(.DateTime~fromIsoDate("2026-07-04T12:00:00.000000"))
  self~newDateTimePicker(12)~setDateTime(.DateTime~fromIsoDate("2026-01-31T00:00:00.000000"))
  self~newStatic(30)~setText("set")
::method onFormatQuery unguarded
  use arg field, size, id, hwnd, code, dtp
  say "formatQuery" field size~class~id "code" code dtp~class~id
  size~width = 40
  return 0
::method onFormat unguarded
  expose quarter
  use arg field, dt, id, hwnd, code, dtp
  say "format" field dt~isoDate~left(16) "code" code
  return "Q" || quarter
::method onWmKeyDown unguarded
  expose quarter
  use arg field, dt, vKey, id, hwnd, code, dtp
  say "keyDown" field dt~isoDate~left(10) "key" vKey "code" code
  if vKey == 38 then quarter = quarter // 4 + 1
  else if vKey == 40 then quarter = (quarter + 2) // 4 + 1
  else return dt
  return dt~addDays(quarter - 1)~addDays(-(quarter - 1)) ~addSeconds(1)
::method onChange unguarded
  use arg dt, valid, id, hwnd, code, dtp
  if valid then say "change" id dt~isoDate~left(19) "code" code
  else say "change" id "no date"
::method onUserString unguarded
  use arg dt, text, id, hwnd, code, dtp
  say "userString" text dt~isoDate~left(10) "code" code
  if text == "none" then return dt
  parse var text m "/" d "/" y
  if \y~datatype("W") then return dt
  return .DateTime~fromIsoDate(y"-"m~right(2, 0)"-"d~right(2, 0)"T12:00:00.000000")
::method onDrop unguarded
  use arg id, hwnd, code, dtp
  say "drop" id "code" code dtp~class~id
::method onFocus unguarded
  use arg id, hwnd, code, dtp
  say "focus" id "code" code dtp~class~id
::method onCheck unguarded
  d10 = self~newDateTimePicker(10)~getDateTime
  d11 = self~newDateTimePicker(11)~getDateTime
  d12 = self~newDateTimePicker(12)~getDateTime
  if d12 == .nil then d12 = ".nil"
  else d12 = d12~isoDate~left(10)
  say "check" d10~isoDate~left(19) d11~isoDate~left(10) d12
  self~newStatic(30)~setText("checked")
