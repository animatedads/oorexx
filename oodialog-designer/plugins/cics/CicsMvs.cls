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

/* CicsMvs.cls -- (v0.89) a transaction under KICKS for TSO on AlchemyOS3xx (MVS 3.8j on the
   estate's own S/370).  KICKS is by Mike Noel; nothing of it is here.
   MVS is worked by the screen designer's Kicks.cls (lane screen-designer), used unchanged,
   in a process of its own: CicsDesk.rex.  It keeps the terminal, and gets one file for each
   thing that is asked of it.  Not on a page.
     system = .CicsMvs~new(rpgFolder, screensFolder, folder, home, volumes, work)
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class CicsMvs public subclass CicsSystem
::constant PATIENCE 900                    -- seconds for one answer: a compilation, or the start of KICKS
::attribute folder get
::method init
  expose folder n rows
  use strict arg rpgFolder, screensFolder, folder, home, volumes, work
  n = 0; rows = .array~new; q = "'"
  here = filespec("location", .context~package~name)
  call SysMkDir folder
  do x over .array~of(rpgFolder, screensFolder, folder, home, volumes, work, here)
    if x~pos(q) + x~pos(" ") > 0 then call oodRefuse x
  end
  address system "cd" q || folder || q "&& AOS_HOME="q || home || q "AOS_PROGRAM="q || here"CicsDesk.rex"q "REXX_PATH="q || rpgFolder":"screensFolder || q "sh" q || home"/aos.sh"q "desk" q || volumes || q q || work || q q || folder || q "> desk.log 2>&1 &"
  why = self~ask("begin", "")
  if why \== "" then call oodRefuse why
::method ask private                       -- one thing asked, one answer: "" or why not; the screen comes with it
  expose folder n rows
  use strict arg verb, rest
  n += 1
  call cageWrite folder"/ask.new", verb || "0a"x || rest
  call SysFileMove folder"/ask.new", folder"/ask."n
  started = .DateTime~new
  do until SysIsFile(folder"/say."n)
    call SysSleep 0.05
    if SysIsFile(folder"/ended") then return self~log
    if (.DateTime~new - started)~totalSeconds > self~PATIENCE then return "noAnswer" || "09"x || self~PATIENCE
  end
  a = cageRead(folder"/say."n)~makeArray("0a"x)
  rows = .array~new
  do i = 2 to a~items; rows~append(a[i]~left(80)); end
  if a~items = 0 then return ""
  return a[1]~changeStr("01"x, "0a"x)
::method log private                       -- the process is over: what it said last
  expose folder
  a = cageRead(folder"/desk.log")~makeArray("0a"x); out = ""
  do i = max(1, a~items - 5) to a~items; out = out || "0a"x || a[i]; end
  return "deskEnded" || "09"x || out
::method setUp
  expose folder
  use strict arg verb, name, lines
  if lines \== .nil then do
    file = name"."word("jcl bms cob", wordPos(verb, "job map program"))
    call cageWrite folder"/"file, lines~makeString("L", "0a"x) || "0a"x
    return self~ask("setup", verb file)
  end
  return self~ask("setup", verb name)
::method start
  why = self~ask("start", "")
  if why \== "" then call oodRefuse why
::method fields
  use strict arg map
  return self~ask("fields", map)
::method enter
  use strict arg text
  return self~ask("enter", text)
::method send
  use strict arg text
  return self~ask("send", text)
::method rows
  expose rows
  return rows
::method close
  expose folder
  call cageWrite folder"/stop", "stop"
  do 100 while \SysIsFile(folder"/ended"); call SysSleep 0.05; end
  return ""

::requires "OodPlugins.cls"
::requires "CicsScript.cls"
::requires "../cage/CageEstate.cls"
