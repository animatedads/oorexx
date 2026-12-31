/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* Os3Engine.cls -- ANS COBOL on AlchemyOS3xx: MVS 3.8j on the estate's own S/370 (ibm_4361_oorexx), with the compiler IKFCBL00 of IBM.
   Check compiles, Run compiles, links and runs.  The deck is Decks.cls, the way there Os3Deck.rex, in a process of its own; the
   printout is read back here: the compiler's messages go to the member and line they are about.
   It needs three folders, from the plugin's settings or the environment:
     AOS_HOME     alchemy's folder alchemyos3xx
     AOS_VOLUMES  the disks of TK5 Update 6 (mvs-tk5/dasd)
     AOS_WORK     the work folder in which  sh aos.sh start  has made aos.state
   A program with EXEC CICS goes to a terminal under KICKS (KicksRun.cls).  Its work folder needs the overlay 40-kicks:
     KICKS_WORK   that folder, when it is not AOS_WORK
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  AlchemyOS3xx: Claude (Opus 5.6), lane ibm-4361-emulator. */

::requires "RpgEngine.cls"
::requires "Decks.cls"
::requires "KicksRun.cls"

::class Os3Engine public subclass RpgEngine
::attribute printout get                   -- of the last run, whole
::method init
  expose printout
  self~init:super; printout = ""
::method id
  return "os3xx"
::method title
  return "ANS COBOL of MVS on AlchemyOS3xx"
::method real                              -- IBM's own compiler gives the answer
  return .true
::method languages
  return "cob"
::method where private                     -- a folder: the setting, else the environment
  use strict arg name
  v = ""; if self~owner \== .nil then v = self~owner~setting("os3."name)
  if v == "" then if name == "kicks" then v = value("KICKS_WORK", , "ENVIRONMENT"); else v = value("AOS_"name~upper, , "ENVIRONMENT")
  return v~strip("T", "/")
::method unavailable
  do n over .array~of("home", "volumes", "work")
    v = self~where(n)
    if v == "" then return "AOS_"n~upper "is not set: the folders of AlchemyOS3xx on this computer. Punch makes the deck without it."
    if \SysFileExists(v) then return "there is no" v "(AOS_"n~upper")"
  end
  if \SysFileExists(self~where("work")"/aos.state") then return "there is no aos.state in" self~where("work")": say  sh aos.sh start  first"
  return ""
::method check
  use strict arg unit
  if isKicks(unit~members[1][3]) then return self~terminal(unit, .true)
  return self~work(unit, .false)
::method run
  use strict arg unit, limit = 0, workstation = .nil
  if isKicks(unit~members[1][3]) then return self~terminal(unit, .false)
  return self~work(unit, .true)
/* ---- a transaction at a terminal under KICKS ---- */
::method terminal private
  expose desk
  use strict arg unit, check
  why = self~unavailable; work = self~where("kicks"); if work == "" then work = self~where("work")
  if why == "" then if \SysFileExists(work"/aos.state") then why = "there is no aos.state in" work
  if why == "" then do                                                                         -- what is laid over the system, as aos.sh wrote it down
    why = "KICKS is not in" work": say  sh aos.sh build VOLUMES WORK 40-kicks  and  sh aos.sh start VOLUMES WORK, or name another work folder in the settings"
    f = work"/layers/applied.txt"; if SysFileExists(f) then do; s = .stream~new(f); do l over s~arrayIn; if l~word(1) == "40-kicks" then why = ""; end; s~close; end
  end
  if why \== "" then return self~result("UNAVAILABLE", "", why)
  signal on syntax name bad
  if \var("DESK") then do
    home = self~where("home"); at = self~path(home); here = filespec("location", .context~package~name)
    desk = .KicksRun~new("cd '"at[3]"' && AOS_EMULATOR='"at[1]"' REXX_PATH='"at[2]":"here"' LD_LIBRARY_PATH='"work"/native:'$LD_LIBRARY_PATH", home self~where("volumes") work, here)
  end
  s = desk~setup(unit); why = desk~open(s, check)
  if why \== "" then return self~notMade(unit, why[1], why[2])
  if check then return self~result("OK", "", "")
  here = filespec("location", .context~package~name); target = .context~package~loadPackage(here"../screens/Bms3270Target.cls")~findClass("Bms3270Target")~new; records = .array~new
  do f over s[2]~allIndexes~sort; if f~upper~right(4) == ".BMS" then records~appendAll(target~read(f~left(f~length - 4)~upper, s[2][f]~changeStr("0d"x, "")~makeArray("0a"x))~records); end
  t = .KicksTerminal~new(desk, records, s[4]); t~do(.array~of("enter" s[3]))
  return self~screenOf(unit, t, s[3])
bad:
  c = condition("O"); t = c~message; if c~code = 93.900 then t = c~additional[1]
  r = self~result("REFUSED", "KICKS", t); r~member = unit~members[1][1]; return r
::method screenOf private
  use strict arg unit, t, id
  if t~lost \== "" then do; r = self~result("REFUSED", "KICKS", t~lost); r~member = unit~members[1][1]; return r; end
  r = self~result(word("WAITING RAN", 1 + t~over), "", id); r~member = unit~members[1][1]; r~unit = unit; r~workstation = t
  return r
::method resume
  use strict arg ran, limit
  return self~screenOf(ran~unit, ran~workstation, ran~message)
::method notMade private                   -- a map or a program that KICKS's procedures refused: the first message, at its line
  use strict arg unit, step, why
  file = step~word(2); r = self~result("REFUSED", "KICKS", ((step~strip || ":")~strip("L", ":") why~makeArray("0a"x)[1]~string)~strip); r~hint = why; r~member = unit~members[1][1]
  name = file~upper; if name~pos(".") > 1 then name = name~left(name~pos(".") - 1)
  text = .nil; do d over unit~beside; if d[1]~caselessEquals(file) then text = d[2]; end; if name == unit~members[1][1] then text = unit~members[1][3]
  if step~word(1) \== "program" | text == .nil then return r
  r~member = name; id = ""; a = why~makeArray("0a"x)
  do i = 1 to a~items while id == ""
    if a[i]~word(1)~left(3) \== "IKF" then iterate
    parse value a[i]~strip with id said; r~code = id; r~message = said
    if i = a~items then leave
    parse value a[i + 1] with place ":" card; if place~word(1) \== "in" | card~strip == "" then iterate
    want = place~word(2); if want == "" then want = 1; card = self~asKicks(card); n = 0          -- the same line may stand there more than once: which of them
    do l over text~changeStr("0d"x, "")~makeArray("0a"x); n += 1; if self~asKicks(l~substr(8, 65)) == card then do; want -= 1; if want = 0 then r~line = n; end; end
  end
  return r
::method asKicks private; use strict arg l; return l~upper~changeStr("DFH", "KIK")~changeStr("CICS", "KICKS")~space      -- its preprocessor writes them so
::method close; expose desk; if var("DESK") then desk~close
::method path private                      -- the packages AlchemyOS3xx asks for, from its own aos.sh; .Array(emulator, REXX_PATH)
  use strict arg home
  s = .stream~new(home"/aos.sh"); a = s~arrayIn; s~close; emulator = ""; path = ""
  do l over a
    if l~pos("AOS_EMULATOR:-") > 0 then parse var l "AOS_EMULATOR:-" emulator "}"
    if l~left(18) == 'export REXX_PATH="' then parse var l 'export REXX_PATH="' path ':$REXX_PATH"'
  end
  p = home"/../packages"
  if emulator == "" | path == "" then do; t = "aos.sh of AlchemyOS3xx has another form than this knows"; raise syntax 93.900 array(t); end
  emulator = emulator~changeStr("$P", p)
  return .array~of(emulator, path~changeStr("$AOS_EMULATOR", emulator)~changeStr("$H", home)~changeStr("$P", p), p"/oorexx_logging_stream_target_v0.1/src")
::method work private
  expose printout
  use strict arg unit, go
  why = self~unavailable
  if why \== "" then return self~result("UNAVAILABLE", "", why)
  signal on syntax name bad
  cards = os3Deck(unit, go)
  home = self~where("home"); work = self~where("work"); at = self~path(home)
  dir = SysTempFileName("/tmp/os3-??????"); call SysMkDir dir
  name = unit~members[1][1]~left(8)~strip; name = name~translate("", "_-", "#")~strip     -- (a job's name)
  s = .stream~new(dir"/"name".jcl"); s~open("write replace"); s~arrayOut(cards); s~close
  here = filespec("location", .context~package~name)
  e = "AOS_EMULATOR='"at[1]"' REXX_PATH='"at[2]"' LD_LIBRARY_PATH='"work"/native:'$LD_LIBRARY_PATH"
  said = .array~new
  address system "cd '"at[3]"' &&" e "rexx '"here"Os3Deck.rex'" home self~where("volumes") work dir dir"/"name".jcl 2>&1" with output using (said)
  f = dir"/"name".prt"
  if \SysFileExists(f) then do
    text = "MVS gave no printout:"; do l over said; if l~pos("ERROR") > 0 | l~pos("STOPPED") > 0 | l~pos("missing") > 0 | l~pos("Error") > 0 then text = text l~strip; end
    r = self~result("UNAVAILABLE", "", text)
  end
  else do
    s = .stream~new(f); s~open("read binary"); printout = s~charIn(1, s~chars); s~close
    r = self~read(printout, unit, go)
  end
  address system "rm -rf '"dir"'"
  return r
bad:
  c = condition("O"); t = c~message; if c~code = 93.900 then t = c~additional[1]
  r = self~result("REFUSED", "DECK", t); r~member = unit~members[1][1]
  return r
::method result private
  use strict arg status, code, message
  r = .RpgResult~new(status); r~code = code; r~message = message
  return r
::method read                              -- a printout -> an RpgResult.  Public: the tests read printouts that MVS made
  use strict arg text, unit, go
  a = text~changeStr("0d"x, "")~makeArray("0a"x); ms = unit~members
  listing = 0; found = .array~new; codes = .directory~new; last = .nil; abend = ""
  do l over a
    if l~left(5) == "00001" then do; listing += 1; last = .nil; iterate; end              -- the source of the next program begins
    parse var l "IEF142I" . step . "- STEP WAS EXECUTED - COND CODE" code .
    if code \== "" then do; codes[step] = code; last = .nil; iterate; end
    parse var l "IEF450I" . step . "- ABEND" what rest
    if what \== "" then do; codes[step] = "ABEND"; if step == "GO" then abend = what rest~word(1); iterate; end
    parse var l card id rest
    if card~abbrev("IKF") then do; rest = id rest; id = card; card = 0; end
    if id~left(3) == "IKF" & id~substr(4, 4)~datatype("W") & id~substr(8, 2) == "I-" & card~datatype("W") then do
      last = .array~of(listing, card + 0, id, rest~strip); found~append(last); iterate
    end
    if last \== .nil & l~strip \== "" & l~left(12)~strip == "" & l~pos("0c"x) = 0 then last[4] = last[4] l~strip    -- a message goes on in the next line
    else last = .nil
  end
  worst = .nil; all = ""
  do m over found
    n = ms~items - m[1] + 1; who = ms[1][1]; if m[1] > 0 & n >= 1 then who = ms[n][1]     -- the deck has them the other way round
    m[1] = who
    if wordpos(m[3], "IKF6006I-E") > 0 then iterate                                        -- (only says that no object program was made)
    all = all || who m[2]":" m[3] m[4] || "0a"x
    if worst == .nil then worst = m
    else if "WCED"~pos(m[3]~right(1)) > "WCED"~pos(worst[3]~right(1)) then worst = m
  end
  top = 0; seen = .false
  do s over codes~allIndexes; if s~left(1) == "C" & codes[s]~datatype("W") then do; seen = .true; top = max(top, codes[s]); end; end
  if \seen then do l over a; if l~pos("IEF6") > 0 | l~pos("IEF452I") > 0 then do; r = self~result("REFUSED", "JCL_ERROR", "MVS did not take the job:" l~space); r~hint = self~joblog(a); r~member = ms[1][1]; return r; end; end
  if \seen then do; r = self~result("REFUSED", "NO_COMPILE", "the compiler did not run"); r~hint = self~joblog(a); r~member = ms[1][1]; return r; end
  if top > 4 then do
    if worst == .nil then worst = .array~of(ms[1][1], 0, "RC"top, "the compiler ended with" top)
    r = self~result("REFUSED", worst[3], worst[4]); r~member = worst[1]; r~line = worst[2]; r~hint = all
    return r
  end
  if \go then do; r = self~result("OK", "", ""); r~hint = all; return r; end
  out = self~printed(a)
  lost = ""; do l over a; parse var l id sym more; if id == "IEW0132" & sym \== "ERROR" & more == "" then if lost~wordPos(sym) = 0 then lost = lost sym; end
  if codes["GO"] == .nil & lost \== "" then do
    r = self~result("REFUSED", "UNRESOLVED", "the linkage editor did not find" lost~strip); r~member = ms[1][1]; r~hint = "Is the program it calls in the project, as a .cob document of that name?"
    return r
  end
  if codes["GO"] == .nil then do
    r = self~result("REFUSED", "NOT_RUN", "the linkage editor ended with" codes["LKED"]", or a file of the step GO was not there"); r~member = ms[1][1]; r~hint = self~joblog(a)
    return r
  end
  if codes["GO"] == "ABEND" then do
    r = self~result("REFUSED", "ABEND" abend, "the program ended by ABEND" abend self~meaning(abend)); r~member = ms[1][1]; r~hint = "MVS does not say which statement it was."; r~output = out
    return r
  end
  r = self~result("RAN", "", ""); r~output = out; r~unit = unit; r~hint = all
  if codes["GO"] \= 0 then r~message = "RETURN-CODE" codes["GO"] + 0
  return r
::method meaning private
  use strict arg abend
  select case abend~word(1)
    when "S0C7" then return "(a field that should hold a number does not)"
    when "S0C4", "S0C5" then return "(it reached for storage that is not its own: a subscript, or a missing parameter)"
    when "S0C1" then return "(no instruction there: often a file without its DD statement)"
    when "S0CB" then return "(a division by zero)"
    when "S0CA" then return "(a result too long for its field)"
    when "S806" then return "(a program that it calls is not there)"
    when "S013" then return "(the attributes of a file do not agree)"
    when "S222", "S322", "S522" then return "(it was ended from outside, or by its time)"
    otherwise return ""
  end
::method printed private                   -- the pages of GO: between the linkage editor's end and the separator of the job
  use strict arg a
  first = 0; last = 0; out = .array~new
  do i = 1 to a~items; if a[i]~pos("AUTHORIZATION CODE IS") > 0 then first = i; if a[i]~left(8) == "****A   " & a[i]~word(2) == "END" & last = 0 then last = i; end
  if first = 0 then return out
  if last = 0 then last = a~items + 1
  do i = first + 1 to last - 1; if a[i]~pos("0c"x) > 0 then leave; end                        -- the next page begins the program's own
  do k = last - 1 to i by -1; if a[k]~pos("0c"x) > 0 then leave; end                         -- the last one is the separator's
  do j = i to k - 1; out~append(a[j]~changeStr("0c"x, "")~strip("T")); end
  do while out~items > 0; if out[1] \== "" then leave; out~delete(1); end
  do while out~items > 0; if out[out~items] \== "" then leave; out~delete(out~items); end
  return out
::method joblog private                    -- what MVS said about the job, without the rest
  use strict arg a
  t = ""
  do l over a; if l~pos("IEF453I") > 0 | l~pos("IEF450I") > 0 | (l~pos("IEC") > 0 & l~pos("SYSPUNCH") = 0 & l~pos("SYSLIB ") = 0) | l~pos("IEF212I") > 0 | l~pos("IEW0") > 0 | l~pos("IEF6") > 0 then t = t || l~strip || "0a"x; end
  return t
