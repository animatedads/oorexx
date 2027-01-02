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

/* OodTextSet.cls -- (v0.110) the character sets that texts are kept in: read into UTF-8, which the
   editor works in, and written back as they were.
     s = .OodTextSet~detect(bytes)          -- by a mark at the front, else by what the bytes can be
     s = .OodTextSet~of("EBCDIC 1047")      -- or as the person says; names: .OodTextSet~names
     text = s~decode(bytes)
     bytes = s~encode(text)                 -- .nil if it cannot be; s~why says which character, and where
   Nothing is lost: what is read and not changed is written byte for byte as it was.  Bytes that are no text are
   left as they are (name "").  EBCDIC is never guessed.  "lines of 80": records without line
   ends, as a partitioned dataset's member comes; blanks at a record's end are put there again.
   Design: docs/EDITOR.md ("Character sets").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::class OodTextSet public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant LOOKED 300000                  -- bytes that are looked at to find out (UTF-8 is not changed, so that a wrong guess loses nothing)
::attribute name get
::attribute why get
::method names class
  return .array~of("UTF-8", "UTF-8 with mark", "UTF-16 little end first", "UTF-16 big end first", "Windows-1252", "ISO 8859-1", -
                   "EBCDIC 1047", "EBCDIC 037", "EBCDIC 1047, lines of 80", "EBCDIC 037, lines of 80")
::method of class
  use strict arg name
  return self~new(name)
::method detect class
  use strict arg bytes
  if bytes~left(3) == "EFBBBF"x then return self~new("UTF-8 with mark")
  if bytes~length // 2 = 0 then do
    if bytes~left(2) == "FFFE"x then do; s = self~new("UTF-16 little end first"); if s~fits(bytes) then return s; end
    if bytes~left(2) == "FEFF"x then do; s = self~new("UTF-16 big end first"); if s~fits(bytes) then return s; end
  end
  some = bytes~left(min(self~LOOKED, bytes~length))
  if oodIsAscii(some) then return self~new("UTF-8")
  if bytes~left(4) == "%PDF" | some~verify("0001020304050607080E0F101112131415161718191C1D1E1F"x, "M") > 0 then return self~new("")
  i = some~verify(.OodTextSet~ascii)
  do while i > 0
    k = oodCharNext(some, i); if k = i + 1 then if i < some~length - 3 | some~length = bytes~length then return self~new("Windows-1252")
    i = some~verify(.OodTextSet~ascii, , k)
  end
  return self~new("UTF-8")
::attribute ascii class get
::method init class
  expose ascii
  self~init:super
  ascii = xrange("00"x, "7F"x)
::method init
  expose name why lf mark high
  use strict arg name
  why = ""; lf = "15"x; mark = .true      -- lf: EBCDIC's line end, 15 (NL) or 25 (LF), as it is in the file
::method short                            -- for the line at the foot
  expose name
  if name == "" then return ""
  return name~changeStr(" with mark", "+")~changeStr(" little end first", " LE")~changeStr(" big end first", " BE")~changeStr(", lines of ", "/")
::method isSame
  expose name
  use strict arg other
  return name == other~name
::method fits private                     -- UTF-16: pairs as they have to be, and nothing that no text has
  expose name
  use strict arg bytes
  some = bytes~left(min(20000, bytes~length)); big = name~pos("big") > 0
  do i = 3 to some~length - 1 by 2
    w = some~substr(i, 2); if \big then w = w~reverse
    if w << "0009"x | (w >> "000D"x & w << "0020"x & w \== "001B"x) then return .false
  end
  return .true
::method decode
  expose name lf mark
  use strict arg bytes
  select
    when name == "" | name == "UTF-8" then return bytes
    when name == "UTF-8 with mark" then do; mark = bytes~left(3) == "EFBBBF"x; if mark then return bytes~substr(4); return bytes; end
    when name~left(6) == "UTF-16" then do
      big = name~pos("big") > 0; i = 1; m = "FFFE"x; if big then m = "FEFF"x
      mark = bytes~left(2) == m; if mark then i = 3
      return from16(bytes, i, big)
    end
    when name~left(6) == "EBCDIC" then do
      width = self~width
      if width > 0 then do
        out = .mutableBuffer~new(, bytes~length + 1000); n = bytes~length
        do i = 1 to n by width; out~append(bytes~substr(i, min(width, n - i + 1))~strip("T", "40"x), "15"x); end
        bytes = out~string
      end
      t = bytes~translate(self~table(.false), xrange("00"x, "FF"x))
      lf = "15"x; if width = 0 & t~pos("0A"x) > 0 & t~pos("85"x) = 0 then lf = "25"x
      if lf == "15"x then t = t~translate("850A"x, "0A85"x)   -- (a 25 among them is shown as the sign 85)
      return to8(t, latin())
    end
    when name == "ISO 8859-1" then return to8(bytes, latin())
    otherwise return to8(bytes, windows())
  end
::method width private
  expose name
  if name~pos("lines of") = 0 then return 0
  return name~word(name~words)
::method encode
  expose name lf mark why
  use strict arg text
  why = ""
  select
    when name == "" | name == "UTF-8" then return text
    when name == "UTF-8 with mark" then do; if mark then return "EFBBBF"x || text; return text; end
    when name~left(6) == "UTF-16" then do
      big = name~pos("big") > 0; m = ""; if mark then do; m = "FFFE"x; if big then m = "FEFF"x; end
      r = to16(text, big); if r~isA(.array) then return self~cannot(text, r[1])
      return m || r
    end
    when name~left(6) == "EBCDIC" then do
      t = from8(text, latin()); if t~isA(.array) then return self~cannot(text, t[1])
      if lf == "15"x then t = t~translate("850A"x, "0A85"x)
      t = t~translate(self~table(.true), xrange("00"x, "FF"x))
      width = self~width; if width = 0 then return t
      out = .mutableBuffer~new(, t~length * 2); no = 0
      if t~right(1) == "15"x then t = t~left(t~length - 1)
      else if t == "" then return ""
      do l over t~makeArray("15"x)
        no += 1
        if l~length > width then do; why = .OodUi~text("ts.tooLong", no, width); return .nil; end
        out~append(l~left(width, "40"x))
      end
      return out~string
    end
    otherwise do
      high = windows(); if name == "ISO 8859-1" then high = latin()
      r = from8(text, high); if r~isA(.array) then return self~cannot(text, r[1])
      return r
    end
  end
::method cannot private
  expose why name
  use strict arg text, at
  line = text~left(at - 1)~countStr("0A"x) + 1
  why = .OodUi~text("ts.notIn", text~substr(at, oodCharNext(text, at) - at), line, name)
  return .nil
::method table private                    -- EBCDIC: 256 bytes, to Latin 1 or from it
  expose name
  use strict arg back
  n = 2; if name~pos("037") > 0 then n = 3
  s = .OodCharSet~of(n)
  from = s~of8(xrange("00"x, "FF"x)); if back then return from
  to = .mutableBuffer~new("00"x~copies(256))
  do i = 1 to 256; to~overlay((i - 1)~d2c, from~subchar(i)~c2d + 1); end
  return to~string

::routine latin                           -- the characters of the bytes 80 to FF, as UTF-8
  if .local~hasEntry("OOD.SET.LATIN") then return .local["OOD.SET.LATIN"]
  a = .array~new; do i = 128 to 255; a[i] = utf8(i); end
  .local["OOD.SET.LATIN"] = a
  return a
::routine windows
  if .local~hasEntry("OOD.SET.WINDOWS") then return .local["OOD.SET.WINDOWS"]
  a = latin()~copy; i = 128
  do h over "20AC 0081 201A 0192 201E 2026 2020 2021 02C6 2030 0160 2039 0152 008D 017D 008F 0090 2018 2019 201C 201D 2022 2013 2014 02DC 2122 0161 203A 0153 009D 017E 0178"~makeArray(" "); a[i] = utf8(h~x2d); i += 1; end
  .local["OOD.SET.WINDOWS"] = a
  return a
::routine utf8
  use strict arg n
  if n < 128 then return n~d2c
  if n < 2048 then return (192 + n % 64)~d2c || (128 + n // 64)~d2c
  if n < 65536 then return (224 + n % 4096)~d2c || (128 + n % 64 // 64)~d2c || (128 + n // 64)~d2c
  return (240 + n % 262144)~d2c || (128 + n % 4096 // 64)~d2c || (128 + n % 64 // 64)~d2c || (128 + n // 64)~d2c
::routine codeOf                          -- of the character c, UTF-8; a byte that is none: -1
  use strict arg c
  select case c~length
    when 1 then do; n = c~c2d; if n > 127 then return -1; return n; end
    when 2 then return (c~subchar(1)~c2d - 192) * 64 + c~subchar(2)~c2d - 128
    when 3 then return (c~subchar(1)~c2d - 224) * 4096 + (c~subchar(2)~c2d - 128) * 64 + c~subchar(3)~c2d - 128
    otherwise return (c~subchar(1)~c2d - 240) * 262144 + (c~subchar(2)~c2d - 128) * 4096 + (c~subchar(3)~c2d - 128) * 64 + c~subchar(4)~c2d - 128
  end
::routine to8
  use strict arg bytes, high
  ascii = .OodTextSet~ascii; at = 1; i = bytes~verify(ascii); if i = 0 then return bytes
  out = .mutableBuffer~new(, bytes~length * 2)
  do while i > 0
    if i > at then out~append(bytes~substr(at, i - at))
    out~append(high[bytes~subchar(i)~c2d]); at = i + 1; i = bytes~verify(ascii, , at)
  end
  return out~append(bytes~substr(at))~string
::routine from8                           -- bytes, or .array~of(place of the character that the set has not)
  use strict arg text, high
  ascii = .OodTextSet~ascii; at = 1; i = text~verify(ascii); if i = 0 then return text
  back = .directory~new; do k over high~allIndexes; back[high[k]] = k~d2c; end
  out = .mutableBuffer~new(, text~length)
  do while i > 0
    if i > at then out~append(text~substr(at, i - at))
    at = oodCharNext(text, i); b = back[text~substr(i, at - i)]
    if b == .nil then return .array~of(i)
    out~append(b); i = text~verify(ascii, , at)
  end
  return out~append(text~substr(at))~string
::routine from16
  use strict arg bytes, i, big
  out = .mutableBuffer~new(, bytes~length); n = bytes~length
  do i = i to n - 1 by 2
    w = bytes~substr(i, 2); if \big then w = w~reverse
    if w << "0080"x then do; out~append(w~right(1)); iterate; end
    c = w~c2d
    if c >= 55296 & c < 56320 & i + 3 <= n then do
      v = bytes~substr(i + 2, 2); if \big then v = v~reverse
      v = v~c2d; if v >= 56320 & v < 57344 then do; c = 65536 + (c - 55296) * 1024 + v - 56320; i += 2; end
    end
    out~append(utf8(c))                   -- (half a pair alone: written back as it was)
  end
  if (n - i) // 2 = 0 & i = n then out~append(bytes~right(1))
  return out~string
::routine to16
  use strict arg text, big
  out = .mutableBuffer~new(, text~length * 2 + 2); i = 1; n = text~length
  do while i <= n
    k = oodCharNext(text, i); c = text~substr(i, k - i)
    if c~length = 1 then do; if c >> "7F"x then return .array~of(i); w = "00"x || c; end
    else do
      v = codeOf(c)
      if v < 65536 then w = v~d2c(2)
      else do
        v -= 65536; a = (55296 + v % 1024)~d2c(2); b = (56320 + v // 1024)~d2c(2)
        if \big then do; a = a~reverse; b = b~reverse; end
        out~append(a, b); i = k; iterate
      end
    end
    if \big then w = w~reverse
    out~append(w); i = k
  end
  return out~string

::requires "OodUi.cls"
::requires "OodBytes.cls"
::requires "OodCells.cls"
