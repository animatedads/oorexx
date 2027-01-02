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

/* t77_archivemerge.rex -- (v0.110) OodArchiveMerge.cls: parts of zip files taken over; all others keep
   their bytes.  Where there are Python and unzip they read the result too.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
signal on syntax name noEstate
call oodZipPackage "ZipWriter.cls"
signal off syntax
long = "a line of some length"~copies(40)
a = zip(.array~of("first.txt", "1", "src/a.rex", "say 1" || "0a"x, "long.txt", long, "gone.txt", "g", "same.txt", "s"))
b = zip(.array~of("same.txt", "s", "src/a.rex", "say 2" || "0a"x, "long.txt", long"!", "new.txt", "n", "first.txt", "1"))
m = .OodArchiveMerge~new(a, b)
call ok "what differs", show(m), "gone.txt LEFT * long.txt DIFFERENT * new.txt RIGHT * src/a.rex DIFFERENT"
call ok "two taken over", m~take(pick(m, "src/a.rex gone.txt"), 2) m~isChanged(1) m~isChanged(2), "2 0 1"
call ok "  then", show(m), "long.txt DIFFERENT * new.txt RIGHT"
call ok "  its parts, in their order, the new one last", names(m, 2), "same.txt src/a.rex long.txt new.txt first.txt gone.txt"
call ok "  what was not taken keeps its bytes", m~bytes(2)~pos(b~left(b~pos("src/a.rex") - 31)) (m~bytes(2)~pos(b~substr(b~pos("long.txt") - 30, 90)) > 0), "1 1"
call ok "a part only the target has: out", m~take(pick(m, "new.txt"), 2) names(m, 2), "1 same.txt src/a.rex long.txt first.txt gone.txt"
call ok "the rest", m~take(pick(m, "long.txt"), 2) show(m) m~comparison~count("SAME"), "1  5"
call ok "undo", m~undo m~undo m~undo m~undo (m~bytes(2) == b) m~isChanged(2), "1 1 1 0 1 0"
m~take(pick(m, "new.txt long.txt"), 1); call ok "the other way", names(m, 1) m~isChanged(2), "first.txt src/a.rex long.txt gone.txt same.txt new.txt 0"
new = "say 'ö'" || "0a"x~copies(3) || long
call ok "another content", "[" || m~put(1, "src/a.rex", new) || "]" (m~archives[1]~read("src/a.rex") == new) m~archives[1]~read("first.txt"), "[] 1 1"
call ok "  there is no such part", m~put(1, "x", "") \== "", 1
c = a~left(a~length - 2) || "0300"x || "abc"; m = .OodArchiveMerge~new(c, b); m~take(pick(m, "gone.txt"), 1)
call ok "the file's comment stays; the last part too", m~bytes(1)~right(3) m~bytes(1)~pos("gone.txt"), "abc 0"
-- every part taken, at random: the two say the same then
.local~rnd = 77; bad = ""
do n = 1 to 60
  x = .array~new; y = .array~new
  do i = 1 to rnd(1, 12); if rnd(0, 3) > 0 then x~~append("p"i)~append("z"~copies(rnd(0, 90))); if rnd(0, 3) > 0 then y~~append("p"i)~append("z"~copies(rnd(0, 90))); end
  if x~items = 0 | y~items = 0 then iterate
  m = .OodArchiveMerge~new(zip(x), zip(y)); to = rnd(1, 2); m~take(m~comparison~entries, to)
  if m~comparison~count("SAME") \= m~comparison~entries~items then bad = bad n
end
call ok "60 pairs", bad, ""
-- others read it
d = "t77-"time("S")"-"random(1000, 9999)".zip"
m = .OodArchiveMerge~new(a, b); m~take(pick(m, "src/a.rex gone.txt new.txt"), 2); m~put(2, "long.txt", new)
s = .stream~new(d); s~open("WRITE REPLACE"); s~charOut(m~bytes(2)); s~close
address system "rexx -v" with output stem o. error stem e.
if rc = 0 & o.0 > 0 then do
  address system 'python3 -c "import zipfile,sys; z=zipfile.ZipFile(sys.argv[1]); print(z.testzip(), len(z.namelist()), len(z.read(sys.argv[2])))"' d 'long.txt' with output stem o. error stem e.
  if rc = 0 then call ok "Python reads it", o.1, "None 5" new~length
end
call SysFileDelete d
say "t77_archivemerge:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
noEstate:
  say "t77_archivemerge: left out:" condition("O")~message
  exit condition("O")~message~pos("ESTATE_PACKAGES") = 0
::routine zip
  use strict arg l
  z = oodZipPackage("ZipWriter.cls")~findClass("ZipWriter")~new
  do i = 1 to l~items by 2; z~addBytes(l[i], l[i + 1], 8 * (l[i + 1]~length > 20)); end
  return z~bytes
::routine pick
  use strict arg m, names
  out = .array~new; do e over m~comparison~entries; if names~wordPos(e[1]) > 0 then out~append(e); end
  return out
::routine show
  use strict arg m
  out = ""; do e over m~comparison~entries; if e[2] == "SAME" then iterate; if out \== "" then out = out "*"; out = out e[1] e[2]; end
  return out~strip
::routine names
  use strict arg m, side
  out = ""; do e over m~archives[side]~zip~entries; out = out e~name; end
  return out~strip
::routine rnd
  use strict arg a, b
  numeric digits 20
  .local~rnd = (.rnd * 1103515245 + 12345) // 2147483648
  return a + .rnd % 65536 // (b - a + 1)
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::requires "OodArchiveMerge.cls"
