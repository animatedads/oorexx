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

/* CicsPlugin.cls -- transactions on a tab: maps, COBOL with EXEC CICS, files, and a person at a
   terminal, on AlchemyOS4 (CICS/400) or on AlchemyOS3xx (KICKS for TSO on MVS) (v0.89).

   The project's documents are used: a script (.kicks or .cics, the form of the screen
   designer's Kicks.rex), and what it names: .bms, .cob, .jcl.  Run plays the whole script and
   says which line is not so.  Start only makes everything and gives the terminal to the person:
   then the input line is its keyboard.  The same script, the same buttons, whichever system.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).  CICS/400, the AS/400: Claude (Opus 5.6);
   its COBOL/400: Claude (Fable 5.2); Kicks.cls, the script's form, the example: Claude (Opus 5.6),
   lane screen-designer; AlchemyOS3xx: Claude (Opus 5.6).  KICKS: Mike Noel; TK5: Rob Prins. */

::class CicsPlugin public subclass OodPlugin
::method resources
  return .resources
::method provides
  return "view"
::method init
  use strict arg id = "cics"
  self~init:super(id)
  self~language("")
::method views
  return .array~of(.array~of("cics", self~nls("g.label")))
::method openView
  use strict arg kind, context
  return .CicsView~new(self, context)

::class CicsView public subclass OodPluginView
::attribute plugin
::attribute on                             -- OS4 or MVS
::attribute system                         -- the open one, or .nil
::attribute played                         -- the .CicsScript that ran last or is open
::attribute script                         -- its document
::attribute report                         -- what the last run said
::attribute last                           -- what the last thing typed gave
::attribute notes                          -- what was done to the sources
::method init
  use strict arg plugin, context = .nil
  self~init:super(context)
  self~plugin = plugin; self~label = plugin~nls("g.label"); self~on = "OS4"
  self~system = .nil; self~played = .nil; self~script = .nil; self~report = ""; self~last = ""; self~notes = .array~new; self~results = .directory~new
::attribute results private                -- a script's document name and the system -> how it went
::method docs private
  if self~context == .nil then return .array~new
  if self~context~project == .nil then return .array~new
  return self~context~project~docs
::method scripts
  out = .array~new
  do d over self~docs; if wordPos(cicsType(d~file), "KICKS CICS") > 0 then out~append(d); end
  return out
::method files private                     -- the project's documents by file name, as lines
  out = .directory~new
  do d over self~docs
    if wordPos(cicsType(d~file), "BMS COB CBL JCL") > 0 then out[d~file~upper] = d~text~changeStr("0d"x, "")~makeArray("0a"x)
  end
  return out
::method columns
  p = self~plugin
  return .array~of(.array~of(p~nls("g.col.script"), 70), .array~of(p~nls("g.col.trans"), 60), .array~of(p~nls("g.sys.os4"), 65), .array~of(p~nls("g.sys.mvs"), 65))
::method rows
  p = self~plugin; out = .array~new
  do d over self~scripts
    r = .array~of(d~name, .CicsScript~new(d~text, .directory~new)~transactions~toString("L", " "))
    do s over .array~of("OS4", "MVS")
      t = self~results[d~name || "09"x || s]; if t == .nil then t = ""
      if self~system \== .nil then if self~script == d & self~on == s then t = p~nls("g.open")
      r~append(t)
    end
    out~append(r)
  end
  return out
::method detail
  use strict arg n
  p = self~plugin; out = .array~new
  if self~system \== .nil then do           -- the terminal
    out~append(p~nls("g.at", self~script~name, p~nls("g.sys."self~on~lower)))
    out~append("+"copies("-", 80)"+")
    do r over self~system~rows; out~append("|"r~left(80)"|"); end
    out~append("+"copies("-", 80)"+")
    if self~last \== "" then out~append(self~last)
    out~append(cicsWrap(p~nls("g.howTo", self~played~transactions~toString("L", " "))))
    self~sayNotes(out)
    return out~makeString("L", "0a"x)
  end
  if self~report \== "" then if n >= 1 & n <= self~scripts~items then if self~scripts[n] == self~script then return self~report
  if self~scripts~items = 0 then return cicsWrap(p~nls("g.start"))
  return p~nls("g.ready", p~nls("g.sys."self~on~lower)) || "0a"x || cicsWrap(p~nls("g.before."self~on~lower))
::method sayNotes private
  use strict arg out
  if self~notes~items = 0 then return
  out~append(""); out~append(self~plugin~nls("g.notes"))
  do n over self~notes
    parse var n k "09"x a "09"x b
    if n~pos("09"x) = 0 then do; out~append("  "n); iterate; end
    parse var k who ": " k
    out~append(cicsWrap("  "who":" self~plugin~nls("g.note."k, a, b)))
  end
::method doc                               -- the script is written here while no terminal is open
  use strict arg n
  if self~system \== .nil then return .nil
  s = self~scripts
  if n < 1 | n > s~items then return .nil
  return s[n]
::method enterAct
  if self~system == .nil then return ""
  return "send"
::method actions
  if self~system \== .nil then ids = "send close"; else ids = "run start system new"
  out = .array~new
  do i over ids~makeArray(" "); out~append(.array~of(i, self~plugin~nls("g.act."i))); end
  return out
::method inputCue
  if self~system \== .nil then return self~plugin~nls("g.cue.send")
  return self~plugin~nls("g.cue.new")
::method act
  use strict arg id, n, input
  p = self~plugin
  select case id
    when "system" then do
      if self~on == "OS4" then self~on = "MVS"; else self~on = "OS4"
      self~report = ""
      if self~on == "MVS" then if self~noMvs \== "" then return p~nls("g.chosen", p~nls("g.sys.mvs")) self~noMvs
      return p~nls("g.chosen", p~nls("g.sys."self~on~lower))
    end
    when "new" then return self~newScript(input~strip)
    when "run", "start" then do
      s = self~scripts
      if n < 1 & s~items = 1 then n = 1
      if n < 1 | n > s~items then return p~nls("g.choose")
      self~chosenRow = n
      return self~play(s[n], id == "run")
    end
    when "send" then return self~type(input~strip)
    when "close" then do; self~shut; return p~nls("g.closed"); end
    otherwise return ""
  end
::method close
  self~shut
::method shut private
  if self~system \== .nil then do; signal on syntax name gone; self~system~close; end
gone:
  self~system = .nil; self~last = ""
/* ---- */
::method play private                      -- everything made; then the whole script, or a terminal for the person
  use strict arg doc, whole
  p = self~plugin; self~shut; self~script = doc; self~report = ""; self~notes = .array~new
  s = .CicsScript~new(doc~text, self~files); self~played = s
  bad = s~missing
  if bad \== .nil then return self~wrongAt(bad, .false)
  begun = .DateTime~new
  signal on syntax name failed
  self~system = self~open
  bad = s~setUp(self~system)
  self~notes = self~system~notes
  if bad == .nil & whole then bad = s~talk(self~system)
  signal off syntax
  if bad == .nil & \whole then do; self~last = ""; return p~nls("g.started", p~nls("g.sys."self~on~lower)); end
  self~shut
  took = (.DateTime~new - begun)~totalSeconds % 1
  if bad \== .nil then return self~wrongAt(bad, .true)
  k = 0; do x over s~steps; if x~state == "OK" & wordPos(x~verb, "shows refused") > 0 then k += 1; end
  said = p~nls("g.ranOk", doc~name, k, p~nls("g.sys."self~on~lower), took)
  self~results[doc~name || "09"x || self~on] = p~nls("g.good", k)
  self~tell(said)
  return said
failed:
  c = condition("O"); t = c~message; if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]~string
  t = self~words(t)
  self~shut; self~results[doc~name || "09"x || self~on] = p~nls("g.bad"); self~report = t
  return t~makeArray("0a"x)[1]
::method wrongAt private                   -- the step that is not so: its line chosen in the script
  use strict arg s, ran
  p = self~plugin; self~results[self~script~name || "09"x || self~on] = p~nls("g.bad")
  why = self~words(s~said)
  if why == "" then why = p~nls("g.notSo")
  said = p~nls("g.wrongAt", self~script~name, s~line, s~text)
  self~tell(said || "0a"x || why)
  self~showDoc = .array~of(self~script, s~at, s~size, "HERE")
  return said why~makeArray("0a"x)[1]
::method tell private                      -- the report: what was said, the steps, the last screen
  use strict arg said
  out = .array~of(said, "")
  do s over self~played~steps
    if s~state == "" then iterate
    out~append(self~plugin~nls("g.step."s~state~lower)~left(8) || s~line~right(4)"  "s~text)
  end
  if self~played~screen~items > 0 then do
    out~append(""); out~append(self~plugin~nls("g.lastScreen")); out~append("+"copies("-", 80)"+")
    do r over self~played~screen; out~append("|"r~left(80)"|"); end
    out~append("+"copies("-", 80)"+")
  end
  self~sayNotes(out)
  self~report = out~makeString("L", "0a"x)
::method words private                     -- KEY TAB WORD of a system or script, in the person's language; anything else is its own text
  use strict arg text
  if text~pos("09"x) = 0 then do
    if wordPos(text, "noKeys") > 0 then return self~plugin~nls("g.why."text)
    return text
  end
  parse var text key "09"x word
  if key~words \= 1 then return text
  return self~plugin~nls("g.why."key, word)
::method type private                      -- the input line: a transaction's id, or fields and a key
  use strict arg text
  if self~system == .nil then return self~plugin~nls("g.choose")
  signal on syntax name failed
  t = text~upper
  if self~played~transactions~hasItem(t~word(1)) & t~pos("=") = 0 then why = self~system~enter(t)
  else do
    k = self~mapOf; why = self~system~send(text)
  end
  self~last = self~words(why)
  if self~last == "" then return self~plugin~nls("g.sent", text~word(1))
  return self~last~makeArray("0a"x)[1]
failed:
  c = condition("O"); t = c~message; if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]~string
  self~last = self~words(t)
  return self~last~makeArray("0a"x)[1]
::method mapOf private                     -- the map whose fields are typed into: the script's first (one is the rule)
  do s over self~played~steps
    if s~verb == "screen" then return self~system~fields(s~rest~upper)
  end
  return ""
::method newScript private                 -- the example: a customer file, its screen, its program
  use strict arg name
  p = self~plugin
  if self~context == .nil then return ""
  pr = self~context~project
  if pr == .nil then return p~nls("g.noProject")
  made = 0
  do f over .array~of("SHOP.kicks", "SHOPSET.bms", "SHOPCUST.cob", "CUSTFILE.jcl")
    there = .false; do d over self~docs; if d~file~caselessEquals(f) then there = .true; end
    if there then iterate
    n = f~left(f~pos(".") - 1); free = n; k = 1
    do while pr~docNamed(free) \== .nil; k += 1; free = n || k; end
    pr~addDoc(free, f, .resources[f~upper]~makeString("L", "0a"x) || "0a"x); made += 1
  end
  s = self~scripts; do i = 1 to s~items; if s[i]~file~caselessEquals("SHOP.kicks") then self~chosenRow = i; end
  if made = 0 then return p~nls("g.isThere")
  return p~nls("g.made", made)
::method folder private                    -- an empty one of its own
  t = SysTempFileName(.CageClasses~temp"/cics-?????"); call cageMakeDirs t
  return t
::method open private
  if self~on == "OS4" then return .CicsOs4~new(.CageClasses~home(self~plugin~host~folder, .CageClasses~temp), self~folder)
  why = self~noMvs
  if why \== "" then call oodRefuse why
  f = self~plugin~host~folder
  return .CicsMvs~new(f"/rpg", f"/screens", self~folder, self~aos("home"), self~aos("volumes"), self~aos("work"))
::method aos private                       -- a folder of AlchemyOS3xx: the setting of the programs plugin, else the environment
  use strict arg name
  signal on syntax name none
  v = self~plugin~host~plugin("rpg")~setting("os3."name)
  if v \== "" then return v~strip("T", "/")
none:
  return value("AOS_"name~upper, , "ENVIRONMENT")~strip("T", "/")
::method noMvs private                     -- "" when AlchemyOS3xx can be used, else why not
  p = self~plugin
  if oodOnWasm() then return p~nls("g.noMvs.page")
  do n over .array~of("home", "volumes", "work")
    v = self~aos(n)
    if v == "" then return p~nls("g.noMvs.unset", "AOS_"n~upper)
    if \SysIsFileDirectory(v) then return p~nls("g.noMvs.folder", v)
  end
  if \SysIsFile(self~aos("work")"/aos.state") then return p~nls("g.noMvs.state", self~aos("work"))
  return ""

::routine cicsType public
  use strict arg file
  if file~pos(".") = 0 then return ""
  return file~substr(file~lastPos(".") + 1)~upper
::routine cicsWrap                         -- prose, in lines of 78
  use strict arg text
  out = ""; line = ""
  do w over text~makeArray(" ")
    if line~length + w~length > 77 then do; out = out || line || "0a"x; line = ""; end
    line = line || copies(" ", line \== "") || w
  end
  return out || line

::requires "OodPlugins.cls"
::requires "OodPluginViews.cls"
::requires "OodProject.cls"
::requires "CicsScript.cls"
::requires "CicsOs4.cls"
::requires "CicsMvs.cls"
::requires "../cage/CageClasses.cls"

::resource "SHOP.KICKS"
# The customer screen under KICKS: a map, a COBOL program with EXEC CICS, a VSAM file.
# Architecture: Tom Dyer.  Code: Claude (Opus 5.6).
job CUSTFILE.jcl
map SHOPSET.bms
program SHOPCUST.cob
file CUSTFILE HERC01.CUSTOMER
transaction SHOP SHOPCUST
screen SHOPMAP
enter SHOP
shows Type a number and press Enter
send CUSTNO=42
shows There is no customer with this number
send CUSTNO=1042
shows Smith
shows 1,250.50
send CNAME=Jones; CLIMIT=2000
shows Kept
# somebody new, and a number that is taken
send CUSTNO=777; CNAME=Brown; CLIMIT=15; PF6
shows A new customer
send CUSTNO=1050; PF6
shows This number is taken
# from the file again: the change is there, a debt has its minus
send CUSTNO=1050
shows Falcon Hire
shows 99.99-
send CUSTNO=1042
shows Jones
shows 2000 whole pounds
send CLIMIT=12A
shows A credit limit is whole pounds
send CLIMIT=123456789
refused CLIMIT has 7 places
send PF9
shows That key does nothing here
send PF3
shows SHOP has ended
::END

::resource "SHOPSET.BMS"
* THE CUSTOMER SCREEN FOR KICKS: TRANSACTION SHOP, PROGRAM SHOPCUST.
* ARCHITECTURE: TOM DYER.  CODE: CLAUDE (OPUS 5.6)
SHOPSET  DFHMSD TYPE=&SYSPARM,MODE=INOUT,LANG=COBOL,CTRL=FREEKB,       X
               TIOAPFX=YES,STORAGE=AUTO
SHOPMAP  DFHMDI SIZE=(24,80),LINE=1,COLUMN=1
         DFHMDF POS=(1,29),LENGTH=20,ATTRB=(ASKIP,BRT),                X
               INITIAL='Customer Maintenance'
         DFHMDF POS=(4,4),LENGTH=16,ATTRB=(ASKIP),                     X
               INITIAL='Customer number:'
CUSTNO   DFHMDF POS=(4,23),LENGTH=6,ATTRB=(UNPROT,NUM,IC,FSET)
         DFHMDF POS=(4,30),LENGTH=1,ATTRB=(ASKIP)
         DFHMDF POS=(5,4),LENGTH=5,ATTRB=(ASKIP),INITIAL='Name:'
CNAME    DFHMDF POS=(5,23),LENGTH=30,ATTRB=(UNPROT,FSET)
         DFHMDF POS=(5,54),LENGTH=1,ATTRB=(ASKIP)
         DFHMDF POS=(6,4),LENGTH=8,ATTRB=(ASKIP),INITIAL='Balance:'
BALANCE  DFHMDF POS=(6,23),LENGTH=14,ATTRB=(ASKIP)
         DFHMDF POS=(7,4),LENGTH=13,ATTRB=(ASKIP),                     X
               INITIAL='Credit limit:'
CLIMIT   DFHMDF POS=(7,23),LENGTH=7,ATTRB=(UNPROT,NUM,FSET)
         DFHMDF POS=(7,31),LENGTH=12,ATTRB=(ASKIP),                    X
               INITIAL='whole pounds'
MSG      DFHMDF POS=(22,4),LENGTH=60,ATTRB=(ASKIP,BRT)
         DFHMDF POS=(24,4),LENGTH=41,ATTRB=(ASKIP),                    X
               INITIAL='Enter=Show or keep  PF6=Add  PF3=Exit    '
         DFHMSD TYPE=FINAL
         END
::END

::resource "SHOPCUST.COB"
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SHOPCUST.
      * CUSTOMER MAINTENANCE UNDER KICKS, TRANSACTION SHOP.
      * ARCHITECTURE: TOM DYER.  CODE: CLAUDE (OPUS 5.6)
      * THE SCREEN IS SHOPSET.BMS, THE FILE THE ONE OF CUSTFILE.JCL.
      * BETWEEN TWO SCREENS NOTHING OF IT RUNS: WHAT WAS SHOWN IS KEPT
      * IN THE COMMAREA AND COMPARED BEFORE A CHANGE.
       ENVIRONMENT DIVISION.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       77  WS-RESP          PIC S9(8) COMP.
       77  FILE-KEY        PIC X(6).
       77  AT-T            PIC S9(4) COMP.
       77  AT-W            PIC S9(4) COMP.
       77  ERASE-IT        PIC X VALUE 'N'.
       01  REC.
           05  R-NO        PIC X(6).
           05  R-NAME      PIC X(30).
           05  R-BAL       PIC S9(7)V99.
           05  R-LIMIT     PIC 9(7).
           05  R-DAY       PIC X(6).
           05  FILLER      PIC X(22).
       01  KEPT            PIC X(80).
       01  WORK-NO         PIC X(7).
       01  WORK-NUM REDEFINES WORK-NO PIC 9(7).
       01  WORK-KEY REDEFINES WORK-NO.
           05  FILLER      PIC X.
           05  KEY-6       PIC X(6).
       01  WORK-CHARS REDEFINES WORK-NO.
           05  W-CH        PIC X OCCURS 7 TIMES.
       01  TYPED           PIC X(7).
       01  TYPED-CHARS REDEFINES TYPED.
           05  T-CH        PIC X OCCURS 7 TIMES.
       01  FILE-SAID.
           05  FILLER      PIC X(25) VALUE 'The file did not do it:  '.
           05  SAID-NO     PIC ZZZ9.
       01  GOODBYE         PIC X(18) VALUE 'SHOP has ended    '.
       01  EDIT-BAL        PIC ZZ,ZZZ,ZZ9.99-.
       01  EDIT-LIMIT      PIC Z(6)9.
       COPY SHOPSET.
       COPY DFHAID.
       LINKAGE SECTION.
       01  DFHCOMMAREA     PIC X(80).
       PROCEDURE DIVISION.
       0000-MAIN SECTION.
           IF EIBCALEN = 0 GO TO 0100-FIRST.
           MOVE DFHCOMMAREA TO KEPT.
           IF EIBAID = DFHPF3 GO TO 0900-LEAVE.
           IF EIBAID = DFHCLEAR GO TO 0100-FIRST.
           IF EIBAID = DFHENTER OR EIBAID = DFHPF6
               GO TO 0200-WORK.
           MOVE LOW-VALUES TO SHOPMAPO.
           MOVE 'That key does nothing here' TO MSGO.
           GO TO 0800-DATA.
       0100-FIRST.
           MOVE SPACES TO KEPT.
           MOVE LOW-VALUES TO SHOPMAPO.
           MOVE 'Type a number and press Enter' TO MSGO.
           MOVE 'Y' TO ERASE-IT.
           GO TO 0800-DATA.
       0200-WORK.
           MOVE LOW-VALUES TO SHOPMAPI.
           EXEC CICS RECEIVE MAP('SHOPMAP') MAPSET('SHOPSET')
               INTO(SHOPMAPI) ASIS RESP(WS-RESP) END-EXEC.
           IF CUSTNOL = 0 MOVE SPACES TO TYPED
               ELSE MOVE CUSTNOI TO TYPED.
           PERFORM 0700-NUMBER.
           IF WORK-NO NOT NUMERIC OR WORK-NUM = 0
               MOVE LOW-VALUES TO SHOPMAPO
               MOVE 'A customer number is one to six digits' TO MSGO
               GO TO 0800-DATA.
           MOVE KEY-6 TO R-NO.
           IF EIBAID = DFHPF6 GO TO 0400-ADD.
           MOVE KEPT TO REC.
           IF R-NO = KEY-6 GO TO 0300-KEEP.
           MOVE KEY-6 TO R-NO.
           EXEC CICS READ DATASET('CUSTFILE') INTO(REC)
               RIDFLD(KEY-6) RESP(WS-RESP) END-EXEC.
           IF WS-RESP = DFHRESP(NOTFND)
               MOVE LOW-VALUES TO SHOPMAPO
               MOVE SPACES TO KEPT CNAMEO BALANCEO CLIMITO
               MOVE 'There is no customer with this number' TO MSGO
               GO TO 0800-DATA.
           IF WS-RESP NOT = DFHRESP(NORMAL) GO TO 0950-FILE.
           MOVE LOW-VALUES TO SHOPMAPO.
           MOVE SPACES TO MSGO.
           PERFORM 0600-SHOW.
           GO TO 0800-DATA.
      * THE KEY STAYS AS IT IS UNTIL THE REWRITE: KICKS LOOKS AT IT
       0300-KEEP.
           MOVE KEY-6 TO FILE-KEY.
           EXEC CICS READ DATASET('CUSTFILE') INTO(REC)
               RIDFLD(FILE-KEY) UPDATE RESP(WS-RESP) END-EXEC.
           IF WS-RESP NOT = DFHRESP(NORMAL) GO TO 0950-FILE.
           IF REC NOT = KEPT
               MOVE LOW-VALUES TO SHOPMAPO
               MOVE 'Somebody has changed it: look again' TO MSGO
               PERFORM 0600-SHOW
               GO TO 0800-DATA.
           PERFORM 0500-FIELDS THRU 0500-EXIT.
           IF MSGO NOT = SPACES GO TO 0800-DATA.
           EXEC CICS REWRITE DATASET('CUSTFILE') FROM(REC)
               RESP(WS-RESP) END-EXEC.
           IF WS-RESP NOT = DFHRESP(NORMAL) GO TO 0950-FILE.
           MOVE LOW-VALUES TO SHOPMAPO.
           MOVE 'Kept' TO MSGO.
           PERFORM 0600-SHOW.
           GO TO 0800-DATA.
       0400-ADD.
           MOVE SPACES TO REC.
           MOVE KEY-6 TO R-NO.
           MOVE 0 TO R-BAL R-LIMIT.
           PERFORM 0500-FIELDS THRU 0500-EXIT.
           IF MSGO NOT = SPACES GO TO 0800-DATA.
           EXEC CICS WRITE DATASET('CUSTFILE') FROM(REC)
               RIDFLD(R-NO) RESP(WS-RESP) END-EXEC.
           IF WS-RESP = DFHRESP(DUPREC)
               MOVE LOW-VALUES TO SHOPMAPO
               MOVE 'This number is taken' TO MSGO
               GO TO 0800-DATA.
           IF WS-RESP NOT = DFHRESP(NORMAL) GO TO 0950-FILE.
           MOVE LOW-VALUES TO SHOPMAPO.
           MOVE 'A new customer' TO MSGO.
           PERFORM 0600-SHOW.
           GO TO 0800-DATA.
      * NAME AND LIMIT AS TYPED; MSGO SAYS WHAT IS WRONG
       0500-FIELDS.
           IF CNAMEL NOT = 0 MOVE CNAMEI TO R-NAME.
           IF CLIMITL = 0 MOVE LOW-VALUES TO SHOPMAPO
               GO TO 0510-NAME.
           MOVE CLIMITI TO TYPED.
           MOVE LOW-VALUES TO SHOPMAPO.
           PERFORM 0700-NUMBER.
           IF WORK-NO NOT NUMERIC
               MOVE 'A credit limit is whole pounds' TO MSGO
               GO TO 0500-EXIT.
           MOVE WORK-NUM TO R-LIMIT.
       0510-NAME.
           MOVE SPACES TO MSGO.
           IF R-NAME = SPACES
               MOVE 'A customer has a name' TO MSGO.
       0500-EXIT.
           EXIT.
       0600-SHOW.
           MOVE REC TO KEPT.
           MOVE R-NO TO CUSTNOO.
           MOVE R-NAME TO CNAMEO.
           MOVE R-BAL TO EDIT-BAL.
           MOVE EDIT-BAL TO BALANCEO.
           MOVE R-LIMIT TO EDIT-LIMIT.
           MOVE EDIT-LIMIT TO CLIMITO.
      * WHAT IS IN TYPED, TO THE RIGHT, WITH ZEROS BEFORE IT
       0700-NUMBER.
           MOVE '0000000' TO WORK-NO.
           MOVE 7 TO AT-W.
           PERFORM 0710-DIGIT VARYING AT-T FROM 7 BY -1
               UNTIL AT-T = 0.
       0710-DIGIT.
           IF T-CH (AT-T) NOT = SPACE AND T-CH (AT-T) NOT = LOW-VALUE
               MOVE T-CH (AT-T) TO W-CH (AT-W)
               SUBTRACT 1 FROM AT-W.
       0800-DATA.
           IF ERASE-IT = 'Y' GO TO 0810-WHOLE.
           EXEC CICS SEND MAP('SHOPMAP') MAPSET('SHOPSET')
               FROM(SHOPMAPO) DATAONLY FREEKB END-EXEC.
           GO TO 0820-WAIT.
       0810-WHOLE.
           EXEC CICS SEND MAP('SHOPMAP') MAPSET('SHOPSET')
               FROM(SHOPMAPO) ERASE FREEKB END-EXEC.
       0820-WAIT.
           EXEC CICS RETURN TRANSID('SHOP') COMMAREA(KEPT)
               LENGTH(80) END-EXEC.
       0900-LEAVE.
           EXEC CICS SEND TEXT FROM(GOODBYE) LENGTH(18)
               ERASE FREEKB END-EXEC.
           EXEC CICS RETURN END-EXEC.
       0950-FILE.
           MOVE WS-RESP TO SAID-NO.
           MOVE LOW-VALUES TO SHOPMAPO.
           MOVE FILE-SAID TO MSGO.
           GO TO 0800-DATA.
::END

::resource "CUSTFILE.JCL"
//CUSTFILE JOB (1),'CUSTOMERS',CLASS=A,MSGCLASS=A,MSGLEVEL=(1,1)
//* THE CUSTOMERS OF CUSTMNT: A VSAM FILE WITH KEYS, AND FOUR TO BEGIN
//* NUMBER 1-6, NAME 7-36, BALANCE 37-45 (PENCE; R IS 9 AND A MINUS),
//* LIMIT 46-52 (POUNDS), DAY CHANGED 53-58
//* ARCHITECTURE: TOM DYER.  CODE: CLAUDE (OPUS 5.6)
//DEFINE   EXEC PGM=IDCAMS
//SYSPRINT DD SYSOUT=*
//FIRST    DD *
001042Smith                         000125050000100026.361
001043Dyer & Daughter               000000000000500026.361
001050Falcon Hire                   00000999R000075026.350
002001O'Neill Stores                012345678025000026.360
/*
//SYSIN    DD *
  DELETE HERC01.CUSTOMER CLUSTER PURGE
  SET MAXCC = 0
  DEFINE CLUSTER ( NAME(HERC01.CUSTOMER) INDEXED -
         KEYS(6 0) RECORDSIZE(80 80) RECORDS(200 50) -
         FREESPACE(20 10) SHAREOPTIONS(2 3) VOLUMES(TSO001) UNIQUE )
  IF LASTCC = 0 THEN -
    REPRO INFILE(FIRST) OUTDATASET(HERC01.CUSTOMER)
  PRINT INDATASET(HERC01.CUSTOMER) CHARACTER
/*
//
::END

::resource strings.en
g.label = Transactions (CICS)
g.sys.os4 = AlchemyOS4
g.sys.mvs = MVS (KICKS)
g.col.script = Script
g.col.trans = Transactions
g.open = open
g.good = %1 as said
g.bad = not so
g.act.run = Run
g.act.start = Start
g.act.system = System
g.act.new = Example
g.act.send = Send
g.act.close = Close
g.cue.send = A transaction's id; or NAME=text; NAME=text; and a key: ENTER, PF1 to PF24
g.cue.new = (The input line is the terminal's keyboard after Start)
g.start = A script names maps, COBOL programs with EXEC CICS, files and transactions of the project, then says what a person types and what must be on the screen.  Example puts one into the project: a customer file, its screen and its program.  Run plays it; Start gives the terminal to you.
g.ready = Chosen: %1.  Run plays the script; Start gives the terminal to you; System changes between the two.
g.before.os4 = CICS/400 of AlchemyOS4, in this process.  A new system is made each time.
g.before.mvs = KICKS for TSO on MVS 3.8, on this computer's AlchemyOS3xx.  It takes about a minute to come up, and what is changed is not kept.
g.chosen = Now on %1.
g.choose = Choose a script in the list.
g.closed = The terminal is closed.
g.at = %1 on %2
g.howTo = Type a transaction's id (%1) and press Enter; then NAME=text for the fields, a semicolon between them, and a key at the end when it is not Enter: CUSTNO=1042 or CUSTNO=777; CNAME=Brown; PF6
g.started = Ready on %1: type a transaction's id.
g.sent = Sent: %1
g.ranOk = %1: all %2 as said, on %3, in %4 seconds.
g.notSo = The screen does not agree.
g.wrongAt = %1 line %2 is not so: %3.
g.step.ok = ok
g.step.wrong = NOT SO
g.lastScreen = The last screen:
g.notes = On the way there:
g.note.redefines = level 01 %1 and the %2 that redefine it went one level down, under 01 FILLER: this COBOL has no REDEFINES on level 01.
g.note.mapO = %1 is written %2: one record here, the same storage.
g.noProject = There is no project.
g.isThere = The example is in the project already.
g.made = The example is in the project: %1 documents.  Run plays it.
g.noMvs.page = MVS runs on a computer only, not on a page; AlchemyOS4 runs here too.
g.noMvs.unset = %1 is not set: the folders of AlchemyOS3xx, in the settings of the programs plugin or the environment.
g.noMvs.folder = There is no folder %1.
g.noMvs.state = There is no aos.state in %1: say  sh aos.sh start  first.
g.why.noFile = The project has no document whose file is %1.
g.why.twoWords = %1 needs two words.
g.why.noMap = No map set of the script has the map %1.
g.why.whatFor = %1 what?
g.why.noVerb = %1 is not a word of a script: job map program file transaction, then screen enter send shows refused.
g.why.tooLate = %1 belongs before the first screen, enter or send.
g.why.noCluster = No job of the script makes %1.
g.why.notIdcams = AlchemyOS4 takes only IDCAMS cards from a job, and this one has %1.
g.why.idcams = %1 of IDCAMS is not known here: DELETE, DEFINE CLUSTER, REPRO, PRINT, SET and IF are.
g.why.noKeys = A cluster needs INDEXED, KEYS(length offset) and RECORDSIZE(average largest).
g.why.noCards = The job has no cards for %1.
g.why.noKey = The terminal of AlchemyOS4 has no key %1.
g.why.noKicks = KICKS is not in %1: sh aos.sh build VOLUMES WORK 40-kicks
g.why.noState = There is no aos.state in %1: sh aos.sh start VOLUMES WORK
g.why.noAnswer = No answer from MVS after %1 seconds.
g.why.deskEnded = The process with MVS has ended: %1
::END

::resource strings.de
g.label = Transaktionen (CICS)
g.sys.os4 = AlchemyOS4
g.sys.mvs = MVS (KICKS)
g.col.script = Skript
g.col.trans = Transaktionen
g.open = offen
g.good = %1 wie gesagt
g.bad = stimmt nicht
g.act.run = Ausführen
g.act.start = Starten
g.act.system = System
g.act.new = Beispiel
g.act.send = Senden
g.act.close = Schließen
g.cue.send = Eine Transaktion; oder NAME=Text; NAME=Text; und eine Taste: ENTER, PF1 bis PF24
g.cue.new = (Nach Starten ist die Eingabezeile die Tastatur des Terminals)
g.start = Ein Skript nennt Masken, COBOL-Programme mit EXEC CICS, Dateien und Transaktionen des Projekts, dann was jemand tippt und was auf dem Bildschirm stehen muss.  Beispiel legt eines ins Projekt: eine Kundendatei, ihre Maske und ihr Programm.  Ausführen spielt es ab; Starten gibt Ihnen das Terminal.
g.ready = Gewählt: %1.  Ausführen spielt das Skript ab; Starten gibt Ihnen das Terminal; System wechselt zwischen beiden.
g.before.os4 = CICS/400 von AlchemyOS4, in diesem Prozess.  Jedes Mal wird ein neues System gemacht.
g.before.mvs = KICKS for TSO auf MVS 3.8, auf dem AlchemyOS3xx dieses Rechners.  Es braucht etwa eine Minute, und Änderungen bleiben nicht.
g.chosen = Jetzt auf %1.
g.choose = Ein Skript in der Liste wählen.
g.closed = Das Terminal ist geschlossen.
g.at = %1 auf %2
g.howTo = Eine Transaktion (%1) tippen, Eingabetaste; dann NAME=Text für die Felder, ein Semikolon dazwischen, und am Ende eine Taste, wenn es nicht Enter ist: CUSTNO=1042 oder CUSTNO=777; CNAME=Brown; PF6
g.started = Bereit auf %1: eine Transaktion tippen.
g.sent = Gesendet: %1
g.ranOk = %1: alle %2 wie gesagt, auf %3, in %4 Sekunden.
g.notSo = Der Bildschirm stimmt nicht überein.
g.wrongAt = %1 Zeile %2 stimmt nicht: %3.
g.step.ok = ok
g.step.wrong = FALSCH
g.lastScreen = Der letzte Bildschirm:
g.notes = Auf dem Weg dorthin:
g.note.redefines = Stufe 01 %1 und die %2, die es neu definieren, stehen eine Stufe tiefer, unter 01 FILLER: dieses COBOL kennt kein REDEFINES auf Stufe 01.
g.note.mapO = %1 heißt hier %2: ein Satz, derselbe Speicher.
g.noProject = Es gibt kein Projekt.
g.isThere = Das Beispiel ist schon im Projekt.
g.made = Das Beispiel ist im Projekt: %1 Dokumente.  Ausführen spielt es ab.
g.noMvs.page = MVS läuft nur auf einem Rechner, nicht auf einer Seite; AlchemyOS4 läuft auch hier.
g.noMvs.unset = %1 ist nicht gesetzt: die Ordner von AlchemyOS3xx, in den Einstellungen des Programm-Plugins oder der Umgebung.
g.noMvs.folder = Es gibt keinen Ordner %1.
g.noMvs.state = In %1 gibt es kein aos.state: zuerst  sh aos.sh start
g.why.noFile = Das Projekt hat kein Dokument mit der Datei %1.
g.why.twoWords = %1 braucht zwei Wörter.
g.why.noMap = Kein Mapset des Skripts hat die Maske %1.
g.why.whatFor = %1 was?
g.why.noVerb = %1 ist kein Wort eines Skripts: job map program file transaction, dann screen enter send shows refused.
g.why.tooLate = %1 gehört vor das erste screen, enter oder send.
g.why.noCluster = Kein Job des Skripts macht %1.
g.why.notIdcams = AlchemyOS4 nimmt aus einem Job nur IDCAMS-Karten, und dieser hat %1.
g.why.idcams = %1 von IDCAMS ist hier nicht bekannt: DELETE, DEFINE CLUSTER, REPRO, PRINT, SET und IF sind es.
g.why.noKeys = Ein Cluster braucht INDEXED, KEYS(Länge Abstand) und RECORDSIZE(Mittel Größtes).
g.why.noCards = Der Job hat keine Karten für %1.
g.why.noKey = Das Terminal von AlchemyOS4 hat keine Taste %1.
g.why.noKicks = KICKS ist nicht in %1: sh aos.sh build VOLUMES WORK 40-kicks
g.why.noState = In %1 gibt es kein aos.state: sh aos.sh start VOLUMES WORK
g.why.noAnswer = Nach %1 Sekunden keine Antwort von MVS.
g.why.deskEnded = Der Prozess mit MVS ist zu Ende: %1
::END
