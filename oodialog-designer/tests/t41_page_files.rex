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

/* t41_page_files.rex -- the studio's files on the page (v0.81), with a page
   that is an object here: made, changed (in the same second too), in a
   folder, by the page (an upload, a deletion), gone, too big, a file
   elsewhere, the times put back.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).

   usage: rexx t41_page_files.rex   (REXX_PATH: src) */
checks = 0; fails = 0
dir = directory()"/t41_work"
address system 'rm -rf "'dir'"'
extra = directory()"/t41.recovery"
call SysFileDelete extra
pg = .FakePage~new
w = .OodPageFiles~new(pg, dir, .array~of(extra))
w~stamps
call check "the folder is made; nothing told", SysIsFileDirectory(dir) & pg~said == ""
call write dir"/a.rex", "say 1"
w~once
call check "a file made: put", pg~said == "put a.rex say 1"
w~once
call check "  told once", pg~said == ""
call write dir"/a.rex", "say 2"
w~once
call check "changed in the same second, the same length: put", pg~said == "put a.rex say 2"
call SysMkDir dir"/lib"
call write dir"/lib/b c.cls", "00FF0A"x
w~once
call check "in a folder, a space in its name, bytes kept", pg~said == "put lib/b c.cls" "00FF0A"x
call write extra, "unsaved"
w~once
call check "a file elsewhere that was asked for", pg~said == "put t41.recovery unsaved"
pg~hand("WRITE", dir"/up/loaded/x.rex", "from the person")
w~once
call check "an upload: written, its folders made, and put", charin(dir"/up/loaded/x.rex", 1, 99) == "from the person" & pg~said == "put up/loaded/x.rex from the person"
call stream dir"/up/loaded/x.rex", "C", "CLOSE"
pg~hand("DELETE", dir"/a.rex", "")
w~once
call check "a deletion asked by the page: gone", \SysFileExists(dir"/a.rex") & pg~said == "gone a.rex"
call SysFileDelete extra
w~once
call check "a file gone: told", pg~said == "gone t41.recovery"
-- a page that fails once: the next look tells it
pg~failing = .true
call write dir"/c.rex", "say 3"
w~once
call check "the page fails: nothing lost", pg~said == ""
pg~failing = .false
w~once
call check "  told at the next look", pg~said == "put c.rex say 3"
-- the times put back
call lineout directory()"/t41.times", "1700000000" dir"/c.rex"; call lineout directory()"/t41.times"
w2 = .OodPageFiles~new(pg, dir)
w2~stamps(directory()"/t41.times")
call check "a time put back", .File~new(dir"/c.rex")~lastModified~ticks = 1700000000
w2~once
call check "  and what was put back is not told again", pg~said == ""
-- on its own thread
w2~every = 0.1
w2~start
call write dir"/d.rex", "say 4"
call SysSleep 0.5
call check "watching on its own thread", pg~said == "put d.rex say 4"
call write dir"/e.rex", "say 5"
w2~finish
call check "the last change is told as it ends", pg~said == "put e.rex say 5"
address system 'rm -rf "'dir'"'
call SysFileDelete directory()"/t41.times"
say "t41_page_files:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0

write: procedure
  use arg f, text
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(text); s~close
  return

check: procedure expose checks fails
  use arg what, ok
  checks += 1
  if ok then say "  ok  " what
  else do; fails += 1; say "  FAIL" what; end
  return

::requires "OodPageFiles.cls"

::class FakePage
::attribute failing
::method init
  expose lines box failing
  lines = .array~new; box = .queue~new; failing = .false
::method short private
  use arg p
  if p~pos("/t41_work/") > 0 then return p~substr(p~pos("/t41_work/") + 10)
  return filespec("name", p)
::method keep unguarded
  expose lines failing
  use arg p, data, at
  if failing then raise syntax 93.900 array("the page is not there")
  lines~append("put" self~short(p) data~decodeBase64)
::method gone unguarded
  expose lines
  use arg p
  lines~append("gone" self~short(p))
::method left unguarded
  expose lines
  use arg p, n
  lines~append("left" self~short(p))
::method hand
  expose box
  use arg what, p, data
  box~queue(what || "1F"x || p || "1F"x || data~encodeBase64)
::method take unguarded
  expose box
  x = box~pull
  if x == .nil then return ""
  return x
::method said                              -- what it was told since it was last asked
  expose lines
  out = lines~makeString("L", "|")
  lines~empty
  return out
