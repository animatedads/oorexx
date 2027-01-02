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

/* OodCompare.cls -- comparing: two texts, three texts (a merge), two folders.
   No dialog here: OodCompareDlg.cls shows it, oodcompare.rex runs it from a
   command line, and the tests use it as it is.
     c = .OodCompare~new(leftText, rightText [, options])
     c~blocks                 -- OodDiffBlock objects, in order, covering both
     c~differences            -- those that differ
     c~patch("a.rex", "b.rex")   -- a unified diff that patch and git apply take
     c~report("a.rex", "b.rex")  -- an HTML page, side by side
     m = .OodMerge3~new(base, mine, theirs)
     m~regions; m~conflicts; m~text
     f = .OodFolderCompare~new(folderA, folderB [, options])
     f~entries
   Design: docs/COMPARE.md.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* What counts as a difference.  Every option off: every byte of a line. */
::class OodCompareOptions public
::attribute ignoreCase
::attribute ignoreBlanks                 -- ALL: no blank counts; CHANGE: a run of blanks is one, those at the end none; "": they count
::attribute ignoreBlankLines
::attribute ignoreStarting               -- arrays of strings: a line that starts with, contains or ends with one is no difference
::attribute ignoreContaining
::attribute ignoreEnding
::attribute columns                      -- "": the whole line; "7-72": only these columns (COBOL, fixed cards); "11-": from 11 on
::attribute byCharacter                  -- the parts of a changed line: characters, not words
::attribute asCode                       -- the texts are read as code (OodSource.cls): how it is laid out does not count
::attribute ignoreComments               -- as code: nor do the comments
::attribute codeKind                     -- as code: which reader (oodSourceKinds); "": by the files' names, or by the text
::method init
  expose ignoreCase ignoreBlanks ignoreBlankLines ignoreStarting ignoreContaining ignoreEnding columns byCharacter asCode ignoreComments codeKind
  asCode = .false; ignoreComments = .false; codeKind = ""
  ignoreCase = .false; ignoreBlanks = ""; ignoreBlankLines = .false
  ignoreStarting = .array~new; ignoreContaining = .array~new; ignoreEnding = .array~new
  columns = ""; byCharacter = .false
::method check                           -- "" or why the options cannot be used
  expose columns ignoreBlanks codeKind
  if codeKind \== "" then if \oodSourceKinds()~hasItem(codeKind) then return "code:" oodSourceKinds()~makeString("L", ", ")", not" codeKind
  if wordPos(ignoreBlanks, "ALL CHANGE") = 0 & ignoreBlanks \== "" then return "blanks: ALL, CHANGE or nothing, not" ignoreBlanks
  if columns == "" then return ""
  parse var columns a "-" b
  if \a~dataType("W") | \(b == "" | b~dataType("W")) | columns~pos("-") = 0 then return "columns: from-to, for example 7-72, not" columns
  if a < 1 then return "columns: the first is 1"
  if b \== "" then if b < a then return "columns:" columns "ends before it starts"
  return ""
::method key                             -- what two lines must have in common to be the same
  expose ignoreCase ignoreBlanks columns
  use strict arg line
  if columns \== "" then do
    parse var columns a "-" b
    if b == "" then line = line~substr(a)
    else line = line~substr(a, b - a + 1)~strip("T")
  end
  select
    when ignoreBlanks == "ALL" then line = line~space(0)~changeStr("09"x, "")
    when ignoreBlanks == "CHANGE" then line = blanksOne(line)
    otherwise nop
  end
  if ignoreCase then line = line~upper
  return line
::method passes                          -- a line that is no difference wherever it stands
  expose ignoreBlankLines ignoreStarting ignoreContaining ignoreEnding
  use strict arg line
  if ignoreBlankLines then if line~strip~strip("B", "09"x) == "" then return .true
  do s over ignoreStarting; if line~startsWith(s) then return .true; end
  do s over ignoreContaining; if line~contains(s) then return .true; end
  do s over ignoreEnding; if line~endsWith(s) then return .true; end
  return .false
::method hasPasses
  expose ignoreBlankLines ignoreStarting ignoreContaining ignoreEnding
  return ignoreBlankLines | ignoreStarting~items + ignoreContaining~items + ignoreEnding~items > 0
::method forFile                         -- these options for a file of this name: as code, with its reader
  expose asCode codeKind
  use strict arg name, text = ""
  if \asCode | codeKind \== "" then return self
  o = self~copy
  o~codeKind = oodSourceKind(name, text)
  return o
/* for a patch: nothing is left out, not even the last line's missing end */
::class OodPatchOptions subclass OodCompareOptions

::routine blanksOne                       -- each run of blanks and tabs one blank, none at the end; one at the front stays one
  use strict arg line
  line = line~translate(" ", "09"x)
  t = line~space(1)
  if line~left(1) == " " & t \== "" then t = " "t
  return t

/* A block: lines l1 .. l1+ln-1 on the left stand against r1 .. r1+rn-1 on
   the right.  kind: SAME, CHANGED, LEFT (only on the left), RIGHT, or
   PASSED (they differ, and the options say that it does not count). */
::class OodDiffBlock public
::attribute kind
::attribute l1
::attribute ln
::attribute r1
::attribute rn
::attribute units                         -- as code: the pieces it is made of, blocks themselves; .nil: none
::method init
  expose kind l1 ln r1 rn units
  units = .nil
  use strict arg kind, l1, ln, r1, rn
::method differs
  expose kind
  return kind \== "SAME" & kind \== "PASSED"
::method string
  expose kind l1 ln r1 rn
  return kind l1"+"ln r1"+"rn

/* The comparison of two sequences of keys.  Answers matched pairs as an
   array the length of the left: the right's index, or 0.  Common ends are
   taken off; then lines that are there once on both sides are the anchors
   (the longest rising run of them), and between two anchors it starts again.
   Where there are none, Myers' shortest edit script, up to a limit; past the
   limit the stretch counts as changed: never wrong, at worst too coarse. */
::routine oodMatch public
  use strict arg a, b, limit = 300
  ids = .directory~new; n = 0
  x = .array~new(a~items); y = .array~new(b~items)
  do i = 1 to a~items
    k = "k" || a[i]
    v = ids~at(k)
    if v == .nil then do; n += 1; v = n; ids~put(v, k); end
    x[i] = v
  end
  do i = 1 to b~items
    k = "k" || b[i]
    v = ids~at(k)
    if v == .nil then do; n += 1; v = n; ids~put(v, k); end
    y[i] = v
  end
  m = .array~new(a~items)
  do i = 1 to a~items; m[i] = 0; end
  todo = .queue~new
  todo~push(.array~of(1, a~items, 1, b~items))
  do while \todo~isEmpty
    w = todo~pull
    a0 = w[1]; a1 = w[2]; b0 = w[3]; b1 = w[4]
    do while a0 <= a1 & b0 <= b1
      if x[a0] \== y[b0] then leave
      m[a0] = b0; a0 += 1; b0 += 1
    end
    do while a0 <= a1 & b0 <= b1
      if x[a1] \== y[b1] then leave
      m[a1] = b1; a1 -= 1; b1 -= 1
    end
    if a0 > a1 | b0 > b1 then iterate
    anchors = uniqueAnchors(x, y, a0, a1, b0, b1)
    if anchors~items = 0 then do
      call myers x, y, a0, a1, b0, b1, m, limit
      iterate
    end
    pa = a0; pb = b0
    do p over anchors
      m[p[1]] = p[2]
      if p[1] > pa & p[2] > pb then todo~push(.array~of(pa, p[1] - 1, pb, p[2] - 1))
      pa = p[1] + 1; pb = p[2] + 1
    end
    if pa <= a1 & pb <= b1 then todo~push(.array~of(pa, a1, pb, b1))
  end
  return m
::routine uniqueAnchors                   -- the longest rising run of the keys that are once in both stretches
  use strict arg x, y, a0, a1, b0, b1
  ca = .array~new; at = .array~new        -- by id: how often on the left; where (0: more than once)
  do i = a0 to a1
    v = x[i]
    if at~hasIndex(v) then at[v] = 0
    else at[v] = i
  end
  seen = .array~new
  do j = b0 to b1
    v = y[j]
    if seen~hasIndex(v) then seen[v] = 0
    else seen[v] = j
  end
  pairs = .array~new
  do i = a0 to a1
    v = x[i]
    if at[v] = 0 then iterate
    if \seen~hasIndex(v) then iterate
    if seen[v] = 0 then iterate
    pairs~append(.array~of(i, seen[v]))
  end
  if pairs~items < 2 then return pairs
  tails = .array~new; prev = .array~new(pairs~items)   -- tails[k]: the pair that ends the best run of length k
  do i = 1 to pairs~items
    v = pairs[i][2]
    lo = 1; hi = tails~items + 1
    do while lo < hi
      mid = (lo + hi) % 2
      if pairs[tails[mid]][2] < v then lo = mid + 1
      else hi = mid
    end
    prev[i] = 0
    if lo > 1 then prev[i] = tails[lo - 1]
    tails[lo] = i
  end
  out = .array~new
  i = tails[tails~items]
  do while i > 0; out~append(pairs[i]); i = prev[i]; end
  rising = .array~new(out~items)
  do i = out~items to 1 by -1; rising~append(out[i]); end
  return rising
::routine myers                           -- the shortest edit script of one stretch, its matches put into m
  use strict arg x, y, a0, a1, b0, b1, m, limit
  n = a1 - a0 + 1; k9 = b1 - b0 + 1
  most = min(n + k9, limit)
  off = most + 2
  v = .array~new(2 * most + 4)
  v[off + 1] = 0
  trace = .array~new
  found = .false
  do d = 0 to most
    trace~append(v~copy)
    do k = -d to d by 2
      if k = -d then i = v[off + k + 1]
      else if k = d then i = v[off + k - 1] + 1
      else if v[off + k - 1] < v[off + k + 1] then i = v[off + k + 1]
      else i = v[off + k - 1] + 1
      j = i - k
      do while i < n & j < k9
        if x[a0 + i] \== y[b0 + j] then leave
        i += 1; j += 1
      end
      v[off + k] = i
      if i >= n & j >= k9 then do; found = .true; leave d; end
    end
  end
  if \found then return
  i = n; j = k9
  do d = trace~items - 1 to 0 by -1
    v = trace[d + 1]
    k = i - j
    if k = -d then pk = k + 1
    else if k = d then pk = k - 1
    else if v[off + k - 1] < v[off + k + 1] then pk = k + 1
    else pk = k - 1
    if d = 0 then do; pi = 0; pj = 0; end
    else do; pi = v[off + pk]; pj = pi - pk; end
    do while i > pi & j > pj
      m[a0 + i - 1] = b0 + j - 1
      i -= 1; j -= 1
    end
    i = pi; j = pj
  end

/* Two texts compared. */
::class OodCompare public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-30"
::attribute left get                     -- the lines
::attribute right get
::attribute options get
::attribute blocks get
::method init
  expose left right options leftEnd rightEnd
  use strict arg leftText, rightText, options = (.OodCompareOptions~new)
  left = oodTextLines(leftText); right = oodTextLines(rightText)
  leftEnd = leftText == "" | leftText~right(1) == "0a"x
  rightEnd = rightText == "" | rightText~right(1) == "0a"x
  why = options~check
  if why \== "" then raise syntax 93.900 array(why)
  self~run
::method run private
  expose left right options blocks leftEnd rightEnd code
  code = .nil
  if options~asCode then do
    code = .OodCodeMatch~new(left, right, options)
    blocks = code~blocks
    return
  end
  a = .array~new(left~items); b = .array~new(right~items)
  do l over left; a~append(options~key(l)); end
  do l over right; b~append(options~key(l)); end
  if options~isA(.OodPatchOptions) then do   -- a last line with no line end is another line than one with it
    if \leftEnd then a[a~items] = a[a~items] || "0a"x
    if \rightEnd then b[b~items] = b[b~items] || "0a"x
  end
  m = oodMatch(a, b)
  blocks = .array~new
  i = 1; j = 1
  do while i <= left~items | j <= right~items
    i0 = i; j0 = j
    do while i <= left~items
      if m[i] \= j then leave
      i += 1; j += 1
    end
    if i > i0 then do; blocks~append(.OodDiffBlock~new("SAME", i0, i - i0, j0, i - i0)); iterate; end
    do while i <= left~items
      if m[i] > 0 then leave
      i += 1
    end
    if i <= left~items then j = m[i]
    else j = right~items + 1
    blocks~append(self~blockOf(i0, i - i0, j0, j - j0))
  end
  self~slide(a, b)
::method blockOf private
  expose left right options
  use strict arg l1, ln, r1, rn
  if options~hasPasses then do
    all = .true
    do i = l1 to l1 + ln - 1 while all; all = options~passes(left[i]); end
    do i = r1 to r1 + rn - 1 while all; all = options~passes(right[i]); end
    if all then return .OodDiffBlock~new("PASSED", l1, ln, r1, rn)
  end
  kind = "CHANGED"
  if ln = 0 then kind = "RIGHT"
  if rn = 0 then kind = "LEFT"
  return .OodDiffBlock~new(kind, l1, ln, r1, rn)
/* A stretch that is only on one side can often stand in several places
   ("end" and an empty line come round again).  It is moved up or down among them to
   where a person would cut: before a directive or after an empty line. */
::method slide private
  expose left right blocks
  use strict arg a, b
  do n = 2 to blocks~items - 1
    k = blocks[n]
    if k~kind \== "LEFT" & k~kind \== "RIGHT" then iterate
    p = blocks[n - 1]; q = blocks[n + 1]
    if p~kind \== "SAME" | q~kind \== "SAME" then iterate
    if k~kind == "LEFT" then do; s = k~l1; c = k~ln; keys = a; text = left; end
    else do; s = k~r1; c = k~rn; keys = b; text = right; end
    best = 0; score = cutScore(text, s, c)
    do d = 1 to min(p~ln - 1, 40)          -- up
      if keys[s - d] \== keys[s - d + c] then leave
      t = cutScore(text, s - d, c)
      if t > score then do; score = t; best = -d; end
    end
    do d = 1 to min(q~ln - 1, 40)          -- down
      if keys[s + d - 1] \== keys[s + d - 1 + c] then leave
      t = cutScore(text, s + d, c)
      if t > score then do; score = t; best = d; end
    end
    if best = 0 then iterate
    p~ln = p~ln + best; p~rn = p~rn + best
    k~l1 = k~l1 + best; k~r1 = k~r1 + best
    q~l1 = q~l1 + best; q~r1 = q~r1 + best; q~ln = q~ln - best; q~rn = q~rn - best
  end
::method differences
  expose blocks
  out = .array~new
  do b over blocks; if b~differs then out~append(b); end
  return out
::method same                             -- .true: no difference that counts
  return self~differences~items = 0
::method summary                          -- .array~of(differences, lines only left, lines only right, lines changed)
  d = self~differences
  l = 0; r = 0; c = 0
  do b over d
    select
      when b~kind == "LEFT" then l += b~ln
      when b~kind == "RIGHT" then r += b~rn
      otherwise do
        c += min(b~ln, b~rn)
        l += max(0, b~ln - b~rn); r += max(0, b~rn - b~ln)
      end
    end
  end
  return .array~of(d~items, l, r, c)
/* rows: the two sides aligned, each row .array~of(left line or 0, right line
   or 0, block number).  In a changed block the lines that are most alike
   stand against each other. */
::method rows
  expose blocks left right code
  out = .array~new
  do n = 1 to blocks~items
    b = blocks[n]
    if b~kind == "SAME" then do
      do i = 0 to b~ln - 1; out~append(.array~of(b~l1 + i, b~r1 + i, n)); end
      iterate
    end
    if b~units \== .nil then do           -- as code: what belongs together stands together
      do u over b~units
        if u~ln > 0 & u~rn > 0 & u~kind \== "LOOSE" then ps = self~against(u)
        else ps = self~pairUp(u)
        do p over ps; out~append(.array~of(p[1], p[2], n)); end
      end
      iterate
    end
    do p over self~pairUp(b); out~append(.array~of(p[1], p[2], n)); end
  end
  return out
::method against private                  -- as code: a line stands against the first line that has some of it
  expose code
  use strict arg u
  out = .array~new
  j = u~r1; je = u~r1 + u~rn - 1
  do i = u~l1 to u~l1 + u~ln - 1
    y = code~firstOn(i)
    if y = 0 | y < j then y = j
    do while j < y & j <= je; out~append(.array~of(0, j)); j += 1; end
    if j <= je then do; out~append(.array~of(i, j)); j += 1; end
    else out~append(.array~of(i, 0))
  end
  do j = j to je; out~append(.array~of(0, j)); end
  return out
::method pairUp private                   -- a block's lines, paired: .array~of(left or 0, right or 0) in order
  expose left right
  use strict arg b
  out = .array~new
  if b~ln = 0 | b~rn = 0 | b~ln * b~rn > 1600 then do   -- one side only, or too many to weigh: in order
    do i = 0 to max(b~ln, b~rn) - 1
      l = 0; r = 0
      if i < b~ln then l = b~l1 + i
      if i < b~rn then r = b~r1 + i
      out~append(.array~of(l, r))
    end
    return out
  end
  n = b~ln; m = b~rn
  wl = .array~new(n); wr = .array~new(m)
  do i = 1 to n; wl[i] = wordBag(left[b~l1 + i - 1]); end
  do j = 1 to m; wr[j] = wordBag(right[b~r1 + j - 1]); end
  best = .array~new(n + 1, m + 1); like = .array~new(n, m)
  do i = 1 to n + 1; best[i, m + 1] = 0; end
  do j = 1 to m + 1; best[n + 1, j] = 0; end
  do i = n to 1 by -1
    do j = m to 1 by -1
      v = alike(wl[i], wr[j])
      like[i, j] = v
      take = best[i + 1, j + 1]
      if v >= 0.35 then take += v
      best[i, j] = max(take, best[i + 1, j], best[i, j + 1])
    end
  end
  i = 1; j = 1
  do while i <= n & j <= m
    v = like[i, j]
    if v >= 0.35 then if best[i, j] = best[i + 1, j + 1] + v then do
      out~append(.array~of(b~l1 + i - 1, b~r1 + j - 1)); i += 1; j += 1; iterate
    end
    if best[i, j] = best[i + 1, j] then do; out~append(.array~of(b~l1 + i - 1, 0)); i += 1; end
    else if best[i, j] = best[i, j + 1] then do; out~append(.array~of(0, b~r1 + j - 1)); j += 1; end
    else do; out~append(.array~of(b~l1 + i - 1, b~r1 + j - 1)); i += 1; j += 1; end
  end
  do while i <= n; out~append(.array~of(b~l1 + i - 1, 0)); i += 1; end
  do while j <= m; out~append(.array~of(0, b~r1 + j - 1)); j += 1; end
  -- a line alone on the left next to one alone on the right: one row, so
  -- that what replaced what is seen at a glance
  packed = .array~new
  holdL = .array~new; holdR = .array~new
  do p over out
    if p[1] > 0 & p[2] > 0 then do
      call letGo packed, holdL, holdR
      packed~append(p)
    end
    else if p[1] > 0 then holdL~append(p[1])
    else holdR~append(p[2])
  end
  call letGo packed, holdL, holdR
  return packed
::method inLine                           -- the parts of two lines that differ: .array~of(left ranges, right ranges), a range .array~of(column, length)
  expose left right options code
  use strict arg l, r
  if code \== .nil then return .array~of(code~parts(1, l), code~parts(2, r))
  return oodLineParts(left[l], right[r], options)
::method asCode                           -- .true: the texts were compared as code
  expose code
  return code \== .nil
::method codeParts                        -- as code: the parts of one side's line that the other side has not
  expose code
  use strict arg side, line
  return code~parts(side, line)
::method onlyHere                         -- as code: nothing of this line is on the other side
  expose code
  use strict arg side, line
  return code~onlyHere(side, line)
::method codeKind
  expose code
  if code == .nil then return ""
  return code~kind
::method layoutLines                      -- lines that differ in layout only: .array~of(left, right)
  expose blocks
  l = 0; r = 0
  do b over blocks; if b~kind == "PASSED" then do; l += b~ln; r += b~rn; end; end
  return .array~of(l, r)
/* patch: a unified diff.  Always the texts as they are: an option that
   hides a difference would make a patch that does not apply. */
::method patch
  expose left right leftEnd rightEnd
  use strict arg nameL, nameR, context = 3
  c = .OodCompare~new(joined(left, leftEnd), joined(right, rightEnd), .OodPatchOptions~new)
  return c~unified(nameL, nameR, context)
::method unified private
  expose left right leftEnd rightEnd blocks
  use strict arg nameL, nameR, context
  ds = self~differences
  if ds~items = 0 then return ""
  nl = "0a"x
  out = .mutableBuffer~new
  out~append("---" nameL, nl, "+++" nameR, nl)
  i = 1
  do while i <= ds~items
    k = i                                 -- a hunk: differences no more than two contexts apart
    do while k < ds~items
      if ds[k + 1]~l1 - (ds[k]~l1 + ds[k]~ln) > 2 * context then leave
      k += 1
    end
    f = ds[i]; e = ds[k]
    lead = min(context, f~l1 - 1, f~r1 - 1)
    la = f~l1 - lead; ra = f~r1 - lead
    after = min(context, left~items - (e~l1 + e~ln - 1), right~items - (e~r1 + e~rn - 1))
    lc = e~l1 + e~ln - 1 + after - la + 1; rc = e~r1 + e~rn - 1 + after - ra + 1
    lh = la; rh = ra
    if lc = 0 then lh = la - 1            -- (an empty range is said by the line before it)
    if rc = 0 then rh = ra - 1
    out~append("@@ -"lh","lc" +"rh","rc" @@", nl)
    at = la
    do n = i to k
      b = ds[n]
      do x = at to b~l1 - 1; out~append(self~hunkLine(" ", x, "L")); end
      do x = b~l1 to b~l1 + b~ln - 1; out~append(self~hunkLine("-", x, "L")); end
      do x = b~r1 to b~r1 + b~rn - 1; out~append(self~hunkLine("+", x, "R")); end
      at = b~l1 + b~ln
    end
    do x = at to at + after - 1; out~append(self~hunkLine(" ", x, "L")); end
    i = k + 1
  end
  return out~string
::method hunkLine private
  expose left right leftEnd rightEnd
  use strict arg sign, n, side
  if side == "L" then do; t = left[n]; none = (n = left~items & \leftEnd); end
  else do; t = right[n]; none = (n = right~items & \rightEnd); end
  t = sign || t || "0a"x
  if none then t ||= "\ No newline at end of file" || "0a"x
  return t
/* report: an HTML page with both sides, the changed parts marked. */
::method report
  expose left right blocks options
  use strict arg nameL, nameR, onlyDifferences = .false
  nl = "0a"x
  s = self~summary
  out = .mutableBuffer~new
  out~append('<!DOCTYPE html>', nl, '<html><head><meta charset="utf-8"><title>', html(nameL), ' | ', html(nameR), '</title>', nl)
  out~append('<style>body{font:14px sans-serif;margin:16px}table{border-collapse:collapse;width:100%;table-layout:fixed}', nl)
  out~append('td{font:13px monospace;white-space:pre-wrap;overflow-wrap:anywhere;vertical-align:top;padding:0 4px}', nl)
  out~append('td.n{width:4em;text-align:right;color:#777;background:#f0f0f0}td.c{background:#fff3cd}td.l{background:#ffe0e0}', nl)
  out~append('td.r{background:#ddf4dd}td.p{color:#888}td.e{background:#eee}mark{background:#ffc04d}tr.g td{color:#777;background:#f8f8f8;text-align:center}</style></head><body>', nl)
  out~append('<p>', s[1], ' differences: ', s[4], ' lines changed, ', s[2], ' only on the left, ', s[3], ' only on the right</p>', nl)
  if self~asCode then out~append('<p>Compared as ', self~codeKind, ': ', self~layoutLines[1], ' lines on the left and ', self~layoutLines[2], ' on the right differ in layout only (grey).</p>', nl)
  out~append('<table><tr><th class="n" style="width:4em"></th><th>', html(nameL), '</th><th style="width:4em"></th><th>', html(nameR), '</th></tr>', nl)
  gap = 0
  do row over self~rows
    b = blocks[row[3]]
    if onlyDifferences & \b~differs then do
      if gap \= row[3] then out~append('<tr class="g"><td colspan="4">', max(b~ln, b~rn), ' lines the same</td></tr>', nl)
      gap = row[3]
      iterate
    end
    lt = ""; rt = ""; ln = ""; rn = ""; cl = ""; cr = ""
    if row[1] > 0 then do; ln = row[1]; lt = html(left[ln]); end
    if row[2] > 0 then do; rn = row[2]; rt = html(right[rn]); end
    if b~kind == "PASSED" then do; cl = "p"; cr = "p"; end
    if b~differs then do
      if self~asCode then do
        if row[1] > 0 then do; cl = "c"; lt = marked(left[ln], self~codeParts(1, ln)); if self~onlyHere(1, ln) then cl = "l"; end
        else cl = "e"
        if row[2] > 0 then do; cr = "c"; rt = marked(right[rn], self~codeParts(2, rn)); if self~onlyHere(2, rn) then cr = "r"; end
        else cr = "e"
      end
      else if row[1] > 0 & row[2] > 0 then do
        parts = self~inLine(ln, rn)
        lt = marked(left[ln], parts[1]); rt = marked(right[rn], parts[2])
        cl = "c"; cr = "c"
      end
      else if row[1] > 0 then do; cl = "l"; cr = "e"; end
      else do; cl = "e"; cr = "r"; end
    end
    out~append('<tr><td class="n">', ln, '</td><td class="', cl, '">', lt, '</td><td class="n">', rn, '</td><td class="', cr, '">', rt, '</td></tr>', nl)
  end
  out~append('</table>', nl, '<p>Made by the ooDialog Designer (OodCompare). Architecture: Tom Dyer. Code: Claude (Opus 5.6).</p></body></html>', nl)
  return out~string

/* Two texts as code.  Statements are matched as wholes; in what is left,
   token by token.  Then the lines are put together into pieces: lines that
   share a matched token belong to one piece, so a statement on one line and
   the same statement on four are one piece, and one row block. */
::class OodCodeMatch public
::attribute blocks get
::attribute kind get
::method init
  expose left right a b na nb blocks kind hit nhit
  use strict arg left, right, options
  ta = left~makeString("L", "0a"x); tb = right~makeString("L", "0a"x)
  kind = options~codeKind
  if kind == "" then kind = oodSourceKind("", ta)
  if options~columns \== "" then do; ta = inColumns(left, options~columns); tb = inColumns(right, options~columns); end
  if options~ignoreCase then do; ta = ta~upper; tb = tb~upper; end
  a = oodSourceOf(kind, ta); b = oodSourceOf(kind, tb)
  if options~hasPasses then do
    a = a~without(passing(left, options)); b = b~without(passing(right, options))
  end
  na = a~note; nb = b~note
  if options~ignoreComments then do; na = .OodSource~new("text", a~lines); nb = .OodSource~new("text", b~lines); end
  m = matchTokens(a, b)                   -- what of the code is on both sides; then of the comments
  nm = matchTokens(na, nb)
  hit = .array~of(m, turned(m, b~key~items)); nhit = .array~of(nm, turned(nm, nb~key~items))
  self~build
/* From the top: the least piece that no match leaves. */
::method build private
  expose left right a b na nb hit nhit blocks
  loL = .array~new; hiL = .array~new; loR = .array~new; hiR = .array~new   -- line -> the first and last line it has a match on
  call links a, b, hit[1], loL, hiL, loR, hiR
  call links na, nb, nhit[1], loL, hiL, loR, hiR
  units = .array~new
  i = 1; j = 1; nl = left~items; nr = right~items
  do while i <= nl | j <= nr
    freeL = .false; freeR = .false
    if i <= nl then freeL = \hiL~hasIndex(i)
    if j <= nr then freeR = \hiR~hasIndex(j)
    if freeL & freeR then if left[i] == right[j] then do
      units~append(self~unit(i, 1, j, 1)); i += 1; j += 1
      iterate
    end
    if freeL & freeR then do              -- two free runs: what is the same in both keeps together
      x = i; y = j
      do while x <= nl; if hiL~hasIndex(x) then leave; x += 1; end
      do while y <= nr; if hiR~hasIndex(y) then leave; y += 1; end
      m = oodMatch(left~section(i, x - i), right~section(j, y - j))
      j0 = j
      do k = 1 to m~items
        if m[k] = 0 then do; units~append(self~unit(i, 1, j, 0)); i += 1; iterate; end
        do while j < j0 + m[k] - 1; units~append(self~unit(i, 0, j, 1)); j += 1; end
        units~append(self~unit(i, 1, j, 1)); i += 1; j += 1
      end
      do while j < y; units~append(self~unit(i, 0, j, 1)); j += 1; end
      iterate
    end
    if freeL then do; units~append(self~unit(i, 1, j, 0)); i += 1; iterate; end
    if freeR then do; units~append(self~unit(i, 0, j, 1)); j += 1; iterate; end
    if i > nl then do; units~append(self~unit(i, 0, j, 1)); j += 1; iterate; end
    if j > nr then do; units~append(self~unit(i, 1, j, 0)); i += 1; iterate; end
    ie = i; je = j; x = i; y = j
    do while x <= ie | y <= je
      if x <= ie then do; if hiL~hasIndex(x) then je = max(je, hiL[x]); x += 1; end
      if y <= je then do; if hiR~hasIndex(y) then ie = max(ie, hiR[y]); y += 1; end
    end
    units~append(self~unit(i, ie - i + 1, j, je - j + 1))
    i = ie + 1; j = je + 1
  end
  -- neighbours of one kind are one block
  blocks = .array~new
  last = .nil; was = ""
  do u over units
    now = u~kind
    if now == "LEFT" | now == "RIGHT" | now == "CHANGED" then now = "DIFFERS"
    if now \== was then do
      last = .OodDiffBlock~new(u~kind, u~l1, 0, u~r1, 0)
      if now \== "SAME" then last~units = .array~new
      blocks~append(last); was = now
    end
    last~ln = last~ln + u~ln; last~rn = last~rn + u~rn
    if now == "DIFFERS" then do
      last~kind = "CHANGED"
      if last~ln = 0 then last~kind = "RIGHT"
      if last~rn = 0 then last~kind = "LEFT"
    end
    if now == "SAME" then iterate
    k = last~units                        -- lines of one side only gather, so that they can be paired by likeness
    if k~items > 0 then do
      p = k[k~items]
      if (p~ln = 0 | p~rn = 0 | p~kind == "LOOSE") & (u~ln = 0 | u~rn = 0) then do
        p~ln = p~ln + u~ln; p~rn = p~rn + u~rn; p~kind = "LOOSE"
        iterate
      end
    end
    k~append(.OodDiffBlock~new(u~kind, u~l1, u~ln, u~r1, u~rn))
  end
::method unit private                     -- a piece, and what it is
  expose left right
  use strict arg l1, ln, r1, rn
  if ln = 1 & rn = 1 then if left[l1] == right[r1] then return .OodDiffBlock~new("SAME", l1, 1, r1, 1)
  kind = "PASSED"
  do i = l1 to l1 + ln - 1 while kind == "PASSED"; if self~differsAt(1, i) then kind = "CHANGED"; end
  do i = r1 to r1 + rn - 1 while kind == "PASSED"; if self~differsAt(2, i) then kind = "CHANGED"; end
  if kind == "CHANGED" then do
    if ln = 0 then kind = "RIGHT"
    if rn = 0 then kind = "LEFT"
  end
  return .OodDiffBlock~new(kind, l1, ln, r1, rn)
::method differsAt private                -- has this line a token that the other side has not?
  expose a b na nb hit nhit
  use strict arg side, line
  s = a; t = na; if side = 2 then do; s = b; t = nb; end
  do i = s~firstOf(line) to s~firstOf(line + 1) - 1; if hit[side][i] = 0 then return .true; end
  do i = t~firstOf(line) to t~firstOf(line + 1) - 1; if nhit[side][i] = 0 then return .true; end
  return .false
::method firstOn                          -- the first line on the right with a token of this line on the left; 0: none
  expose a na hit nhit b nb
  use strict arg line
  y = 0
  do i = a~firstOf(line) to a~firstOf(line + 1) - 1
    k = hit[1][i]
    if k > 0 then do; y = b~line[k]; leave; end
  end
  do i = na~firstOf(line) to na~firstOf(line + 1) - 1
    k = nhit[1][i]
    if k > 0 then do; if y = 0 | nb~line[k] < y then y = nb~line[k]; leave; end
  end
  return y
::method onlyHere
  expose a b na nb hit nhit
  use strict arg side, line
  s = a; t = na; if side = 2 then do; s = b; t = nb; end
  n = 0
  do i = s~firstOf(line) to s~firstOf(line + 1) - 1; if hit[side][i] > 0 then return .false; n += 1; end
  do i = t~firstOf(line) to t~firstOf(line + 1) - 1; if nhit[side][i] > 0 then return .false; n += 1; end
  return n > 0
::method parts                            -- the stretches of a line that the other side has not: .array~of(column, length)
  expose a b na nb hit nhit
  use strict arg side, line
  s = a; t = na; if side = 2 then do; s = b; t = nb; end
  found = .array~new
  do i = s~firstOf(line) to s~firstOf(line + 1) - 1; if hit[side][i] = 0 then call spot found, s, i, i > s~firstOf(line), hit[side]; end
  do i = t~firstOf(line) to t~firstOf(line + 1) - 1; if nhit[side][i] = 0 then call spot found, t, i, i > t~firstOf(line), nhit[side]; end
  if found~items < 2 then return found
  out = found~sortWith(.OodSpotOrder~new)
  one = .array~new                        -- (the two streams may touch)
  do p over out
    if one~items > 0 then do
      q = one[one~items]
      if p[1] <= q[1] + q[2] then do; q[2] = max(q[2], p[1] + p[2] - q[1]); iterate; end
    end
    one~append(p)
  end
  return one
::class OodSpotOrder subclass Comparator
::method compare
  use strict arg x, y
  return (x[1] - y[1])~sign
::routine spot                            -- a token's stretch; one after another with the blanks between them
  use strict arg found, s, i, more, hits
  n = max(1, s~len[i])                    -- (a statement's end at a line end: the last character)
  if more & found~items > 0 then if hits[i - 1] = 0 then do
    p = found[found~items]
    p[2] = max(p[2], s~col[i] + n - p[1])
    return
  end
  found~append(.array~of(s~col[i], n))
::routine turned                          -- the matches seen from the other side
  use strict arg m, n
  out = .array~new(n)
  do i = 1 to n; out[i] = 0; end
  do i = 1 to m~items; if m[i] > 0 then out[m[i]] = i; end
  return out
::routine links
  use strict arg s, t, m, loL, hiL, loR, hiR
  do i = 1 to m~items
    if m[i] = 0 then iterate
    x = s~line[i]; y = t~line[m[i]]
    if \hiL~hasIndex(x) then do; loL[x] = y; hiL[x] = y; end
    else do; loL[x] = min(loL[x], y); hiL[x] = max(hiL[x], y); end
    if \hiR~hasIndex(y) then do; loR[y] = x; hiR[y] = x; end
    else do; loR[y] = min(loR[y], x); hiR[y] = max(hiR[y], x); end
  end
/* The tokens of two sources that are the same: statements first, then the
   tokens of the statements in between.  Two stretches that have nothing to do with
   each other still share brackets and signs: a short run of matches in a gap
   counts only where the lines have a longer one in common. */
::routine matchTokens
  use strict arg s, t
  m = .array~new(s~key~items)
  do i = 1 to s~key~items; m[i] = 0; end
  if s~key~items = 0 | t~key~items = 0 then return m
  c = oodMatch(s~chunkKeys, t~chunkKeys)
  ce = s~chunkEnd; de = t~chunkEnd
  gapA = 0; gapB = 0                      -- the last chunk before the gap
  do k = 1 to ce~items + 1
    if k <= ce~items then do
      if c[k] = 0 then iterate
      d = c[k]
    end
    else d = de~items + 1
    if k - gapA > 1 & d - gapB > 1 then do
      a0 = 1; if gapA > 0 then a0 = ce[gapA] + 1
      b0 = 1; if gapB > 0 then b0 = de[gapB] + 1
      call matchGap s, t, m, a0, ce[k - 1], b0, de[d - 1], (k - gapA = 2 & d - gapB = 2)
    end
    if k <= ce~items then do
      a0 = 1; if k > 1 then a0 = ce[k - 1] + 1
      b0 = 1; if d > 1 then b0 = de[d - 1] + 1
      do i = 0 to ce[k] - a0; m[a0 + i] = b0 + i; end
    end
    gapA = k; gapB = d
  end
  return m
::routine matchGap
  use strict arg s, t, m, a0, a1, b0, b1, alone
  g = oodMatch(s~key~section(a0, a1 - a0 + 1), t~key~section(b0, b1 - b0 + 1), 400)
  runs = .array~new                       -- .array~of(from, items, strong)
  i = 1
  do while i <= g~items
    if g[i] = 0 then do; i += 1; iterate; end
    e = i
    do while e < g~items; if g[e + 1] \= g[e] + 1 then leave; e += 1; end
    said = 0
    do x = i to e; if s~key[a0 + x - 1]~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", "M") > 0 then said += 1; end
    runs~append(.array~of(i, e - i + 1, alone | (e - i >= 3 & said >= 2)))
    i = e + 1
  end
  held = .set~new                         -- pairs of lines that belong together
  do r over runs
    if r[3] then do x = r[1] to r[1] + r[2] - 1; held~put(s~line[a0 + x - 1] t~line[b0 + g[x] - 1]); end
  end
  do pass = 1 to 2
    do r over runs
      if r[3] then iterate
      f = r[1]; e = f + r[2] - 1
      if held~hasItem(s~line[a0 + f - 1] t~line[b0 + g[f] - 1]) | held~hasItem(s~line[a0 + e - 1] t~line[b0 + g[e] - 1]) then do
        r[3] = .true
        do x = f to e; held~put(s~line[a0 + x - 1] t~line[b0 + g[x] - 1]); end
      end
    end
  end
  do r over runs
    if r[3] then do x = r[1] to r[1] + r[2] - 1; m[a0 + x - 1] = b0 + g[x] - 1; end
  end
::routine passing                         -- the lines the options leave out, as indexes
  use strict arg lines, options
  gone = .array~new
  do i = 1 to lines~items; if options~passes(lines[i]) then gone[i] = 1; end
  return gone
::routine inColumns                       -- only these columns, the rest blank: the tokens keep their places
  use strict arg lines, columns
  parse var columns a "-" b
  out = .array~new(lines~items)
  do l over lines
    if b \== "" then l = l~left(min(b, l~length))
    out~append(copies(" ", min(a - 1, l~length)) || l~substr(a))
  end
  return out~makeString("L", "0a"x)

::routine letGo                           -- the lines held back on each side, paired in order
  use strict arg out, l, r
  do i = 1 to max(l~items, r~items)
    a = 0; b = 0
    if i <= l~items then a = l[i]
    if i <= r~items then b = r[i]
    out~append(.array~of(a, b))
  end
  l~empty; r~empty
::routine cutScore                        -- how well a stretch of c lines from s is cut
  use strict arg text, s, c
  v = 0
  first = text[s]~strip; last = text[s + c - 1]~strip
  if first~left(2) == "::" then v += 4    -- it starts with a directive
  if last == "" then v += 2               -- it ends with an empty line
  if s > 1 then if text[s - 1]~strip == "" then v += 1
  ind = text[s]~verify(" ")
  if ind = 0 then ind = 1
  return v - min(ind, 40) / 100           -- else: the one least indented
::routine wordBag                         -- the words of a line and how often: a directory; the total under " N"
  use strict arg line
  d = .directory~new; n = 0
  do t over oodTokens(line)
    if t~strip == "" then iterate
    c = d~at("w"t)
    if c == .nil then c = 0
    d~put(c + 1, "w"t)
    n += 1
  end
  d~put(n, " N")
  return d
::routine alike                           -- 0 (nothing in common) to 1 (the same words)
  use strict arg a, b
  n = a~at(" N") + b~at(" N")
  if n = 0 then return 1
  c = 0
  do k over a~allIndexes
    if k == " N" then iterate
    o = b~at(k)
    if o \== .nil then c += min(o, a~at(k))
  end
  return 2 * c / n
::routine oodTextLines public             -- the lines of a text, whichever line ends it has; a last line end makes no line of its own
  use strict arg text
  text = text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  if text == "" then return .array~new
  return text~makeArray("0a"x)
::routine joined
  use strict arg lines, ended
  if lines~items = 0 then return ""
  t = lines~makeString("L", "0a"x)
  if ended then t ||= "0a"x
  return t
::routine oodTokens public                -- a line's words, runs of blanks, and every other character
  use strict arg line
  out = .array~new
  word = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_" || xrange("80"x, "FF"x)
  i = 1; n = line~length
  do while i <= n
    c = line~substr(i, 1)
    if word~pos(c) > 0 then e = line~verify(word, "N", i)
    else if c == " " then e = line~verify(" ", "N", i)
    else e = i + 1
    if e = 0 then e = n + 1
    out~append(line~substr(i, e - i))
    i = e
  end
  return out
::routine oodLineParts public
  use strict arg l, r, options = (.OodCompareOptions~new)
  if options~byCharacter then do
    a = charsOf(l); b = charsOf(r)
  end
  else do; a = oodTokens(l); b = oodTokens(r); end
  ka = .array~new; kb = .array~new
  do t over a; ka~append(partKey(t, options)); end
  do t over b; kb~append(partKey(t, options)); end
  m = oodMatch(ka, kb)
  hit = .array~new(b~items)
  do i = 1 to m~items; if m[i] > 0 then hit[m[i]] = .true; end
  pl = .array~new; col = 1
  do i = 1 to a~items
    if m[i] = 0 then call addPart pl, col, a[i]~length, a[i], options
    col += a[i]~length
  end
  pr = .array~new; col = 1
  do i = 1 to b~items
    if \hit~hasIndex(i) then call addPart pr, col, b[i]~length, b[i], options
    col += b[i]~length
  end
  return .array~of(pl, pr)
::routine partKey
  use strict arg t, options
  if t~strip == "" then if options~ignoreBlanks \== "" then return " "
  if options~ignoreCase then return t~upper
  return t
::routine addPart
  use strict arg parts, col, len, t, options
  if options~ignoreBlanks == "ALL" then if t~strip == "" then return
  if parts~items > 0 then do
    p = parts[parts~items]
    if p[1] + p[2] = col then do; p[2] = p[2] + len; return; end
  end
  parts~append(.array~of(col, len))
::routine charsOf
  use strict arg t
  out = .array~new(t~length)
  i = 1
  do while i <= t~length; k = oodCharNext(t, i); out~append(t~substr(i, k - i)); i = k; end   -- (v0.109: whole characters of a UTF-8 text)
  return out
::routine html
  use strict arg t
  return t~changeStr("&", "&amp;")~changeStr("<", "&lt;")~changeStr(">", "&gt;")~changeStr('"', "&quot;")
::routine marked
  use strict arg t, parts
  out = ""; at = 1
  do p over parts
    out ||= html(t~substr(at, p[1] - at)) || "<mark>" || html(t~substr(p[1], p[2])) || "</mark>"
    at = p[1] + p[2]
  end
  return out || html(t~substr(at))

/* A region of a merge: kind SAME, MINE (only mine changed it), THEIRS, BOTH
   (both made the same change) or CONFLICT.  take: MINE, THEIRS, BASE,
   MINE+THEIRS, THEIRS+MINE, TEXT (the person's own), or "" (not decided). */
::class OodMergeRegion public
::attribute kind
::attribute base                          -- lines
::attribute mine
::attribute theirs
::attribute take
::attribute own                           -- the person's own lines, with take TEXT
::method init
  expose kind base mine theirs take own
  use strict arg kind, base, mine, theirs
  own = .array~new
  select
    when kind == "THEIRS" then take = "THEIRS"
    when kind == "CONFLICT" then take = ""
    otherwise take = "MINE"
  end
::method lines                            -- what the region gives; .nil: not decided
  expose base mine theirs take own
  select
    when take == "MINE" then return mine
    when take == "THEIRS" then return theirs
    when take == "BASE" then return base
    when take == "MINE+THEIRS" then return mine~copy~~appendAll(theirs)
    when take == "THEIRS+MINE" then return theirs~copy~~appendAll(mine)
    when take == "TEXT" then return own
    otherwise return .nil
  end

/* Three texts: what two people made of one base, put together. */
::class OodMerge3 public
::attribute regions get
::method init
  expose regions options ends
  use strict arg baseText, mineText, theirsText, options = (.OodCompareOptions~new)
  b = oodTextLines(baseText); m = oodTextLines(mineText); t = oodTextLines(theirsText)
  ends = mergedEnd(baseText, mineText, theirsText)
  kb = keysOf(b, options); km = keysOf(m, options); kt = keysOf(t, options)
  mm = oodMatch(kb, km); mt = oodMatch(kb, kt)
  call slideDown mm, kb, km               -- (v0.98) both sides' changes in a run of like lines stand at the same place,
  call slideDown mt, kb, kt               --  or one line taken out by both would be taken out twice
  sb = .nil                               -- as code: a stretch that one side only laid out anew is no change
  if options~asCode then do
    kind = options~codeKind
    if kind == "" then kind = oodSourceKind("", baseText)
    sb = oodSourceOf(kind, baseText); sm9 = oodSourceOf(kind, mineText); st9 = oodSourceOf(kind, theirsText)
  end
  regions = .array~new
  i = 1; j = 1; k = 1                     -- the next line of base, mine, theirs
  do forever
    i0 = i; j0 = j; k0 = k                -- all three the same
    do while i <= b~items
      if mm[i] \= j | mt[i] \= k then leave
      i += 1; j += 1; k += 1
    end
    if i > i0 then regions~append(.OodMergeRegion~new("SAME", part(b, i0, i), part(m, j0, j), part(t, k0, k)))
    if i > b~items & j > m~items & k > t~items then leave
    i0 = i; j0 = j; k0 = k                -- up to the next base line that both still have
    do while i <= b~items
      if mm[i] >= j & mt[i] >= k & mm[i] > 0 & mt[i] > 0 then leave
      i += 1
    end
    if i <= b~items then do; j = mm[i]; k = mt[i]; end
    else do; j = m~items + 1; k = t~items + 1; end
    rb = part(b, i0, i); rm = part(m, j0, j); rt = part(t, k0, k)
    sm = sameLines(part(kb, i0, i), part(km, j0, j)); st = sameLines(part(kb, i0, i), part(kt, k0, k))
    if sb \== .nil & \sm & \st then do      -- both changed it: did one of them change the layout only?
      cm = sameCode(sb, i0, i, sm9, j0, j, options); ct = sameCode(sb, i0, i, st9, k0, k, options)
      if ct then st = .true
      else if cm then sm = .true
    end
    select
      when sm & st then kind = "SAME"
      when st then kind = "MINE"
      when sm then kind = "THEIRS"
      when sameLines(part(km, j0, j), part(kt, k0, k)) then kind = "BOTH"
      otherwise kind = "CONFLICT"
    end
    regions~append(.OodMergeRegion~new(kind, rb, rm, rt))
  end
::method conflicts                        -- those not decided yet
  expose regions
  out = .array~new
  do r over regions; if r~take == "" then out~append(r); end
  return out
::method changes                          -- every region that is not the same in all three
  expose regions
  out = .array~new
  do r over regions; if r~kind \== "SAME" then out~append(r); end
  return out
::method text                             -- the merged text; a conflict not decided stands between git's marks
  expose regions ends
  use strict arg mineName = "mine", theirsName = "theirs", baseName = ""
  out = .array~new
  do r over regions
    l = r~lines
    if l \== .nil then do; out~appendAll(l); iterate; end
    out~append(("<<<<<<<" mineName)~strip)
    out~appendAll(r~mine)
    if baseName \== "" then do; out~append("|||||||" baseName); out~appendAll(r~base); end
    out~append("=======")
    out~appendAll(r~theirs)
    out~append((">>>>>>>" theirsName)~strip)
  end
  return joined(out, ends)
/* mm: for each base line the line of the other side it is matched with, 0: none.
   A stretch that was only taken out joins lines put in where the lines repeat up
   to them (as git does); else it, and one only put in, is moved down as far as the
   lines repeat, so that two sides that did the same say the same. */
::routine mmAt                           -- the match of base line i; 0 for none before the first
  use strict arg mm, i
  if i < 1 then return 0
  return mm[i]
::routine slideDown
  use strict arg mm, kb, ko
  n = kb~items; at = 1
  do while at <= n
    if mm[at] = 0 then do                  -- taken out: lines at to e - 1
      e = at
      do while e <= n
        if mm[e] > 0 then leave
        e += 1
      end
      do forever                           -- up, then down, joining stretches taken out that it meets
        len = e - at
        do while at > 1
          if kb[at - 1] \== kb[e - 1] then leave
          mm[e - 1] = mm[at - 1]; mm[at - 1] = 0; at -= 1; e -= 1
          do while at > 1
            if mm[at - 1] > 0 then leave
            at -= 1
          end
        end
        do while e <= n
          if kb[at] \== kb[e] then leave
          mm[at] = mm[e]; mm[e] = 0; at += 1; e += 1
          do while e <= n
            if mm[e] > 0 then leave
            e += 1
          end
        end
        if e - at = len then leave
      end
      up = 0                               -- the lowest place beside lines put in, when there is one
      do forever
        if e <= n then nextOne = mm[e]
        else nextOne = ko~items + 1
        if nextOne \= mmAt(mm, at - 1) + 1 then do; up = 0; leave; end
        if at = 1 then leave
        if kb[at - 1] \== kb[e - 1] then leave
        mm[e - 1] = mm[at - 1]; mm[at - 1] = 0; at -= 1; e -= 1; up += 1
      end
      do up                                -- none: back down
        mm[at] = mm[e]; mm[e] = 0; at += 1; e += 1
      end
      at = e
    end
    else do                                -- put in: lines of the other side between those matched with at - 1 and at
      if at > 1 then if mm[at - 1] > 0 then if mm[at] > mm[at - 1] + 1 then do
        k = at
        do while k <= n
          if mm[k] = 0 then leave
          before = mm[k - 1] + 1
          if before >= mm[k] | ko[before] \== ko[mm[k]] then leave
          mm[k] = before; k += 1
        end
      end
      at += 1
    end
  end
::routine mergedEnd                       -- the line end of the last line, merged as the lines are
  use strict arg b, m, t
  eb = b == "" | b~right(1) == "0a"x; em = m == "" | m~right(1) == "0a"x; et = t == "" | t~right(1) == "0a"x
  if em == et then return em
  if em == eb then return et
  return em
::routine keysOf
  use strict arg lines, options
  out = .array~new(lines~items)
  do l over lines; out~append(options~key(l)); end
  return out
::routine part                            -- the items from a up to (not) b
  use strict arg lines, a, b
  if b <= a then return .array~new
  return lines~section(a, b - a)
::routine sameCode                        -- are lines a to (not) b of one source the code of lines c to (not) d of another?
  use strict arg s, a, b, t, c, d, options
  if s~lineKeys(a, b - 1) \== t~lineKeys(c, d - 1) then return .false
  if options~ignoreComments then return .true
  return s~note~lineKeys(a, b - 1) == t~note~lineKeys(c, d - 1)
::routine sameLines
  use strict arg a, b
  if a~items \= b~items then return .false
  do i = 1 to a~items; if a[i] \== b[i] then return .false; end
  return .true

/* Conflict marks in a file, as git leaves them, read back into regions. */
::routine oodReadConflicts public        -- .array of OodMergeRegion, or .nil when the text has none
  use strict arg text
  regions = .array~new
  same = .array~new; some = .false
  lines = oodTextLines(text)
  i = 1
  do while i <= lines~items
    if \lines[i]~startsWith("<<<<<<<") then do; same~append(lines[i]); i += 1; iterate; end
    mine = .array~new; base = .array~new; theirs = .array~new
    into = mine; closed = .false
    do k = i + 1 to lines~items
      l = lines[k]
      if l~startsWith("|||||||") & into == mine then do; into = base; iterate; end
      if l == "=======" & into \== theirs then do; into = theirs; iterate; end
      if l~startsWith(">>>>>>>") & into == theirs then do; closed = .true; leave; end
      into~append(l)
    end
    if \closed then do; same~append(lines[i]); i += 1; iterate; end   -- not a conflict: a line that looks like one
    if same~items > 0 then regions~append(.OodMergeRegion~new("SAME", same, same, same))
    same = .array~new
    regions~append(.OodMergeRegion~new("CONFLICT", base, mine, theirs))
    some = .true
    i = k + 1
  end
  if \some then return .nil
  if same~items > 0 then regions~append(.OodMergeRegion~new("SAME", same, same, same))
  return regions

/* Two folders.  An entry: .array~of(name, status, size left, size right);
   status SAME, DIFFERENT, LEFT, RIGHT, or LAYOUT (options with asCode: the
   same code laid out another way).  The bytes decide, not the times;
   with options, files whose lines differ only in what the options leave out
   are SAME. */
::class OodFolderCompare public
::attribute entries get
::attribute left get
::attribute right get
::method init
  expose left right entries options skip
  use strict arg left, right, options = .nil, skip = ".git .svn CVS", progress = .nil
  sep = .File~separator
  left = left~strip("T", sep); right = right~strip("T", sep)
  do f over .array~of(left, right)
    if \.File~new(f)~isDirectory then raise syntax 93.900 array("no folder:" f)
  end
  a = self~filesOf(left); b = self~filesOf(right)
  names = .set~new
  do n over a~allIndexes; names~put(n); end
  do n over b~allIndexes; names~put(n); end
  entries = .array~new
  sorted = names~allItems~sort
  do i = 1 to sorted~items
    n = sorted[i]
    if progress \== .nil then progress~compareProgress(i, sorted~items, n)
    select
      when \b~hasIndex(n) then entries~append(.array~of(n, "LEFT", a[n], ""))
      when \a~hasIndex(n) then entries~append(.array~of(n, "RIGHT", "", b[n]))
      otherwise do
        st = "DIFFERENT"
        if self~sameFile(n, a[n], b[n]) then st = self~how
        entries~append(.array~of(n, st, a[n], b[n]))
      end
    end
  end
::method filesIn class                    -- (v0.107, OodFolderMerge.cls) a folder's files: relative name -> size
  use strict arg root, skip = ".git .svn CVS"
  if \.File~new(root)~isDirectory then raise syntax 93.900 array("no folder:" root)
  return filesOf(root, skip)
::method filesOf private
  expose skip
  use strict arg root
  return filesOf(root, skip)
::method how private                      -- (sameFile's) the same byte for byte, or only as code?
  expose bytesSame options
  if bytesSame | options == .nil then return "SAME"
  if options~asCode then return "LAYOUT"
  return "SAME"
::method sameFile private
  expose left right options bytesSame
  bytesSame = .false
  use strict arg n, la, lb
  if options == .nil & la \= lb then return .false
  ta = self~read(left, n); tb = self~read(right, n)
  if ta == tb then do; bytesSame = .true; return .true; end
  if options == .nil then return .false
  if oodIsBinary(ta) | oodIsBinary(tb) then return .false
  return .OodCompare~new(ta, tb, options~forFile(n, ta))~same
::method read
  use strict arg root, n
  return oodReadFile(root || .File~separator || n)
::method count
  expose entries
  use strict arg status
  c = 0
  do e over entries; if e[2] == status then c += 1; end
  return c
::routine filesOf                         -- a folder's files: relative name -> size
  use strict arg root, skip
  sep = .File~separator
  out = .directory~new
  todo = .queue~of("")
  do while \todo~isEmpty
    rel = todo~pull
    full = root
    if rel \== "" then full = root || sep || rel
    list = .File~new(full)~listFiles
    if list == .nil then iterate          -- (a folder that may not be read)
    do f over list
      n = f~name
      r = n; if rel \== "" then r = rel"/"n
      if f~isDirectory then do
        if skip~wordPos(n) = 0 then todo~queue(r)
      end
      else out[r] = f~length
    end
  end
  return out
::routine oodReadFile public              -- a file's bytes
  use strict arg f
  s = .stream~new(f)
  if s~open("READ")~left(5) \== "READY" then raise syntax 93.900 array("cannot be read:" f)
  t = ""
  if s~chars > 0 then t = s~charIn(1, s~chars)
  s~close
  return t
::routine oodIsBinary public
  use strict arg bytes
  return bytes~left(min(8000, bytes~length))~pos("00"x) > 0
::routine oodHexLines public              -- bytes as a dump, 16 to a line: offset (8), hex, characters.  Compare with columns 11-
  use strict arg bytes
  out = .mutableBuffer~new
  do i = 1 to bytes~length by 16
    p = bytes~substr(i, min(16, bytes~length - i + 1))
    h = p~c2x~left(32)
    hex = ""
    do k = 1 to 31 by 2; hex ||= h~substr(k, 2)" "; if k = 15 then hex ||= " "; end
    shown = p~translate("", xrange("00"x, "1F"x) || xrange("7F"x, "FF"x), ".")
    out~append(d2x(i - 1, 8), "  ", hex, " ", shown, "0a"x)
  end
  return out~string

::requires "OodSource.cls"
::requires "OodCells.cls"
