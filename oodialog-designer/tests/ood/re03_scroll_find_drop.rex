/* re03_scroll_find_drop.rex -- OodRichEdit in a real dialog: scroll bars kept
   in step, search and replace from the find bar, and the selection dragged
   from one editor into another.  The program prints what it finds, for its
   .expect.  Same steps on ooDialog/WASM and the Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
dlg = .ScrollFindDrop~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"

::class ScrollFindDrop subclass UserDialog inherit OodRichEditHost
::method cancel unguarded              -- Escape: the editors first
  if self~richEditTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 300, 190, "OodRichEdit: scrolling, find, drop", "CENTER")
::method defineDialog
  self~defineRichEdit(100, 101, 5, 5, 290, 90, "code", 102, 103)
  self~defineRichEdit(110, 111, 5, 100, 290, 60, "notes", 112)
  self~createPushButton(120, 5, 170, 55, 14, , "Probe", "probe")
  self~createPushButton(IDOK, 240, 170, 55, 14, "DEFAULT", "OK")
::method initDialog
  expose code notes
  code = self~richEdit(100, 101, 102, 103)
  lines = .array~of("first line here")
  do i = 2 to 40
    t = "line" i
    if i <= 4 then t = t "old"
    lines~append(t)
  end
  code~setText(lines~makeString("L", "0a"x))
  notes = self~richEdit(110, 111, 112)
  notes~setText("")
  code~proxy~focus
::method probe
  expose code
  v = code~view                          -- rows differ by platform (font metrics): the last line is what counts
  say "probe: last line in view" (v~topLine + v~rows - 1) "bar in step" (self~newScrollBar(102)~getPos = v~topLine - 1)
::method ok
  expose code notes
  say "code: first [" || code~buffer~line(1) || "] new" code~text~countStr("new") "old" code~text~countStr("old")
  say "notes: [" || notes~text || "]" notes~buffer~originAt(1)
  say "bar at the end: top" code~view~topLine "bar" self~newScrollBar(102)~getPos
  return self~ok:super
