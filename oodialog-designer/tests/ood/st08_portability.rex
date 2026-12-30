/* st08_portability.rex -- Code, Portability... in the native designer: a
   design whose event uses the Windows clipboard and the Windows version,
   and the report that says what Linux and the page have instead.  One set
   of steps for ooDialog/WASM and the Linux Qt6 renderer.  The plugins (v0.80): OOD_PLUGINS, or
   plugins/ beside the studio, as on the page a user has.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
.OodUi~use("")
d = .OodDesign~new("Clip")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setEventCode(b, "CLICKED", "cb = .WindowsClipboard~new" || "0a"x || "cb~copy(SysWinVer())")
s = .stream~new("st08_clip.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st08_clip.rex")
studio~execute("SHOWTOP")
say "st08 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method onPortability unguarded
  forward class (super) continue
  say "status:" self~newStatic(self~IDSTAT)~getText
