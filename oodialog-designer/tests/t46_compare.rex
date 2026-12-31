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

/* t46_compare.rex -- OodCompare: texts, options, aligned rows, patches,
   merges and folders.  Random texts are checked against what must hold for
   any comparison; patch, git and diff3 judge where they are installed.
   Usage: rexx t46_compare.rex [scratch folder]
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
parse arg scratch
if scratch~strip == "" then scratch = "/tmp/t46-"random(100000, 999999)
scratch = scratch~strip
c = .OodCompare~new(txt("a b c d"), txt("a x c d"))
call ok "one line changed", kinds(c), "SAME CHANGED SAME"
call ok "  the summary", c~summary~makeString("L", " "), "1 0 0 1"
call ok "the same twice", .OodCompare~new(txt("a b"), txt("a b"))~same, 1
call ok "both empty", .OodCompare~new("", "")~blocks~items, 0
call ok "one empty", kinds(.OodCompare~new("", txt("a b"))), "RIGHT"
call ok "a line added at the end", kinds(.OodCompare~new(txt("a b"), txt("a b c"))), "SAME RIGHT"
call ok "a line taken from the front", kinds(.OodCompare~new(txt("z a b"), txt("a b"))), "LEFT SAME"
call ok "CR LF against LF is no difference", .OodCompare~new("a"||"0d0a"x||"b"||"0d0a"x, txt("a b"))~same, 1

-- where an added stretch is cut
l = "::method a" || nl || "  return 1" || nl || nl || "::method c" || nl || "  return 1" || nl || nl
r = "::method a" || nl || "  return 1" || nl || nl || "::method b" || nl || "  return 1" || nl || nl || "::method c" || nl || "  return 1" || nl || nl
d = .OodCompare~new(l, r)~differences
call ok "an added method is one stretch, from its directive to its empty line", d~items d[1]~string, "1 RIGHT 4+0 4+3"

-- options
o = .OodCompareOptions~new
o~ignoreCase = .true
call ok "case", .OodCompare~new(txt("Say a"), txt("SAY A"), o)~same, 1
o = .OodCompareOptions~new; o~ignoreBlanks = "CHANGE"
call ok "blanks: how many", .OodCompare~new("a  = 1 "nl, "a = 1"nl, o)~same, 1
call ok "  but not whether", .OodCompare~new("a = 1"nl, "a =1"nl, o)~same, 0
o~ignoreBlanks = "ALL"
call ok "  all of them", .OodCompare~new("a = 1"nl, "a"||"09"x||"=1"nl, o)~same, 1
o = .OodCompareOptions~new; o~ignoreBlankLines = .true
c = .OodCompare~new(txt("a b"), "a"nl||nl||"b"nl, o)
call ok "blank lines", c~same kinds(c), "1 SAME PASSED SAME"
o = .OodCompareOptions~new; o~ignoreContaining = .array~of("Date:")
call ok "lines with a word in them", .OodCompare~new("x"nl"Date: 1"nl, "x"nl"Date: 2"nl, o)~same, 1
o = .OodCompareOptions~new; o~columns = "7-72"
call ok "columns 7-72: a card's numbers do not count", .OodCompare~new("000100 MOVE A TO B."nl, "000900 MOVE A TO B."nl, o)~same, 1
call ok "  what is in them does", .OodCompare~new("000100 MOVE A TO B."nl, "000100 MOVE A TO C."nl, o)~same, 0
o~columns = "9-3"
call ok "columns the wrong way round are refused", refused(o), "columns: 9-3 ends before it starts"

-- the parts of a line, and lines paired by what they say
p = oodLineParts("say 'hello world'", "say 'hello Tom'")
call ok "the word that differs", spot(p[1]) "/" spot(p[2]), "12+5 / 12+3"
o = .OodCompareOptions~new; o~byCharacter = .true
p = oodLineParts("count1", "count2", o)
call ok "by character", spot(p[1]) "/" spot(p[2]), "6+1 / 6+1"
l = "head" || nl || "call total a, b" || nl || "tail" || nl
r = "head" || nl || "x = 17" || nl || "call total a, b, c" || nl || "tail" || nl
call ok "a changed line stands against the one like it", rows(.OodCompare~new(l, r)), "1:1 0:2 2:3 3:4"

-- a patch
call SysMkDir scratch
c = .OodCompare~new(txt("a b c d e f g h i j k l m n o p"), txt("a B c d e f g h i j k l m N o p q"))
want = "--- x"nl"+++ y"nl"@@ -1,5 +1,5 @@"nl" a"nl"-b"nl"+B"nl" c"nl" d"nl" e"nl"@@ -11,6 +11,7 @@"nl" k"nl" l"nl" m"nl"-n"nl"+N"nl" o"nl" p"nl"+q"nl
call ok "a unified diff, two hunks", c~patch("x", "y"), want
call ok "none for the same", .OodCompare~new("a", "a")~patch("x", "y"), ""
o = .OodCompareOptions~new; o~ignoreCase = .true
call ok "a patch hides nothing, whatever the options", .OodCompare~new(txt("a"), txt("A"), o)~patch("x", "y") \== "", 1

-- random texts: what must always hold
bad = 0; badPatch = 0; tried = 0; usePatch = found("patch"); seed = random(1, 100, 4711)
do k = 1 to 150
  a = made(random(0, 25)); b = changed(a)
  if random(1, 4) = 1 then b = made(random(0, 25))
  ta = joinUp(a, random(0, 3) > 0); tb = joinUp(b, random(0, 3) > 0)
  c = .OodCompare~new(ta, tb)
  if \holds(c) then bad += 1
  if usePatch & k <= 60 then do
    tried += 1
    if \patches(ta, tb, c~patch("f", "f")) then do; badPatch += 1; say "   " c2x(ta) "/" c2x(tb); end
  end
end
call ok "150 random pairs: the blocks cover both sides, the same is the same", bad, 0
if usePatch then call ok "  patch makes the right from the left," tried "times", badPatch, 0
else say "  --   patch is not here: not tried"
big = .array~new
do i = 1 to 3000; big~append("line" i "of a long text"); end
other = big~copy
do i = 100 to 2900 by 100; other[i] = "changed" i; end
call time "R"
c = .OodCompare~new(big~makeString("L", nl), other~makeString("L", nl))
t = time("E")
call ok "3000 lines, 29 changed" , c~differences~items, 29
say "      in" t "seconds"
call ok "  in time", t < 20, 1

-- a merge
base = txt("one two three four five six seven")
m = .OodMerge3~new(base, txt("one TWO three four five six seven"), txt("one two three four five SIX seven eight"))
call ok "both changed, in different places: no conflict", m~conflicts~items, 0
call ok "  both are in", m~text~changeStr(nl, " ")~strip, "one TWO three four five SIX seven eight"
m = .OodMerge3~new(base, txt("one 2 three four five six seven"), txt("one zwei three four five six seven"))
call ok "the same line in two ways is a conflict", m~conflicts~items, 1
call ok "  between git's marks", m~text("a", "b")~changeStr(nl, " ")~strip, "one <<<<<<< a 2 ======= zwei >>>>>>> b three four five six seven"
r = m~conflicts[1]
r~take = "MINE+THEIRS"
call ok "  mine, then theirs", m~conflicts~items m~text~changeStr(nl, " ")~strip, "0 one 2 zwei three four five six seven"
r~own = .array~of("two!"); r~take = "TEXT"
call ok "  one's own", m~text~changeStr(nl, " ")~strip, "one two! three four five six seven"
m = .OodMerge3~new(base, txt("one three four five six seven"), txt("one three four five six seven"))
call ok "the same change twice is no conflict", m~conflicts~items m~changes[1]~kind, "0 BOTH"
back = oodReadConflicts("a"nl"<<<<<<< HEAD"nl"x"nl"======="nl"y"nl">>>>>>> b"nl"z"nl)
call ok "git's marks are read back", back~items back[2]~kind back[2]~mine[1] back[2]~theirs[1], "3 CONFLICT x y"
call ok "  a text with none", oodReadConflicts("a"nl"======="nl) == .nil, 1
-- (v0.98) each side takes one of a run of like lines out: one goes, not two (found by the random merges)
base9 = txt("a return say say say return return return say end a end {} return a a a say end")
mine9 = txt("a new2 say say say return return say end a in1 end new1 return a a a say end")
theirs9 = txt("a return say say say return return say end a end {} return a in2 a a say end")
m = .OodMerge3~new(base9, mine9, theirs9)
call ok "a line both took out of a run goes once", m~conflicts~items m~text~changeStr(nl, " ")~strip, "0 a new2 say say say return return say end a in1 end new1 return a in2 a a say end"
-- a line one side put in and one it took out of the same run are one change there
base9 = txt("x=1 say say say a {} {} end a return return say a a")
mine9 = txt("x=1 say say a {} {} a return return say a a")
theirs9 = txt("x=1 new3 say say a {} {} a return return in2 say new2 new3")
m = .OodMerge3~new(base9, mine9, theirs9)
call ok "lines put in and taken out of one run are one change", m~conflicts~items m~text~changeStr(nl, " ")~strip, "0 x=1 new3 say a {} {} a return return in2 say new2 new3"
-- and what stands beside other lines taken out is one stretch with them
base9 = txt("do; return {} end end end end {} end return return end do; {} say do; do; say end")
mine9 = txt("do; new3 new1 in3 end end end new2 {} end return return end do; {} say do; say end")
theirs9 = txt("do; return {} end end in3 end end {} end return return end do; {} say do; do; say end")
m = .OodMerge3~new(base9, mine9, theirs9)
call ok "lines taken out of a run join those taken out above", m~conflicts~items m~text~changeStr(nl, " ")~strip, "0 do; new3 new1 in3 end in3 end end new2 {} end return return end do; {} say do; say end"
bad = 0; clean = 0; useGit = found("git"); told = 0
do k = 1 to 80
  a = made(random(4, 20)); x = changed(a); y = changed(a)
  m = .OodMerge3~new(joinUp(a, 1), joinUp(x, 1), joinUp(y, 1))
  if \mergeHolds(m, a, x, y) then bad += 1
  if useGit & m~conflicts~items = 0 then do
    g = gitMerge(joinUp(a, 1), joinUp(x, 1), joinUp(y, 1))
    if g \== .nil then do; told += 1; if g == m~text then clean += 1; end
  end
end
call ok "80 random merges: each side whole in the regions", bad, 0
if useGit then call ok "  where git merges with no conflict as well, the same text", clean, told
if useGit then say "     " told "of them"

-- folders
l = scratch"/l"; r = scratch"/r"
call SysMkDir l; call SysMkDir r; call SysMkDir l"/sub"; call SysMkDir r"/sub"; call SysMkDir l"/.git"
call put l"/same.txt", "x"; call put r"/same.txt", "x"
call put l"/other.txt", "Say 1"; call put r"/other.txt", "say 1"
call put l"/sub/a.txt", "1"; call put r"/sub/b.txt", "2"
call put l"/.git/HEAD", "ref"
f = .OodFolderCompare~new(l, r)
s = ""
do e over f~entries; s = s e[1]":"e[2]; end
call ok "folders", s~strip, "other.txt:DIFFERENT same.txt:SAME sub/a.txt:LEFT sub/b.txt:RIGHT"
o = .OodCompareOptions~new; o~ignoreCase = .true
call ok "  with options", .OodFolderCompare~new(l, r, o)~count("SAME"), 2
h = oodHexLines("Alchemy" || "00"x || "0123456789")
call ok "a dump", h~makeArray(nl)[1], "00000000  41 6C 63 68 65 6D 79 00  30 31 32 33 34 35 36 37  Alchemy.01234567"
call ok "bytes that are no text", oodIsBinary("a" || "00"x) oodIsBinary("abc"), "1 0"
page = .OodCompare~new("a <b>"nl"q"nl, "a <i>"nl"q"nl)~report("l", "r")
call ok "the report marks the part, and escapes", page~contains("a &lt;<mark>b</mark>&gt;"), 1
do f over .array~of(l"/same.txt", l"/other.txt", l"/sub/a.txt", l"/.git/HEAD", r"/same.txt", r"/other.txt", r"/sub/b.txt"); call SysFileDelete f; end
do f over .array~of(l"/sub", r"/sub", l"/.git", l, r, scratch); call SysRmDir f; end
say "t46_compare:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad

::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got  [" || got~string~changeStr("0a"x, "|") || "]"; say "       want [" || want~string~changeStr("0a"x, "|") || "]"
::routine txt
  use arg words
  t = ""
  do w over words~makeArray(" "); t ||= w || "0a"x; end
  return t
::routine kinds
  use arg c
  t = ""
  do b over c~blocks; t = t b~kind; end
  return t~strip
::routine rows
  use arg c
  t = ""
  do r over c~rows; t = t r[1]":"r[2]; end
  return t~strip
::routine spot
  use arg ranges
  t = ""
  do r over ranges; t = t r[1]"+"r[2]; end
  return t~strip
::routine refused
  use arg o
  signal on syntax name was
  c = .OodCompare~new("a", "b", o)
  return "taken"
was:
  return condition("O")~additional[1]
::routine made
  use arg n
  out = .array~new
  do n; out~append(word("end return do; x=1 say {} a", random(1, 7))); end
  return out
::routine changed
  use arg a
  b = a~copy
  do random(0, 5)
    i = random(1, max(1, b~items))
    select case random(1, 3)
      when 1 then if b~items > 0 then b~delete(i)
      when 2 then if b~items > 0 then b[i] = "new" || random(1, 3)
      otherwise if b~items > 0 then b~insert("in" || random(1, 3), i); else b~append("in")
    end
  end
  return b
::routine joinUp
  use arg a, ended
  if a~items = 0 then return ""
  t = a~makeString("L", "0a"x)
  if ended then t ||= "0a"x
  return t
::routine holds                           -- the blocks in order, without a gap; SAME is the same; no two differences touch
  use arg c
  i = 1; j = 1; was = ""
  do b over c~blocks
    if b~l1 \= i | b~r1 \= j then return .false
    if b~ln = 0 & b~rn = 0 then return .false
    if b~kind == "SAME" then do n = 0 to b~ln - 1
      if c~left[i + n] \== c~right[j + n] then return .false
    end
    else if was == "DIFF" then return .false
    was = "DIFF"; if b~kind == "SAME" then was = "SAME"
    i += b~ln; j += b~rn
  end
  if i \= c~left~items + 1 | j \= c~right~items + 1 then return .false
  i = 1; j = 1                            -- the rows show every line once, in order
  do r over c~rows
    if r[1] > 0 then do; if r[1] \= i then return .false; i += 1; end
    if r[2] > 0 then do; if r[2] \= j then return .false; j += 1; end
  end
  return i = c~left~items + 1 & j = c~right~items + 1
::routine mergeHolds
  use arg m, a, x, y
  b = .array~new; l = .array~new; r = .array~new
  do g over m~regions
    b~appendAll(g~base); l~appendAll(g~mine); r~appendAll(g~theirs)
  end
  return b~makeString == a~makeString & l~makeString == x~makeString & r~makeString == y~makeString
::routine found
  use arg program
  signal on syntax name none
  out = .array~new
  address system "command -v" program with output using (out) error using (.array~new)
  return out~items > 0
none:                                      -- (no shell here: ooRexx/WASM)
  return .false
::routine put
  use arg f, text
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(text); s~close
::routine patches                         -- patch, on the left's text, gives the right's
  use arg ta, tb, diff
  f = "/tmp/t46-p"random(100000, 999999)
  call put f, ta; call put f".diff", diff
  out = .array~new
  if diff \== "" then address system "patch -s -E" f f".diff" with output using (out) error using (out)
  got = ""; if SysFileExists(f) then got = oodReadFile(f)
  address system "rm -f" f f".diff" f".rej" f".orig"
  return got == tb
::routine gitMerge
  use arg a, x, y
  f = "/tmp/t46-g"random(100000, 999999)
  call put f".b", a; call put f".m", x; call put f".t", y
  out = .array~new
  address system "git merge-file -q" f".m" f".b" f".t" with output using (out) error using (out)
  r = rc
  got = oodReadFile(f".m")
  address system "rm -f" f".b" f".m" f".t"
  if r \= 0 then return .nil
  return got
::requires "OodCompare.cls"
