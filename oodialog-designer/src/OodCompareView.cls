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

/* OodCompareView.cls -- a comparison in editors: two OodEditors side by side,
   their lines aligned and both to be edited (OodComparePair); and a merge of
   three texts, with the result in an editor (OodMergeView).  No ooDialog
   here: OodCompareDlg.cls has the windows.
   Design: docs/COMPARE.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* The two editors show the same rows: a line that the other side has not is
   an empty row there.  The comparison is made again when either text has
   changed, at the first question about its rows. */
::class OodComparePair public
::attribute left get                     -- OodEditor objects
::attribute right get
::attribute options get
::attribute current get                  -- which difference is the current one; 0: none
::attribute onlyDifferences get
::attribute around                       -- how many lines round a difference are shown with onlyDifferences
::attribute names                        -- the two texts' file names (they say how to read them as code)
::attribute listener                     -- told pairNote(pair, what): TEXT, CURRENT; or .nil
::method init
  expose left right options stale current onlyDifferences around listener syncing names
  names = .array~of("", "")
  use strict arg left, right, options = (.OodCompareOptions~new)
  stale = .true; current = 0; onlyDifferences = .false; around = 2; listener = .nil; syncing = .false
  left~rowMap = .OodPairRows~new(self, 1);  right~rowMap = .OodPairRows~new(self, 2)
  left~decor = .OodPairDecor~new(self, 1);  right~decor = .OodPairDecor~new(self, 2)
  left~listener = self; right~listener = self
  left~buffer~addListener(self); right~buffer~addListener(self)
::method bufferLoaded                     -- (the buffers tell) another text: another comparison, when it is asked for
  expose stale
  stale = .true
::method bufferChanged
  expose stale
  stale = .true
::method "OPTIONS="
  expose options
  use strict arg new
  why = new~check
  if why \== "" then raise syntax 93.900 array(why)
  options = new
  self~again
::method "ONLYDIFFERENCES="
  expose onlyDifferences
  use strict arg onlyDifferences
  self~again
::method again                           -- compared and painted again
  expose stale left right
  stale = .true
  do ed over .array~of(left, right)
    ed~invalidateAll; ed~view~clampTop; ed~after(.false)
  end
::method comparison                      -- the OodCompare of the texts as they are now
  expose stale cmp left right options
  if stale then self~compareNow
  return cmp
::method compareNow private
  expose names stale cmp left right options rows rowOf shown onlyDifferences around current blockRow otherLine
  stale = .false
  t = textOf(left); n = names[1]
  if oodSourceKind(n) == "text" then n = names[2]   -- (either name may say it)
  cmp = .OodCompare~new(t, textOf(right), options~forFile(n, t))
  all = cmp~rows
  keep = .nil
  if onlyDifferences then do
    keep = .array~new(all~items)
    do i = 1 to all~items
      if cmp~blocks[all[i][3]]~differs then do k = max(1, i - around) to min(all~items, i + around); keep[k] = .true; end
    end
  end
  rows = .array~new; rowOf = .array~of(.array~new, .array~new); otherLine = .array~of(.array~new, .array~new)
  blockRow = .array~new
  do i = 1 to all~items
    r = all[i]
    show = .true
    if keep \== .nil then show = keep~hasIndex(i)
    if show then rows~append(r)
    at = max(1, rows~items)
    do s = 1 to 2
      if r[s] > 0 then do; rowOf[s][r[s]] = at; otherLine[s][r[s]] = r[3 - s]; end
    end
    if \blockRow~hasIndex(r[3]) then blockRow[r[3]] = at
  end
  -- the empty line after a last line end is no line of the comparison: a row
  -- of its own, so that the caret can go there
  l = left~buffer~lineCount; r = right~buffer~lineCount
  xl = 0; xr = 0
  if l > cmp~left~items then xl = l
  if r > cmp~right~items then xr = r
  if xl > 0 | xr > 0 then do
    rows~append(.array~of(xl, xr, 0))
    if xl > 0 then do; rowOf[1][xl] = rows~items; otherLine[1][xl] = xr; end
    if xr > 0 then do; rowOf[2][xr] = rows~items; otherLine[2][xr] = xl; end
  end
  if current > cmp~differences~items then current = cmp~differences~items
  self~sideTables
::method sideTables private               -- line -> block, for each side
  expose cmp blockOf
  blockOf = .array~of(.array~new, .array~new)
  do n = 1 to cmp~blocks~items
    b = cmp~blocks[n]
    do i = b~l1 to b~l1 + b~ln - 1; blockOf[1][i] = n; end
    do i = b~r1 to b~r1 + b~rn - 1; blockOf[2][i] = n; end
  end
-- the rows, for the editors' views
::method rowCount
  expose rows
  self~comparison
  return rows~items
::method lineAt
  expose rows
  use strict arg side, row
  self~comparison
  if row < 1 | row > rows~items then return 0
  return rows[row][side]
::method rowOf
  expose rowOf rows
  use strict arg side, line
  self~comparison
  r = rowOf[side][line]
  if r == .nil then return max(1, rows~items)
  return r
-- the colours
::method blockAt                          -- the block of a side's line, or .nil
  expose cmp blockOf
  use strict arg side, line
  self~comparison
  n = blockOf[side][line]
  if n == .nil then return .nil
  return cmp~blocks[n]
::method isCurrent
  expose current
  use strict arg b
  if current = 0 then return .false
  return self~comparison~differences[current] == b
::method blockOfRow                       -- the block a row belongs to, or .nil
  expose rows cmp
  use strict arg row
  self~comparison
  if row < 1 | row > rows~items then return .nil
  if rows[row][3] = 0 then return .nil
  return cmp~blocks[rows[row][3]]
::method partsOf                          -- the parts of a line that differ from the line it stands against
  expose cmp otherLine
  use strict arg side, line
  b = self~blockAt(side, line)
  if b == .nil then return .array~new
  if cmp~asCode then do
    if b~kind == "PASSED" then return .array~new
    if cmp~onlyHere(side, line) then return .array~new   -- (the whole line is coloured)
    return cmp~codeParts(side, line)
  end
  if b~kind \== "CHANGED" then return .array~new
  o = otherLine[side][line]
  if o == .nil then return .array~new
  if o = 0 then return .array~new
  if side = 1 then return cmp~inLine(line, o)[1]
  return cmp~inLine(o, line)[2]
::method alone                            -- a line that stands against an empty row
  expose otherLine cmp
  use strict arg side, line
  self~comparison
  if cmp~asCode then return cmp~onlyHere(side, line)
  o = otherLine[side][line]
  if o == .nil then return .false
  return o = 0
-- moving
::method count
  return self~comparison~differences~items
::method goto                             -- a difference by number: in sight on both sides, the caret at it
  expose current left right blockRow cmp listener
  use strict arg n
  d = self~comparison~differences
  if d~items = 0 then do; current = 0; return .false; end
  current = max(1, min(n, d~items))
  b = d[current]
  row = blockRow[cmp~blocks~index(b)]
  do side = 1 to 2
    ed = left; at = b~l1
    if side = 2 then do; ed = right; at = b~r1; end
    ed~moveTo(ed~buffer~offsetOf(min(at, ed~buffer~lineCount), 1))
    ed~view~scrollBy(max(1, row - ed~view~rows % 3) - ed~view~topRow, 0)
    ed~invalidateAll; ed~holdView; ed~after
  end
  if listener \== .nil then listener~pairNote(self, "CURRENT")
  return .true
::method next
  expose current
  if current >= self~count then return .false
  return self~goto(current + 1)
::method previous
  expose current
  if current <= 1 then return .false
  return self~goto(current - 1)
::method gotoRow                          -- the difference at a row, or the next after it (a click on the map)
  expose blockRow cmp
  use strict arg row
  d = self~comparison~differences
  do i = 1 to d~items
    b = d[i]
    if blockRow[cmp~blocks~index(b)] + max(b~ln, b~rn) > row then return self~goto(i)
  end
  return self~goto(d~items)
-- merging
::method copyToRight                      -- the current difference: the right gets what the left has
  return self~copy(1)
::method copyToLeft
  return self~copy(2)
::method copy private
  expose current
  use strict arg from
  if current = 0 then if \self~goto(1) then return .false
  if \self~copyBlock(self~comparison~differences[current], from) then return .false
  at = current
  self~settle(from)
  if self~count > 0 then self~goto(at)
  return .true
::method copyBlock private
  expose left right cmp
  use strict arg b, from
  if from = 1 then do; to = right; lines = cmp~left~section(b~l1, b~ln); at = b~r1; n = b~rn; end
  else do; to = left; lines = cmp~right~section(b~r1, b~rn); at = b~l1; n = b~ln; end
  if to~readOnly then return .false
  to~spliceLines(at, n, lines)
  return .true
::method copyAllToRight                   -- every difference, one undo step
  return self~copyAll(1)
::method copyAllToLeft
  return self~copyAll(2)
::method copyAll private
  expose left right stale current
  use strict arg from
  to = right; if from = 2 then to = left
  d = self~comparison~differences
  if d~items = 0 | to~readOnly then return 0
  to~undoStack~openGroup(to~sel)
  do i = d~items to 1 by -1                -- (from the end: the blocks before keep their lines)
    self~copyBlock(d[i], from)
  end
  to~undoStack~closeGroup
  current = 0
  self~settle(from)
  return d~items
::method settle private                    -- the side that changed, painted, its listeners told
  expose left right
  use strict arg from
  to = right; if from = 2 then to = left
  to~moveTo(min(to~sel~caret, to~buffer~length + 1))
  to~invalidateAll; to~after
-- what the editors tell
::method editorNote
  expose left right syncing listener
  use strict arg ed, what
  other = right; if ed == right then other = left
  select
    when what == "TEXT" then do           -- (stale already: the buffer told)
      ed~invalidateAll; ed~view~clampTop; ed~holdView; ed~after(.false)   -- the rows are others now, on both sides
      other~invalidateAll; other~view~clampTop; other~holdView; other~after(.false)
      if listener \== .nil then listener~pairNote(self, "TEXT")
    end
    when what == "SCROLL" then do
      if syncing then return
      syncing = .true
      other~view~scrollBy(ed~view~topRow - other~view~topRow, ed~view~leftCol - other~view~leftCol)
      other~view~syncBars
      syncing = .false
    end
    otherwise nop
  end
/* mapMarks: for a map beside the texts: .array~of(row, rows, kind) of each
   difference, in rows of rowCount. */
::method mapMarks
  expose cmp blockRow
  out = .array~new
  do b over self~comparison~differences
    out~append(.array~of(blockRow[cmp~blocks~index(b)], max(b~ln, b~rn), b~kind))
  end
  return out

::class OodPairRows                       -- one side's row map
::method init
  expose pair side
  use strict arg pair, side
::method rowCount
  expose pair
  return pair~rowCount
::method lineAt
  expose pair side
  use strict arg row
  return pair~lineAt(side, row)
::method rowOf
  expose pair side
  use strict arg line
  return pair~rowOf(side, line)

::class OodPairDecor public                    -- one side's colours (COLORREF: red + 256 * green + 65536 * blue)
::constant changed 13431551               -- (255, 242, 204)
::constant gone 14737663                  -- (255, 224, 224): only on the left
::constant come 14611677                  -- (221, 244, 222): only on the right
::constant passed 16316664                -- (248, 248, 248)
::constant part 5095679                   -- (255, 192, 77): the part of a line that differs
::constant gap 15132390                   -- (230, 230, 230)
::constant currentGap 14207180            -- (204, 200, 216)
::method init
  expose pair side
  use strict arg pair, side
::method lineColour
  expose pair side
  use strict arg line
  b = pair~blockAt(side, line)
  if b == .nil then return .nil
  select case b~kind
    when "SAME" then return .nil
    when "PASSED" then return self~passed
    when "CHANGED" then do                 -- a line there with nothing against it: added, or gone
      if \pair~alone(side, line) then return self~changed
      if side = 1 then return self~gone
      return self~come
    end
    when "LEFT" then return self~gone
    otherwise return self~come
  end
::method parts
  expose pair side
  use strict arg line
  out = .array~new
  do p over pair~partsOf(side, line); out~append(.array~of(p[1], p[2], self~part)); end
  return out
::method gapColour
  expose pair
  use strict arg row
  b = pair~blockOfRow(row)
  if b \== .nil then if b~differs then if pair~isCurrent(b) then return self~currentGap
  return self~gap

::routine textOf                          -- an editor's text, as the comparison reads it
  use strict arg ed
  return ed~text

/* A merge of three texts.  The result is an ordinary text in an editor; each
   change has its place in it, kept while the person edits, so that a choice
   replaces that place and nothing else. */
::class OodMergeView public
::attribute merge get
::attribute outcome get                   -- an OodEditor: the merged text
::attribute changes get                   -- the regions that are not the same in all three
::attribute current get
::attribute listener
::attribute mineName
::attribute theirsName
::method init
  expose merge outcome changes places current listener mineName theirsName
  use strict arg merge, outcome, mineName = "mine", theirsName = "theirs"
  listener = .nil; current = 0
  changes = merge~changes
  outcome~setText(merge~text(mineName, theirsName))
  places = .array~new
  at = 1
  do r over merge~regions
    n = self~linesOf(r)~items
    if r~kind \== "SAME" then places~append(.array~of(at, n))
    at += n
  end
  outcome~buffer~addListener(self)
  outcome~decor = self
::method linesOf private                  -- as they stand in the result: a conflict not decided with its marks
  expose mineName theirsName
  use strict arg r
  l = r~lines
  if l \== .nil then return l
  return .array~of("<<<<<<<" mineName)~~appendAll(r~mine)~~append("=======")~~appendAll(r~theirs)~~append(">>>>>>>" theirsName)
::method bufferLoaded
::method bufferChanged                    -- the places move with the text
  expose places busy changes
  use arg buf, change, first, removed, added
  if var("BUSY") then if busy == .true then return
  d = added - removed
  if d = 0 then return
  do i = 1 to places~items
    p = places[i]
    if first = p[1] & removed = 0 & p[2] > 0 then do   -- a line written above it, from the start of its first line
      if buf~line(first + added) == self~linesOf(changes[i])[1] then do; p[1] = p[1] + added; iterate; end
    end
    last = p[1] + p[2] - 1
    if last < first then iterate          -- before it
    if p[1] > first | (p[1] = first & p[2] = 0) then do   -- after it (or cut by it: what is left)
      if p[1] > first + removed | removed = 0 then p[1] = p[1] + d
      else do
        lost = first + removed - p[1]
        p[1] = first + added
        p[2] = max(0, p[2] - lost)
      end
    end
    else p[2] = max(0, p[2] + d)           -- in it
  end
::method undecided
  expose merge
  return merge~conflicts~items
::method goto
  expose changes current places outcome listener
  use strict arg n
  if changes~items = 0 then return .false
  current = max(1, min(n, changes~items))
  b = outcome~buffer
  outcome~moveTo(b~offsetOf(min(places[current][1], b~lineCount), 1))
  outcome~view~scrollBy(max(1, places[current][1] - outcome~view~rows % 3) - outcome~view~topRow, 0)
  outcome~invalidateAll; outcome~holdView; outcome~after
  if listener \== .nil then listener~pairNote(self, "CURRENT")
  return .true
::method next
  expose current changes
  if current >= changes~items then return .false
  return self~goto(current + 1)
::method previous
  expose current
  if current <= 1 then return .false
  return self~goto(current - 1)
::method nextConflict                     -- the next one not decided, round the end
  expose current changes
  n = changes~items
  do i = 1 to n
    k = (current + i - 1) // n + 1
    if changes[k]~take == "" then return self~goto(k)
  end
  return .false
::method take                             -- MINE, THEIRS, BASE, MINE+THEIRS, THEIRS+MINE for the current change
  expose changes current places outcome busy listener
  use strict arg what
  if current = 0 then return .false
  r = changes[current]; p = places[current]
  r~take = what
  l = r~lines
  busy = .true
  outcome~spliceLines(p[1], p[2], l)
  busy = .false
  d = l~items - p[2]
  p[2] = l~items
  do i = current + 1 to places~items; places[i][1] = places[i][1] + d; end
  outcome~invalidateAll; outcome~after
  if listener \== .nil then listener~pairNote(self, "TEXT")
  return .true
::method marksLeft                        -- conflict marks still in the text
  expose outcome
  n = 0
  do l over outcome~buffer~lines; if l~startsWith("<<<<<<< ") then n += 1; end
  return n
-- the result's colours
::method lineColour
  expose places changes current
  use strict arg line
  do i = 1 to places~items
    if line < places[i][1] | line >= places[i][1] + places[i][2] then iterate
    k = changes[i]
    select
      when k~take == "" then c = 14737663                      -- not decided: red
      when k~kind == "CONFLICT" then c = 13431551              -- decided by the person: yellow
      when k~take == "THEIRS" then c = 14611677                -- green
      otherwise c = 16773336                                   -- (216, 240, 255): mine, blue
    end
    return c
  end
  return .nil
::method parts
  return .array~new
::method gapColour
  return 16777215

::requires "OodCompare.cls"
::requires "OodRichEdit.cls"
