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

/* pkgcheck.rex -- before a package goes to Autobuild: do its version marks agree?
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   usage: rexx tools/pkgcheck.rex PACKAGE_DIR

   PACKAGE_DIR ends in oorexx_oodialog_designer_vX.Y.  Checked: integration.json's
   package version is X.Y, its publish path is packages/oorexx_oodialog_designer_vX.Y,
   src/OodDesigner.cls answers module_version X.Y.0, README.md's title says vX.Y.0.
   v0.15 was refused at publication (its publish path still named v0.14): a version
   bump that changes one mark and not the others is what this catches.
   v0.25, the licence: CPLv1.0.txt and NOTICE are there, every file of the
   designer's own carries ooRexx's notice (tools/licence.rex check), and the
   old copy of the Rexx Parser (vendor/rexx-parser) is gone; every
   ${PACKAGE_ROOT}/... entry of integration.json is a folder of the package.
   Exit 0 when all agree, 1 with one line per mark that does not. */
parse arg dir
dir = dir~strip
if dir == "" then do
  say "usage: rexx tools/pkgcheck.rex PACKAGE_DIR"
  return 2
end
sep = .File~separator
if dir~right(1) == sep then dir = dir~left(dir~length - 1)
name = filespec("NAME", dir)
parse var name base "_v" ver
if base \== "oorexx_oodialog_designer" | ver == "" then do
  say "pkgcheck: FAIL the folder is not oorexx_oodialog_designer_vX.Y:" name
  return 1
end
bad = 0

json = readAll(dir || sep || "integration.json")
-- the package's own "version" is the first one in the file
parse var json '"version"' ':' '"' jver '"'
if jver \== ver then bad = bad + report("integration.json version is" jver", the folder says" ver)
parse var json '"publish"' . '"path"' ':' '"' jpath '"'
if jpath \== "packages/" || name then bad = bad + report("integration.json publish path is" jpath", it must be packages/" || name)

cls = readAll(dir || sep || "src" || sep || "OodDesigner.cls")
p = cls~pos("::method module_version class")
parse value cls~substr(p) with 'return "' mver '"'
if mver \== ver || ".0" then bad = bad + report("OodDesign module_version is" mver", the folder says" ver || ".0")

readme = readAll(dir || sep || "README.md")
parse var readme "# ooDialog Designer " "— v" rver . "0a"x
if rver \== ver || ".0" then bad = bad + report("README.md title says v" || rver", the folder says v" || ver || ".0")

-- every REXX_PATH entry Autobuild is told to use must be a folder of the
-- package: v0.25 was refused because integration.json still named vendor/
rest = json
do while rest~pos("${PACKAGE_ROOT}/") > 0
  parse var rest "${PACKAGE_ROOT}/" entry '"' rest
  if \SysIsFileDirectory(dir || sep || entry) then bad = bad + report("integration.json puts" entry "on REXX_PATH, and the package has no such folder")
end
do f over .array~of("CPLv1.0.txt", "NOTICE")
  if \SysFileExists(dir || sep || f) then bad = bad + report(f "is missing: the licence (v0.25) goes with the package")
end
if SysIsFileDirectory(dir || sep || "vendor" || sep || "rexx-parser") then bad = bad + report("vendor/rexx-parser is still there: the parser is ooRexx's parser.cls since v0.25")
call (dir || sep || "tools" || sep || "licence.rex") dir, "check"
if result \= 0 then bad = bad + report(result "file(s) of the designer's own without the licence notice (tools/licence.rex says which)")

if bad = 0 then do
  say "pkgcheck: PASS" name": integration.json, its publish path, module_version and README agree on" ver", and the licence is in place"
  return 0
end
return 1

report: procedure
  say "pkgcheck: FAIL" arg(1)
  return 1

readAll: procedure
  use strict arg path
  s = .Stream~new(path)
  if s~query("EXISTS") == "" then do
    say "pkgcheck: FAIL missing" path
    return ""
  end
  text = s~charIn(1, s~chars)
  s~close
  return text
