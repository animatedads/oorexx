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

/* OodArchiveMerge.cls -- (v0.110) what differs in two zip files, taken over from one to the other.
     m = .OodArchiveMerge~new(bytes1, bytes2)
     m~comparison                           -- an OodArchiveCompare of the two as they are now
     m~take(entries, 2)                     -- made in file 2 as it is in file 1 (1: the other way); how many
     m~put(2, "src/a.rex", data)            -- another content for a part
     m~bytes(2);  m~isChanged(2);  m~undo
   A part goes over as it is packed, its date and attributes with it; all other parts keep their bytes and
   their order (a new one comes behind them), and so does the file's comment.  Plain zip files only: the parts of a
   Word or Excel file hang together, and taking one alone could make it unreadable (m~refuses).
   Design: docs/COMPARE.md ("Archives and documents").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 18

::class OodArchiveMerge public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::attribute comparison get
::attribute refuses get
::attribute archives get                  -- two OodArchive, as they are now
::method init
  expose now first steps
  use strict arg a, b
  now = .array~of(a, b); first = now~copy; steps = .array~new
  self~again
::method again private
  expose now archives comparison refuses read
  if \var("READ") then do; read = .array~new; archives = .array~new; end
  do i = 1 to 2
    if read~hasIndex(i) then if read[i] == now[i] then iterate
    archives[i] = .OodArchive~new(now[i]); read[i] = now[i]
  end
  refuses = ""; if archives[1]~kind \== "ZIP" | archives[2]~kind \== "ZIP" then refuses = .OodUi~text("ar.noTaking")
  comparison = .OodArchiveCompare~new(archives[1], archives[2])
::method bytes
  expose now
  use strict arg side
  return now[side]
::method isChanged
  expose now first
  use strict arg side
  return now[side] \== first[side]
::method saved
  expose now first
  use strict arg side
  first[side] = now[side]
::method canUndo
  expose steps
  return steps~items > 0
::method undo
  expose now steps
  if steps~items = 0 then return .false
  now = steps~lastItem; steps~delete(steps~last)
  self~again
  return .true
::method step private
  expose now steps
  use strict arg side, new
  steps~append(now~copy); if steps~items > 50 then steps~delete(1)
  now[side] = new
  self~again
::method take
  expose now archives refuses
  use strict arg entries, to
  if refuses \== "" then return 0
  from = 3 - to; s = records(archives[from], now[from]); t = records(archives[to], now[to]); done = 0
  do e over entries
    if e[2] == "SAME" | e[5]~left(1) \== "2" then iterate
    name = e[1]
    if \s["AT"]~hasIndex(name) then do; t["AT"]~remove(name); done += 1; iterate; end   -- (the other file has it not)
    if \t["AT"]~hasIndex(name) then t["ORDER"]~append(name)
    t["AT"][name] = s["AT"][name]; done += 1
  end
  if done > 0 then self~step(to, together(t))
  return done
::method put                              -- "" or why not
  expose now archives refuses
  use strict arg side, name, data
  if refuses \== "" then return refuses
  t = records(archives[side], now[side]); r = t["AT"][name]
  if r == .nil then return .OodUi~text("cmp.notThere", name)
  t["AT"][name] = packed(r, name, data)
  self~step(side, together(t))
  return ""

::routine records                         -- "ORDER": names as they lie; "AT": name -> .array~of(local record, central record); "END"
  use strict arg a, bytes
  zip = a~zip; bin = oodZipPackage("ZipBinary.cls")~findClass("ZipBinary")
  central = .directory~new; p = zip~centralOffset; end = p + zip~centralSize
  do while p < end
    n = 46 + bin~le16(bytes, p + 28) + bin~le16(bytes, p + 30) + bin~le16(bytes, p + 32)
    central[bytes~substr(p + 46, bin~le16(bytes, p + 28))] = bytes~substr(p, n); p += n
  end
  e = zip~entries~copy; starts = .array~new
  do x over e; starts~append(x~localOffset~right(12, 0) x~name); end
  starts = starts~sort; out = .directory~new; out["ORDER"] = .array~new; out["AT"] = .directory~new
  do i = 1 to starts~items
    at = starts[i]~left(12) + 1; name = starts[i]~substr(14); next = zip~centralOffset
    if i < starts~items then next = starts[i + 1]~left(12) + 1
    out["ORDER"]~append(name); out["AT"][name] = .array~of(bytes~substr(at, next - at), central[name])
  end
  out["FRONT"] = ""; if starts~items > 0 then out["FRONT"] = bytes~left(starts[1]~left(12) + 0)   -- (a program that unpacks itself)
  out["COMMENT"] = zip~archiveComment
  return out
::routine together
  use strict arg t
  bin = oodZipPackage("ZipBinary.cls")~findClass("ZipBinary")
  out = .mutableBuffer~new(t["FRONT"], 1000000); central = .mutableBuffer~new; n = 0
  do name over t["ORDER"]
    r = t["AT"][name]; if r == .nil then iterate
    central~append(r[2]~overlay(bin~put32(out~length), 43)); out~append(r[1]); n += 1
  end
  at = out~length; c = central~string
  return out~append(c, "504B0506"x, "00000000"x, bin~put16(n), bin~put16(n), bin~put32(c~length), bin~put32(at), bin~put16(t["COMMENT"]~length), t["COMMENT"])~string
::routine packed                          -- the records of a part with another content, dated now
  use strict arg old, name, data
  bin = oodZipPackage("ZipBinary.cls")~findClass("ZipBinary"); z = oodZipPackage("Compress.cls")~findClass("Compress")~new
  method = 0; body = data
  if data~length > 64 & data~length < 2000000 then do; b = z~deflateFixed(data); if b~length < data~length then do; body = b; method = 8; end; end
  d = .DateTime~new
  when = bin~put16(d~hours * 2048 + d~minutes * 32 + d~seconds % 2) || bin~put16((d~year - 1980) * 512 + d~month * 32 + d~day)
  c = old[2]; utf8 = bin~le16(c, 9) % 2048 // 2
  same = bin~put16(utf8 * 2048) || bin~put16(method) || when || z~crc32(data) || bin~put32(body~length) || bin~put32(data~length)   -- flags to sizes
  n = bin~le16(c, 29); note = c~right(bin~le16(c, 33))
  return .array~of("504B0304"x || "1400"x || same || bin~put16(n) || "0000"x || name || body, -
                   c~left(6) || "1400"x || same || bin~put16(n) || "0000"x || c~substr(33, 14) || name || note)   -- (without its extra field: that may hold another date)

::requires "OodUi.cls"
::requires "OodArchive.cls"
