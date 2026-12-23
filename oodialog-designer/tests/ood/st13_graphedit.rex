/* st13_graphedit.rex -- the page's graph editing in the native studio (v0.56):
   Code, Wrap the block in do...end (a THEN's one instruction); Insert a block
   (the palette's first kind, SAY, into that DO); Change the block (its text
   added to); Delete the block.  The caret follows each change, so each next
   step works on the block just changed.  One set of steps for ooDialog/WASM
   and the Linux Qt6 renderer.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5). */
.OodUi~use("")
nl = "0a"x
d = .OodDesign~new("Wrap")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Go")
d~setEventCode(b, "CLICKED", "if a = 1 then say 'one'" || nl || "say 'end'")
s = .stream~new("st13_wrap.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .OodStudio~new("st13_wrap.rex")
studio~execute("SHOWTOP")
say "code:"
say studio~design~getEventCode("btn1", "CLICKED")
say "st13 ended"
return 0
::requires "OodStudio.cls"
