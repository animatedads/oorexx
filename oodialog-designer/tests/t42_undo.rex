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

/* t42_undo.rex -- a design's Undo and Redo (v0.84): every kind of change undone
   back to the start and done again to the end, the program the design writes
   the same at each step; steps joined; what is lost by a new change; the limit.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).

   usage: rexx t42_undo.rex   (REXX_PATH: src) */
checks = 0; fails = 0
.OodUi~use("en")
d = .OodDesign~new("Undo"); d~history
call check "nothing to undo at first", d~undo == "" & d~redo == "" & d~noteChange == "09"x

todo = .array~new
todo~append('d~addControl("PUSHBUTTON", 10, 10)')
todo~append('d~setProp("btn1", "text", "Go")')
todo~append('d~setEventCode("btn1", "CLICKED", "say 1")')
todo~append('d~addControl("EDIT", 10, 40)')
todo~append('d~setEventThread("btn1", "CLICKED", "background")')
todo~append('d~setVar("count", "0")')
todo~append('d~setProp("btn1", "name", "btnGo")')
todo~append('d~setMethod("helper", "return 1")')
todo~append('d~setProp("form", "title", "Undone")')
todo~append('d~setShared("log", ".array~new")')
todo~append('d~addRequire("Lib.cls")')
todo~append('d~setLanguages("en")')
todo~append('d~addLanguage("de")')
todo~append('d~setString("de", "form.title", "Zurück")')
todo~append('d~setGeometry("btnGo", 30, 60, 60, 20)')
todo~append('d~removeControl("btnGo")')
todo~append('d~removeVar("count")')
was = .array~of(d~generate); words = .array~new
do t over todo
  signal on syntax name wrong
  interpret t
  signal off syntax
  d~noteChange
  was~append(d~generate)
  words~append(d~noteChange~makeArray("09"x)[1])
end
n = todo~items
call check n "changes of every kind, each with its words", words~items = n & \words~hasItem("")
do w over words; say "       " w; end
call check "  a control renamed is one", words[7] == "btn1 renamed btnGo"
ok = .true
do i = n to 1 by -1
  w = d~undo
  if w \== words[i] | d~generate \== was[i] then do; ok = .false; say "        at" i":" w; end
end
call check "undone to the start: the same program at each step", ok
call check "  and no further", d~undo == ""
ok = .true
do i = 1 to n
  w = d~redo
  if w \== words[i] | d~generate \== was[i + 1] then do; ok = .false; say "        at" i":" w; end
end
call check "done again to the end: the same program at each step", ok
call check "  and no further", d~redo == ""

d~undo; d~undo
d~setProp("form", "title", "Another way")
call check "a new change: what was undone is gone", d~noteChange~right(1) == "09"x & d~redo == ""

d = .OodDesign~new("Nudge"); d~history
c = d~addControl("PUSHBUTTON", 10, 10); d~noteChange
do x = 11 to 30; d~setGeometry(c, x, 10, 50, 14); d~noteChange; end
call check "twenty nudges of one control: one step", d~undo == c "changed" & d~control(c)~x = 10
call check "a change nobody told of is undone too", told(d, c)

d = .OodDesign~new("Many"); d~history
do i = 1 to 130; d~setVar("v"i, i); d~setProp("form", "title", "T"i); d~noteChange; d~addControl("EDIT", 10, 10); d~noteChange; end
do steps = 0 while d~undo \== ""; end
call check "at most 100 steps are kept (" || steps || ")", steps = 100
call time "R"; do 20; d~noteChange; end
say "       " format(time("E") / 20 * 1000, , 1) "ms for a look at a form of" d~controls~items "controls"

say "t42_undo:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0
wrong:
  say "  FAIL" t "::" condition("O")~message
  return 1

told: procedure
  use arg d, c
  d~setProp(c, "text", "Quiet")
  return d~undo == c "changed" & d~getProp(c, "text") \== "Quiet"
check: procedure expose checks fails
  use arg what, ok
  checks += 1
  if ok then say "  ok  " what
  else do; fails += 1; say "  FAIL" what; end
  return

::requires "OodDesigner.cls"
::requires "OodUi.cls"
