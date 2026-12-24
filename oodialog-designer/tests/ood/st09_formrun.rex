/* st09_formrun.rex -- the page's form and run features in the native
   studio (v0.52): the menu bar drawn from the menu items, the tray of
   timers and menu items, code marks (a click opens the code), a text too
   long for its button marked; a run whose say lines reach the output pane,
   stopped from Run > Stop; Code/Graph/Both; a trace's steps on the slider.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
d = .OodDesign~new("Shop")
d~setProp("form", "w", 200); d~setProp("form", "h", 100)
m1 = d~addControl("MENUITEM", 0, 0); d~setProp(m1, "popup", "&File"); d~setProp(m1, "text", "&Open")
tm = d~addControl("TIMER", 0, 0); d~setProp(tm, "interval", 5)
b = d~addControl("PUSHBUTTON", 20, 20); d~setProp(b, "w", 50)
d~setEventCode(b, "CLICKED", "say 'rang'")
l = d~addControl("PUSHBUTTON", 20, 50); d~setProp(l, "w", 30); d~setProp(l, "text", "A label far too long for it")
d~setEventCode("form", "INIT", "say 'opened from the run'" || "0a"x || "say 'second line'" || "0a"x || "if .local['ST09.LOOP'] == 1 then do forever" || "0a"x || "  call SysSleep 0.05" || "0a"x || "end")
s = .stream~new("st09_shop.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
.local["ST09.LOOP"] = 0
studio = .TestStudio~new("st09_shop.rex")
studio~execute("SHOWTOP")
say "output:" studio~outputSeen~strip("T", "0a"x)~strip("T", "0d"x)~strip("T", "0a"x)~changeStr("0d0a"x, " | ")~changeStr("0a"x, " | ")
say "too long:" studio~canvas~overflowIds~makeString("L", " ")
say "slider steps:" studio~sliderMax
say "st09 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::attribute outputSeen
::attribute sliderMax
::method canvasMarkChosen unguarded
  use arg cv, id
  say "mark:" id
  forward class (super)
::method canvasTrayChosen unguarded
  use arg cv, id
  say "tray:" id
  forward class (super)
::attribute runs
::method onRun unguarded                    -- (the test) the second run loops before its window shows: Stop ends it
  if self~runs == "RUNS" then self~runs = 0
  self~runs = self~runs + 1
  .local["ST09.LOOP"] = (self~runs = 2)
  forward class (super)
::method onTrace unguarded
  .local["ST09.LOOP"] = 0
  forward class (super)
::method onExit unguarded
  self~outputSeen = self~newEdit(self~IDOUT)~getText
  self~sliderMax = self~newTrackBar(self~IDSLIDE)~getMax
  forward class (super)
