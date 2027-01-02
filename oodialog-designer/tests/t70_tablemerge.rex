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

/* t70_tablemerge.rex -- (v0.108) OodTableMerge.cls: what differs in two tables taken over, and
   nothing else of the text touched.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x; cr = "0d0a"x
-- a text in pieces and together again
bad = ""
do t over .array~of("", nl, "a", "a,b", "a,b" || nl, "a,b" || cr || "1,2" || cr, "a,b" || nl || nl || '1,"x""y"' || nl || nl, "EFBBBF"x || "a,b" || cr || '"1' || cr || '2",3', "a;b" || "0d"x || "1;2" || "0d"x, -
                    "a,b" || nl || "1,2" || cr || "3,4", "a,b" || nl || "1,2" || nl || "  " || nl || "3,4,5", "a" || nl || '""' || nl || "x", "a,b" || nl || '1,"open', "a,b" || nl || nl)
  x = .OodTableText~new(t); if x~text \== t then bad = bad t~c2x "->" x~text~c2x
end
call ok "a text is the same again", bad, ""
call ok "rows that cannot be told apart surely", .OodTableText~new("a,b" || "0d"x || "1,2" || nl || "3,4")~refuses \== "", 1

a = 'id,name,note' || cr || '1,Ann,"x, y"' || cr || cr || '2, Bob ,' || cr || '3,Cy,"z"' || cr || '5,"Ed",e' || cr
b = '"id";"note";"name"' || nl || '1;"x, y";Anna' || nl || '4;d;Di' || nl || "2;; Bob " || nl || '3;zz;Cy'
m = .OodTableMerge~new(a, b); r = m~comparison~rows
call ok "what differs", show(m), "1 CHANGED * 3 CHANGED * 5 LEFT * 4 RIGHT"
call ok "a cell to the right", m~take(.array~of(.array~of(r[1], 1)), 2) asOne(m~text(2)), '1 "id";"note";"name"|1;"x, y";Ann|4;d;Di|2;; Bob |3;zz;Cy'
call ok "  one is changed", m~isChanged(1) m~isChanged(2) m~comparison~rows~items, "0 1 3"
r = m~comparison~rows; m~take(.array~of(r[2]), 2)
call ok "a row to the right, behind the one it follows; the last line has no end", asOne(m~text(2)), '"id";"note";"name"|1;"x, y";Ann|4;d;Di|2;; Bob |3;zz;Cy|5;e;"Ed"'
r = m~comparison~rows; m~take(.array~of(r[1], r[2]), 1)
call ok "to the left: a cell that was quoted stays so, a row in its place", asOne(m~text(1)), 'id,name,note|1,Ann,"x, y"|4,Di,d||2, Bob ,|3,Cy,"zz"|5,"Ed",e|'
call ok "  CR LF are kept", m~text(1)~countStr(cr) m~text(1)~countStr(nl), "7 7"
call ok "  now the same", m~comparison~isEqual m~comparison~same, "1 5"
call ok "undo, three times", m~undo m~undo m~undo m~undo m~canUndo, "1 1 1 0 0"
call ok "  as it was", (m~text(1) == a) (m~text(2) == b) m~isChanged(1) m~isChanged(2), "1 1 0 0"
r = m~comparison~rows; m~take(.array~of(r[3], r[4]), 1)
call ok "a row that only the left has, to the left: out", asOne(m~text(1)), 'id,name,note|1,Ann,"x, y"|4,Di,d||2, Bob ,|3,Cy,"z"|'

m = .OodTableMerge~new("k,v" || nl || "a,1" || nl || "b,2" || nl || "c,3", "w,k,x" || nl || "7,b,9" || nl || "8,a" || nl || "6,d,5" || nl)
call ok "columns", m~comparison~leftColumns~makeString("L", " ") "/" m~comparison~rightColumns~makeString("L", " "), "v / w x"
m~take(.array~of("v"), 2); call ok "a column put in, by the key", asOne(m~text(2)), "w,k,x,v|7,b,9,2|8,a,,1|6,d,5,|"
m~take(.array~of("w", "x"), 2); call ok "columns taken out", asOne(m~text(2)), "k,v|b,2|a,1|d,|"
m~undo; m~undo
r = m~comparison~rows; m~take(.array~of("v", "w", r[1]), 2); call ok "columns and a row at once", asOne(m~text(2)), "k,x,v|b,9,2|c,,3|a,,1|d,5,|"
m = .OodTableMerge~new("v" || nl || "a" || nl || "b" || nl, "v" || nl || "a" || nl || "a" || nl); o = .OodTableOptions~new; o~keys = .array~new; o~inOrder = .true; m~options = o
m~take(m~comparison~rows, 1); call ok "in their order", asOne(m~text(1)), "v|a|a|"
m = .OodTableMerge~new("k,v" || nl || '1,"p' || nl || 'q"' || nl, "k,v" || cr || "1,r" || cr); m~take(m~comparison~rows, 2)
call ok "a cell of two lines", m~text(2), "k,v" || cr || '1,"p' || cr || 'q"' || cr
m = .OodTableMerge~new("v" || nl || "a" || nl || '""' || nl, "v" || nl || "a" || nl); m~take(m~comparison~rows, 2)
call ok "a row of one empty cell is no empty line", asOne(m~text(2)), 'v|a|""|'
m = .OodTableMerge~new("a,b" || "0d"x || "1,2" || nl || "3,4", "a,b" || nl || "3,5"); t = m~text(2)
call ok "refused: nothing is done", m~take(m~comparison~rows, 2) (m~text(2) == t) (m~refuses \== ""), "0 1 1"

-- 500 pairs at random: everything taken over makes them the same; a line that says the same keeps its bytes
.local~rnd = 70; wrong = ""
do n = 1 to 500
  one = made(","); two = made(";")
  o = .OodTableOptions~new; if rnd(0, 3) = 0 then o~inOrder = .true; else o~keys = .array~of("id")
  m = .OodTableMerge~new(one, two, o); to = rnd(1, 2); c = m~comparison
  if m~refuses \== "" then do; wrong = wrong n"!"; iterate; end
  keep = .array~new; own = .OodTableText~new(m~text(to))
  touched = .set~new; do r over c~rows; i = r~left; if to = 2 then i = r~right; if i > 0 then touched~put(i); end
  cols = c~leftColumns~items + c~rightColumns~items
  if cols = 0 then do i = 1 to own~table~rows~items; if \touched~hasIndex(i) then keep~append(own~cells(i)~makeString("L", own~table~delimiter)); end
  old1 = m~text(1); old2 = m~text(2)
  items = c~rows~copy; items~appendAll(c~leftColumns); items~appendAll(c~rightColumns)
  other = m~text(3 - to)
  half = .array~new; do x over items; if rnd(0, 1) then half~append(x); end
  if half~items > 0 then do; m~take(half, to); steps = 1; end; else steps = 0
  items = m~comparison~rows~copy; items~appendAll(m~comparison~leftColumns); items~appendAll(m~comparison~rightColumns)
  if items~items > 0 then do; m~take(items, to); steps += 1; end
  if \m~comparison~isEqual then do; wrong = wrong n; if wrong~words = 1 then say one "---" nl || two "---" to o~inOrder nl || m~text(1) "---" nl || m~text(2); end
  if m~text(3 - to) \== other then wrong = wrong n"other"
  at = 1; now = m~text(to); do k over keep; at = now~pos(k, at); if at = 0 then do; wrong = wrong n"bytes"; leave; end; end
  do steps; m~undo; end
  if m~text(1) \== old1 | m~text(2) \== old2 then wrong = wrong n"undo"
end
call ok "500 pairs", wrong, ""
say "t70_tablemerge:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
::routine made                            -- a table at random: columns in any order, quotes, empty lines, line ends
  use strict arg d
  nl = "0a"x; if rnd(0, 1) then nl = "0d0a"x
  cols = .array~of("id", "a", "b"); if rnd(0, 3) = 0 then cols~append("c"rnd(1, 2))
  if rnd(0, 1) then cols = .array~of("b", "id", "a")
  out = ""; if rnd(0, 4) = 0 then out = "EFBBBF"x
  out = out || cols~makeString("L", d)
  do i = 1 to rnd(0, 9)
    if rnd(0, 2) = 0 then iterate
    out = out || nl; if rnd(0, 6) = 0 then out = out || nl
    r = .array~new
    do c over cols
      if c == "id" then v = i
      else v = .array~of("", "x", " y ", "p" || d || "q", 'he "said"', "l1" || nl || "l2", "zz")[rnd(1, 7)]
      if v~pos(d) + v~pos('"') + v~pos("0a"x) > 0 | rnd(0, 4) = 0 then v = '"'v~changeStr('"', '""')'"'
      r~append(v)
    end
    out = out || r~makeString("L", d)
  end
  if rnd(0, 1) then out = out || nl
  return out
::routine rnd                             -- (random's numbers are another row in each routine: these are the same in every run)
  use strict arg a, b
  numeric digits 20
  .local~rnd = (.rnd * 1103515245 + 12345) // 2147483648
  return a + .rnd % 65536 // (b - a + 1)
::routine asOne
  use strict arg t
  return t~changeStr("0d0a"x, "|")~changeStr("0a"x, "|")
::routine show
  use strict arg m
  out = ""; do r over m~comparison~rows; if out \== "" then out = out "*"; out = out r~key r~kind; end
  return out~strip
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodTableMerge.cls"
