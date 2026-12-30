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

/* t19_codeflow.rex -- the native designer's phase 3 with no dialog: an
   event method's code as a flow chart (OodCodeFlow), and the trace run's
   sink (OodTraceSink) fed by a traced method run in this interpreter.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t19_codeflow.rex        (REXX_PATH: src and tests)            */
checks = 0
fails = 0
.OodUi~use("")
nl = "0a"x
code = "x = 0" || nl || "do i = 1 to 3" || nl || "  x = x + i" || nl || "end" || nl || -
       "if x > 5 then say 'big'" || nl || "else say 'small'" || nl || -
       "select" || nl || "  when x = 6 then y = 'six'" || nl || "  otherwise y = 'other'" || nl || "end" || nl || -
       "do" || nl || "  return y" || nl || "end"
f = .OodCodeFlow~new(code, "on_b1_clicked")
g = f~graph
call check "the chart: start, end, a node per block, the parser's numbers", f~error == "" & g~node("S")~kind == "START" & g~node("E")~kind == "END" & g~node(1) \== .nil & g~node(1)~text == "x = 0"
call check "  the start's text is the method's name", g~node("S")~text == "on b1 clicked"
call check "  S goes to the first block", edge(g, "S", 1) \== .nil
loop = 2
call check "a DO with a repetitor: into its body (again), back from the body, out (done)", -
  edge(g, loop, 3)~label == "again" & edge(g, 3, loop) \== .nil & edge(g, loop, 4) \== .nil & edge(g, loop, 4)~label == "done"
call check "IF: a decision, its condition shown as a question", g~node(4)~kind == "DECISION" & g~node(4)~text == "x > 5?"
call check "  yes to THEN, no to ELSE, both on to the SELECT", edge(g, 4, 5)~label == "yes" & edge(g, 4, 6)~label == "no" & edge(g, 5, 7) \== .nil & edge(g, 6, 7) \== .nil
call check "  say is IO", g~node(5)~kind == "IO"
call check "SELECT: to its WHEN; the WHEN a decision, no: the OTHERWISE's body", -
  edge(g, 7, 8) \== .nil & g~node(8)~kind == "DECISION" & edge(g, 8, 9)~label == "yes" & edge(g, 8, 11)~label == "no"
call check "  OTHERWISE itself is not drawn", g~node(10) == .nil
call check "a plain DO is its body; RETURN goes to the end", edge(g, 12, 13) \== .nil & edge(g, 13, "E") \== .nil
call check "lineOf; blockAt: only a body's blocks (a probe goes there)", f~lineOf(4) = 5 & f~blockAt(5) = 4 & f~blockAt(3) = 3 & f~blockAt(8) = 0 & f~blockAt(99) = 0
bad = .OodCodeFlow~new("if then", "m")
call check "code that does not parse: a note with the parser's message", bad~error \== "" & bad~graph~node("X")~kind == "NOTE"
call check "signal on is no jump; signal is", -
  edge(.OodCodeFlow~new("signal on syntax" || nl || "say 1")~graph, 1, 2) \== .nil & edge(.OodCodeFlow~new("signal there" || nl || "say 1")~graph, 1, "E") \== .nil

-- the sink, fed by a traced method run here (the probe as a generated program has it)
s = .OodTraceSink~new
call check "breakpoints: toggled on and off, by method and block", s~toggle("m", 3) & s~isBreak("M", 3) & \s~toggle("m", 3) & \s~isBreak("m", 3)
s~toggle("m", 3)
l = .Listener~new
s~listener = l
.local["OOD.TRACE"] = s
probe = .OodGraph~new(code)~probeCode("m")
extra = .OodTraceFilter~new~extraLines~makeString("L", nl)
pkg = .Package~new("traced", ("::routine traced public" || nl || probe || nl || extra)~makeArray(nl))
r = pkg~findRoutine("TRACED")~call
.local~remove("OOD.TRACE")
call check "the traced method ran as it would untraced", r == "six"
call check "the steps: where, block, thread", s~count = 9 & s~steps[1]["WHERE"] == "m" & s~steps[1]["NODE"] = 1 & s~steps[1]["THREAD"] == "ui"
call check "  each step's variables, as name=value", s~steps[3]["VARS"]~hasItem("I=1") & s~steps[3]["VARS"]~hasItem("X=0")
call check "  what changed since the step before", s~changedAt(3)~hasIndex("I") & \s~changedAt(3)~hasIndex("X")
call check "the listener: every step, and paused at the breakpoint each time round", l~seen = 9 & l~paused = "3 3 3"
s~restart
s~runToEnd = .true
.local["OOD.TRACE"] = s
l~reset
pkg~findRoutine("TRACED")~call
.local~remove("OOD.TRACE")
call check "run to the end: the breakpoints passed by", l~paused == "" & s~count = 9
s~limit = 4
s~restart
.local["OOD.TRACE"] = s
pkg~findRoutine("TRACED")~call
.local~remove("OOD.TRACE")
call check "the limit: the steps past it counted, not kept", s~count = 4 & s~dropped = 5
one = s~breaksIn("M")
s~clearBreaks
call check "breaksIn and clearBreaks", one~items = 1 & one[1] = 3 & s~breaksIn("m")~items = 0

say "t19_codeflow:" checks - fails "of" checks "checks passed"
return fails <> 0

edge: procedure
  use arg eg, from, to
  do e over eg~edges
    if e~from~id == from & e~to~id == to then return e
  end
  return .nil

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::class Listener
::attribute seen
::attribute paused
::method init
  self~reset
::method reset
  self~seen = 0
  self~paused = ""
::method traceStep
  self~seen += 1
::method tracePaused
  use arg sink, n
  self~paused = (self~paused sink~steps[n]["NODE"])~strip

::requires "OodCodeFlow.cls"
