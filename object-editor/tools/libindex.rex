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

/* libindex.rex -- write a library index for a provider from a local clone.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/libindex.rex CLONE_DIR PREFIX PROVIDER_ID OUT_FILE
     e.g. rexx tools/libindex.rex ~/alchemy packages/ alchemy catalogue/alchemy.idx
   One "library ..." line per library: the latest version of each package,
   its .cls files (tests and examples left out), its main file and the first
   heading of its README.  A GitHub provider reads it when the GitHub API
   refuses.  Progress is written as it goes.                                */
parse arg clone prefix pid outFile
if outFile == "" then do
  say "usage: rexx tools/libindex.rex CLONE_DIR PREFIX PROVIDER_ID OUT_FILE"
  return 1
end
if prefix == '""' then prefix = ""
p = .OxLocalProvider~new(pid, pid, clone, prefix)
say "libindex: reading" clone"/"prefix
libs = p~catalogue
out = .array~new
out~append("-- library index for provider" pid "made" date("S") time() "by libindex.rex from" clone)
n = 0
do lib over libs
  lib~description = p~describe(lib)
  out~append(lib~asLine)
  n = n + 1
  if n // 25 = 0 then say "libindex:" n "of" libs~items
end
s = .stream~new(outFile)
s~open("write replace")
s~arrayOut(out)
s~close
say "libindex:" libs~items "libraries written to" outFile
return 0
::requires "LibraryProviders.cls"
