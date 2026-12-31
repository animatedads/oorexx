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

/* Kicks.cls -- COBOL with EXEC CICS on AlchemyOS3xx: maps (BMS) and programs go into KICKS for TSO, and a person's terminal is worked.
   KICKS is by Mike Noel.  Nothing of it is in this package: its tables and procedures are read from the system on which the overlay
   40-kicks of AlchemyOS3xx has installed it, our lines are put into the copy there, and nothing is kept when the machine is closed.
     system = .KicksSystem~new(build)      build: an AosBuild with a loaded state
     system~map(name, lines)  system~program(name, lines)  system~file(dd, dataset)  system~transaction(id, program)
     system~start                          tables, logon, KICKS; then
     system~enter("SHOP")                  a transaction, on an empty screen
     system~send("CNAME=Brown; PF6")       fields by their names in the BMS source; "" or why not.  panel~rows is the screen
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class KicksSystem public
::constant SYS "HERC01.KICKSSYS.V1R5M0"
::constant USR "HERC01.KICKS.V1R5M0"
::constant SUFFIX "ZZ"
::attribute terminal get
::attribute panel get
::attribute printout get                   -- of the last job
::method init
  expose build ppt pct fct files printout procs transactions
  use strict arg build
  transactions = .array~new; ppt = .array~new; pct = .array~new; fct = .array~new; files = .array~new; printout = ""; procs = .false
/* a job; "" or in words what went wrong: a step above the code that is allowed, an ABEND, a JCL error */
::method job
  expose build printout
  use strict arg name, cards, worst = 4
  printout = build~submit(name, cards, 9000, "ANY"); bad = ""; ran = 0
  do l over printout~changeStr("0d"x, "")~makeArray("0a"x)
    parse var l "IEF142I" . step . "- STEP WAS EXECUTED - COND CODE" code .
    if code~datatype("W") then do; ran += 1; if code > worst then bad = bad step "ended with" code + 0"."; end
    parse var l "IEF450I" . step . "- ABEND" what .; if what \== "" then do; ran += 1; bad = bad step "ended by ABEND" what"."; end
  end
  if ran = 0 then bad = "MVS did not take the job."
  return bad~strip
::method ready private                      -- the procedures of KICKS, where JES2 finds them
  expose procs
  if procs then return
  why = self~job("SDPROC", .array~of("//COPY     EXEC PGM=IEBCOPY", "//SYSPRINT DD SYSOUT=*", "//FROM     DD DSN="self~SYS".PROCLIB,DISP=SHR", "//TO       DD DSN=SYS2.PROCLIB,DISP=SHR", "//SYSUT3   DD UNIT=SYSDA,SPACE=(TRK,(5,5))", "//SYSUT4   DD UNIT=SYSDA,SPACE=(TRK,(5,5))", "//SYSIN    DD *", "  COPY INDD=((FROM,R)),OUTDD=TO", "/*"))
  if why \== "" then raise syntax 93.900 array(why)
  procs = .true
::method map                               -- "" or why not
  expose ppt
  use strict arg name, lines
  self~ready
  why = self~job("SDMAP", .array~of("//MAP      EXEC KIKMAPS,MAPNAME="name, "//COPY.SYSUT1 DD *")~~appendAll(lines)~~append("/*"))
  if why == "" then ppt~append("         KIKPPT TYPE=ENTRY,PROGRAM="name",USAGE=MAP")
  return why
::method program
  expose ppt
  use strict arg name, lines
  self~ready
  why = self~job("SDCOB", .array~of("//COB      EXEC K2KCOBCL", "//COPY.SYSUT1 DD *")~~appendAll(lines)~~appendAll(.array~of("/*", "//LKED.SYSIN DD *", " INCLUDE SKIKLOAD(KIKCOBGL)", " ENTRY" name, " NAME" name"(R)", "/*")))
  if why == "" then ppt~append("         KIKPPT TYPE=ENTRY,PROGRAM="name",PGMLANG=CMDLVL")
  else why = why self~messages
  return why
::method messages private                  -- of the compiler, each with the card it is about: the preprocessor has moved the lines
  expose printout
  t = ""; card = .directory~new; seen = .set~new; times = .directory~new; which = .directory~new
  do l over printout~changeStr("0d"x, "")~makeArray("0a"x)
    n = l~substr(2, 5); if n~verify("0123456789") = 0 & l~substr(7, 1) == " " then if card[n + 0] == .nil then do                    -- the listing: a place for the printer, five digits
      x = l~substr(7)~space; c = times[x]; if c == .nil then c = 0; times[x] = c + 1; card[n + 0] = x; which[n + 0] = c + 1
    end
    parse var l n id rest; if id~left(3) \== "IKF" | \n~datatype("W") | "CED"~pos(id~right(1)) = 0 then iterate
    m = "0a"x || "       " id rest~space; if card[n + 0] \== .nil then m = m || "0a"x || "          in" || copies(" "which[n + 0], which[n + 0] > 1) || ":" card[n + 0]; if seen~hasIndex(m) then iterate; seen~put(m); t = t || m
  end
  return t
::method transaction; expose pct; use strict arg id, program; pct~append(id~left(9)"KIKPCT TYPE=ENTRY,TRANSID="id",PROGRAM="program)
::method file; expose fct files; use strict arg dd, dataset; fct~append("         KIKFCT TYPE=DATASET,DATASET="dd); files~append(.array~of(dd, dataset))
::method table private                     -- KICKS's own table with our entries before its end, under a suffix of its own
  expose build
  use strict arg kind, entries
  was = build~member(self~SYS".INSTLIB", "KIK"kind"1$"); was~delete(1); cards = .array~new
  do l over was
    if l~pos("KIK"kind) > 0 & l~pos("TYPE=FINAL") > 0 & l~left(1) \== "*" then cards~appendAll(entries)
    if l~pos("SUFFIX=1$,") > 0 then l = l~changeStr("SUFFIX=1$,", "SUFFIX="self~SUFFIX",")
    cards~append(l~changeStr("SUFFIX=1$", "SUFFIX="self~SUFFIX)~changeStr("(KIK"kind"1$)", "(KIK"kind || self~SUFFIX")")~strip("T"))
  end
  why = self~job("SD"kind, cards)
  if why \== "" then raise syntax 93.900 array("the table" kind":" why)
::attribute transactions get
::method setUp                             -- a line of a .kicks script that comes before the terminal: "" or why not; .nil when it is none of these
  expose transactions
  use strict arg line, dir
  parse var line verb rest; verb = verb~lower; rest = rest~strip; if \var("transactions") then transactions = .array~new
  if wordPos(verb, "job map program") > 0 then do
    s = .stream~new(dir || rest); if s~query("exists") == "" then return "no such file:" dir || rest
    c = s~arrayIn; s~close; n = filespec("name", rest); if n~pos(".") > 1 then n = n~left(n~pos(".") - 1)~upper
    if verb == "map" then return self~map(n, c); if verb == "program" then return self~program(n, c)
    do while c~items > 0; if c[1]~left(3) \== "//*" & c[1]~word(2) == "EXEC" then leave; c~delete(1); end
    return self~job("SDJOB", c)
  end
  select case verb
    when "file" then self~file(rest~word(1)~upper, rest~word(2)~upper)
    when "transaction" then do; transactions~append(rest~word(1)~upper); self~transaction(rest~word(1)~upper, rest~word(2)~upper); end
    otherwise return .nil
  end
  return ""
/* ---- a person at a terminal ---- */
::method again                             -- after a state was loaded into the machine: the terminal is what that state says
  expose build terminal panel
  terminal = build~machine~channels~device("00C2"); panel = terminal~panel
::method start
  expose build terminal panel files ppt pct fct
  self~table("PPT", ppt); self~table("PCT", pct); if fct~items > 0 then self~table("FCT", fct)
  c = build~card~toString("L", " "); parse var c "USER=" user "," ; parse var c "PASSWORD=" word .; parse var word word ","; user = user~word(1)
  m = build~machine; m~connection("00C2")~switchOn; terminal = m~channels~device("00C2"); panel = terminal~panel; build~go(5)
  terminal~press("CLEAR"); self~expect("Logon ===>"); self~line(user); self~expect("PASSWORD"); self~line(word); self~tso
  do f over files; self~line("ALLOC FILE("f[1]") DSN('"f[2]"') SHR"); self~tso; end
  t = "PPT("self~SUFFIX") PCT("self~SUFFIX")"; if fct~items > 0 then t = t "FCT("self~SUFFIX")"
  self~line("EXEC '"self~SYS".CLIST(KICKS)' '"t"'")
  do 40 until panel~has("Mike Noel"); if \build~see(panel, .array~of("***", "Mike Noel"), 120) then self~lost("KICKS"); if panel~has("***") then do; terminal~press("ENTER"); build~go(20); end; end
  do 9 while panel~has("Mike Noel"); build~see(panel, "nothing", 5); terminal~press("CLEAR"); build~see(panel, "Mike Noel", 20); end
::method line; expose terminal panel; use strict arg text; panel~typeHere(text); terminal~press("ENTER")
::method expect private; expose build panel; use strict arg text; if \build~see(panel, text) then self~lost(text)
::method lost private; expose panel; use strict arg what; t = "the terminal does not show" what || "0a"x; do l over panel~rows; if l~strip \== "" then t = t || l~strip("T") || "0a"x; end; raise syntax 93.900 array(t)
::method tso private                       -- until READY stays: *** gets ENTER, a full screen PF3
  expose build terminal panel
  do 30
    if \build~see(panel, .array~of("READY", "***", "===>"), 90) then self~lost("READY")
    last = ""; do l over panel~rows; if l~strip \== "" then last = l~strip; end
    select
      when last == "READY" then do; build~see(panel, "nothing", 6); again = ""; do l over panel~rows; if l~strip \== "" then again = l~strip; end; if again == "READY" then return; end
      when last == "***" then do; terminal~press("ENTER"); build~see(panel, "nothing", 2); end
      when panel~has("===>") then do; terminal~press("PF3"); build~see(panel, .array~of("READY", "***"), 60); end
      otherwise build~see(panel, "nothing", 2)
    end
  end
  self~lost("READY")
::method enter; expose panel; use strict arg text; panel~typeHere(text); self~key("ENTER"); return ""
::method fields                            -- the places of a map's entry fields, by name: from Bms3270Target~read
  expose places
  use strict arg record
  places = .directory~new
  do f over record~fields; if f~name \== "" & f~inputCapable then places[f~name~upper] = .array~of(f~row, f~column, f~digits); end
::method send                              -- NAME=text; NAME=text; KEY
  expose places
  use strict arg input
  if \var("places") then return "Which map is it? fields(record) comes first."
  key = "ENTER"; typed = .array~new
  do part over input~makeArray(";")
    if part~strip == "" then iterate
    if part~pos("=") = 0 then do; key = part~strip~upper; iterate; end
    parse var part name "=" v; name = name~strip~upper; v = v~strip; f = places[name]
    if f == .nil then return "The map has no entry field" name"."
    if v~length > f[3] then return name "has" f[3] "places, and that has" v~length "characters."
    typed~append(.array~of(f[1], f[2], v~left(f[3])))
  end
  if key~left(1) == "F" & key~substr(2)~datatype("W") then key = "P"key
  if wordPos(key, "ENTER CLEAR PA1 PA2 PA3") = 0 then if key~left(2) \== "PF" | \key~substr(3)~datatype("W") then return "No key of a 3270:" key
  self~key(key, typed); return ""
::method key                               -- typed: .Array of .Array(row, column, text), then the key.  Waits until the host is done
  expose build terminal panel
  use strict arg key, typed = (.array~new)
  do t over typed; r = panel~type(t[1], t[2], t[3]); end
  was = panel~generation; terminal~press(key); e = build~machine~cpu~now + 60 * 10000000
  do while panel~generation = was & build~machine~cpu~now < e; build~go(1); end
  quiet = 0; do while quiet < 3; g = panel~generation; build~see(panel, "nothing that comes", 1); if panel~generation = g then quiet += 1; else quiet = 0; end
  return panel~rows
