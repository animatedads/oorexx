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

/* OodEditModel.cls -- the text model of OodRichEdit: lines, positions,
   changes, undo and redo, and the provenance of every span of text.
   No ooDialog here: it runs, and is tested, without a dialog.
   Design: docs/RICHEDIT.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   Positions: (line, column), both from 1; column n is before the n-th
   character, so a line of k characters has columns 1 to k + 1.
   Offsets: from 1, over the text with "0a"x between lines; offset n is
   before the n-th character.                                                 */

/* An OodTextChange: what one edit did.  at: the offset where it happened;
   removed: the text taken out; inserted: the text put in; origin: who did it
   (USER, PASTE, ASSIST:<provider>, PROGRAM). */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodTextChange public
::attribute at
::attribute removed
::attribute inserted
::attribute origin
::method init
  expose at removed inserted origin
  use strict arg at, removed, inserted, origin = "USER"
::method inverse                       -- the change that undoes this one
  expose at removed inserted origin
  return .OodTextChange~new(at, inserted, removed, origin)
::method string
  expose at removed inserted origin
  return "change at" at "-" removed~length "+" inserted~length "("origin")"

/* OodTextBuffer: the text.  Nothing else changes it: every change goes
   through replace, which tells the listeners and keeps the provenance. */
::class OodTextBuffer public
::constant module_version "0.1.0"
::attribute lines get                  -- an Array of strings, no line ends
::attribute spans get                  -- provenance: an Array of [start, length, origin], in order, covering the text
::method init
  expose lines listeners spans starts
  use strict arg text = ""
  lines = .array~new
  listeners = .array~new
  spans = .array~new
  starts = .nil
  self~load(text)
-- load: the whole text, replaced, with no undo and one origin
::method load
  expose lines spans starts
  use strict arg text, origin = "PROGRAM"
  text = text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  lines = text~makeArray("0a"x)
  if text == "" | text~right(1) == "0a"x then lines~append("")
  spans = .array~new
  if text \== "" then spans~append(.array~of(1, text~length, origin))
  starts = .nil
  self~forgetMaxLen
  do l over self~listenersCopy
    l~bufferLoaded(self)
  end
::method isLarge                       -- (v0.106) OodLargeBuffer says .true: no one asks it for the whole text
  return .false
::method listenersCopy private
  expose listeners
  return listeners~copy
::method addListener
  expose listeners
  use strict arg l
  listeners~append(l)
::method removeListener
  expose listeners
  use strict arg l
  listeners~removeItem(l)
::method forgetMaxLen private
  expose maxLen
  maxLen = .nil
::method lineCount
  expose lines
  return lines~items
::method line
  expose lines
  use strict arg n
  if n < 1 | n > lines~items then return ""
  return lines[n]
::method text
  expose lines
  return lines~makeString("L", "0a"x)
::method maxLineLength                 -- the longest line's length (for the horizontal scroll bar)
  expose lines maxLen
  if var("MAXLEN") then if maxLen \== .nil then return maxLen
  maxLen = 0
  do l over lines
    maxLen = max(maxLen, l~length)
  end
  return maxLen
::method length                        -- characters, line ends counted
  expose lines
  k = lines~items
  return self~lineStarts[k] + lines[k]~length - 1   -- (the starts are kept until the text changes)
::method lineStarts private            -- the offset of each line's first column, made when needed
  expose lines starts
  if starts \== .nil then return starts
  starts = .array~new(lines~items)
  o = 1
  do i = 1 to lines~items
    starts[i] = o
    o += lines[i]~length + 1
  end
  return starts
::method offsetOf                      -- (line, col) -> offset; clipped into the text
  use strict arg line, col
  line = max(1, min(line, self~lineCount))
  col = max(1, min(col, self~line(line)~length + 1))
  return self~lineStarts[line] + col - 1
::method posOf                         -- offset -> .array~of(line, col); clipped into the text
  use strict arg offset
  st = self~lineStarts
  offset = max(1, min(offset, self~length + 1))
  lo = 1; hi = st~items                -- the last line starting at or before offset
  do while lo < hi
    mid = (lo + hi + 1) % 2
    if st[mid] <= offset then lo = mid
    else hi = mid - 1
  end
  return .array~of(lo, offset - st[lo] + 1)
::method cellOf                          -- offset -> .array~of(line, cell) (OodCells.cls)
  use strict arg o
  p = self~posOf(o); t = self~line(p[1])
  return .array~of(p[1], oodCell(t, p[2]))
::method atCell                          -- (line, cell) -> offset
  use strict arg line, cell
  line = max(1, min(line, self~lineCount))
  return self~offsetOf(line, oodColAt(self~line(line), max(1, cell)))
::method charStart                       -- offset, or the begin of the character that it is inside of
  use strict arg o
  if o <= 1 | o > self~length then return o
  if self~substr(o, o + 1)~verify(xrange("80"x, "bf"x)) > 0 then return o
  p = self~posOf(o)
  return o - p[2] + oodCharStart(self~line(p[1]), p[2])
::method charNext                        -- where the next character begins; a line end is one
  use strict arg o
  c = self~substr(o, o + 1); if c << "80"x then return o + 1
  p = self~posOf(o); l = self~line(p[1]); i = oodCharStart(l, p[2])
  return o - p[2] + oodCharNext(l, i)
::method substr                        -- the text from offset a (included) to b (not included)
  use strict arg a, b
  if b <= a then return ""
  return self~text~substr(a, b - a)
/* replace: the one way to change the text.  Answers the OodTextChange. */
::method replace
  expose lines starts
  use strict arg a, b, newText, origin = "USER"
  newText = newText~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  n = self~length
  a = max(1, min(a, n + 1)); b = max(a, min(b, n + 1))
  old = self~substr(a, b)
  if old == newText then return .nil
  pa = self~posOf(a); pb = self~posOf(b)
  head = lines[pa[1]]~left(pa[2] - 1)
  tail = lines[pb[1]]~substr(pb[2])
  middle = (head || newText || tail)~makeArray("0a"x)
  if (head || newText || tail) == "" | (head || newText || tail)~right(1) == "0a"x then middle~append("")
  do (pb[1] - pa[1] + 1)
    lines~delete(pa[1])
  end
  after = pa[1] - 1                    -- insert after this index; .nil: at the front
  if after = 0 then after = .nil
  do i = middle~items to 1 by -1
    lines~insert(middle[i], after)
  end
  starts = .nil
  self~forgetMaxLen
  change = .OodTextChange~new(a, old, newText, origin)
  self~provenanceAfter(change)
  do l over self~listenersCopy
    l~bufferChanged(self, change, pa[1], pb[1] - pa[1], middle~items - 1)
  end
  return change
::method apply                         -- an OodTextChange, applied as it stands (undo, redo)
  use strict arg change
  return self~replace(change~at, change~at + change~removed~length, change~inserted, change~origin)

/* Provenance: spans of [start, length, origin] cover the text in order;
   neighbours of one origin are merged.  A change cuts its removed range out
   and puts its inserted text in as a span of its own origin. */
::method provenanceAfter private
  expose spans
  use strict arg change
  a = change~at; dl = change~removed~length; il = change~inserted~length
  out = .array~new
  do s over spans
    s0 = s[1]; s1 = s[1] + s[2]         -- [s0, s1)
    if s1 <= a then do; out~append(s); iterate; end
    if s0 >= a + dl then do; out~append(.array~of(s0 - dl + il, s[2], s[3])); iterate; end
    if s0 < a then out~append(.array~of(s0, a - s0, s[3]))
    if s1 > a + dl then out~append(.array~of(a + il, s1 - (a + dl), s[3]))
  end
  if il > 0 then out~append(.array~of(a, il, change~origin))
  out = out~sortWith(.OodSpanComparator~new)
  merged = .array~new
  do s over out
    if s[2] <= 0 then iterate
    if merged~items > 0 then do
      p = merged[merged~items]
      if p[3] == s[3] & p[1] + p[2] == s[1] then do
        p[2] = p[2] + s[2]
        iterate
      end
    end
    merged~append(.array~of(s[1], s[2], s[3]))
  end
  spans = merged
::method originAt                      -- who wrote the character at offset n
  expose spans
  use strict arg n
  do s over spans
    if n >= s[1] & n < s[1] + s[2] then return s[3]
  end
  return ""
::method originsIn                     -- the origins of the characters from a to b, blank-separated, each once
  expose spans
  use strict arg a, b
  out = ""
  do s over spans
    if s[1] < b & s[1] + s[2] > a then if out~wordPos(s[3]) = 0 then out = (out s[3])~strip
  end
  return out

::class OodSpanComparator
::method compare
  use strict arg x, y
  return sign(x[1] - y[1])

/* OodSelection: an anchor and a caret, offsets.  Empty when they are equal.
   goalCol: the column up and down keep aiming at. */
::class OodSelection public
::attribute anchor
::attribute caret
::attribute goalCol
::method init
  expose anchor caret goalCol
  use strict arg anchor = 1, caret = (anchor)
  goalCol = 0
::method start
  expose anchor caret
  return min(anchor, caret)
::method end
  expose anchor caret
  return max(anchor, caret)
::method isEmpty
  expose anchor caret
  return anchor = caret
::method set
  expose anchor caret
  use strict arg anchor, caret = (anchor)
::method copy
  expose anchor caret goalCol
  s = .OodSelection~new(anchor, caret)
  s~goalCol = goalCol
  return s
::method string
  expose anchor caret
  return anchor"-"caret

/* OodUndoStack: steps of changes, each with the selection before and after.
   A step stays open while typing goes on: same origin, one line, no line end,
   and not just after a word ended with a space.  Anything else closes it. */
::class OodUndoStack public
::method init
  expose done undone open grouping depth
  done = .array~new; undone = .array~new; open = .false; grouping = .false; depth = 0
-- a group: every change recorded until closeGroup is one step (Replace All, a drag's move)
::method openGroup
  expose done undone open grouping depth
  use strict arg before
  if grouping then do; depth += 1; return; end   -- a group in a group (a macro's Replace All) is part of it
  step = .directory~new
  step["CHANGES"] = .array~new
  step["BEFORE"] = before~copy
  step["AFTER"] = before~copy
  done~append(step)
  undone = .array~new
  grouping = .true; open = .false
::method closeGroup
  expose done grouping depth
  if depth > 0 then do; depth -= 1; return; end
  grouping = .false
  if done~items > 0 then if done[done~items]["CHANGES"]~items = 0 then done~delete(done~items)
::method record                        -- a change, and the selections around it
  expose done undone open grouping
  use strict arg change, before, after, typing = .false
  if change == .nil then return
  undone = .array~new
  if grouping == .true then do
    step = done[done~items]
    step["CHANGES"]~append(change)
    step["AFTER"] = after~copy
    return
  end
  if typing & open & done~items > 0 then do
    step = done[done~items]
    last = step["CHANGES"][step["CHANGES"]~items]
    joins = last~origin == change~origin & change~inserted~pos("0a"x) = 0 & -
            \(last~inserted~right(1) == " " & change~inserted \== " ")
    if joins then do
      step["CHANGES"]~append(change)
      step["AFTER"] = after~copy
      return
    end
  end
  step = .directory~new
  step["CHANGES"] = .array~of(change)
  step["BEFORE"] = before~copy
  step["AFTER"] = after~copy
  done~append(step)
  open = typing
::method close                         -- the next change starts a new step
  expose open
  open = .false
::method canUndo
  expose done
  return done~items > 0
::method canRedo
  expose undone
  return undone~items > 0
::method undo                          -- applies the inverse to buf; answers the selection to restore, or .nil
  expose done undone open
  use strict arg buf
  open = .false
  if done~items = 0 then return .nil
  step = done[done~items]; done~delete(done~items)
  ch = step["CHANGES"]
  do i = ch~items to 1 by -1
    buf~apply(ch[i]~inverse)
  end
  undone~append(step)
  return step["BEFORE"]~copy
::method redo
  expose done undone open
  use strict arg buf
  open = .false
  if undone~items = 0 then return .nil
  step = undone[undone~items]; undone~delete(undone~items)
  do c over step["CHANGES"]
    buf~apply(c)
  end
  done~append(step)
  return step["AFTER"]~copy

::requires "OodCells.cls"
