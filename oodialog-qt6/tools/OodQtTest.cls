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
/* OodQtTest.cls -- runs ooDialog test programs on the Qt6 renderer; used by oodqt_test.rex and oodqt_suite.rex.
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5).  See oodqt_test.rex for what a run does. */
::class OodQtTest public
::attribute passed get       -- the last run's count of passing tests
::attribute failed get       -- the last run's failing tests, an array
::attribute stale get        -- v0.36.0: the page steps that no Qt dialect names, over every run (a dialect to review)
::method init
  expose log stale
  log = .LogNullLogger~instance
  stale = .array~new
::method useLogger
  expose log
  use strict arg log

::method run
  expose log passed failed
  use strict arg tests, shots, tree = "", platform = "offscreen"
  tmp = value("TMPDIR",, "ENVIRONMENT")
  if tmp == "" then tmp = "/tmp"
  passed = 0
  failed = .array~new
  do test over tests
    path = qualify(test)
    dir = filespec("location", path)
    name = filespec("name", path)
    base = name~left(name~lastPos(".") - 1)
    stepsFile = dir || base".steps"
    qtSteps = self~dialect(base, stepsFile)
    if qtSteps \== "" then stepsFile = qtSteps            -- the Qt dialect where the browser steps use JavaScript
    expectFile = dir || base".expect"
    -- the Qt expect, only where a run here differs from the page's for a reason written in README ("Qt expect
    -- files"): t34_gridinfo (Qt's calendar grid starts a week earlier), tabOwnerDemoRc (ooRexx trunk's sample
    -- has its initDialog traces commented out; the page runs ooDialog r13513's, which prints them)
    qtExpect = filespec("location", .context~package~name)"../tests/steps/"base".qt.expect"
    if sysFileExists(qtExpect) then expectFile = qtExpect
    out =tmp"/oodqt_"base"_"random(1, 99999)".out"
    err = out~left(out~length - 4)".err"
    env = "QT_QPA_PLATFORM="platform "OODQT_SOUND=null"                 -- v0.46.0: a test is not heard, and does not need a device
    if sysFileExists(stepsFile) then env = env 'OODQT_STEPS="'stepsFile'"'
    if shots \== "" then env = env 'OODQT_SHOTS="'shots'"'
    log~log(.Log~INFO, "running" test)
    -- every program runs in a fresh directory, as the page runs it in a fresh /home/rexx: the program, its
    -- TEST.files, the --tree, and ooDialog.cls, oodWeb.cls, ooShapes.cls beside it (oodWeb's srcDir is the
    -- directory of oodWeb.cls itself).  Nothing a test writes lands in the source tree.  /home/rexx in the
    -- steps and the .expect means this directory.
    work = self~stage(path, tree, tmp)
    path = work"/"name
    env = env 'OODQT_HOME="'work'" OODQT_DELIVER="'work'/.deliver"'
    command = 'cd "'work'" &&' env 'timeout -k 5 90 rexx "'path'" > "'out'" 2> "'err'"'
    -- a NAME.bus file: the test drives another program's windows over AT-SPI (v0.31.0).  It runs in its own X
    -- display, D-Bus session and accessibility bus, on xcb (Qt's offscreen platform has no AT-SPI bridge)
    if sysFileExists(dir || base".bus") then do
      session = filespec("location", .context~package~name)"atspi_session.sh"
      env = env~changeStr("QT_QPA_PLATFORM="platform, "QT_QPA_PLATFORM=xcb")
      command = 'cd "'work'" &&' env 'timeout -k 5 120 xvfb-run -a -s "-screen 0 1280x800x24"' -
                'dbus-run-session -- sh "'session'" "'out'" "'err'" rexx "'path'" > /dev/null 2>&1'
    end
    address system command
    code = rc
    output = self~readFile(out)~changeStr(work, "/home/rexx")
    problems = self~readFile(err)
    verdict = "PASS"
    reason = ""
    -- as the browser harness: a program may return a value (2 when Close is IDCANCEL) once its output is checked;
    -- an error ends it with its own message, and a program without an .expect must end with 0
    rexxError = problems~caselessPos("Error ") > 0 & problems~caselessPos(" running ") > 0
    if code \= 0 & (\sysFileExists(expectFile) | rexxError) then do
      verdict = "FAIL"
      reason = "exit code" code
    end
    if verdict == "PASS" & problems~pos("STEP FAILED") > 0 then do
      verdict = "FAIL"
      reason = "a step failed"
    end
    if verdict == "PASS" & sysFileExists(expectFile) then
      if output~strip \== self~readFile(expectFile)~strip then do
        verdict = "FAIL"
        reason = "output differs from" filespec("name", expectFile) self~firstDifference(output, self~readFile(expectFile))
      end
    if verdict == "PASS" & sysFileExists(stepsFile) then do  -- the steps' output checks, which the player leaves to the runner
      programErr = ""                                   -- (both streams, as the page's window.oodOut holds errors too; v0.18.0;
      do l over problems~makeArray("0a"x)                -- not the player's own log lines, which quote the steps)
        if \l~startsWith("oodqt:") then programErr = programErr || l || "0a"x
      end
      why = self~checkOutput(stepsFile, output || "0a"x || programErr)
      if why \== "" then do
        verdict = "FAIL"
        reason = why
      end
    end
    if verdict == "PASS" then do
      passed += 1
      log~log(.Log~INFO, "PASS" test)
      do l over problems~makeArray("0a"x)                -- v0.36.0: the measures the steps took (expect ... ==> >N), as the page logs its evals
        if l~startsWith("oodqt: step ") & l~pos(" got ") > 0 then log~log(.Log~INFO, "   " l)
      end
    end
    else do
      failed~append(test)
      log~log(.Log~WARN, "FAIL" test "-" reason)
      do line over self~interesting(problems)
        log~log(.Log~WARN, "   " line)
      end
      if output \== "" then log~log(.Log~WARN, "    output:" output~changeStr("0a"x, " | ")~left(300))
    end
    call sysFileDelete out
    call sysFileDelete err
    address system 'rm -r "'work'"'
  end
  log~log(.Log~INFO, passed "of" tests~items "passed")
  if failed~items > 0 then log~log(.Log~WARN, "failed:" failed~makeString("L", " "))
  if failed~items > 0 then return 1
  return 0

/* The steps' output checks, against what the program wrote (the page's window.oodOut):
 *   output lines TEXT ==> A|B|C   the lines that contain TEXT, each cut to what follows TEXT, stripped
 *   output count TEXT ==> N       how many lines contain TEXT
 * The output is the program's standard output and its standard error, as the page's window.oodOut holds both.
 * Answers "" when every check holds, else why the first one failed. */
::method checkOutput private
  use strict arg stepsFile, output
  lines = output~makeArray("0a"x)
  do step over self~readFile(stepsFile)~makeArray("0a"x)
    step = step~strip
    if step~word(1) \== "output" then iterate
    parse var step . how rest
    parse var rest text " ==> " want
    found = .array~new
    do l over lines
      at = l~pos(text)
      if at > 0 then found~append(l~substr(at + text~length)~strip)
    end
    if how == "count" then got = found~items
    else got = found~makeString("L", "|")
    if got \== want then return "output" how '"'text'": got "'got'", want "'want'"'
  end
  return ""

::method stage private                      -- a fresh directory with the program, its TEST.files, the tree, the classes
  expose log
  use strict arg path, tree, tmp
  dir = filespec("location", path)
  name = filespec("name", path)
  base = name~left(name~lastPos(".") - 1)
  work = tmp"/oodqt-"base"-"time("S")random(99999)
  address system 'mkdir -p "'work'"'
  if tree \== "" then address system 'cp -r "'tree'"/. "'work'"/'
  address system 'cp "'path'" "'work'"/'
  -- winsystm.cls: the layer's dist/ (on REXX_PATH) carries the only copy from ooDialog/WASM v0.43.1 (v0.35.0)
  dist = filespec("location", SysSearchPath("REXX_PATH", "oodWeb.cls"))
  do f over .array~of("ooDialog.cls", "oodWeb.cls", "ooShapes.cls")
    address system 'cp "'dist || f'" "'work'"/'
  end
  if SysIsFile(dist"ood/oodWeb.cls") then address system 'cp -r "'dist'ood" "'work'"/'   -- a host's layout already (the kit's rexx/)
  else do
    -- from oodialog-wasm v0.31.0 the KDE icons (LGPL) are a file of their own, read from beside oodWeb.cls
    if SysIsFile(dist"oodKdeIcons.txt") then address system 'cp "'dist'oodKdeIcons.txt" "'work'"/'
    -- v0.19.0: oodWeb.cls goes into ood/, with the icons it reads from beside itself, and the host's oodWeb.cls
    -- (src/host) takes its place: it requires ood/oodWeb.cls and then gives .oodn this renderer's resource reader
    host = filespec("location", .context~package~name)"../src/host/oodWeb.cls"
    if SysIsFile(host) then do
      address system 'mkdir -p "'work'/ood" && mv "'work'/oodWeb.cls" "'work'/ood/" && cp "'host'" "'work'/oodWeb.cls"'
      if SysIsFile(work"/oodKdeIcons.txt") then address system 'mv "'work'/oodKdeIcons.txt" "'work'/ood/"'
    end
  end
  if sysIsFileDirectory(dir || base".files") then address system 'cp -r "'dir || base'.files"/. "'work'"/'
  qtFiles = filespec("location", .context~package~name)"../tests/steps/"base".qt.files"   -- (v0.24.0) files a Qt dialect uses, such as files it drops
  if sysIsFileDirectory(qtFiles) then address system 'cp -r "'qtFiles'"/. "'work'"/'
  added = .WindowsNames~new(work)~apply           -- Windows names, as the page's oodfiles.js adds them
  if added > 0 then log~log(.Log~INFO, "  " added "Windows file name(s) added")
  return work

/* The Qt dialect of a test, "" for none (v0.24.0).  tests/steps/BASE.qt.steps, and alternates BASE@TAG.qt.steps for
 * other versions of the page's steps: two lines of oodialog-wasm can carry different steps under one name (ooPaint
 * v0.1.0's t42 and t43 on the v0.38-v0.39 line, v0.3.0's on the oodialog-wasm branch).  A dialect may name the
 * page steps it translates with a line "# page steps: sha256 HEX"; the one whose HEX is the page steps' own is
 * taken, else BASE.qt.steps. */
::method dialect private
  expose log stale
  use strict arg base, pageSteps
  dir = filespec("location", .context~package~name)"../tests/steps/"
  plain = dir || base".qt.steps"
  call SysFileTree dir || base"@*.qt.steps", "alt.", "FO"
  if \sysFileExists(pageSteps) then do
    if sysFileExists(plain) then return plain
    return ""
  end
  out = .array~new
  address system 'sha256sum "'pageSteps'"' with output using (out)
  sha = out[1]~word(1)
  named = .array~new                        -- dialects that name other page steps
  do i = 0 to alt.0
    if i == 0 then f = plain
    else f = alt.i
    if \sysFileExists(f) then iterate
    s = .stream~new(f)
    hex = ""
    do while s~lines > 0
      parse value s~linein with "# page steps: sha256 " hex .
      if hex \== "" then leave
    end
    s~close
    if hex == sha then do
      if i > 0 then log~log(.Log~INFO, "   the Qt dialect for these page steps:" filespec("name", f))
      return f
    end
    if hex \== "" then named~append(filespec("name", f))
  end
  if named~items > 0 then stale~append(filespec("name", pageSteps))   -- v0.36.0: counted for the suite's summary
  if named~items > 0 then                   -- v0.25.0: said, not passed over: the page's steps have changed since the dialect was written
    log~log(.Log~WARN, "   the page steps" filespec("name", pageSteps) "(sha256" sha~left(12)"...) are none of those the Qt dialects were written for:" named~makeString("L", ", "))
  if sysFileExists(plain) then return plain
  return ""

::method firstDifference private          -- "at line N: got X, expected Y": where a program's output first leaves its .expect
  use strict arg got, want
  g = got~strip~makeArray("0a"x)
  w = want~strip~makeArray("0a"x)
  do i = 1 to max(g~items, w~items)
    gotLine = g[i]; if gotLine == .nil then gotLine = "(nothing)"
    wantLine = w[i]; if wantLine == .nil then wantLine = "(nothing)"
    gotLine = gotLine~strip("T", "0d"x)~strip; wantLine = wantLine~strip("T", "0d"x)~strip
    if gotLine \== wantLine then return "at line" i": got [" || gotLine || "], expected [" || wantLine || "]"
  end
  return ""

::method sweep                              -- start each program, see whether a dialog shows; nothing is clicked
  expose log
  use strict arg programs, shots, platform = "offscreen", seconds = 8
  tmp = value("TMPDIR",, "ENVIRONMENT")
  if tmp == "" then tmp = "/tmp"
  results = .array~new                      -- each: program, SHOWN | ERROR | NOSHOW, detail
  steps = tmp"/oodqt-sweep-"random(99999)".steps"
  do p over programs
    name = filespec("name", p)
    base = name~left(name~lastPos(".") - 1)
    -- the program's own directory is its tree: upstream samples find their files beside them.  A program
    -- whose header says it "must be run from the parent folder" (userGuide exercises) is run so: the parent
    -- directory is the tree, the working directory, and the program stays in its own folder below it.
    own = filespec("location", p)~strip("T", "/")
    text = self~readFile(p)
    runAs = name
    if text~left(8000)~caselessPos("run from the parent folder") > 0 then do     -- in the header comment
      parent = own~left(own~lastPos("/") - 1)
      work = self~stage(p, parent, tmp)
      runAs = own~substr(parent~length + 2)"/"name
    end
    else work = self~stage(p, own, tmp)
    call sysFileDelete steps
    call lineout steps, "wait .ood-top"           -- a dialog or a message box (v0.30.0)
    call lineout steps, "sleep 600"
    call lineout steps, "shot sweep_"base
    call stream steps, "c", "close"
    err = work"/.sweep.err"
    env = "QT_QPA_PLATFORM="platform 'OODQT_STEPS="'steps'"' 'OODQT_HOME="'work'" OODQT_DELIVER="'work'/.deliver"'
    if shots \== "" then env = env 'OODQT_SHOTS="'shots'"'
    log~log(.Log~INFO, "starting" p)
    address system 'cd "'work'" &&' env 'timeout -k 2' seconds 'rexx "'work"/"runAs'" > /dev/null 2> "'err'"'
    problems = self~readFile(err)
    errorLine = ""
    do line over problems~makeArray("0a"x)
      -- Error 4 (HALT) is the sweep stopping the program after its seconds, not the program failing
      if line~word(1) == "Error" & line~word(2) \== "4" & line~pos(" running ") > 0 then do
        errorLine = line~strip
        leave
      end
    end
    shownLine = problems~pos("step 3 ok: shot") > 0 | problems~pos("step 2 ok: sleep") > 0
    if errorLine \== "" then verdict = "ERROR"
    else if shownLine then verdict = "SHOWN"
    else verdict = "NOSHOW"
    detail = errorLine
    if detail \== "" then do                -- the message line after it says what went wrong
      at = problems~pos(errorLine) + errorLine~length
      detail = detail problems~substr(at)~strip("L", "0a"x)~makeArray("0a"x)[1]~strip
    end
    log~log(.Log~INFO, "  " verdict detail)
    results~append(.array~of(p, verdict, detail))
    address system 'rm -r "'work'"'
  end
  call sysFileDelete steps
  return results

::method readFile private
  use strict arg path
  if \sysFileExists(path) then return ""
  s = .stream~new(path)
  text = s~charIn(1, s~chars)
  s~close
  return text~changeStr("0d0a"x, "0a"x)

::method interesting private        -- error lines worth showing, without Qt's platform chatter
  use strict arg text
  out = .array~new
  do line over text~makeArray("0a"x)
    if line~pos("XDG_RUNTIME_DIR") > 0 | line~pos("This plugin does not support") > 0 then iterate
    if line~pos("step") > 0 & line~pos(" ok: ") > 0 then iterate
    if line~strip == "" then iterate
    if line~length > 300 then line = line~left(120) "..." line~right(180)   -- the step's start and why it failed
    out~append(line)
    if out~items >= 8 then leave
  end
  return out

::requires "LogStreamTarget.cls"
::requires "WindowsNames.cls"
