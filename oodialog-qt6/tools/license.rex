#!/usr/bin/env rexx
/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Rexx Language Association. All rights reserved.         */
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
/* license.rex -- put ooDialog's licence on every source file of a tree, or check that it is there.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-03.
 *
 *   rexx tools/license.rex [--check] [--year YYYY] DIR...
 *
 * The licence is ooDialog's and ooRexx's own: the Common Public License v1.0 (CPLv1.0.txt beside this
 * tree's README; https://www.oorexx.org/license.html), with the copyright line of the Rexx Language
 * Association, as in upstream ooDialog's files and the files contributed to ooRexx since.
 *   .rex .cls .cpp .h  the upstream header block, after a #! line if there is one
 *   CMakeLists.txt .steps  three lines starting with #, the same terms in short
 * Other files (Markdown, pictures, .expect, patches) are left alone: a README says the licence in a
 * section of its own, and an .expect file is compared with a program's output byte for byte.
 * A file that already names the Common Public License is not changed.  --check changes nothing, lists
 * the files without the licence and ends with 1 if there are any.
 */
parse arg argline
check = .false
year = left(date("S"), 4)
dirs = .array~new
do while argline \= ""
  parse var argline word argline
  select
    when word == "--check" then check = .true
    when word == "--year" then parse var argline year argline
    otherwise dirs~append(word)
  end
end
if dirs~items == 0 then do
  .error~lineout("usage: rexx tools/license.rex [--check] [--year YYYY] DIR...")
  exit 2
end
progress = .ToolProgress~new("license", .context~package, "RUN")
log = progress~logger
block = .context~package~source~section(2, 36)         -- this file's own header, lines 2 to 37
short = .array~of("# Copyright (c)" year "Rexx Language Association. All rights reserved.", -
                  "# Made available under the terms of the Common Public License v1.0", -
                  "# (CPLv1.0.txt; https://www.oorexx.org/license.html).")
missing = 0
changed = 0
seen = 0
do dir over dirs
  call SysFileTree dir"/*", "f", "FSO"
  do i = 1 to f.0
    path = f.i
    if path~pos("/build/") > 0 | path~pos("/build-lib/") > 0 | path~pos("/.git/") > 0 then iterate
    name = filespec("name", path)
    ext = name~substr(name~lastPos(".") + 1)~lower
    kind = ""
    if "rex cls cpp h"~wordPos(ext) > 0 then kind = "block"
    else if name == "CMakeLists.txt" | ext == "steps" then kind = "short"
    if kind == "" then iterate
    seen += 1
    s = .stream~new(path)
    text = s~charIn(1, s~chars)
    s~close
    if text~pos("Common Public License") > 0 then iterate
    if check then do
      missing += 1
      log~log(.Log~WARN, "no licence:" path)
      iterate
    end
    if kind == "block" then head = block~makeString("L", "0a"x) || "0a"x
    else head = short~makeString("L", "0a"x) || "0a"x
    if kind == "block" then head = head~changeStr("(c) 2026 Rexx", "(c)" year "Rexx")
    if text~left(2) == "#!" then do                          -- the #! line stays first
      parse var text first "0a"x rest
      text = first || "0a"x || head || rest
    end
    else text = head || text
    s~open("write replace")
    s~charOut(text)
    s~close
    changed += 1
    log~log(.Log~INFO, "licensed:" path)
  end
end
if check then do
  log~log(.Log~INFO, "checked" seen "source files:" missing "without the licence")
  if missing > 0 then exit 1
  exit 0
end
log~log(.Log~INFO, "checked" seen "source files: put the licence on" changed)
exit 0

::requires "LogStreamTarget.cls"
