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

/* t56_twopanes.rex -- (v0.101) one text in two editors: what is written in one
   is in the other, its caret, selection and folds its own, the undo steps and
   bookmarks shared.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
t = ""; do i = 1 to 60; t = t || "line" i || nl; end
a = made(); b = made()
.OodLanguages~use(a, "rexx"); a~setText(t)
b~newText; .OodLanguages~use(b, "rexx"); b~shareText(a)
call ok "the same text, not a copy", (a~buffer == b~buffer) (a~undoStack == b~undoStack), "1 1"
b~gotoLine(30); b~after
at = b~sel~caret
a~moveTo(1); a~run("insertText", "first" || nl); b~mirror
call ok "a line above: the other caret stays at its place in the text", b~buffer~posOf(b~sel~caret)~makeString("L", " "), "31 1"
call ok "  the first one's is its own", a~buffer~posOf(a~sel~caret)~makeString("L", " "), "2 1"
b~setFocused(.false); b~setFocused(.true); b~run("insertText", "X"); a~mirror
call ok "written in the second: in the first", a~buffer~line(31) a~sel~caret, "Xline 30 7"
a~run("undo"); b~mirror
call ok "undone in the first what the second wrote", a~buffer~line(31), "line 30"
b~run("undo"); a~mirror
call ok "  and the other way round", (b~text == t), 1
call ok "  both carets inside the text", (a~sel~caret <= t~length + 1) (b~sel~caret <= t~length + 1), "1 1"
a~select(1, 5); b~select(3, 12); a~edit(3, 10, ""); b~mirror
call ok "a stretch taken out round the other's anchor: it stands where that was", b~sel~anchor b~sel~caret, "3 5"
a~setText(t); b~mirror
a~gotoLine(10); a~run("toggleBookmark")
b~moveTo(1); b~run("insertText", "x" || nl || "y" || nl); a~mirror
call ok "a bookmark is both's, and moves once", a~bookmarks~makeString("L", " ") b~bookmarks~makeString("L", " "), "12 12"
b~newText
call ok "let go: an empty text of its own; the first is as it was", b~text~length (a~buffer~line(12)), "0 line 10"
a~moveTo(1); a~run("insertText", "z")
call ok "  and nothing comes over any more", b~text~length, 0
/* at random: the caret of the one not written in stays before its letter; undone to the start */
bad = 0; lost = 0
do round = 1 to 15
  a~setText(t); b~newText; .OodLanguages~use(b, "rexx"); b~shareText(a)
  steps = 0; mark = "@"
  a~moveTo(200); a~edit(200, 200, mark); b~mirror; start = a~text
  a~undoStack~init
  do 25
    w = a; o = b
    if random(0, 1) = 1 then do; w = b; o = a; end
    p = w~text~pos(mark)
    o~moveTo(p)
    q = random(1, w~text~length)
    len = random(0, 6)
    if q = p | (q < p & q + len > p) then iterate   -- (not the marked letter itself; what is put in where the caret is stands after it)
    w~edit(q, q + len, word("a bb|cc ddd|", random(1, 3))~changeStr("|", nl)); o~mirror
    if o~sel~caret \= o~text~pos(mark) then lost += 1
  end
  do while a~undoStack~canUndo; a~run("undo"); b~mirror; end
  if a~text \== start | b~text \== start then bad += 1
end
call ok "15 times 25 random edits from either: no caret lost its place", lost, 0
call ok "  undone to the start", bad, 0
say "t56_twopanes:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0
::routine made
  return .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodRichEdit.cls"
::requires "OodLanguages.cls"
::requires "OodTestStandIns.cls"
