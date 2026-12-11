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
/* buildlib.rex -- build the renderer library (lib/liboodqt.so) for this computer from the kit's source.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-23.
 *
 *   rexx tools/buildlib.rex
 *
 * Needed only when tools/kitcheck.rex says the shipped library cannot load (an older or different
 * Qt, C library or C++ library).  Needs cmake, a C++17 compiler, and the Qt 6 development files for
 * Widgets and PrintSupport:
 *   Debian/Ubuntu:  sudo apt install cmake g++ qt6-base-dev
 *   Fedora:         sudo dnf install cmake gcc-c++ qt6-qtbase-devel
 *   openSUSE:       sudo zypper install cmake gcc-c++ qt6-base-devel qt6-printsupport-devel
 * The shipped library is kept as lib/liboodqt.so.shipped.
 */
trace off                               -- failing commands are reported, not traced
kit = filespec("location", .context~package~name)~strip("T", "/")
kit = kit~left(kit~lastPos("/") - 1)
progress = .ToolProgress~new("buildlib", .context~package, "RUN")
log = progress~logger
missing = .array~new
do tool over .array~of("cmake", "c++")
  address system 'command -v' tool '> /dev/null 2>&1'
  if rc \= 0 then missing~append(tool)
end
if missing~items > 0 then do
  log~log(.Log~ERROR, "not found:" missing~makeString("L", " ") "- install the packages named at the top of tools/buildlib.rex")
  exit 1
end
build = kit"/build-lib"
-- ooRexx's headers and libraries: under the prefix of the rexx that runs this (PREFIX/bin/rexx)
address system 'command -v rexx > "'build'.which" 2>/dev/null'
s = .stream~new(build".which"); rexxBin = s~lineIn~strip; s~close
call sysFileDelete build".which"
address system 'readlink -f "'rexxBin'" > "'build'.which"'
s = .stream~new(build".which"); rexxBin = s~lineIn~strip; s~close
call sysFileDelete build".which"
prefix = filespec("location", rexxBin)~strip("T", "/")
prefix = prefix~left(prefix~lastPos("/") - 1)
if \sysFileExists(prefix"/include/oorexxapi.h") & \sysFileExists(prefix"/include/ooRexx/oorexxapi.h") then do
  log~log(.Log~ERROR, "ooRexx's headers (oorexxapi.h) are not under" prefix"/include: install ooRexx's development files, or build ooRexx from source")
  exit 1
end
log~log(.Log~INFO, "ooRexx at" prefix)
log~log(.Log~INFO, "configuring" kit"/renderer-src into" build)
address system 'cmake -S "'kit'/renderer-src" -B "'build'" -DCMAKE_BUILD_TYPE=Release -DOOREXX_PREFIX="'prefix'" > "'build'.log" 2>&1'
if rc \= 0 then do
  log~log(.Log~ERROR, "cmake could not configure (Qt 6 Widgets and PrintSupport development files missing?): see" build".log")
  exit 1
end
log~log(.Log~INFO, "compiling (a minute or two)")
address system 'cmake --build "'build'" -j 4 >> "'build'.log" 2>&1'
if rc \= 0 then do
  log~log(.Log~ERROR, "the build failed: see" build".log")
  exit 1
end
lib = kit"/lib/liboodqt.so"
if sysFileExists(lib) & \sysFileExists(lib".shipped") then address system 'mv "'lib'" "'lib'.shipped"'
address system 'cp "'build'/liboodqt.so" "'lib'"'
log~log(.Log~INFO, "built" lib "- now: rexx tools/kitcheck.rex")
exit 0

::requires "../packages/oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls"
