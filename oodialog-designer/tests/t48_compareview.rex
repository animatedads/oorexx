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

/* t48_compareview.rex -- a comparison in two editors (OodComparePair) and a
   merge with its result in one (OodMergeView), with stand-in surfaces.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
l = editor("one|two|three|four|five|six|seven|")
r = editor("one|2|three|four|new a|new b|five|six|")
p = .OodComparePair~new(l, r)
call ok "the rows of both sides", rows(p), "1:1 2:2 3:3 4:4 0:5 0:6 5:7 6:8 7:0 8:9"
call ok "  the views have as many rows", l~view~rowCount r~view~rowCount, "10 10"
call ok "  three differences", p~count, 3
call ok "colours: the same none, changed, only on the right", (l~decor~lineColour(1) == .nil) (l~decor~lineColour(2) = .OodPairDecor~changed) (r~decor~lineColour(5) = .OodPairDecor~come), "1 1 1"
call ok "  a gap is no line", l~view~lineAt(5) l~view~lineNear(5), "0 5"
p~next
call ok "Next: the first difference, the caret at it on both sides", p~current line(l) line(r), "1 2 2"
p~next
call ok "  the second: left, before the line it would come at", p~current line(l) line(r), "2 5 5"
call ok "  its gap is marked as the current one's", l~decor~gapColour(5) = .OodPairDecor~currentGap, 1
l~run("up")
call ok "Up from under the gap passes over it", line(l), 4
p~goto(2); p~copyToLeft
call ok "copied to the left", l~text~changeStr(nl, "|"), "one|two|three|four|new a|new b|five|six|seven|"
call ok "  the next one is the current one", p~count p~current, "2 2"
l~run("undo")
call ok "  undone in the editor: the difference is there again", p~count, 3
p~goto(3); p~copyToRight
call ok "the last lines copied to the right", r~text~changeStr(nl, "|"), "one|2|three|four|new a|new b|five|six|seven|"
p~copyAllToLeft
call ok "all to the left: the same", p~count (l~text == r~text), "0 1"
l~run("undo")
call ok "  one step", p~count, 2

-- typing in a comparison
px = r~proxy
r~moveTo(r~buffer~offsetOf(2, 1)); r~after
r~run("selectEnd"); px~type("two"); r~proxyChanged(px~text)
call ok "typed on the right until it is the same: the difference goes", p~count, 1
r~run("newline")
call ok "  Enter: a line more, a gap on the left", rows(p)~left(15), "1:1 2:2 0:3 3:4"
call ok "  both views agree", l~view~rowCount = r~view~rowCount, 1

-- the ends of a text
l~setText("a"); r~setText("a" || nl || "b")
p~goto(1); p~copyToLeft
call ok "a line put after a last one with no line end", l~text~changeStr(nl, "|"), "a|b"
l~setText("a" || nl || "b"); r~setText("a")
p~goto(1); p~copyToLeft
call ok "  and taken away", l~text~changeStr(nl, "|"), "a"
l~setText(""); r~setText("x" || nl || "y" || nl)
p~goto(1); p~copyToLeft
call ok "into an empty text", l~text == r~text | l~text == "x" || nl || "y" || nl, 1

-- options, only the differences
l~setText("Say 1" || nl || copies("same" || nl, 20) || "end" || nl); r~setText("say 1" || nl || copies("same" || nl, 20) || "END." || nl)
o = .OodCompareOptions~new; o~ignoreCase = .true
call ok "two", p~count, 2
p~options = o
call ok "  one, when the letters' case does not count", p~count, 1
p~onlyDifferences = .true
call ok "only the differences, with two lines round each", rows(p), "20:20 21:21 22:22 23:23"
call ok "  a line not shown has the row before it", l~view~rowOf(3), 1
p~onlyDifferences = .false
l~view~scrollBy(5, 0)
call ok "one side scrolled: the other too", r~view~topRow = l~view~topRow & l~view~topRow > 1, 1
r~readOnly = .true; p~goto(1)
call ok "a side to read only takes nothing", p~copyToRight, 0

-- random: merging all one way makes the texts the same, whatever they are
bad = 0
call random 1, 2, 77
r~readOnly = .false; p~options = .OodCompareOptions~new
do k = 1 to 120
  l~setText(made()); r~setText(made())
  if random(1, 2) = 1 then done = p~copyAllToRight
  else done = p~copyAllToLeft
  if p~count > 0 | l~text~strip("T", nl) \== r~text~strip("T", nl) then do; bad += 1; say "     " c2x(l~text) c2x(r~text); end
end
call ok "120 random pairs, all copied one way: the same", bad, 0
do k = 1 to 120
  l~setText(made()); r~setText(made())
  do 60 while p~count > 0
    p~goto(random(1, p~count))
    if random(1, 2) = 1 then done = p~copyToRight
    else done = p~copyToLeft
  end
  if p~count > 0 | l~text~strip("T", nl) \== r~text~strip("T", nl) then do; bad += 1; say "     " c2x(l~text) c2x(r~text); end
end
call ok "  one difference after another, either way: the same as well", bad, 0

-- a merge
base = "a|b|c|d|e|f|g|h|"~changeStr("|", nl)
mine = "a|B|c|d|E1|f|g|h|"~changeStr("|", nl)
theirs = "a|b|c|d|E2|e2|f|g|H|"~changeStr("|", nl)
e = editor("")
m = .OodMergeView~new(.OodMerge3~new(base, mine, theirs), e)
call ok "a merge: three changes, one to decide", m~changes~items m~undecided m~marksLeft, "3 1 1"
call ok "  the result, the conflict in marks", e~text~changeStr(nl, "|"), "a|B|c|d|<<<<<<< mine|E1|=======|E2|e2|>>>>>>> theirs|f|g|H|"
m~nextConflict
call ok "  the next to decide", m~current line(e), "2 5"
m~take("THEIRS")
call ok "  theirs taken", e~text~changeStr(nl, "|") m~undecided, "a|B|c|d|E2|e2|f|g|H| 0"
e~moveTo(1); e~run("insertText", "top" || nl)
e~moveTo(e~buffer~offsetOf(3, 1)); e~run("insertText", "-- B"); e~run("insertText", nl)
m~goto(1)
call ok "a line written straight above a change is not part of it", line(e), 4
e~run("undo"); e~run("undo")
m~goto(3)
call ok "the person writes above: the places go along", line(e), 10
m~take("BASE")
call ok "  the last change taken back", e~text~changeStr(nl, "|"), "top|a|B|c|d|E2|e2|f|g|h|"
m~goto(2); m~take("MINE+THEIRS")
call ok "  the conflict decided otherwise: mine, then theirs", e~text~changeStr(nl, "|"), "top|a|B|c|d|E1|E2|e2|f|g|h|"
call ok "the colours: decided by the person", e~decor~lineColour(6), 13431551
say "t48_compareview:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0

::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got  [" || got~string~changeStr("0a"x, "|") || "]"; say "       want [" || want~string~changeStr("0a"x, "|") || "]"
::routine editor
  use arg text
  ed = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
  ed~setText(text~changeStr("|", "0a"x))
  return ed
::routine line
  use arg ed
  return ed~buffer~posOf(ed~sel~caret)[1]
::routine rows
  use arg p
  out = ""
  do i = 1 to p~rowCount; out = out p~lineAt(1, i)":"p~lineAt(2, i); end
  return out~strip
::routine made
  t = ""
  do random(0, 8); t ||= word("a b end c", random(1, 4)) || "0a"x; end
  if random(1, 4) = 1 then t = t~strip("T", "0a"x)
  return t
::requires "OodCompareView.cls"
::requires "OodTestStandIns.cls"
