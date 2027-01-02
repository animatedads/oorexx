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

/* t67_foldermerge.rex -- (v0.107) three folders (OodFolderMerge.cls): every way a file can have
   gone on both sides, what is merged, what is asked, the result written.   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.local~t.n = 0; .local~t.bad = 0
d = "t67-"time("S")"-"random(1000, 9999); sep = "/"
--             name          base      mine      theirs    state     result ("-": no file)
cases = .array~of("same      one|two   one|two   one|two   SAME      one|two", -
  "mine      one|two   one|2     one|two   MINE      one|2", -
  "theirs    one|two   one|two   1|two     THEIRS    1|two", -
  "both      one|two|x|y|z 1|two|x|y|z one|two|x|y|Z MERGED 1|two|x|y|Z", -
  "alike     one       two       two       SAME      two", -
  "clash     one       two       three     CONFLICT  ?", -
  "minenew   -         new       -         MINE      new", -
  "sub/theirsnew -     -         new       THEIRS    new", -
  "newalike  -         new       new       SAME      new", -
  "newclash  -         new       other     CONFLICT  ?", -
  "minegone  one       -         one       MINE      -", -
  "theirsgone one      one       -         THEIRS    -", -
  "bothgone  one       -         -         SAME      -", -
  "gonechanged one     -         two       CONFLICT  ?", -
  "changedgone one     two       -         CONFLICT  ?")
do c over cases
  parse var c n b m t .
  call put d"/base/"n, b; call put d"/mine/"n, m; call put d"/theirs/"n, t
end
call put d"/mine/.git/x", "no"
m = .OodFolderMerge~new(d"/base", d"/mine", d"/theirs/")
e = .directory~new; do x over m~entries; e[x~name] = x; end
call ok "every file, none of .git", m~entries~items, cases~items
do c over cases; parse var c n . . . st .; call ok n, e[n]~state, st; end
call ok "to decide", m~undecided~items m~count("MERGED"), "4 1"
call ok "git's marks", m~marked(e["clash"])~countStr("<<<<<<<") m~marked(e["clash"])~countStr("three"), "1 1"
call ok "  none for a file that one side deleted", m~marked(e["gonechanged"]), ""
call ok "not written while something is open", m~write(d"/out")[1], .OodUi~text("fm.undecided", 4)
call ok "not into base", m~refuses(d"/base") \== "" & m~refuses(d"/theirs/deep") \== "", 1
call put d"/full/x", "y"; call ok "not where something is", m~refuses(d"/full") \== "", 1
e["clash"]~take = "THEIRS"; e["newclash"]~take = "TEXT"; e["newclash"]~text = "put together" || "0a"x
e["gonechanged"]~take = "MINE"; e["changedgone"]~take = "MINE"
r = m~write(d"/out")
call ok "written", "["r[1]"]" r[2] r[3]~items r[4]~items, "[] 11 0 0"
want = .directory~new
do c over cases; parse var c n . . . . w .; want[n] = w; end
want["clash"] = "three"; want["newclash"] = "put together"; want["gonechanged"] = "-"; want["changedgone"] = "two"
wrong = ""
do n over want
  f = d"/out/"n; is = "-"; if SysFileExists(f) then is = oodReadFile(f)~strip("T", "0a"x)~changeStr("0a"x, "|")
  if is \== want[n] then wrong = wrong n":" is
end
call ok "  each as it should be", wrong, ""
call ok "mine is as it was", oodReadFile(d"/mine/clash")~strip("T", "0a"x), "two"
r = m~write(d"/mine")
call ok "into mine itself: only what is new to it", r[2] r[3]~makeString("L", " "), "5 theirsgone"
call ok "  nothing is deleted", SysFileExists(d"/mine/theirsgone"), 1
call ok "  but what theirs changed is there", oodReadFile(d"/mine/theirs")~strip("T", "0a"x), "1|two"~changeStr("|", "0a"x)
-- line ends, bytes
call raw d"/b2/a.txt", "one" || "0d0a"x || "two" || "0d0a"x || "three" || "0d0a"x; call raw d"/m2/a.txt", "1" || "0d0a"x || "two" || "0d0a"x || "three" || "0d0a"x
call raw d"/t2/a.txt", "one" || "0d0a"x || "two" || "0d0a"x || "3" || "0d0a"x
call raw d"/b2/z.bin", "0001"x; call raw d"/m2/z.bin", "0002"x; call raw d"/t2/z.bin", "0003"x
m = .OodFolderMerge~new(d"/b2", d"/m2", d"/t2")
call ok "bytes are asked about", m~entries[2]~state m~entries[2]~binary, "CONFLICT 1"
r = m~write(d"/o2", .true)
call ok "CR LF stays", oodReadFile(d"/o2/a.txt")~c2x, ("1" || "0d0a"x || "two" || "0d0a"x || "3" || "0d0a"x)~c2x
call ok "with marks: bytes are mine's", oodReadFile(d"/o2/z.bin")~c2x, "0002"
call clean d
say "t67_foldermerge:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0
::routine put
  use strict arg name, text
  if text == "-" then return
  call raw name, text~changeStr("|", "0a"x) || "0a"x
::routine raw
  use strict arg name, text
  .File~new(filespec("location", name))~makeDirs
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text); s~close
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
::requires "OodFolderMerge.cls"
