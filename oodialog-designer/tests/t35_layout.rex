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

/* t35_layout.rex -- code layout (v0.63): each shipped layout read; the
   designer's own leaves its own code as it is; three spaces, END with the
   body, tabs, keywords in capitals or small letters, a comma's blank, blank
   lines, a continuation, SELECT with WHEN and OTHERWISE, IF ... THEN on the
   line before, ELSE, labels, comments (a block comment's lines kept as they
   are), strings never touched; laying out twice gives what once did; a
   wrong rule or value refused with its line; the choice: the project's, the
   person's, the designer's.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t35_layout.rex                                                */
checks = 0; fails = 0
.OodUi~use("en")
nl = "0a"x
code = .array~of( -
  "-- count the lines", -
  "do i = 1 to 3", -
  "say i", -
  "if i = 2 then", -
  "say 'two, do end'", -
  "else do", -
  "x = .array~of(1,2,", -
  "3)", -
  "end", -
  "end", -
  "", "", "", -
  "select", -
  "when x = 1 then say 'one'", -
  "when x = 2 then do", -
  "nop", -
  "end", -
  "otherwise", -
  "say 'many'", -
  "end", -
  "/* a comment", -
  "     kept as it is */", -
  "done:", -
  "return 0")~makeString("L", nl)

-- the shipped layouts
avail = .OodLayout~available
ids = ""; do a over avail; ids = ids a[1]; end
call check "six layouts shipped, each read", wordPos("designer", ids) > 0 & wordPos("oodialog", ids) > 0 & wordPos("capitals", ids) > 0 & wordPos("lowercase", ids) > 0 & wordPos("tabs", ids) > 0 & wordPos("endbody", ids) > 0

d = .OodLayout~named("designer")
got = d~format(code)
want = .array~of( -
  "-- count the lines", -
  "do i = 1 to 3", -
  "  say i", -
  "  if i = 2 then", -
  "    say 'two, do end'", -
  "  else do", -
  "    x = .array~of(1,2,", -
  "      3)", -
  "  end", -
  "end", -
  "", "", -
  "select", -
  "  when x = 1 then say 'one'", -
  "  when x = 2 then do", -
  "    nop", -
  "  end", -
  "  otherwise", -
  "    say 'many'", -
  "end", -
  "/* a comment", -
  "     kept as it is */", -
  "done:", -
  "return 0")~makeString("L", nl)
call check "the designer's: two spaces; THEN's line a level in; ELSE under its IF; a continuation two more", got == want
if got \== want then say got
call check "  laid out again: the same", d~format(got) == got
call check "  its own code (laid out) is left as it is", d~format(want) == want

o = .OodLayout~named("endbody")~format(code)
call check "END with the body: under the body, the body three spaces in", o~pos(nl"   say i") > 0 & o~pos(nl"   end"nl) > 0 & o~pos(nl"      end"nl) > 0

t = .OodLayout~named("tabs")~format(code)
call check "tabs: a tab a level", t~pos(nl"09"x"say i") > 0 & t~pos(nl"09"x"09"x"say 'two, do end'") > 0

c = .OodLayout~named("capitals")~format(code)
call check "capitals: DO, IF, THEN, ELSE, SAY, SELECT, WHEN, OTHERWISE, END, RETURN, NOP", c~pos("DO i = 1 to 3") > 0 & c~pos("IF i = 2 THEN") > 0 & c~pos("ELSE DO") > 0 & c~pos("WHEN x = 1 THEN SAY 'one'") > 0 & c~pos("OTHERWISE") > 0 & c~pos("RETURN 0") > 0 & c~pos("NOP") > 0
call check "  strings and comments untouched", c~pos("'two, do end'") > 0 & c~pos("-- count the lines") > 0 & c~pos("/* a comment") > 0
call check "  one blank after a comma, outside strings", c~pos(".array~of(1, 2,") > 0 & c~pos("'two, do end'") > 0
call check "  a label at the left edge", c~pos(nl"done:") > 0

s = .OodLayout~named("lowercase")~format(.OodLayout~named("capitals")~format(code))
call check "small letters: from capitals back; at most one blank line", s~pos("do i = 1 to 3") > 0 & s~pos("if i = 2 then") > 0 & s~pos(nl nl nl) = 0 & s~pos("select") > 0
call check "  an assignment to a variable named like a keyword is not a keyword", .OodLayout~named("capitals")~format("say = 3" || nl || "say say") == "say = 3" || nl || "SAY say"

m = .OodLayout~named("oodialog")~format("::method init" || nl || "expose a" || nl || "do i = 1 to 2" || nl || "a = i" || nl || "end" || nl || "::method other" || nl || "return 1")
call check "ooDialog sources: a method's body a level in, three spaces", m == "::method init" || nl || "   expose a" || nl || "   do i = 1 to 2" || nl || "      a = i" || nl || "   end" || nl || "::method other" || nl || "   return 1"

-- its meaning is never changed
call check "the signature: blanks and keyword case aside, the same", oodLayoutSignature(code) == oodLayoutSignature(c) & oodLayoutSignature(code) \== oodLayoutSignature(code~changeStr("say i", "say j"))
call check "  a string's blanks are its own", oodLayoutSignature("say 'a  b'") \== oodLayoutSignature("say 'a b'")

-- wrong rules
signal on syntax name wrongRule
.OodLayout~new("indent.width = 3" || nl || "indent.sideways = yes")
call check "a rule there is not: refused", .false
wrongRule:
signal off syntax
call check "  refused, with its line", condition("O")["ADDITIONAL"][1] == "Line 2 of the layout: there is no rule indent.sideways"
signal on syntax name wrongValue
.OodLayout~new("keywords.case = shouting")
call check "a value it cannot be: refused", .false
wrongValue:
signal off syntax
call check "  refused, with what it may be", condition("O")["ADDITIONAL"][1]~pos("keep lower upper capital") > 0

-- the choice
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
home = tmp"/ood-t35-"random(1, 99999)
call SysMkDir home
oldHome = value("HOME", home, "ENVIRONMENT")
call value "OOD_LAYOUT", "", "ENVIRONMENT"
ch = .OodLayout~chosen(.nil)
call check "no choice made: the designer's", ch[2] == "DEFAULT" & ch[1]~name == "ooDialog Designer"
f = .OodLayout~chooseMine("capitals")
ch = .OodLayout~chosen(.nil)
call check "the person's choice, kept in ~/.ood-layout", SysIsFile(home"/.ood-layout") & ch[2] == "MINE" & ch[1]~name == "Capitals"
p = .OodProject~new("Team")
p~layout = "tabs"
ch = .OodLayout~chosen(p)
call check "a project's layout comes before the person's", ch[2] == "PROJECT" & ch[1]~name == "Tabs"
call check "  and is kept in the project file", p~text~pos("layout use=tabs") > 0
call value "HOME", oldHome, "ENVIRONMENT"
call SysFileDelete home"/.ood-layout"; call SysRmDir home

-- (v0.71) a whole design laid out: the model's, the studio and the page alike
dz = .OodDesign~new("Calc")
b1 = dz~addControl("PUSHBUTTON", 4, 4)
dz~setEventCode(b1, "CLICKED", "if a = 1 then do" || "0a"x || "say a" || "0a"x || "end")
dz~setEventCode("form", word(dz~eventNames("form"), 1), "x = 1")
dz~setMethod("helper", "use arg q" || "0a"x || "do i = 1 to q" || "0a"x || "say i" || "0a"x || "end")
lz = .OodLayout~named("designer")
n = lz~formatDesign(dz)
call check "formatDesign: the code that was not laid out, laid out", n == 2 & dz~getEventCode(b1, "CLICKED") == lz~format("if a = 1 then do" || "0a"x || "say a" || "0a"x || "end")
call check "  a method too; code already laid out left alone", dz~getMethod("helper")~pos("  say i") > 0 & dz~getEventCode("form", word(dz~eventNames("form"), 1)) == "x = 1"
call check "  again: nothing to change", lz~formatDesign(dz) == 0
say "t35_layout:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::requires "OodLayout.cls"
::requires "OodProject.cls"
