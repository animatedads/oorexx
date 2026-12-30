/* ns02_calendar -- the month calendar's default size (v0.79, Tom's report),
   for ooDialog/WASM and the Linux Qt6 renderer: at 148 x 100 units all of
   the calendar shows; the designer's action gives it the size it needs; the
   studio's form canvas draws the month (looked at in the shot).

   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                        */
d = .CalendarSize~new
d~execute("SHOWTOP")
say "ns02 ended"
::requires "ooDialog.cls"
::requires "OodDesigner.cls"
::requires "OodSurfaceDlg.cls"

::class CalendarSize subclass UserDialog inherit OodSurfaceHost
::method init
  expose w h
  forward class (super) continue
  k = .OodCatalog~kind("MONTHCALENDAR")
  w = k~w; h = k~h
  self~create(10, 10, 320, 240, "Month calendar", "CENTER")
::method defineDialog
  expose w h
  self~createMonthCalendar(103, 5, 5, w, h, "")
  self~createMonthCalendar(104, 160, 5, w, h, "")
  self~defineSurface(100, 5, 110, 240, 120, "canvas", 101)
  self~createPushButton(IDOK, 260, 220, 56, 14, "DEFAULT", "OK")
::method cal2 unguarded
  return self~newMonthCalendar(104)
::method initDialog
  expose w h
  say "default" w "x" h
  call fits "as made", self~newMonthCalendar(103), .false
  -- the action's own code, for the control cal2
  design = .OodDesign~new("T")
  c = design~addControl("MONTHCALENDAR", 0, 0); design~setProp(c, "name", "cal2")
  do line over design~actionsFor("cal2")~makeArray
    parse var line label "09"x code
    if label == "Give it the size it needs" then interpret code
  end
  call fits "after the action", self~cal2, .true
  model = .OodCanvasModel~new(w + 10, h + 10, "Form")
  model~add(.OodCanvasItem~new("calDay", "MONTHCALENDAR", 5, 5, w, h, ""))
  cv = .OodFormCanvas~new(model); cv~originX = 8; cv~originY = 28
  self~attachSurface(100, cv, 101)

::routine fits
  use strict arg what, cal, exact
  r = .Rect~new; cal~getMinRect(r); s = cal~getRealSize
  say what": all of it shows" (s~width >= r~right & s~height >= r~bottom)
  if exact then say what": no taller than it needs" (s~height = r~bottom)
