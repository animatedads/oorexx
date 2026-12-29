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

/* t02_graph.rex -- event code as a graph and back, without a browser.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   usage: rexx t02_graph.rex   (OodGraph.cls, OodDesigner.cls and the Rexx Parser on REXX_PATH) */
fails = 0
checks = 0
nl = "0a"x
code = 'expose sharedScope' || nl || -
       'use arg id' || nl || -
       '-- the entry so far' || nl || -
       'if self~entry == "" then return' || nl || -
       'if x > 1 then do' || nl || -
       '  say "big"; self~lcd~setText(x)' || nl || -
       'end' || nl || -
       'else say "small"' || nl || -
       'do i = 1 to 3' || nl || -
       '  call SysSleep 0.1' || nl || -
       'end' || nl || -
       'select' || nl || -
       '  when a = 1 then nop' || nl || -
       '  otherwise' || nl || -
       '    x = 2' || nl || -
       'end'
g = .OodGraph~new(code)
call check "parses", g~error == ""
k = kinds(g)
call check "kinds in order", k == "expose use if return if do say message say do call select when nop otherwise assign"
call check "nesting: say inside the THEN's do", nodeField(g, 7, 2) = 6 & nodeField(g, 6, 3) == "then"
call check "labels: header of the IF", nodeField(g, 5, 9) == "if x > 1"
call check "labels: a do loop", nodeField(g, 10, 9) == "do i = 1 to 3"
call check "labels: when", nodeField(g, 13, 9)~left(10) == "when a = 1"

-- insert: at the top level, inside a DO, at the end
c2 = g~insertCode(0, "body", 3, 'say "inserted"')
call check "insert at top level keeps the comment", c2~pos('-- the entry so far' || nl || 'say "inserted"' || nl || 'if self~entry') > 0 | c2~pos('say "inserted"' || nl || '-- the entry so far') > 0
c3 = g~insertCode(10, "body", 2, 'say i')
call check "append inside a DO, indented like its sibling", c3~pos('  call SysSleep 0.1' || nl || '  say i' || nl || 'end') > 0
c4 = g~insertCode(15, "body", 1, 'y = 3')
call check "insert inside OTHERWISE", c4~pos('    y = 3' || nl || '    x = 2') > 0
call refuses "insert into a THEN's single instruction", "g~insertCode(3, 'then', 1, 'nop')"

-- delete: a whole line, a clause sharing its line
d1 = .OodGraph~new(code)~deleteCode(11)
call check "delete a whole-line statement", d1~pos("SysSleep") = 0 & d1~pos("do i = 1 to 3" || nl || "end") > 0
d2 = .OodGraph~new(code)~deleteCode(8)
call check "delete the second clause of a line", d2~pos('  say "big"' || nl) > 0 & d2~pos("setText") = 0
d3 = .OodGraph~new(code)~deleteCode(7)
call check "delete the first clause of a line", d3~pos('  self~lcd~setText(x)' || nl) > 0 & d3~pos('"big"') = 0

-- move: a statement out of a DO to the top, and back
m1 = .OodGraph~new(code)~moveCode(11, 0, "body", 1)
call check "move out of a loop to the top, after EXPOSE", m1~pos("expose sharedScope" || nl || "call SysSleep 0.1") = 1
mg = .OodGraph~new(m1)
call check "  still parses", mg~error == ""
m2 = .OodGraph~new(code)~moveCode(3, 0, "body", 5)
call check "move down in its own slot: before the place's block (the do loop)", m2~pos('else say "small"' || nl || 'if self~entry == "" then return' || nl || 'do i = 1 to 3') > 0
call refuses "a block into itself", ".OodGraph~new(code)~moveCode(10, 10, 'body', 1)"
-- the code stays valid Rexx: a clause keeps an instruction, a SELECT keeps its clauses
d4 = .OodGraph~new(code)~deleteCode(4)
call check "deleting a THEN's one instruction leaves NOP", d4~makeArray(nl)[4] == 'if self~entry == "" then nop' & .OodGraph~new(d4)~error == ""
m4 = .OodGraph~new(code)~moveCode(9, 0, "body", 7)
call check "moving the ELSE's instruction out leaves NOP and it parses", m4~pos('else nop') > 0 & .OodGraph~new(m4)~error == ""
call refuses "moving a WHEN out of its SELECT", ".OodGraph~new(code)~moveCode(13, 0, 'body', 1)"
call refuses "moving an OTHERWISE out of its SELECT", ".OodGraph~new(code)~moveCode(15, 0, 'body', 1)"
call refuses "deleting a SELECT's only WHEN", ".OodGraph~new(code)~deleteCode(13)"
d5 = .OodGraph~new(code)~deleteCode(15)
call check "deleting the OTHERWISE parses", d5~pos("otherwise") = 0 & .OodGraph~new(d5)~error == ""

-- replace and wrap
r1 = .OodGraph~new(code)~replaceCode(5, "if x > 10")
call check "replace a block's header keeps its body", r1~pos("if x > 10 then do") > 0 & r1~pos('say "big"') > 0
w1 = .OodGraph~new(code)~wrapCode(4)
call check "wrap a THEN's instruction in do...end", .OodGraph~new(w1)~error == "" & w1~pos("then do") > 0
wg = .OodGraph~new(w1)
call check "  then it takes a second statement", .OodGraph~new(wg~insertCode(wg~children(3, "then")[1], "body", 2, "nop"))~error == ""

-- the trace probes
p = .OodGraph~new(code)~probeCode("on_b1_clicked")
pg = .OodGraph~new(p)
call check "probed code parses", pg~error == ""
call check "no probe before EXPOSE", p~left(18) == "expose sharedScope"
call check "probe before a top-level statement", p~pos('.OodTraceProbe~step("on_b1_clicked", 2, "ui", .context~variables); use arg id') > 0
call check "probe inside a DO", p~pos('.OodTraceProbe~step("on_b1_clicked", 11, "ui", .context~variables); call SysSleep') > 0
call check "no probe before a THEN's single instruction", p~pos('then .OodTraceProbe') = 0
-- a whole program with probes, from a design
d = .calcDesign~build
d~setEventThread("bEnter", "CLICKED", "background")
t = d~generate(.OodTraceFilter~new)
call check "traced program: probes in events", t~pos('.OodTraceProbe~step("on_b7_clicked", 1, "ui", .context~variables); self~digit(7)') > 0
call check "traced program: probes in form methods", t~pos('"operate", 1, "caller"') > 0
call check "traced program: background events marked", t~pos('"on_bEnter_clicked", 1, "background"') > 0
call check "traced program: the probe routine", t~pos("::class OodTraceProbe public") > 0
call check "a saved program has no probes", d~generate~pos("OodTraceProbe") = 0
n = d~generate
call check "traced program: every method on the line it has untraced", -
  lineOf(t, "::method operate") = lineOf(n, "::method operate") & lineOf(t, "::method on_bEnter_clicked") = lineOf(n, "::method on_bEnter_clicked") & -
  lineOf(t, "::resource oodDesign") - lineOf(n, "::resource oodDesign") = .OodTraceFilter~new~extraLines~items
call check "a traced run sees the SIGL and RESULT an untraced run sees", probedRunKeeps()
-- CATCH and FINALLY (Rexx Parser 20261115; ooRexx r13514+ to run them)
cc = 'do' || nl || '  x = 1 + y' || nl || 'catch co = syntax' || nl || '  say co~code' || nl || -
     'catch error failure' || nl || '  nop' || nl || 'finally' || nl || '  say "done"' || nl || 'end'
cg = .OodGraph~new(cc)
call check "CATCH and FINALLY parse", cg~error == ""
call check "  a clause node each, in the DO's catch slot", kinds(cg) == "do assign catch say catch nop finally say" & -
  cg~children(1, "catch")~items = 3 & cg~nodes[3]["SLOT"] == "catch"
call check "  each clause's instructions are its body", cg~children(3, "body")~items = 1 & cg~children(7, "body")~items = 1
ce = 'do' || nl || 'catch syntax' || nl || '  nop' || nl || 'end'
ci = .OodGraph~new(ce)~insertCode(1, "body", 1, "say 1")
call check "  into an empty DO body: before its first CATCH, not into it", ci~pos("do" || nl || "  say 1" || nl || "catch syntax") = 1
c2 = cg~insertCode(7, "body", 2, 'say "and"')
call check "  into a FINALLY body", .OodGraph~new(c2)~error == "" & c2~pos('  say "done"' || nl || '  say "and"' || nl || 'end') > 0
c3 = cg~deleteCode(5)
call check "  a CATCH deleted with its instructions", .OodGraph~new(c3)~error == "" & c3~pos("catch error") = 0 & c3~pos("nop") = 0
call refuses "  a CATCH cannot be moved out of its block", "cg~moveCode(3, 0, 'body', 1)"
cp = cg~probeCode("m")
call check "  probes in CATCH and FINALLY bodies, and the probed code parses", .OodGraph~new(cp)~error == "" & -
  cp~pos('.OodTraceProbe~step("m", 4, "ui", .context~variables); say co~code') > 0 & cp~pos('.OodTraceProbe~step("m", 8, "ui", .context~variables); say "done"') > 0
call check "  LEAVE out of a FINALLY is the parser's error", .OodGraph~new('do' || nl || 'finally' || nl || '  leave' || nl || 'end')~error \== ""
-- a block inserted keeps its shape: END, CATCH and FINALLY at its first line's level
tb = 'do' || nl || '  nop' || nl || 'catch co = syntax' || nl || '  say co~message' || nl || 'end'
t1 = .OodGraph~new('say 1')~insertCode(0, "body", 1, tb)
call check "a block inserted at the top: its lines as written", t1 == tb || nl || 'say 1'
t2 = .OodGraph~new('do' || nl || '  say 1' || nl || 'end')~insertCode(1, "body", 2, tb)
call check "  inside a DO: two further in, END and CATCH with DO", -
  t2 == 'do' || nl || '  say 1' || nl || '  do' || nl || '    nop' || nl || '  catch co = syntax' || nl || '    say co~message' || nl || '  end' || nl || 'end'
call check "a bad parse is reported", .OodGraph~new("if then")~error \== ""

-- a refusal's text is made before its RAISE (v0.84): ooRexx/WASM 0.2.5 loses the error's
-- number when a collection comes while ARRAY's items are evaluated
parse source . . me
top = me~left(me~lastPos("tests") - 1)
late = ""
files = 0
do dir over .array~of("src", "plugins")
  call SysFileTree top || dir"/*.cls", "found.", "FOS"
  do i = 1 to found.0
    if found.i~pos("plugins/estate") > 0 then iterate
    if found.i~pos("plugins/screens/") > 0 | found.i~pos("plugins/rpg/") > 0 then iterate   -- (v0.85) lane screen-designer's, taken in as they are; told to them
    files += 1
    code = .stream~new(found.i)~~open("read")~arrayIn
    do j = 1 to code~items
      l = code[j]~lower
      if l~pos("raise syntax") > 0 then if l~pos("array(oodt(") > 0 | l~pos("array(self~nls(") > 0 | l~pos("array(.oodui~") > 0 then late = late found.i":"j
    end
  end
end
call check "every refusal's text is made before its RAISE ("files "files)" late, files > 40 & late == ""

say "t02_graph:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

lineOf: procedure
  use arg text, needle
  return text~left(text~pos(needle))~countStr("0a"x) + 1

-- the same code run untraced and traced (the page call taken out): SIGL after
-- a condition, and RESULT after a CALL, must be the same
probedRunKeeps: procedure
  nl = "0a"x
  code = 'signal on syntax name t' || nl || 'y = 1 + "a"' || nl || 't:' || nl || 's = sigl' || nl || -
         'call twelve' || nl || 'return s result' || nl || 'twelve: return 12'
  -- both as a routine of a package, so their lines are numbered alike
  plain = .Package~new("plain", ("::routine plain public" || nl || code)~makeArray(nl))~findRoutine("PLAIN")~call
  probe = .OodGraph~new(code)~probeCode("m")
  extra = .OodTraceFilter~new~extraLines~makeString("L", nl)
  extra = extra~changeStr('.js~page~js.invokeStrict("oodTrace", where, node, thread, text)', 'nop')
  pkg = .Package~new("probed", ("::routine probed public" || nl || probe || nl || extra)~makeArray(nl))
  traced = pkg~findRoutine("PROBED")~call
  if plain \== "3 12" then say "  (untraced gave" plain")"
  if traced \== plain then say "  (traced gave" traced")"
  return plain == "3 12" & traced == plain & probe~pos("OodTraceProbe") > 0

kinds: procedure
  use arg kGraph
  kOut = ""
  do kLine over kGraph~nodeLines~makeArray("0a"x)
    kOut = kOut kLine~changeStr("09"x, "|")~makeArray("|")[4]
  end
  return kOut~strip

nodeField: procedure
  use arg nfGraph, nfId, nfField
  return nfGraph~nodeLines~makeArray("0a"x)[nfId]~makeArray("09"x)[nfField]

check: procedure expose fails checks
  use arg ckLabel, ckOk
  checks = checks + 1
  if ckOk then say "  ok  " ckLabel
  else do
    say "  FAIL" ckLabel
    fails = fails + 1
  end
  return

refuses: procedure expose fails checks g code cg
  use arg rfLabel, rfCode
  checks = checks + 1
  signal on syntax name rfRefused
  interpret rfCode
  say "  FAIL not refused:" rfLabel
  fails = fails + 1
  return
rfRefused:
  -- the designer's own refusal: Error 93.900 with its message, not any error
  if condition("O")~at("CODE") \== "93.900" | condition("O")~at("ADDITIONAL")~isA(.Array) = .false then do
    say "  FAIL refused, but not by the designer:" rfLabel "--" condition("O")~at("MESSAGE")
    fails = fails + 1
    return
  end
  say "  ok   refuses" rfLabel "--" condition("O")~at("ADDITIONAL")[1]~left(90)
  return

::requires "OodGraph.cls"
::requires "calculator.rex"
