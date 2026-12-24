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

/* dialogtests.rex -- every dialog test of tests/ood, run on ooDialog/WASM
   (the page) and on the Linux Qt6 renderer, with what each needs laid out:
   the plugins (tools/plugins.rex), one folder with the designer, Wire's
   runtime and the database plugin (tools/wiretree.rex), the agent box's
   paths.  So the Wire, database and agent box tests run anywhere the two
   runners do, with one command.  Its progress goes through the estate's
   logging framework (oorexx_logging v0.7).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/dialogtests.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR
            OODIALOG_WASM_DIR QT6_DIR [page|qt|both] [test ...]
     OODIALOG_WASM_DIR: a checkout of branch oodialog-wasm (tools/oodtest.py, dist/)
     QT6_DIR: the Linux Qt6 renderer, built (build/, src/, tools/oodqt_test.rex)
     test: names in tests/ood (st01_studio or st01_studio.rex); none: all
   A test whose header says "Native only" is not run on the page.
   The page's browser: OODTEST_BROWSER=chromium|firefox|webkit in the
   environment (ooDialog/WASM's tools/oodtest.py, v0.43.0 or later).
   It answers the number of failures (0: all passed).                      */
parse arg root estate wasm qt which names
if qt == "" then do
  .error~lineout("usage: rexx tools/dialogtests.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OODIALOG_WASM_DIR QT6_DIR [page|qt|both] [test ...]")
  return 2
end
if wordPos(which, "page qt both") = 0 then do; names = which names; which = "both"; end
return .DialogTests~new(root, estate, wasm, qt)~run(which, names)

::class DialogTests
::method init
  expose root estate wasm qt log
  use strict arg root, estate, wasm, qt
  root = .File~new(root)~absolutePath; estate = .File~new(estate)~absolutePath
  wasm = .File~new(wasm)~absolutePath; qt = .File~new(qt)~absolutePath
  core = .context~package~loadPackage(estate"/oorexx_logging_v0.7/src/LoggingCore.cls")
  .context~package~addPackage(core)
  service = .LogService~new("dialogtests")
  service~addTarget(.DialogTestsStream~new)
  service~addRule(.LogRule~new("dialogtests-progress", "dialogtests", self~class~id, "RUN", -
    .Log~INTERNAL, .Log~INTERNAL, .Log~INFO, .nil, .array~of("progress")))
  log = service~loggerFor(self, "RUN", .array~new, .Log~INTERNAL)
::method run
  expose root estate wasm qt log
  use strict arg which, names
  tmp = value("TMPDIR", , "ENVIRONMENT")
  if tmp == "" then tmp = "/tmp"
  work = SysTempFileName(tmp"/ood-dialogtests-?????")
  call SysMkDir work
  plugins = work"/plugins"; tree = work"/tree"; shots = work"/shots"
  call SysMkDir shots
  log~log(.Log~INFO, "laying out the plugins in" plugins)
  address system 'rexx "'root'/tools/plugins.rex" "'root'" "'estate'" "'plugins'" > "'work'/plugins.log" 2>&1'
  if rc \= 0 then do; log~log(.Log~ERROR, "tools/plugins.rex failed: see" work"/plugins.log"); return 1; end
  log~log(.Log~INFO, "one folder for the runners:" tree)
  address system 'rexx "'root'/tools/wiretree.rex" "'root'" "'estate'" "'tree'" "'plugins'" > "'work'/tree.log" 2>&1'
  if rc \= 0 then do; log~log(.Log~ERROR, "tools/wiretree.rex failed: see" work"/tree.log"); return 1; end
  tests = .array~new; native = .array~new
  if names~strip == "" then do
    call SysFileTree root"/tests/ood/*.rex", "t.", "FO"
    do i = 1 to t.0; tests~append(t.i); end
    tests = tests~sort
  end
  else do n over names~space~makeArray(" ")
    if n~right(4) \== ".rex" then n = n".rex"
    tests~append(root"/tests/ood/"n)
  end
  do t over tests
    head = charin(t, 1, 600); call stream t, "c", "close"
    if head~pos("Native only") > 0 then native~append(t)
  end
  failed = 0
  if which \== "qt" then do
    pageTests = .array~new
    do t over tests; if \native~hasItem(t) then pageTests~append(t); end
    log~log(.Log~INFO, "the page:" pageTests~items "tests (" || native~items "native only)")
    list = ""
    do t over pageTests; list = list '"'filespec("name", t)'"'; end
    address system 'cd "'root'/tests/ood" && python3 "'wasm'/tools/oodtest.py" --shots --tree "'tree'"' list '> "'work'/page.log" 2>&1'
    failed += self~report("page", work"/page.log", "oodtest: FAIL", "oodtest: summary")
  end
  if which \== "page" then do
    log~log(.Log~INFO, "the Qt6 renderer:" tests~items "tests")
    list = ""
    do t over tests; list = list '"'t'"'; end
    rp = qt"/src:"wasm"/dist:"estate"/oorexx_logging_v0.7/src:"plugins"/agentbox:"plugins"/common:"plugins"/estate/oorexx_logging_v0.7/src:"root"/tests"
    -- the runner's progress log needs LogStreamTarget.cls (oorexx_logging_stream_target, not on
    -- the estate's main line): the estate's, else wherever the caller's REXX_PATH has it (v0.73;
    -- before, a path of one machine was written here)
    if SysIsFileDirectory(estate"/oorexx_logging_stream_target_v0.1/src") then rp = rp":"estate"/oorexx_logging_stream_target_v0.1/src"
    caller = value("REXX_PATH", , "ENVIRONMENT")
    if caller \== "" then rp = rp":"caller
    found = .false
    do dir over rp~makeArray(":")
      if SysFileExists(dir"/LogStreamTarget.cls") then found = .true
    end
    if \found then do
      log~log(.Log~ERROR, "Qt6: LogStreamTarget.cls (oorexx_logging_stream_target v0.1) is on no path: put its src on REXX_PATH")
      return failed + 1
    end
    env = 'LD_LIBRARY_PATH="'qt'/build:$LD_LIBRARY_PATH" REXX_PATH="'rp'" OOD_PLUGINS="'plugins'" ESTATE_PACKAGES="'estate'" QT_QPA_PLATFORM=offscreen'   -- (the estate: components that run its packages, v0.58)
    address system 'cd "'qt'" &&' env 'rexx tools/oodqt_test.rex --shots "'shots'" --tree "'tree'"' list '> "'work'/qt.log" 2>&1'
    failed += self~report("Qt6", work"/qt.log", "FAIL", "passed")
  end
  if failed = 0 then log~log(.Log~INFO, "all passed; the logs and shots are in" work)
  else log~log(.Log~WARN, failed "failed; the logs and shots are in" work)
  return failed
::method report private                    -- its failures and summary, from a runner's log; the number failed
  expose log
  use strict arg runner, file, failWord, sumWord
  n = 0
  summed = .false
  do l over .stream~new(file)~arrayIn
    if l~pos(failWord) > 0 & l~pos("STEP FAILED") = 0 then do; n += 1; log~log(.Log~WARN, runner":" l~strip); end
    else if l~pos(sumWord) > 0 then do; summed = .true; log~log(.Log~INFO, runner":" l~strip); end
  end
  if \summed then do                      -- (v0.73) a runner that never got to its summary did not pass: it stopped
    n += 1
    log~log(.Log~ERROR, runner": the runner ended without its summary: see" file)
  end
  return n

/* the run's progress, a line each, to .error (as the estate's
   LogStreamTarget does: a target the logging service delivers to) */
::class DialogTestsStream
::attribute name get
::attribute scope get
::method init
  expose name scope
  name = "progress"
  scope = .Log~normalizeScope(.Log~INTERNAL)~disclosure
::method accept public
  use strict arg event
  p = event~payload
  if p == .nil then p = ""
  .error~lineout(event~occurredAt event~levelName~left(5) "dialogtests:" p~string)
  return .true
