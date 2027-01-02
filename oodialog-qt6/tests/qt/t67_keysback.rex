/* t67_keysback.rex -- v0.49.0: when a modal dialog closes, the dialog in front has the keyboard again, and the control that
   had it before; a program that gives it to another control is obeyed.  Found by the Designer chat (REQ-00019247).
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  2 Jan 2027.
   Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
.Front~new~execute("SHOWTOP")
say "done"
::requires "ooDialog.cls"
::class Front subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 200, 100, "t67 front")
::method defineDialog
  self~createEdit(101, 10, 10, 180, 12)
  self~createEdit(102, 10, 28, 180, 12)
  self~createStaticText(110, 10, 46, 180, 10, , "")
  self~createPushButton(120, 10, 64, 50, 14, , "Ask", onAsk)
  self~createPushButton(121, 66, 64, 60, 14, , "Ask, second", onSecond)
  self~createPushButton(IDCANCEL, 140, 64, 50, 14, , "Close")
::method initDialog
  self~noAutoDetection
  self~newStatic(110)~setText("ready")
::method ask private unguarded
  use arg second, what
  .Question~new~execute("SHOWTOP")
  if second then self~newEdit(102)~assignFocus
  self~newStatic(110)~setText(what); say what
::method onAsk unguarded;    self~ask(.false, "asked")
::method onSecond unguarded; self~ask(.true, "asked, second")
::method cancel unguarded
  say "first ["self~newEdit(101)~getText"] second ["self~newEdit(102)~getText"]"
  forward class (super)
::class Question subclass UserDialog
::method init
  forward class (super) continue
  self~create(60, 60, 100, 50, "t67 question")
::method defineDialog
  self~createEdit(201, 10, 8, 80, 12)
  self~createPushButton(IDOK, 10, 28, 50, 14, "DEFAULT", "Fine")
