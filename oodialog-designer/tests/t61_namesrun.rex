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

/* t61_namesrun.rex -- (v0.103) the programs in tests/names with every name they define
   renamed, one after the other: each says what it said before.  Where a use was left
   to the person the program may fail; where none was, it may not.
   For JavaScript (node), Python, C and C++ (gcc, g++), Java (javac) and SQL (Python's sqlite3);
   a language whose programs are not on this machine is not tried, and that is said.
     rexx tests/t61_namesrun.rex [js py c cpp java sql] [all]      -- all: not only some of C, C++ and Java
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
parse arg which
.local~t.n = 0; .local~t.bad = 0
parse source . . me
here = filespec("location", me) || "names/"
all = which~wordPos("all") > 0
if all then which = which~delWord(which~wordPos("all"), 1)
if which~strip == "" then which = "js py sql c cpp java"
call random 1, 2, 103
do l over which~makeArray(" ")
  select case l
    when "js" then parse value "node | node main.mjs | main.mjs tax.mjs out.mjs | 1" with need "|" cmd "|" files "|" part
    when "py" then parse value "python3 | python3 -B main.py | main.py shop.py | 1" with need "|" cmd "|" files "|" part
    when "sql" then parse value "python3 | python3 -B run.py main.sql | main.sql | 1" with need "|" cmd "|" files "|" part
    when "c" then parse value "gcc | gcc -w -o x *.c && ./x | main.c item.c item.h | 3" with need "|" cmd "|" files "|" part
    when "cpp" then parse value "g++ | g++ -w -std=c++17 -o x *.cpp && ./x | main.cpp shop.hpp | 6" with need "|" cmd "|" files "|" part
    when "java" then parse value "javac | javac -nowarn -d . *.java && java -cp . Main | Main.java Shop.java | 5" with need "|" cmd "|" files "|" part
  end
  if \there(need~strip) then do; say "  --  " l": no" need~strip "here, not tried"; iterate; end
  call every l, here || l, cmd~strip, files~strip~makeArray(" "), part * \all + all
end
say "t61_namesrun:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0

::routine there
  signal on syntax name no
  use strict arg program
  o = .array~new
  address system "command -v" program with output using (o) error using (o)
  return rc = 0
no:
  return .false
::routine every
  use strict arg l, from, cmd, files, part
  dir = .File~temporaryPath~string || "/t61" || l || random(1, 999999)
  address system 'cp -r "'from'" "'dir'"'
  want = run(dir, cmd)
  call ok l": the program runs", want~left(3) \== "RC " & want \== "", 1
  if want~left(3) == "RC " then do; say want; return; end
  places = .array~new; was = .array~new
  do f over files; t = oodReadFile(from"/"f); was~append(t); places~append(.OodPlace~new(f, "FILE", t)); end
  x = .OodNameIndex~new(places)
  same = 0; asked = 0; wrong = 0; hand = 0
  do p over places
    done = .set~new
    do d over x~names(p)~defs
      k = d~line d~col; if done~hasIndex(k) then iterate
      done~put(k)
      if part > 1 then if random(1, part) > 1 then iterate
      e = x~entities(p, d~line, d~col)
      if e~items = 0 then do; wrong += 1; say "       nothing at" p~label d~line":"d~col d~name; iterate; end
      r = .OodNameRename~new(x, e[1]); new = "zz"e[1]~name
      if r~check(new) \== "" then iterate       -- (main, __init__)
      open = 0; do u over r~uses; if \u~chosen & u~why \== "STRING" then open += 1; end
      r~apply(new)
      if r~remark(e[1]~name) \== "" then hand += 1     -- (a public class: its file is the person's to rename)
      else do
        do i = 1 to files~items; call put dir"/"files[i], places[i]~text; end
        if run(dir, cmd) == want then same += 1
        else if open > 0 then asked += 1
        else do; wrong += 1; say "       " e[1]~string run(dir, cmd)~left(200)~changeStr("0a"x, " / "); end
      end
      r~undo
      do i = 1 to files~items; if places[i]~text \== was[i] then wrong += 1; call put dir"/"files[i], was[i]; end
    end
  end
  say "      " l":" same "names renamed and the program says the same;" asked "with a use left to the person;" hand "with a file to rename"
  call ok l": none that was sure is wrong", wrong, 0
  call ok l": most are sure", same > asked * 4, 1
  address system 'rm -rf "'dir'"'
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
::routine run
  use strict arg dir, cmd
  o = .array~new; e = .array~new
  address system 'cd "'dir'" &&' cmd with output using (o) error using (e)
  t = o~makeString("L", "0a"x)
  if rc \= 0 then return "RC" rc t e~makeString("L", "0a"x)
  return t
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodNameIndex.cls"
::requires "OodFindFiles.cls"
