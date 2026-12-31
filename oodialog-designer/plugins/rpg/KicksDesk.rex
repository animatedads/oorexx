/* KicksDesk.rex -- one terminal under KICKS that stays there between two presses of Send: a process of its own, worked by KicksRun.cls.
   usage: rexx KicksDesk.rex OS3XX VOLUMES WORK BOX STUDIO [CHECK]      (its packages: as aos.sh puts them on REXX_PATH)
     BOX/setup      lines of a .kicks script: job map program file transaction; the files stand beside it
     BOX/ready      it is there: "OK", or "WRONG" LINE and on the next lines why
     BOX/req        an order: again | enter TEXT | key KEY and lines  type ROW COLUMN TEXT      BOX/ans  the screen after it
   A screen: OK, 24 lines R TEXT, and for each entry field  F ROW COLUMN LENGTH.  "again" is a fresh terminal, as after the start.
   With CHECK only maps and programs are made.  It ends with BOX/stop, when the process STUDIO is gone, or after 60 quiet minutes.
   What a transaction writes to disk is not kept.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6), 29 December 2026. */
numeric digits 20
parse arg root volumes work box studio check .
s = .stream~new(box"/setup"); lines = s~arrayIn; s~close; at = ""
signal on syntax name stopped
b = .AosBuild~new(root, volumes, work, value("AOS_EMULATOR", , "ENVIRONMENT")); b~useCard(b~path("jobcard.txt")); b~unpack; b~load(b~path("aos.state")); k = .KicksSystem~new(b)
do l over lines
  if check \== "" & wordPos(l~word(1), "map program") = 0 then iterate
  at = l; why = k~setUp(l, box"/"); if why == .nil | why == "" then iterate
  call put box"/ready", .array~of("WRONG" l, why); exit 1
end
if check \== "" then do; call put box"/ready", .array~of("OK"); exit 0; end
at = "KICKS itself"; k~start; .S370State~save(b~machine, box"/state"); call put box"/ready", .array~of("OK"); quiet = .DateTime~new; looked = quiet
do forever
  do while \SysFileExists(box"/req")
    call SysSleep 0.05; now = .DateTime~new
    if (now - looked)~totalSeconds < 2 then iterate
    looked = now; if SysFileExists(box"/stop") | \SysIsFileDirectory(box) | (now - quiet)~totalMinutes > 60 then exit 0
    address system "kill -0" studio "2>/dev/null"; if rc \= 0 then do; address system "rm -rf '"box"'"; exit 0; end
  end
  s = .stream~new(box"/req"); o = s~arrayIn; s~close; call SysFileDelete box"/req"; quiet = .DateTime~new; parse value o[1] with verb rest; at = o[1]
  select case verb
    when "again" then do; .S370State~load(b~machine, box"/state"); k~again; end
    when "enter" then k~enter(rest)
    when "key" then do
      typed = .array~new; do i = 2 to o~items; parse value o[i] with . row column text; typed~append(.array~of(row, column, text)); end
      k~key(rest, typed)
    end
  end
  a = .array~of("OK"); do r over k~panel~rows; a~append("R" r); end; space = k~panel~space
  do f over space~fields; n = space~fieldDataBytes(f)~length; if n = 0 | f~protected then iterate; d = (f~address + 1) // space~size; a~append("F" space~rowForAddress(d) space~columnForAddress(d) n); end
  call put box"/ans", a
end
stopped:
  c = condition("O"); t = c~message; if c~additional~isA(.Array) then if c~additional~items > 0 then t = c~additional[1]~string
  a = .array~of("WRONG" at, t); if SysFileExists(box"/ready") then call put box"/ans", a; else call put box"/ready", a; exit 1
put: procedure; use arg f, a; s = .stream~new(f".new"); s~open("write replace"); do l over a; s~lineOut(l); end; s~close; address system "mv '"f".new' '"f"'"; return
::options digits 20
::requires "AosBuild.cls"
::requires "Kicks.cls"
