/* t68_gotfocus.rex -- v0.49.0: GOTFOCUS and LOSTFOCUS of an edit, a many-line edit, a button, a list box and a combo box, in
   order; Enter in an edit is no loss; a list that drops down is none.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  2 Jan 2027.
   Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
.Focus~new~execute("SHOWTOP")
say "done"
::requires "ooDialog.cls"
::class Focus subclass UserDialog
::method init
  forward class (super) continue
  self~noAutoDetection
  self~create(30, 30, 200, 130, "t68 focus")
::method defineDialog
  self~createEdit(101, 10, 10, 80, 12)
  self~createEdit(102, 10, 28, 80, 30, "MULTILINE")
  self~createPushButton(103, 10, 64, 50, 14, "NOTIFY", "Button")
  self~createListBox(104, 110, 10, 80, 40, "NOTIFY")
  self~createComboBox(105, 110, 64, 80, 60, "LIST")
  self~createStaticText(110, 10, 90, 180, 10, , "")
  self~createPushButton(IDOK, 86, 110, 50, 14, "DEFAULT", "OK")
  self~createPushButton(IDCANCEL, 140, 110, 50, 14, , "Close")
::method initDialog
  do what over .array~of("one", "two"); self~newListBox(104)~add(what); self~newComboBox(105)~add(what); end
  do what over .array~of("GOTFOCUS", "LOSTFOCUS")
    do id over .array~of(101, 102); self~connectEditEvent(id, what, what); end
    self~connectButtonEvent(103, what, what)
    self~connectListBoxEvent(104, what, what)
    self~connectComboBoxEvent(105, what, what)
  end
  self~newStatic(110)~setText("ready")
::method gotfocus unguarded;  use arg wp; say "got" self~name(wp)
::method lostfocus unguarded; use arg wp; say "lost" self~name(wp)
::method name private unguarded
  use arg wp
  return word("edit lines button list combo", .DlgUtil~loWord(wp) - 100)
::method ok unguarded
  say "Enter"
  return 0
