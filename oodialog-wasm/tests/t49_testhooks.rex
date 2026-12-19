/* t49: upstream's debugging hooks (the test methods, zTest and routineTest),
   ported in v0.40.0: each prints what upstream prints off Windows and answers
   what upstream answers.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
say "t49 dlgutil" .DlgUtil~test
say "t49 routine" filespec("name", routineTest())
say "t49 button class" .Button~test
d = .Hooks~new
d~create(10, 10, 200, 100, "Hooks")
d~execute("SHOWTOP")
say "t49 ended"
::requires "ooDialog.cls"

::class Hooks subclass UserDialog
::method defineDialog
  self~createListView(100, 5, 5, 90, 40, "REPORT")
  self~createTreeView(101, 100, 5, 90, 40)
  self~createPushButton(102, 5, 50, 60, 14, , "Push")
  self~createPushButton(1, 140, 80, 50, 14, "DEFAULT", "Ok")
::method initDialog
  say "t49 dialog" self~test
  say "t49 list" self~newListView(100)~zTest
  say "t49 tree" self~newTreeView(101)~test
  stem.3.text = "three"
  say "t49 button" self~newPushButton(102)~test(stem.)
  inner = .stem~new
  inner["TEXT"] = "deep"
  stem2.3 = inner
  say "t49 button" self~newPushButton(102)~test(stem2.)
  say "t49 mouse" .Mouse~new(self)~test
