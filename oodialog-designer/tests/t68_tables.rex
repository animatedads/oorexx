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

/* t68_tables.rex -- (v0.107) tables cell by cell (OodTableCompare.cls): reading CSV, the key that is
   guessed, rows that moved, columns that moved, numbers, no key at all.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
call ok "quoted cells", cells('a,"b, ""c""",d' || nl || '"two' || nl || 'lines",,"x"y' || nl), "[b, ""c""] / [two~lines][][xy]"
call ok "its delimiter", .OodTable~new("a;b;c" || nl || "1,5;2;3" || nl || "1;2,25;3")~delimiter .OodTable~new("a" || "09"x || "b" || nl || "1,2" || "09"x || "3")~delimiter~c2x, "; 09"
call ok "names: blank, twice, too few", .OodTable~new("id,,id" || nl || "1,2,3,4")~names~makeString("L", " "), "id #2 id (2) #4"
call ok "empty", .OodTable~new("")~rows~items .OodTable~new("a,b" || nl)~rows~items, "0 0"
call ok "a byte order mark, CR LF", .OodTable~new("EFBBBF"x || "a,b" || "0d0a"x || "1,2" || "0d0a"x)~names[1] .OodTable~new("a,b" || "0d0a"x || "1,2" || "0d0a"x)~rows[1][2], "a 2"
a = "id,name,price" || nl || "1,Ann,2.50" || nl || "2,Bob,3" || nl || "3,Cy,4" || nl || "4,Di,5"
b = "name,id,price,note" || nl || "Di,4,5," || nl || "Ann,1,2.5,x" || nl || "Rob,2,3," || nl || "Ed,5,6,"
c = tables(a, b)
call ok "the key is guessed", c~keys~makeString("L", ","), "id"
call ok "rows by their key, columns by their names", show(c), "1 price:2.50>2.5 * 2 name:Bob>Rob * 3 LEFT * 5 RIGHT"
call ok "  the same, a column more", c~same c~rightColumns~makeString("L", ",") c~leftColumns~items, "1 note 0"
call ok "  rows by number", c~rows[1]~left c~rows[1]~right c~rows[3]~left c~rows[3]~right c~rows[4]~right, "1 2 3 0 4"
o = .OodTableOptions~new; o~numbers = .true
call ok "2.50 is 2.5", show(tables(a, b, o)), "2 name:Bob>Rob * 3 LEFT * 5 RIGHT"
o~tolerance = 0.6; call ok "as good as the same", tables("k,v" || nl || "a,1", "k,v" || nl || "a,1.5", o)~isEqual, 1
o = .OodTableOptions~new; o~ignoreCase = .true; o~ignoreBlanks = .true
call ok "case and blanks", tables("k,v" || nl || "a, Yes", "k,v" || nl || "A,yes ", o)~isEqual tables("k,v" || nl || "a, Yes", "k,v" || nl || "A,yes ")~isEqual, "1 0"
o = .OodTableOptions~new; o~keys = .array~of("name")
call ok "a key that is chosen", show(tables(a, b, o)), "Ann price:2.50>2.5 * Bob LEFT * Cy LEFT * Rob RIGHT * Ed RIGHT"
x = "d,t,v" || nl || "1,a,5" || nl || "1,b,5" || nl || "2,a,5"; y = "d,t,v" || nl || "1,b,5" || nl || "1,a,6" || nl || "2,a,5"
c = tables(x, y); call ok "a key of two", c~keys~makeString("L", ",") show(c), "d,t 1 a v:5>6"
x = "v" || nl || "a" || nl || "a" || nl || "b" || nl || "c"; y = "v" || nl || "a" || nl || "b" || nl || "x" || nl || "c"
c = tables(x, y); call ok "no key: in their order", c~keys~items show(c) c~same, "0 2 LEFT * 3 RIGHT 3"
o = .OodTableOptions~new; o~keys = .array~of("v")
call ok "a key that is there twice", show(tables("v,w" || nl || "a,1" || nl || "a,2", "v,w" || nl || "a,1" || nl || "a,3", o)), "a w:2>3"
call ok "a column that is not there", whyNot(x, y), .OodUi~text("tb.noColumn", "zz")
-- 400 tables changed at random: what is told, done to the left one, makes the right one
call random , , 68; wrong = ""
do r = 1 to 400
  n = random(1, 30); left = .directory~new; right = .directory~new; lt = "id,a,b"; rt = .array~new
  do i = 1 to n; left[i] = random(1, 4)","random(1, 4); lt = lt || nl || i","left[i]; right[i] = left[i]; end
  do random(0, 6)
    i = random(1, n + 3)
    if random(0, 1) then right[i] = random(1, 4)","random(1, 4)
    else right~remove(i)
  end
  do i over right; rt~insert(i","right[i], .nil); end
  c = tables(lt, "id,a,b" || nl || rt~makeString("L", nl), fixed())
  do e over c~rows
    select case e~kind
      when "LEFT" then left~remove(e~key)
      when "RIGHT" then left[e~key] = right[e~key]
      otherwise do v over e~cells
        parse value left[e~key] with p "," q
        if v[1] == "a" then p = v[3]; else q = v[3]
        left[e~key] = p","q
      end
    end
  end
  if left~items \= right~items then wrong = wrong r
  do i over right; if left[i] \== right[i] then wrong = wrong r"/"i; end
end
call ok "400 tables", wrong, ""
say "t68_tables:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
::routine fixed
  o = .OodTableOptions~new; o~keys = .array~of("id"); return o
::routine whyNot
  use strict arg x, y
  signal on syntax
  o = .OodTableOptions~new; o~keys = .array~of("zz"); call tables x, y, o
  return ""
syntax:
  return condition("O")~additional[1]
::routine tables
  use strict arg a, b, o = (.OodTableOptions~new)
  return .OodTableCompare~new(.OodTable~new(a), .OodTable~new(b), o)
::routine show
  use strict arg c
  out = ""
  do r over c~rows
    if out \== "" then out = out "*"
    out = out r~key
    if r~kind \== "CHANGED" then out = out r~kind
    do w over r~cells; out = out w[1]":"w[2]">"w[3]; end
  end
  return out~strip
::routine cells
  use strict arg t
  t = .OodTable~new(t, ",", .false); out = "[" || t~rows[1][2] || "] /" ""
  do c over t~rows[2]; out ||= "[" || c~changeStr("0a"x, "~") || "]"; end
  return out
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodTableCompare.cls"
