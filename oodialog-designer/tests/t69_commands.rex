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

/* t69_commands.rex -- (v0.107) the programs of src that are started by name: each is a program at
   all (in v0.106 oodcompare.rex was not), and oodcompare.rex does what -h says, with its end's
   code.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
parse source . . me
root = filespec("location", me) || ".."
.local~t.n = 0; .local~t.bad = 0
call SysFileTree root"/src/*.rex", "f.", "FO"
do i = 1 to f.0; call ok filespec("name", f.i) "is a program", why(f.i), ""; end
call ok "  all of them", f.0 >= 8, 1
d = "t69-"time("S")"-"random(1000, 9999); call SysMkDir d
address system "rexx -v" with output stem o. error stem e.
if rc \= 0 | o.0 = 0 then say "  (no command line here: the rest is left out)"
else do
  call put "a.txt", "one|two|three"; call put "b.txt", "one|2|three"
  call put "base.txt", "one|two|three|four|five"; call put "mine.txt", "1|two|three|four|five"; call put "theirs.txt", "one|two|three|four|5"
  call put "a.csv", "id,v|1,a|2,b"; call put "b.csv", "id,v|2,c|1,a"
  call put "a.bin", "00"x"abcdefghijkl"; call put "b.bin", "00"x"abcXdefghijkl"
  call put "b/x.txt", "x"; call put "m/x.txt", "y"; call put "t/x.txt", "x"; call put "t/new.txt", "n"; call put "b/c.txt", "c"; call put "m/c.txt", "c1"; call put "t/c.txt", "c2"
  call ok "-h", run("-h")~word(1) > 0 | .t.out~pos("-patch") = 0, 0
  call ok "-patch", run("-patch" d"/a.txt" d"/b.txt") has("-two") has("+2"), "1 1 1"
  call ok "  the same", run("-patch" d"/a.txt" d"/a.txt"), 0
  call ok "-patch of bytes", run("-patch" d"/a.bin" d"/b.bin") has("no text"), "1 1"
  call ok "-report", run("-report" d"/r.html" d"/a.txt" d"/b.txt") (oodReadFile(d"/r.html")~pos("<html") > 0), "1 1"
  call ok "-report of bytes, lined up", run("-report" d"/r.html" d"/a.bin" d"/b.bin") (oodReadFile(d"/r.html")~pos("<mark>..</mark>") > 0), "1 1"
  call ok "-merge", run("-merge" d"/mine.txt" d"/theirs.txt" d"/base.txt") .t.out, "0 1|two|three|four|5"
  call ok "-list", run("-list" d"/b" d"/t") has("RIGHT"), "1 1"
  call ok "-list of three", run("-list" d"/m" d"/t" d"/b") has("CONFLICT  c.txt") has("MINE      x.txt (CHANGED)") has("THEIRS    new.txt (ADDED)"), "1 1 1 1"
  call ok "-merge of three folders", run("-merge" d"/m" d"/t" d"/b" d"/o") has("CONFLICT  c.txt") oodReadFile(d"/o/x.txt")~left(1) oodReadFile(d"/o/new.txt")~left(1) (oodReadFile(d"/o/c.txt")~pos("<<<<<<<") > 0), "1 1 y n 1"
  call ok "  not where something is", run("-merge" d"/m" d"/t" d"/b" d"/o"), 2
  call ok "-table", run("-table" d"/a.csv" d"/b.csv") has('"b" -> "c"'), "1 1"
  call ok "  by a column", run("-table -key v" d"/a.csv" d"/b.csv") has("-  b") has("+  c"), "1 1 1"
  call ok "  no such column", run("-table -key z" d"/a.csv" d"/b.csv"), 2
  call ok "-parts, a wrong option, a file that is not there", run("-nothing" d"/a.txt" d"/b.txt") run(d"/a.txt" d"/zz.txt"), "2 2"
end
call clean d
say "t69_commands:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
run:                                      -- the end's code; what it said in .t.out
  parse arg args
  address system "rexx" root"/src/oodcompare.rex" args with output stem o. error stem e.
  code = rc
  out = ""; do k = 1 to o.0; out = out || o.k"|"; end; do k = 1 to e.0; out = out || e.k"|"; end
  .local~t.out = out~strip("T", "|")
  return code
has: return .t.out~pos(arg(1)) > 0
put: procedure expose d
  parse arg name, text
  .File~new(filespec("location", d"/"name))~makeDirs
  s = .stream~new(d"/"name); s~open("WRITE REPLACE"); s~charout(text~changeStr("|", "0a"x) || "0a"x); s~close
  return
::routine why                             -- "" if it can be translated
  use strict arg path
  signal on syntax
  r = .Routine~newFile(path)
  return ""
syntax:
  c = condition("O")
  if c~message~caselessPos("ooDialog.cls") > 0 | c~message~caselessPos("USERDIALOG") > 0 then return ""   -- (translated: a dialog, which is not here)
  if c~code = 43.901, c~message~caselessPos('"js.cls"') > 0 then return ""   -- (translated: js.cls is the browser page's own)
  return c~message "line" c~position
::routine clean
  use strict arg d
  do f over .File~new(d)~listFiles
    if f~isDirectory then call clean f~absolutePath
    else call SysFileDelete f~absolutePath
  end
  call SysRmDir d
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodCompare.cls"
