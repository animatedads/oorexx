/* re01_editor.rex -- OodRichEdit in a real dialog: two editors on one form,
   a Rexx one and a CRM note under guards.  Its .steps type into both
   through the platform's own keyboard; the program prints what each holds
   and the note's verdict at OK, for its .expect.  Run by ooDialog/WASM's
   tools/oodtest.py (--tree the designer's src) and by the Qt6 renderer's
   runner, with the same steps.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
dlg = .EditorDemo~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"

::class EditorDemo subclass UserDialog inherit OodRichEditHost
::method cancel unguarded              -- Escape: the editors first
  if self~richEditTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 300, 200, "OodRichEdit: code and a CRM note", "CENTER")
::method defineDialog
  self~createStaticText(-1, 5, 3, 290, 8, , "Rexx")
  self~defineRichEdit(100, 101, 5, 12, 290, 70, "code")
  self~createStaticText(-1, 5, 86, 290, 8, , "CRM case note (internal)")
  self~defineRichEdit(110, 111, 5, 95, 290, 60, "note")
  self~createStaticText(120, 5, 160, 230, 16, , "")
  self~createPushButton(121, 240, 160, 55, 14, , "Check", "check")
  self~createPushButton(IDOK, 240, 180, 55, 14, "DEFAULT", "OK")
::method initDialog
  expose code note
  code = self~richEdit(100, 101)
  code~lang = .OodRexxLanguage~new
  code~setText("say 'hi'" || "0a"x || "exit")
  note = self~richEdit(110, 111)
  ctx = .OodFieldContext~new("crm.case-note", "internal", "worker7")
  chain = .OodGuardChain~new
  chain~add(.OodTermGuard~new(.array~of("douchebag")))
  chain~add(.OodCommitmentGuard~new)
  chain~add(.OodInstructionGuard~new)
  note~setGuards(chain, ctx)
  code~proxy~focus
::method check
  expose note
  v = note~verdict("COMMIT")
  self~newStatic(120)~setText(v~decision":" v~codes)
::method ok
  expose code note
  say "code:" code~text~changeStr("0a"x, " | ")
  say "note:" note~text
  say "verdict:" note~verdict("COMMIT")~decision note~verdict("COMMIT")~codes
  say "note origins:" note~buffer~originsIn(1, note~buffer~length + 1)
  return self~ok:super
