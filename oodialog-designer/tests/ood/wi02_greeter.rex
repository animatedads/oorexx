/* wi02_greeter.rex -- a Wire Button and TextInput on the ooDialog renderer:
   the name typed reaches the model (Changed), Click reaches the behaviour
   bound as the Builder binds, and the behaviour's answer reaches a Label
   and a Document through the model's projection.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Wire's runtime: ChatGPT.  This test: Claude
   (Opus 5.5).                                                               */
app = greeter("greeter.wire", .OodWireRenderer~new)
app~run
m = app~model
say "name:" m~elementProperty("name", "value")
say "answer:" m~elementProperty("answer", "text")
say "log:" m~elementProperty("log", "value")~changeStr("0a"x, " | ")
say "wi02 ended"
return 0
::requires "GreeterBehaviour.cls"
::requires "OodWireRenderer.cls"
