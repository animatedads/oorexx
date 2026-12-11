/* st01_studio.rex -- the native designer (OodStudio, phase 1) end to end,
   with one set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   A design with a button is written to st01_order.rex and opened.  The steps
   choose a check box in the palette and place it on the form, set its text
   in the property grid, move the button, save from the File menu and leave
   by File, Exit.  The program then prints the design and the saved file read
   back.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                 */
.OodUi~use("")
d = .OodDesign~new("Order")
d~setProp("form", "title", "Order")
b = d~addControl("PUSHBUTTON", 100, 80)
d~setProp(b, "text", "OK")
s = .stream~new("st01_order.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st01_order.rex")
studio~execute("SHOWTOP")
say "read back:"
s = .stream~new("st01_order.rex"); s~open("READ"); text = s~charIn(1, s~chars); s~close
call show .OodDesign~fromSource(text)
say "st01 ended"
return 0

show: procedure
  use arg design
  do c over design~controls
    say " " c~type c~name c~x c~y c~w c~h "["design~getProp(c~name, "text")"]"
  end
  return

::requires "OodStudio.cls"

::class TestStudio subclass OodStudio
::method cancel unguarded
  say "on leaving (dirty" self~dirty"):"
  call show self~design
  return self~cancel:super
::routine show
  use arg design
  do c over design~controls
    say " " c~type c~name c~x c~y c~w c~h "["design~getProp(c~name, "text")"]"
  end
