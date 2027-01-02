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

/* t65_large.rex -- (v0.106) a text of any size (OodLargeText.cls): against a string changed the
   same way, with LF, CR LF and both; found, replaced, undone, saved; in the editor and the desk.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

.local~t.n = 0; .local~t.bad = 0
d = "t65-"time("S")"-"random(1000, 9999)
call SysMkDir d
call random , , 65
h = .OodRexxSearch~new
do mode over .array~of("LF", "CRLF", "BOTH")
  t = .mutableBuffer~new
  do i = 1 to 3000
    l = "line" i "of some log" random(1, 999999) copies("x", random(0, 120)); if random(1, 60) = 1 then l = ""
    e = "0a"x; if mode == "CRLF" then e = "0d0a"x
    if mode == "BOTH" then if random(0, 1) then e = "0d0a"x
    t~append(l, e)
  end
  if mode \== "LF" then t~append("no end")
  call put d"/a.txt", t~string
  b = .OodLargeBuffer~new(.OodBytes~ofFile(d"/a.txt"))
  if mode == "BOTH" then ref = .Ref~new(t~string)
  else ref = .Ref~new(t~string~changeStr("0d0a"x, "0a"x))
  call ok mode": read", (b~lineCount = ref~lineCount) (b~length = ref~length) b~crlf b~isChanged, "1 1" (mode == "CRLF") 0
  hist = .array~new; wrong = ""
  do r = 1 to 60 while wrong == ""
    n = ref~length; a = random(1, n + 1); z = min(n + 1, a + random(0, 200)); if r // 17 = 0 then z = min(n + 1, a + random(0, 9000))
    w = ""; do random(0, 4); w ||= "new" random(1, 99); if random(0, 2) = 0 then w ||= "0a"x; end
    c = b~replace(a, z, w); ref~replace(a, z, w)
    if c \== .nil then hist~append(c)
    if b~lineCount \= ref~lineCount | b~length \= ref~length then wrong = wrong "count" r
    do 5
      l = random(1, ref~lineCount); if b~line(l) \== ref~line(l) then wrong = wrong "line" l
      o = random(1, ref~length + 1); if b~posOf(o)~makeString("L", ",") \== ref~posOf(o)~makeString("L", ",") then wrong = wrong "pos" o
      k = random(1, 50); if b~offsetOf(l, k) \= ref~offsetOf(l, k) then wrong = wrong "offset" l k
      z = min(ref~length + 1, o + random(0, 3000)); if b~substr(o, z) \== ref~substr(o, z) then wrong = wrong "substr" o z
    end
    if r // 15 = 0 then do
      back = .array~new
      do i = hist~items to hist~items - 4 by -1; b~apply(hist[i]~inverse); back~insert(hist[i], .nil); end
      do c over back; b~apply(c); end
      if b~whole \== ref~text then wrong = wrong "undone and redone" r
      o = .OodSearchOptions~new("NEW" random(1, 99))
      do way over .array~of(0, 1)
        f = random(1, ref~length); x = b~find(h, o, f, way); y = h~find(ref~text, o, f, way)
        if \same(x, y) then wrong = wrong "found" f way
      end
    end
  end
  call ok mode": 60 edits", wrong, ""
  now = ref~text
  x = b~replaceEach(h, .OodSearchOptions~new("log", "journal"))
  call ok mode": all replaced, one change", (x[2] = now~countStr("log")) (b~whole == now~changeStr("log", "journal")), "1 1"
  b~apply(x[1]~inverse); call ok mode":   and back", b~whole == now, 1
  r = b~save
  disk = oodReadFile(d"/a.txt"); if mode == "CRLF" then disk = disk~changeStr("0d0a"x, "0a"x)
  call ok mode": saved", r[1] r[2] b~isChanged (disk == now), " 1 0 1"
  do i = hist~items to 1 by -1; b~apply(hist[i]~inverse); end
  first = t~string; if mode == "CRLF" then first = first~changeStr("0d0a"x, "0a"x)
  call ok mode": undone to the start, past the save", (b~whole == first) b~isChanged, "1 1"
  b~close
end
/* ---- in the editor and the desk ---- */
.OodEditDesk~largeFrom = 10000
ed = .OodEditor~new(.nil, .StandInProxy~new)
k = .OodEditDesk~new(ed, d"/kept")
t = ""; do i = 1 to 2000; t ||= "say" i "-- a line" || "0d0a"x; end
call put d"/big.rex", t; call put d"/small.rex", "say 1" || "0a"x
k~open(.OodFilePlace~new(d"/small.rex")); g = k~open(.OodFilePlace~new(d"/big.rex"))
call ok "a large text", g~isLarge g~isBytes ed~buffer~lineCount g~crlf g~lang, "1 0 2001 1 rexx"
ed~gotoLine(1500); ed~run("insertText", "x"); call ok "typed", ed~buffer~line(1500) g~title, "xsay 1500 -- a line *big.rex"
ed~run("undo"); call ok "undone", ed~buffer~line(1500) g~isChanged, "say 1500 -- a line 0"
call ok "its colours, far down", ed~states~runs(ed~buffer, 1500)~items > 1, 1
ed~search~pattern = "say 777 "; ed~run("findNext"); call ok "found, round the end", ed~buffer~posOf(ed~sel~start)[1], 777
ed~search~replacement = "SAY 777 "; ed~replaceOne; call ok "replaced", ed~buffer~line(777), "SAY 777 -- a line"
ed~search~pattern = "a line"; ed~search~replacement = "a row"; call ok "all replaced", ed~replaceAll ed~buffer~line(2000), "2000 say 2000 -- a row"
ed~run("undo"); call ok "  one step", ed~buffer~line(2000) ed~buffer~line(777), "say 2000 -- a line SAY 777 -- a line"
ed~run("sortLines"); call ok "sorting all of it is refused", ed~buffer~line(1), "say 1 -- a line"
ed~select(ed~buffer~offsetOf(3, 1), ed~buffer~offsetOf(5, 1)); ed~run("sortLinesDown"); call ok "  of two lines not", ed~buffer~line(3), "say 4 -- a line"
k~show(1); call ok "the other text", ed~text g~isLarge, "say 1" || "0a"x 1
k~show(2); ed~gotoLine(100)
call ok "saved, with its line ends", k~save(2) || g~isChanged, "0"
disk = oodReadFile(d"/big.rex"); call ok "  in the file", disk~countStr("0d0a"x) disk~countStr("0a"x) disk~pos("SAY 777"), "2000 2000" t~pos("say 777 ")
call ok "as bytes, at the same place", k~turn(2) || k~current~isBytes k~current~doc~bytes~read(k~current~doc~caret, 7), "1 say 100"
call ok "  and back", k~turn(2) || k~current~isLarge ed~buffer~posOf(ed~sel~caret)~makeString("L", ","), "1 100,1"
call put d"/big.rex", t || "more"; call ok "written by somebody else", k~changedOutside(k~current), 1
k~reload(2); call ok "read again", ed~buffer~line(2001) ed~buffer~posOf(ed~sel~caret)[1], "more 100"
f = .OodFindFiles~new(k~searchPlaces, .OodSearchOptions~new("say"))
call ok "find in files says that it is left out", f~skipped~items, 1
call put d"/one.txt", copies("no end", 3000000); k~open(.OodFilePlace~new(d"/one.txt")); call ok "lines without an end: bytes", k~current~isBytes, 1
text = k~sessionText; k2 = .OodEditDesk~new(.OodEditor~new(.nil, .StandInProxy~new), d"/kept"); k2~restore(text)
call ok "the session", k2~texts~items k2~texts[2]~isLarge k2~texts[2]~buffer~posOf(k2~texts[2]~parts["SEL"]~caret)[1] k2~texts[3]~isBytes, "3 1 100 1"
/* ---- beyond a thousand million characters: no digit is lost ---- */
far = .OodLargeBuffer~new(.OodBytes~ofSource(.FarText~new(1200000000)))
ed~newText; .OodLanguages~use(ed, "rexx"); ed~takeBuffer(far)
call ok "1.2 GB", far~lineCount far~length, "12000001 1200000000"
ed~gotoLine(11999999); call ok "  a line's offset", ed~sel~caret, 1199999801
ed~run("insertText", copies("word", 15)); do 30; ed~run("left"); end
ed~run("insertText", "s"); ed~run("assist")   -- (in the middle of a long word: with nine digits its beginning was looked for without end)
call ok "  typed", far~line(11999999)~left(34)~right(6) ed~sel~caret, "wosrdw" 1199999832
ed~run("wordLeft"); call ok "  a word back", ed~sel~caret, 1199999801
ed~run("selectRight"); ed~run("selectDown"); call ok "  selected", ed~sel~end - ed~sel~start, 162
do 3; ed~run("undo"); end; call ok "  undone", far~isChanged, 0
ed~run("docEnd"); ed~run("backspace"); call ok "  the last one gone", far~length far~posOf(far~length + 1)~makeString("L", ","), "1199999999 12000000,100"
ed~newText
do i = k~texts~items to 1 by -1; k~close(i); end
do i = k2~texts~items to 1 by -1; k2~close(i); end
call SysFileTree d"/*", "f.", "FOS"; do i = 1 to f.0; call SysFileDelete f.i; end
call SysRmDir d"/kept"; call SysRmDir d
say "t65_large:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
same: procedure
  use arg x, y
  if x == .nil | y == .nil then return x == y
  return x~start = y~start & x~length = y~length & x~text == y~text
::routine put
  use strict arg name, text
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text); s~close
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got~string == want~string then return
  .local~t.bad = .t.bad + 1
  say "NOT OK" what; say "  got " got; say "  want" want
::options digits 18
::class FarText                          -- lines of 100 characters without end
::attribute length get
::method init; expose length part; use strict arg length; part = ("say 'a line of the far text'"~left(99, ".") || "0a"x)~copies(700)
::method close
::method read
  expose part
  use strict arg at, n
  off = (at - 1) // 100
  return part~copies((n + off) % part~length + 1)~substr(off + 1, n)
::class StandInProxy
::attribute text
::method init; expose text; text = ""
::method setText; expose text; use strict arg text
::method getText; expose text; return text
::method selectAll
::method caretToEnd
::method focus
::class Ref
::attribute text
::method init; expose text lines starts; use strict arg text; self~cut
::method cut; expose text lines starts
  lines = text~makeArray("0a"x); if text == "" | text~right(1) == "0a"x then lines~append("")
  starts = .array~new; o = 1; do l over lines; starts~append(o); o += l~length + 1; end
::method lineCount; expose lines; return lines~items
::method length; expose text; return text~length
::method line; expose lines; use strict arg n; return lines[n]
::method substr; expose text; use strict arg a, z; return text~substr(a, z - a)
::method replace; expose text; use strict arg a, z, w; text = text~left(a - 1) || w || text~substr(z); self~cut
::method offsetOf; expose lines starts; use strict arg l, c; return starts[l] + min(c, lines[l]~length + 1) - 1
::method posOf; expose starts; use strict arg o
  lo = 1; hi = starts~items
  do while lo < hi; m = (lo + hi + 1) % 2; if starts[m] <= o then lo = m; else hi = m - 1; end
  return .array~of(lo, o - starts[lo] + 1)
::requires "OodEditDesk.cls"
::requires "OodLanguages.cls"
::requires "OodLargeText.cls"
::requires "OodFindFiles.cls"
