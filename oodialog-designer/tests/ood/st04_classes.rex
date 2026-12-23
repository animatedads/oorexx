/* st04_classes.rex -- the native designer's class explorer: the form's own
   class chosen (its methods appear), its event method chosen (its code
   opens), then ooDialog's DlgUtil and a class method's signature.  One set
   of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
d = .OodDesign~new("Shop")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setEventCode(b, "CLICKED", "say 'bought'")
s = .stream~new("st04_shop.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st04_shop.rex")
studio~execute("SHOWTOP")
say "st04 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method onClasses unguarded
  use arg id, old, oldData, new
  forward class (super) continue
  w = self~classMap[new]
  if w \== .nil then do
    if w[1] == "METHOD" then say "chose" w[2]"~"w[3]["NAME"] "("w[3]["KIND"]")"
    else say "chose" w[1]~lower w[2]
  end
::method openCode unguarded
  use arg target
  forward class (super) continue
  say "opened" target~makeString("L", " ")
