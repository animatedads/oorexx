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

/* Decks.cls -- a program and what it calls as cards, for the two hosts of the estate.
     os3Deck(unit, go)   JCL for AlchemyOS3xx: IBM's ANS COBOL compiler, linkage editor, and the run when go is .true
     os4Deck(unit, go, library)   a job stream of OS/400 (//BCHJOB, //DATA, //ENDBCHJOB) for AlchemyOS4: files, then programs, then CALL
   In a COBOL source for OS3xx a comment can carry a card of the run.  With * in column 7:  // behind it is a card of JCL (GO. may
   stand before the DD name), < behind it is a card of data.  See examples/WAGES.cob.
   So a program and the files it wants stay in one member.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::routine os3Deck public                   -- .Array of cards, without the JOB statement
  use strict arg unit, go = .true
  out = .array~new; ms = unit~members; more = .array~new
  do i = ms~items to 1 by -1                                          -- what is called first; the main program last, so its name is the entry
    m = ms[i]; lines = m[3]~changeStr("0d"x, "")~makeArray("0a"x)
    k = 0
    do l over lines
      k += 1
      if l~length > 80 then do; t = m[1] "line" k "is longer than a card of 80."; raise syntax 93.900 array(t); end
      if l~left(2) == "//" | l~left(2) == "/*" then do; t = m[1] "line" k "begins with" l~left(2)": the reader of MVS would take it for JCL."; raise syntax 93.900 array(t); end
      if l~substr(7, 1) \== "*" & (l~upper~pos("EXEC CICS") > 0 | l~upper~pos("EXEC KICKS") > 0) then do; t = m[1] "line" k "is for KICKS (EXEC CICS): plugins/rpg/Kicks.rex takes it there, not a deck."; raise syntax 93.900 array(t); end
      if l~substr(7, 3) == "*//" then more~append(l~substr(8)~strip("T"))
      if l~substr(7, 2) == "*<" then more~append(l~substr(9)~strip("T"))
    end
    out~append("//C"i~left(7) "EXEC PGM=IKFCBL00,REGION=2048K,")
    out~append("//             PARM='LOAD,SUPMAP,SIZE=1024K,BUF=512K'")
    out~append("//SYSPRINT DD SYSOUT=*")
    do u = 1 to 4; out~append("//SYSUT"u "  DD UNIT=SYSDA,SPACE=(460,(700,100))"); end
    out~append("//SYSLIN   DD DSN=&&OBJ,DISP=(MOD,PASS),UNIT=SYSDA,SPACE=(80,(500,100))")
    out~append("//SYSIN    DD *")
    out~appendAll(lines)
    out~append("/*")
  end
  if \go then return out
  out~append("//LKED     EXEC PGM=IEWL,PARM='LIST,LET',COND=(5,LT)")
  out~append("//SYSLIN   DD DSN=&&OBJ,DISP=(OLD,DELETE)")
  out~append("//         DD *")
  out~append("  ENTRY" ms[1][1]~left(8)~strip)
  out~append("/*")
  out~append("//SYSLMOD  DD DSN=&&GODATA(RUN),DISP=(NEW,PASS),UNIT=SYSDA,")
  out~append("//            SPACE=(1024,(50,20,1))")
  out~append("//SYSLIB   DD DSN=SYS1.COBLIB,DISP=SHR")
  out~append("//SYSUT1   DD UNIT=SYSDA,SPACE=(1024,(50,20))")
  out~append("//SYSPRINT DD SYSOUT=*")
  out~append("//GO       EXEC PGM=*.LKED.SYSLMOD,COND=(5,LT)")
  out~append("//SYSOUT   DD SYSOUT=*")
  do l over more
    l = l~changeStr("//GO.", "//"); out~append(l)
    if l~left(2) == "//" & l~length > 71 then do; t = "a card of JCL goes past column 71:" l; raise syntax 93.900 array(t); end
  end
  return out

::routine os4Deck public
  use strict arg unit, go = .true, library = ""                       -- without a library a job of a stream works in that of its user, QGPL
  ms = unit~members; head = "//BCHJOB JOB("ms[1][1]~left(10)~strip")"; library = library~strip~upper
  if library \== "" then do
    if library~length > 10 | library~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789$#@_.") > 0 | pos(library~left(1), "0123456789_.") > 0 then do
      t = "No name of a library:" library; raise syntax 93.900 array(t); end
    head = head "CURLIB("library")"
  end
  out = .array~of(head)
  kinds = "dds dspf rpg rpgle clp cbl"; verbs = "CRTPF CRTDSPF CRTRPGPGM CRTBNDRPG CRTCLPGM CRTCBLPGM"
  do pass = 1 to 2; do i = ms~items to 1 by -1
    m = ms[i]; k = wordpos(m[2], kinds)
    if k = 0 then do; t = m[1]": AlchemyOS4 has no compiler for" m[2]"."; raise syntax 93.900 array(t); end
    if (k <= 2) \= (pass = 1) then iterate
    lines = m[3]~changeStr("0d"x, "")~makeArray("0a"x); stop = "//"; n = 0; again = .true
    do while again                                                      -- // in places 1 and 2 of a source would end it: another end, that no line of it begins with
      again = .false; do l over lines; if l~abbrev(stop) then again = .true; end
      if again then do; n += 1; stop = "ENDDATA"n; end
    end
    card = "//DATA FILETYPE(*SRC)"; if n > 0 then card = card "ENDCHAR('"stop"')"
    out~append(card); out~appendAll(lines); out~append(stop)
    what = "PGM"; if k <= 2 then what = "FILE"
    out~append(verbs~word(k) what"("m[1]") SRCFILE(QINLINE)")
  end; end
  if go then out~append("CALL PGM("ms[1][1]")")
  out~append("//ENDBCHJOB")
  return out
