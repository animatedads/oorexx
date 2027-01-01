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

/* t57_parts.rex -- (v0.101) two texts compared by what is in them
   (OodCompareParts.cls): the parts of each language, and what became of them.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
nl = "0a"x
call parts "java", "// c|class A extends B {| int x = 1;| /* says f */| public int f(int a) { if (a) { return a; } return 0; }| interface I { void g(); }| @X(1) void h() {}|}", -
  "class A 1-3, method A.f 4-5, class A.I 6-6, method A.h 7-8"
call parts "c", "#include <a.h>|namespace q {|int Shop::add(int a) {| while(1){}|}|Shop::~Shop() {}|}|struct P { int x; };|static int t[] = { 1, 2 };|#define F(x) \|  if (x) {|void z(void)|{|}", -
  "start (start) 1-2, function Shop::add 3-5, function Shop::~Shop 6-7, class P 8-11, function z 12-14"
call parts "javascript", "import x from 'y';|export const f = (a) => { return a; };|async function g() {}|class C {|  constructor(a) { this.a = a; }|  get b() { return 1; }|}|if (x) { y(); }", -
  "start (start) 1-1, function f 2-2, function g 3-3, class C 4-4, method C.constructor 5-5, method C.b 6-8"
call parts "python", "import os|@deco|def f(a):|  def inner(): pass|  return 1|class X(Y):|  # g|  def g(self): pass|  async def h(self):|    pass", -
  "start (start) 1-1, function f 2-5, class X 6-6, method X.g 7-8, method X.h 9-10"
call parts "cobol", "       IDENTIFICATION DIVISION.|       PROGRAM-ID. X.|       WORKING-STORAGE SECTION.|       01 A PIC X.|       PROCEDURE DIVISION.|       MAIN-PARA.|           GOBACK.|       B-PARA.|           EXIT.", -
  "division IDENTIFICATION DIVISION 1-2, section WORKING-STORAGE 3-4, division PROCEDURE DIVISION 5-5, paragraph MAIN-PARA 6-7, paragraph B-PARA 8-9"
call parts "jcl", "//J1 JOB (1),'X'|//* first|//S1 EXEC PGM=A|//DD DD *|data|/*|//S2 EXEC PGM=B", "job J1 1-1, step S1 2-6, step S2 7-7"
call parts "sql", "-- x|create table if not exists a.t (a int);|insert into t values(1);|CREATE OR REPLACE PROCEDURE p AS BEGIN select 1; END;", "table A.T 1-3, procedure P 4-4"
call parts "text", "intro|# Head|text|```|# no|```|## Two|more", "start (start) 1-1, heading Head 2-6, heading Two 7-8"
call parts "rexx", "say '::method no'|/* a|::method no */|-- the class|::class 'My Thing' public|::attribute x get|::attribute x set|::method init class|::method init|  return|::routine r|  return 1", -
  "start (start) 1-1, class My Thing 2-5, attribute My Thing.x get 6-6, attribute My Thing.x set 7-7, method My Thing.init class 8-8, method My Thing.init 9-10, routine r 11-12"
call ok "nothing known: no parts but the start", names("json", '{"a": 1}'), "start (start) 1-1"

/* what became of them */
a = "::class Shop|::method add|  expose items|  use strict arg item, price|  items~append(.array~of(item, price))|  return items~items|::method total|  expose items|  sum = 0|  do i over items|    sum = sum + i[2]|  end|  return sum|::method old|  return 1|::routine help|  say 'help'"
call told "the same", a, a, ""
call told "laid out anew", a, a~changeStr("  sum = 0", "    SUM=0")~changeStr("'help'", '"help"'), ""
call told "a comment", a, a~changeStr("::method total", "-- all of it|::method total"), "COMMENT Shop.total"
call told "changed, one gone, one new", a, a~changeStr("sum + i[2]", "sum + i[2] * 2")~changeStr("::method old|  return 1|", "")"|::routine new|  say 2", "CHANGED Shop.total, LEFT Shop.old, RIGHT new"
call told "renamed", a, a~changeStr("method total", "method sumOfAll"), "RENAMED Shop.total -> Shop.sumOfAll"
call told "  a short one is not taken for another", a, a~changeStr("method old", "method young"), "RIGHT Shop.young, LEFT Shop.old"
i = a~pos("::method add"); j = a~pos("::method total"); k = a~pos("::method old")
call told "moved", a, a~left(i - 1) || a~substr(j, k - j) || a~substr(i, j - i) || a~substr(k), "SAME* Shop.total"
call told "  moved and changed", a, a~left(i - 1) || a~substr(j, k - j)~changeStr("sum = 0", "sum = 1") || a~substr(i, j - i) || a~substr(k), "CHANGED* Shop.total"

/* this package's own files: every line in one part, in order; the parts put in
   another order are moved and nothing else; written anew by OodRelay, no difference */
noComments = .OodCompareOptions~new; noComments~ignoreComments = .true
bad = 0; files = 0; parts = 0; lost = 0; anew = 0
call SysFileTree .File~new(filespec("location", .context~package~name) || "../src")~absolutePath || "/*.cls", "f.", "FO"
do n = 1 to f.0
  if \f.n~contains("OodEdit") & \f.n~contains("OodCompare") then iterate
  t = oodTextLines(oodReadFile(f.n))~makeString("L", nl)
  p = oodPartsOf("rexx", t); files += 1; parts += p~items
  next = 1
  do x over p; if x~from \= next then bad += 1; next = x~to + 1; end
  if next \= oodTextLines(t)~items + 1 then bad += 1
  if p~items < 4 then iterate
  r = ""; do x over p; r = r || oodRelay(x~text, n)~strip("T", nl) || nl; end
  c = .OodPartsCompare~new(t, r, noComments, "rexx")
  if \c~same then anew += 1
  order = .array~new                      -- classes and routines turned about, whole
  do x over p
    if x~kind == "class" | x~kind == "routine" | order~items = 0 then order~append("")
    order[order~items] = order[order~items] || x~text || nl
  end
  u = order[1]; do i = order~items to 2 by -1; u = u || order[i]; end
  c = .OodPartsCompare~new(t, u, .OodCompareOptions~new, "rexx")
  if c~count("LEFT") + c~count("RIGHT") + c~count("CHANGED") + c~count("RENAMED") \= 0 then lost += 1
end
call ok files "files," parts "parts: every line in one part", bad, 0
call ok "  another order: moved, and nothing else", lost, 0
call ok "  each part written anew in a random layout: no difference", anew, 0
say "t57_parts:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0
::routine parts
  use strict arg kind, text, want
  call ok kind, names(kind, text~changeStr("|", "0a"x)), want
::routine names
  use strict arg kind, text
  s = ""; do p over oodPartsOf(kind, text); s = s || ", " || p~string; end
  return s~substr(3)
::routine told
  use strict arg what, a, b, want
  c = .OodPartsCompare~new(a~changeStr("|", "0a"x), b~changeStr("|", "0a"x), .OodCompareOptions~new, "rexx")
  s = ""
  do e over c~entries; if e~differs then s = s || ", " || e~state || "*"~copies(e~moved) e~name; end
  call ok what, s~substr(3), want
  if want == "" then call ok "  no difference", c~same, 1
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodCompareParts.cls"
::requires "OodRelay.cls"
