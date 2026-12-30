/* st12_languages.rex -- the page's languages in the native studio (v0.55):
   Project, Strings: the languages set (en de), a key's German text set,
   exported for a translator; Project, Show in the next language: the form
   in German, and a run in German; Help, the designer's language: German.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
d = .OodDesign~new("Till")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "w", 60)
s = .stream~new("st12_till.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .OodStudio~new("st12_till.rex")
studio~execute("SHOWTOP")
say "languages:" studio~design~languages~makeString("L", " ")
say "de:" studio~design~stringIn("de", "btn1.text")
say "exported:" SysFileExists("Till_de.txt")
say "designer:" .OodUi~current~nlsLanguage
say "st12 ended"
return 0
::requires "OodStudio.cls"
