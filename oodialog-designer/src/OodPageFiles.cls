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

/* OodPageFiles.cls -- the studio's files on the page: kept, and handed over.

   In the browser ooRexx/WASM's files are in memory and end with the page.
   This class watches one folder, the person's (and single files elsewhere,
   as the recovery file), and tells the page of each file made, changed or
   deleted; the page (site/studio-work.js) keeps them in the browser and
   offers them for download.  The page hands files the other way (an upload,
   a deletion) through its inbox, which is read here.  It watches, rather
   than asking each save to tell, so what a program run in the studio writes
   is kept as well.

     w = .OodPageFiles~new(page, "/home/rexx/work", .array~of("/tmp/x.recovery"))
     w~stamps("/home/rexx/work.times")    -- the times the files had, put back
     w~start                              -- on a thread of its own
     w~finish                             -- the last changes told, the watch ended

   page: an object with keep(path, base64, seconds: its time), gone(path),
   left(path, bytes) (too big, not kept) and take() ("" or "WRITE" or "DELETE",
   the path and base64, apart by "1F"x).  The page's is window.oodStudioWork;
   a test gives one of its own.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                        */

::options digits 20                      -- the times are ten digits long

::class OodPageFiles public
::constant LARGEST 26214400              -- bytes: a bigger file is not kept, and the page says so
::attribute every                        -- seconds between looks
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-24"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-24"

::method init
  expose page folder extras known ending ended
  use strict arg page, folder, extras = (.array~new)
  known = .directory~new; ending = .false; ended = .true
  self~every = 1
  if \SysIsFileDirectory(folder) then call SysMkDir folder

-- the files there now are the page's own, put back: known, not told again; their
-- times from a file of lines "seconds path"
::method stamps
  use strict arg file = ""
  if file \== "" then if SysFileExists(file) then do
    s = .stream~new(file)
    do while s~lines > 0
      parse value s~lineIn with seconds path
      if datatype(seconds, "W") then if SysFileExists(path) then call setTime path, seconds
    end
    s~close
  end
  self~look(.false)

::method start
  expose ending ended
  ending = .false; ended = .false
  forward message "WATCH" continue
  return self

::method watch unguarded
  expose ending ended
  reply
  do until ending
    call SysSleep self~every
    self~once
  end
  ended = .true

::method finish unguarded
  expose ending ended
  ending = .true
  do 100 while \ended; call SysSleep 0.05; end
  self~once

-- one look: what the page handed over, then what changed
::method once unguarded
  expose told
  signal on syntax name missed           -- a file going while it is read, the page busy: the next look has it
  self~inbox
  self~look(.true)
  told = .false
  return
missed:
  if told == .true then return           -- the same trouble at each look: said once, until a look goes well
  told = .true
  c = condition("O")
  .error~lineout("OodPageFiles:" c~message "(line" c~position")")
  return

::method inbox private unguarded
  expose page
  do 200
    parse value page~take~string with what "1F"x path "1F"x data
    if what == "" then return
    if what == "WRITE" then do
      call makeFolders path
      s = .stream~new(path)
      s~open("WRITE REPLACE"); s~charOut(data~decodeBase64); s~close
    end
    else if what == "DELETE" then call SysFileDelete path
  end

-- telling .false: only learn what is there
::method look private unguarded
  expose page folder extras known
  use strict arg telling
  call SysFileTree folder"/*", "f.", "FOS"
  paths = .array~new
  do i = 1 to f.0; paths~append(f.i); end
  do x over extras; if SysFileExists(x) then paths~append(x); end
  here = .set~new
  do p over paths
    here~put(p)
    file = .File~new(p)
    if \file~exists then iterate
    size = file~length
    stamp = file~lastModified~ticks
    k = known[p]
    if k \== .nil then if k[1] = stamp & k[2] = size & k[3] then iterate
    -- a file written in this second or the last may be written again within it: looked at once more
    settled = abs(.DateTime~new~ticks - stamp) > 2
    if size > self~LARGEST then do
      if telling & k == .nil then page~left(p, size)
      known[p] = .array~of(stamp, size, .true, "")
      iterate
    end
    s = .stream~new(p); s~open("READ"); data = s~charIn(1, size); s~close
    if telling then if k == .nil then self~put(p, data, stamp)
    else if k[2] \= size | k[4] \== data then self~put(p, data, stamp)
    known[p] = .array~of(stamp, size, settled, data)
    if settled then known[p][4] = ""     -- (its text is only needed while it may change unseen)
  end
  gone = .array~new
  do p over known~allIndexes
    if \here~hasIndex(p) then gone~append(p)
  end
  do p over gone
    known~remove(p)
    if telling then page~gone(p)
  end

::method put private unguarded
  expose page
  use strict arg path, data, stamp
  page~keep(path, data~encodeBase64, stamp)

-- a time that cannot be set is not worth stopping for
::routine setTime
  use strict arg path, seconds
  signal on syntax name skipped
  .File~new(path)~lastModified = .DateTime~fromTicks(seconds)
skipped:
  return

::routine makeFolders
  use strict arg path
  dir = path~left(path~lastPos("/") - 1)
  if dir == "" | SysIsFileDirectory(dir) then return 0
  call makeFolders dir
  return SysMkDir(dir)
