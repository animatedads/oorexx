#!/usr/bin/env rexx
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
/* kittest.rex -- qualify the ooDialog Linux kit on this computer: the renderer, the ooDialog Designer's
 * tests, and the Designer's examples, each run natively.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-23.
 *
 *   rexx tools/kittest.rex [--desktop] [--shots DIR] [--suite [--only WORD]]
 *
 * --suite runs, in place of the groups below, the renderer's whole suite (ooDialog/WASM's tests and upstream's
 * samples, in suite/): what the renderer is qualified with before a release, here on your computer.
 * --only WORD runs only the suite's tests whose file name holds WORD (as --only oopaint: ooPaint's tests).
 *
 * Offscreen by default (no windows); --desktop runs every program on your desktop through X (xcb;
 * XWayland on a Wayland desktop), where you see each dialog open, worked by its steps, and close.
 * Groups:
 *   kit           tests/kit/Hello: a dialog opened, clicked and closed
 *   oodrun        tests/kit/winnames: a program that requires a file by its Windows name (kit 0.10)
 *   designer-qt   the Designer's tests/qt: NewKinds, Resizer, Catcher, written by its generator
 *   designer-gen  the Designer's tests/gen: Calculator, Contacts, Gadgets
 *   examples      the six examples in the Designer page (designer/examples): each must show its dialog
 *                 with no Rexx error; nothing is clicked
 * The first three play .steps and compare the output with .expect, as the renderer's own suite does.
 * Exit 0 when everything passes.
 */
parse arg argline
platform = "offscreen"
shots = ""
suite = .false
only = ""
do while argline \= ""
  parse var argline word argline
  if word == "--desktop" then platform = "xcb"
  else if word == "--shots" then parse var argline shots argline
  else if word == "--suite" then suite = .true
  else if word == "--only" then parse var argline only argline
  else do
    .error~lineout("usage: rexx tools/kittest.rex [--desktop] [--shots DIR] [--suite [--only WORD]]")
    exit 2
  end
end
trace off                               -- failing commands are reported, not traced
kit = filespec("location", .context~package~name)~strip("T", "/")
kit = kit~left(kit~lastPos("/") - 1)
runner = .OodRun~new(kit)
tester = .OodQtTest~new
progress = .ToolProgress~new("kittest", tester, "RUN")
log = progress~logger
tester~useLogger(log)
runner~useLogger(log)
if platform == "xcb" & value("DISPLAY",, "ENVIRONMENT") == "" then do
  log~log(.Log~ERROR, "--desktop needs a desktop: DISPLAY is empty in this terminal")
  exit 2
end
-- every program this starts finds the kit: the renderer library and the classes
ld = value("LD_LIBRARY_PATH",, "ENVIRONMENT")
libs = kit"/lib"
if ld \== "" then libs = libs":"ld
call value "LD_LIBRARY_PATH", libs, "ENVIRONMENT"
call value "REXX_PATH", runner~rexxPath, "ENVIRONMENT"
if shots \== "" then do
  address system 'mkdir -p "'shots'"'
  shots = qualify(shots)
  call value "OODQT_SHOTS", shots, "ENVIRONMENT"     -- the player writes its pictures there
end
log~log(.Log~INFO, "kit" kit", on" platform)

address system 'rexx "'kit'/tools/catchprobe.rex" > /dev/null 2>&1'
if rc \= 0 then log~log(.Log~WARN, "this ooRexx does not run CATCH and FINALLY: designer-qt/Catcher will fail (kitcheck.rex says which ooRexx has them)")
if suite then do                        -- the renderer's whole suite, by its own tool
  if \SysIsFile(kit"/tools/oodqt_suite.rex") | \SysIsFileDirectory(kit"/suite/samples") then do
    log~log(.Log~ERROR, "this kit was made without the suite (suite/ is not in it)")
    exit 2
  end
  command = 'rexx "'kit'/tools/oodqt_suite.rex" --wasm "'kit'/suite/oodialog-wasm" --samples "'kit'/suite/samples" --designer "'kit'/tests/designer-gen" --platform' platform
  if SysIsFileDirectory(kit"/suite/pdfkit") then command = command '--pdfkit "'kit'/suite/pdfkit"'
  if shots \== "" then command = command '--shots "'shots'"'
  if only \== "" then command = command '--only' only
  address system command
  exit rc
end
results = .array~new
do group over .array~of("kit", "designer-qt", "designer-gen")
  tests = .array~new
  call SysFileTree kit"/tests/"group"/*.rex", "found", "FO"
  do i = 1 to found.0
    tests~append(found.i)
  end
  tests = tests~sort
  log~log(.Log~INFO, "group" group":" tests~items "programs")
  tester~run(tests, shots, "", platform)
  results~append(.array~of(group, tester~passed, tests~items, tester~failed~makeString("L", ", ")))
end

-- the examples: shown, with no Rexx error
call SysFileTree kit"/designer/examples/*.rex", "found", "FO"
examples = .array~new
do i = 1 to found.0
  examples~append(found.i)
end
examples = examples~sort
log~log(.Log~INFO, "group examples:" examples~items "programs, each must show its dialog")
shown = 0
failed = .array~new
tmp = value("TMPDIR",, "ENVIRONMENT")
if tmp == "" then tmp = "/tmp"
do p over examples
  name = filespec("name", p)
  steps = kit"/tests/kit/shown.steps"
  if shots \== "" then do                  -- and a picture of it, as shots/example_NAME.png
    steps = tmp"/kittest-"random(1, 99999)".steps"
    call lineout steps, "wait .ood-dlg"
    call lineout steps, "sleep 1500"
    call lineout steps, "shot example_"name~left(name~lastPos(".") - 1)
    call lineout steps, "sleep 300"
    call stream steps, "c", "close"
  end
  r = runner~run(p, .false, platform, steps, 12)
  if shots \== "" then call sysFileDelete steps
  address system 'rm -rf "'runner~work'"'
  if r["SHOWN"] & r["ERROR"] == "" then do
    shown += 1
    log~log(.Log~INFO, "  PASS" name)
  end
  else do
    failed~append(name)
    why = r["ERROR"]
    if why == "" then why = "no dialog showed:" runner~interesting(r["STDERR"])~makeString("L", " | ")
    log~log(.Log~WARN, "  FAIL" name "-" why)
  end
end
results~append(.array~of("examples", shown, examples~items, failed~makeString("L", ", ")))

-- oodrun (kit 0.10): a program that requires a file by its Windows name runs, in a copy and with --here
ok = 0
why = ""
do here over .array~of(.false, .true)
  r = runner~run(kit"/tests/kit/winnames/main.rex", here, "offscreen", "", 12)
  if \here then address system 'rm -rf "'runner~work'"'
  if r["CODE"] == 0 & r["ERROR"] == "" then ok += 1
  else why = why "(--here" here": code" r["CODE"] r["ERROR"]")"
end
if SysFileExists(kit"/tests/kit/winnames/support\view.rex") then do   -- --here takes its added names away again
  ok -= 1
  why = why "(the added name was left beside the program)"
end
if ok == 2 then log~log(.Log~INFO, "  PASS oodrun with Windows file names, in a copy and with --here")
else log~log(.Log~WARN, "  FAIL oodrun with Windows file names" why)
results~append(.array~of("oodrun", ok, 2, why~strip))

total = 0
all = 0
log~log(.Log~INFO, "summary on" platform":")
do r over results
  line = "  " r[1]":" r[2] "of" r[3]
  if r[4] \== "" then line = line "  (failed:" r[4]")"
  log~log(.Log~INFO, line)
  total += r[2]
  all += r[3]
end
log~log(.Log~INFO, "  all:" total "of" all "passed")
if total == all then exit 0
exit 1

::requires "OodQtTest.cls"
::requires "OodRun.cls"
