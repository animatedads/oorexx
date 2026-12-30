/* CicsDesk.rex -- (v0.89) the process beside the studio that keeps MVS and a terminal under KICKS.
   Started by CicsMvs.cls:  AOS_PROGRAM=CicsDesk.rex sh aos.sh desk VOLUMES WORK FOLDER
   FOLDER/ask.N (a verb, a line end, the rest) is answered by FOLDER/say.N: "" or why not, then the 24 lines of the screen.
   It ends when FOLDER/stop is there, when FOLDER is gone, or when nothing was asked for half an hour.
   The disks of TK5 are not written, and what a run changes is not kept.
   MVS and KICKS are worked by Kicks.cls and AosBuild.cls of their lanes.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 20
parse arg . volumes work folder .
signal on syntax name stopped
b = .AosBuild~new(value("AOS_HOME", , "ENVIRONMENT"), volumes, work, value("AOS_EMULATOR", , "ENVIRONMENT"))
b~useCard(b~path("jobcard.txt")); k = .nil; maps = .directory~new; n = 1; idle = 0; up = .false
do forever
  if SysIsFile(folder"/stop") | \SysIsFileDirectory(folder) then leave
  if \SysIsFile(folder"/ask."n) then do; call SysSleep 0.05; idle += 1; if idle > 36000 then leave; iterate; end
  idle = 0
  s = .stream~new(folder"/ask."n)~~open("read"); verb = s~lineIn; rest = s~lineIn; s~close
  why = self1(verb, rest)
  t = why~changeStr("0a"x, "01"x)
  if up then do r over k~panel~rows; t = t || "0a"x || r~left(80); end
  s = .stream~new(folder"/say.new")~~open("write replace"); s~charOut(t); s~close
  call SysFileMove folder"/say.new", folder"/say."n
  n += 1
end
if b~machine \== .nil then b~machine~close
call ended
exit 0
self1:                                     -- one thing that was asked
  use arg verb, rest
  signal on syntax name wrong
  select case verb
    when "begin" then do
      if \b~applied~hasItem("40-kicks") then return "noKicks" || "09"x || work
      if \SysIsFile(b~path("aos.state")) then return "noState" || "09"x || work
      b~unpack; b~load(b~path("aos.state")); k = .KicksSystem~new(b)
      return ""
    end
    when "setup" then do
      if rest~word(1) == "map" then do
        c = .stream~new(folder"/"rest~word(2))~~open("read")~arrayIn; name = rest~word(2)~left(rest~word(2)~pos(".") - 1)
        do r over .Bms3270Target~new~read(name, c)~records; maps[r~name~upper] = r; end
      end
      said = k~setUp(rest, folder"/"); if said == .nil then return "noVerb" || "09"x || rest~word(1)
      return said
    end
    when "start" then do; k~start; up = .true; return ""; end
    when "fields" then do; if maps[rest~upper] == .nil then return "noMap" || "09"x || rest; k~fields(maps[rest~upper]); return ""; end
    when "enter" then return k~enter(rest)
    when "send" then return k~send(rest)
    otherwise return "noVerb" || "09"x || verb
  end
wrong:
  c = condition("O"); t = c~message; if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  return t~string
stopped:
  c = condition("O"); say c~message; do l over c~traceback; say l; end
  call ended
  exit 1
ended:
  if SysIsFileDirectory(folder) then do; s = .stream~new(folder"/ended")~~open("write replace"); s~charOut("ended"); s~close; end
  return
::options digits 20
::requires "AosBuild.cls"
::requires "Kicks.cls"
::requires "Bms3270Target.cls"
::requires "LogStreamTarget.cls"
