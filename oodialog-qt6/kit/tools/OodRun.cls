/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* OodRun.cls -- runs an ooDialog program natively on Linux with the kit's Qt6 renderer.
 * Used by oodrun.rex, kitcheck.rex and kittest.rex.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-23.
 *
 * A program runs as its own rexx process, with the kit on its paths:
 *   LD_LIBRARY_PATH  KIT/lib                  (liboodqt.so, the renderer)
 *   REXX_PATH        KIT/rexx                 (ooDialog.cls, oodWeb.cls, ooShapes.cls, js.cls)
 *                    KIT/designer/data/lib    (the object layer a bound design requires)
 *                    KIT/packages/.../src     (the logging and resource-reader packages)
 * By default it runs in a fresh directory under TMPDIR, as the Designer page runs it in a fresh
 * /home/rexx: the program, and for a bound design (one that requires MappedObjects.cls) a fresh copy
 * of the example database, ent/.  So every run starts from the example data, as in the page.
 * With here = .true it runs in its own directory instead, for a program that needs files beside it.
 */
::class OodRun public
::attribute kit get
::attribute work get                   -- the directory of the last run
::method init
  expose kit log
  use strict arg kit
  log = .LogNullLogger~instance
::method useLogger
  expose log
  use strict arg log

::method rexxPath                       -- the kit's part of REXX_PATH, then the caller's
  expose kit
  p = kit"/rexx:"kit"/designer/data/lib:"kit"/packages/oorexx_win_resources/src:" ||,
      kit"/packages/oorexx_logging_stream_target_v0.1/src:"kit"/packages/oorexx_logging_v0.7/src:"kit"/tools"
  old = value("REXX_PATH",, "ENVIRONMENT")
  if old \== "" then p = p":"old
  return p

::method environment                    -- the variables a program's process needs, as a shell prefix
  expose kit
  use strict arg platform = "", steps = "", home = ""
  ld = value("LD_LIBRARY_PATH",, "ENVIRONMENT")
  libs = kit"/lib"
  if ld \== "" then libs = libs":"ld
  env = 'LD_LIBRARY_PATH="'libs'" REXX_PATH="'self~rexxPath'"'
  if platform \== "" then env = env "QT_QPA_PLATFORM="platform
  if steps \== "" then env = env 'OODQT_STEPS="'steps'"'
  if home \== "" then env = env 'OODQT_HOME="'home'" OODQT_DELIVER="'home'/.deliver"'
  return env

/* run: answers a directory with code (the program's exit code), error (its first Rexx error line and
 * the message after it, or ""), shown (did a "wait .ood-dlg" step pass), stderr (all of it). */
::method requiredBeside                    -- the files in the program's folder that its ::requires name, and that theirs name
  use strict arg path
  dir = filespec("location", path)
  found = .array~new
  seen = .set~of(path)
  todo = .queue~of(path)
  do while todo~items > 0
    do line over self~readFile(todo~pull)~makeArray
      parse var line word1 rest
      if word1~caselessCompare("::requires") \= 0 then iterate
      rest = rest~strip
      q = rest~left(1)
      if q \== '"' & q \== "'" then iterate
      parse var rest (q) name (q) .
      if name~pos("/") > 0 | name~pos("\") > 0 then iterate    -- (in a folder of its own: not beside it)
      f = dir || name
      if \sysFileExists(f) | seen~hasIndex(f) then iterate
      seen~put(f)
      found~append(f)
      todo~queue(f)
    end
  end
  return found

::method run
  expose kit log work
  use strict arg program, here = .false, platform = "", steps = "", seconds = 0
  call on halt name halted              -- Ctrl+C (v0.23.0): the program stops; this goes on to tidy up and say so
  stopped = .false
  path = qualify(program)
  if \sysFileExists(path) then raise syntax 93.900 array("oodrun: no such program:" program)
  name = filespec("name", path)
  base = name~left(name~lastPos(".") - 1)
  text = self~readFile(path)
  bound = text~caselessPos('"MappedObjects.cls"') > 0
  if here then work = filespec("location", path)~strip("T", "/")
  else do
    tmp = value("TMPDIR",, "ENVIRONMENT")
    if tmp == "" then tmp = "/tmp"
    work = tmp"/oodrun-"base"-"random(1, 99999)
    address system 'mkdir -p "'work'" && cp "'path'" "'work'/"'
    if bound then address system 'cp -r "'kit'/designer/data/ent" "'work'/ent"'
    besides = self~requiredBeside(path)   -- the files beside it that it requires, and theirs (kit 0.9)
    do f over besides
      address system 'cp "'f'" "'work'/"'
    end
    if besides~items > 0 then log~log(.Log~INFO, "with" besides~items "file(s) it requires from beside it")
  end
  dir = filespec("location", path)~strip("T", "/")
  names = .WindowsNames~new(dir)~plan        -- Windows names, as the page adds them (v0.23.0): "support\View.rex" for Support/View.rex
  added = .array~new
  do alias over names~allIndexes~sort
    if here then to = alias                  -- beside the real files, for this run only
    else if filespec("location", alias)~strip("T", "/") == dir then to = work"/"filespec("name", alias)
    else iterate                             -- (a name used only in a folder below: not in the copy)
    if sysFileExists(to) then iterate
    address system 'cp "'names[alias]'" "'to'"'
    added~append(to)
  end
  if added~items > 0 then log~log(.Log~INFO, "with" added~items "Windows file name(s) added (as" filespec("name", added[1])")")
  log~log(.Log~INFO, "program" path)
  note = ""
  if bound then note = " (a bound design: with a fresh copy of the example database, ent/)"
  log~log(.Log~INFO, "runs in" work || note)
  err = work"/.oodrun-"random(1, 99999)".err"
  limit = ""
  if seconds > 0 then limit = "timeout -k 2" seconds
  address system 'cd "'work'" &&' self~environment(platform, steps, work) limit 'rexx "'work"/"name'" 2> "'err'"'
  code = rc
  problems = self~readFile(err)
  call sysFileDelete err
  if here then do f over added                -- the names added beside the user's files go again
    call sysFileDelete f
  end
  if added~items > 0 & here then log~log(.Log~INFO, "the" added~items "Windows file name(s) added for the run removed")
  answer = .directory~new
  answer["CODE"] = code
  answer["STDERR"] = problems
  answer["SHOWN"] = problems~pos("ok: wait .ood-dlg") > 0      -- the steps' "wait .ood-dlg" passed: a dialog showed
  errorLine = ""
  do line over problems~makeArray("0a"x)
    -- Error 4 (HALT) is a time limit stopping the program, not the program failing
    if line~word(1) == "Error" & line~word(2) \== "4" & line~pos(" running ") > 0 then do
      errorLine = line~strip
      at = problems~pos(line) + line~length
      errorLine = errorLine problems~substr(at)~strip("L", "0a"x)~makeArray("0a"x)[1]~strip
      leave
    end
  end
  answer["ERROR"] = errorLine
  answer["STOPPED"] = stopped
  if stopped then do                         -- the program's own "Error 4 ... interrupted" lines say nothing more
    answer["ERROR"] = ""
    answer["STDERR"] = ""
  end
  return answer
halted:
  stopped = .true
  return

::method readFile
  use strict arg path
  if \sysFileExists(path) then return ""
  s = .stream~new(path)
  text = s~charIn(1, s~chars)
  s~close
  return text~changeStr("0d0a"x, "0a"x)

::method interesting                   -- error lines worth showing, without Qt's platform chatter and the player's steps
  use strict arg text
  out = .array~new
  do line over text~makeArray("0a"x)
    if line~pos("XDG_RUNTIME_DIR") > 0 | line~pos("This plugin does not support") > 0 then iterate
    if line~pos("step") > 0 & line~pos(" ok: ") > 0 then iterate
    if line~strip == "" then iterate
    out~append(line)
  end
  return out

::requires "../packages/oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls"
::requires "WindowsNames.cls"
