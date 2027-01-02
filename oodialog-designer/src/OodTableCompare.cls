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

/* OodTableCompare.cls -- two tables (CSV, TSV) cell by cell: rows are found by their key, wherever
   they stand, columns by their name.
     c = .OodTableCompare~new(.OodTable~new(text1), .OodTable~new(text2))
     c~rows                                 -- OodTableRow: kind (CHANGED, LEFT, RIGHT), key, left, right, cells
     c~keys;  c~same;  c~leftColumns;  c~rightColumns
   Without a key that says each row apart, rows are matched in their order.
   Design: docs/COMPARE.md ("Tables").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::class OodTable public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::attribute names get                     -- the columns' names, each once
::attribute rows get                      -- arrays of cells, as many as there are names
::attribute delimiter get
::method init
  expose names rows delimiter
  use strict arg text, delimiter = "", heads = .true   -- heads: the first row has the names
  if text~left(3) == "EFBBBF"x then text = text~substr(4)
  text = text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  if delimiter == "" then delimiter = likeliest(text)
  rows = read(text, delimiter)
  wide = 0; do r over rows; wide = max(wide, r~items); end
  names = .array~new; seen = .set~new
  if heads & rows~items > 0 then do; first = rows[1]; rows~delete(1); end
  else first = .array~new
  do i = 1 to wide
    n = first[i]; if n == .nil then n = ""
    n = n~strip; if n == "" then n = "#"i
    k = n; q = 1
    do while seen~hasIndex(k); q += 1; k = n "("q")"; end
    seen~put(k); names~append(k)
  end
  do r over rows; do i = r~items + 1 to wide; r~append(""); end; end

::routine likeliest                       -- the delimiter that is as often in each of the first lines
  use strict arg text
  some = text~left(min(20000, text~length))
  lines = some~makeArray("0a"x)
  if some~pos('"') > 0 then do            -- (v0.108) a quoted cell can hold line ends: such lines are one
    all = lines; lines = .array~new; l = ""; n = 0
    do x over all
      if l == "" & n = 0 then l = x; else l = l || " " || x
      n = l~countStr('"') // 2
      if n = 0 then do; lines~append(l); l = ""; end
    end
    if lines~items = 0 then lines = all   -- (a quote that nothing closes)
  end
  best = ","; most = 0
  do d over .array~of(",", ";", "09"x, "|")
    n = 0; total = 0; same = 0; was = -1
    do l over lines
      if l == "" then iterate
      c = outside(l)~countStr(d); n += 1; total += c
      if c = was & c > 0 then same += 1
      was = c
      if n >= 50 then leave
    end
    if total = 0 then iterate
    score = 1000000 * same + total
    if score > most then do; most = score; best = d; end
  end
  return best
::routine outside                         -- a line without what is quoted
  use strict arg l
  if l~pos('"') = 0 then return l
  out = ""; parts = l~makeArray('"')
  do i = 1 to parts~items by 2; out ||= parts[i]; end
  return out
::routine read                            -- RFC 4180: "a, ""b""" may hold delimiters, quotes and line ends
  use strict arg text, d
  rows = .array~new
  if text == "" then return rows
  if text~right(1) == "0a"x then text = text~left(text~length - 1)
  lines = text~makeArray("0a"x); if text~right(1) == "0a"x then lines~append("")
  i = 1
  do while i <= lines~items
    l = lines[i]; i += 1
    if l~pos('"') = 0 then do
      if l == "" then iterate             -- (an empty line is no row)
      r = l~makeArray(d); if l~right(1) == d then r~append("")
      rows~append(r); iterate
    end
    do while l~countStr('"') // 2 = 1 & i <= lines~items; l = l || "0a"x || lines[i]; i += 1; end
    r = .array~new; at = 1; n = l~length
    do while at <= n + 1
      if l~substr(at, 1) == '"' then do
        cell = ""; at += 1
        do forever
          q = l~pos('"', at)
          if q = 0 then do; cell ||= l~substr(at); at = n + 1; leave; end
          cell ||= l~substr(at, q - at)
          if l~substr(q + 1, 1) \== '"' then do; at = q + 1; leave; end
          cell ||= '"'; at = q + 2
        end
        q = l~pos(d, at); if q = 0 then q = n + 1
        cell ||= l~substr(at, q - at)     -- (what stands behind the closing quote)
      end
      else do
        q = l~pos(d, at); if q = 0 then q = n + 1
        cell = l~substr(at, q - at)
      end
      r~append(cell); at = q + 1
      if q > n then leave
    end
    rows~append(r)
  end
  return rows

::class OodTableRow public
::attribute kind get                      -- CHANGED, LEFT, RIGHT
::attribute key get                       -- as text
::attribute left get                      -- the row's number (without the names'), 0: none
::attribute right get
::attribute cells get                     -- CHANGED: .array~of(column's name, left, right)
::method init
  expose kind key left right cells
  use strict arg kind, key, left, right, cells = (.array~new)

::class OodTableOptions public
::attribute keys                          -- names of the key's columns; empty: guessed
::attribute inOrder                       -- no key: the rows as they stand
::attribute ignoreCase
::attribute ignoreBlanks                  -- those around a cell
::attribute numbers                       -- 1.50 is 1.5
::attribute tolerance                     -- with numbers: as much apart is the same
::method init
  expose keys inOrder ignoreCase ignoreBlanks numbers tolerance
  keys = .array~new; inOrder = .false; ignoreCase = .false; ignoreBlanks = .false; numbers = .false; tolerance = 0

::class OodTableCompare public
::attribute rows get
::attribute keys get                      -- the key's columns; empty: in their order
::attribute same get                      -- how many rows are the same
::attribute columns get                   -- those in both: .array~of(name, number left, number right)
::attribute leftColumns get               -- names of those only on the left
::attribute rightColumns get
::method partner                          -- (v0.108) the row of the other side that row i of side 1 or 2 stands against, 0: none
  expose others
  use strict arg side, i
  k = others[side][i]; if k == .nil then return 0
  return k
::method init
  expose a b options rows keys same columns leftColumns rightColumns others
  use strict arg a, b, options = (.OodTableOptions~new)
  columns = .array~new; leftColumns = .array~new; rightColumns = .array~new
  do i = 1 to a~names~items
    k = b~names~index(a~names[i])
    if k == .nil then leftColumns~append(a~names[i])
    else columns~append(.array~of(a~names[i], i, k))
  end
  do n over b~names; if \a~names~hasItem(n) then rightColumns~append(n); end
  do k over options~keys; if self~column(k) == .nil then do; t = .OodUi~text("tb.noColumn", k); raise syntax 93.900 array(t); end; end
  keys = options~keys
  if options~inOrder then keys = .array~new
  else if keys~items = 0 then keys = self~guess
  rows = .array~new; same = 0; others = .array~of(.array~new, .array~new)
  if keys~items > 0 then self~byKey
  else self~byOrder
::method column private
  expose columns
  use strict arg name
  do c over columns; if c[1] == name then return c; end
  return .nil
::method plain private                    -- a cell as it is compared
  expose options
  use strict arg t
  if options~ignoreBlanks then t = t~strip("B", " " || "09"x)
  if options~ignoreCase then t = t~upper
  return t
::method guess private                    -- the first column, or two of the first six, that says each row apart on both sides
  expose a b columns
  if a~rows~items = 0 | b~rows~items = 0 then return .array~new
  do c over columns; if self~apart(.array~of(c)) then return .array~of(c[1]); end
  n = min(6, columns~items)
  do i = 1 to n; do k = i + 1 to n
    if self~apart(.array~of(columns[i], columns[k])) then return .array~of(columns[i][1], columns[k][1])
  end; end
  return .array~new
::method apart private
  expose a b
  use strict arg cs
  seen = .set~new; other = .set~new
  do r over a~rows; t = self~keyOf(r, cs, 2); if t~verify("1F"x) = 0 | seen~hasIndex(t) then return .false; seen~put(t); end
  both = 0
  do r over b~rows
    t = self~keyOf(r, cs, 3); if t~verify("1F"x) = 0 | other~hasIndex(t) then return .false
    other~put(t); if seen~hasIndex(t) then both += 1
  end
  return both * 2 >= min(seen~items, other~items)   -- (numbers that only count the rows say nothing if none is the same)
::method keyOf private
  use strict arg r, cs, side
  t = ""
  do c over cs; t = t || self~plain(r[c[side]]) || "1F"x; end
  return t
::method isSame private
  expose options
  use strict arg x, y
  if x == y then return .true
  if options~numbers then if x~dataType("N") & y~dataType("N") then return abs(x - y) <= options~tolerance
  return self~plain(x) == self~plain(y)
::method pair private                     -- a row against a row
  expose a b columns rows same others
  use strict arg i, k, key
  others[1][i] = k; others[2][k] = i
  x = a~rows[i]; y = b~rows[k]; cells = .array~new
  do c over columns
    if \self~isSame(x[c[2]], y[c[3]]) then cells~append(.array~of(c[1], x[c[2]], y[c[3]]))
  end
  if cells~items = 0 then same += 1
  else rows~append(.OodTableRow~new("CHANGED", key, i, k, cells))
::method byKey private
  expose a b keys rows
  cs = .array~new; do k over keys; cs~append(self~column(k)); end
  where = .directory~new; used = .set~new
  do k = 1 to b~rows~items                -- (a key that is there twice: the first with the first)
    t = "k"self~keyOf(b~rows[k], cs, 3)
    if \where~hasIndex(t) then where[t] = .queue~new
    where[t]~queue(k)
  end
  do i = 1 to a~rows~items
    t = self~keyOf(a~rows[i], cs, 2); shown = self~shownKey(a~rows[i], cs, 2)
    q = where["k"t]
    if q == .nil then k = .nil
    else k = q~pull
    if k == .nil then do; rows~append(.OodTableRow~new("LEFT", shown, i, 0)); iterate; end
    used~put(k)
    self~pair(i, k, shown)
  end
  do k = 1 to b~rows~items
    if \used~hasIndex(k) then rows~append(.OodTableRow~new("RIGHT", self~shownKey(b~rows[k], cs, 3), 0, k))
  end
::method shownKey private
  use strict arg r, cs, side
  out = ""; do c over cs; out = out r[c[side]]~strip; end
  return out~strip
::method byOrder private                  -- as lines of a text are
  expose a b columns rows same others
  c = .OodCompare~new(self~lines(a, 2), self~lines(b, 3))
  do x over c~blocks
    if x~kind == "SAME" then do
      same += x~ln; do i = 0 to x~ln - 1; others[1][x~l1 + i] = x~r1 + i; others[2][x~r1 + i] = x~l1 + i; end
      iterate
    end
    both = min(x~ln, x~rn)
    do i = 0 to both - 1; self~pair(x~l1 + i, x~r1 + i, x~l1 + i); end
    do i = both to x~ln - 1; rows~append(.OodTableRow~new("LEFT", x~l1 + i, x~l1 + i, 0)); end
    do i = both to x~rn - 1; rows~append(.OodTableRow~new("RIGHT", x~r1 + i, 0, x~r1 + i)); end
  end
::method lines private
  expose columns
  use strict arg t, side
  out = .mutableBuffer~new
  do r over t~rows; out~append(self~keyOf(r, columns, side)~changeStr("0a"x, "1E"x), "0a"x); end
  return out~string
::method isEqual
  expose rows leftColumns rightColumns
  return rows~items = 0 & leftColumns~items = 0 & rightColumns~items = 0
::method count
  expose rows
  use strict arg kind
  n = 0; do r over rows; if r~kind == kind then n += 1; end
  return n
::method report                           -- as lines, for the command line
  expose rows keys same leftColumns rightColumns
  out = .array~new
  if keys~items > 0 then out~append(.OodUi~text("tb.key", keys~makeString("L", ", ")))
  else out~append(.OodUi~text("tb.noKey"))
  do n over leftColumns; out~append("- " .OodUi~text("tb.column", n)); end
  do n over rightColumns; out~append("+ " .OodUi~text("tb.column", n)); end
  do r over rows
    if r~kind == "LEFT" then out~append("- " r~key)
    else if r~kind == "RIGHT" then out~append("+ " r~key)
    else do c over r~cells; out~append("* " r~key":" c[1]":" oneLine(c[2]) "->" oneLine(c[3])); end
  end
  out~append(self~state)
  return out
::method state
  expose same
  return .OodUi~text("tb.state", self~count("CHANGED"), self~count("LEFT"), self~count("RIGHT"), same)

::routine oneLine public
  use strict arg t
  return '"'t~changeStr("0a"x, " / ")'"'
::routine oodIsTable public               -- by its name
  use strict arg name
  return wordPos(name~substr(name~lastPos(".") + 1)~lower, "csv tsv tab") > 0 & name~pos(".") > 0

::requires "OodUi.cls"
::requires "OodCompare.cls"
