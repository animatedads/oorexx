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

/* t15_scroll_drop.rex -- OodRichEdit's scrolling and drops, without a
   dialog: scroll bars kept in step (stand-in bars), their events, the
   wheel, Ctrl+Up/Down, a drag past the edge, the caret only with the focus,
   matching brackets; drop handlers (text, files, objects, ::requires), the
   selection dragged and dropped, and a handler of the host's own.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t15_scroll_drop.rex          (REXX_PATH: src and tests)       */
checks = 0
fails = 0
nl = "0a"x
lines = .array~new
do i = 1 to 60
  lines~append("line" i copies("x", i))           -- line 60 is 68 characters
end
sf = .StandInSurface~new; px = .StandInProxy~new
ed = .OodEditor~new(sf, px)
vb = .StandInBar~new; hb = .StandInBar~new
ed~setScrollBars(vb, hb)
ed~setText(lines~makeString("L", nl))
rows = ed~view~rows; cols = ed~view~cols
call check "the bars: vertical 0 to lines - rows, horizontal to the longest line", vb~max = 60 - rows & vb~pos = 0 & hb~max = 68 + 1 - cols & ed~buffer~maxLineLength = 68
-- the bar's events
ed~scrollEvent("V", 1)
call check "SB_LINEDOWN: one line, the caret stays", ed~view~topLine = 2 & ed~sel~caret = 1 & vb~pos = 1
ed~scrollEvent("V", 3)
call check "SB_PAGEDOWN: a page less a line", ed~view~topLine = 2 + rows - 1
ed~scrollEvent("V", 5, 30)
call check "SB_THUMBTRACK to 30: line 31 at the top", ed~view~topLine = 31 & vb~pos = 30
ed~scrollEvent("V", 7)
call check "SB_BOTTOM: the last page", ed~view~topLine = 60 - rows + 1
ed~scrollEvent("V", 6)
call check "SB_TOP", ed~view~topLine = 1
ed~scrollEvent("H", 1)
call check "horizontal SB_LINEDOWN: one column", ed~view~leftCol = 2 & hb~pos = 1
ed~scrollEvent("H", 6)
-- the wheel, the keys
ed~wheel(-120)
call check "the wheel towards the user: 3 lines down", ed~view~topLine = 4 & vb~pos = 3
ed~wheel(120, .true)
call check "  with Shift: sideways (already at the left: stays)", ed~view~leftCol = 1
ed~wheel(-120, .true)
call check "  with Shift the other way: 4 columns", ed~view~leftCol = 5
ed~key(40, .false, .true)
call check "Ctrl+Down: the view a line down, the caret where it was", ed~view~topLine = 5 & ed~sel~caret = 1
ed~key(38, .false, .true); ed~key(38, .false, .true)
call check "Ctrl+Up twice", ed~view~topLine = 3
ed~gotoLine(50)
call check "gotoLine 50: the caret there, in sight", ed~buffer~posOf(ed~sel~caret)[1] = 50 & ed~view~topLine <= 50 & ed~view~topLine + rows > 50
-- a drag past the bottom edge scrolls and extends the selection
ed~gotoLine(1)
ed~mouseDown(ed~view~textX + 2, 2)
top = ed~view~topLine
ed~mouseMove(ed~view~textX + 2, ed~view~clientSize[2] + 5)
call check "a drag below the edge: the view scrolls, the selection grows", ed~view~topLine = top + 1 & \ed~sel~isEmpty
ed~mouseUp
-- focus: the caret drawn only with the keyboard
ed~gotoLine(1)
sf~lines~empty
ed~setFocused(.false)
call check "focus gone: the caret's line repainted without the caret", sf~lines~items = 0
ed~setFocused(.true)
call check "  focus back: the caret drawn", sf~lines~items >= 1
-- brackets
ed~setText("call f(a, (b + c))" || nl || "x = [1, 2")
ed~moveTo(7)                           -- after "call f("... at the (
ed~after
call check "matching brackets: at ( the partner )", ed~bracketPair~makeString("L", " ") == "7 18"
ed~moveTo(ed~buffer~offsetOf(2, 5)); ed~after
call check "  an unmatched [: partner 0 (drawn red)", ed~bracketPair[2] = 0
-- 2. drops
ed = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
ed~setText("alpha beta gamma")
call check "dropped text goes in at the offset, origin DROP:text", ed~dropAtOffset(7, .OodDropPayload~new("TEXT", "NEW ")) & ed~text == "alpha NEW beta gamma" & ed~buffer~originAt(7) == "DROP:text"
call check "  and is selected", ed~selectedText == "NEW "
call check "dropped file names: one to a line", ed~dropAtOffset(1, .OodDropPayload~new("FILES", .array~of("a.txt", "b.txt"))) & ed~text~left(11) == "a.txt" || nl || "b.txt"
o = .Dropped~new
call check "a dropped object: its dropText", ed~dropAtOffset(ed~buffer~length + 1, .OodDropPayload~new("OBJECT", o)) & ed~text~right(11) == "self~button"
-- the selection dragged within the editor: move, and copy with Ctrl
ed~setText("one two three")
ed~select(5, 9)                        -- "two "
xy = ed~view~pointOf(6)
ed~mouseDown(xy[1] + 2, xy[2] + 2)
call check "down in the selection: no caret move yet", ed~selectedText == "two "
end = ed~view~pointOf(14)
ed~mouseMove(end[1], end[2] + 2)
call check "  moved: a drag; the drop mark at the end", ed~draggingSelection & ed~dropMark = 14
ed~mouseUp(end[1], end[2] + 2, .false)
call check "  let go: moved, one step: 'one threetwo '", ed~text == "one threetwo " & ed~dropMark = 0
ed~key(90, .false, .true)
call check "  Ctrl+Z puts it back in one step", ed~text == "one two three"
ed~select(5, 9)
xy = ed~view~pointOf(6); ed~mouseDown(xy[1] + 2, xy[2] + 2)
st = ed~view~pointOf(1); ed~mouseMove(st[1], st[2] + 2)
ed~mouseUp(st[1], st[2] + 2, .true)
call check "  with Ctrl: copied to the start", ed~text == "two one two three"
ed~select(1, 4)
xy = ed~view~pointOf(2); ed~mouseDown(xy[1] + 2, xy[2] + 2); ed~mouseUp(xy[1] + 2, xy[2] + 2)
call check "down and up in the selection without moving: a click there", ed~sel~isEmpty & ed~sel~caret = 2
-- a dropped selection let go outside: the host's (another editor)
other = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
other~setText("")
ed~setText("cut me")
ed~select(1, 4)
xy = ed~view~pointOf(2); ed~mouseDown(xy[1] + 2, xy[2] + 2); ed~mouseMove(xy[1] + 40, xy[2] + 2)
p = ed~selectionPayload
call check "dropped on another editor: in there as DROP:text", other~dropAtOffset(1, p) & other~text == "cut" & other~buffer~originAt(1) == "DROP:text"
ed~endDragOutside(.true)
call check "  moved: out of the first", ed~text == " me"
-- handlers are pluggable; read only refuses
ed~addDropHandler(.Shouting~new)
call check "a host's handler, asked first", ed~dropAtOffset(1, .OodDropPayload~new("TEXT", "hi")) & ed~text~left(2) == "HI"
ed~readOnly = .true
call check "read only: nothing is dropped", \ed~dropAtOffset(1, .OodDropPayload~new("TEXT", "x")) & \ed~dragOver(5, 5, .OodDropPayload~new("TEXT", "x"))
-- ooRexx: a .cls dropped becomes a ::requires
rx = .OodEditor~new(.StandInSurface~new, .StandInProxy~new)
call oodUseRexx rx
rx~setText("say 'hi'" || nl || '::requires "a.cls"' || nl || "::class X")
call check "ooRexx: a dropped .cls: ::requires after the last one", rx~dropAtOffset(1, .OodDropPayload~new("FILES", .array~of("/tmp/lib/Gadgets.cls"))) & rx~buffer~line(3) == '::requires "Gadgets.cls"'
call check "  the same again: not twice", \rx~dropAtOffset(1, .OodDropPayload~new("FILES", .array~of("Gadgets.cls"))) & rx~text~countStr("Gadgets") = 1
call check "  a .txt: the file-name handler", rx~dropAtOffset(1, .OodDropPayload~new("FILES", .array~of("notes.txt"))) & rx~text~left(9) == "notes.txt"

say "t15_scroll_drop:" checks - fails "of" checks "checks passed"
return fails <> 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::requires "OodRichEdit.cls"
::requires "OodEditRexx.cls"
::requires "OodTestStandIns.cls"

::class StandInBar
::attribute max
::attribute pos
::method init
  expose max pos
  max = -1; pos = -1
::method setRange
  expose max
  use arg min, max
::method setPos
  expose pos
  use arg pos

::class Dropped
::method dropText
  return "self~button"

::class Shouting subclass OodDropHandler
::method accepts
  use arg editor, payload, offset
  return payload~kind == "TEXT"
::method drop
  use arg editor, payload, offset
  editor~edit(offset, offset, payload~data~upper, "DROP:shouting")
  return .true
