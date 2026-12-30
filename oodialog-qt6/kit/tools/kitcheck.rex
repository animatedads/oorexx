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
/* kitcheck.rex -- check every item the ooDialog Linux kit needs, before using it.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-23.
 *
 *   rexx tools/kitcheck.rex
 *
 * Each check says PASS, WARN (the kit works without it, with less) or FAIL (fix it first), and what
 * to do.  Exit 0 when nothing failed.
 */
trace off                               -- a check that fails is reported below, not traced
kit = filespec("location", .context~package~name)~strip("T", "/")
kit = kit~left(kit~lastPos("/") - 1)
runner = .OodRun~new(kit)
progress = .ToolProgress~new("kitcheck", runner, "RUN")
log = progress~logger
fails = 0
warns = 0
log~log(.Log~INFO, "kit" kit)

-- 1. ooRexx 5
parse version v
parse var v "REXX-ooRexx_" major "." minor "." . "(" .
if datatype(major, "W") & major >= 5 then call pass "ooRexx:" v
else call fail "ooRexx:" v, "the kit needs ooRexx 5 (https://sourceforge.net/projects/oorexx/files/oorexx/)"

-- 2. CATCH and FINALLY (the Designer's Catcher test, and a guard in programs it writes)
address system 'rexx "'kit'/tools/catchprobe.rex" > /dev/null 2>&1'
if rc == 0 then call pass "ooRexx runs CATCH and FINALLY"
else call warn "this ooRexx does not run CATCH and FINALLY", "the Designer's Catcher test will fail; ooRexx trunk from r13591 (or 5.3 builds from GitHub after 2026-11-15) has them"

-- 3. the renderer library and the Qt libraries it needs
lib = kit"/lib/liboodqt.so"
if \sysFileExists(lib) then call fail "the renderer library" lib "is missing", "rexx tools/buildlib.rex"
else do
  out = kit"/.kitcheck.ldd"
  address system 'ldd "'lib'" > "'out'" 2>&1'
  text = runner~readFile(out)
  call sysFileDelete out
  missing = .array~new
  bad = ""
  do line over text~makeArray("0a"x)
    if line~pos("not found") > 0 then missing~append(line~word(1))
    if line~pos("version") > 0 & line~pos("not found") > 0 then bad = bad line~strip
  end
  if missing~items == 0 then call pass "the renderer library loads: Qt 6 Widgets, PrintSupport and the C++ library are found"
  else call fail "the renderer library cannot load:" missing~makeString("L", " "), -
    "install Qt 6 (Debian/Ubuntu: sudo apt install libqt6widgets6 libqt6printsupport6;" -
    "Fedora: sudo dnf install qt6-qtbase-gui; openSUSE: sudo zypper install libQt6Widgets6 libQt6PrintSupport6)," -
    "or build the library for this system: rexx tools/buildlib.rex"
end

-- 3b. Qt's svg image plugin: the system images and message box icons are KDE Breeze icons, in SVG
-- passes when any one of the usual plugin places has it (ls of several paths fails if one is missing)
address system 'sh -c "for f in /usr/lib/*/qt6/plugins/imageformats/libqsvg.so' -
  '/usr/lib64/qt6/plugins/imageformats/libqsvg.so /usr/lib/qt6/plugins/imageformats/libqsvg.so;' -
  'do [ -e \$f ] && exit 0; done; exit 1"'
if rc == 0 then call pass "Qt's svg image plugin (the KDE icons: system images, message box icons)"
else call warn "Qt's svg image plugin not found", -
  "message boxes show Qt's own icons and system images are empty; install it (Debian/Ubuntu: sudo apt install libqt6svg6;" -
  "Fedora: sudo dnf install qt6-qtsvg; openSUSE: sudo zypper install libQt6Svg6)"

-- 4. a desktop to show windows on
if value("DISPLAY",, "ENVIRONMENT") \== "" | value("WAYLAND_DISPLAY",, "ENVIRONMENT") \== "" then call pass "a desktop: DISPLAY="value("DISPLAY",, "ENVIRONMENT") "WAYLAND_DISPLAY="value("WAYLAND_DISPLAY",, "ENVIRONMENT")
else call warn "no desktop in this terminal (DISPLAY and WAYLAND_DISPLAY are empty)", "the tests run offscreen; to see dialogs, run from a terminal on the desktop"

-- 5. a dialog, end to end, offscreen: the renderer, the classes, the steps player
if fails == 0 then do
  outcome = runner~run(kit"/tests/kit/Hello.rex", .false, "offscreen", kit"/tests/kit/Hello.steps", 30)
  address system 'rm -rf "'runner~work'"'
  if outcome["CODE"] == 1 & outcome["ERROR"] == "" then call pass "a dialog opened, was clicked and closed (offscreen)"
  else call fail "the test dialog did not run: exit" outcome["CODE"] outcome["ERROR"] runner~interesting(outcome["STDERR"])~makeString("L", " | "), -
    "send this output to Claude"
end

-- 6. Node.js for the Designer page
address system 'node --version > "'kit'/.kitcheck.node" 2>&1'
nodeRc = rc
nv = runner~readFile(kit"/.kitcheck.node")~strip
call sysFileDelete kit"/.kitcheck.node"
if nodeRc \= 0 then nv = "none"
parse var nv "v" nodeMajor "."
if nodeRc == 0 & datatype(nodeMajor, "W") & nodeMajor >= 18 then call pass "Node.js" nv "(serves the Designer page)"
else call warn "no Node.js 18 or later (found:" nv")", "the Designer page needs it: install Node.js 18+, then: node designer/serve.mjs"

-- 7. what the standby printer uses (optional)
do tool over .array~of("lp", "xdg-open", "pdftoppm")
  address system 'command -v' tool '> /dev/null 2>&1'
  if rc == 0 then call pass tool "found (the standby printer's" word("Print Open PDF-pages", wordpos(tool, "lp xdg-open pdftoppm"))")"
  else call warn tool "not found", "only the standby printer's" word("Print Open PDF-pages", wordpos(tool, "lp xdg-open pdftoppm")) "needs it"
end

-- 8. other programs' windows (winsystm.cls's WindowsManager, v0.31.0; optional): the D-Bus connector the kit
-- carries, and the accessibility bus
dlib = kit"/lib/libdbusoorexx.so"
if \sysFileExists(dlib) then call warn "no lib/libdbusoorexx.so (the D-Bus connector)", "WindowsManager on Linux will say it needs it"
else do
  out = kit"/.kitcheck.ldd"
  address system 'ldd "'dlib'" > "'out'" 2>&1'
  text = runner~readFile(out)
  call sysFileDelete out
  if text~pos("not found") = 0 then call pass "the D-Bus connector loads (WindowsManager, other programs' windows)"
  else call warn "the D-Bus connector cannot load:" text~strip, "install libdbus-1 (Debian/Ubuntu: sudo apt install libdbus-1-3), or rebuild it: sh packages/oorexx_dbus_native_connector_v0.1-dev1/build.sh (needs libdbus-1-dev)"
end
address system 'sh -c "for f in /usr/libexec/at-spi-bus-launcher /usr/lib/at-spi2-core/at-spi-bus-launcher /usr/lib/at-spi2/at-spi-bus-launcher;' -
  'do [ -x \$f ] && exit 0; done; exit 1"'
if rc == 0 then call pass "the accessibility bus (at-spi2-core): WindowsManager can reach other programs' windows"
else call warn "at-spi2-core not found", "only winsystm.cls's WindowsManager needs it (Debian/Ubuntu: sudo apt install at-spi2-core)"

log~log(.Log~INFO, "checked:" fails "failed," warns "warnings")
if fails > 0 then exit 1
exit 0

pass:
  use arg what
  log~log(.Log~INFO, "PASS" what)
  return
warn:
  use arg what, todo
  warns += 1
  log~log(.Log~WARN, "WARN" what)
  log~log(.Log~WARN, "     " todo)
  return
fail:
  use arg what, todo
  fails += 1
  log~log(.Log~ERROR, "FAIL" what)
  log~log(.Log~ERROR, "     do:" todo)
  return

::requires "OodRun.cls"
