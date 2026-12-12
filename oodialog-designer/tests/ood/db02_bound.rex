/* db02_bound.rex -- a bound design (the People example: a Person over five
   tables) run from the designer's studio: the database plugin makes its
   database ent from ent.sql beside the design, the program finds its class
   and its database beside itself, and the person is shown.  One set of
   steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
studio = .OodStudio~new("People.rex")
studio~execute("SHOWTOP")
say "ent made:" SysIsFileDirectory("ent")
say "db02 ended"
return 0
::requires "OodStudio.cls"
