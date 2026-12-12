/* st05_project.rex -- the native designer's counterparts of the page's
   panels: the open event on its own thread, Insert an action, a form
   variable, the Program view, and an example opened.  One set of steps for
   ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
nl = "0a"x
d = .OodDesign~new("Till")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setEventCode(b, "CLICKED", "say 'rang'")
s = .stream~new("st05_till.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
ex = .OodDesign~new("Calc")                -- the example the test offers (the page's tree has no site/)
ex~addControl("EDIT", 10, 10)
s = .stream~new("Calculator.rex")
s~open("WRITE REPLACE"); s~charOut(ex~generate); s~close
studio = .TestStudio~new("st05_till.rex")
studio~exampleFolder = ""
studio~execute("SHOWTOP")
say "st05 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method onExample unguarded
  d = self~design
  self~commitCode
  say "thread:" d~getEventThread("btn1", "CLICKED")
  say "code:" d~getEventCode("btn1", "CLICKED")~changeStr("0a"x, " | ")
  say "variables:" d~varNames~changeStr("09"x, "=")
  forward class (super) continue
  say "opened:" self~design~getProp("form", "name") "path:" self~path "dirty:" self~dirty
