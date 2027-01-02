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

/* t78_words.rex -- (v0.111) bytes shown, typed and looked for as words of 2, 4, 8 bytes, the little or
   the big end first; the byte order turned round; EBCDIC made ASCII; UTF-16; zoned decimal.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
numeric digits 30
.local~t.n = 0; .local~t.bad = 0
call random , , 78
v = .OodHexView~new(.Ear~new); g = .Gfx~new
call open v, "0102030405060708090A0B"x
call ok "byte by byte", row(v, g), "01 02 03 04 05 06 07 08  09 0A 0B|..........."
v~words(4, "B"); call ok "32 bits, big end first", row(v, g), "01020304 05060708  090A0B|..........."
v~words(4, "L"); call ok "32 bits, little end first (the last word as long as it is)", row(v, g), "04030201 08070605  0B0A09|..........."
v~words(2, "L"); call ok "16 bits", row(v, g), "0201 0403 0605 0807  0A09 0B|..........."
v~words(8, "L"); call ok "64 bits", row(v, g), "0807060504030201  0B0A09|..........."
/* typed as the number is read */
call open v, "00"x~copies(12); v~words(4, "L"); v~moveTo(4); v~typed("000003E8"); call ok "1000 typed, little end first", v~doc~bytes~text~c2x v~start, "E80300000000000000000000 8"
v~typed("7"); call ok "  half a byte: the next word's first digit", v~doc~bytes~text~c2x v~start v~doc~low, "E80300000000007000000000 8 1"
v~words(4, "B"); v~moveTo(1); v~typed("000003E8"); call ok "big end first", v~doc~bytes~text~left(8)~c2x v~start, "000003E800000070 5"
v~words(4, "L"); v~moveTo(4); at = ""; do 5; at = at v~start; v~run("right"); end; call ok "to the right", at v~start, " 4 3 2 1 8 7"
do 5; v~run("left"); end; call ok "and back", v~start, 4
v~moveTo(1); v~run("selectRight"); call ok "selected: a word at a time", v~start v~selected, "1 4"
v~run("selectRight"); v~run("selectLeft"); call ok "  and back", v~selected, 4
v~moveTo(4); v~run("selectRight"); call ok "  from inside a word: whole words", v~start v~selected, "1 4"
v~moveTo(6); v~run("selectLeft"); call ok "  to the left", v~start v~selected, "5 4"
p = v~pointOf(3, "HEX"); q = v~pointOf(6, "HEX"); v~mouseDown(p[1] + 1, 5, ""); v~mouseMove(q[1] + 1, 5, "", 1); call ok "  with the mouse", v~start v~selected, "1 8"
v~mouseUp(q[1] + 1, 5, ""); v~mouseDown(q[1] + 1, 5, ""); v~mouseMove(p[1] + 1, 5, "", 1); call ok "  and back", v~start v~selected, "1 8"; v~mouseUp(1, 1, "")
/* each byte where its digits are, in every layout */
wrong = ""
do 300
  n = random(1, 40); b = ""; do n; b ||= random(0, 255)~d2c; end
  call open v, b; u = word("1 2 4 8", random(1, 4)); o = word("L B", random(1, 2)); v~words(u, o)
  v~perRow = word("8 16 24 32", random(1, 4))
  k = random(1, n); p = v~pointOf(k, "HEX"); h = v~hit(p[1] + 1, p[2] + 2)
  if h[1] \= k | h[2] \== "HEX" then wrong = wrong "hit" n u o k h[1]
  if row(v, g) \== brute(b, u, o, v~perRow) then wrong = wrong "row" n u o v~perRow
  i = random(1, n); j = random(i, n); v~select(i, j - i + 1); g~clear; v~paint(g, 2000, 400)
  if \marked(v, g, i, j, n) then wrong = wrong "selection" n u o i j
end
call ok "300 layouts: painted, hit and selected", wrong, ""
/* the byte order turned round */
call open v, "0102030405060708"x; v~select(1, 8); v~turnWords(4); call ok "turned round", v~doc~bytes~text~c2x v~start v~selected, "0403020108070605 1 8"
v~run("undo"); call ok "  one step", v~doc~bytes~text~c2x, "0102030405060708"
v~select(1, 7); v~turnWords(2); call ok "  no whole number of words", v~doc~bytes~text~c2x (v~said \== ""), "0102030405060708 1"
b = ""; do 4096; b ||= random(0, 255)~d2c; end
do n over .array~of(2, 4, 8); w = ""; do i = 1 to b~length by n; w ||= b~substr(i, n)~reverse; end; call ok "  4096 bytes by" n, oodTurnWords(b, n) == w, 1; end
call ok "  a short end", oodTurnWords(b~left(264), 8) == oodTurnWords(b~left(256), 8) || b~substr(257, 8)~reverse, 1
/* characters into another set */
e = .OodCharSet~of(2); i = .OodCharSet~of(1)
call open v, "C8859393964B"x; v~select(1, 6); v~convert(e, i); call ok "EBCDIC to ASCII", v~doc~bytes~text, "Hello."
v~convert(i, e); call ok "  and back", v~doc~bytes~text~c2x, "C8859393964B"
all = xrange("00"x, "FF"x); call ok "  nothing lost", (i~of8(e~latinOf(all))~length) (e~of8(e~latinOf(all)) == all), "256 1"
/* UTF-16 */
do n = 4 to 5
  c = .OodCharSet~of(n); t = "Aé€日" || "F09F9880"x
  b = c~bytesOf(t); call ok c~short "there and back", c~shown(b) == t, 1
  call ok "  bytes", b~left(6)~c2x, word("4100E900AC20 004100E920AC", n - 3)
end
call ok "half a pair, a byte alone", .OodCharSet~of(4)~shown("3DD84100"x) .OodCharSet~of(4)~shown("410042"x), ".A A."
call ok "no UTF-8", .OodCharSet~of(4)~bytesOf("FF"x) == .nil, 1
call open v, "4800690020ACAC20"x; v~charset = .OodCharSet~of(4); v~words(1)
g~clear; v~paint(g, 2000, 20); call ok "each at its first byte", (g~at(v~pointOf(1, "TEXT")[1])~strip == "H i") (g~at(v~pointOf(7, "TEXT")[1]) == "€"), "1 1"
v~side = "TEXT"; v~moveTo(1); v~typed("J"); call ok "typed: two bytes", v~doc~bytes~text~left(4)~c2x v~start, "4A006900 3"
v~charset = i; v~side = "HEX"
/* zoned decimal */
call ok "zoned decimal", .OodByteValues~read("Z 0 B", "F0F1F2C3F9"x) .OodByteValues~read("Z 0 B", "F1D2"x) .OodByteValues~read("Z 0 B", "F4F240"x) "[" || (.OodByteValues~read("Z 0 B", "40"x)) || "]", "123 -12 42 []"
call ok "  written", .OodByteValues~write("Z 0 B", 7, "F0F1D2"x)~c2x .OodByteValues~write("Z 0 B", -45, "F0F1F2"x)~c2x .OodByteValues~write("Z 0 B", 45, "F0F1F2"x)~c2x (.OodByteValues~write("Z 0 B", 1234, "F0F1F2"x) == .nil), "F0F0C7 F0F4D5 F0F4F5 1"
/* a table for who reads it: names in both languages */
do l over .array~of("", "de"); .OodUi~use(l); do k over .array~of("words", "turn", "convert", "badNumber", "first.L", "k.Z"); t = .OodUi~text("hex."k); if t~pos("hex.") > 0 then wrong = wrong l k; end; end
call ok "all texts are there", wrong, ""
say "t78_words:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0
::routine open
  use strict arg v, b
  v~show(.OodHexDoc~new(.OodBytes~new(b)))
::routine row                             -- the first row as a person sees it
  use strict arg v, g
  v~select(1, 0); g~clear; v~paint(g, 2000, 20)
  return g~line(v)
::routine brute
  use strict arg b, u, o, per
  b = b~left(min(b~length, per)); out = ""
  do i = 1 to b~length by u
    w = b~substr(i, min(u, b~length - i + 1)); if o == "L" & u > 1 then w = w~reverse
    if i > 1 then do; if (i - 1) // 8 = 0 then out ||= "  "; else out ||= " "; end
    out ||= w~c2x
  end
  return out || "|" || .OodCharSet~of(1)~shown(b)
::routine marked                          -- do just the digits of bytes i to j lie on the selection's colour?
  use strict arg v, g, i, j, n
  do k = 1 to n
    p = v~pointOf(k, "HEX"); if p[2] >= 400 then leave
    if g~isOn(p[1], p[2]) \= (k >= i & k <= j) | g~isOn(p[1] + 10, p[2]) \= (k >= i & k <= j) then return .false
  end
  return .true
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::class Ear
::method hexNote
::class Gfx                               -- paints into lists; a cell is 10 wide, 18 high
::method init; self~clear
::method clear; expose texts fills; texts = .array~new; fills = .array~new
::method cache; return self
::method defineFont
::method textSize; return .array~of(100, 18)
::method fill; expose fills; use arg x, y, w, h, c; fills~append(.array~of(x, y, w, h, c))
::method frame
::method text; expose texts; use arg x, y, t; texts~append(.array~of(x, y, t))
::method at; expose texts; use strict arg x; do t over texts; if t[1] = x & t[2] = 1 then return t[3]; end; return ""
::method line
  expose texts
  use strict arg v
  out = ""; digits = 106; signs = v~pointOf(1, "TEXT")[1]; s = ""
  do t over texts
    if t[2] \= 1 | t[1] < digits then iterate
    if t[1] >= signs then do; s = s || t[3]; iterate; end
    k = (t[1] - digits) / 10
    out = out~overlay(t[3], k + 1)
  end
  return out~strip("T")"|"s
::method isOn                             -- is this cell on the selection's colour?
  expose fills
  use strict arg x, y
  c = .OodGfx~rgb(173, 206, 250)
  do f over fills; if f[5] = c & f[2] = y & f[1] <= x & f[1] + f[3] >= x + 10 then return .true; end
  return .false
::requires "OodHexView.cls"
