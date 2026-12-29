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

/* t44_errorplace.rex -- (v0.88) an error that a run printed, found in the design:
   its event or method and the line of it (OodDesign~placeOfError).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
fails = 0; checks = 0; tab = "09"x; nl = "0a"x
d = .OodDesign~new
d~addControl("PUSHBUTTON", 10, 10); d~addControl("EDIT", 10, 30)
d~setEventCode("btn1", "CLICKED", "a = 1" || nl || "b = a / 0" || nl || "say b")
d~setEventCode("form", "INIT", "say 'hello' ; x = )")
d~setMethod("total", "use strict arg n" || nl || "return n + 'x'")
src = d~generate; lines = src~makeArray(nl)
call place "a clause that failed in an event", src, "ooDialog: error in event method on_btn1_clicked: rc 42" || nl || "  Arithmetic overflow; divisor must not be zero." || nl || traced("b = a / 0"), "EVENT btn1 CLICKED 2 Arithmetic overflow; divisor must not be zero."
call place "a program that cannot be read", src, traced("say 'hello' ; x = )") || nl || "Error 37 running /home/rexx/MyDialog.rex line 9:  Unexpected "","", "")"", or ""]""." || nl || "Error 37.2:  Unmatched "")"" in expression.", "EVENT form INIT 1 Error 37.2: Unmatched "")"" in expression."
call place "a method; the clause that called it comes after it", src, "Error 41 running x line 1:  Bad arithmetic conversion." || nl || traced("return n + 'x'") || nl || traced("b = a / 0"), "METHOD form total 2 Bad arithmetic conversion."
call place "only the first line said, without a detail", src, traced("b = a / 0") || nl || "Error 42 running x line 3:  Arithmetic overflow/underflow.", "EVENT btn1 CLICKED 2 Arithmetic overflow/underflow."
call place "a clause of ooDialog's own is not taken for one of the program", src, "  12 *-* self~somethingOfOoDialog(dlg)", ""
call place "nothing traced", src, "hello" || nl || "42 is the answer", ""
call place "the designer's own part of the program", src, "  " lines~index("::requires ""ooDialog.cls""") "*-* ::requires ""ooDialog.cls""", ""
-- with the probes of Stop and of a trace in it
do f over .array~of(.OodStopFilter, .OodTraceFilter)
  src = d~generate(f~new); lines = src~makeArray(nl)
  call place "with the probes of" f~id, src, traced("b = a / 0"), "EVENT btn1 CLICKED 2 "
end
say "t44_errorplace:" checks - fails "of" checks "checks passed"
return fails
place: procedure expose d fails checks tab
  use arg what, src, output, want
  got = d~placeOfError(src, output)~changeStr(tab, " ")
  checks += 1
  if got == want then say "  ok  " what
  else do; fails += 1; say "  FAIL" what; say "    got " got; say "    want" want; end
  return
traced: procedure expose lines
  use arg clause
  do i = 1 to lines~items; if lines[i]~pos(clause) > 0 then return i~right(6) "*-*" clause; end
  return "not in the program:" clause
::requires "OodDesigner.cls"
::requires "OodGraph.cls"
