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

/* t60_names.rex -- (v0.103) the names of other languages than Rexx (OodNames*.cls,
   OodNameIndex.cls): what a name at a caret is, what uses it, what renaming it gives.
   That renamed programs still run: t61_namesrun.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
.OodUi~use("")
nl = "0a"x

/* JavaScript */
js = place("shop.js", "import { rate } from './tax.js';|export class Shop {|  #n = 1;|  constructor(items) { this.items = items; }|" || -
  "  get total() { return this.items.length * rate; }|  twice() { const total = this.total; return { total, x: `${total} ${this.total}` }; }|}|" || -
  "function total(a, { b = a, c: d }) { return [a, b, d].map(a => a + 1); }|const s = new Shop([]);|say(s.total, total(1, {}), other.total, 'total');")
tax = place("tax.js", "export const rate = 2;|export function more(x) { return x * rate; }")
p = .array~of(js, tax)
call ok "a method: this, an object of its class; what cannot be known is listed, and a bare name is another thing", why(p, js, "total", 1), -
  "shop.js 5 DEFINITION y; shop.js 6 SELF2 y; shop.js 6 SELF2 y; shop.js 10 OBJECT y; shop.js 10 ONLY y; shop.js 10 STRING n"
call ok "a variable in a method, { total } and ${total}", why(p, js, "total", 2), "shop.js 6 DEFINITION y; shop.js 6 SAME y; shop.js 6 SAME y"
call ok "  { total } keeps its name outside", line(renamed(p, js, "total", 2, "sum"), 1, 6), "twice() { const sum = this.total; return { total: sum, x: `${sum} ${this.total}` }; }"
call ok "a parameter, and an arrow's own of the same name", why(p, js, "a", nth(js, "function total(a", 15)), "shop.js 8 DEFINITION y; shop.js 8 SAME y; shop.js 8 SAME y"
call ok "what a pattern takes from an object", line(renamed(p, js, "b", nth(js, "{ b = a", 2), "q"), 1, 8), "function total(a, { b: q = a, c: d }) { return [a, q, d].map(a => a + 1); }"
call ok "an import is what it imports: both texts", why(p, js, "rate", 1), "tax.js 1 DEFINITION y; tax.js 2 SAME y; shop.js 1 IMPORT y; shop.js 5 IMPORT y"
call ok "  from outside: by another name here", line(renamed(.array~of(js), js, "rate", 1, "tax"), 1, 1), "import { rate as tax } from './tax.js';"
call ok "a name that is there is refused", refused(p, js, "a", nth(js, "function total(a", 15), "b d total return 2x") refused(p, js, "total", 1, "twice items sum"), "1 1 0 1 1 1 1 0"

/* Python */
py = place("till.py", "from shop import total as t, rate|class Till(Shop):|    size = 2|    def __init__(self, n, by=rate):|        self.n, self.by = n, by|" || -
  "    def total(self): return f'{self.n:>{self.by}} {t(self.n)}'|    def more(this, n):|        n = [n for n in range(n)]; return this.total() + n|" || -
  "def count(n=1):|    global rate|    rate = n|    return lambda x: x + n|print(count(n=2), Till(n=3).total())")
p = .array~of(py)
call ok "Python: a method by self, whatever it is called", why(p, py, "total", nth(py, "def total", 4)), "till.py 6 DEFINITION y; till.py 8 SELF2 y; till.py 13 OBJECT y"
call ok "a field, in f'{...}' and its format", why(p, py, "by", nth(py, "self.by", 5)), "till.py 5 DEFINITION y; till.py 6 SELF2 y"
call ok "a parameter, f(n=...)", why(p, py, "n", nth(py, "count(n", 6)), "till.py 9 DEFINITION y; till.py 11 SAME y; till.py 12 SAME y; till.py 13 ARGUMENT y"
call ok "a comprehension's own", why(p, py, "n", nth(py, "for n", 4)), "till.py 8 SAME y; till.py 8 DEFINITION y"
call ok "a global one, and imported", line(renamed(p, py, "rate", nth(py, "rate = n", 0), "tax"), 1, 1), "from shop import total as t, rate as tax"
call ok "names the language gives are refused", refused(p, py, "__init__", nth(py, "__init__", 0), "start"), 1

/* C and C++ */
c = place("shop.cpp", "#include ""shop.h""|#define RATE 2|#define ALL(n) ((n) * RATE + total(n))|int Shop::total() const { int n = count; for (auto &i : items) n += i.price; return n; }|" || -
  "Shop::Shop(int count) : count(count) { }|static int total(int n) { return n; }|int f(Shop *s) { struct item item; item.price = 1; goto total; total: return s->total() + total(RATE); }")
h = place("shop.h", "struct item { int price; };|class Shop { public: Shop(int count); int total() const; private: int count; std::vector<item> items; };")
p = .array~of(c, h)
call ok "C++: a method, declared there and defined here", why(p, c, "total", nth(c, "::total", 2)), "shop.cpp 4 DEFINITION y; shop.cpp 7 OBJECT y; shop.h 2 DEFINITION y"
call ok "a function, in a macro too; a label is no use of it", why(p, c, "total", nth(c, "int total(int", 4)), "shop.cpp 3 SAME y; shop.cpp 6 DEFINITION y; shop.cpp 7 SAME y"
call ok "a class: its constructors", why(p, c, "Shop", 1), "shop.h 2 DEFINITION y; shop.h 2 DEFINITION y; shop.cpp 4 FILE2 y; shop.cpp 5 FILE2 y; shop.cpp 5 DEFINITION y; shop.cpp 7 FILE2 y"
call ok "count(count): the field, and the parameter", line(renamed(p, c, "count", nth(c, ": count(", 2), "size"), 1, 5), "Shop::Shop(int count) : size(count) { }"
call ok "a macro", why(p, c, "RATE", 1), "shop.cpp 2 DEFINITION y; shop.cpp 3 SAME y; shop.cpp 7 SAME y"
call ok "struct item item: the type and the variable", why(p, c, "item", nth(c, "struct item item", 12)), "shop.cpp 7 DEFINITION y; shop.cpp 7 SAME y"

/* Java */
j = place("Shop.java", "class Shop { int total; int total() { return total; } enum Kind { SMALL, LARGE } int f(Kind k) { switch (k) { case SMALL: return total(); } return 0; } }|" || -
  "class Van extends Shop { int total() { return super.total() + total; } Runnable r = () -> total(); }")
p = .array~of(j)
call ok "Java: a method and a field of one name", why(p, j, "total", nth(j, "total()", 0)) "/" why(p, j, "total", 1), -
  "Shop.java 1 DEFINITION y; Shop.java 1 BARE y; Shop.java 2 DEFINITION y; Shop.java 2 OBJECT y; Shop.java 2 BARE y / Shop.java 1 DEFINITION y; Shop.java 1 BARE y; Shop.java 2 BARE y"
call ok "a case's constant", why(p, j, "SMALL", 1), "Shop.java 1 DEFINITION y; Shop.java 1 ONLY y"

/* SQL */
q = place("a.sql", "create table item (id int, price int);|create table stock (id int, amount int, price int);|create view v as select i.price, amount from item i join stock s on s.id = i.id where id > 1;|" || -
  "update Item set price = 1 where id in (select id from stock where amount > 2);")
p = .array~of(q)
call ok "SQL: a column by its table, its alias, its SELECT", why(p, q, "price", 1), "a.sql 1 DEFINITION y; a.sql 3 TABLE y; a.sql 4 TABLE y"
call ok "  which of two it is, is asked", why(p, q, "id", 1), "a.sql 1 DEFINITION y; a.sql 3 TABLE y; a.sql 3 OTHER n; a.sql 4 TABLE y"
call ok "  a table, as it is written there", line(renamed(p, q, "item", 1, "goods"), 1, 4), "update Goods set price = 1 where id in (select id from stock where amount > 2);"~changeStr("Goods", "goods")

/* COBOL and JCL: cards */
b = place("PAY.cbl", "       IDENTIFICATION DIVISION.|       PROGRAM-ID. PAY.|       DATA DIVISION.|       WORKING-STORAGE SECTION.|       01  A-REC.|           05  TOTAL     PIC 9(5).|" || -
  "       01  B-REC.|           05  TOTAL     PIC 9(5).|       77  WS-SUM        PIC 9(7).|       PROCEDURE DIVISION.|       START-IT.|           MOVE TOTAL OF A-REC TO WS-SUM.                               00010000|" || -
  "           EXEC SQL SELECT WS-SUM INTO :WS-SUM FROM T END-EXEC.|           DISPLAY TOTAL. add 1 to ws-sum. PERFORM LAST-ONE.|       LAST-ONE.|           STOP RUN.")
p = .array~of(b)
call ok "COBOL: data by what it is in; which, when the text does not say, is asked", why(p, b, "TOTAL", 1), "PAY.cbl 6 DEFINITION y; PAY.cbl 12 SAME y; PAY.cbl 14 OTHER n"
r = renamed(p, b, "WS-SUM", 1, "WS-AMOUNT")
call ok "  in SQL only behind its colon; small where it was small; columns 73 to 80 stay", r[1]~makeArray(nl)[13]~strip "/" r[1]~makeArray(nl)[14]~strip "/" r[1]~makeArray(nl)[12]~substr(73) r[1]~makeArray(nl)[12]~length, -
  "EXEC SQL SELECT WS-SUM INTO :WS-AMOUNT FROM T END-EXEC. / DISPLAY TOTAL. add 1 to ws-amount. PERFORM LAST-ONE. / 00010000 80"
call ok "  a name too long for it, or past column 72, is refused", refused(p, b, "WS-SUM", 1, "A-NAME-OF-MORE-THAN-THIRTY-CHARS-X WS-SUM-OF-ALL-THE-PAYMENTS1 WS_X DISPLAY"), "1 1 1 1"
call ok "  a paragraph", why(p, b, "LAST-ONE", 1), "PAY.cbl 14 SAME y; PAY.cbl 15 DEFINITION y"
l = place("JOB.jcl", "//PAYJOB   JOB CLASS=A|//         SET HLQ=PROD|//STEP1    EXEC PGM=PAY|//OUT      DD DSN=&HLQ..OUT,DISP=(,PASS)|//STEP2    EXEC PGM=SORT,COND=(4,LT,STEP1)|//IN       DD DSN=*.STEP1.OUT,DISP=SHR|// IF (STEP1.RC = 0) THEN|// ENDIF")
p = .array~of(l)
call ok "JCL: a step, a symbol", why(p, l, "STEP1", 1) "/" why(p, l, "HLQ", 1), "JOB.jcl 3 DEFINITION y; JOB.jcl 5 SAME y; JOB.jcl 6 SAME y; JOB.jcl 7 SAME y / JOB.jcl 2 DEFINITION y; JOB.jcl 4 SAME y"
call ok "  at most eight characters", refused(p, l, "STEP1", 1, "STEP12345 1STEP FIRST"), "1 1 0"

/* what is still the person's to do is said */
v = place("van.cpp", "class Van : public Car { int total(); };|int Lorry::total() { return 1; }"); p = .array~of(v)
call ok "a class above it, or the class itself, that is in none of these texts", asked(p, v, "total", 1)~remark("total") "/" asked(p, v, "total", 2)~remark("total"), -
  .OodUi~text("ren.base", "Car") "/" .OodUi~text("ren.elsewhere", "Lorry")
o = place("Till.java", "public class Till { }")
call ok "Java: a public class's file", asked(.array~of(o), o, "Till", 1)~remark("Till"), .OodUi~text("ren.file", "Till.java")

/* the index itself */
x = .OodNameIndex~new(.array~of(js, tax))
call ok "what a text defines", names(x, js), "Shop CLASS 2; n FIELD 3; items FIELD 4; total METHOD 5; twice METHOD 6; total FUNCTION 8; s VARIABLE 9"
call ok "Rexx, Markdown and Objective-C are not read", .OodNameIndex~kindOf(.OodPlace~new("a.rex", "FILE", "x", .true)) || .OodNameIndex~kindOf(.OodPlace~new("a.md", "FILE", "x")) || .OodNameIndex~kindOf(.OodPlace~new("a.m", "FILE", "x")), ""
r = .OodNameRename~new(x, x~entities(tax, 1, 14)[1]); was = js~text
r~apply("tax"); now = js~text; r~undo
call ok "taken back", (now \== was) (js~text == was), "1 1"
cr = .OodPlace~new("cr.js", "FILE", "let a = 1;" || "0d0a"x || "f(a);" || "0d0a"x)
x = .OodNameIndex~new(.array~of(cr)); r = .OodNameRename~new(x, x~entities(cr, 2, 3)[1]); r~apply("bb")
call ok "line ends stay as they are", cr~text, "let bb = 1;" || "0d0a"x || "f(bb);" || "0d0a"x
bad = 0
do kind over .array~of("c", "java", "javascript", "python", "sql", "cobol", "jcl")       -- any text at all: no reader stops at it
  do round = 1 to 25
    call random 1, 2, round
    t = ""
    do 60
      w = word('( ) { } [ ] ; , . = : => -> class def function struct total a x ` ${ " < > 01 DIVISION // DD #define import from', random(1, 34))
      t = t || w || substr(" " || nl, random(1, 2), 1)
    end
    if \reads(kind, t) then bad += 1
  end
end
call ok "broken texts are read, too", bad, 0
say "t60_names:" .t.n - .t.bad "of" .t.n "checks passed"
if .t.bad > 0 then exit 1
exit 0

::routine reads
  signal on syntax name no
  use strict arg kind, t
  n = oodNamesOf(kind, t); do d over n~defs; n~usesOf(d~name); end
  return .true
no:
  say "   " kind condition("O")~message condition("O")~position t~changeStr("0a"x, "|")
  return .false
::routine place
  use strict arg name, text
  return .OodPlace~new(name, "FILE", text~changeStr("|", "0a"x))
::routine nth                             -- the offset of a name: where a piece of the text stands, and so much further
  use strict arg p, piece, by
  return -(p~text~pos(piece) + by)
::routine asked                           -- the renaming of the name's nth occurrence, or of the one at an offset (negative)
  use strict arg places, p, name, n
  t = p~text
  if n < 0 then at = -n
  else do; at = 0; do n; at = wholeAt(t, name, at + 1); end; end
  before = t~left(at - 1)
  x = .OodNameIndex~new(places)
  e = x~entities(p, before~countStr("0a"x) + 1, at - before~lastPos("0a"x))
  if e~items = 0 then return .nil
  return .OodNameRename~new(x, e[1])
::routine wholeAt
  use strict arg t, name, from
  letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_"
  p = t~pos(name, from)
  do while p > 0
    if (p = 1 | letters~pos(t~substr(max(1, p - 1), 1)) = 0) & letters~pos(t~substr(p + name~length, 1)) = 0 then return p
    p = t~pos(name, p + 1)
  end
  return 0
::routine why
  use strict arg places, p, name, n
  r = asked(places, p, name, n)
  if r == .nil then return "nothing"
  s = ""
  do u over r~uses; s = s";" u~hit~place~label u~hit~line u~why "ny"~substr(u~chosen + 1, 1); end
  return s~substr(3)
::routine renamed                         -- the texts with the new name; they stay as they are
  use strict arg places, p, name, n, new
  r = asked(places, p, name, n)
  no = r~check(new); if no \== "" then return .array~of(no)
  r~apply(new)
  out = .array~new; do x over places; out~append(x~text); end
  r~undo
  return out
::routine refused
  use strict arg places, p, name, n, news
  out = ""
  do w over news~makeArray(" "); r = asked(places, p, name, n); out = out (r~check(w) \== ""); end
  return out~strip
::routine line
  use strict arg texts, i, n
  l = texts[i]~makeArray("0a"x)
  if l~items < n then return texts[i]
  return l[n]~strip
::routine names
  use strict arg x, p
  s = ""
  do n over x~symbols(p); s = s";" n[1] n[2] n[3]; end
  return s~substr(3)
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodNameIndex.cls"
::requires "OodFindFiles.cls"
