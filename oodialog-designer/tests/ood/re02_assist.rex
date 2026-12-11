/* re02_assist.rex -- OodRichEdit's completion and tooltips in a real dialog:
   an ooRexx editor (oodUseRexx), typed into by the platform's keyboard.
   Its .steps type  This = .stri, Enter, ~n, Tab  and check the list took
   them; F1 shows a tooltip.  The program prints the text and the tooltip at
   OK, for its .expect.  Same steps on ooDialog/WASM and the Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
dlg = .AssistDemo~new
dlg~execute("SHOWTOP")
return 0

::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"
::requires "OodEditRexx.cls"

::class AssistDemo subclass UserDialog inherit OodRichEditHost
::method cancel unguarded              -- Escape: the editors first
  if self~richEditTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 300, 150, "OodRichEdit: completion and tooltips", "CENTER")
::method defineDialog
  self~defineRichEdit(100, 101, 5, 5, 290, 120, "code")
  self~createPushButton(IDOK, 240, 130, 55, 14, "DEFAULT", "OK")
::method initDialog
  expose code
  code = self~richEdit(100, 101)
  call oodUseRexx code
  code~setText("")
  code~proxy~focus
::method ok
  expose code
  say "text:" code~text~changeStr("0a"x, " | ")
  tip = "none"
  if code~tip \== .nil then tip = code~tip~text~word(1) code~tip~text~word(2)
  say "tooltip:" tip
  return self~ok:super
