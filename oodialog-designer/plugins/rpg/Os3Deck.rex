/* Os3Deck.rex -- hands card decks to AlchemyOS3xx and keeps what they print.
   usage: rexx Os3Deck.rex OS3XX VOLUMES WORK OUT DECK ...
     OS3XX    alchemy's folder alchemyos3xx     VOLUMES  the disks of TK5 Update 6
     WORK     its work folder, with aos.state ("sh aos.sh start" made it) and jobcard.txt
     DECK     a file of cards without the JOB statement; its name is the job's, and OUT/NAME.prt gets the whole printout
   Every run begins from aos.state, all decks of one call in one session: what a job writes to disk is not kept.
   Everything is AosBuild.cls of alchemyos3xx (Claude (Opus 5.6), lane ibm-4361-emulator); this only calls it.
   Its packages must be on REXX_PATH, as aos.sh puts them there (Os3Engine.cls does).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 20
parse arg root volumes work out decks
if decks == "" then do; say "usage: rexx Os3Deck.rex OS3XX VOLUMES WORK OUT DECK ..."; exit 2; end
emulator = value("AOS_EMULATOR", , "ENVIRONMENT")
b = .AosBuild~new(root, volumes, work, emulator); p = .ToolProgress~new("os3deck", b, "RUN"); b~log = p~logger
signal on syntax name stopped
state = b~path("aos.state")
if \SysFileExists(state) then b~wrong("there is no" state": say  sh aos.sh start" volumes work "  first")
b~useCard(b~path("jobcard.txt")); b~unpack; b~load(state)
do d over decks~makeArray(" ")
  if \SysFileExists(d) then b~wrong("there is no deck" d)
  s = .stream~new(d); cards = s~arrayIn; s~close
  name = filespec("name", d)~makeArray(".")[1]~upper~left(8)~strip
  p = b~path("prt00e.txt"); was = stream(p, "c", "query size"); if was == "" then was = 0
  text = submitted(b, name, cards)
  if text == .nil then do                                             -- a JCL error: submit gives up at once; what MVS says about it is still to be printed
    do 60; b~go(1); end
    b~machine~connection("000E")~page
    s = .stream~new(p); s~open("read binary"); text = s~charIn(was + 1, s~chars); s~close
  end
  o = .stream~new(out"/"name".prt"); o~open("write replace"); o~charOut(text); o~close
end
b~machine~close
exit 0
stopped:
  say "STOPPED:" condition("O")~message; do l over condition("O")~traceback; say l; end; exit 1
submitted: procedure                       -- the printout, or .nil when MVS did not take the JCL
  use arg b, name, cards
  signal on syntax name no
  return b~submit(name, cards, 6000, "ANY")
no:
  c = condition("O"); if c~additional~items > 0 then if c~additional[1]~pos("JCL error") > 0 then return .nil
  raise propagate
::options digits 20
::requires "AosBuild.cls"
::requires "LogStreamTarget.cls"
