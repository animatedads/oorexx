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

/* t47_edittools.rex -- the editor's programmer's tools (OodEditTools.cls):
   whole lines, blocks of columns, several carets, folds, bookmarks, macros,
   Go to line.  Typed text comes through the input proxy, as in a dialog.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
sf = .StandInSurface~new; px = .StandInProxy~new
ed = .OodEditor~new(sf, px)
ed~lang = .OodRexxLanguage~new
.local~ed = ed; .local~px = px; .local~sf = sf

-- whole lines
call fresh "one|two|three", 2, 3
ed~key(68, .true, .true)
call ok "Ctrl+Shift+D: the line twice, the caret in the second", now(), "one|two|two|three @3,3"
ed~key(90, .false, .true)
call ok "  undone in one step", ed~buffer~lineCount, 3
call fresh "one|two|three", 2, 2
ed~key(38, .false, .false, .true)
call ok "Alt+Up: the line goes up, the caret with it", now(), "two|one|three @1,2"
ed~key(40, .false, .false, .true); ed~key(40, .false, .false, .true); ed~key(40, .false, .false, .true)
call ok "Alt+Down three times: at the end it stays", now(), "one|three|two @3,2"
call fresh "one|two|three|four", 1, 2
ed~select(at(1, 2), at(3, 1))
ed~run("moveLinesDown")
call ok "two lines selected (up to the third's start) move as two", now(), "three|one|two|four @4,1"
call fresh "one|two|three", 2, 3
ed~key(75, .true, .true)
call ok "Ctrl+Shift+K: the line is gone", now(), "one|three @2,3"
ed~run("deleteLines"); ed~run("deleteLines")
call ok "  the last two as well: an empty text", now(), " @1,1"
call fresh "a = 1,|    + 2|end", 1, 1
ed~run("joinLines")
call ok "joined with one blank", now(), "a = 1, + 2|end @1,7"
call fresh "do i = 1 to 3|  say i||end", 1, 1
ed~select(1, ed~buffer~length + 1)
ed~key(191, .false, .true)
call ok "Ctrl+/: commented at one depth, the empty line left", ed~text~changeStr("0a"x, "|"), "-- do i = 1 to 3|--   say i||-- end"
ed~key(191, .false, .true)
call ok "  again: as it was", ed~text~changeStr("0a"x, "|"), "do i = 1 to 3|  say i||end"
call fresh "a|b", 1, 1
ed~select(1, 4); ed~after
px~type("09"x); ed~proxyChanged(px~text)
call ok "Tab with lines selected: they go in", now(), "  a|  b @2,4"
call ok "  still selected, and the proxy holds them", ed~selectedText == px~text~changeStr("0d0a"x, "0a"x), 1
ed~key(9, .true)
call ok "  Shift+Tab: out again", now(), "a|b @2,2"
call fresh "pear|Apple|fig|apple", 1, 1
ed~run("sortLines")
call ok "sorted, nothing selected: the whole text", ed~text~changeStr("0a"x, "|"), "Apple|apple|fig|pear"
ed~run("sortLinesDown")
call ok "  and down", ed~text~changeStr("0a"x, "|"), "pear|fig|apple|Apple"
call fresh "10|9|100", 1, 1
ed~run("sortLines")
call ok "  numbers as numbers", ed~text~changeStr("0a"x, "|"), "9|10|100"
call fresh "b|a|b|c|a", 1, 1
ed~run("uniqueLines")
call ok "each line once", ed~text~changeStr("0a"x, "|"), "b|a|c"
call fresh "x  |y|z ", 2, 2
ed~run("trimLines")
call ok "blanks at the ends", now(), "x|y|z @2,2"
call fresh "a" || "09"x || "b", 1, 1
ed~run("tabsToBlanks")
call ok "tabs to blanks, stops every 8", ed~text, "a       b"
call fresh "say hello", 1, 6
ed~run("upperCase")
call ok "upper case: the word at the caret", now(), "say HELLO @1,6"

-- brackets, and Go to line
call fresh "a = (b + (c))", 1, 5
ed~run("selectToBracket")
call ok "selected to the bracket's partner", ed~selectedText, "(b + (c))"
call fresh "1|2|3|4|5", 1, 1
ed~key(71, .false, .true)
call ok "Ctrl+G asks for a line", ed~findField ed~findStatus, "GOTO of 5"
px~type("4"); ed~proxyChanged(px~text); px~type("0d0a"x); ed~proxyChanged(px~text)
call ok "  4 and Enter", now() "["ed~findBar"]", "1|2|3|4|5 @4,1 []"
ed~key(71, .false, .true)
px~type("x"); ed~proxyChanged(px~text); px~type("0d0a"x); ed~proxyChanged(px~text)
call ok "  what is no number is said, and it still asks", ed~findStatus ed~findBar, "a number, or 120,8 GOTO"
ed~key(27)
call ok "  Escape puts it away", ed~findBar, ""

-- a block of columns
call fresh "aaa 1|bbb 2|c|ddd 4", 1, 5
ed~key(40, .true, .false, .true); ed~key(40, .true, .false, .true); ed~key(40, .true, .false, .true)
call ok "Alt+Shift+Down three times: a caret on four lines", block(), "1-4 5+0"
px~type("x"); ed~proxyChanged(px~text); px~type("y"); ed~proxyChanged(px~text)
call ok "  typing goes in on each; the short line is made longer", ed~text~changeStr("0a"x, "|"), "aaa xy1|bbb xy2|c   xy|ddd xy4"
px~backspace; ed~proxyChanged(px~text)
call ok "  Backspace takes one off each", ed~text~changeStr("0a"x, "|"), "aaa x1|bbb x2|c   x|ddd x4"
ed~key(37, .true, .false, .true)
call ok "  Alt+Shift+Left: a block one wide", block() "[" || px~text~changeStr("0d0a"x, "|") || "]", "1-4 5+1 [x|x|x|x]"
px~type("="); ed~proxyChanged(px~text)
call ok "  typing over it replaces it on each line", ed~text~changeStr("0a"x, "|"), "aaa =1|bbb =2|c   =|ddd =4"
ed~key(90, .false, .true)
call ok "  undone on all four at once, and one caret again", ed~text~changeStr("0a"x, "|") (ed~block == .nil), "aaa x1|bbb x2|c   x|ddd x4 1"
call fresh "a1|b2|c3", 1, 2
ed~columnMode = .true
ed~key(39, .true); ed~key(40, .true); ed~key(40, .true)
call ok "column mode: Shift and the arrows make a block", block(), "1-3 2+1"
ed~key(86, .false, .true)
px~type("X" || "0d0a"x || "Y" || "0d0a"x || "Z"); ed~proxyChanged(px~text)
call ok "  three lines pasted: one to a line", ed~text~changeStr("0a"x, "|"), "aX|bY|cZ"
gw = ed~view~textX
ed~mouseDown(gw + 8, 4); ed~mouseMove(gw + 3 * 8, 2 * 16 + 4); ed~mouseUp
call ok "  the mouse: a block, past the lines' ends too", block(), "1-3 2+2"
ed~key(27)
call ok "  Escape: one caret", ed~block == .nil, 1
ed~columnMode = .false
call fresh "x|x|x", 1, 1
ed~run("blockDown"); ed~run("blockDown"); ed~run("insertNumbers")
call ok "numbers down a block", ed~text~changeStr("0a"x, "|"), "1x|2x|3x"
call fresh "008 a|b|c", 1, 1
ed~setBlock(1, 1, 3, 4); ed~run("insertNumbers")
call ok "  from the number selected, with its zeros", ed~text~changeStr("0a"x, "|"), "008 a|009|010"
call fresh "b 2|a 1|c 3", 1, 1
ed~setBlock(1, 3, 3, 4); ed~run("sortLinesDown")
call ok "sorted by a block's columns", ed~text~changeStr("0a"x, "|"), "c 3|b 2|a 1"
call fresh "abc|def", 1, 1
ed~setBlock(1, 2, 2, 3); ed~run("upperCase")
call ok "upper case in a block", ed~text~changeStr("0a"x, "|"), "aBc|dEf"

-- several carets
call fresh "cat dog cat|cat", 1, 2
ed~key(68, .false, .true)
call ok "Ctrl+D: the word", ed~selectedText, "cat"
ed~key(68, .false, .true); ed~key(68, .false, .true)
call ok "  twice more: the next two like it", ed~extra~items px~text~changeStr("0d0a"x, "|"), "2 cat|cat|cat"
px~type("c"); ed~proxyChanged(px~text); px~type("ow"); ed~proxyChanged(px~text)
call ok "  typed over all three, a letter of the old word first", ed~text~changeStr("0a"x, "|"), "cow dog cow|cow"
ed~key(37)
px~type("_"); ed~proxyChanged(px~text)
call ok "  Left, and typing: at each", ed~text~changeStr("0a"x, "|"), "co_w dog co_w|co_w"
ed~run("newline")
call ok "  Enter at each", ed~text~changeStr("0a"x, "|"), "co_|w dog co_|w|co_|w"
ed~key(27)
call fresh "a.b.c", 1, 2
ed~select(2, 3); ed~run("selectAllSame")
px~type("--"); ed~proxyChanged(px~text)
call ok "every occurrence at once", ed~text, "a--b--c"
call fresh "one|two", 1, 2
ed~mouseDown(gw + 2 * 8, 16 + 4, .false, .true)
call ok "Ctrl and a click: a second caret", ed~extra~items, 1
px~type("!"); ed~proxyChanged(px~text)
call ok "  typed at both", ed~text~changeStr("0a"x, "|"), "o!ne|tw!o"
ed~key(90, .false, .true)
call ok "  undone at both", ed~text~changeStr("0a"x, "|"), "one|two"
call fresh "ab|cd", 1, 3
ed~key(40, .false, .true, .true)
ed~key(8)
call ok "Ctrl+Alt+Down and Backspace with the proxy empty", ed~text~changeStr("0a"x, "|"), "a|c"

-- folds
src = "say 1|::method a|  x = 1|  do|    say 2|  end||::method b|  return"
call fresh src, 1, 1
f = ed~folds
call ok "what a line heads: a method up to the next, a DO its body", f~rangeAt(2) f~rangeAt(4) f~rangeAt(8) f~rangeAt(1), "6 5 9 0"
ed~run("foldAll")
call ok "Fold all: the methods' lines are left", shown(), "1 2 7 8"
ed~moveTo(at(2, 1)); ed~after; ed~run("down")
call ok "  Down passes over what is hidden", ed~buffer~posOf(ed~sel~caret)[1], 7
ed~moveTo(at(5, 3)); ed~after
call ok "  the caret taken into it opens it", shown(), "1 2 3 4 5 6 7 8"
ed~key(219, .false, .false, .true)
call ok "Alt+[ inside a DO: folded, the caret on the DO", shown() "/" ed~buffer~posOf(ed~sel~caret)[1], "1 2 3 4 6 7 8 / 4"
call ok "  the view says how much", sf~texts~hasItem("(1)"), 1
ed~moveTo(1); ed~run("insertText", "x" || "0a"x)
call ok "a line put in above: the folds move down with their lines", f~headed(5) f~headed(9), "6 10"
ed~run("unfoldAll")
call ok "Unfold all", ed~rowMap == .nil, 1
ed~search~pattern = "say"
ed~run("foldMatches")
call ok "only the lines with SAY in them", shown(), "2 6"
ed~run("foldMatches")
call ok "  again: every line", ed~rowMap == .nil, 1
ed~showFolds = .true; ed~moveTo(1); ed~after
ed~mouseDown(3, 2 * 16 + 4)
call ok "a click on the gutter's - folds", f~items, 1
ed~showFolds = .false; ed~run("unfoldAll")

-- bookmarks
call fresh "1|2|3|4|5|6", 2, 1
ed~key(113, .false, .true); ed~gotoLine(5); ed~key(113, .false, .true); ed~gotoLine(1)
ed~key(113)
call ok "F2: the next mark", ed~buffer~posOf(ed~sel~caret)[1], 2
ed~key(113); ed~key(113)
call ok "  and round the end", ed~buffer~posOf(ed~sel~caret)[1], 2
ed~gotoLine(3); ed~run("deleteLines")
call ok "a line taken out: the mark stays with its line", ed~bookmarks~makeString("L", " "), "2 4"
ed~moveTo(1); ed~run("insertText", "0"||"0a"x)
call ok "  put in above: too", ed~bookmarks~makeString("L", " "), "3 5"

-- a macro
call fresh "a|b|c", 1, 1
ed~key(82, .false, .true, .true)
px~type("- "); ed~proxyChanged(px~text); ed~key(35); px~type(";"); ed~proxyChanged(px~text); ed~key(40); ed~key(36)
ed~key(82, .false, .true, .true)
call ok "recorded: what was typed and run", ed~macro~string~changeStr("0a"x, "|"), "type 2D20|end|type 3B|down|home"
ed~playMacro(2)
call ok "  played twice", ed~text~changeStr("0a"x, "|"), "- a;|- b;|- c;"
ed~key(90, .false, .true)
call ok "  undone in one step", ed~text~changeStr("0a"x, "|"), "- a;|b|c"
m = .OodEditMacro~new(ed~macro~string)
call ok "  read back from its text", m~string == ed~macro~string, 1

-- random work: undo takes everything back, and the text never disagrees with itself
call random 1, 2, 90
names = "duplicateLines deleteLines moveLinesUp moveLinesDown joinLines indentLines outdentLines toggleComment sortLines uniqueLines reverseLines" -
        "trimLines upperCase caretAbove caretBelow selectNextSame selectAllSame blockDown blockUp blockRight blockLeft blockEnd insertNumbers" -
        "toggleFold foldAll unfoldAll left right selectRight selectDown end home docEnd backspace delete newline tab untab wordLeft selectWordRight foldMatches"
bad = 0
do round = 1 to 60
  call fresh src, random(1, 9), 1
  start = ed~text; trail = ""
  do 25
    n = names~word(random(1, names~words)); trail = trail n
    ed~run(n)
    if random(1, 3) = 1 then do; px~type("q"); ed~proxyChanged(px~text); trail = trail "+q"; end
    if ed~buffer~text~length \= ed~buffer~length then do; bad += 1; say "      length:" trail; leave; end
    r = ed~folds; if ed~rowMap \== .nil then if r~rowOf(ed~buffer~lineCount) \= r~rowCount then do; bad += 1; say "      rows:" trail; leave; end
  end
  text = ed~text
  steps = 0
  do while ed~undoStack~canUndo; ed~run("undo"); steps += 1; end
  if ed~text \== start then do; bad += 1; say "      undo:" trail; end
  do steps; ed~run("redo"); end
  if ed~text \== text then do; bad += 1; say "      redo:" trail; end
end
call ok "60 times 25 random commands: undone to the start, redone to the end", bad, 0
say "t47_edittools:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0

::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got  [" || got~string~changeStr("0a"x, "|") || "]"; say "       want [" || want~string~changeStr("0a"x, "|") || "]"
::routine fresh
  use arg text, line, col
  .ed~columnMode = .false
  .ed~setText(text~changeStr("|", "0a"x))
  .ed~moveTo(at(line, col)); .ed~after
::routine at
  use arg line, col
  return .ed~buffer~offsetOf(line, col)
::routine now
  p = .ed~buffer~posOf(.ed~sel~caret)
  return .ed~text~changeStr("0a"x, "|") "@"p[1]","p[2]
::routine block
  k = .ed~block
  if k == .nil then return "none"
  return k~top"-"k~bottom k~left"+"k~width
::routine shown
  out = ""
  v = .ed~view
  do r = 1 to v~rowCount; out = out v~lineAt(r); end
  return out~strip
::requires "OodRichEdit.cls"
::requires "OodTestStandIns.cls"
