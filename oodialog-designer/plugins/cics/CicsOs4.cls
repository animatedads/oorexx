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

/* CicsOs4.cls -- (v0.89) a transaction on AlchemyOS4: CICS/400 of
   oorexx_as400_platform (lane as400-platform, Claude (Opus 5.6); COBOL/400
   Claude (Fable 5.2)), used unchanged, in this process: also on a page.
     system = .CicsOs4~new(home, folder)    home: the folder of its classes (CageClasses), folder: an empty one for the system
   A program written for KICKS (ANS COBOL of 1968) goes in with two changes, which
   keep its meaning and are told (notes):
     - AlchemyOS4's COBOL has no REDEFINES on level 01.  The items go one level
       down, under an 01 FILLER.
     - Its symbolic map is one record NAMEI; IBM's NAMEO redefines it, so it is
       the same storage.  NAMEO is written NAMEI.
   A VSAM file is a physical file with a key, made from the job's IDCAMS cards.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class CicsOs4 public subclass CicsSystem
::constant LIB "CICSTX"
::constant GROUP "TXG"
::constant REGION "TX01"
::attribute notes get
::attribute system get
::method init
  expose home folder system job session notes maps clusters lineOf
  use strict arg home, folder
  notes = .array~new; maps = .array~new; clusters = .directory~new; lineOf = .directory~new; session = .nil
  if \.local~hasIndex("OOD.CICS.OS4") then do      -- (loaded once in a session: some hundred class files)
    .CageClasses~terminal(home)
    .local["OOD.CICS.OS4"] = .array~of(.context~package~loadPackage(home"/src/As400System.cls"), .context~package~loadPackage(home"/src/As400Session.cls"))
    call cicsQuickly .local["OOD.CICS.OS4"][1]
  end
  system = .local["OOD.CICS.OS4"][1]~findClass("As400System")~new(folder)
  job = system~newJob("DESIGNER", "QSECOFR")
  do c over .array~of("CRTLIB" self~LIB, "CHGCURLIB" self~LIB, "CRTSRCPF QMAPSRC", "CRTSRCPF QLBLSRC", "CRTSRCPF QDDSSRC", "CRTCICSGRP" self~LIB self~GROUP)
    why = self~cl(c)
    if why \== "" then call oodRefuse why
  end
::method cl private                        -- a command: "" or what it said
  expose job
  use strict arg command
  o = job~do(command)
  if o~ok then return ""
  return o~text
::method source private
  expose system
  use strict arg file, member, lines
  system~library(self~LIB)~find(file, "*FILE")~put(member, lines)
::method entry private
  use strict arg table, rest
  return self~cl("ADDCICS"table self~LIB self~GROUP rest)
::method setUp
  expose maps clusters notes
  use strict arg verb, name, lines
  select case verb
    when "job" then return self~cards(lines)
    when "map" then do
      self~source("QMAPSRC", name, lines)
      why = self~cl("CRTCICSMAP" name)
      if why == "" then why = self~entry("PPT", name "CICSMAP(*YES)")
      if why == "" then maps~appendAll(cicsMapNames(lines))
      return why
    end
    when "program" then do
      s = cicsShape(lines, maps)
      do n over s[3]; notes~append(name":" n); end
      self~source("QLBLSRC", name, s[1])
      why = self~cl("CRTCICSCBL" name)
      if why \== "" then return cicsLines(why, s[2])
      return self~entry("PPT", name)
    end
    when "file" then do
      parse upper var name dd dataset
      c = clusters[dataset]
      if c == .nil then return .array~of("noCluster", dataset)~toString("L", "09"x)
      return self~entry("FCT", dd "FILE("self~LIB"/"c") RCDACT(*READ *ADD *UPD *DLT *BROWSE) RECOVER(*NO)")
    end
    when "transaction" then return self~entry("PCT", name~upper~word(1) "PGMID("name~upper~word(2)")")
    otherwise nop
  end
  return "noVerb" || "09"x || verb
::method cards private                     -- a job with IDCAMS: its clusters become physical files
  expose clusters notes
  use strict arg lines
  j = .CicsIdcams~new(lines)
  if j~why \== "" then return j~why
  do c over j~clusters
    name = c["NAME"]~substr(c["NAME"]~lastPos(".") + 1)~left(10)~strip
    size = c["SIZE"]; key = c["KEY"]; off = c["OFFSET"]
    dds = .array~of("     A                                      UNIQUE", "     A          R" name"R"); parts = .array~new
    if off > 0 then parts~append(.array~of("BEFORE", 1, off))
    parts~append(.array~of("KEYF", off + 1, key))
    if off + key < size then parts~append(.array~of("AFTER", off + key + 1, size - off - key))
    do f over parts; dds~append("     A            "f[1]~left(10) || f[3]~right(6)"A"); end
    dds~append("     A          K KEYF")
    self~source("QDDSSRC", name, dds)
    why = self~cl("CRTPF" name "SRCFILE(QDDSSRC)")
    if why \== "" then return why
    do r over c["RECORDS"]
      v = ""
      do f over parts; v = v", ''"r~substr(f[2], f[3])~changeStr("'", "''''")"''"; end
      why = self~cl("RUNSQL SQL('INSERT INTO" name "VALUES("v~substr(3)")')")
      if why \== "" then return why
    end
    clusters[c["NAME"]] = name
    notes~append(c["NAME"]": CRTPF" self~LIB"/"name"," c["RECORDS"]~items)
  end
  return ""
::method start
  expose system session
  do c over .array~of("ADDCICSGLT" self~LIB self~GROUP self~LIB self~GROUP, "ADDCICSSIT" self~LIB self~GROUP self~LIB self~GROUP, "STRCICS" self~REGION)
    why = self~cl(c)
    if why \== "" then call oodRefuse why
  end
  session = .local["OOD.CICS.OS4"][2]~findClass("As400Session")~new(system, "DSP01")
  do x over .array~of("USER=QSECOFR", "CMDLINE=CHGCURLIB" self~LIB, "CMDLINE=STRCICSUSR" self~REGION)
    why = session~send(x)
    if why \== "" then call oodRefuse why
  end
::method fields                            -- (its screen knows its fields by their names)
  return ""
::method enter
  expose session
  use strict arg text
  return session~send("TRAN="text)
::method send
  expose session
  use strict arg text
  out = ""
  do p over text~makeArray(";")
    p = p~strip
    if p~pos("=") = 0 then do
      k = p~upper
      if k~left(2) == "PF" then p = "F"k~substr(3)
      if k == "CLEAR" | k~left(2) == "PA" & k~substr(3)~dataType("W") then return "noKey" || "09"x || k
    end
    if p \== "" then out = out || copies("; ", out \== "") || p
  end
  if out == "" then out = "ENTER"
  return session~send(out)
::method rows
  expose session
  out = .array~new
  do r over session~screen; out~append(r~translate(" ", "00"x)~left(80)); end
  return out
::method close
  expose system session
  if session \== .nil then ignore = session~send("SYSREQ 2")   -- (what runs there ends)
  session = .nil; system = .nil
  return ""

/* ---- At the end of a run the platform keeps the storage of every program in it, for a later call: 5 MB each.
   Each EXEC CICS is a small program of its own there (a stand-in, @ and seven characters), which keeps nothing;
   with twelve programs that was 5 of the 7 seconds of a turn.  Here a stand-in counts as one that has ended (E),
   and that is all that changes.  Reported to lane as400-platform; needless when it is mended there. ---- */
::routine cicsQuickly
  use strict arg package
  c = package~findClass("As400Run")
  if c == .nil then return
  signal on syntax name no                 -- (a later version without that method: nothing to do)
  was = c~method("WAYOF")
  c~define("WAYOF_AS_IT_WAS", was)
  c~define("WAYOF", .Method~new("WAYOF", .array~of("use strict arg p, base", "if p~cics == '' then if p~language == 'ibm-cl' then if p~name~length = 8 then if p~name~left(1) == '@' then return 'E'", "return self~wayOf_as_it_was(p, base)")))
no:
  return

/* ---- a KICKS program as AlchemyOS4's COBOL takes it: .array(lines, the source's line for each, notes) ---- */
::routine cicsShape public
  use strict arg lines, maps
  out = .array~new; from = .array~new; notes = .array~new; words = .array~new; under = .directory~new; n = 0
  do l over lines
    u = ""
    if l~substr(7, 1) == " " then u = l~left(72)~substr(8)~upper~space
    words~append(u)
    if u~word(1) == "01" & u~word(3) == "REDEFINES" then do; x = u~word(4)~strip("T", "."); if under~hasIndex(x) then under[x] += 1; else under[x] = 1; end
  end
  used = .set~new
  do l over lines
    n += 1; u = words[n]
    if u~word(1) == "01" then do
      name = u~word(2)~strip("T", "."); again = u~word(3) == "REDEFINES"
      if under~hasIndex(name) & \again then do
        out~append("       01  FILLER."); from~append(n)
        notes~append("redefines" || "09"x || name || "09"x || under[name])
      end
      if again | under~hasIndex(name) then l = l~overlay("02", l~pos("01", 8))
    end
    do m over maps
      was = l; l = cicsWord(l, m"O", m"I")
      if was \== l & \used~hasIndex(m) then do; used~put(m); notes~append("mapO" || "09"x || m"O" || "09"x || m"I"); end
    end
    out~append(l); from~append(n)
  end
  return .array~of(out, from, notes)
::routine cicsWord                         -- the word A as B, of the same length, outside of remarks
  use strict arg l, a, b
  if l~substr(7, 1) == "*" then return l
  p = l~caselessPos(a)
  do while p > 0
    x = " "; if p > 1 then x = l~substr(p - 1, 1)
    y = l~substr(p + a~length, 1)
    if \(x~dataType("A") | x == "-") & \(y~dataType("A") | y == "-") then l = l~overlay(b, p)
    p = l~caselessPos(a, p + a~length)
  end
  return l
::routine cicsLines public                 -- "line 29" or "line SHOPCUST 29" of a message, as the source has it
  use strict arg text, from
  out = ""
  do while text~caselessPos("line ") > 0
    p = text~caselessPos("line ") + 5
    out = out || text~left(p - 1); text = text~substr(p); n = text~word(1)
    if n~dataType("S") then do; out = out || n" "; text = text~subWord(2); end   -- (the member's name)
    k = verify(text, "0123456789"); if k = 0 then k = text~length + 1
    if k = 1 then iterate
    n = text~left(k - 1); text = text~substr(k)
    if n >= 1 & n <= from~items then n = from[n]
    out = out || n
  end
  return out || text

/* ---- the IDCAMS cards that a script's job has: DEFINE CLUSTER and REPRO; anything else is refused by name ---- */
::class CicsIdcams public
::attribute clusters get                   -- .array of .directory NAME SIZE KEY OFFSET RECORDS
::attribute why get
::method init
  expose clusters why
  use strict arg lines
  clusters = .array~new; why = ""; data = .directory~new; dd = ""; end = "/*"; programs = 0
  do l over lines
    if dd \== "" then do
      if l~left(2) == end then do; dd = ""; iterate; end
      if end \== "/*" | l~left(2) \== "//" then do; data[dd]~append(l~left(80)); iterate; end
      dd = ""
    end
    if l~left(3) == "//*" | l~left(2) \== "//" then iterate
    parse upper var l "//" name op rest
    if op == "EXEC" then do
      programs += 1
      if rest~pos("PGM=IDCAMS") = 0 then do; why = "notIdcams" || "09"x || rest~word(1); return; end
    end
    if op == "DD" then if rest~word(1)~abbrev("*") | rest~word(1)~abbrev("DATA") then do
      dd = name; data[dd] = .array~new; end = "/*"
      if rest~pos("DLM=") > 0 then do; parse var rest "DLM=" end .; end = end~strip("B", "'")~left(2); end
    end
  end
  if data["SYSIN"] == .nil then do; why = "notIdcams" || "09"x || "SYSIN"; return; end
  cards = ""
  do l over data["SYSIN"]                  -- a sign at the end: it goes on in the next card
    l = l~left(72)~strip
    if l~right(1) == "-" | l~right(1) == "+" then cards = cards l~left(l~length - 1)
    else cards = cards l || "0a"x
  end
  do c over cards~makeArray("0a"x)
    c = c~space~upper
    do while c~pos("/*") > 0; parse var c a "/*" "*/" b; c = (a b)~space; end
    if c~word(1) == "IF" then do; parse var c "THEN" c; c = c~strip; end
    if c~word(1) == "ELSE" then c = c~subWord(2)
    select case c~word(1)
      when "", "DELETE", "SET", "PRINT", "LISTCAT", "VERIFY" then nop
      when "DEFINE" then self~define(c)
      when "REPRO" then self~repro(c, data)
      otherwise why = "idcams" || "09"x || c~word(1)
    end
    if why \== "" then return
  end
::method define private
  expose clusters why
  use strict arg c
  if c~word(2)~left(7) \== "CLUSTER" & c~word(2) \== "CL" then do; why = "idcams" || "09"x || c~subWord(1, 2); return; end
  if wordPos("NONINDEXED", c~translate("  ", "()")) + wordPos("NUMBERED", c~translate("  ", "()")) + wordPos("LINEAR", c~translate("  ", "()")) > 0 then do; why = "noKeys"; return; end
  d = .directory~new; d["RECORDS"] = .array~new
  parse var c "NAME" "(" name ")"; d["NAME"] = name~strip~strip("B", "'")
  parse var c "KEYS" "(" key offset ")"; parse var c "RECORDSIZE" "(" . size ")"
  if key == "" | \key~dataType("W") | \offset~dataType("W") | \size~strip~dataType("W") then do; why = "noKeys"; return; end
  d["KEY"] = key + 0; d["OFFSET"] = offset + 0; d["SIZE"] = size + 0
  clusters~append(d)
::method repro private
  expose clusters why
  use strict arg c, data
  parse var c "INFILE" "(" dd ")"; parse var c "OUTDATASET" "(" name ")"; name = name~strip~strip("B", "'")
  if data[dd~strip] == .nil then do; why = "noCards" || "09"x || dd; return; end
  do d over clusters
    if d["NAME"] == name then do; do r over data[dd~strip]; d["RECORDS"]~append(r~left(d["SIZE"])); end; return; end
  end
  why = "noCluster" || "09"x || name

::requires "OodPlugins.cls"
::requires "CicsScript.cls"
::requires "../cage/CageClasses.cls"
