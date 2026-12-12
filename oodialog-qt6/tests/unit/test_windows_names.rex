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
/* test_windows_names.rex -- WindowsNames.cls against the case oodfiles.js was written for (t16).
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-15.
 *   rexx tests/unit/test_windows_names.rex     (from oodialog-qt6; exit 0 when every check holds) */
here = filespec("location", .context~package~name)
.context~package~loadPackage(here"../../tools/WindowsNames.cls")
root = value("TMPDIR",, "ENVIRONMENT")
if root == "" then root = "/tmp"
root = root"/wn-test-"random(1, 99999)
call SysMkDir root
call SysMkDir root"/Parts"
call put root"/main.rex", 'call "parts\Report.rex" "x"' || "0a"x || '::requires "parts\helper.cls"' || "0a"x
call put root"/Parts/Report.rex", 'say "report"' || "0a"x || '::requires "Inner.cls"' || "0a"x
call put root"/Parts/Helper.cls", '::requires "inner"' || "0a"x
call put root"/Parts/Inner.cls", '::class inner public' || "0a"x
call put root"/plain.rex", '::requires "Parts/Helper.cls"' || "0a"x
call SysMkDir root"/Data"                                 -- data files named in strings (oodfiles.js 0.2.0)
call put root"/Data/Items.TXT", "items"
call put root"/ReadMe.Txt", "readme"
call put root"/data.rex", 'a = "data\items.txt"; b = ''readme.txt''; c = "notthere.txt"; d = "ReadMe.Txt"; e = "no dot"' || "0a"x
checks = 0; bad = 0
added = .WindowsNames~new(root)~apply

call check "names added", added == 6
call check "parts\Report.rex", sysFileExists(root"/parts\Report.rex")
call check "parts\helper.cls", sysFileExists(root"/parts\helper.cls")
call check "Inner.cls followed into the program's directory", sysFileExists(root"/Inner.cls")
call check "inner (no extension, other case) followed", sysFileExists(root"/inner")
call check "content copied", charin(root"/parts\helper.cls", 1, 99) == '::requires "inner"' || "0a"x
call stream root"/parts\helper.cls", "c", "close"
call check "data\items.txt", charin(root"/data\items.txt", 1, 9) == "items"
call stream root"/data\items.txt", "c", "close"
call check "readme.txt", sysFileExists(root"/readme.txt")
call check "a name that resolves to nothing adds nothing", \sysFileExists(root"/notthere.txt")
call check "a plain name adds nothing", \sysFileExists(root"/Parts/Helper.cls\")
call check "second apply adds none", .WindowsNames~new(root)~apply == 0
address system 'rm -r "'root'"'
say checks - bad "of" checks "checks hold"
exit bad > 0

put: procedure
  use arg file, text
  call charout file, text, 1
  call stream file, "c", "close"
  return
check:
  use arg label, ok
  checks += 1
  if \ok then do
    bad += 1
    say "FAIL" label
  end
  return
