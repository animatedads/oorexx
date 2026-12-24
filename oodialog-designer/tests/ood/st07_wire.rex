/* st07_wire.rex -- the designer's studio opens a Wire application (File >
   Open a Wire application) in the Wire studio, whose class it loads only
   then.  One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
-- unsaved work another test left would be the first thing the studio says (v0.81)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
call SysFileDelete tmp"/ood-designer-untitled.recovery"
studio = .TestStudio~new
studio~execute("SHOWTOP")
say "st07 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method onWire unguarded                  -- the file chosen without the file dialog
  say "opened:" self~openWire("greeter.wire")
