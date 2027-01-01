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

/* t51_source.rex -- a text read as code: what is layout and what is not, in
   each language; the comparison, the folders, the merge and the search made
   with it.  tests/relay.rex writes every program of the designer anew in a random
   layout, to run the other tests on; here one of them is compared.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0; .local~nl = "0a"x

/* ---- Rexx: the same ---- */
call same "rexx", "if a > b then say 'x'", "IF a>b" || .nl || "  THEN" || .nl || '     SAY "x"', "THEN on its own line, case, quotes"
call same "rexx", "x = f(a, b)", "x = f(a,," || .nl || "      b)", "a clause that goes on after a comma"
call same "rexx", "x = a b", "x = a -" || .nl || " b", "after a -: a blank"
call same "rexx", "a = 1; b = 2", "a = 1" || .nl || .nl || "b = 2", "a ; and a line end"
call same "rexx", "say 'it''s'", 'say "it''s"', "a quote in a string"
call same "rexx", "if a \= b then nop", "if a <> b then nop", "\= and <>"
call same "rexx", "x = '0A 0d'x", 'x = "0a 0D"X', "hex: the case of the digits"
call same "rexx", "x = a /* one */ b", "x = a   b", "a comment is no token", .true
call same "rexx", "/* one two */ x = 1", "-- one" || .nl || "/* two" || .nl || " */" || .nl || "x = 1", "a comment's words, however it is written"
call same "rexx", "x = e+1", "x = e + 1", "e+1 is no number"
call same "rexx", "lab: x = 1", "lab:" || .nl || "x = 1", "after a label"
call same "rexx", "x = 1 /* why", "x = 1 /* why", "a comment that never ends"
/* ---- Rexx: not the same ---- */
call other "rexx", "x = a b", "x = a || b", "a blank is an operator"
call other "rexx", "x = a (b)", "x = a(b)", "a call and a blank"
call other "rexx", "x = a 'b'", "x = a'b'", "a string that touches"
call other "rexx", "x = 'a'", "x = 'A'", "a string's case"
call other "rexx", "x = 'a  b'", "x = 'a b'", "blanks in a string"
call other "rexx", "say a" || .nl || "b = 1", "say a b = 1", "a line end that ends a clause"
call other "rexx", "x = 1 -- one", "x = 1 -- two", "a comment"
call other "rexx", "x = '41'x", "x = '41' x", "hex, or a string and x"
call other "rexx", "x = 1e+5", "x = 1e + 5", "a number, or a sum"
call other "rexx", "::resource a" || .nl || "x  y" || .nl || "::END", "::resource a" || .nl || "x y" || .nl || "::END", "a resource's lines"
/* ---- other languages ---- */
call same "c", "if (a>b) {x=1;}", "if ( a > b )" || .nl || "{" || .nl || "    x = 1;  // " || .nl || "}", "c: braces on lines of their own"
call other "c", "x = a+ +b;", "x = a++b;", "c: + + and ++"
call other "c", "#define A 1" || .nl || "int b;", "#define A 1 int b;", "c: a # line ends"
call other "c", 'x = "a  b";', 'x = "a b";', "c: blanks in a string"
call same "c", 'f("one two three");', 'f("one "' || .nl || '  "two three");', "c: a long string in pieces"
call other "c", 'f("one two");', 'f("one" "two");', "c: pieces that miss the blank"
call same "c", 'f("a:#b\nc");', 'f("a:#"' || .nl || '"b\n" "c");', "c: cut anywhere but in a word"
call other "c", 'f("\1" "2");', 'f("\12");', "c: octal 1 and 2, or 12"
call same "c", "int a[] = {1, 2};", "int a[] = {" || .nl || "  1," || .nl || "  2," || .nl || "};", "c: a comma before the }"
call same "c", "if (a && b) c;", "if (a" || .nl || "    && b)" || .nl || "  c;", "c: an operator at a line's start or end"
call other "c", "int Ab;", "int ab;", "c: case counts"
call same "javascript", "f('a', {b: 1})", 'f("a",' || .nl || '  { b : 1 })', "javascript: quotes, lines"
call other "javascript", "return" || .nl || "a", "return a", "javascript: a line end after return"
call other "javascript", "x = /a  b/", "x = /a b/", "javascript: a regular expression"
call same "javascript", "x = {a: 1}; if (y) { z() }", "x = {" || .nl || "  a: 1," || .nl || "};" || .nl || "if (y) {" || .nl || "  z();" || .nl || "}", "javascript: a last comma, a last ;"
call same "javascript", "x = `a ${b}  c ${ {d:1}.d }`", "x = `a ${ b }  c ${" || .nl || " { d: 1 }.d" || .nl || "}`", "javascript: a template's holes are code"
call other "javascript", "x = `a ${b} c`", "x = `a  ${b} c`", "javascript: a template's text is not"
call other "javascript", "x = `a" || .nl || .nl || "${b}`; y = 1", "x = `a" || .nl || "${b}`; y = 1", "javascript: an empty line in a template"
call same "python", "print(f'a {b+1:>{c}} {d!r}')", "print(f'a { b + 1 :>{ c }} {d !r}')", "python: what stands in an f-string's { } is code"
call other "python", "print(f'a {b}')", "print(f'a  {b}')", "python: an f-string's text is not"
call other "python", "print(f'{{b }}')", "print(f'{{b}}')", "python: {{ is a {"
call other "javascript", "x = [a,,]", "x = [a,]", "javascript: a hole in an array"
call same "java", "public int f(){return 1;}", "public int f()" || .nl || "{" || .nl || "return 1;" || .nl || "}", "java"
call same "css", "a{b:c}", "a {" || .nl || "  b: c;" || .nl || "}", "css: the last ;"
call same "css", "a,.b>.c{t:x .5s}", "a," || .nl || ".b > .c {" || .nl || "  t: x 0.5s;" || .nl || "}", "css: .5 is 0.5, a list of selectors"
call same "css", "a.b{color:red}", "a.b" || .nl || "{" || .nl || "color:red" || .nl || "}", "css"
call other "css", "a .b{x:1}", "a.b{x:1}", "css: a blank between selectors"
call same "sql", "select a, b from T where x = 'q'", "SELECT a," || .nl || "       b" || .nl || "FROM t" || .nl || "WHERE x='q'", "sql: case and lines"
call other "sql", "select 'a'", "select 'A'", "sql: a string's case"
call same "json", '{"a":[1,2]}', '{' || .nl || '  "a": [ 1, 2 ]' || .nl || '}', "json"
call same "python", "def f(a):" || .nl || "  return a", "def f( a ):" || .nl || .nl || "        return a", "python: how wide a step is"
call other "python", "if a:" || .nl || "  b()" || .nl || "  c()", "if a:" || .nl || "  b()" || .nl || "c()", "python: how deep a line is"
call same "python", "x = f(a, b)" || .nl || "y = [1]" || .nl || "z = (1, 2)", "x = f(" || .nl || "    a," || .nl || "    b," || .nl || ")" || .nl || "y = [1,]" || .nl || "z = (1, 2,)", "python: a last comma"
call other "python", "x = (a,)", "x = (a)", "python: a tuple of one"
call other "python", "x[1,]", "x[1]", "python: an index that is a tuple"
call same "python", "r = '\s+'", 'r = "\s+"', "python: quotes round a backslash"
call same "python", "f(a, b)", "f(a," || .nl || "  b)", "python: in brackets"
call same "xml", "<a b='1'><c>x y</c></a>", '<a' || .nl || '  b="1">' || .nl || '  <c>' || .nl || '    x' || .nl || ' y</c>' || .nl || '</a>', "xml: indented"
call other "xml", "<a b='1'/>", "<a b='2'/>", "xml: a value"
call same "text", "One two three. Four.", "One two" || .nl || "three." || .nl || "Four.", "text: other line breaks"
call other "text", "One." || .nl || .nl || "Two.", "One." || .nl || "Two.", "text: a paragraph"
/* ---- cards ---- */
card1 = "000100 IDENTIFICATION DIVISION.                                         SHOP0001"
card2 = "000200 PROGRAM-ID. SHOP.                                                SHOP0002"
card3 = "000300*A REMARK                                                         SHOP0003"
card4 = "000400     MOVE 1 TO A, B.                                              SHOP0004"
deck = .array~of(card1, card2, card3, card4)~makeString("L", .nl)
again = .array~of("       Identification Division.", "       Program-Id.", "           Shop.", "      * a remark", "           Move 1", "              to A B.")~makeString("L", .nl)
call same "cobol", deck, again, "cobol: a deck, its numbers and its columns", .true
call other "cobol", deck, again~changeStr("Move 1", "Move 2"), "cobol: another number to move"
call same "jcl", "//A    JOB 1,CLASS=A" || .nl || "//S1   EXEC PGM=X,PARM='A B'  RUN", "//A JOB 1," || .nl || "//      CLASS=A" || .nl || "//S1 EXEC PGM=X,PARM='A B'  RUN", "jcl: continued cards"
call other "jcl", "//S EXEC PGM=X" || .nl || " data  1", "//S EXEC PGM=X" || .nl || " data 1", "jcl: data"

/* ---- which reader ---- */
do e over .array~of("a.rex rexx", "x/b.CLS rexx", "c.hpp c", "d.ts javascript", "e.cbl cobol", "f.jcl jcl", "g.py python", "h.svg xml", "i.md text", "noname text")
  call ok "reader for" e~word(1), oodSourceKind(e~word(1)), e~word(2)
end
call ok "a program without a type", oodSourceKind("tool", "#!/usr/bin/rexx"), "rexx"
call ok "a job without a type", oodSourceKind("RUN", "//RUN JOB 1"), "jcl"

/* ---- the comparison ---- */
a = .array~of("/* add */", "::method total", "  use arg a, b", "  if a > b then do", "    s = a + b", "    say 'sum' s", "  end", "  else s = max(a, b, 1)", "  return s")
b = .array~of("/*******", " * add", " *******/", "", "::METHOD total", "    USE ARG a,b", "    IF a>b", "      THEN DO;", "        s=a+b;", '        SAY "sum" s;', "      END;", -
              "      ELSE", "        s = max(a,,", "                b, 2)", "    RETURN s")
ta = a~makeString("L", .nl); tb = b~makeString("L", .nl)
o = .OodCompareOptions~new; o~asCode = .true; o~codeKind = "rexx"
c = .OodCompare~new(ta, tb, o)
call ok "two layouts, one change: one difference", c~differences~items, 1
d = c~differences[1]
call ok "  it is the clause with the change", d~l1 d~ln d~r1 d~rn, "8 1 12 3"
call ok "  the part on the left", partText(a[8], c~codeParts(1, 8)), "1"
call ok "  the part on the right", partText(b[14], c~codeParts(2, 14)), "2"
call ok "  the line with ELSE has none", c~codeParts(2, 12)~items c~onlyHere(2, 12), "0 0"
call ok "  every line is in a row once", rowsWhole(c), "1 1"
call ok "  the statement on three lines stands against its own", rowOf(c, 7), "4 7"
call ok "without: nearly all of it", .OodCompare~new(ta, tb)~summary~section(2)~makeString("L", " ") \== "0 0 0", 1
o2 = o~copy; o2~ignoreComments = .true
call ok "a comment more", .OodCompare~new("x = 1", "x = 1 -- new", o)~same .OodCompare~new("x = 1", "x = 1 -- new", o2)~same, "0 1"
o3 = o~copy; o3~ignoreContaining = .array~of("Date:")
call ok "with a line left out", .OodCompare~new("x=1" || .nl || "/* Date: 1 */", "x = 1" || .nl || "/* Date: 2 */", o3)~same, 1
o4 = o~copy; o4~codeKind = "sheep"
call ok "a reader there is not", o4~check~left(5), "code:"
page = c~report("a", "b")
call ok "the report says how it read", page~contains("Compared as rexx") page~contains("<mark>2</mark>"), "1 1"
call ok "a patch is made of the texts as they are", c~patch("a", "b") == .OodCompare~new(ta, tb)~patch("a", "b"), 1

/* a program laid out anew, and one token of it changed: found, and only there */
src = oodReadFile(srcFolder() || "OodFindFiles.cls")
new = oodRelay(src, 7)
call ok "a program laid out anew is the same code", .OodCompare~new(src, new, o2)~same, 1
s = oodSourceOf("rexx", new)
call random 1, 2, 77
good = 0; tried = 0
do 12
  do until s~key[i]~left(1) == "W" & s~key[i]~length > 3 & \s~key[i]~dataType("W") & wordPos(s~key[i], "WTHEN WELSE WOTHERWISE") = 0; i = random(1, s~key~items); end
  l = s~lines~copy; n = s~line[i]
  l[n] = l[n]~left(s~col[i] - 1) || "zebra" || l[n]~substr(s~col[i] + s~len[i])
  c = .OodCompare~new(src, l~makeString("L", .nl), o2)
  tried += 1
  if c~differences~items = 1 then do
    d = c~differences[1]
    if n >= d~r1 & n < d~r1 + d~rn & partText(l[n], c~codeParts(2, n)) == "zebra" then good += 1
  end
end
call ok "one name changed in it: one difference, that name marked", good, tried

/* ---- the merge: one laid it out anew, the other changed it ---- */
base = "a = 1" || .nl || "say a b" || .nl || "c = 3"
mine = "A=1" || .nl || "SAY a  b" || .nl || "C=3"
theirs = "a = 1" || .nl || "say a c" || .nl || "c = 3"
call ok "merge line by line: a conflict", .OodMerge3~new(base, mine, theirs)~conflicts~items, 1
m = .OodMerge3~new(base, mine, theirs, o)
call ok "merge as code: none", m~conflicts~items, 0
call ok "  and the change is in it", m~text~contains("say a c"), 1
call ok "both changed it: still a conflict", .OodMerge3~new(base, mine~changeStr("a  b", "a  d"), theirs, o)~conflicts~items, 1

/* ---- folders ---- */
t = .File~new(.File~temporaryPath~string || "/t51" || random(1, 99999))~absolutePath
do f over .array~of("/l", "/r"); .File~new(t || f)~makeDirs; end
call put t"/l/a.rex", "x = 1"; call put t"/r/a.rex", "X=1"
call put t"/l/b.rex", "x = 1"; call put t"/r/b.rex", "x = 2"
call put t"/l/c.txt", "one two"; call put t"/r/c.txt", "one" || .nl || "two"
call put t"/l/d.rex", "x = 1"; call put t"/r/d.rex", "x = 1"
o5 = .OodCompareOptions~new; o5~asCode = .true
x = ""
do e over .OodFolderCompare~new(t"/l", t"/r", o5)~entries; x = x e[1]":"e[2]; end
call ok "folders: each file by its own reader", x~strip, "a.rex:LAYOUT b.rex:DIFFERENT c.txt:LAYOUT d.rex:SAME"

/* ---- finding as code ---- */
text = "x = x + 1" || .nl || "y = max( a ,," || .nl || "   b )" || .nl || "say 'max(a, b)' -- max(a, b)" || .nl || "z = max(f(1, 2), 'q')"
call ok "x=x+1", found(text, "x=x+1"), "[x = x + 1]"
call ok "over two lines", found(text, "max(a,b)"), "[max( a ,," || .nl || "   b )]"
call ok "a piece: $1", found(text, "max($1, $2)"), "[max( a ,," || .nl || "   b )] [max(f(1, 2), 'q')]"
call ok "the same piece twice", found("a = a; b = c; d = d", "say=$1") found("p(a, a); p(a, b)", "p($1, $1)"), "[none] [p(a, a)]"
call ok "a statement's rest", found("say a b; say c", "say $1"), "[say a b] [say c]"
call ok "a call is not a blank", found("x = max (a)", "max(a)"), "[none]"
q = .OodSearchOptions~new("max($1, $2)", "min($2, $1)"); q~asCode = .true
h = .OodRexxSearch~new
ms = h~findAll(text, q)
call ok "replaced with the pieces", h~replacementFor(ms[2], q), "min('q', f(1, 2))"
q~pattern = "$1 + 1"; call ok "it cannot begin with a piece", h~check(q) \== "", 1
q~pattern = "x=x+1"
call ok "backwards", h~find("x=x+1; x = x + 1", q, 17, .true)~start, 8
ed = .OodEditor~new; ed~lang = .OodRexxLanguage~new; ed~setText("a = f(1,2)" || .nl || "b = f( 3, 4 )")
ed~search~asCode = .true; ed~search~pattern = "f($1,$2)"; ed~search~replacement = "g($2, $1)"
call ok "the editor: replace all, one undo", ed~replaceAll ed~text, "2 a = g(2, 1)" || .nl || "b = g(4, 3)"
ed~undoStep
call ok "  taken back", ed~text, "a = f(1,2)" || .nl || "b = f( 3, 4 )"

/* where to look */
call put t"/l/w.rex", "say 'cat' -- cat" || .nl || "cat = 1 /* the" || .nl || "cat */" || "0d0a"x || "f( cat )"
places = oodFolderPlaces(t"/l", "w.rex", .false)
q = .OodSearchOptions~new("cat")
do e over .array~of("ALL 5", "CODE 3", "NAMES 2", "STRINGS 1", "COMMENTS 2")
  f = .OodFindFiles~new(places, q, e~word(1))
  call ok "look in" e~word(1), f~hits~items, e~word(2)
end
q = .OodSearchOptions~new("f(cat)", "g(cat)"); q~asCode = .true
f = .OodFindFiles~new(places, q)
call ok "as code in files: where", f~hits~items f~hits[1]~line f~hits[1]~column f~hits[1]~length, "1 4 1 8"
call ok "  replaced", f~replace[1] places[1]~text~right(6), "1 g(cat)"
q = .OodSearchOptions~new("the cat", "x"); q~asCode = .true
call put t"/l/c.txt", "see the" || "0d0a"x || "cat run"
f = .OodFindFiles~new(oodFolderPlaces(t"/l", "c.txt", .false), q)
call ok "in a text over two lines, with CR LF", f~hits~items f~hits[1]~line f~hits[1]~start f~hits[1]~length, "1 1 5 8"
f~replace; call ok "  replaced", oodReadFile(t"/l/c.txt"), "see x run"
do f over .array~of("/l/a.rex", "/r/a.rex", "/l/b.rex", "/r/b.rex", "/l/c.txt", "/r/c.txt", "/l/d.rex", "/r/d.rex", "/l/w.rex"); call SysFileDelete t || f; end
do f over .array~of("/l", "/r", ""); call SysRmDir t || f; end
say "t51_source:" .t.n - .t.bad "of" .t.n "checks passed"
exit .t.bad > 0

::routine tokensOf
  use strict arg kind, t, bare
  s = oodSourceOf(kind, t)
  k = s~key~copy
  if k~items > 0 then if k[k~items] == ";" & s~len[k~items] = 0 then k~delete(k~items)
  r = k~makeString("L", " | ")
  if \bare then r = r "##" s~note~key~makeString("L", " ")
  return r
::routine same
  use strict arg kind, a, b, what, bare = .false
  call ok "same:" what, tokensOf(kind, b, bare), tokensOf(kind, a, bare)
::routine other
  use strict arg kind, a, b, what
  call ok "not the same:" what, tokensOf(kind, a, .false) \== tokensOf(kind, b, .false), 1
::routine partText
  use strict arg line, parts
  t = ""
  do p over parts; t = t line~substr(p[1], p[2]); end
  return t~strip
::routine rowsWhole
  use strict arg c
  l = 0; r = 0; ok = .true
  do w over c~rows
    if w[1] > 0 then do; if w[1] \= l + 1 then ok = .false; l = w[1]; end
    if w[2] > 0 then do; if w[2] \= r + 1 then ok = .false; r = w[2]; end
  end
  return ok (l = c~left~items & r = c~right~items)
::routine rowOf
  use strict arg c, right
  l = 0
  do w over c~rows; if w[1] > 0 then l = w[1]; if w[2] = right then return l right; end
  return "none"
::routine found
  use strict arg text, pattern
  q = .OodSearchOptions~new(pattern); q~asCode = .true
  out = ""
  do m over .OodRexxSearch~new~findAll(text, q); out = out "["m~text"]"; end
  if out == "" then return "[none]"
  return out~strip
::routine put
  use strict arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
::routine srcFolder
  return filespec("location", .context~package~name)"../src/"
::routine ok
  use strict arg what, got, want
  .local~t.n += 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad += 1
  say "  FAIL" what; say "       got: " got; say "       want:" want

::requires "OodFindFiles.cls"
::requires "OodRichEdit.cls"
::requires "OodRelay.cls"
::requires "OodTestStandIns.cls"
