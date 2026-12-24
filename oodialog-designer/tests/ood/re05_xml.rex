/* re05_xml.rex -- Muse's XML language and completion (src/OodEditXml.cls) in the real
   OodRichEdit, typed into by the platform's keyboard: the editor is made a
   XML one with oodUseXml, the steps type and take a proposal, and the program
   prints the text at OK, for its .expect.  Same steps on ooDialog/WASM and
   the Qt6 renderer.  Architecture: Tom Dyer.  XML design and code: Muse
   (Meta Muse).  Editor and this test: Claude (Opus 5.5).                    */
dlg = .LangDemo~new
dlg~execute("SHOWTOP")
return 0
::requires "ooDialog.cls"
::requires "OodRichEditDlg.cls"
::requires "OodEditXml.cls"
::class LangDemo subclass UserDialog inherit OodRichEditHost
::method cancel unguarded              -- Escape: the editor first
  if self~richEditTookEscape then return 0
  forward class (super)
::method init
  forward class (super) continue
  self~create(10, 10, 300, 150, "OodRichEdit: XML (Muse)", "CENTER")
::method defineDialog
  self~defineRichEdit(100, 101, 5, 5, 290, 120, "code")
  self~createPushButton(IDOK, 240, 130, 55, 14, "DEFAULT", "OK")
::method initDialog
  expose code
  nl = "0a"x
  code = self~richEdit(100, 101)
  say "language:" oodUseXml(code)~name
  code~setText("<order id=""7"">" || nl || "  <line qty=""2"">tea</line>")
  -- the steps put the caret at the end (Control+End)
  code~proxy~focus
::method ok
  expose code
  say "text:" code~text~changeStr("0a"x, " | ")
  return self~ok:super
