/* st19_docagent.rex -- the agent box on the documentation (v0.60): a form's
   documentation on its own tab; the box's asks become Write, From the form
   and Question; a stand-in Codex (tests/fakeagent.rex) writes the page from
   the form; the page applied, so on every tab that shows it; beside the form
   it is the same page; the project saved with it.  Native only (the agents
   are programs this computer runs: not in a browser); on the Linux Qt6
   renderer.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).             */
.OodUi~use("")
parse source . . me
here = filespec("location", me)
bin = SysTempFileName("/tmp/st19-bin-?????")
call SysMkDir bin
from = SysSearchPath("REXX_PATH", "fakeagent.rex")
if from == "" then from = here"../fakeagent.rex"
s = .stream~new(from); s~open("read"); fake = s~charIn(1, s~chars); s~close
s = .stream~new(bin"/codex"); s~open("write replace"); s~charOut(fake); s~close
call SysChmod bin"/codex", "rwxr-xr-x"
call value "PATH", bin":"value("PATH", , "ENVIRONMENT"), "ENVIRONMENT"
call value "FAKEAGENT", "page", "ENVIRONMENT"
dir = directory()"/st19_bank"
call SysMkDir dir
p = .OodProject~new("Bank")
d = .OodDesign~new("Logon")
d~setProp("form", "title", "Log on")
d~addControl("PUSHBUTTON", 20, 20)
p~addForm(d)
p~docFor(p~formNamed("Logon"))
p~save(dir"/bank.oodproj")
studio = .TestStudio~new(dir"/bank.oodproj")
studio~execute("SHOWTOP")
doc = studio~project~docNamed("Logon")
say "page applied:" (doc~text~pos("rexx Logon.rex") > 0)
s = .stream~new(dir"/Logon.md"); s~open("READ"); t = s~charIn(1, s~chars); s~close
say "saved:" (t~pos("rexx Logon.rex") > 0)
say "st19 ended"
return 0
::requires "OodStudio.cls"
::requires "rxunixsys" LIBRARY
::class TestStudio subclass OodStudio
::method agentBoxStart unguarded
  forward class (super) continue
  if self~agentPlugin \== .nil then self~agentPlugin~setSetting("cornerman.first", "0")
::method agentEnded unguarded
  use strict arg run
  forward class (super) continue
  say "ended:" run~job~kind run~state run~outcome["STATUS"]
