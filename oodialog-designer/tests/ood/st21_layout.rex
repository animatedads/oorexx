/* st21_layout.rex -- code layout in the studio (v0.63): an event's code
   written with no indentation; Code > Lay out this code lays it out with the
   designer's own layout; Code > Code layout... shows the layouts, and the
   first (Capitals) is made the project's; Code > Lay out all the form's code
   lays out every event and method with it.  One set of steps for
   ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
.OodUi~use("")
call value "OOD_LAYOUT", "", "ENVIRONMENT"
call value "HOME", directory(), "ENVIRONMENT"            -- (no one's own choice: the designer's, until the project has one)
d = .OodDesign~new("Till")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Count")
d~setEventCode(b, "CLICKED", "do i = 1 to 3" || "0a"x || "if i = 2 then" || "0a"x || "say 'two'" || "0a"x || "end")
d~setMethod("total", "n = 0" || "0a"x || "do i = 1 to 3" || "0a"x || "n = n + i" || "0a"x || "end" || "0a"x || "return n")
s = .stream~new("st21_till.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .OodStudio~new("st21_till.rex")
studio~execute("SHOWTOP")
say "project layout:" studio~project~layout
say "event:" studio~design~getEventCode("btn1", "CLICKED")~changeStr("0a"x, " | ")
say "method:" studio~design~getMethod("total")~changeStr("0a"x, " | ")
say "st21 ended"
return 0
::requires "OodStudio.cls"
