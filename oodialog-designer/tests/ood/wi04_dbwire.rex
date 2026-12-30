/* wi04_dbwire.rex -- a Wire application fed from a database, in the Wire
   studio: its list is the table per of the database ent (made from ent.sql
   beside it at Run), its data settings shown in the property grid, and a
   person chosen reaches the committed behaviour by the row's identity.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
d = .OodWireDesign~fromFile("people.wire")
s = .OodWireStudio~new(d)
s~execute("SHOWTOP")
if s~lastApp \== .nil then say "chosen:" s~lastApp~model~elementProperty("chosen", "text")
say "ent made:" SysIsFileDirectory("ent")
say "wi04 ended"
return 0
::requires "OodWireStudio.cls"
