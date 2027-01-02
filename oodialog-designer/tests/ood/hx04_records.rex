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
/* hx04_records.rex -- (v0.111) records in EBCDIC shown by the fields of a COBOL copybook; a field typed
   anew, the next record, saved.   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
call SysMkDir "hx04"; call SysMkDir "hx04/kept"
call put "hx04/cust.cpy", .resources~COPYBOOK~makeString
r = .OodCopybook~new(.resources~COPYBOOK~makeString)~records[1]; set = .OodCharSet~of(2); b = ""
names = "MILLER|O'BRIEN|STRAUSS"~makeArray("|")
do i = 1 to 3
  e = "40"x~copies(r~length)
  do f over r~fields
    if f~isGroup then iterate
    select case f~name
      when "CUST-ID" then v = 1000 + i
      when "CUST-NAME" then v = names[i]
      when "BALANCE" then v = -12.5 * i
      when "SINCE-YEAR" then v = 2020 + i
      when "SINCE-MONTH" then v = i
      otherwise v = i * 3
    end
    e = e~overlay(f~write(v, e~substr(f~at + 1, f~length), set), f~at + 1)
  end
  b ||= e
end
call put "hx04/cust.dat", "00000000"x || b
call oodEditFiles .array~of("hx04/cust.cpy", "hx04/cust.dat"), "hx04/kept"
n = oodReadFile("hx04/cust.dat")
say n~length r~length
do i = 5 to n~length by r~length
  e = n~substr(i, r~length); t = ""
  do f over r~fields; if \f~isGroup then t = t f~name"="f~read(e~substr(f~at + 1), set); end
  say t~strip
end
say "hx04 ended"
return 0
::routine put
  use strict arg name, text
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text); s~close
::requires "OodStudio.cls"
::resource COPYBOOK
      * the customer file
       01  CUST-REC.
           05  CUST-ID           PIC 9(6).
           05  CUST-NAME         PIC X(12).
           05  BALANCE           PIC S9(5)V99 COMP-3.
           05  SINCE-DATE.
               10  SINCE-YEAR    PIC 9(4).
               10  SINCE-MONTH   PIC 99.
           05  ORDERS            PIC S9(4) COMP OCCURS 3 TIMES.
::END
