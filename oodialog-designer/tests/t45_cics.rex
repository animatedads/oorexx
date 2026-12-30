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

/* t45_cics.rex -- (v0.89) transactions: the shop example on AlchemyOS4 from a script, by hand, and
   what is refused; and, when AOS_HOME, AOS_VOLUMES and AOS_WORK are set, the same script on MVS.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
fails = 0; checks = 0; nl = "0a"x
.OodUi~use("en")
pr = .OodProject~new("Shop"); p = .CicsPlugin~new; p~host = .T45Host~new
v = p~openView("cics", .T45Context~new(pr))
/* its classes gathered from the estate; from here on there is none, as on a page */
ignore = .CageClasses~home("", .CageClasses~temp)
e = value("ESTATE_PACKAGES", "", "ENVIRONMENT")
call check "no script yet: what to do is said", v~rows~items = 0 & v~detail(0)~pos("Example") > 0
call check "the example: four documents", v~act("new", 0, "")~pos("4 documents") > 0 & pr~docs~items = 4 & v~act("new", 0, "")~pos("already") > 0
call check "  the script is a row, with its transaction", v~rows[1]~toString("L", " ")~strip == "SHOP SHOP" & v~doc(1)~file == "SHOP.kicks"
a = v~act("run", 1, "")
call check "Run on AlchemyOS4: the whole script" a, a~pos("all 15 as said") > 0 & a~pos("AlchemyOS4") > 0
r = v~detail(1)
call check "  the report: steps, the last screen, what was changed on the way", r~pos("ok        ") > 0 & r~pos("SHOP has ended") > 0 & r~pos("WORK-NO") > 0 & r~pos("SHOPMAPO is written SHOPMAPI") > 0
call check "  the row says so", v~rows[1][3] == "15 as said"
kicks = pr~docNamed("SHOP"); was = kicks~text
kicks~setText(was~changeStr("shows 1,250.50", "shows 1,250.51"), .nil)
a = v~act("run", 1, ""); s = v~showDoc; n = 0; do l over kicks~text~makeArray(nl); n += 1; if l == "shows 1,250.51" then leave; end
call check "a line that is not so: its number, and it is chosen", a~pos("line" n "is not so") > 0 & s \== .nil
if s \== .nil then call check "  the very text", kicks~text~substr(s[2], s[3]) == "shows 1,250.51" & s[4] == "HERE"
kicks~setText(was~changeStr("map SHOPSET.bms", "map SHOPS.bms"), .nil)
call check "a file that the project has not", v~act("run", 1, "")~pos("no document whose file is SHOPS.bms") > 0
kicks~setText(was~changeStr("enter SHOP", "enters SHOP"), .nil)
call check "a word that is none", v~act("run", 1, "")~pos("enters is not a word of a script") > 0
kicks~setText(was, .nil)
cob = pr~docNamed("SHOPCUST"); prog = cob~text
cob~setText(prog~changeStr("MOVE KEY-6 TO FILE-KEY.", "MOVE KEY-6 TO FILE-KEE."), .nil)
a = v~act("run", 1, ""); n = 0; do l over cob~text~makeArray(nl); n += 1; if l~pos("FILE-KEE") > 0 then leave; end
call check "a fault in the program: the line of the source, not of what was compiled" a, a~pos("line SHOPCUST" n")") > 0
cob~setText(prog, .nil)
a = v~act("start", 1, "")
call check "Start: the terminal is the person's" a, a~pos("Ready on AlchemyOS4") > 0 & v~enterAct == "send" & v~doc(1) == .nil
v~act("send", 1, "shop"); call check "  a transaction's id", v~detail(1)~pos("Type a number and press Enter") > 0
v~act("send", 1, "CUSTNO=1042"); call check "  a field and Enter", v~detail(1)~pos("Smith") > 0
v~act("send", 1, "PF9"); call check "  a key: the form keeps what it showed", v~detail(1)~translate(" ", "_")~pos("That key does nothing here") > 0 & v~detail(1)~pos("Smith") > 0
call check "  what the terminal cannot is said", v~act("send", 1, "PA1")~pos("no key PA1") > 0 & v~act("send", 1, "CLIMIT=123456789")~pos("CLIMIT has 7 places") > 0
v~act("close", 1, ""); call check "Close: the script is there again", v~doc(1) == kicks & v~enterAct == ""
/* the pieces */
s = cicsShape(.array~of("       01  A PIC X(4).", "       01  B REDEFINES A PIC 9(4).", "       01  C.", "           05  D PIC X.", "           MOVE MO TO MOX."), .array~of("M"))
call check "level 01 with a REDEFINES goes one level down, the lines keep their numbers", s[1]~items = 6 & s[1][1] == "       01  FILLER." & s[1][3] == "       02  B REDEFINES A PIC 9(4)." & s[2]~toString("L", " ") == "1 1 2 3 4 5" & s[1][4] == "       01  C."
call check "  only the whole word is the map's", s[1][6] == "           MOVE MI TO MOX."
i = .CicsIdcams~new(.array~of("//J JOB", "//S EXEC PGM=IDCAMS", "//SYSIN DD *", " DEFINE CLUSTER (NAME(A.B) NONINDEXED -", " RECORDSIZE(80 80))", "/*"))
call check "a cluster without keys is refused", i~why == "noKeys"
i = .CicsIdcams~new(.array~of("//J JOB", "//S EXEC PGM=IEBGENER"))
call check "a job that is not IDCAMS as well", i~why == "notIdcams" || "09"x || "PGM=IEBGENER"
i = .CicsIdcams~new(.array~of("//J JOB", "//S EXEC PGM=IDCAMS", "//D DD DATA,DLM=ZZ", "//x", "ZZ", "//SYSIN DD *", " DEFINE CLUSTER (NAME(A.B) KEYS(3 2) RECORDSIZE(8 9))", " IF LASTCC = 0 THEN REPRO INFILE(D) OUTDATASET(A.B)", "/*"))
call check "cards with a DLM, a key inside of the record", i~why == "" & i~clusters[1]["RECORDS"]~toString == "//x      " & i~clusters[1]["OFFSET"] = 2
call check "without AlchemyOS3xx System says what is missing", noMvs(v)
if value("AOS_WORK", , "ENVIRONMENT") \== "" & \oodOnWasm() then do
  say "MVS itself"
  v~act("system", 0, ""); a = v~act("run", 1, "")
  call check "Run on MVS: the same script" a, a~pos("all 15 as said") > 0 & a~pos("MVS") > 0
  if a~pos("15 as said") = 0 then say v~detail(1)
  a = v~act("start", 1, ""); v~act("send", 1, "SHOP"); v~act("send", 1, "CUSTNO=1042")
  call check "Start on MVS: by hand" a, v~detail(1)~pos("Smith") > 0
  v~act("send", 1, "PF9"); call check "  PF9 keeps the form as well", v~detail(1)~pos("That key does nothing here") > 0 & v~detail(1)~pos("Smith") > 0
  v~act("close", 1, "")
end
else say "  (MVS itself: not run)"
ignore = value("ESTATE_PACKAGES", e, "ENVIRONMENT")
say "t45_cics:" checks - fails "of" checks "checks passed"
return fails
check: procedure expose fails checks
  use arg what, ok
  checks += 1
  if ok then say "  ok  " what; else do; fails += 1; say "  FAIL" what; end
  return
noMvs: procedure
  use arg v
  if value("AOS_WORK", , "ENVIRONMENT") \== "" & \oodOnWasm() then return .true
  a = v~act("system", 0, ""); b = v~act("run", 1, ""); ignore = v~act("system", 0, "")
  return a~pos("Now on MVS") > 0 & (a~pos("is not set") > 0 | a~pos("not on a page") > 0) & v~on == "OS4"
::class T45Host
::attribute folder get
::method init
  expose folder
  folder = value("T45_PLUGINS", , "ENVIRONMENT")
::method plugin
  raise syntax 93.900 array("no")
::class T45Context
::attribute project
::attribute design
::method init
  self~project = arg(1); self~design = .nil
::requires "OodProject.cls"
::requires "CicsPlugin.cls"
