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
/* oodqt_round.rex -- one qualification round: the whole suite offscreen, then on xcb, with a running log.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Sonnet 5.6), 2026-12-31.
 *
 *   rexx tools/oodqt_round.rex --logs DIR [--timeout SECONDS] and the options of oodqt_suite.rex but --platform
 *
 * --logs     a folder for suite-offscreen.log and suite-xcb.log (made if it is not there)
 * --timeout  the longest one run may take, in seconds (3000)
 * --shots    pictures go into DIR/offscreen and DIR/xcb
 *
 * oodqt_suite.rex runs twice, once as it is and once under xvfb-run with --platform xcb.  Each test that
 * finishes is reported here as it happens, counted.  At the end: both "suite on ..." lines, every FAIL line
 * and the stale-dialect line.  Exit 0 only if both runs ran to their end and every test passed; 2 on a
 * wrong command line.
 */
parse arg argline
return .OodQtRound~new~run(argline)

::class OodQtRound
::method init
  expose log
  log = .ToolProgress~new("oodqt-round", self, "RUN")~logger

::method run
  expose log logs timeLimit shots
  use strict arg argline
  shots = ""
  logs = ""
  timeLimit = 3000
  pass = ""
  do while argline \= ""
    parse var argline word value argline
    select
      when word == "--logs" then logs = value
      when word == "--timeout" then timeLimit = value
      when word == "--platform" then return self~usage("--platform is not taken: the round runs both")
      when value == "" then return self~usage(word "needs a value")
      when word == "--shots" then shots = value
      otherwise pass = pass word quoted(value)
    end
  end
  if logs == "" then return self~usage("--logs DIR is needed")
  if \datatype(timeLimit, "W") then return self~usage("--timeout takes whole seconds")
  call SysMkDir logs
  if \SysIsFileDirectory(logs) then return self~usage("cannot make the folder" logs)
  logs = qualify(logs)
  results = .array~new
  do platform over .array~of("offscreen", "xcb")
    results~append(self~round(platform, pass))
  end
  good = .true
  do r over results
    do line over r["summary"]
      log~log(.Log~INFO, line)
    end
    if \r["good"] then good = .false
  end
  if good then log~log(.Log~INFO, "round passed: both runs passed every test")
  else log~log(.Log~WARN, "round FAILED: see the lines above and the logs in" logs)
  return \good

::method usage private
  expose log
  use strict arg why
  log~log(.Log~ERROR, why)
  log~log(.Log~ERROR, "usage: rexx tools/oodqt_round.rex --logs DIR [--timeout SECONDS] --wasm DIR --samples DIR [--designer DIR] [--pdfkit DIR] [--flowchart DIR] [--shots DIR] [--only WORD]")
  return 2

/* One run of the suite, in the background, its log read as it grows. */
::method round private
  expose log logs timeLimit shots
  use strict arg platform, pass
  if shots \== "" then do              -- each platform its own folder, or the second run would overwrite the first
    call SysMkDir shots
    call SysMkDir shots"/"platform
    pass = pass "--shots" quoted(qualify(shots"/"platform))
  end
  logFile = logs"/suite-"platform".log"
  rcFile = logs"/suite-"platform".rc"
  call SysFileDelete logFile
  call SysFileDelete rcFile
  suite = filespec("location", .context~package~name)"oodqt_suite.rex"
  command = "timeout" timeLimit "rexx" quoted(suite) pass "--platform" platform
  if platform == "xcb" then command = "xvfb-run -a -s '-screen 0 1600x1000x24'" command
  log~log(.Log~INFO, platform "run starting; full log:" logFile)
  address system "(" command ">" quoted(logFile) "2>&1; echo $? >" quoted(rcFile) ") &"
  seen = 0
  done = 0
  fails = .array~new
  summary = .array~new
  stale = ""
  finished = .false
  waited = 0
  do forever
    ended = SysIsFile(rcFile) & finished            -- one more read after the exit code appears
    finished = SysIsFile(rcFile)
    text = self~read(logFile)
    lines = text~makeArray("0a"x)
    whole = lines~items
    if \finished & text \== "" then
      if text~right(1) \== "0a"x then whole -= 1     -- a line still being written
    do i = seen + 1 to whole
      line = lines[i]
      parse var line . level component rest
      if component \== "oodqt-suite:" then iterate
      parse var rest verdict name .
      select
        when verdict == "PASS" then do
          done += 1
          log~log(.Log~INFO, platform done "PASS" filespec("name", name))
        end
        when verdict == "FAIL" then do
          done += 1
          fails~append(platform":" rest~strip)
          log~log(.Log~WARN, platform done "FAIL" filespec("name", name))
        end
        when rest~strip~startsWith("suite on ") then summary~append(rest~strip)
        when rest~strip~startsWith("page steps newer than") then stale = rest~strip
        otherwise nop
      end
    end
    seen = max(seen, whole)
    if ended then leave
    if finished then iterate
    call SysSleep 2
    waited += 2
    if waited > timeLimit + 120 then leave           -- timeout(1) itself did not end it
  end
  code = self~read(rcFile)~changeStr("0a"x, "")~strip
  good = code == "0" & summary~items == 1
  if summary~items == 0 then summary~append("suite on" platform": NO RESULT (exit code" code", after" done "tests)")
  do f over fails; summary~append(f); end
  if stale \== "" then summary~append(platform":" stale)
  r = .directory~new
  r["good"] = good
  r["summary"] = summary
  return r

::method read private
  use strict arg path
  if \SysIsFile(path) then return ""
  s = .stream~new(path)
  text = s~charIn(1, s~chars)
  s~close
  return text

::routine quoted                                      -- one word for the shell
  use strict arg text
  return "'" || text~changeStr("'", "'\''") || "'"

::requires "LogStreamTarget.cls"
