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

/* t49_findfiles.rex -- find and replace in a project and in folders, the
   last replace taken back, definitions and references (OodFindFiles.cls).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x; cr = "0d"x
dir = "/tmp/t49-"random(100000, 999999)
call SysMkDir dir; call SysMkDir dir"/sub"; call SysMkDir dir"/.git"
call put dir"/a.rex", "say 'Total'" || nl || "total = 1 -- the total" || nl || "/* total" || nl || "total */ x = total" || nl
call put dir"/b.cls", "::class Bill public" || cr || nl || "::method total" || cr || nl || "  return 0" || nl
call put dir"/sub/c.txt", "subtotal, total" || nl
call put dir"/.git/total.txt", "total"
call put dir"/bin.dat", "total" || "00"x

call ok "masks", oodMaskFits("*.rex", "a.rex") oodMaskFits("*.rex", "a.rexx") oodMaskFits("a?c*", "abcd") oodMaskFits("*b*d", "abcd") oodMaskFits("", "a") oodMaskFits("*", ""), "1 0 1 1 0 1"
p = oodFolderPlaces(dir)
call ok "a folder's files, .git left out", labels(p), "a.rex b.cls bin.dat sub/c.txt"
call ok "  by mask, not below", labels(oodFolderPlaces(dir, "*.rex, *.txt", .false)), "a.rex"

o = .OodSearchOptions~new; o~pattern = "total"
f = .OodFindFiles~new(p, o)
call ok "found, whatever the case; what is no text is named", f~count~makeString("L", " ") f~skipped[1][1], "9 3 bin.dat"
call ok "  where", f~hits[2]~string, "a.rex(2,1): total = 1 -- the total"
o~wholeWord = .true
call ok "whole words", .OodFindFiles~new(p, o)~hits~items, 8
call ok "not in comments", .OodFindFiles~new(p, o, .true)~hits~items, 5
o~wholeWord = .false; o~matchCase = .true
call ok "the case as written", .OodFindFiles~new(p, o)~hits~items, 8
o~matchCase = .false; o~regex = .true; o~pattern = "tot[a-z]l"
call ok "a regular expression", .OodFindFiles~new(p, o)~hits~items, 9
o~pattern = "(("
call ok "  one that is none is refused", refused(p, o), "not a regular expression ooRexx understands: (("
o~regex = .false; o~pattern = "total"
call ok "it stops when told to", .OodFindFiles~new(p, o, .false, .Stopper~new)~stopped, 1
call ok "  and at the most", .OodFindFiles~new(p, o, .false, .nil, 3)~hits~items, 3

-- replace
o~replacement = "sum"; o~wholeWord = .true
f = .OodFindFiles~new(p, o)
only = .array~new
do h over f~hits; if h~place~label == "b.cls" then only~append(h); end
r = f~replace(only)
call ok "one place's hits replaced, the others kept as hits", r[1] r[2] r[3]~items f~hits~items, "1 1 0 7"
call ok "  every line end as it was", oodReadFile(dir"/b.cls") == "::class Bill public" || cr || nl || "::method sum" || cr || nl || "  return 0" || nl, 1
call put dir"/a.rex", "something else entirely"
r = f~replace
call ok "a file changed since is left alone, and named", r[1] r[2] r[3][1], "1 1 a.rex: it has changed since it was searched"
call ok "  the other is done", oodReadFile(dir"/sub/c.txt"), "subtotal, sum" || nl
u = f~undoReplace
call ok "taken back", u[1] oodReadFile(dir"/sub/c.txt"), "1 subtotal, total" || nl
call ok "  once only", f~canUndo, 0

-- a project
d = .OodDesign~new("Till")
b = d~addControl("PUSHBUTTON", 10, 10)
d~setEventCode(b, "CLICKED", "self~addUp(5)" || nl || "say 'addUp done' -- addUp")
d~setMethod("addUp", "use arg n" || nl || "return n + .Bill~new~total")
prj = .OodProject~new("Shop")
fm = prj~addForm(d)
doc = prj~addDoc("Notes"); doc~setText("addUp adds up.")
pp = oodProjectPlaces(prj)
call ok "a project's places: the event, the method, the document", pp~items, 3
o = .OodSearchOptions~new; o~pattern = "addUp"; o~replacement = "sumUp"; o~matchCase = .true
f = .OodFindFiles~new(pp, o)
call ok "  found in code and in the document", f~count~makeString("L", " "), "4 2"
r = f~replace
call ok "  replaced in the design", d~getEventCode(b, "CLICKED")~makeArray(nl)[1] "/" doc~text, "self~sumUp(5) / sumUp adds up."
call ok "  the form and the document have changed", fm~dirty doc~dirty, "1 1"
u = f~undoReplace
call ok "  and back", d~getEventCode(b, "CLICKED")~makeArray(nl)[1] "/" doc~text, "self~addUp(5) / addUp adds up."

-- symbols
all = pp~copy~~appendAll(oodFolderPlaces(dir, "*.cls"))
x = .OodSymbolIndex~new(all)
s = x~definitions("addup")
call ok "defined: the form's method, by any case", s~items s[1]~string, "1 method addUp of Till"
h = x~references("addUp")
call ok "used: defined, sent, in a string; not in a comment", whats(h), "SENT, IN A STRING, DEFINED"
s = x~definitions("Bill", "CLASS")
call ok "a class in a file, with where", s~items s[1]~hit~string, "1 b.cls(1,9): ::class Bill public"
call ok "  used in the form", whats(x~references("Bill")), "CLASS, DEFINED"
call ok "  no method of that name", x~definitions("Bill", "METHOD")~items, 0
call put dir"/lib.cls", "/* ::class Hidden */" || nl || "::routine helper public" || nl || "  signal done" || nl || "done:" || nl || "  return" || nl -
  || "::resource text" || nl || "::class NotOne" || nl || "helper" || nl || "::END" || nl || "::class Real" || nl || "::constant size 3" || nl || "::attribute size2 get" || nl
x = .OodSymbolIndex~new(oodFolderPlaces(dir, "lib.cls"))
t = ""
do s over x~symbols; t = t s~string","; end
call ok "every kind; not what a comment or a resource holds", t~strip~strip("T", ","), "routine helper, label done, resource text, class Real, constant size of Real, attribute size2 of Real"
call ok "  nor uses there", whats(x~references("helper")), "DEFINED"
call ok "the word at a caret says what is asked for", asks("x = self~total(1)", 12) asks("a = .Bill~new", 8) asks("call helper 1", 7) asks("say total", 5) asks("a = f(1)", 5), "total/METHOD Bill/CLASS helper/ROUTINE total/ f/ROUTINE"
call put dir"/main.rex", "::requires 'lib'" || nl || "::requires 'rxmath' LIBRARY" || nl
call ok "what a program requires", labels(oodLibraryPlaces(.array~of(oodReadFile(dir"/main.rex")), dir)), "lib.cls"

do f over .array~of("/a.rex", "/b.cls", "/bin.dat", "/lib.cls", "/main.rex", "/sub/c.txt", "/.git/total.txt"); call SysFileDelete dir || f; end
do f over .array~of("/sub", "/.git", ""); call SysRmDir dir || f; end
say "t49_findfiles:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0

::class Stopper
::method findProgress
  use arg n
  return n < 2
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got  [" || got~string~changeStr("0a"x, "|") || "]"; say "       want [" || want~string~changeStr("0a"x, "|") || "]"
::routine put
  use arg f, text
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(text); s~close
::routine labels
  use arg places
  t = ""
  do p over places; t = t p~label; end
  return t~strip
::routine whats
  use arg hits
  t = .array~new
  do h over hits; t~append(h~what); end
  return t~makeString("L", ", ")
::routine asks
  use arg line, col
  a = .OodSymbolIndex~at(line, col)
  if a == .nil then return "nothing"
  return a[1]"/"a[2]
::routine refused
  use arg p, o
  signal on syntax name was
  f = .OodFindFiles~new(p, o)
  return "taken"
was:
  return condition("O")~additional[1]
::requires "OodFindFiles.cls"
::requires "OodProject.cls"
::requires "OodDesigner.cls"
