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

/* OodTableMerge.cls -- (v0.108) what differs in two tables, taken over from one to the other.
     m = .OodTableMerge~new(text1, text2)
     m~comparison                           -- an OodTableCompare of the two as they are now
     m~take(items, 2)                       -- made on side 2 as it is on side 1 (1: the other way); how many
        items: OodTableRow              the whole row: its cells, or the row itself put in or taken out
               .array~of(row, number)   one cell of a CHANGED row
               "a column's name"        a column that only one side has
     m~text(2);  m~isChanged(2);  m~undo
   Only what is taken is written anew: every other row, and every other cell of a row, keeps its
   bytes -- quotes, blanks, line ends, empty lines, a byte order mark.
   m~refuses: "" or why this cannot be promised for a text, which then stays as it is.
   Design: docs/COMPARE.md ("Tables").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::class OodTableText public               -- a table's text in pieces that, put together, are the text again
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::attribute table get                     -- OodTable
::attribute refuses get
::method init
  expose table mark eol head rows tail ended refuses
  use strict arg text, delimiter = ""
  table = .OodTable~new(text, delimiter)
  mark = ""; if text~left(3) == "EFBBBF"x then do; mark = text~left(3); text = text~substr(4); end
  eol = "0a"x; if text~pos("0d0a"x) > 0 then eol = "0d0a"x
  else if text~pos("0a"x) = 0 & text~pos("0d"x) > 0 then eol = "0d"x
  cut = eol~right(1)
  ended = text~right(1) == cut
  lines = text~makeArray(cut); n = lines~items
  rows = .array~new; before = ""; i = 1
  do while i <= n                         -- a row: .array~of(empty lines before it, itself, its line end)
    l = lines[i]; i += 1
    if l~strip("T", "0d"x) == "" then do; before = before || l || cut; iterate; end
    if l~pos('"') > 0 then do while l~countStr('"') // 2 = 1 & i <= n; l = l || cut || lines[i]; i += 1; end
    e = cut; if cut == "0a"x & l~right(1) == "0d"x then do; l = l~left(l~length - 1); e = "0d0a"x; end
    rows~append(.array~of(before, l, e)); before = ""
  end
  if \ended & rows~items > 0 then if before == "" then rows[rows~items][3] = ""
  tail = before; if \ended & tail \== "" then tail = tail~left(tail~length - 1)
  refuses = ""
  if table~names~items = 0 then do; head = .nil; if text \== "" then refuses = .OodUi~text("tb.noText"); end
  else do; head = rows[1]; rows~delete(1); end
  if refuses == "" then if rows~items \= table~rows~items then refuses = .OodUi~text("tb.noText")
  if refuses == "" & cut == "0a"x then if text~countStr("0d"x) \= text~countStr("0d0a"x) then refuses = .OodUi~text("tb.noText")   -- (a CR alone: two kinds of lines)
  if refuses == "" then if text~pos('"') > 0 then do i = 1 to rows~items   -- what is quoted is read again, and has to say the same
    if rows[i][2]~pos('"') = 0 then iterate
    c = self~cells(i); r = table~rows[i]
    do k = 1 to r~items
      v = ""; if k <= c~items then v = plain(c[k])
      if v \== r[k] then do; refuses = .OodUi~text("tb.noText"); leave i; end
    end
  end
::method text
  expose mark eol head rows tail ended
  out = .mutableBuffer~new(mark, 65536); all = .array~new
  if head \== .nil then all~append(head)
  all~appendAll(rows); n = all~items
  do i = 1 to n
    r = all[i]; e = r[3]
    if e == "" & (i < n | ended) then e = eol
    if i = n & \ended & tail == "" then e = ""
    out~append(r[1], r[2], e)
  end
  return out~append(tail)~string
::method cells                            -- row 0: the names; as they are written
  expose table head rows
  use strict arg i
  if i = 0 then t = head[2]; else t = rows[i][2]
  d = table~delimiter
  if t~pos('"') = 0 then do; c = t~makeArray(d); if t~right(1) == d then c~append(""); return c; end
  c = .array~new; at = 1; n = t~length
  do while at <= n + 1
    from = at
    if t~substr(at, 1) == '"' then do
      at += 1
      do forever
        q = t~pos('"', at)
        if q = 0 then do; at = n + 1; leave; end
        if t~substr(q + 1, 1) \== '"' then do; at = q + 1; leave; end
        at = q + 2
      end
    end
    q = t~pos(d, at); if q = 0 then q = n + 1
    c~append(t~substr(from, q - from)); at = q + 1
    if q > n then leave
  end
  return c
::method putCells
  expose table head rows
  use strict arg i, c
  t = c~makeString("L", table~delimiter)
  if t == "" then t = '""'                -- (an empty line would be no row)
  if i = 0 then head[2] = t; else rows[i][2] = t
::method written                          -- a value as a cell: quoted where it must be, or where the one there is
  expose table eol
  use strict arg value, was = ""
  if was~left(1) == '"' | value~pos('"') > 0 | value~pos(table~delimiter) > 0 | value~pos("0a"x) > 0 then
    return '"'value~changeStr('"', '""')~changeStr("0a"x, eol)'"'
  return value
::method setCell
  use strict arg i, k, value
  c = self~cells(i)
  do while c~items < k; c~append(""); end
  c[k] = self~written(value, c[k]); self~putCells(i, c)
::method dropColumn
  expose table rows
  use strict arg k
  do i = 0 to rows~items
    c = self~cells(i); if c~items < k then iterate
    c~delete(k); self~putCells(i, c)
  end
::method arrange                          -- gone: set of rows; new: .array~of(after which row, cells) in order
  expose rows eol
  use strict arg gone, new
  behind = .directory~new
  do x over new
    if \behind~hasIndex(x[1]) then behind[x[1]] = .array~new
    behind[x[1]]~append(x[2])
  end
  out = .array~new
  do i = 0 to rows~items
    if i > 0 then if \gone~hasIndex(i) then out~append(rows[i])
    if \behind~hasIndex(i) then iterate
    do c over behind[i]
      t = c~makeString("L", self~table~delimiter); if t == "" then t = '""'
      out~append(.array~of("", t, eol))
    end
  end
  rows = out

::routine plain                           -- what a written cell says, as OodTable reads it
  use strict arg c
  if c~left(1) == '"' then do
    at = 2; v = ""
    do forever
      q = c~pos('"', at)
      if q = 0 then do; v ||= c~substr(at); leave; end
      v ||= c~substr(at, q - at)
      if c~substr(q + 1, 1) \== '"' then do; v ||= c~substr(q + 1); leave; end
      v ||= '"'; at = q + 2
    end
  end
  else v = c
  return v~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)

::class OodTableMerge public
::attribute comparison get
::attribute refuses get
::method init
  expose texts first steps options refuses
  use strict arg a, b, options = (.OodTableOptions~new)
  texts = .array~of(a, b); first = texts~copy; steps = .array~new; refuses = ""
  self~compareAgain
::attribute options get
::method "options="
  expose options
  use strict arg options
  self~compareAgain
::method compareAgain private
  expose texts sides read comparison options refuses
  if \var("READ") then do; read = .array~new; sides = .array~new; end
  do i = 1 to 2                           -- (only a text that is another one is read anew)
    if read~hasIndex(i) then if read[i] == texts[i] then iterate
    d = ""; if sides~hasIndex(i) then d = sides[i]~table~delimiter   -- (guessed once: it does not change with what is taken over)
    sides[i] = .OodTableText~new(texts[i], d); read[i] = texts[i]
  end
  refuses = sides[1]~refuses; if refuses == "" then refuses = sides[2]~refuses
  comparison = .OodTableCompare~new(sides[1]~table, sides[2]~table, options)
::method text
  expose texts
  use strict arg side
  return texts[side]
::method isChanged
  expose texts first
  use strict arg side
  return texts[side] \== first[side]
::method saved                            -- side is on the disk as it is now
  expose texts first
  use strict arg side
  first[side] = texts[side]
::method canUndo
  expose steps
  return steps~items > 0
::method undo
  expose texts steps
  if steps~items = 0 then return .false
  texts = steps~lastItem; steps~delete(steps~last)
  self~compareAgain
  return .true
::method take
  expose texts sides comparison steps refuses
  use strict arg items, to
  if refuses \== "" | items~items = 0 then return 0
  from = 3 - to; s = sides[from]; t = sides[to]; c = comparison; done = 0
  only = .array~of("LEFT", "RIGHT"); gone = .set~new; new = .array~new; drop = .array~new
  lacks = .array~of(c~leftColumns, c~rightColumns)
  added = .array~new
  do x over items
    if x~isA(.string) then do
      if lacks[from]~hasItem(x) then added~append(x)
      else if lacks[to]~hasItem(x) then drop~append(t~table~names~index(x))
      else iterate
      done += 1; iterate
    end
    cell = 0; if x~isA(.array) then do; cell = x[2]; x = x[1]; end
    at = .array~of(x~left, x~right)
    select case x~kind
      when "CHANGED" then do
        do i = 1 to x~cells~items
          if cell > 0 & i \= cell then iterate
          v = x~cells[i]; t~setCell(at[to], t~table~names~index(v[1]), v[1 + from])
        end
      end
      when only[to] then gone~put(at[to])
      otherwise new~append(at[from])
    end
    done += 1
  end
  if done = 0 then return 0
  width = t~table~names~items
  do name over added                      -- a column: its name, then the cells of the rows that are in both
    width += 1; k = s~table~names~index(name)
    t~setCell(0, width, name)
    do i = 1 to t~table~rows~items
      p = c~partner(to, i); v = ""; if p > 0 then v = s~table~rows[p][k]
      t~setCell(i, width, v)
    end
  end
  if new~items > 0 then do                -- a row goes behind the one it follows on its own side
    rows = .array~new; nums = new~sortWith(.NumericComparator~new); follows = 0; last = 0
    do i over nums
      do p = last + 1 to i - 1; q = c~partner(from, p); if q > 0 then follows = q; end
      last = i; r = s~table~rows[i]; w = s~cells(i); cells = .array~new
      names = t~table~names~copy; names~appendAll(added)
      do name over names
        k = s~table~names~index(name)
        if k == .nil then cells~append("")
        else do; was = ""; if k <= w~items then was = w[k]; cells~append(t~written(r[k], was)); end
      end
      rows~append(.array~of(follows, cells))
    end
  end
  else rows = .array~new
  t~arrange(gone, rows)
  drop = drop~sortWith(.NumericComparator~new)
  do i = drop~items to 1 by -1; t~dropColumn(drop[i]); end
  steps~append(texts~copy); if steps~items > 100 then steps~delete(1)
  texts[to] = t~text
  self~compareAgain
  return done

/* three tables (v0.109): a base, mine and theirs, their rows found by one key
     m = .OodTableMerge3~new(base, mine, theirs)
     m~refuses                              -- "" or why not: then they are merged as texts
     m~entries                              -- OodTableChoice: each place where mine and theirs are not the same
     m~undecided~items;  m~text             -- mine, with what is taken of theirs; where nothing is decided mine stays */
::class OodTableChoice public
::attribute key get                       -- the row's, "" for a column
::attribute column get                    -- "" for a whole row
::attribute state get                     -- MINE, THEIRS: only that side changed it; CONFLICT
::attribute base get                      -- .nil: not there
::attribute mine get
::attribute theirs get
::attribute item get                      -- as OodTableMerge~take wants it
::attribute take                          -- MINE, THEIRS, or "": not decided
::method init
  expose key column state base mine theirs item take
  use strict arg key, column, state, base, mine, theirs, item
  take = state; if state == "CONFLICT" then take = ""
::method renew package
  expose item
  use strict arg item

::class OodTableMerge3 public
::attribute entries get
::attribute refuses get
::attribute keys get
::method init
  expose entries refuses keys two
  use strict arg base, mine, theirs, options = (.OodTableOptions~new)
  entries = .array~new; refuses = ""; keys = .array~new; two = .nil
  b = .OodTableText~new(base); if b~refuses \== "" then do; refuses = b~refuses; return; end
  b = b~table
  two = .OodTableMerge~new(mine, theirs, options)
  if two~refuses \== "" then do; refuses = two~refuses; return; end
  keys = two~comparison~keys
  if keys~items = 0 | options~inOrder then do; refuses = .OodUi~text("tb.noKey3"); return; end
  do k over keys; if \b~names~hasItem(k) then do; refuses = .OodUi~text("tb.noKey3"); return; end; end
  m = .OodTable~new(mine); t = .OodTable~new(theirs); rows = .array~new
  do x over .array~of(b, m, t)            -- each row by its key; a key that is there twice says nothing
    d = .directory~new; cs = .array~new; do k over keys; cs~append(x~names~index(k)); end
    do r over x~rows
      q = ""; do c over cs; q = q || r[c] || "1F"x; end
      if d~hasIndex(q) then do; refuses = .OodUi~text("tb.noKey3"); return; end
      d[q] = r
    end
    rows~append(.array~of(d, x, cs))
  end
  c = two~comparison
  do side = 1 to 2                        -- columns that one side only has
    l = c~leftColumns; own = m; if side = 2 then do; l = c~rightColumns; own = t; end
    do n over l
      if \b~names~hasItem(n) then st = word("MINE THEIRS", side)      -- added there
      else if sameColumn(n, rows[1], rows[side + 1]) then st = word("THEIRS MINE", side)   -- taken out by the other one
      else st = "CONFLICT"
      v = .array~of(.nil, .nil); v[side] = ""
      w = .nil; if b~names~hasItem(n) then w = ""
      entries~append(.OodTableChoice~new("", n, st, w, v[1], v[2], n))
    end
  end
  do r over c~rows
    own = m; i = r~left; cs = rows[2][3]; if r~kind == "RIGHT" then do; own = t; i = r~right; cs = rows[3][3]; end
    q = ""; do k over cs; q = q || own~rows[i][k] || "1F"x; end
    o = rows[1][1][q]
    if r~kind == "CHANGED" then do j = 1 to r~cells~items
      e = r~cells[j]; n = b~names~index(e[1]); w = .nil; if o \== .nil & n \== .nil then w = o[n]
      if w == .nil then st = "CONFLICT"
      else if w == e[2] then st = "THEIRS"
      else if w == e[3] then st = "MINE"
      else st = "CONFLICT"
      entries~append(.OodTableChoice~new(r~key, e[1], st, w, e[2], e[3], .array~of(r, j)))
    end
    else do
      side = 1; if r~kind == "RIGHT" then side = 2
      if o == .nil then st = word("MINE THEIRS", side)
      else if sameRow(b, o, own, own~rows[i]) then st = word("THEIRS MINE", side)
      else st = "CONFLICT"
      v = .array~of(.nil, .nil); v[side] = ""
      w = .nil; if o \== .nil then w = ""
      entries~append(.OodTableChoice~new(r~key, "", st, w, v[1], v[2], r))
    end
  end
::method undecided
  expose entries
  out = .array~new; do e over entries; if e~take == "" then out~append(e); end
  return out
::method count
  expose entries
  use strict arg state
  n = 0; do e over entries; if e~state == state then n += 1; end
  return n
::method text
  expose entries two
  items = .array~new; do e over entries; if e~take == "THEIRS" then items~append(e~item); end
  if items~items = 0 then return two~text(1)
  two~take(items, 1); t = two~text(1); two~undo
  self~again
  return t
::method again private                    -- (after undo the comparison is a new one: the same rows in the same order)
  expose entries two
  c = two~comparison; rows = .directory~new
  do r over c~rows; rows[r~kind r~left r~right] = r; end
  do e over entries
    x = e~item
    if x~isA(.array) then x[1] = rows[x[1]~kind x[1]~left x[1]~right]
    else if x~isA(.OodTableRow) then e~renew(rows[x~kind x~left x~right])
  end

::routine sameRow                         -- in the columns that both have
  use strict arg a, x, b, y
  do i = 1 to a~names~items
    k = b~names~index(a~names[i]); if k == .nil then iterate
    if x[i] \== y[k] then return .false
  end
  return .true
::routine sameColumn                      -- where the row is in both
  use strict arg n, base, side
  i = base[2]~names~index(n); k = side[2]~names~index(n)
  do q over side[1]~allIndexes
    o = base[1][q]; if o \== .nil then if o[i] \== side[1][q][k] then return .false
  end
  return .true

::requires "OodUi.cls"
::requires "OodTableCompare.cls"
