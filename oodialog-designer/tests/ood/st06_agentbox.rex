/* st06_agentbox.rex -- the agent box in the native designer: an event's
   code asked about, a stand-in Codex (tests/fakeagent.rex) answering, the
   proposal applied, put back and applied again, a slow ask stopped, the
   design saved with the applied code.  Native only (the agents are
   programs this computer runs: not in a browser); on the Linux Qt6
   renderer.  OOD_PLUGINS: the plugins laid out (tools/plugins.rex), whose
   agentbox, common and estate/oorexx_logging_v0.7/src are on REXX_PATH.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
.OodUi~use("")
parse source . . me
here = filespec("location", me)
bin = SysTempFileName("/tmp/st06-bin-?????")
call SysMkDir bin
-- the stand-in: tests/fakeagent.rex, found on REXX_PATH (the runner runs this in a folder of its own)
from = SysSearchPath("REXX_PATH", "fakeagent.rex")
if from == "" then from = here"../fakeagent.rex"
s = .stream~new(from); s~open("read"); fake = s~charIn(1, s~chars); s~close
s = .stream~new(bin"/codex"); s~open("write replace"); s~charOut(fake); s~close
call SysChmod bin"/codex", "rwxr-xr-x"
call value "PATH", bin":"value("PATH", , "ENVIRONMENT"), "ENVIRONMENT"
call value "FAKEAGENT", "ok", "ENVIRONMENT"
d = .OodDesign~new("Till")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setEventCode(b, "CLICKED", "say 'broken'")
s = .stream~new("st06_till.rex")
s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st06_till.rex")
studio~execute("SHOWTOP")
say "saved:" .OodDesign~fromSource(charin("st06_till.rex", 1, chars("st06_till.rex")))~getEventCode("btn1", "CLICKED")~changeStr("0a"x, " | ")
say "st06 ended"
return 0
::requires "OodStudio.cls"
::requires "rxunixsys" LIBRARY
::class TestStudio subclass OodStudio
::method agentBoxStart unguarded
  forward class (super) continue
  if self~agentPlugin \== .nil then do
    self~agentPlugin~setSetting("cornerman.first", "0")
    self~agentPlugin~setSetting("agent", "claude-code")
  end
  say "agents:" self~agentIds~makeString("L", " ")
::method agentEnded unguarded
  use strict arg run
  forward class (super) continue
  st = "-"
  if run~outcome \== .nil then st = run~outcome["STATUS"]
  say "ended:" run~agents~lastItem~id run~state st
::method onAgentApply unguarded
  forward class (super) continue
  say "editor:" self~editor~text~changeStr("0a"x, " | ")
