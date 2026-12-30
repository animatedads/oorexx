/* re06_markdown.rex -- Muse's Markdown language and completion
   (src/OodEditMarkdown.cls) in the real OodRichEdit, typed into by the
   platform's keyboard: the editor is made a Markdown one with
   oodUseMarkdown, the steps type and take a proposal, and the program
   prints the text at OK, for its .expect.  Same steps on ooDialog/WASM and
   the Qt6 renderer.  Architecture: Tom Dyer.  Markdown design and code:
   Muse (Meta Muse).  Editor and this test: Claude (Opus 5.5).               */
dlg = .LangDemo~new
dlg~execute("SHOWTOP")
return 0
::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"
::requires "OodEditMarkdown.cls"
::class LangDemo subclass UserDialog inherit OodRichEditHost
::method cancel unguarded              -- Escape: the editor first
  if self~richEditTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 300, 150, "OodRichEdit: Markdown (Muse)", "CENTER")
::method defineDialog
  self~defineRichEdit(100, 101, 5, 5, 290, 120, "code")
  self~createPushButton(IDOK, 240, 130, 55, 14, "DEFAULT", "OK")
::method initDialog
  expose code
  nl = "0a"x
  code = self~richEdit(100, 101)
  say "language:" oodUseMarkdown(code)~name
  code~setText("# Install" || nl || "Some text." || nl || "## Use it")
  -- the steps put the caret at the end (Control+End)
  code~proxy~focus
::method ok
  expose code
  say "text:" code~text~changeStr("0a"x, " | ")
  return self~ok:super
