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

/* portcheck.rex -- what in ooRexx programs ties them to Windows or to Unix,
   and what the other platforms have instead: the portable plugin's map
   (plugins/portable/portable.txt) and scan, for whole files, from a
   command line.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/portcheck.rex [--to windows,linux,wasm] [--plan] FILE ...
     --to    the platforms the code should run on (default: all three)
     --plan  also the portable library each file would need: the map's
             proposals, by yes, partly and no
   REXX_PATH must reach plugins/portable (PortableCore.cls).  Exit: the
   number of items found, so 0 means nothing is tied to one platform.

   The report is written with SAY, as tests/run_all.rex writes its log:
   oorexx_logging v0.7's targets hold events for later, and this report is
   the tool's output, read as it is printed. */
parse arg argline
targets = "windows linux wasm"
plan = .false
files = .array~new
do while argline \= ""
  parse var argline w argline
  if w == "--to" then do
    parse var argline t argline
    targets = t~translate(" ", ",")
  end
  else if w == "--plan" then plan = .true
  else files~append(w)
end
if files~items = 0 then do
  say "usage: rexx tools/portcheck.rex [--to windows,linux,wasm] [--plan] FILE ..."
  return 0
end
map = .PortableMap~beside
total = 0
do f over files
  s = .stream~new(f)
  if s~query("exists") == "" then do
    say "portcheck:" f "is not there"
    iterate
  end
  s~open("read")
  lines = s~arrayIn
  s~close
  r = .PortableReport~new(.PortableScanner~new(map)~scan(lines, targets))
  do l over r~lines("== " || f || " (for" targets || ")")
    say l
  end
  if plan then do
    p = r~plan
    say ""
    say "  The portable library this file would need:"
    do w over .array~of("YES", "PARTLY", "NO")
      do l over p[w]
        say "   " w~lower~left(7) l
      end
    end
  end
  total += r~items~items
  say ""
end
say "portcheck:" total "item(s) tied to one platform, in" files~items "file(s)"
return total
::requires "PortableCore.cls"
