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

/* Tso3270.cls -- a map as assembler (IFOX00) for a full-screen program under TSO
   on MVS 3.8, where there is no BMS: TPUT FULLSCR and TGET ASIS.
   The fields lie in the data stream itself: a program moves characters to
   NAME, calls PANEL, and finds what was typed in the same NAME.
       LA    1,mapname
       BAL   14,PANEL        AID in PANELAID, R15 not 0: nobody is there
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */
::requires "Bms3270Target.cls"

::class Tso3270 public inherit ScreenModule
::attribute target
::method init
  use strict arg target = (.Bms3270Target~new)
  self~target = target
::method map                               -- the data stream with its fields, and the table of the entry fields
  use strict arg file, record
  t = self~target
  do x over t~problems(file); if x~severity == "ERROR" then raise syntax 93.900 array(x~string"."); end
  o = .array~new; n = record~name; cur = t~cursorField(file, record)
  o~append("*")
  o~append("*  MAP" n "OF" file~name", BY THE SCREEN DESIGNER FROM ITS BMS")
  o~append("*")
  o~append(asm(n, "DS", "0F"))
  o~append(asm("", "DC", "A("n"S,"n"E-"n"S,"n"T)"))
  o~append(asm(n"S", "DC", "X'27F5C3'", "ESCAPE, ERASE AND WRITE, KEYBOARD FREE"))
  do p over t~pieces(file, record)
    f = p[3]; ic = ""; if f \== .nil then if f == cur then ic = "13"
    at = p[1] % file~columns + 1","p[1] // file~columns + 1
    o~append(asm("", "DC", "X'11"t~class~address(p[1])~c2x || p[2]~c2x || ic"'", at))
    if f == .nil then iterate
    if \f~isConstant then do
      if p[4]~strip == "" then o~append(asm(f~name, "DC", "CL"t~cells(f)"' '"))
      else o~append(asm(f~name, "DC", "CL"t~cells(f)"'"asmText(p[4]~strip("T"))"'"))
      iterate
    end
    s = p[4]~strip("T")
    do while s \== ""; one = s~left(40)~strip("T"); if s~length > 40 then one = s~left(40); o~append(asm("", "DC", "C'"asmText(one)"'")); s = s~substr(41); end
  end
  o~append(asm(n"E", "EQU", "*"))
  o~append(asm(n"T", "DS", "0C", "BUFFER ADDRESS, LENGTH-1, FIELD"))
  do f over t~inOrder(file, record)
    if \f~inputCapable | f~isConstant then iterate
    o~append(asm("", "DC", "X'"t~class~address(t~place(file, f~row, f~column))~c2x"',AL1("t~cells(f) - 1"),AL3("f~name")"))
  end
  o~append(asm("", "DC", "X'FF'"))
  return o
::method routine                           -- PANEL: shows a map, waits for a key, takes what was typed.  Once in a program
  return .resources["PANEL"]~makeArray
::method program                           -- a source with  *INCLUDE MAP name  and  *INCLUDE PANEL  -> whole, .Array of cards
  use strict arg lines, file
  o = .array~new
  do l over lines
    parse upper var l "*INCLUDE" what name .
    if l~upper~abbrev("*INCLUDE ") then do
      if what == "PANEL" then o~appendAll(self~routine)
      else if what == "MAP" then do
        r = file~record(name); if r == .nil then raise syntax 93.900 array("There is no map" name "in" file~name".")
        o~appendAll(self~map(file, r))
      end
      else raise syntax 93.900 array("*INCLUDE" what "is not known: MAP name, or PANEL.")
      iterate
    end
    o~append(l~strip("T"))
  end
  return o
::method job                               -- .Array of cards: assembled and linked into a library, run with TSO's CALL
  use strict arg name, library, program, user = ""
  o = .array~new
  o~append("//"name~left(8)" JOB (1),'"name"',CLASS=A,MSGCLASS=A,MSGLEVEL=(1,1)" || copies(",", user \== ""))
  if user \== "" then o~append("//         "user)
  o~append("//LIBRARY EXEC PGM=IEFBR14            MADE ONCE, THEN USED AGAIN")
  o~append("//LIBRARY  DD DSN="library",DISP=(MOD,CATLG),")
  o~append("//             UNIT=SYSDA,VOL=SER=TSO001,SPACE=(TRK,(5,5,5)),")
  o~append("//             DCB=(RECFM=U,BLKSIZE=13030)")
  o~append("//ASM     EXEC ASMFCL,PARM.ASM='OBJECT,NODECK,XREF(SHORT)',")
  o~append("//             PARM.LKED='LIST,MAP'")
  o~append("//ASM.SYSLIB DD DSN=SYS1.MACLIB,DISP=SHR")
  o~append("//         DD DSN=SYS1.AMODGEN,DISP=SHR")
  o~append("//ASM.SYSIN DD *")
  o~appendAll(program)
  o~append("/*")
  o~append("//LKED.SYSLMOD DD DSN="library"("name"),DISP=SHR")
  o~append("//")
  do i = 1 to o~items                                                    -- column 72 continues a card: only a macro call may, and then the next one begins in column 16
    l = o[i]; if l~length < 72 then iterate
    n = o[i + 1]; if n == .nil then n = ""
    if l~length > 72 | l~left(1) == "*" | n~left(15) \= "" | n~substr(16, 1) == " " then raise syntax 93.900 array("Card" i "runs over column 71; column 72 continues it:" l)
  end
  return o
::routine asm
  use strict arg label, op, operand, note = ""
  l = label~left(8) op~left(5) operand
  at = max(35, l~length + 1); if note \== "" & at + note~length < 71 then l = l~left(at)note
  return l~strip("T")
::routine asmText
  use strict arg t
  return t~changeStr("'", "''")~changeStr("&", "&&")

::resource PANEL
*
*  PANEL: SHOW THE MAP AT R1, WAIT FOR A KEY, TAKE WHAT WAS TYPED
*         R1 -> A(STREAM),A(LENGTH),A(TABLE).  R0 TO R14 ARE KEPT
*         R15=0 AND THE KEY IN PANELAID, OR NOT 0: THE TERMINAL IS GONE
*
PANEL    STM   0,9,PANELS
         LR    9,1
PANELW   L     1,0(,9)
         L     0,4(,9)
         TPUT  (1),(0),FULLSCR,WAIT,HOLD
         LTR   15,15
         BNZ   PANELX
         LA    1,PANELIN
         LA    0,L'PANELIN
         TGET  (1),(0),ASIS,WAIT
         C     15,PANEL4           ATTENTION, OR PA1: SHOW IT AGAIN
         BE    PANELW
         LTR   15,15
         BNZ   PANELX
         LA    2,PANELIN
         LR    3,2
         AR    3,1                 END OF WHAT CAME
         MVC   PANELAID(3),0(2)    KEY AND CURSOR
         LA    2,3(,2)
PANELN   CR    2,3
         BNL   PANELO
         CLI   0(2),X'11'          SET BUFFER ADDRESS
         BNE   PANELO
         L     4,8(,9)
PANELF   CLI   0(4),X'FF'
         BE    PANELG
         CLC   0(2,4),1(2)
         BE    PANELH
         LA    4,6(,4)
         B     PANELF
PANELH   SR    5,5
         IC    5,2(,4)             LENGTH - 1
         SR    6,6
         ICM   6,7,3(4)            THE FIELD
         MVI   0(6),C' '
         LTR   7,5
         BZ    PANELG
         BCTR  7,0
         EX    7,PANELB            BLANK IT
         B     PANELG1
PANELG   LTR   0,0
PANELG1  LA    2,3(,2)
         LR    7,2
PANELE   CR    7,3                 WHERE DOES THE DATA END
         BNL   PANELD
         CLI   0(7),X'11'
         BE    PANELD
         LA    7,1(,7)
         B     PANELE
PANELD   LR    8,7
         SR    8,2
         BZ    PANELC              ERASED TO NOTHING
         CLI   0(4),X'FF'
         BE    PANELC              NOT A FIELD OF OURS
         BCTR  8,0
         CR    8,5
         BNH   *+6
         LR    8,5
         EX    8,PANELM
PANELC   LR    2,7
         B     PANELN
PANELO   SR    15,15
PANELX   LM    0,9,PANELS
         BR    14
PANELB   MVC   1(*-*,6),0(6)
PANELM   MVC   0(*-*,6),0(2)
PANEL4   DC    F'4'
PANELS   DS    10F
PANELAID DS    C
PANELCUR DS    CL2
PANELIN  DS    CL2048
::END
