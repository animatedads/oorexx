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

/* OodLargeText.cls -- a text of any size for OodRichEdit: OodTextBuffer's interface over
   OodBytes, so that the file stays on the disk and only what is shown is read.
     buf = .OodLargeBuffer~new(.OodBytes~ofFile("huge.log"))
     editor~takeBuffer(buf)                  -- shown and changed like any other text
     buf~lineCount;  buf~line(20000000)
   How lines are found: the line ends in each block of 64 KB of the file are counted
   once, when it is opened; those of what was put in, when they are asked for.
   A file whose lines all end in CR LF is shown without the CR, and offsets leave it
   out, as in a small text; if only some do, the CR is a character like any other.
   Design: docs/LARGE.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

/* What one edit did, as pieces: what was taken out is not read, so that it may be gigabytes. */
::class OodPieceChange public subclass OodTextChange
::attribute was                           -- the pieces that were there
::attribute now                           -- those that are
::attribute rawAt                         -- where, in bytes
::method init
  expose was now rawAt
  use strict arg at, removed, inserted, origin, rawAt, was, now
  self~init:super(at, removed, inserted, origin)
::method inverse
  expose was now rawAt
  return .OodPieceChange~new(self~at, self~inserted, self~removed, self~origin, rawAt, now, was)

::class OodLengthOnly public              -- a text nobody asks for but its length
::attribute length get
::method init
  expose length
  use strict arg length
::method right; return ""
::method pos;   return 0

::class OodLargeBuffer public subclass OodTextBuffer
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::constant MOST 16777216                  -- more characters than this are not given as one string
::attribute bytes get
::attribute crlf get
::attribute longStretch get               -- is there a line of more than 16 MB? (such a file is no text to show)
::attribute lines get                     -- a stand-in for the array: items, at, section
::method init
  expose longStretch bytes crlf blockLines pieceAt pieceLines near nearFrom nearStarts longest lines changes lineTotal
  use strict arg given
  self~init:super("")
  bytes = given
  blockLines = .array~of(0); longStretch = .false; pieceAt = .nil; near = .nil; longest = 200; changes = .array~new; lineTotal = 0
  lines = .OodLargeLines~new(self)
  self~countBlocks
::method isLarge
  return .true
::method countBlocks private              -- cumulated: the line ends before each block
  expose bytes crlf blockLines longStretch
  size = .OodByteFile~SIZE
  s = bytes~source
  n = 0; cr = 0; both = 0; last = ""; empty = 0
  do at = 1 to s~length by 16 * size
    big = s~read(at, min(16 * size, s~length - at + 1))
    c = big~countStr("0d"x)
    if c > 0 then do
      cr += c; both += big~countStr("0d0a"x)
      if last == "0d"x then if big~left(1) == "0a"x then both += 1
    end
    last = big~right(1)
    was = n
    do k = 1 to big~length by size
      n += big~substr(k, min(size, big~length - k + 1))~countStr("0a"x)
      blockLines~append(n)
    end
    if n > was then empty = 0
    else empty += big~length
    if empty >= self~MOST - 2097152 then longStretch = .true
  end
  crlf = n > 0 & cr = n & both = n
/* ---- line ends in the file and in the pieces ---- */
::method before private                   -- line ends in the file's bytes 1 to off - 1
  expose bytes blockLines
  use strict arg off
  size = .OodByteFile~SIZE
  b = (off - 1) % size; rest = (off - 1) // size
  n = blockLines[b + 1]
  if rest > 0 then n += bytes~source~read(b * size + 1, rest)~countStr("0a"x)
  return n
::method linesOf private                  -- line ends in a piece (kept with it)
  expose bytes
  use strict arg p
  if p[4] == .nil then do
    if p[1] == "F" then p[4] = self~before(p[2] + p[3]) - self~before(p[2])
    else p[4] = bytes~added~substr(p[2], p[3])~countStr("0a"x)
  end
  return p[4]
::method index private                    -- where each piece starts, and the line ends before it
  expose bytes pieceAt pieceLines lineTotal
  pieceAt = .array~new; pieceLines = .array~new
  at = 1; n = 0
  do p over bytes~pieces
    pieceAt~append(at); pieceLines~append(n)
    at += p[3]; n += self~linesOf(p)
  end
  lineTotal = n
::method ends private                     -- line ends in the bytes before a place
  expose bytes pieceAt pieceLines lineTotal
  use strict arg at
  if pieceAt == .nil then self~index
  if at > bytes~length then return lineTotal
  i = lastNot(pieceAt, at); p = bytes~pieces[i]; n = at - pieceAt[i]
  if n = 0 then return pieceLines[i]
  if p[1] == "F" then return pieceLines[i] + self~before(p[2] + n) - self~before(p[2])
  return pieceLines[i] + bytes~added~substr(p[2], n)~countStr("0a"x)
::method endAt private                    -- where the k-th line end is, in bytes
  expose bytes pieceAt pieceLines blockLines
  use strict arg k
  if pieceAt == .nil then self~index
  i = lastNot(pieceLines, k - 1)
  p = bytes~pieces[i]; k -= pieceLines[i]
  if p[1] == "A" then return pieceAt[i] + nth(bytes~added~substr(p[2], p[3]), k) - 1
  k += self~before(p[2])                  -- the k-th of the file
  b = lastNot(blockLines, k - 1)
  size = .OodByteFile~SIZE; from = (b - 1) * size + 1
  q = nth(bytes~source~read(from, min(size, bytes~source~length - from + 1)), k - blockLines[b])
  return pieceAt[i] + from + q - 1 - p[2]
::method startOf private                  -- a line's first byte
  use strict arg line
  if line = 1 then return 1
  return self~endAt(line - 1) + 1
/* ---- a stretch of lines kept: what is on the screen is asked for again and again ---- */
::method fetch private                    -- the lines around one
  expose bytes near nearFrom nearStarts crlf longest
  use strict arg line
  n = self~lineCount
  nearFrom = max(1, line - 100)
  to = min(n, line + 300)
  a = self~startOf(nearFrom)
  if to = n then e = bytes~length + 1
  else e = self~endAt(to)
  if e - a > 4194304 then do              -- (very long lines: that one alone)
    nearFrom = line; to = line; a = self~startOf(line)
    if to = n then e = bytes~length + 1
    else e = self~endAt(to)
    if e - a > self~MOST then do; why = .OodUi~text("big.longLine", line); raise syntax 93.900 array(why); end
  end
  t = bytes~read(a, e - a)
  if crlf then t = t~changeStr("0d0a"x, "0a"x)
  near = t~makeArray("0a"x)
  if t == "" then near = .array~of("")
  else if t~right(1) == "0a"x then near~append("")
  if crlf then if to < n then near[near~items] = near[near~items]~strip("T", "0d"x)
  o = a; if crlf then o -= nearFrom - 1
  nearStarts = .array~new
  do l over near; nearStarts~append(o); o += l~length + 1; longest = max(longest, l~length); end
::method forget private
  expose near pieceAt
  near = .nil; pieceAt = .nil
/* ---- OodTextBuffer's interface ---- */
::method lineCount
  expose pieceAt lineTotal
  if pieceAt == .nil then self~index
  return lineTotal + 1
::method line
  expose near nearFrom
  use strict arg n
  if near \== .nil then if n >= nearFrom & n < nearFrom + near~items then return near[n - nearFrom + 1]
  if n < 1 | n > self~lineCount then return ""
  self~fetch(n)
  return near[n - nearFrom + 1]
::method lineStart private                -- a line's offset
  expose near nearFrom nearStarts crlf
  use strict arg n
  if near \== .nil then if n >= nearFrom & n < nearFrom + near~items then return nearStarts[n - nearFrom + 1]
  o = self~startOf(n); if crlf then o -= n - 1
  return o
::method length
  expose bytes crlf
  if crlf then return bytes~length - self~lineCount + 1
  return bytes~length
::method maxLineLength                    -- of the lines seen so far
  expose longest
  return longest
::method offsetOf
  use strict arg line, col
  line = max(1, min(line, self~lineCount))
  l = self~line(line)
  return self~lineStart(line) + max(1, min(col, l~length + 1)) - 1
::method posOf
  expose near nearFrom nearStarts crlf bytes
  use strict arg offset
  offset = max(1, min(offset, self~length + 1))
  if near == .nil then hit = .false
  else hit = (offset >= nearStarts[1] & offset <= nearStarts[near~items] + near[near~items]~length)
  if \hit then do
    if \crlf then line = self~ends(offset) + 1
    else do                               -- the last line that starts at or before it: by halves
      lo = 1; hi = self~lineCount
      do while lo < hi
        m = (lo + hi + 1) % 2
        if self~startOf(m) - m + 1 <= offset then lo = m
        else hi = m - 1
      end
      line = lo
    end
    self~fetch(line)
  end
  i = lastNot(nearStarts, offset)
  return .array~of(nearFrom + i - 1, offset - nearStarts[i] + 1)
::method raw private                      -- an offset in bytes
  expose crlf
  use strict arg offset
  if \crlf then return offset
  return offset + self~posOf(offset)[1] - 1
::method byteOf                           -- (for the hex view) an offset's place in the bytes, and back
  use strict arg offset
  return self~raw(offset)
::method offsetOfByte
  expose bytes crlf
  use strict arg at
  at = max(1, min(at, bytes~length + 1))
  if \crlf then return at
  return at - self~ends(at)
::method substr                           -- (more than MOST: "")
  expose bytes crlf
  use strict arg a, b
  n = self~length
  a = max(1, a); b = min(b, n + 1)
  if b <= a | b - a > self~MOST then return ""
  if \crlf then return bytes~read(a, b - a)
  r = self~raw(a)
  return bytes~read(r, self~raw(b) - r)~changeStr("0d0a"x, "0a"x)
::method text                             -- a stand-in for the string: length, substr, pos
  return .OodLargeString~new(self)
::method whole                            -- all of it, if it is not too much; else .nil
  if self~length > self~MOST then return .nil
  return self~substr(1, self~length + 1)
::method load                             -- (from a small text only: read again is a new buffer)
  expose crlf
  if \var("CRLF") then forward class (super)   -- (init: the base class makes its own things)
  raise syntax 93.900 array("OodLargeBuffer: no load")
::method replace
  expose bytes crlf
  use strict arg a, b, newText, origin = "USER"
  newText = newText~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  n = self~length
  a = max(1, min(a, n + 1)); b = max(a, min(b, n + 1))
  if a = b & newText == "" then return .nil
  if b - a = newText~length & b - a < 100000 then if self~substr(a, b) == newText then return .nil
  ra = self~raw(a); rb = self~raw(b)
  put = newText; if crlf then put = put~changeStr("0a"x, "0d0a"x)
  new = .array~new
  if put \== "" then new~append(bytes~keepAdded(put))
  return self~exchange(a, .OodLengthOnly~new(b - a), newText, origin, ra, rb - ra, new)
::method exchange private                 -- pieces for bytes, and everybody told
  expose bytes changes
  use strict arg a, removed, inserted, origin, ra, n, new, record = .true
  first = self~posOf(a)[1]
  before = self~lineCount; gone = 0
  if n > 0 then gone = self~ends(ra + n) - self~ends(ra)
  was = bytes~slice(ra, n)
  bytes~splice(ra, n, new)
  self~forget
  c = .OodPieceChange~new(a, removed, inserted, origin, ra, was, new)
  if record then do
    changes~append(c)
    if changes~items > 10000 then changes~delete(1)
  end
  come = self~lineCount - before + gone
  do l over self~listenersCopy; l~bufferChanged(self, c, first, gone, come); end
  return c
::method apply                            -- (undo, redo) the pieces as they were
  use strict arg change
  n = 0; do p over change~was; n += p[3]; end
  return self~exchange(change~at, change~removed, change~inserted, change~origin, change~rawAt, n, change~now, .false)
::method originAt;  use strict arg n; return ""
::method originsIn; use strict arg a, b; return ""
/* ---- finding and replacing, a stretch of lines at a time ---- */
::constant PART 1048576
::method stretch private                  -- whole lines from an offset on: .array~of(from, text, the next one's from)
  use strict arg from
  e = min(from + self~PART, self~length + 1)
  if e <= self~length then do
    line = self~posOf(e)[1]
    if line < self~lineCount then e = self~lineStart(line + 1)
    else e = self~length + 1
  end
  return .array~of(from, self~substr(from, e), e)
::method find                             -- an OodSearchMatch or .nil; searcher: an OodSearchHandler
  use strict arg searcher, options, from, backwards = .false
  over = options~pattern~length + 1       -- (a match over two stretches, with the character before)
  if \backwards then do
    at = from
    do while at <= self~length
      s = self~stretch(max(1, at - 1))
      m = searcher~find(s[2] || self~substr(s[3], s[3] + over), options, at - s[1] + 1)
      if m \== .nil then return .OodSearchMatch~new(m~start + s[1] - 1, m~length, m~text)
      if s[3] > self~length then leave
      at = s[3]
    end
    return .nil
  end
  e = from
  do while e > 1
    a = max(1, e - self~PART)
    if a > 1 then a = self~lineStart(self~posOf(a)[1])
    ahead = max(1, a - 1)                 -- (one character more: is it a whole word?)
    m = searcher~find(self~substr(ahead, e + 1), options, e - ahead + 1, .true)
    if m \== .nil then if m~start + ahead - 1 >= a then return .OodSearchMatch~new(m~start + ahead - 1, m~length, m~text)
    if a = 1 then leave
    e = min(e - 1, a + over)
  end
  return .nil
::method replaceEach                      -- all of them, as one change; .array~of(the change or .nil, how many)
  expose bytes crlf
  use strict arg searcher, options, most = 1000000
  at = 1; n = 0; new = .array~new; first = 0; put = .nil; was = ""; raw = 0; grown = 0; last = 0
  do while at <= self~length
    s = self~stretch(at)
    lead = ""; if s[1] > 1 then lead = self~substr(s[1] - 1, s[1])
    all = searcher~findAll(lead || s[2], options)
    do m over all
      a = m~start + s[1] - 1 - lead~length
      if a < at then iterate
      r = searcher~replacementFor(m, options)
      if put == .nil | r \== was then do
        was = r; t = r; if crlf then t = t~changeStr("0a"x, "0d0a"x)
        put = .nil; if t \== "" then put = bytes~keepAdded(t)
      end
      ra = self~raw(a)
      if first = 0 then do; first = a; raw = ra; end
      else new~appendAll(bytes~slice(last, ra - last))
      if put \== .nil then new~append(put)
      last = self~raw(a + m~length)
      grown += r~length - m~length; n += 1; end_ = a + m~length
      if n >= most then leave
    end
    if n >= most then leave
    at = s[3]
  end
  if n = 0 then return .array~of(.nil, 0)
  c = self~exchange(first, .OodLengthOnly~new(end_ - first), .OodLengthOnly~new(end_ - first + grown), "USER", raw, last - raw, new)
  return .array~of(c, n)
/* ---- saving ---- */
::method isChanged
  expose bytes
  p = bytes~pieces
  if p~items \= 1 then return \(p~items = 0 & bytes~source~length = 0)
  return p[1][1] \== "F" | p[1][3] \= bytes~source~length
::method save                             -- .array~of("" or why not, are the undo steps still good?)
  expose bytes changes blockLines
  use strict arg to = ""
  n = 0
  do c over changes; do p over c~was; if p[1] == "F" then n += p[3]; end; end
  good = n <= 33554432
  if \good then changes = .array~new
  else do c over changes                  -- what an undo needs of the file is taken from it before it is written
    self~keepPieces(c~was); self~keepPieces(c~now)
  end
  if to == "" then why = bytes~save
  else why = bytes~saveAs(to)
  if why \== "" then return .array~of(why, good)
  self~forget
  blockLines = .array~of(0)
  self~countBlocks
  return .array~of("", good)
::method keepPieces private
  expose bytes
  use strict arg list
  do i = 1 to list~items
    if list[i][1] == "F" then if list[i][3] <= 33554432 then list[i] = bytes~keepAdded(bytes~source~read(list[i][2], list[i][3]))
  end
::method close
  expose bytes
  bytes~close

/* the largest i with list[i] <= x (the list goes up, the first is no larger) */
::routine lastNot
  use strict arg list, x
  lo = 1; hi = list~items
  do while lo < hi
    m = (lo + hi + 1) % 2
    if list[m] <= x then lo = m
    else hi = m - 1
  end
  return lo
::routine nth                             -- where the k-th line end is in a string: by halves, counted
  use strict arg s, k
  at = 1; n = s~length
  do while n > 2000
    h = n % 2
    c = s~substr(at, h)~countStr("0a"x)
    if c >= k then n = h
    else do; k -= c; at += h; n -= h; end
  end
  p = at - 1
  do k; p = s~pos("0a"x, p + 1); end
  return p

/* What stands for the text as one string where only a little of it is looked at. */
::class OodLargeString public
::method init
  expose buf
  use strict arg buf
::attribute buf get
::method length;  expose buf; return buf~length
::method substr
  expose buf at part
  use strict arg a, n = 1
  if n > 200 then return buf~substr(a, a + n)
  if \var("AT") then at = 0
  else if a >= at & a + n <= at + part~length then return part~substr(a - at + 1, n)
  at = max(1, a - 400)                    -- (one character after the other is asked for: a stretch is kept)
  part = buf~substr(at, a + n + 400)
  return part~substr(a - at + 1, n)
::method subchar; use strict arg a; return self~substr(a, 1)
::method pos
  expose buf
  use strict arg needle, from = 1
  m = buf~find(.OodRexxSearch~new, .OodSearchOptions~new(needle, "", .false, .true), from)
  if m == .nil then return 0
  return m~start

/* What stands for the array of lines. */
::class OodLargeLines public
::method init
  expose buf
  use strict arg buf
::method items; expose buf; return buf~lineCount
::method "[]";  expose buf; use strict arg n; return buf~line(n)
::method at;    expose buf; use strict arg n; return buf~line(n)
::method section
  expose buf
  use strict arg from, n
  out = .array~new
  do i = from to min(buf~lineCount, from + n - 1); out~append(buf~line(i)); end
  return out

/* (colours) The state of a line far from those known: taken as if the text began 200 lines above. */
::class OodNearStates public subclass OodLineStates
::method init
  expose lang starts from
  use strict arg lang
  self~init:super(lang)
  starts = .array~of(""); from = 1
::method invalidateFrom
  expose starts from
  use strict arg line
  do while starts~items > 1 & from + starts~items - 1 > line; starts~delete(starts~items); end
  if line < from then do; from = max(1, line - 200); starts = .array~of(""); end
::method stateAt
  expose lang starts from
  use strict arg buf, n
  last = from + starts~items - 1
  if n < from | n > last + 1000 then do; from = max(1, n - 200); starts = .array~of(""); last = from; end
  do k = last to n - 1
    starts~append(lang~tokens(buf~line(k), starts[starts~items])[2])
  end
  if starts~items > 5000 then do; starts = starts~section(starts~items - 2000); from = n - starts~items + 1; end
  return starts[n - from + 1]

::requires "OodUi.cls"
::requires "OodBytes.cls"
::requires "OodEditModel.cls"
::requires "OodEditLang.cls"
::requires "OodEditSearch.cls"
