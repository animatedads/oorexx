/* t45: files dropped from the desktop (v0.38.0, an addition: upstream ooDialog has no file
   drop).  The dialog connects connectDropFiles; the steps drop a text file and a binary file
   of 2,000,000 bytes (three pieces on the way in) on the edit, one file on the dialog's own
   area, one through a renderer that gives real file names (dropPath: the name is given and
   no copy is made), and, after disconnectDropFiles, one more that must not arrive.

   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .DropDlg~new
d~execute("SHOWTOP")
say "t45 ended"
::requires "ooDialog.cls"
::class DropDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 220, 120, "Drop files here")
  self~connectDropFiles("onDrop")
::method defineDialog
  self~createEdit(100, 10, 10, 120, 60, "MULTILINE")
  self~createStaticText(101, 10, 80, 200, 12, "", "nothing yet")
  self~createPushButton(102, 140, 10, 70, 14, , "Stop drops", "onStop")
  self~createPushButton(1, 160, 100, 50, 14, "DEFAULT", "Close")
::method onStop unguarded
  say "disconnect" self~disconnectDropFiles
::method onDrop unguarded
  use arg files, point, id
  say "drop on" id "at" point~x point~y "files" files~items
  do f over files
    s = .stream~new(f)
    s~open("READ")
    data = s~charIn(1, s~chars)
    s~close
    if f~right(4) == ".bin" then do
      expect = xrange("00"x, "FF"x)~copies(7813)~left(2000000)
      say "  " f data~length "bytes, as sent:" (data == expect)
    end
    else say "  " f data~length "bytes:" data
  end
  self~newStatic(101)~setText("dropped" files~items "on" id)
