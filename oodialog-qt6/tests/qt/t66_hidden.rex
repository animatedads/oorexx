/* t66_hidden.rex -- v0.48.0: what is drawn on a button goes when the button is hidden, and comes back with it,
   where the button is by then.
   Found by the Designer chat (REQ-00018917).
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  2 Jan 2027.
   Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
.Hidden~new~execute("SHOWTOP")
say "done"
::requires "ooDialog.cls"
::class Hidden subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 200, 120, "t66 hidden")
::method defineDialog
  self~createPushButton(100, 10, 10, 80, 30, "OWNER", "picture", onPicture)
  self~createPushButton(101, 110, 10, 60, 14, , "Hide", onHide)
  self~createPushButton(102, 110, 28, 60, 14, , "Show", onShow)
  self~createPushButton(103, 110, 46, 60, 14, , "Move", onMove)
  self~createStaticText(120, 110, 84, 80, 10, , "")
  self~createPushButton(IDCANCEL, 110, 100, 60, 14, , "Close")
::method initDialog
  expose bt
  bt = self~newPushButton(100)
  self~connectDraw(100, onDraw)
  self~newStatic(120)~setText("ready")
::method onDraw unguarded
  expose bt
  say "drawn in" bt~clientRect~right "x" bt~clientRect~bottom
  dc = bt~getDC
  brush = bt~createBrush(255)                               -- red
  bt~fillRect(dc, bt~clientRect, brush)
  bt~deleteObject(brush)
  bt~freeDC(dc)
  return 1
::method onPicture unguarded
::method onHide unguarded
  expose bt
  bt~hide; self~say1("hidden")
::method onShow unguarded
  expose bt
  bt~show; self~say1("shown")
::method onMove unguarded
  expose bt
  bt~hide; bt~moveTo(.Point~new(18, 110)); bt~show; self~say1("moved")
::method say1 private unguarded
  use arg what
  self~newStatic(120)~setText(what); say what
