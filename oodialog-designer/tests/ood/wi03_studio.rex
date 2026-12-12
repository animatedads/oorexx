/* wi03_studio.rex -- the Wire studio: the Greeter's button chosen in the
   tree, its Click event, behaviour typed into Wire's scaffold in OodRichEdit
   and committed through Wire's draft checks, run on the ooDialog renderer,
   a Label's text set in the property grid, and the design saved.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Wire's Builder: ChatGPT.  This test: Claude
   (Opus 5.5).                                                               */
d = .OodWireDesign~fromFile("greeter.wire")
s = .OodWireStudio~new(d)
s~execute("SHOWTOP")
do b over d~bindings
  say "bound:" b~makeString("L", " ")
end
say "answer:" d~propertiesOf("answer")[1][2]
if s~lastApp \== .nil then say "ran:" s~lastApp~model~elementProperty("answer", "text")
f = .stream~new("greeter_behaviour.cls")
do l over f~arrayIn
  if l~word(2) == "wire.bind" then say "saved:" l
end
f~close
say "wi03 ended"
return 0
::requires "OodWireStudio.cls"
