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

/* OodBytes.cls -- bytes that can be changed: of a string, or of a file of any size, which
   is read a block at a time.  What is changed is a list of pieces: the file's own bytes
   and those put in; so a byte more at the front of a file of gigabytes is a moment's work.
     b = .OodBytes~ofFile("a.bin")          -- or .OodBytes~new(string)
     b~length;  b~read(1, 16);  b~edit(5, 1, "FF"x);  b~undo;  b~redo
     b~find(.OodBytePattern~hex("4D5A ?? 00"), 1)      -- .array~of(from, length), .nil
     b~save                                 -- "" or why not
   OodByteValues  what the bytes at a place are as a number, and a number as bytes
   OodCharSet     the characters of bytes: ISO 8859-1, EBCDIC 1047 and 037
   Places count from 1, as in a string; a person sees offsets, from 0.
   Design: docs/HEX.md.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 20

::class OodBytes public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::constant BLOCK 1048576                  -- read at a time when searching, copying
::attribute path get                      -- "": of no file
::attribute source get                    -- (OodLargeText.cls reads these three)
::attribute added get
::attribute pieces get                    -- .array~of("F" the file's, or "A" put in; from; length), in order
::attribute length get
::attribute places                         -- an array of places (bookmarks) that move with their bytes
::attribute changes get                   -- counted up with every change (a view's caches ask)
::method ofFile class
  use strict arg path
  b = self~new("")
  b~openFile(path)
  return b
::method ofSource class                   -- of anything with ~length, ~read(from, n) and ~close
  use strict arg source
  b = self~new("")
  b~takeSource(source)
  return b
::method takeSource
  expose source
  use strict arg source
  self~fresh(source~length)
::method init
  expose source added pieces starts length steps again typing savedAt changes path places
  places = .array~new
  use strict arg text = ""
  source = .OodByteString~new(text); added = .mutableBuffer~new; path = ""
  changes = 0
  self~fresh(text~length)
::method fresh private                    -- all of the source, nothing changed
  expose pieces starts length steps again typing savedAt changes
  use strict arg length, keepSteps = .false
  pieces = .array~new; starts = .nil
  if length > 0 then pieces~append(.array~of("F", 1, length))
  typing = .false; changes += 1
  if keepSteps then return
  steps = .array~new; again = .array~new; savedAt = 0
::method openFile
  expose source path stamp
  use strict arg path
  if \SysIsFile(path) then raise syntax 93.900 array("no file:" path)
  source = .OodByteFile~new(path)
  stamp = self~stampNow
  self~fresh(source~length)
::method stampNow private                 -- size and time of the file, to see that somebody else has written it
  expose path
  f = .File~new(path)
  if \f~exists then return ""
  return f~length f~lastModified
::method changedOutside                   -- since it was read or saved here
  expose path stamp
  if path == "" then return .false
  now = self~stampNow
  return now \== "" & now \== stamp
/* ---- reading ---- */
::method index private                    -- where each piece starts, for a search by halves
  expose pieces starts
  starts = .array~new(pieces~items + 1); at = 1
  do p over pieces; starts~append(at); at += p[3]; end
::method pieceAt private                  -- the number of the piece that holds a place
  expose pieces starts
  use strict arg at
  if starts == .nil then self~index
  lo = 1; hi = pieces~items
  do while lo < hi
    m = (lo + hi + 1) % 2
    if starts[m] <= at then lo = m
    else hi = m - 1
  end
  return lo
::method read                             -- bytes from a place; fewer at the end
  expose pieces starts length
  use strict arg at, n
  n = min(n, length - at + 1)
  if n <= 0 | at < 1 then return ""
  i = self~pieceAt(at); skip = at - starts[i]
  first = self~ofPiece(pieces[i], skip, min(n, pieces[i][3] - skip))
  if first~length = n then return first
  out = .mutableBuffer~new(first)
  do while out~length < n
    i += 1
    out~append(self~ofPiece(pieces[i], 0, min(n - out~length, pieces[i][3])))
  end
  return out~string
::method ofPiece private
  expose source added
  use strict arg p, skip, n
  if p[1] == "A" then return added~substr(p[2] + skip, n)
  return source~read(p[2] + skip, n)
::method text                             -- all of it
  expose length
  return self~read(1, length)
::method newIn                            -- which of n bytes from a place are not as in the file: .array of .array~of(from, count)
  expose pieces starts length
  use strict arg at, n
  out = .array~new
  n = min(n, length - at + 1)
  if n <= 0 then return out
  i = self~pieceAt(at); to = at + n
  do while i <= pieces~items
    if starts[i] >= to then leave
    if pieces[i][1] == "A" then do
      a = max(at, starts[i])
      out~append(.array~of(a, min(to, starts[i] + pieces[i][3]) - a))
    end
    i += 1
  end
  return out
/* ---- changing ---- */
::method keepAdded                        -- bytes to be put in: their piece
  expose added
  use strict arg t
  added~append(t)
  return .array~of("A", added~length - t~length + 1, t~length)
::method slice                    -- the pieces of a range
  expose pieces starts
  use strict arg at, n
  out = .array~new
  if n <= 0 then return out
  i = self~pieceAt(at); skip = at - starts[i]
  do while n > 0
    p = pieces[i]; k = min(n, p[3] - skip)
    out~append(.array~of(p[1], p[2] + skip, k))
    n -= k; skip = 0; i += 1
  end
  return out
::method splice                   -- a range's pieces put in place of another's
  expose pieces starts length changes places
  use strict arg at, n, new
  from = at; i = 1; out = .array~new
  if pieces~items > 0 & at <= length then do   -- what is before the range stays as it is
    i = self~pieceAt(at); skip = at - starts[i]
    out = pieces~section(1, i - 1)
    if skip > 0 then self~join(out, .array~of(pieces[i][1], pieces[i][2], skip))
  end
  else do; out = pieces; i = pieces~items + 1; end
  do p over new; self~join(out, p); end
  end_ = at + n
  if end_ <= length then do
    i = self~pieceAt(end_); skip = end_ - starts[i]
    self~join(out, .array~of(pieces[i][1], pieces[i][2] + skip, pieces[i][3] - skip))
    if i < pieces~items then do
      self~join(out, pieces[i + 1])
      if i + 2 <= pieces~items then out~appendAll(pieces~section(i + 2))
    end
  end
  pieces = out; starts = .nil
  by = -n; do p over new; by += p[3]; end
  length += by
  changes += 1
  if by \= 0 then do i = 1 to places~items
    if places[i] >= at + n then places[i] += by
    else if places[i] >= at + n + by then places[i] = max(1, at + n + by - 1)   -- (its byte has gone: the one before)
  end
::method join private                     -- a piece that goes on where the last one ends is one with it
  use strict arg out, p
  if p[3] <= 0 then return
  if out~items > 0 then do
    l = out[out~items]
    if l[1] == p[1] & l[2] + l[3] = p[2] then do; out[out~items] = .array~of(l[1], l[2], l[3] + p[3]); return; end
  end
  out~append(p)
::method edit                             -- n bytes from a place replaced; typing: one step with what was typed just before
  expose added steps again typing savedAt length
  use strict arg at, n, new, typed = .false
  if at < 1 | at > length + 1 | n < 0 then raise syntax 93.900 array("no such place:" at)
  n = min(n, length - at + 1)
  if n = 0 & new == "" then return
  p = .array~new
  if new \== "" then do; p~append(.array~of("A", added~length + 1, new~length)); added~append(new); end
  self~step(at, n, p, new~length, typed)
::method step private
  expose steps again typing savedAt
  use strict arg at, n, p, newLength, typed = .false
  if again~items > 0 then do; again = .array~new; if savedAt > steps~items then savedAt = -1; end
  if typed & typing then do
    s = steps[steps~items]                -- .array~of(from, pieces that were there, their length, length now)
    if at >= s[1] & at <= s[1] + s[4] then do
      over = min(n, s[1] + s[4] - at)     -- (what this step has put in already is not "what was there")
      more = self~slice(at + over, n - over)
      do q over more; self~join(s[2], q); end
      s[3] += n - over
      s[4] += newLength - over
      self~splice(at, n, p)
      return
    end
  end
  steps~append(.array~of(at, self~slice(at, n), n, newLength))
  typing = typed
  self~splice(at, n, p)
::method endTyping                        -- what is typed next is a step of its own
  expose typing
  typing = .false
::method canUndo; expose steps; return steps~items > 0
::method canRedo; expose again; return again~items > 0
::method undo                             -- .array~of(from, length) of what came back, or .nil
  expose steps again typing
  typing = .false
  if steps~items = 0 then return .nil
  s = steps[steps~items]; steps~delete(steps~items)
  now = self~slice(s[1], s[4])
  self~splice(s[1], s[4], s[2])
  again~append(.array~of(s[1], now, s[4], s[3]))
  return .array~of(s[1], s[3])
::method redo
  expose steps again typing
  typing = .false
  if again~items = 0 then return .nil
  s = again[again~items]; again~delete(again~items)
  now = self~slice(s[1], s[4])
  self~splice(s[1], s[4], s[2])
  steps~append(.array~of(s[1], now, s[4], s[3]))
  return .array~of(s[1], s[3])
::method isChanged
  expose steps savedAt
  return steps~items \= savedAt
/* ---- finding ---- */
::method find                             -- from a place on, or (backwards) before it; no further than to the end
  expose length
  use strict arg pattern, at, backwards = .false
  m = pattern~length
  if m = 0 | m > length then return .nil
  if backwards then do
    to = min(at - 1, length - m + 1)      -- the last place a match may start
    do while to >= 1
      from = max(1, to - self~BLOCK + 1)
      p = pattern~lastIn(self~read(from, to - from + m))
      if p > 0 then return .array~of(from + p - 1, m)
      to = from - 1
    end
    return .nil
  end
  do from = max(1, at) to length - m + 1 by self~BLOCK
    p = pattern~firstIn(self~read(from, self~BLOCK + m - 1))
    if p > 0 then return .array~of(from + p - 1, m)
  end
  return .nil
::method findAll                          -- where it is, one after the other, none inside another; most: no more of them
  expose length
  use strict arg pattern, most = 100000
  out = .array~new; at = 1
  m = pattern~length
  if m = 0 then return out
  from = 1
  do while from <= length - m + 1
    block = self~read(from, self~BLOCK + m - 1)
    p = 0; next = from + self~BLOCK
    do forever
      p = pattern~firstIn(block, p + 1)
      if p = 0 then leave
      out~append(from + p - 1)
      if out~items >= most then return out
      p += m - 1
      if p >= self~BLOCK then do; next = max(next, from + p); leave; end
    end
    from = next
  end
  return out
::method replaceAll                       -- one step; answers how many
  expose added
  use strict arg pattern, new
  hits = self~findAll(pattern, 1000000)
  if hits~items = 0 then return 0
  m = pattern~length
  first = hits[1]; last = hits[hits~items]
  p = .nil
  if new \== "" then do; p = .array~of("A", added~length + 1, new~length); added~append(new); end
  list = .array~new; at = first
  do h over hits
    do q over self~slice(at, h - at); list~append(q); end
    if p \== .nil then list~append(p)
    at = h + m
  end
  self~step(first, last + m - first, list, (last + m - first) + hits~items * (new~length - m))
  return hits~items
/* ---- saving ---- */
::method save                             -- "" or why not.  Only bytes written over: those alone are written; else the whole beside the file first
  expose pieces source path added stamp length steps again savedAt typing
  use strict arg
  if path == "" then return .OodUi~text("hex.noFile")
  if .File~new(path)~exists then if source~isA(.OodByteFile) then if .File~new(path)~length < source~length then return .OodUi~text("hex.shorter", path)
  self~keepHistory
  here = length = source~length & source~isA(.OodByteFile) & .File~new(path)~exists
  if here then do
    at = 1
    do p over pieces; if p[1] == "F" & p[2] \= at then do; here = .false; leave; end; at += p[3]; end
  end
  if here then why = self~writeOver
  else why = self~writeWhole(path)
  if why \== "" then return why
  source~close
  source = .OodByteFile~new(path)
  stamp = self~stampNow
  self~fresh(length, .true)
  savedAt = steps~items
  return ""
::method saveAs
  expose path source length
  use strict arg new
  if path \== "" then if .File~new(new)~absolutePath == .File~new(path)~absolutePath then return self~save
  why = self~writeWhole(new)
  if why \== "" then return why
  self~keepHistory
  source~close
  path = new
  return self~savedAs
::method savedAs private
  expose path source length stamp savedAt steps
  source = .OodByteFile~new(path); stamp = self~stampNow
  self~fresh(length, .true)
  savedAt = steps~items
  return ""
::method keepHistory private              -- what undo and redo put back is taken from the file before it is written; more than 32 MB: forgotten
  expose steps again added source savedAt
  n = 0
  do list over .array~of(steps, again); do s over list; do p over s[2]; if p[1] == "F" then n += p[3]; end; end; end
  if n > 33554432 then do; steps = .array~new; again = .array~new; savedAt = -1; return; end
  do list over .array~of(steps, again); do s over list; do i = 1 to s[2]~items
    p = s[2][i]
    if p[1] \== "F" then iterate
    t = source~read(p[2], p[3])
    s[2][i] = .array~of("A", added~length + 1, p[3]); added~append(t)
  end; end; end
::method writeOver private
  expose pieces path
  signal on notready name unwritten
  signal on syntax name unwritten
  s = .stream~new(path)
  if s~open("BOTH")~left(5) \== "READY" then return .OodUi~text("cmp.notWritten", path)
  at = 1
  do p over pieces
    if p[1] == "A" then do k = 0 to p[3] - 1 by self~BLOCK
      s~charOut(self~ofPiece(p, k, min(self~BLOCK, p[3] - k)), at + k)
    end
    at += p[3]
  end
  s~close
  return ""
unwritten:
  if var("S") then s~close
  return .OodUi~text("cmp.notWritten", path)
::method writeWhole private               -- written beside the file first: if that fails, the file is as it was
  expose length
  use strict arg to
  signal on notready name unwritten
  signal on syntax name unwritten
  beside = ""; done = .false
  if \SysIsFile(to) then beside = to     -- (nothing there to lose)
  else do n = 1 to 99
    beside = to".new"n
    if \SysFileExists(beside) then leave
  end
  if beside \== to & SysFileExists(beside) then return .OodUi~text("cmp.notWritten", beside)
  s = .stream~new(beside)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then return .OodUi~text("cmp.notWritten", to)
  do k = 1 to length by self~BLOCK; s~charOut(self~read(k, self~BLOCK)); end
  s~close
  if .File~new(beside)~length \= length then signal unwritten
  if beside == to then return ""
  done = .true                            -- from here on the new bytes are safe in the file beside
  i = .stream~new(beside); i~open("READ")
  s = .stream~new(to)                     -- (written into, not put in its place: owner, rights and links stay)
  if s~open("WRITE REPLACE")~left(5) \== "READY" then do; i~close; call SysFileDelete beside; return .OodUi~text("cmp.notWritten", to); end
  do k = 1 to length by self~BLOCK; s~charOut(i~charIn(k, min(self~BLOCK, length - k + 1))); end
  i~close; s~close
  call SysFileDelete beside
  return ""
unwritten:
  if var("S") then s~close
  if done then return .OodUi~text("hex.beside", to, beside)
  if beside \== "" & beside \== to then call SysFileDelete beside
  return .OodUi~text("cmp.notWritten", to)
::method close
  expose source
  source~close

::class OodByteString public
::attribute length get
::method init
  expose text length
  use strict arg text
  length = text~length
::method read
  expose text
  use strict arg at, n
  return text~substr(at, n)
::method close

::class OodByteFile public                -- a file, its blocks of 64 KB kept: 64 of them, the last ones asked for
::constant SIZE 65536
::attribute length get
::method init
  expose path length stream kept order
  use strict arg path
  length = .File~new(path)~length
  stream = .nil; kept = .directory~new; order = .queue~new
::method open private
  expose path stream
  stream = .stream~new(path)
  if stream~open("READ")~left(5) \== "READY" then raise syntax 93.900 array("cannot be read:" path)
::method read
  expose stream
  use strict arg at, n
  if n > 4 * self~SIZE then return self~raw(at, n)
  b = (at - 1) % self~SIZE
  out = self~block(b)~substr((at - 1) // self~SIZE + 1, min(n, self~SIZE - (at - 1) // self~SIZE))
  do while out~length < n
    b += 1
    out ||= self~block(b)~left(min(n - out~length, self~SIZE))
  end
  return out
::method raw private
  expose stream length
  use strict arg at, n
  if stream == .nil then self~open
  signal on notready name short
  t = stream~charIn(at, n)
  if t~length = n then return t
short:
  why = .OodUi~text("hex.short")
  raise syntax 93.900 array(why)
::method block private
  expose kept order length
  use strict arg b
  t = kept[b]
  if t \== .nil then return t
  t = self~raw(b * self~SIZE + 1, min(self~SIZE, length - b * self~SIZE))
  kept[b] = t; order~queue(b)
  if order~items > 64 then kept~remove(order~pull)
  return t
::method close
  expose stream
  if stream \== .nil then stream~close
  stream = .nil

/* What is looked for: bytes, "??" for any one; or a text, whatever the case. */
::class OodBytePattern public
::attribute length get
::method hex class                        -- "4D5A ?? 00"; .nil: that is no such thing
  use strict arg typed
  t = oodHexTyped(typed)
  if t == "" | t~length // 2 = 1 then return .nil
  bytes = ""; any = .array~new
  do i = 1 to t~length by 2
    h = t~substr(i, 2)
    if h == "??" then do; any~append(i % 2 + 1); bytes ||= "00"x; end
    else if h~dataType("X") then bytes ||= h~x2c
    else return .nil
  end
  if any~items = bytes~length then return .nil
  return self~new(bytes, any)
::method text class                       -- caseless: a character set whose small and capital letters are the same then
  use strict arg bytes, set = .nil
  if bytes == "" then return .nil
  return self~new(bytes, .array~new, set)
::method init
  expose bytes any set length part partAt
  use strict arg bytes, any, set = .nil
  length = bytes~length
  if set \== .nil then bytes = set~capital(bytes)
  part = bytes; partAt = 1                -- the longest part without "??": that is looked for
  if any~items > 0 then do
    best = 0; from = 1
    do a over any~copy~~append(length + 1)
      if a - from > best then do; best = a - from; partAt = from; end
      from = a + 1
    end
    part = bytes~substr(partAt, best)
  end
::method fits private
  expose bytes any length
  use strict arg block, at
  if at < 1 | at + length - 1 > block~length then return .false
  t = block~substr(at, length)
  do a over any; t = t~overlay("00"x, a); end
  return t == bytes
::method firstIn
  expose any set part partAt
  use strict arg block, from = 1
  if set \== .nil then block = set~capital(block)
  p = from + partAt - 2
  do forever
    p = block~pos(part, p + 1)
    if p = 0 then return 0
    if any~items = 0 then return p
    if self~fits(block, p - partAt + 1) then return p - partAt + 1
  end
::method lastIn
  expose any set part partAt
  use strict arg block
  if set \== .nil then block = set~capital(block)
  p = block~length - part~length + 2      -- (one past the last place where it may start)
  do while p > 1
    p = block~lastPos(part, p + part~length - 2)
    if p = 0 then return 0
    if any~items = 0 then return p
    if self~fits(block, p - partAt + 1) then return p - partAt + 1
  end
  return 0

::routine oodHexTyped public              -- "4d 5a", "0x4D, 0x5A", "'4D5A'x": the digits alone
  use strict arg typed
  return typed~upper~changeStr("0X", "")~changeStr("\X", "")~changeStr("'X", "")~changeStr('"X', "")~translate("", " ,;:-'""" || "090A0D"x, " ")~space(0)

/* The characters of bytes. */
::class OodCharSet public
::attribute name get
::attribute short get
::method names class
  return .array~of("ISO 8859-1 (ASCII)", "EBCDIC 1047 (Open Systems)", "EBCDIC 037 (US, Canada)", "UTF-16, little end first (LE)", "UTF-16, big end first (BE)")
::method of class                         -- by number, as in names
  expose made
  use strict arg n
  if \var("MADE") then made = .array~new
  if \made~hasIndex(n) then do
    if n > 3 then made[n] = .OodCharSet16~new(n)
    else made[n] = self~new(n)
  end
  return made[n]
::method init
  expose name short chars toLatin fromLatin small large
  use strict arg n
  name = .OodCharSet~names[n]; short = .array~of("ISO", "1047", "037")[n]
  all = xrange("00"x, "FF"x)
  select case n
    when 2 then toLatin = (.resources~IBM1047~makeString("L", ""))~space(0)~x2c
    when 3 then toLatin = (.resources~IBM037~makeString("L", ""))~space(0)~x2c
    otherwise toLatin = all
  end
  fromLatin = .mutableBuffer~new("00"x~copies(256))
  do i = 1 to 256; fromLatin~overlay((i - 1)~d2c, toLatin~substr(i, 1)~c2d + 1); end
  fromLatin = fromLatin~string
  chars = .array~new(256)
  do i = 1 to 256
    c = toLatin~substr(i, 1)~c2d
    if c < 32 | (c >= 127 & c < 161) | c = 173 then chars[i] = "."
    else if c < 128 then chars[i] = c~d2c
    else chars[i] = (192 + c % 64)~d2c || (128 + c // 64)~d2c
  end
  small = self~of8(xrange("a", "z")); large = self~of8(xrange("A", "Z"))
::constant wide 0                         -- two bytes to a character?
::method isEbcdic; expose short; return short~dataType("W")
::method latinOf                          -- this set's bytes as ISO 8859-1
  expose toLatin
  use strict arg bytes
  return bytes~translate(toLatin, xrange("00"x, "FF"x))
::method of8                              -- ISO 8859-1 text as this set's bytes
  expose fromLatin
  use strict arg t
  return t~translate(fromLatin, xrange("00"x, "FF"x))
::method shown                            -- bytes as UTF-8, a dot for what has no picture
  expose chars
  use strict arg bytes
  out = .mutableBuffer~new
  do i = 1 to bytes~length; out~append(chars[bytes~subchar(i)~c2d + 1]); end
  return out~string
::method bytesOf                          -- a UTF-8 text in this set; .nil: a character that it has not
  use strict arg text
  latin = .mutableBuffer~new; i = 1
  do while i <= text~length
    c = text~subchar(i)~c2d
    if c < 128 then do; latin~append(text~subchar(i)); i += 1; iterate; end
    if c < 194 | c > 195 | i = text~length then return .nil
    latin~append(((c - 192) * 64 + text~subchar(i + 1)~c2d - 128)~d2c)
    i += 2
  end
  return self~of8(latin~string)
::method capital
  expose small large
  use strict arg bytes
  return bytes~translate(large, small)

/* UTF-16 (v0.111), two bytes to a character, counted from the file's start.  capital: of ASCII letters. */
::class OodCharSet16 public subclass OodCharSet
::attribute name get
::attribute short get
::constant wide 1
::method init
  expose name short big
  use strict arg n
  big = (n = 5); name = .OodCharSet~names[n]; short = .array~of("UTF-16 LE", "UTF-16 BE")[n - 3]
::method isEbcdic; return .false
::method cells                            -- what stands in the cell of each byte: a character in its first, .nil in its others
  expose big
  use strict arg bytes
  out = .array~new(bytes~length); i = 1; n = bytes~length
  do while i <= n
    if i = n then do; out[i] = "."; leave; end
    w = bytes~substr(i, 2); if \big then w = w~reverse
    c = w~c2d; k = 2
    if c >= 55296 & c < 57344 then do     -- a pair of two halves, or half of one
      v = 0; if c < 56320 & i + 3 <= n then do; v = bytes~substr(i + 2, 2); if \big then v = v~reverse; v = v~c2d; end
      if v >= 56320 & v < 57344 then do; c = 65536 + (c - 55296) * 1024 + v - 56320; k = 4; end
      else c = 0
    end
    if c < 32 | (c >= 127 & c < 161) | c = 173 | c >= 65534 & c < 65536 | (c >= 57344 & c < 63744) then out[i] = "."
    else out[i] = oodUtf8(c)
    i += k
  end
  return out
::method shown
  use strict arg bytes
  out = .mutableBuffer~new; a = self~cells(bytes)
  do i = 1 to bytes~length; if a~hasIndex(i) then out~append(a[i]); end
  return out~string
::method bytesOf
  expose big
  use strict arg text
  out = .mutableBuffer~new; i = 1
  do while i <= text~length
    k = oodCharNext(text, i); c = oodCodeOf(text~substr(i, k - i)); i = k
    if c < 0 then return .nil
    if c < 65536 then w = c~d2c(2)
    else w = (55296 + (c - 65536) % 1024)~d2c(2) || (56320 + (c - 65536) // 1024)~d2c(2)
    do j = 1 to w~length by 2
      if big then out~append(w~substr(j, 2))
      else out~append(w~substr(j, 2)~reverse)
    end
  end
  return out~string
::method capital
  use strict arg bytes
  return bytes~translate(xrange("A", "Z"), xrange("a", "z"))
::routine oodUtf8 public                  -- a character by its number
  use strict arg c
  if c < 128 then return c~d2c
  if c < 2048 then return (192 + c % 64)~d2c || (128 + c // 64)~d2c
  if c < 65536 then return (224 + c % 4096)~d2c || (128 + c % 64 // 64)~d2c || (128 + c // 64)~d2c
  return (240 + c % 262144)~d2c || (128 + c % 4096 // 64)~d2c || (128 + c % 64 // 64)~d2c || (128 + c // 64)~d2c
::routine oodCodeOf public                -- and its number; -1: bytes that are no UTF-8
  use strict arg t
  c = t~subchar(1)~c2d; n = t~length
  if n = 1 then do; if c < 128 then return c; return -1; end
  c = c - .array~of(0, 192, 224, 240)[n]
  do i = 2 to n; c = c * 64 + t~subchar(i)~c2d - 128; end
  return c
/* The bytes of each word of n (2, 4, 8) the other way round; the length is a multiple of n. */
::routine oodTurnWords public
  use strict arg b, n
  all = xrange("00"x, "FF"x); order = ""
  do i = 1 to 256 by n; order ||= all~substr(i, n)~reverse; end
  out = .mutableBuffer~new(, b~length)
  do i = 1 to b~length by 256
    t = b~substr(i, min(256, b~length - i + 1))
    out~append(order~left(t~length)~translate(t, all~left(t~length)))
  end
  return out~string

/* What bytes are as a value.  A kind: sort, bytes, order (L little end first, B big). */
::class OodByteValues public
::method kinds class
  return .array~of("U 1 B", "I 1 B", "U 2 L", "I 2 L", "U 4 L", "I 4 L", "U 8 L", "I 8 L", "F 4 L", "F 8 L", "U 2 B", "I 2 B", "U 4 B", "I 4 B", "U 8 B", "I 8 B", "F 4 B", "F 8 B", "H 4 B", "H 8 B", "P 0 B", "Z 0 B", "B 1 B", "T 4 L", "T 4 B")
::method sizeOf class                     -- how many bytes; packed decimal says itself where it ends
  use strict arg kind, bytes
  n = kind~word(2)
  if n > 0 then return n
  if kind~word(1) == "Z" then do          -- EBCDIC digits; C or D before the last one is its sign
    do i = 1 to min(16, bytes~length)
      h = bytes~subchar(i)~c2x
      if \h~right(1)~dataType("W") then leave
      if h~left(1) == "F" then iterate
      if h~left(1) == "C" | h~left(1) == "D" then return i
      leave
    end
    return i - 1
  end
  do i = 1 to min(16, bytes~length)
    h = bytes~subchar(i)~c2x
    if \h~left(1)~dataType("W") then return 0
    if "ABCDEF"~pos(h~right(1)) > 0 then return i
  end
  return 0
::method read class                       -- as text; "": too few bytes, or no such value
  use strict arg kind, bytes
  numeric digits 20
  parse var kind sort . order
  n = self~sizeOf(kind, bytes)
  if n = 0 | n > bytes~length then return ""
  b = bytes~left(n); if order == "L" then b = b~reverse
  select case sort
    when "U" then return b~c2d
    when "I" then return b~c2d(n)
    when "B" then return b~c2x~x2b
    when "P" then do
      h = b~c2x; d = h~left(h~length - 1)
      s = ""; if "BD"~pos(h~right(1)) > 0 then s = "-"
      d = d~strip("L", "0"); if d == "" then d = 0
      return s || d
    end
    when "Z" then do
      h = b~c2x; d = ""
      do i = 2 to h~length by 2; d ||= h~substr(i, 1); end
      s = ""; if h~substr(h~length - 1, 1) == "D" then s = "-"
      d = d~strip("L", "0"); if d == "" then d = 0
      return s || d
    end
    when "T" then return oodUnixTime(b~c2d)
    when "F" then return oodIeee(b)
    otherwise return oodHexFloat(b)
  end
::method write class                      -- a typed value as bytes; .nil: it does not go in
  use strict arg kind, typed, bytes = ""  -- bytes: those that are there (packed decimal keeps its length)
  numeric digits 40
  parse var kind sort n order
  typed = typed~strip
  signal on syntax name not
  select case sort
    when "U" then do
      if \typed~dataType("W") then return .nil
      if typed < 0 | typed >= 256 ** n then return .nil
      b = (typed + 0)~d2c(n)
    end
    when "I" then do
      if \typed~dataType("W") then return .nil
      if typed < -(256 ** n) / 2 | typed >= (256 ** n) / 2 then return .nil
      b = (typed + 0)~d2c(n)
    end
    when "B" then do
      if \typed~space(0)~dataType("B") | typed~space(0)~length \= 8 then return .nil
      b = typed~space(0)~b2x~x2c
    end
    when "P" then do
      k = self~sizeOf(kind, bytes)
      if k = 0 | \typed~dataType("W") then return .nil
      d = (abs(typed) + 0)~string
      if d~length > 2 * k - 1 then return .nil
      s = bytes~subchar(k)~c2x~right(1)
      if typed < 0 then s = "D"
      else if "BD"~pos(s) > 0 then s = "C"
      b = (d~right(2 * k - 1, "0") || s)~x2c
    end
    when "Z" then do
      k = self~sizeOf(kind, bytes)
      if k = 0 | \typed~dataType("W") then return .nil
      d = (abs(typed) + 0)~string
      if d~length > k then return .nil
      s = bytes~subchar(k)~c2x~left(1)
      if typed < 0 then s = "D"
      else if s == "D" then s = "C"
      b = d~right(k, "0")~translate("F0F1F2F3F4F5F6F7F8F9"x, "0123456789")
      b = b~left(k - 1) || (s || d~right(1))~x2c
    end
    when "T" then return .nil
    when "F" then b = oodIeeeBytes(typed, n)
    otherwise b = oodHexFloatBytes(typed, n)
  end
  if b == .nil then return .nil
  if order == "L" then b = b~reverse
  return b
not:
  return .nil

::routine oodUnixTime public              -- seconds since 1970 as a date and a time (UTC)
  use strict arg s
  numeric digits 20
  return date("S", s % 86400 + 719162, "B", "-") right(s // 86400 % 3600, 2, 0)":"right(s // 3600 % 60, 2, 0)":"right(s // 60, 2, 0)
::routine oodIeee public                  -- 4 or 8 bytes, the big end first, as a number: the fewest digits that give the same bytes
  use strict arg b
  numeric digits 40
  bits = b~c2x~x2b
  if b~length = 4 then do; e = 8; m = 23; bias = 127; short = 6; long = 9; end
  else do; e = 11; m = 52; bias = 1023; short = 15; long = 17; end
  sign = ""; if bits~left(1) = 1 then sign = "-"
  x = bits~substr(2, e)~right(16, "0")~b2x~x2d
  f = bits~substr(2 + e)~right(56, "0")~b2x~x2d
  if x = 2 ** e - 1 then do
    if f = 0 then return sign"infinity"
    return "no number (NaN)"
  end
  if x = 0 then do; if f = 0 then return sign"0"; x = 1; end
  else f += 2 ** m
  v = f * 2 ** (x - bias - m)             -- (Rexx: a whole power, also a negative one; 40 digits)
  if x = 1 then short = 2                 -- (the smallest have fewer digits; 2: "40" below is no whole number in one)
  do d = short to long
    numeric digits d
    t = v / 1                             -- (/: no noughts at the end)
    numeric digits 40
    if oodIeeeBytes(t, b~length)~bitAnd("7F"x, "FF"x) == b~bitAnd("7F"x, "FF"x) then leave
  end
  return sign || oodTiny(t)
::routine oodTiny                         -- 0.000000000029 as 2.9E-11
  use strict arg t
  if t = 0 | t >= 0.00001 | t~pos("E") > 0 then return t
  return t~format(1, , , 0)
::routine oodIeeeBytes public             -- a number as IEEE 754, rounded to the nearest, a tie to the even one
  use strict arg v, n
  numeric digits 40
  sign = 0; if v~strip~left(1) == "-" then sign = 1
  if v~strip~strip("L", "-")~caselessEquals("infinity") then v = "INF"
  else if \v~dataType("N") then return .nil
  if n = 4 then do; e = 8; m = 23; bias = 127; end
  else do; e = 11; m = 52; bias = 1023; end
  top = 2 ** e - 1
  if v == "INF" then do; x = top; f = 0; end
  else do
    v = abs(v)
    if v = 0 then do; x = 0; f = 0; end
    else do
      x = oodLog2(v)
      if x < 1 - bias then x = 1 - bias   -- (too small for a one in front: fewer digits)
      q = v * 2 ** (m - x)
      f = trunc(q); r = q - f
      if r > 0.5 | (r = 0.5 & f // 2 = 1) then f += 1
      if f >= 2 ** (m + 1) then do; f = f % 2; x += 1; end
      if f < 2 ** m then x = 0
      else do; x += bias; f -= 2 ** m; end
      if x >= top then return .nil        -- (larger than there is)
    end
  end
  bits = sign || x~d2x(4)~x2b~right(e) || f~d2x(14)~x2b~right(m)
  return bits~b2x~x2c
::routine oodLog2                         -- the whole number k with 2**k <= v < 2**(k+1)
  use strict arg v
  numeric digits 40
  parse value v~format(, , , 0) with . "E" ten
  if ten == "" then ten = 0
  k = trunc(ten * 3.321928)
  do while 2 ** k > v; k -= 1; end
  do while 2 ** (k + 1) <= v; k += 1; end
  return k
::routine oodHexFloat public              -- S/370's own: a sign, a power of 16 (64 more than it is), a fraction
  use strict arg b
  numeric digits 40
  x = b~subchar(1)~c2d; sign = ""
  if x >= 128 then do; sign = "-"; x -= 128; end
  f = b~substr(2)~c2d
  if f = 0 then return sign"0"
  v = f * 16 ** (x - 64 - 2 * (b~length - 1))
  do d = 6 + 9 * (b~length = 8) to 9 + 9 * (b~length = 8)
    numeric digits d
    t = v / 1
    numeric digits 40
    if oodHexFloatBytes(t, b~length)~bitAnd("7F"x, "FF"x) == b~bitAnd("7F"x, "FF"x) then leave
  end
  return sign || oodTiny(t)
::routine oodHexFloatBytes public
  use strict arg v, n
  numeric digits 40
  if \v~dataType("N") then return .nil
  sign = 0; if v < 0 | v~strip~left(1) == "-" then sign = 128
  v = abs(v)
  if v = 0 then return sign~d2c || "00"x~copies(n - 1)
  x = (oodLog2(v) + 4000) % 4 - 1000 + 1  -- 16**(x-1) <= v < 16**x
  f = trunc(v * 16 ** (2 * (n - 1) - x) + 0.5)
  if f >= 16 ** (2 * (n - 1)) then do; f = f % 16; x += 1; end
  if x + 64 > 127 then return .nil
  if x + 64 < 0 then return sign~d2c || "00"x~copies(n - 1)
  return (sign + x + 64)~d2c || f~d2c(n - 1)

::requires "OodUi.cls"
::requires "OodCells.cls"

-- which ISO 8859-1 character each byte is: made from glibc's iconv tables, 1 Jan 2027
::resource IBM1047
000102039C09867F978D8E0B0C0D0E0F101112139D8508871819928F1C1D1E1F
80818283840A171B88898A8B8C050607909116939495960498999A9B14159E1A
20A0E2E4E0E1E3E5E7F1A22E3C282B7C26E9EAEBE8EDEEEFECDF21242A293B5E
2D2FC2C4C0C1C3C5C7D1A62C255F3E3FF8C9CACBC8CDCECFCC603A2340273D22
D8616263646566676869ABBBF0FDFEB1B06A6B6C6D6E6F707172AABAE6B8C6A4
B57E737475767778797AA1BFD05BDEAEACA3A5B7A9A7B6BCBDBEDDA8AF5DB4D7
7B414243444546474849ADF4F6F2F3F57D4A4B4C4D4E4F505152B9FBFCF9FAFF
5CF7535455565758595AB2D4D6D2D3D530313233343536373839B3DBDCD9DA9F
::END
::resource IBM037
000102039C09867F978D8E0B0C0D0E0F101112139D8508871819928F1C1D1E1F
80818283840A171B88898A8B8C050607909116939495960498999A9B14159E1A
20A0E2E4E0E1E3E5E7F1A22E3C282B7C26E9EAEBE8EDEEEFECDF21242A293BAC
2D2FC2C4C0C1C3C5C7D1A62C255F3E3FF8C9CACBC8CDCECFCC603A2340273D22
D8616263646566676869ABBBF0FDFEB1B06A6B6C6D6E6F707172AABAE6B8C6A4
B57E737475767778797AA1BFD0DDDEAE5EA3A5B7A9A7B6BCBDBE5B5DAFA8B4D7
7B414243444546474849ADF4F6F2F3F57D4A4B4C4D4E4F505152B9FBFCF9FAFF
5CF7535455565758595AB2D4D6D2D3D530313233343536373839B3DBDCD9DA9F
::END
