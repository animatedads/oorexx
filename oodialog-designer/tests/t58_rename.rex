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

/* t58_rename.rex -- (v0.102) a method, attribute, class or routine renamed with
   its uses (OodRename.cls): which are taken, which are only listed, and the
   programs that come of it still run.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.local~t.n = 0; .local~t.bad = 0
.OodUi~use("")
nl = "0a"x
shop = "::class Shop public|::attribute rate|::method init|  expose rate items|  rate = 2; items = .array~new|::method add|  expose items|  use arg x|  items~append(x)|  return self~total|" || -
  "::method total|  expose items rate|  n = 0|  do i over items; n += i * rate; end|  -- total, said again|  return n|::method say2|  return 'total' self~total self~send('total') self~rate"
till = "s = .Shop~new|s~add(3); s~rate = 5|say s~total s~TOTAL .Corner~new~both 'the total'|say help(s)|::requires 'shop.cls'|::class Corner subclass Shop|::method both|  self~add(1)|  return self~total|" || -
  "::class Bill|::method add|  return 0|::routine help|  use arg s|  return s~items2(1)|::method items2"
p = .array~of(place("shop.cls", shop), place("till.rex", till))

r = .OodRename~new(p, "total", "METHOD", "Shop")
call ok "a method only one class has: every send, in the family, by name in a string; not the words of a text", why(r), -
  "shop.cls 11 DEFINITION y; shop.cls 10 SELF y; shop.cls 18 STRING n; shop.cls 18 SELF y; shop.cls 18 EVENT y; till.rex 3 OBJECT y; till.rex 3 OBJECT y; till.rex 9 SELF y"
call ok "  names it cannot have", (r~check("") \== "") (r~check("2x") \== "") (r~check("a b") \== "") (r~check("total") \== "") (r~check("add") \== "") (r~check("both") \== "") (r~check("sum") == ""), "1 1 1 1 1 1 1"
was = .array~of(p[1]~text, p[2]~text)
d = r~apply("sumOfAll")
call ok "  done", d[1] d[2] d[3]~items, "2 7 0"
call ok "  the definition, self, the string on the line that sends", p[1]~text~contains("::method sumOfAll") p[1]~text~contains("return self~sumOfAll") p[1]~text~contains("self~send('sumOfAll')") p[1]~text~contains("'total' self") p[1]~text~contains("-- total, said"), "1 1 1 1 1"
call ok "  nothing else has changed", p[1]~text~changeStr("sumOfAll", "total") == was[1], 1
u = r~undo
call ok "  taken back", u[1] (p[1]~text == was[1]) (p[2]~text == was[2]), "2 1 1"

r = .OodRename~new(p, "add", "METHOD", "Shop")
call ok "another class has one too: only what is sure", why(r), "shop.cls 6 DEFINITION y; till.rex 2 OBJECT y; till.rex 8 SELF y"
r = .OodRename~new(p, "rate", "METHOD", "Shop")
call ok "an attribute: its variable in the methods that expose it", why(r), -
  "shop.cls 2 DEFINITION y; shop.cls 4 VARIABLE y; shop.cls 5 VARIABLE y; shop.cls 12 VARIABLE y; shop.cls 14 VARIABLE y; shop.cls 18 SELF y; till.rex 2 OBJECT y"
q = .array~of(place("a.cls", "::class Box|::method items|  return 1|::method x|  return self~items|::routine y|  return .array~new~items + arg(1)~items"))
r = .OodRename~new(q, "items", "METHOD", "Box")
call ok "a name ooRexx's classes have: not taken where it is not self", why(r), "a.cls 2 DEFINITION y; a.cls 5 SELF y; a.cls 7 OTHER n; a.cls 7 BUILTIN n"
o = .array~of(place("o.rex", "a = .Shop~new|b = .Bill~new(1); say a~add b~add|c = a; say c~add .Corner~new~add .Bill~new~add|do a over x; say a~add; end|::class Shop|::method add|  use arg t|  return t~add|::class Corner subclass Shop|::class Bill|::method add|  t = .Shop~new|  if t~add = 1 then t = 5|  u = .Shop~new; return u~add"))
r = .OodRename~new(o, "add", "METHOD", "Shop")
call ok "what a variable holds, where its method says so, and only there", why(r), -
  "o.rex 6 DEFINITION y; o.rex 2 OTHER n; o.rex 2 OTHER n; o.rex 3 OTHER n; o.rex 3 OBJECT y; o.rex 3 OTHER n; o.rex 4 OTHER n; o.rex 8 OTHER n; o.rex 13 OTHER n; o.rex 14 OBJECT y"
v = .array~of(place("v.cls", "::class Vehicle|::method go|::class Van subclass Vehicle|::method go|  return self~go:super|::class Car subclass Vehicle|::method go|::class Ship|::method go|::class Dinghy subclass Ship|::method x|  return self~go"))
r = .OodRename~new(v, "go", "METHOD", "Van")
call ok "what two classes have from one above them is one method: a Van's, the Vehicle's and a Car's", why(r), -
  "v.cls 2 DEFINITION y; v.cls 4 DEFINITION y; v.cls 7 DEFINITION y; v.cls 5 SELF y; v.cls 12 OTHER n"
r = .OodRename~new(p, "Shop", "CLASS")
call ok "a class: by name, and as another's parent", why(r), "shop.cls 1 DEFINITION y; till.rex 1 CLASSNAME y; till.rex 6 CLASSNAME y"
r = .OodRename~new(p, "help", "ROUTINE")
call ok "a routine", why(r), "till.rex 13 DEFINITION y; till.rex 4 CALL y"
call ok "whose: the classes that have one", .OodRename~owners(p, "add")~makeString("L", " ") .OodRename~ownerAt(p[2], 8) "["||.OodRename~ownerAt(p[2], 2)"]", "Shop Bill Corner []"
g = .array~of(place("s.cls", "::class A|::method 'total='|  expose t|  use arg t|::method total|  expose t|  return t|::method z|  self~total = 3"))
r = .OodRename~new(g, "total", "METHOD", "A"); r~apply("sum")
call ok "a method that sets, with its = ", g[1]~text~makeArray(nl)[2] g[1]~text~makeArray(nl)[9]~strip, "::method 'sum=' self~sum = 3"
p[1]~put(p[1]~text || nl || "::method late")
r = .OodRename~new(p, "total", "METHOD", "Shop"); p[2]~put("-- new" || nl || p[2]~text)
d = r~apply("sum")
call ok "a text that has changed meanwhile is left alone, and named", d[1] d[3]~items p[2]~text~contains("total"), "1 1 1"

/* a form's own method: the design's name, the calls in its events */
f = .OodDesign~new("Calc"); b = f~addControl("PUSHBUTTON", 10, 10)
f~setMethod("digit", "use arg n" || nl || "return n"); f~setMethod("last", "return 0")
f~setEventCode(b, "CLICKED", "self~digit(7)")
pr = .OodProject~new("P"); pr~addForm(f)
r = .OodRename~new(oodProjectPlaces(pr), "digit", "METHOD", "Calc")
d = r~apply("figure")
call ok "a form's own method: its name in the design, its place, its calls", d[1] f~methodNames f~getEventCode(b, "CLICKED"), "2 figure last self~figure(7)"
r~undo
call ok "  taken back", f~methodNames f~getEventCode(b, "CLICKED"), "digit last self~digit(7)"
r = .OodRename~new(oodProjectPlaces(pr), "digit", "METHOD", "Calc")
d = r~apply(b)
call ok "  a name the form has already is refused, and nothing is half done", (d[3]~items > 0) f~methodNames, "1 digit last"

/* the program runs as before */
dir = .File~new(.File~temporaryPath~string || "/t58" || random(1, 999999))~absolutePath; .File~new(dir)~makeDirs
p = .array~of(place("shop.cls", shop), place("till.rex", till~changeStr("return s~items2(1)", "return s~say2")))
before = run(dir, p)
do w over .array~of("total METHOD Shop", "add METHOD Shop", "rate METHOD Shop", "Shop CLASS", "help ROUTINE", "say2 METHOD Shop")
  parse var w n k o
  r = .OodRename~new(p, n, k, o)
  if n == "add" then do x over r~uses; x~chosen = .true; end   -- (the person knows: here they are all the shop's but one)
  if n == "add" then do x over r~uses; if x~hit~lineText~contains("return 0") then x~chosen = .false; end
  r~apply("z" || n)
end
call ok "six renamed: the program says the same", run(dir, p), before
call ok "  and it is another text", p[1]~text~caselessContains("total") p[1]~text~contains("ztotal"), "1 1"
do x over .array~of("shop.cls", "till.rex"); call SysFileDelete dir || "/" || x; end; call SysRmDir dir
say "t58_rename:" (.t.n - .t.bad) "of" .t.n "checks passed"
return .t.bad > 0
::routine place
  use strict arg name, text
  return .OodPlace~new(name, "FILE", text~changeStr("|", "0a"x), .true)
::routine why
  use strict arg r
  s = ""
  do u over r~uses; s = s";" u~hit~place~label u~hit~line u~why "ny"~substr(u~chosen + 1, 1); end
  return s~substr(3)
::routine run
  use strict arg dir, p
  do x over p; s = .stream~new(dir || "/" || x~label); s~open("WRITE REPLACE"); s~charOut(x~text); s~close; end
  out = .array~new
  parse source . . me; parse version v
  address system 'cd "'dir'" && rexx till.rex' with output using (out) error using (out)
  return out~makeString("L", "|")
::routine ok
  use strict arg what, got, want
  .local~t.n = .t.n + 1
  if got == want then do; say "  ok  " what; return; end
  .local~t.bad = .t.bad + 1
  say "  FAIL" what; say "       got: " got; say "       want:" want
::requires "OodRename.cls"
::requires "OodDesigner.cls"
::requires "OodProject.cls"
