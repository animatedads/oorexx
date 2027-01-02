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

/* OodByteDiff.cls -- two files byte by byte, lined up: a byte put in moves nothing else.
     runs = oodByteRuns(a, b)              -- a, b: OodBytes, or anything with ~length and ~read(from, n)
     each run: .array~of(same?, from in a, length in a, from in b, length in b)
     two = oodByteSides(a, b)              -- their dumps, row beside row: two texts for OodCompare
   A byte that one side has not is ".." on the left, "--" on the right.  Long stretches that are the
   same are one line.  Files of gigabytes: only where they differ is more than compared.
   Design: docs/COMPARE.md ("Bytes").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::routine oodByteRuns public
  use strict arg a, b
  runs = .array~new
  i = 1; j = 1
  endA = a~length + 1; endB = b~length + 1
  tail = sameBack(a, b)                   -- the same at the end
  do while i < endA | j < endB
    n = sameFrom(a, i, b, j)
    if n > 0 then do; call add runs, .true, i, n, j, n; i += n; j += n; iterate; end
    tail = min(tail, endA - i, endB - j)  -- (zeros put into zeros: what has been passed is no end any more)
    lastA = endA - tail; lastB = endB - tail
    m = meet(a, i, lastA - i, b, j, lastB - j)
    call add runs, .false, i, m[1], j, m[2]
    i += m[1]; j += m[2]
  end
  return runs
::routine add                             -- a run that goes on is one with the last
  use strict arg runs, same, i, n, j, m
  if runs~items > 0 then do
    r = runs[runs~items]
    if r[1] = same then do; r[3] += n; r[5] += m; return; end
  end
  runs~append(.array~of(same, i, n, j, m))
::routine sameFrom                        -- how many bytes are the same from there on
  use strict arg a, i, b, j
  n = 0; size = 64
  do while i + n <= a~length & j + n <= b~length
    k = min(size, a~length - i - n + 1, b~length - j - n + 1)
    p = a~read(i + n, k)~compare(b~read(j + n, k))
    if p > 0 then return n + p - 1
    n += k; size = min(1048576, size * 8)
  end
  return n
::routine sameBack                        -- and how many before the ends
  use strict arg a, b
  n = 0; size = 64
  most = min(a~length, b~length)
  do while n < most
    k = min(size, most - n)
    p = a~read(a~length - n - k + 1, k)~reverse~compare(b~read(b~length - n - k + 1, k)~reverse)
    if p > 0 then return n + p - 1
    n += k; size = min(1048576, size * 8)
  end
  return n
::routine meet                            -- how far on they are the same again: eight bytes that are in both, the nearest
  use strict arg a, i, restA, b, j, restB
  if restA = 0 | restB = 0 then return .array~of(restA, restB)
  do w over .array~of(64, 1024, 16384, 131072)
    ta = a~read(i, min(w, restA)); tb = b~read(j, min(w, restB))
    where = .directory~new; flat = .directory~new
    do k = ta~length - 7 to 1 by -1       -- (the first place of each is kept)
      g = ta~substr(k, 8)
      if g~verify(g~left(1)) = 0 then flat["="g] = k   -- (eight times one byte says little: only if nothing else is found)
      else where["="g] = k
    end
    do t over .array~of(where, flat)
      best = -1
      if t~items > 0 then do k = 1 to tb~length - 7
        if best >= 0 & k > best then leave
        p = t["="tb~substr(k, 8)]
        if p == .nil then iterate
        if best < 0 | p + k < best then do; best = p + k; da = p - 1; db = k - 1; end
      end
      if best >= 0 then do
        do while da > 0 & db > 0          -- (the same already before these eight)
          if ta~subchar(da) \== tb~subchar(db) then leave
          da -= 1; db -= 1
        end
        if da + db > 0 then return .array~of(da, db)
      end
    end
    if w >= restA & w >= restB then return .array~of(restA, restB)
  end
  return .array~of(min(w, restA), min(w, restB))   -- (nothing in 128 KB: all of it is different)

/* The dumps.  context: rows of what is the same shown before and after a difference; most: rows at all. */
::routine oodByteSides public
  use strict arg a, b, context = 3, most = 20000
  left = .mutableBuffer~new; right = .mutableBuffer~new
  cellsA = .array~new; cellsB = .array~new; rows = 0
  if a~length = b~length then if sameFrom(a, 1, b, 1) = a~length then context = most   -- (no difference: all of it)
  do r over oodByteRuns(a, b)
    if rows >= most then leave
    i = r[2]; j = r[4]
    if \r[1] then do                      -- side by side, and where one is shorter a gap
      n = max(r[3], r[5])
      do k = 0 to n - 1 by 4096 while rows < most
        ta = ""; if k < r[3] then ta = a~read(i + k, min(4096, r[3] - k))
        tb = ""; if k < r[5] then tb = b~read(j + k, min(4096, r[5] - k))
        do q = 1 to min(4096, n - k)
          if q <= ta~length then cellsA~append(.array~of(i + k + q - 1, ta~subchar(q)))
          else cellsA~append(.nil)
          if q <= tb~length then cellsB~append(.array~of(j + k + q - 1, tb~subchar(q)))
          else cellsB~append(.nil)
          if cellsA~items = 16 then call flush
        end
      end
      iterate
    end
    n = r[3]; keep = context * 16
    first = n
    if n > 2 * keep + 64 then first = keep + (16 - cellsA~items) // 16
    if i = 1 & j = 1 & first < n then first = 0
    call same 0, first
    if first < n then do
      if cellsA~items > 0 then call flush
      last = keep; if i + n > a~length & j + n > b~length then last = 0
      t = .OodUi~text("cmp.bytesSame", n - first - last)
      left~append("          ", t, "0a"x); right~append("          ", t, "0a"x)
      call same n - last, last
    end
  end
  if cellsA~items > 0 then call flush
  if rows >= most then do; t = .OodUi~text("cmp.bytesMore"); left~append("          ", t, "0a"x); right~append("          ", t, "0a"x); end
  return .array~of(left~string, right~string)
same:                                     -- so many bytes, the same on both sides, from the run's k-th on
  parse arg from, count
  do k = from to from + count - 1 by 4096 while rows < most
    ta = a~read(i + k, min(4096, from + count - k))
    do q = 1 to ta~length
      cellsA~append(.array~of(i + k + q - 1, ta~subchar(q))); cellsB~append(.array~of(j + k + q - 1, ta~subchar(q)))
      if cellsA~items = 16 then call flush
    end
  end
  return
flush:
  left~append(dumpRow(cellsA, ".."), "0a"x); right~append(dumpRow(cellsB, "--"), "0a"x)
  cellsA = .array~new; cellsB = .array~new; rows += 1
  return
::routine dumpRow                         -- offset, sixteen pairs, characters
  use strict arg cells, gap
  at = "        "; hex = ""; shown = ""
  do k = 1 to cells~items
    c = cells[k]
    if c == .nil then do; hex ||= gap" "; shown ||= " "; end
    else do
      if at == "" then nop
      else if at == "        " then at = (c[1] - 1)~d2x~right(8, "0")
      hex ||= c[2]~c2x" "
      if c[2] >>= "20"x & c[2] << "7F"x then shown ||= c[2]
      else shown ||= "."
    end
    if k = 8 then hex ||= " "
  end
  return at"  "hex~left(50) || shown

::requires "OodUi.cls"
