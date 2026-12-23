/* st03_trace.rex -- the native designer, phase 3: a breakpoint set on the
   caret's line, a trace run of the form in this interpreter, the program
   stopped at the breakpoint twice (Continue, then Run to the end), and the
   steps walked back afterwards.  One set of steps for ooDialog/WASM and the
   Linux Qt6 renderer.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  */
.OodUi~use("")
nl = "0a"x
d = .OodDesign~new("Sum")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Add")
d~setEventCode(b, "CLICKED", "n = 0" || nl || "do i = 1 to 3" || nl || "  n = n + i" || nl || "end" || nl || "say 'sum' n")
c = d~addControl("PUSHBUTTON", 20, 50)
d~setProp(c, "text", "Close")
d~setProp(c, "role", "CANCEL")
s = .stream~new("st03_sum.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st03_sum.rex")
studio~execute("SHOWTOP")
say "output:" studio~outputSeen~strip("T", "0a"x)~strip("T", "0d"x)
say "steps kept:" studio~sink~count "breakpoints:" studio~sink~breaksIn("on_btn1_clicked")~makeString("L", " ")
say "st03 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::attribute outputSeen
::method onExit unguarded
  self~outputSeen = self~newEdit(self~IDOUT)~getText
  forward class (super)
::method tracePaused unguarded
  use arg sink, n
  .stdout~lineout("paused at step" n "block" sink~steps[n]["NODE"])   -- (on the run's thread: its say goes to the output pane, v0.52)
  forward class (super)
::method showStep unguarded
  use arg n
  forward class (super) continue
  st = self~sink~steps[n]
  say "shown step" n "block" st["NODE"] st["VARS"]~makeString("L", " ") "(chart:" self~chart~graph~items "nodes)"
