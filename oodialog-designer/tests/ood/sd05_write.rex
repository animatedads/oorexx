/* sd05_write.rex -- an RPG IV program written, run, stepped and kept as a test with the buttons of the view: New, Line, Run, Step, Test
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/sd05_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Shopfront"); p~addForm(d)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
.local["SD.PICKS"] = .queue~of("Programs (RPG, COBOL, CL, PL/I)")
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
do x over studio~project~docs; say x~file":" x~text~makeArray("0a"x)~items "lines," x~text~countStr("BAD") "BAD," x~text~countStr("DSPLY     42") "x 42"; end
say "sd05 ended"
return 0
::requires "OodStudio.cls"
-- Plugin views... chosen without its list's window, as in the designer's own tests (st20_views)
::class TestStudio subclass OodStudio
::method pickOne
  use strict arg title, names
  want = .local["SD.PICKS"]~pull; i = names~index(want); if i == .nil then i = 0
  if i = 0 then say "offered:" names~makeString("L", "; ")
  say "chosen:" want (i > 0)
  return i
