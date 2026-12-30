/* Kicks.rex -- maps and COBOL with EXEC CICS into KICKS on AlchemyOS3xx, and a conversation at a terminal, all from one script.
   usage:   AOS_PROGRAM=.../Kicks.rex REXX_PATH=plugins/rpg:plugins/screens sh aos.sh kicks VOLUMES WORK SCRIPT
   WORK needs the overlay 40-kicks and a state:   sh aos.sh build VOLUMES WORK 40-kicks      sh aos.sh start VOLUMES WORK
   The script, a line for each thing; files are looked for beside it:
     job FILE.jcl            cards of your own, for example to define a VSAM file; everything up to the first EXEC is left out
     map FILE.bms            program FILE.cob          the name of the file is the name in KICKS
     file DDNAME DATASET     transaction ID PROGRAM
     screen MAP              the map whose fields the lines behind it name
     enter ID                send NAME=text; NAME=text; KEY          key: ENTER PF1..PF24 (F1..F24) CLEAR PA1..PA3
     shows TEXT              shows not TEXT            refused TEXT  the last send was not possible, and why
   The answer is 0 when all of it was so.  What the run changes on the disks is not kept.   QUIET=1: no screens.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 20
parse arg . volumes work script .; quiet = value("QUIET", , "ENVIRONMENT") \== ""
if script == "" then do; say "usage: sh aos.sh kicks VOLUMES WORK SCRIPT, with AOS_PROGRAM=Kicks.rex"; exit 2; end
if script~left(1) \== "/" then script = value("AOS_HERE", , "ENVIRONMENT")"/"script; dir = filespec("location", script); lines = linesOf(script)
where = filespec("location", .context~package~name); parse source . . me; home = value("AOS_HOME", , "ENVIRONMENT"); if home == "" then home = value("ALCHEMY_REPO_ROOT", , "ENVIRONMENT")"/alchemyos3xx"
b = .AosBuild~new(home, volumes, work, value("AOS_EMULATOR", , "ENVIRONMENT")); b~useCard(b~path("jobcard.txt"))
if \b~applied~hasItem("40-kicks") then do; say "KICKS is not in this WORK: sh aos.sh build VOLUMES WORK 40-kicks, see alchemyos3xx/README.md"; exit 2; end
signal on syntax name stopped
b~unpack; b~load(b~path("aos.state")); k = .KicksSystem~new(b); maps = .directory~new; up = .false; good = 0; bad = 0; why = ""; at = 0
do l over lines
  at += 1; if l~strip == "" | l~strip~left(1) == "#" then iterate
  parse var l verb rest; verb = verb~lower; rest = rest~strip
  if wordPos(verb, "enter send shows refused") > 0 & \up then do; say "KICKS starts, with our tables"; k~start; up = .true; end
  select case verb
    when "job", "program" then call done l, k~setUp(l, dir)
    when "map" then do; n = filespec("name", rest); n = n~left(n~pos(".") - 1)~upper; c = linesOf(dir || rest); f = .Bms3270Target~new~read(n, c); do r over f~records; maps[r~name~upper] = r; end; call done l, k~setUp(l, dir); end
    when "file", "transaction" then k~setUp(l, dir)
    when "screen" then do; r = maps[rest~upper]; if r == .nil then call done l, "no map" rest; else k~fields(r); end
    when "enter" then do; say ">" l; k~enter(rest); why = ""; call show; end
    when "send" then do; say ">" l; why = k~send(rest); if why == "" then call show; else say "  " why; end
    when "shows" then do; if rest~word(1) == "not" then ok = \k~panel~has(rest~subword(2)); else ok = k~panel~has(rest); call done l, word("no yes", 1 + ok)~changeStr("no", "the screen does not agree")~changeStr("yes", ""); if \ok then quiet = .false; if \ok then call show; end
    when "refused" then call done l, word("x", 1 + (why~pos(rest) > 0 & rest \== ""))~changeStr("x", "it said:" why)
    otherwise do; say "line" at": what is" verb"?"; exit 2; end
  end
  if bad > 0 & wordPos(verb, "job map program") > 0 then leave
end
b~machine~close; say "kicks:" good "as said," bad "not"; exit bad > 0
done: if arg(2) == "" then do; good += 1; say "  ok   " arg(1); end; else do; bad += 1; say "  WRONG" arg(1)": "arg(2); end; return
show: if quiet then return; say "  +"copies("-", 80)"+"; do r over k~panel~rows; if r~strip \== "" then say "  |"r~left(80)"|"; end; say "  +"copies("-", 80)"+"; return
linesOf: procedure; s = .stream~new(arg(1)); if s~query("exists") == "" then do; say "no such file:" arg(1); exit 2; end; a = s~arrayIn; s~close; return a
stopped: c = condition("O"); t = c~message; if c~additional~items > 0 then t = c~additional[1]; say "STOPPED in line" at":" t; exit 1
::options digits 20
::requires "AosBuild.cls"
::requires "Kicks.cls"
::requires "Bms3270Target.cls"
