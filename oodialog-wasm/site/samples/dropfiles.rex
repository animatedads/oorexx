/* Drop files: drag files from the desktop onto this dialog (v0.38.0).  connectDropFiles is
   an addition of the port: upstream ooDialog has no file drop.  In the browser the files are
   copied into ooRexx's file system, under /drop/N/; the list shows each copy's name and size,
   the edit the first lines of the last text file dropped.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .DropFilesDemo~new
d~execute("SHOWTOP")
::requires "ooDialog.cls"
::class DropFilesDemo subclass UserDialog
::method init
  forward class (super) continue
  self~create(20, 20, 260, 180, "Drop files here")
  self~connectDropFiles("onDrop")
::method defineDialog
  self~createStaticText(-1, 8, 6, 244, 10, "", "Drag files from your desktop onto this dialog.")
  self~createListBox(100, 8, 20, 244, 60, "VSCROLL")
  self~createEdit(101, 8, 86, 244, 66, "MULTILINE VSCROLL READONLY")
  self~createStaticText(102, 8, 160, 180, 10, "", "Nothing dropped yet.")
  self~createPushButton(1, 202, 158, 50, 14, "DEFAULT", "Close")
::method onDrop unguarded
  use arg files, point, id
  list = self~newListBox(100)
  shown = .false
  do f over files
    size = stream(f, "C", "QUERY SIZE")
    list~add(f "(" || size "bytes)")
    if \shown then if size > 0 then do
      s = .stream~new(f)
      s~open("READ")
      head = s~charIn(1, min(size, 2000))
      s~close
      if head~verify(xrange("00"x, "08"x) || "0E0F"x || xrange("10"x, "1F"x), "M") == 0 then do
        self~newEdit(101)~setText(head~changeStr("0d0a"x, "0a"x)~changeStr("0a"x, "0d0a"x))
        shown = .true
      end
    end
  end
  where = "the dialog"
  if id \== 0 then where = "control" id
  self~newStatic(102)~setText(files~items "file(s) dropped on" where "at" point~x"," point~y)
