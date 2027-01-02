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

/* t74_characters.rex -- (v0.109) the editor in a UTF-8 text: the caret, Backspace, Delete, columns and
   marks go by characters, not bytes (OodCells.cls); a Latin 1 text stays one byte a character.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
t = "aö€日😀e" || "cc81"x || "z"                -- 1, 1, 1, 2, 2, 1, 0, 1 cells; 1, 2, 3, 3, 4, 1, 2, 1 bytes
starts = "1 2 4 7 10 14 15 17 18"; cells = "1 2 3 4 6 8 9 9 10"
out = ""; do s over starts~makeArray(" "); out = out oodCell(t, s); end
call ok "cells of the characters", out~strip, cells
out = ""; do c = 1 to 11; out = out oodColAt(t, c); end
call ok "a cell's character", out~strip, "1 2 4 7 7 10 10 14 17 18 19"
out = ""; do i = 1 to 18; out = out oodCharStart(t, i); end
call ok "the begin of each byte's character", out~strip, "1 2 2 4 4 4 7 7 7 10 10 10 10 14 15 15 17 18"
call ok "count, ASCII", oodCharCount(t) oodCharCount("abc") oodIsAscii("abc") oodIsAscii(t) oodCell("abc", 7) oodColAt("abc", 7), "8 3 1 0 7 7"
l1 = "a" || "f6"x || "b"                       -- Latin 1
call ok "Latin 1: a byte is a character", oodCell(l1, 3) oodCharStart(l1, 3) oodCharNext(l1, 2) oodCharCount(l1), "3 3 3 3"
call ok "broken bytes are characters of their own", oodCharCount("80"x || "c3"x || "e282"x || "x") oodCharStart("80"x || "c3"x || "e282"x || "x", 4), "5 4"
call ok "a part by cells", oodCellSub(t, 2, 2) "|" || oodCellSub("öx", 1, 5) || "|", "ö€ |öx   |"
out = ""; do p over oodPieces("aö€日e" || "cc81"x || "zz", 1, 14); out = out p[1]":"p[2]; end
call ok "pieces to draw", out~strip, "1:aö 3:€ 4:日 6:e" || "cc81"x || "zz"

ed = .OodEditor~new(.nil); ed~setText("Größe € 日本" || nl || "abcdefgh" || nl || "ääää"); ed~moveTo(1)
out = ""; do 6; ed~run("RIGHT"); out = out ed~sel~caret; end
call ok "right, by characters", out~strip, "2 3 5 7 8 9"
ed~run("LEFT"); ed~run("LEFT"); ed~run("LEFT"); call ok "left", ed~sel~caret, 5
ed~run("BACKSPACE"); call ok "Backspace takes a whole character", ed~buffer~line(1), "Grße € 日本"
ed~run("DELETE"); call ok "Delete too", ed~buffer~line(1), "Gre € 日本"
ed~run("UNDO"); ed~run("UNDO"); if ed~buffer~line(1) \== "Größe € 日本" then ed~run("UNDO")
call ok "undone", ed~buffer~line(1), "Größe € 日本"
ed~moveTo(4); call ok "never inside of one", ed~sel~caret, 3
ed~select(4, 6); call ok "  nor a selection", ed~selectedText, "öß"
ed~moveTo(ed~buffer~atCell(1, 9)); call ok "line and cell", ed~buffer~cellOf(ed~sel~caret)~makeString("L", ","), "1,9"
ed~run("DOWN"); call ok "down: the same cell", ed~buffer~posOf(ed~sel~caret)~makeString("L", ","), "2,9"
ed~moveTo(ed~buffer~atCell(2, 4)); ed~run("DOWN"); call ok "  and into umlauts", ed~buffer~cellOf(ed~sel~caret)~makeString("L", ","), "3,4"
ed~moveTo(3); ed~run("WORDRIGHT"); call ok "a word with umlauts is one", ed~sel~caret, 9
w = ed~wordAt(3); call ok "  and is taken whole", ed~buffer~substr(w[1], w[2]), "Größe"
ed~setBlock(1, 3, 3, 5); call ok "a block of columns", ed~blockTexts~makeString("L", "|"), "öß|cd|ää"
ed~blockPut(.array~of("x", "y", "é")); call ok "  replaced", ed~buffer~text~changeStr(nl, "|"), "Grxe € 日本|abyefgh|ääé"
px = .StandInProxy~new; ed = .OodEditor~new(.nil, px); ed~setText("Zöéx"); ed~moveTo(2); ed~run("toggleOverwrite")
px~type("ä"); ed~proxyChanged(px~getText); px~type("öa"); ed~proxyChanged(px~getText)
call ok "typed over: a character for a character", ed~text, "Zäöa"
ed~run("toggleOverwrite"); ed~setText("x"); ed~moveTo(2); ed~after; px~type("ö"); ed~proxyChanged(px~getText); px~setText(px~getText~changeStr("ö", "ä")); ed~proxyChanged(px~getText)
call ok "one put for another that begins with the same byte", ed~text, "xä"
p = oodLineParts("wärme x", "wörme x")
call ok "a comparison marks whole words", p[1][1]~makeString("L", ","), "1,6"
o = .OodCompareOptions~new; o~byCharacter = .true; p = oodLineParts("wärme x", "wörme x", o)
call ok "  or whole characters", p[1][1]~makeString("L", ",") p[2][1]~makeString("L", ","), "2,2 2,2"

-- at random: whatever is done, the text stays UTF-8
.local~rnd = 74; signs = .array~of("a", " ", "ö", "€", "日", "😀", "cc81"x, nl); bad = ""
do n = 1 to 60
  x = ""; do rnd(1, 30); x = x || signs[rnd(1, 8)]; end
  ed = .OodEditor~new(.nil); ed~setText(x); ed~moveTo(rnd(1, x~length + 1))
  do 40
    c = .array~of("LEFT", "RIGHT", "UP", "DOWN", "BACKSPACE", "DELETE", "WORDLEFT", "WORDRIGHT", "SELECTLEFT", "SELECTRIGHT", "SELECTUP", "HOME", "END", "UNDO")[rnd(1, 14)]
    ed~run(c)
    o = ed~sel~caret
    if ed~buffer~charStart(o) \= o | \isUtf8(ed~buffer~text) then do; bad = bad n c; leave; end
  end
end
call ok "60 texts, 40 commands each", bad, ""
say "t74_characters:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
::routine rnd
  use strict arg a, b
  numeric digits 20
  .local~rnd = (.rnd * 1103515245 + 12345) // 2147483648
  return a + .rnd % 65536 // (b - a + 1)
::routine isUtf8
  use strict arg t
  i = 1
  do while i <= t~length; k = oodCharNext(t, i); if k = i + 1 & t~subchar(i) >> "7f"x then return .false; i = k; end
  return .true
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodRichEdit.cls"
::requires "OodCompare.cls"
::requires "OodTestStandIns.cls"
