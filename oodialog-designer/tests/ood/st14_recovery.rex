/* st14_recovery.rex -- autosave in the native studio (v0.56): a change is kept
   in <file>.recovery soon after it is made; the designer ended without saving
   keeps it; started again, the designer says unsaved work is kept, and File >
   Recover unsaved work brings it back; saved, the recovery file goes.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                          */
.OodUi~use("")
nl = "0a"x
d = .OodDesign~new("Keep")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Go")
d~setEventCode(b, "CLICKED", "say 'one'" || nl || "say 'two'")
s = .stream~new("st14_keep.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
call SysFileDelete "st14_keep.rex.recovery"
studio = .OodStudio~new("st14_keep.rex")
studio~execute("SHOWTOP")
say "kept after the first run:" SysFileExists("st14_keep.rex.recovery")
call SysSleep 1                                -- (the recovery file newer than the design by a clear second)
call SysSetFileDateTime "st14_keep.rex.recovery"
studio = .OodStudio~new("st14_keep.rex")
studio~execute("SHOWTOP")
say "kept after saving:" SysFileExists("st14_keep.rex.recovery")
d = .OodDesign~fromSource(.stream~new("st14_keep.rex")~charIn(1, .stream~new("st14_keep.rex")~chars))
say "code:"
say d~getEventCode("btn1", "CLICKED")
say "st14 ended"
return 0
::requires "OodStudio.cls"
