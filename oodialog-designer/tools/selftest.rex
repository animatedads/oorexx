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

/* selftest.rex -- run the ooDialog Designer's own tests with this ooRexx
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage, from the designer's folder (the one with README.md):
     rexx tools/selftest.rex

   It puts src and tests on REXX_PATH (with this system's path
   separator), then runs tests/run_all.rex (t01-t10) and
   tests/catchcheck.rex.  Needs ooRexx 5; Node.js 18 or later for the
   stand-in servers of t07-t09.  On 2026-11-22: 10 of 10 on ooRexx 5.3.0
   (trunk 5f066c9, Linux); on trunk at the 5.1.0 release point, 9 of 10
   (t09 uses .JsonString~new, which that build lacks).  On Windows t07-t09
   are skipped (their stand-in servers need a POSIX shell): use
   tests/wincheck.rex there, which runs the examples under real ooDialog.
   Exit 0 when everything passes. */
parse source . . me
dir = .File~new(me)~parentFile~parent        -- tools/ is under the designer's folder
sep = .File~separator
ps = .File~pathSeparator
path = dir || sep || "src" || ps || dir || sep || "tests"      -- v0.25: no vendor/ (the parser is ooRexx's)
old = value("REXX_PATH", , "ENVIRONMENT")
if old \== "" then path = path || ps || old
call value "REXX_PATH", path, "ENVIRONMENT"
parse version v
say "selftest: ooDialog Designer" readVersion(dir) "on" v "(" || .RexxInfo~platform || ")"
address system 'node --version'
if rc \== 0 then say "selftest: no node: t07-t09 need Node.js 18+ for their stand-in servers"
say "selftest: 1. tests/run_all.rex"
address system 'rexx "' || dir || sep || 'tests' || sep || 'run_all.rex" "' || dir || '"'
r1 = rc
say "selftest: 2. tests/catchcheck.rex (CATCH and FINALLY; skipped on an ooRexx that does not know them)"
address system 'rexx "' || dir || sep || 'tests' || sep || 'catchcheck.rex"'
r2 = rc
if r1 = 0 & r2 = 0 then do
  say "selftest: PASS"
  return 0
end
say "selftest: FAIL (run_all rc" r1", catchcheck rc" r2")"
return 1

readVersion: procedure
  use strict arg dir
  s = .Stream~new(dir || .File~separator || "README.md")
  s~open("READ")
  line = s~lineIn
  s~close
  parse var line . "— v" ver .
  return "v" || ver
