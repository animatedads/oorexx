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

/* t73_tablemerge3.rex -- (v0.109) three tables merged by their key (OodTableMerge3), and the command.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 20; .local~t.n = 0; .local~t.bad = 0
b = t("id,name,price|1,Ann,2|2,Bob,3|3,Cy,4|4,Di,5|5,Ed,6|")
m = t('id,name,price|1,"Ann",2.5|2,Bob,3|4,Di,5|5,Ed,7|6,Flo,1|7,Gus,1|')       -- 1 price, 3 out, 5 price, 6 and 7 in
h = t("name,id,price,note|Anna,1,2,|Bob,2,9,x|Cy,3,4,|Ed,5,8,|Flo,6,2,|Hal,8,1,|") -- 1 name, 2 price, 4 out, 5 price, 6 and 8 in, a column
x = .OodTableMerge3~new(b, m, h)
call ok "what is what", show(x), ".note THEIRS * 1.name THEIRS * 1.price MINE * 2.price THEIRS * 4. THEIRS * 5.price CONFLICT * 6.price CONFLICT * 7. MINE * 3. MINE * 8. THEIRS"
call ok "the result; what is not decided stays mine, and its bytes", x~text~changeStr("0a"x, "|"), 'id,name,price,note|1,"Anna",2.5,|2,Bob,9,x|5,Ed,7,|6,Flo,1,|8,Hal,1,|7,Gus,1,|'
call ok "  asked twice it is the same", x~text == x~text, 1
do e over x~undecided; if e~key == 5 then e~take = "THEIRS"; end
call ok "one decided", x~undecided~items x~text~changeStr("0a"x, "|")~pos("5,Ed,8") > 0, 1
call ok "  three values", value3(x, 5), "6 7 8"
x = .OodTableMerge3~new(b, m, m); call ok "both the same", x~entries~items (x~text == m), "0 1"
x = .OodTableMerge3~new(b, b, h); call ok "only theirs: the result says what theirs says", .OodTableMerge~new(x~text, h)~comparison~isEqual, 1
x = .OodTableMerge3~new(b, m, b); call ok "only mine: nothing is written anew", (x~text == m) x~count("MINE"), "1 5"
x = .OodTableMerge3~new(t("k,v|1,a|2,b|"), t("k,v|1,c|"), t("k,v|1,a|2,x|"))
call ok "one takes out what the other changed", show(x), "1.v MINE * 2. CONFLICT"
x = .OodTableMerge3~new(t("k,v|1,a|1,b|"), t("k,v|1,c|"), t("k,v|1,a|2,x|"))
call ok "no key that says the rows apart: refused", x~refuses \== "", 1

-- 300 at random: changes of each side to rows of its own, and both merged is both done
seed = 73; wrong = ""
do n = 1 to 300
  base = .directory~new; do i = 1 to r(1, 20); base[i] = r(1, 4)","r(1, 4); end
  mine = base~copy; theirs = base~copy; both = base~copy
  do r(0, 8)
    i = r(1, 24); v = r(5, 9)","r(5, 9); gone = r(0, 3) = 0
    if i // 2 = 0 then side = mine; else side = theirs
    if gone then do; side~remove(i); both~remove(i); end
    else do; side[i] = v; both[i] = v; end
  end
  o = .OodTableOptions~new; o~keys = .array~of("id")
  x = .OodTableMerge3~new(table(base), table(mine), table(theirs), o)
  if x~refuses \== "" then do; wrong = wrong n"!"; iterate; end
  if x~undecided~items > 0 then wrong = wrong n"?"
  if \.OodTableMerge~new(x~text, table(both), o)~comparison~isEqual then wrong = wrong n
end
call ok "300 at random", wrong, ""

d = "t73-"time("S")"-"random(1000, 9999); call SysMkDir d
call put d"/b.csv", b; call put d"/m.csv", m; call put d"/t.csv", h
parse source . . me
address system "rexx -v" with output stem o. error stem e.
if rc = 0 & o.0 > 0 then do
  address system 'rexx "'filespec("location", me)'../src/oodcompare.rex" -table' d"/m.csv" d"/t.csv" d"/b.csv" d"/o.csv" with output stem o. error stem e.
  call ok "the command", rc o.0 o.1, '1 2 CONFLICT 5 price: mine "7" theirs "8"'
  s = .stream~new(d"/o.csv"); s~open("READ"); got = s~charIn(1, s~chars); s~close
  call ok "  its result", got, .OodTableMerge3~new(b, m, h)~text
end
do f over .File~new(d)~listFiles; call SysFileDelete f~absolutePath; end; call SysRmDir d
say "t73_tablemerge3:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
r: seed = (seed * 1103515245 + 12345) // 2147483648; return arg(1) + seed % 65536 // (arg(2) - arg(1) + 1)
::routine t
  return arg(1)~changeStr("|", "0a"x)
::routine table
  use strict arg d
  out = "id,a,b" || "0a"x; do i = 1 to 24; if d~hasIndex(i) then out = out || i","d[i] || "0a"x; end
  return out
::routine value3
  use strict arg x, key
  do e over x~entries; if e~key == key then return e~base e~mine e~theirs; end
::routine show
  use strict arg x
  out = ""; do e over x~entries; if out \== "" then out = out "*"; out = out e~key"."e~column e~state; end
  return out~strip
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodTableMerge.cls"
