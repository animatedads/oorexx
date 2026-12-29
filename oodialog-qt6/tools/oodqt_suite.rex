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
/* oodqt_suite.rex -- the whole ooDialog/WASM suite on the Qt6 renderer, in the groups the browser harness uses.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-15.
 *
 *   rexx tools/oodqt_suite.rex --wasm DIR --samples DIR [--designer DIR] [--pdfkit DIR] [--flowchart DIR] [--platform offscreen|xcb] [--shots DIR]
 *
 * --wasm      the oodialog-wasm directory (its dist/ must be on REXX_PATH, as for oodqt_test.rex)
 * --samples   upstream ooRexx's samples/windows/oodialog: the --tree for each group, as the README's commands
 * --designer  optional: the ooDialog Designer's tests/gen, run as they are
 * --pdfkit    optional: the directory tools/oodpdfkit.rex of oodialog-wasm made; tests/print runs with it as the tree
 * --flowchart optional (v0.25.0): an OodFlowChart folder (oodialog-flowchart); its tests/ood run with it as the tree,
 *             fc09_slamreal only when OODFC_SLAMDB names a SLAM database (it needs Rexx/SQL and ooRexx_slam on REXX_PATH)
 * --platform  offscreen (the default) or xcb, for an X server (DISPLAY), e.g. under xvfb-run
 *
 * The groups: tests/designer and tests/res with no tree; tests/t*.rex and tests/up with the samples;
 * tests/up2 with samples/tutorial; tests/up3 with samples/propertysheet.tabControls; tests/up4 with samples/mouse; tests/up5 with samples/controls/ListView/subitem.editing;
 * tests/up6 SimpleMonthCalendar with samples/simple and PaidHolidays with samples/controls; tests/up7 with samples/resizableDialogs/ResizingAdmin; tests/up8 with samples/controls/ToolTip; tests/up9 and tests/up11 with samples/propertysheet.tabControls; tests/up10 customDrawListview with samples/controls/ListView and treeViewCustomDraw with samples/controls/TreeView.
 * Each test runs as oodqt_test.rex runs it.  Exit 0 only if every test passes.
 */
parse arg argline
opts = .stringtable~new
opts["PLATFORM"] = "offscreen"
do while argline \= ""
  parse var argline word value argline
  select
    when word == "--wasm" then opts["WASM"] = value
    when word == "--samples" then opts["SAMPLES"] = value
    when word == "--designer" then opts["DESIGNER"] = value
    when word == "--pdfkit" then opts["PDFKIT"] = value
    when word == "--flowchart" then opts["FLOWCHART"] = value
    when word == "--platform" then opts["PLATFORM"] = value
    when word == "--shots" then opts["SHOTS"] = value
    when word == "--only" then opts["ONLY"] = value             -- only the tests whose file name holds this (v0.22.0)
    otherwise do
      .error~lineout("oodqt_suite: unknown argument" word)
      exit 2
    end
  end
end
if \opts~hasIndex("WASM") | \opts~hasIndex("SAMPLES") then do
  .error~lineout("usage: rexx oodqt_suite.rex --wasm DIR --samples DIR [--designer DIR] [--pdfkit DIR] [--flowchart DIR] [--platform offscreen|xcb] [--shots DIR] [--only WORD]")
  exit 2
end
t = opts["WASM"]"/tests"
s = opts["SAMPLES"]
groups = .array~new
groups~append(.array~of("", files(t"/designer/*.rex") || files(t"/res/*.rex") || files(t"/demo/*.rex") || files(opts["DESIGNER"]"/*.rex")))
own = ""                                                       -- the own tests but ooPaint's, which run beside the demo (v0.21.0)
do f over files(t"/t*.rex")~makeArray(" ")
  if f~pos("_oopaint") == 0 then own = own f" "
end
groups~append(.array~of(s, own || files(t"/up/*.rex")))
groups~append(.array~of(s"/tutorial", files(t"/up2/*.rex")))
groups~append(.array~of(s"/propertysheet.tabControls", files(t"/up3/*.rex")))
groups~append(.array~of(s"/mouse", files(t"/up4/*.rex")))
groups~append(.array~of(s"/controls/ListView/subitem.editing", files(t"/up5/*.rex")))
groups~append(.array~of(s"/simple", files(t"/up6/SimpleMonthCalendar.rex")))
groups~append(.array~of(s"/controls", files(t"/up6/PaidHolidays.rex")))
groups~append(.array~of(s"/resizableDialogs/ResizingAdmin", files(t"/up7/*.rex")))
groups~append(.array~of(s"/controls/ToolTip", files(t"/up8/*.rex")))
groups~append(.array~of(s"/propertysheet.tabControls", files(t"/up9/*.rex") || files(t"/up11/*.rex") || files(t"/up12/*.rex")))
groups~append(.array~of(s"/controls/ListView", files(t"/up10/customDrawListview.rex")))
groups~append(.array~of(s"/controls/TreeView", files(t"/up10/treeViewCustomDraw.rex")))
groups~append(.array~of(s"/controls", files(t"/up13/*.rex")))                                   -- date and time pickers (v0.34.0)
groups~append(.array~of(s"/resizableDialogs/DialogAreaU", files(t"/up14/*.rex")))              -- a dialog's RESIZING (v0.20.0)
groups~append(.array~of(s"/menus", files(t"/up15/BinaryMenuBar.rex")))                         -- an empty BinaryMenuBar (oodialog-wasm v0.35.1)
groups~append(.array~of(s"/examples", files(t"/up15/imageButton.rex")))                        -- a 64-bit image list handle (oodialog-wasm v0.35.1)
groups~append(.array~of(s, files(t"/up16/*.rex")))                                             -- upstream samples fixed in r13953 (oodialog-wasm v0.38.1)
groups~append(.array~of(s"/controls/ToolBar", files(t"/up17/*.rex")))                         -- customizeToolBar from its .rc (oodialog-wasm v0.42.0; v0.29.0)
groups~append(.array~of(opts["WASM"]"/demos/oopaint", files(t"/t*_oopaint*.rex")))           -- ooPaint, with its own folder as the tree (v0.21.0; v0.36.0: t53-t56 too)
if opts~hasIndex("PDFKIT") then groups~append(.array~of(opts["PDFKIT"], files(t"/print/*.rex")))   -- the standby printer, with oodialog-wasm's PDF kit as the tree
if opts~hasIndex("FLOWCHART") then do                                                     -- OodFlowChart's tests, its folder as the tree (v0.25.0)
  fc = files(opts["FLOWCHART"]"/tests/ood/fc0[1-8]_*.rex")
  if value("OODFC_SLAMDB", , "ENVIRONMENT") \== "" then fc = fc || files(opts["FLOWCHART"]"/tests/ood/fc09_*.rex")
  else noSlamDb = .true
  groups~append(.array~of(opts["FLOWCHART"], fc))
end
-- tests that drive another program's windows over AT-SPI (v0.31.0): only where the estate's D-Bus connector
-- (dbus.cls on REXX_PATH), at-spi2-core, dbus-run-session and xvfb-run are all here
atspiWhy = atspiMissing()
if atspiWhy == "" then do
  groups~append(.array~of("", files(filespec("location", .context~package~name)"../tests/qtatspi/*.rex")))
  groups~append(.array~of(s"/winsystem", files(filespec("location", .context~package~name)"../tests/qtatspi/winsystem/*.rex")))   -- upstream's, unchanged (v0.34.0)
end
groups~append(.array~of(s"/ooRexxTry", files(filespec("location", .context~package~name)"../tests/qtsamples/ooRexxTry*.rex")))   -- upstream's ooRexxTry, unchanged (v0.30.0)
own = filespec("location", .context~package~name)"../tests/qt"   -- the renderer's own tests (v0.23.0); t49 needs the Fira Code font
fira = .array~new
address system "fc-list" with output using (fira)
if fira~makeString("L", " ")~caselessPos("Fira Code") > 0 then groups~append(.array~of("", files(own"/*.rex")))
else noFira = .true

runner = .OodQtTest~new
log = .ToolProgress~new("oodqt-suite", runner, "RUN")~logger
runner~useLogger(log)
if var("NOSLAMDB") then log~warn("fc09_slamreal left out: OODFC_SLAMDB names no SLAM database")
shots = ""
if opts~hasIndex("SHOTS") then shots = opts["SHOTS"]
passed = 0; total = 0; failed = .array~new
do g over groups
  if g[2]~words == 0 then iterate
  tests = g[2]~space~makeArray(" ")
  if opts~hasIndex("ONLY") then do
    kept = .array~new
    do f over tests
      if filespec("name", f)~caselessPos(opts["ONLY"]) > 0 then kept~append(f)
    end
    tests = kept
    if tests~items == 0 then iterate
  end
  runner~run(tests, shots, g[1], opts["PLATFORM"])
  passed += runner~passed
  total += tests~items
  do f over runner~failed; failed~append(f); end
end
if atspiWhy \== "" then log~log(.Log~WARN, "tests/qtatspi (AT-SPI) not run, missing:" atspiWhy)
if var("NOFIRA") then log~log(.Log~WARN, "the renderer's own tests (tests/qt) not run: the Fira Code font is not installed (fc-list)")
log~log(.Log~INFO, "suite on" opts["PLATFORM"]":" passed "of" total "passed")
if failed~items > 0 then log~log(.Log~WARN, "failed:" failed~makeString("L", " "))
if runner~stale~items > 0 then      -- v0.36.0: a dialect for older page steps passed unnoticed from v0.32.0 to v0.35.0 (t50, t51), so it is said at the end
  log~log(.Log~WARN, "page steps newer than their Qt dialect (review the dialect, then its sha256 line):" runner~stale~makeString("L", " "))
else log~log(.Log~INFO, "every Qt dialect names its page steps")
exit failed~items > 0

files: procedure                      -- the matching files, each followed by a blank
  use arg pattern
  if pattern == "/*.rex" then return ""         -- no --designer given
  call SysFileTree pattern, "f.", "FO"
  out = ""
  list = .array~new
  do i = 1 to f.0; list~append(f.i); end
  do p over list~sort; out = out p" "; end
  return out

::requires "OodQtTest.cls"
::requires "LogStreamTarget.cls"

::routine atspiMissing                                  -- what the AT-SPI tests need and this machine lacks
  why = ""
  if SysSearchPath("REXX_PATH", "dbus.cls") == "" then why = why "dbus.cls (the D-Bus connector) on REXX_PATH;"
  do tool over .array~of("dbus-run-session", "xvfb-run", "dbus-send")
    address system "command -v" tool "> /dev/null 2>&1"
    if rc \= 0 then why = why tool";"
  end
  found = .false
  do l over .array~of("/usr/libexec/at-spi-bus-launcher", "/usr/lib/at-spi2-core/at-spi-bus-launcher", -
                      "/usr/lib/at-spi2/at-spi-bus-launcher", "/usr/lib/x86_64-linux-gnu/at-spi-bus-launcher")
    if SysIsFile(l) then found = .true
  end
  if \found then why = why "at-spi-bus-launcher (at-spi2-core);"
  return why~strip
