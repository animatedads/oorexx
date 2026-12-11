/* t34: MonthCalendar~getGridInfo and dimBitmap */
dlg = .Grid~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"

::class Grid subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 240, 150, "Grid info")
::method defineDialog
  self~createMonthCalendar(10, 5, 5, 150, 110)
  self~createBitmapButton(11, 165, 5, 60, 50, "FRAME", "Cake", onCake, "bmp\cake.bmp")
  self~createPushButton(12, 165, 60, 60, 14, , "Run", onRun)
  self~createStaticText(13, 165, 80, 70, 10, , "")
  self~createPushButton(IDCANCEL, 180, 130, 50, 14, , "Close")
::method initDialog
  self~newMonthCalendar(10)~date = .DateTime~fromStandardDate("20261118")
::method onCake unguarded
  return 0
::method one
  use arg part, what, row, col
  mc = self~newMonthCalendar(10)
  info = .directory~new
  info["PART"] = part
  info["WHAT"] = what
  if arg(3, "E") then info["ROW"] = row
  if arg(4, "E") then info["COL"] = col
  ok = mc~getGridInfo(info)
  line = part ok
  if info["STARTDATE"] \== .nil then line = line info["STARTDATE"]~standardDate info["ENDDATE"]~standardDate
  if info["NAME"] \== .nil then line = line "[" || info["NAME"] || "]"
  if info["SELECTED"] \== .nil then line = line "selected" info["SELECTED"]
  r = info["RECT"]
  if r \== .nil then line = line "rect" (r~right > r~left) (r~bottom > r~top)
  say line
  return info
::method onRun unguarded
  self~one("CONTROL", "DATE RECT")
  self~one("CALENDAR", "DATE NAME")
  self~one("HEADER", "NAME RECT")
  self~one("BODY", "DATE")
  self~one("ROW", "DATE", 1)
  self~one("ROW", "DATE", 6)
  self~one("ROW", "DATE", 7)
  cell = self~one("CELL", "DATE NAME RECT", 4, 4)
  self~one("CELL", "DATE NAME", 1, 1)
  self~one("CELL", "DATE", 3, 4)
  self~one("NEXT", "RECT")
  self~one("FOOTER", "RECT")
  row = self~one("ROW", "RECT", 4)
  body = self~one("BODY", "RECT")
  say "inside" (cell["RECT"]~left >= row["RECT"]~left) (cell["RECT"]~right <= row["RECT"]~right) (row["RECT"]~top >= body["RECT"]~top) (row["RECT"]~bottom <= body["RECT"]~bottom)
  info = .directory~new
  info["PART"] = "CELL"; info["WHAT"] = "DATE"; info["ROW"] = 1; info["COL"] = 1; info["INDEX"] = 2
  say "second calendar" self~newMonthCalendar(10)~getGridInfo(info)
  bmp = self~loadBitmap("bmp\cake2.bmp")
  say "dim" self~dimBitmap(11, bmp, 40, 30) self~dimBitmap(13, bmp, 40, 30) self~dimBitmap(11, "0x0000000000000001", 40, 30)
  self~newStatic(13)~setText("done")
