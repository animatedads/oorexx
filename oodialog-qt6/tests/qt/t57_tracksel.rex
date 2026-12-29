/* t57: a track bar's selection range (v0.37.0).  With ENABLESELRANGE the range set by initSelRange, setSelStart
   and TBM_SETSELEND is drawn in the channel, as Windows; without the style it is kept and nothing is drawn.
   Two of upstream's TrackBar methods are not used, because they fail on every platform (DialogControls.cls):
   selRange answers "sr~start sr~end", and start is Object's method (Error 88.901); setSelEnd(max) sends the unset
   variable min.  The test reads the range with getSelRange and sends TBM_SETSELEND by number.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-29. */
d = .TrackSelDlg~new
ret = d~execute("SHOWTOP")
say "t57 ended" ret
return 0
::requires "ooDialog.cls"
::class TrackSelDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 200, 90, "Track bar selection")
::method defineDialog
  self~createTrackBar(100, 5, 5, 190, 20, "AUTOTICKS ENABLESELRANGE")
  self~createTrackBar(101, 5, 30, 190, 20, "AUTOTICKS")
  self~createPushButton(200, 5, 70, 50, 14, "", "Narrow", onNarrow)
  self~createPushButton(201, 60, 70, 50, 14, "", "Clear", onClear)
  self~createPushButton(IDOK, 145, 70, 50, 14, "DEFAULT", "OK")
::method initDialog
  do id = 100 to 101
    t = self~newTrackBar(id)
    t~initRange(0, 100); t~setTickFrequency(10); t~pos = 10
    t~initSelRange(30, 70, .true)
    say id "range" self~sel(t)
  end
::method onNarrow
  t = self~newTrackBar(100)
  t~setSelStart(40)
  t~sendWinIntMsg(1036, 1, 60)             -- TBM_SETSELEND
  say "narrowed" self~sel(t)
::method onClear
  t = self~newTrackBar(100)
  t~clearSelRange
  say "cleared" self~sel(t)
::method sel
  use arg t
  r = t~getSelRange
  return r~at("START") r~at("END")
