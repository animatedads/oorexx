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

/* t66_bytediff.rex -- (v0.106) bytes lined up (OodByteDiff.cls): what 200 random changes leave is
   told whole and right; dumps row beside row; oodcompare.rex.   Architecture: Tom Dyer.
   Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
call random , , 66
wrong = ""; told = 0; done = 0
do r = 1 to 200
  a = ""; do random(0, 700); a ||= random(0, 255 * (r // 3 > 0) + 2)~d2c; end
  b = a
  do random(0, 5)
    p = random(1, b~length + 1); n = random(0, 30); w = ""; do random(0, 30); w ||= random(0, 255)~d2c; end
    done += n + w~length
    b = b~left(p - 1) || w || b~substr(p + n)
  end
  x = .OodBytes~new(a); y = .OodBytes~new(b); i = 1; j = 1
  do q over oodByteRuns(x, y)
    if q[2] \= i | q[4] \= j then wrong = wrong "gap" r
    if q[1] then do; if a~substr(q[2], q[3]) \== b~substr(q[4], q[5]) | q[3] \= q[5] then wrong = wrong "same" r; end
    else told += q[3] + q[5]
    i += q[3]; j += q[5]
  end
  if i \= a~length + 1 | j \= b~length + 1 then wrong = wrong "end" r
  s = oodByteSides(x, y); if s[1]~countStr("0a"x) \= s[2]~countStr("0a"x) then wrong = wrong "rows" r
end
call ok "200 pairs", wrong, ""
call ok "no more told than was changed, and a tenth", told <= done * 1.1, 1
a = xrange("00"x, "FF"x)~copies(3); b = a~left(300) || "HELLO" || a~substr(301)
call ok "one thing put in is one run", runs(a, b), "=300 +0/5 =468"
call ok "one taken out", runs(b, a), "=300 +5/0 =468"
call ok "one byte written over", runs(a, a~overlay("x", 400)), "=399 +1/1 =368"
call ok "the same", runs(a, a), "=768"
call ok "nothing and something", runs("", "abc") runs("", ""), "+0/3"
call ok "zeros put into zeros", runs("00"x~copies(100), "00"x~copies(140)), "=100 +0/40"
big = a~copies(2000)
call ok "1.5 MB, moved on by one", runs(big, "x" || big), "+0/1 =1536000"
s = oodByteSides(.OodBytes~new(a), .OodBytes~new(b)); l = s[1]~makeArray("0a"x); m = s[2]~makeArray("0a"x)
call ok "the row", l[5] == "0000012C  .. .. .. .. .. 2C 2D 2E  2F 30 31 32 33 34 35 36       ,-./0123456", 1
call ok "  beside it", m[5] == "0000012C  48 45 4C 4C 4F 2C 2D 2E  2F 30 31 32 33 34 35 36  HELLO,-./0123456", 1
call ok "  what is the same is one line", l[1]~strip == .OodUi~text("cmp.bytesSame", 252), 1
call ok "  the same rows", l~items, m~items
o = .OodCompareOptions~new; o~columns = "11-58"
c = .OodCompare~new(s[1], s[2], o); k = ""; do x over c~blocks; k = k x~kind; end; call ok "  one difference", k, "SAME CHANGED SAME"
say "t66_bytediff:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
::routine runs
  use strict arg a, b
  out = ""
  do q over oodByteRuns(.OodBytes~new(a), .OodBytes~new(b))
    if q[1] then out = out "="q[3]
    else out = out "+"q[3]"/"q[5]
  end
  return out~strip
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string~strip == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodBytes.cls"
::requires "OodByteDiff.cls"
::requires "OodCompare.cls"
