/* st02_code.rex -- the native designer, phase 2: a control's event code in
   the code editor, with one set of steps for ooDialog/WASM and the Linux
   Qt6 renderer.  A double click on the form's button opens its CLICKED code;
   the steps type a line, save from the File menu and leave.  The program
   prints the tree and the code read back from the saved file.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
.OodUi~use("")
d = .OodDesign~new("Order")
b = d~addControl("PUSHBUTTON", 100, 80)
d~setProp(b, "text", "OK")
d~setMethod("total", "return 42")
s = .stream~new("st02_order.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st02_order.rex")
studio~execute("SHOWTOP")
s = .stream~new("st02_order.rex"); s~open("READ"); text = s~charIn(1, s~chars); s~close
r = .OodDesign~fromSource(text)
say "read back: btn1 CLICKED [" || r~getEventCode("btn1", "CLICKED")~changeStr("0a"x, "|") || "]"
say "read back: method total [" || r~getMethod("total") || "]"
say "st02 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method cancel unguarded
  say "tree has" self~treeMap~items "nodes; open:" self~codeTarget~makeString("L", " ")
  return self~cancel:super
