/* st27_error.rex -- (v0.88) a mistake in an event's code: after Run the studio
   opens that event at that line and says both; first an error while the
   dialog runs, then a program that cannot be read.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
nl = "0a"x
d = .OodDesign~new("Oops")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Divide")
d~setEventCode(b, "CLICKED", "a = 1" || nl || "b = a / 0" || nl || "say b")
c = d~addControl("PUSHBUTTON", 20, 50)
d~setProp(c, "text", "Close")
d~setProp(c, "role", "CANCEL")
s = .stream~new("st27_oops.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st27_oops.rex")
studio~execute("SHOWTOP")
say "st27 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method showError unguarded
  use strict arg src, said
  forward class (super) continue
  .stdout~lineout("open:" self~codeTarget~makeString("L", " ") "caret on line" self~editor~buffer~posOf(self~editor~sel~caret)[1])
