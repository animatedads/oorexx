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

/* OodNamesC.cls -- the names of C, C++, C# and Java (OodNames.cls).
   Read: types (class struct union enum interface record typedef using), functions and
   methods, also ones written outside their class (Shop::total), what a declaration
   defines, parameters, lambdas, #define and the names in a preprocessor's line.
   A declaration is known by its shape, a type and a name; of  a * b;  that is a
   declaration too, as a compiler would read it when a is a type.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
call oodNamesReader .OodNamesC, "c", "java"

::class OodNamesC public subclass OodNames
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method reserved
  return .context~package~local~oodCWords
::method activate class
  w = .directory~new
  do x over ("alignas alignof asm auto bool break case catch char char8_t char16_t char32_t class concept const consteval constexpr const_cast continue" -
             "co_await co_return co_yield decltype default delete do double dynamic_cast else enum explicit export extern false float for friend goto if inline" -
             "int long mutable namespace new noexcept nullptr operator private protected public register reinterpret_cast requires restrict return short signed" -
             "sizeof static static_assert static_cast struct switch template this thread_local throw true try typedef typeid typename typeof union unsigned using" -
             "virtual void volatile wchar_t while _Bool _Static_assert abstract assert boolean byte extends final finally implements import instanceof interface" -
             "native null package strictfp super synchronized throws transient as base checked decimal delegate event fixed foreach implicit in internal is lock" -
             "object out override params readonly ref sbyte sealed stackalloc string uint ulong unchecked unsafe ushort foreach await async")~makeArray(" ")
    w[x] = 1
  end
  .context~package~local~oodCWords = w
  t = .directory~new                      -- words that are a type, or begin one
  do x over ("auto bool char char8_t char16_t char32_t double float int long short signed unsigned void wchar_t _Bool boolean byte decimal object sbyte" -
             "string uint ulong ushort decltype")~makeArray(" "); t[x] = 1; end
  .context~package~local~oodCTypes = t
  m = .directory~new                      -- words that may stand before a type
  do x over ("const constexpr consteval explicit export extern final friend inline mutable private protected public register static thread_local typename virtual" -
             "volatile restrict abstract native synchronized strictfp transient default internal override readonly sealed unsafe event params ref out async new in" -
             "struct union enum class")~makeArray(" "); m[x] = 1; end
  .context~package~local~oodCBefore = m
/* (a word of another of these languages is a name here: in, string, object, final) */
::method isName
  use strict arg i
  if \self~isWord(i) then return .false
  k = self~k(i)
  if \self~reserved~hasIndex(k) then return .true
  if wordPos(k, "in out is as base string object lock ref event params decimal delegate internal byte checked fixed implicit package import interface native" -
     "super final finally override boolean extends implements instanceof transient throws synchronized async await foreach sealed readonly abstract assert null") = 0 then return .false
  b = self~k(i + 1); a = self~k(i - 1)
  if k == "super" | k == "base" | k == "this" then return .false
  return wordPos(a, ". -> ::") > 0 | self~kind == "c" & (wordPos(b, "= ; , ) [ . -> + - == != < > <= >= += -= ++ --") > 0) & k \== "null" & (self~isWord(i - 1) | wordPos(a, "( , = * & + - == != < > <= >= ; { } && || ! : ? [ % / | ^ ~ << >> += -=") > 0)
::method seesLater
  return .false
::method classNamesSeen
  return .true
::method read
  expose isBody types before
  isBody = .directory~new                 -- "{" -> what it is the body of
  types = .context~package~local~oodCTypes; before = .context~package~local~oodCBefore
  n = self~count
  i = 1
  do while i <= n
    k = self~k(i)
    select
      when k~left(1) == "#" & self~source~len[i] > 1 then self~directive(i)
      when wordPos(k, "class struct union enum interface record namespace") > 0 & self~isWord(i) then do
        self~type(i)
        if wordPos(k, "struct union enum class") > 0 & self~isName(i + 1) & wordPos(self~k(i + 2), "{ : ; final") = 0 then if self~starts(i) then self~declared(i)
      end
      when k == "typedef" then self~typedef(i)
      when k == "{" then if \isBody~hasIndex(i) then do
        o = 0; if self~k(i - 1) == ")" then o = self~to(i - 1)
        if o > 2 then if self~k(o - 2) == "new" & self~isName(o - 1) then do     -- new Priced() { ... }: a class without a name
          isBody[i] = "CLASS"; own = self~k(o - 1)"{"self~lineAt(i)"."i"}"
          self~parents[own] = .array~of(self~k(o - 1)); self~addScope("CLASS", i, self~to(i), own)
          i += 1; iterate
        end
        isBody[i] = "BLOCK"; self~addScope("BLOCK", i, self~to(i))
      end
      when k == "(" & wordPos(self~k(i - 1), "for foreach if while switch catch using try lock fixed synchronized") > 0 then do
        self~addScope("BLOCK", i, self~statementEnd(self~to(i) + 1, self~k(i - 1)))
        self~declared(i + 1)
      end
      when k == "(" & self~k(i - 1) == "]" & self~kind == "c" then do     -- [..](int a) { }
        q = self~to(i); b = q + 1
        do while b <= min(n, q + 12) & self~k(b) \== "{"; if wordPos(self~k(b), "; , )") > 0 then leave; b += 1; end
        if self~k(b) == "{" then call lambda self, i, self~to(b)
      end
      when k == "->" & self~kind == "java" | k == "=>" then self~arrow(i)
      otherwise if self~starts(i) then self~declared(i)
    end
    i += 1
  end
::method body                             -- (a lambda's block is no block of its own)
  expose isBody
  use strict arg i, what
  isBody[i] = what
::method starts private                   -- may a declaration begin here?
  use strict arg i
  if \self~isWord(i) & self~k(i) \== "~" then return .false
  b = self~k(i - 1)
  if b == "" | b == ";" | b == "{" | b == "}" then return .true
  if b~left(1) == "#" & b~length > 1 then return .true
  if wordPos(b, "else do") > 0 then return .true
  if b == ":" then do
    c = self~k(i - 2)
    if wordPos(c, "public private protected default") > 0 then return .true
    do j = i - 2 to max(1, i - 12) by -1
      if self~k(j) == "case" then return .true
      if wordPos(self~k(j), "; { } ?") > 0 then return .false
    end
  end
  if b == ")" then do                     -- @Annotation(...), if (...) x y;
    p = self~to(i - 1)
    return self~k(p - 2) == "@" | wordPos(self~k(p - 1), "for foreach if while") > 0
  end
  if b == "]" & self~kind == "c" then return self~k(self~to(i - 1) - 1) == "" | wordPos(self~k(self~to(i - 1) - 1), "; { }") > 0     -- [Attribute]
  if self~k(i - 2) == "@" then return .true                -- @Override
  if b == ">" then do                     -- template<...>
    do j = i - 2 to max(1, i - 40) by -1
      if self~k(j) == "template" then return .true
      if wordPos(self~k(j), "; { }") > 0 then return .false
    end
  end
  return .false
::method directive private
  use strict arg i
  s = self~source
  t = s~lines[s~line[i]]~substr(s~col[i], s~len[i])
  a = t~verify(" " || "09"x, "N", 2)
  if a = 0 then return
  e = t~verify(" " || "09"x, "M", a); if e = 0 then e = t~length + 1
  w = t~substr(a, e - a)
  if t~left(1) \== "#" then do; self~extra(i, s~line[i], s~col[i], t); return; end     -- (a # line that goes on)
  if wordPos(w, "include import error warning pragma region endregion line") > 0 then return
  if w == "define" then do
    a = t~verify(" " || "09"x, "N", e)
    if a = 0 then return
    e = a
    do while t~substr(e, 1)~dataType("S") | ("$0123456789"~pos(t~substr(e, 1)) > 0 & e <= t~length); e += 1; if e > t~length then leave; end
    d = .OodName~new(t~substr(a, e - a), "CONSTANT", i, s~line[i], s~col[i] + a - 1)
    d~scope = "FILE"
    self~defs~append(d)
    self~extraDefined(d, s~line[i], s~col[i] + a - 1)
    if t~substr(e, 1) == "(" then do      -- its parameters are names of its own: they are not looked at
      q = t~pos(")", e); if q = 0 then return
      self~extraBut(i, s~line[i], s~col[i] + q, t~substr(q + 1), t~substr(e + 1, q - e - 1)~translate(" ", ",")~space(1))
      return
    end
  end
  self~extra(i, s~line[i], s~col[i] + e - 1, t~substr(e))
::method type private
  expose isBody
  use strict arg i
  what = self~k(i); j = i + 1
  if what == "record" & \self~starts(i) & \self~k(i - 1)~datatype("S") then return
  if what == "enum" & wordPos(self~k(j), "class struct") > 0 then j += 1
  if what == "class" & self~k(i - 1) == "enum" then return
  if wordPos(self~k(i - 1), "< ,") > 0 & wordPos(what, "class struct") > 0 then return        -- template<class T>
  if self~k(i - 1) == "." then return     -- Shop.class
  do while self~k(j) == "[" | self~k(j) == "__attribute__"; if self~k(j) == "[" then j = self~to(j) + 1; else j = self~to(j + 1) + 1; end
  name = ""; at = 0
  if self~isName(j) then do; name = self~k(j); at = j; j += 1; end
  if what == "namespace" then do
    if name \== "" then self~spaces~put(name)
    do while self~k(j) == "::" | self~k(j) == "."; j += 2; end
    if self~k(j) == "{" then isBody[j] = "SPACE"
    return
  end
  do while self~isName(j) & self~k(j) \== "extends" & self~k(j) \== "implements" & self~k(j) \== "final" & (self~k(j + 1) == "{" | self~k(j + 1) == ":")   -- class API Shop {
    name = self~k(j); at = j; j += 1
  end
  components = 0
  if what == "record" & self~k(j) == "(" then do; components = j; j = self~to(j) + 1; end
  up = .array~new; deep = 0
  if wordPos(self~k(j), ": extends implements final < {") = 0 & components = 0 then return   -- struct shop x;  struct shop;
  do while j <= self~count & self~k(j) \== "{"
    if self~k(j) == ";" | self~k(j) == "(" | self~k(j) == ")" | self~k(j) == "=" then leave
    deep += self~k(j)~countStr("<") - self~k(j)~countStr(">")
    if self~isName(j) & deep = 0 & wordPos(self~k(j), "virtual permits final extends implements where") = 0 & what \== "enum" & self~k(j + 1) \== "::" then up~append(self~k(j))
    j += 1
  end
  if self~k(j) \== "{" & components = 0 then return
  if at > 0 then do
    self~define(at, "CLASS")
    self~parents[name] = up
  end
  else do                                 -- struct { } x;  typedef struct { } Shop;
    e = self~to(j) + 1
    if self~isName(e) & self~k(i - 1) == "typedef" then name = self~k(e)
    else name = "{}"self~lineAt(i)
  end
  if components > 0 then do p = components + 1 to self~to(components) - 1
    if self~isName(p) & wordPos(self~k(p + 1), ", )") > 0 then self~define(p, "FIELD", name)
  end
  if self~k(j) \== "{" then return
  isBody[j] = "CLASS"
  self~addScope("CLASS", j, self~to(j), name)
  if what == "enum" then do
    isBody[j] = "ENUM"
    do p = j + 1 to self~to(j) - 1
      if self~k(p) == ";" & self~in(p) = j then do; isBody[j] = "CLASS"; leave; end
      if self~in(p) = j & self~isName(p) & "{,"~pos(self~k(p - 1)) > 0 then do
        d = self~define(p, "CONSTANT", name)
        if self~kind == "c" & self~k(i + 1) \== "class" then d~scope = "OUT"       -- (seen outside the enum)
      end
    end
  end
  else do                                 -- struct { ... } a, *b;
    e = self~to(j) + 1
    if self~k(i - 1) \== "typedef" & (self~isName(e) | self~k(e) == "*") & self~kind == "c" then self~declarators(e, name)
  end
::method typedef private
  use strict arg i
  j = i + 1; last = 0
  do while j <= self~count & self~k(j) \== ";"
    k = self~k(j)
    if k == "(" & self~k(j + 1) == "*" & self~isName(j + 2) then do; last = j + 2; leave; end
    if k~length = 1 then if "([{"~pos(k) > 0 then do; j = self~to(j) + 1; iterate; end
    if self~isName(j) then last = j
    j += 1
  end
  if last > 0 then self~define(last, "TYPE")
/* a type that begins at i: the token after it, or 0 */
::method typeEnd private
  expose types before typeName
  use strict arg i
  typeName = ""; j = i; some = .false
  do while j <= self~count
    k = self~k(j)
    if k == "[" & self~k(j + 1) == "[" & \some then do; j = self~to(j) + 1; iterate; end
    if before~hasIndex(k) & self~isWord(j) then do; j += 1; iterate; end
    if types~hasIndex(k) & self~isWord(j) & \self~isName(j) then do; some = .true; typeName = k; j += 1; iterate; end
    if k == "<" & \some & self~k(j - 1) \== "" then do        -- public <T> T f()
      j = self~angle(j); if j = 0 then return 0
      iterate
    end
    leave
  end
  if \some then do
    if self~k(j) == "::" then j += 1
    if \self~isName(j) then return 0
    typeName = self~k(j); j += 1
    do forever
      if self~k(j) == "<" then do; j = self~angle(j); if j = 0 then return 0; iterate; end
      if (self~k(j) == "::" | self~k(j) == "." & self~kind == "java") & self~isName(j + 1) then do; typeName = self~k(j + 1); j += 2; iterate; end
      leave
    end
  end
  do while wordPos(self~k(j), "* & && const volatile restrict ? ... ** ^") > 0 | (self~k(j) == "[" & self~k(j + 1) == "]")
    if self~k(j) == "[" then do; j += 1; typeName = "[]"; end
    j += 1
  end
  return j
::method angle private                    -- past < ... >, 0: it is a comparison
  use strict arg j
  deep = 0
  do i = j to min(self~count, j + 60)
    k = self~k(i)
    if wordPos(k, "; { } ( ) && || = + -") > 0 then return 0
    if k~verify("<") = 0 then deep += k~length
    if k~verify(">") = 0 then do; deep -= k~length; if deep <= 0 then return i + 1; end
  end
  return 0
::method bodyOf private                   -- what the braces round a token are
  expose isBody
  use strict arg i
  o = self~in(i)
  if o = 0 then return "FILE"
  if self~k(o) \== "{" then return "("
  b = isBody[o]
  if b == .nil then return "BLOCK"
  if b == "SPACE" then return "FILE"
  return b
/* a declaration that begins at i, if one does */
::method declared private
  expose typeName isBody
  use strict arg i
  k = self~k(i)
  if wordPos(k, "return throw delete goto case using import package typedef sizeof yield break continue if while for switch do else operator template namespace" -
     "public: #") > 0 & self~k(i + 1) \== "=" then do
    if k == "using" & self~isName(i + 1) & self~k(i + 2) == "=" then self~define(i + 1, "TYPE")
    return
  end
  if k == "extern" & self~k(i + 1) == '"' then do            -- extern "C" { ... }
    j = i + 1; do while self~k(j)~left(1) == '"'; j += 1; end
    if self~k(j) == "{" then isBody[j] = "SPACE"; else self~declared(j)
    return
  end
  around = self~bodyOf(i)
  if around == "ENUM" then return
  outside = (around == "FILE" | around == "CLASS")
  -- a constructor, a destructor, a function without a type
  j = i
  do while self~isWord(j) & .context~package~local~oodCBefore~hasIndex(self~k(j)) & wordPos(self~k(j), "struct union enum class") = 0; j += 1; end
  if outside then do
    o = j; owner = ""
    do while self~isName(o) & self~k(o + 1) == "::"; owner = self~k(o); o += 2; end
    if self~k(o) == "~" then o += 1
    if self~isName(o) & self~k(o + 1) == "(" then do
      if around == "CLASS" then c = self~className(self~in(i)); else c = owner
      q = self~to(o + 1)
      if c == self~k(o) | (around == "FILE" & self~hasBody(q)) then do
        if c == self~k(o) then self~define(o, "METHOD", c)
        else if q = o + 2 | self~k(o) == "main" then self~define(o, "FUNCTION", owner)       -- (TEST(a, b) { }: a macro's use)
        self~function(o + 1, owner)
      end
      return
    end
  end
  j = self~typeEnd(i)
  if j = 0 then return
  if self~k(j) == "(" & wordPos(self~k(j + 1), "* & ^") > 0 & self~isName(j + 2) then do      -- int (*f)(int), int (*a)[3]
    if wordPos(self~k(self~to(j) + 1), "( [") = 0 | wordPos(self~k(j + 3), ") [") = 0 then return          -- (memset(&a, 0, 1): a call)
    self~define(j + 2, kindOf(around), ownerOf(self, around, i)); return
  end
  owner = ""
  do while self~isName(j) & self~k(j + 1) == "::"; owner = self~k(j); j += 2; end
  if self~k(j) == "operator" then do
    do while j <= self~count & self~k(j) \== "("; j += 1; end
    if self~k(self~to(j) + 1) == "(" & self~to(j) = j + 1 then j = self~to(j) + 1
    self~function(j, owner); return
  end
  if \self~isName(j) then return
  a = self~k(j + 1)
  if a == "(" then do
    if outside then do
      o = owner; if around == "CLASS" then o = self~className(self~in(i))
      if o \== "" then d = self~define(j, "METHOD", o); else d = self~define(j, "FUNCTION")
      t = typeName
      do x = i to j; if self~k(x) == "static" & around == "FILE" & self~kind == "c" then d~alone = .true; if self~k(x) == "private" then d~alone = .true; end
      d~type = ""
      self~function(j + 1, owner)
      return
    end
    if self~kind \== "c" then return      -- Shop s(1);  (and not: int f(int))
    d = self~define(j, "VARIABLE"); d~type = typeName
    return
  end
  if wordPos(a, "= ; , [ : { ) in") = 0 then do; if a \== "" then return; end
  if a == "{" & around \== "CLASS" & self~kind \== "c" then return
  if a == ":" & around \== "CLASS" & self~k(self~in(i)) \== "(" then return       -- (a label, a ?:)
  if a == ")" & self~k(self~in(i)) \== "(" then return
  if self~k(self~in(i)) == "(" then if wordPos(self~k(self~in(i) - 1), "if while switch") > 0 & a \== "=" & a \== "{" then return        -- if (flags & ALL)
  self~declarators(j, typeName, around, self~isStatic(i, j), owner)
::method isStatic private
  use strict arg i, j
  do x = i to j; if self~k(x) == "static" | self~k(x) == "private" then return .true; end
  return .false
::method className                        -- of a class's braces
  use strict arg o
  do s over self~scopesNow
    if s~a = o & s~kind == "CLASS" then return s~owner
  end
  return ""
/* a, *b = 1, c[3]; */
::method declarators private
  use strict arg i, type, around = (self~bodyOf(i)), static = .false, whose = ""
  j = i; owner = ownerOf(self, around, i)
  if whose \== "" then owner = whose      -- int Shop::made = 0;
  do forever
    do while wordPos(self~k(j), "* & const && volatile restrict ^") > 0; j += 1; end
    if \self~isName(j) then return
    d = self~define(j, kindOf(around), owner)
    if whose \== "" then d~kind = "FIELD"
    d~type = type
    if type == "auto" | type == "var" then d~type = self~newType(j + 1)
    d~alone = static & around \== "("
    j += 1
    do while j <= self~count
      k = self~k(j)
      if k == ";" | k == ")" | k == "}" | k == ":" & self~k(self~in(j)) == "(" then return
      if k == "," then leave
      if k == "{" & around == "CLASS" & self~k(j - 1) \== "=" then return
      if k~length = 1 then if "([{"~pos(k) > 0 then do; j = self~to(j) + 1; iterate; end
      if k == "<" then do; x = self~angle(j); if x > 0 then do; j = x; iterate; end; end
      j += 1
    end
    if j > self~count then return
    if self~k(self~in(i)) == "(" & self~kind \== "c" then return
    j += 1
  end
::method newType private
  use strict arg i
  if self~k(i) \== "=" then return ""
  if self~k(i + 1) == "new" & self~isName(i + 2) then return self~k(i + 2)
  if self~isName(i + 1) & self~k(i + 2) == "(" & self~k(i + 1)~left(1)~dataType("U") & self~k(self~to(i + 2) + 1) == ";" then return self~k(i + 1)
  return ""
::method hasBody private
  use strict arg q
  return self~bodyAt(q) > 0
::method bodyAt private                   -- the { of a function whose ) is at q, or 0
  use strict arg q
  j = q + 1
  do while j <= self~count
    k = self~k(j)
    if k == "{" then return j
    if k == ";" | k == "}" | k == "=" | k == "#" then return 0
    if k == "=>" then return 0
    if k == "," & self~in(j) = self~in(q) & \seenColon(self, q, j) & self~k(q + 1) \== "throws" then return 0
    if k == ":" then do                   -- : a(1), b{2} { }
      j += 1
      do while j <= self~count
        do while self~isWord(j) | self~k(j) == "::" | self~k(j) == "<" | self~k(j) == ">"; j += 1; end
        if self~k(j) == "(" | self~k(j) == "{" & self~isWord(j - 1) then j = self~to(j) + 1
        if self~k(j) == "," then do; j += 1; iterate; end
        leave
      end
      if self~k(j) == "{" then return j
      return 0
    end
    if k == "(" | k == "[" then do; j = self~to(j) + 1; iterate; end
    if \self~isWord(j) & wordPos(k, "-> :: < > * & && , . @") = 0 then return 0
    j += 1
  end
  return 0
::method function private                 -- its scope and parameters; its ( is at p
  expose isBody
  use strict arg p, owner
  q = self~to(p); b = self~bodyAt(q); e = q
  if b > 0 then do; e = self~to(b); isBody[b] = "BLOCK"; end
  else if self~k(q + 1) == "=>" then do; e = q; do while e < self~count & self~k(e) \== ";"; e += 1; end; end
  s = self~addScope("FUNCTION", p, e, owner)
  self~parameters(p, s)
::method parameters
  expose typeName
  use strict arg p, s
  q = self~to(p); j = p + 1
  do while j < q
    if self~k(j) == "@" then do; j += 2; if self~k(j) == "(" then j = self~to(j) + 1; iterate; end
    e = self~typeEnd(j)
    if e > 0 then do
      if self~k(e) == "(" & self~k(e + 1) == "*" & self~isName(e + 2) then self~define(e + 2, "PARAMETER", , s)
      else if self~isName(e) & wordPos(self~k(e + 1), ", ) = [") > 0 & e > j then do
        d = self~define(e, "PARAMETER", , s); d~type = typeName
      end
    end
    do while j < q & self~k(j) \== ","
      if self~k(j)~length = 1 then if "([{"~pos(self~k(j)) > 0 then j = self~to(j)
      if self~k(j) == "<" then do; x = self~angle(j); if x > 0 then j = x - 1; end
      j += 1
    end
    j += 1
  end
::method arrow private                    -- x -> ..., (a, b) -> ..., also =>
  use strict arg i
  if self~k(i + 1) == "{" then e = self~to(i + 1)
  else do
    e = i + 1
    do while e <= self~count
      k = self~k(e)
      if wordPos(k, ", ; ) ] }") > 0 then leave
      if k~length = 1 then if "([{"~pos(k) > 0 then e = self~to(e)
      e += 1
    end
    e -= 1
  end
  if self~k(i - 1) == ")" then do
    p = self~to(i - 1)
    if self~isName(p - 1) then return     -- C#: int total() => 1;
    self~body(i + 1, "BLOCK")
    s = self~addScope("FUNCTION", p, e); s~arrow = .true
    self~parameters(p, s)
    do j = p + 1 to i - 2
      if self~isName(j) & "(,"~pos(self~k(j - 1)) > 0 & wordPos(self~k(j + 1), ", )") > 0 then self~define(j, "PARAMETER", , s)
    end
  end
  else if self~isName(i - 1) & wordPos(self~k(i - 2), "( , = return") > 0 then do
    s = self~addScope("FUNCTION", i - 1, e); s~arrow = .true
    self~define(i - 1, "PARAMETER", , s)
  end
::method statementEnd private
  use strict arg b, word = ""
  k = self~k(b)
  if k == "{" then do
    e = self~to(b)
    do while word == "try" & wordPos(self~k(e + 1), "catch finally") > 0
      e += 2; if self~k(e) == "(" then e = self~to(e) + 1
      e = self~to(e)
    end
    if word == "if" & self~k(e + 1) == "else" then return self~statementEnd(e + 2, "if")
    return e
  end
  if wordPos(k, "for foreach if while switch") > 0 & self~k(b + 1) == "(" then return self~statementEnd(self~to(b + 1) + 1, k)
  j = b
  do while j <= self~count
    k = self~k(j)
    if k == ";" then leave
    if k == "}" then return j - 1
    if k~length = 1 then if "([{"~pos(k) > 0 then j = self~to(j)
    j += 1
  end
  if word == "if" & self~k(j + 1) == "else" then return self~statementEnd(j + 2, "if")
  return j
/* ---- uses ---- */
::method say
  use strict arg u
  i = u~tok
  if u~how == "DEFINED" then return
  if self~touchesString(i) then do; u~how = ""; return; end      -- L"..."
  b = self~k(i - 1); a = self~k(i + 1)
  if b == "." | b == "->" & self~kind == "c" | b == "::" then do
    if b == "::" & \self~isName(i - 2) & self~k(i - 2) \== ">" then do; u~def = self~resolve(u~name, 1); return; end    -- ::name
    if self~inHead(i) then do; u~how = ""; return; end
    u~how = "MEMBER"
    u~cls = self~objectOf(i - 1)
    u~self = (self~k(i - 2) == "this")
    return
  end
  if a == ":" & wordPos(b, "; { }") > 0 & self~bodyOf(i) == "BLOCK" | b == "goto" then do; u~how = ""; return; end    -- (labels are names of their own)
  if b == "@" | self~inHead(i) then do; if b \== "@" then u~how = ""; end
  if a == "(" then u~how = "CALLED"
  u~def = self~resolve(u~name, i)
  if wordPos(b, "struct union enum class") > 0 then do; u~def = .nil; do d over self~defs      -- struct shop: the type, whatever shop is besides
    if d~name == u~name & d~kind == "CLASS" then do; u~def = d; leave; end
  end; return; end
  u~cls = self~classAround(i)
  if b == "case" & u~def == .nil then do; u~how = "MEMBER"; u~cls = "?"; return; end       -- an enum's, by its bare name
  if (b == ":" | b == ",") & (a == "(" | a == "{") then do             -- Van(int wheels) : wheels(wheels)
    s = self~scopeAt(i)
    if s~kind == "FUNCTION" then if self~k(s~a) == "(" & self~in(i) = self~in(s~a) & i > self~to(s~a) then u~def = self~resolve(u~name, s~a - 1)
  end
::method inHead private                   -- in  import a.b.c;  package a.b;  using a.b;
  use strict arg i
  do j = i - 1 to max(1, i - 20) by -1
    k = self~k(j)
    if wordPos(k, "import package using") > 0 & \self~isName(j) then return self~k(j + 1) \== "(" & self~k(j + 2) \== "="
    if \self~isWord(j) & k \== "." & k \== "::" & k \== "*" then return .false
  end
  return .false
::method objectOf private
  use strict arg i
  o = i - 1; k = self~k(o)
  select
    when k == "this" then do; c = self~classAround(o); if c == "" then c = "?"; return c; end
    when k == "super" | k == "base" then do; c = self~classAround(o); if c == "" then c = "?"; return c; end
    when k == ")" then do
      p = self~to(o)
      if self~isName(p - 1) & self~k(p - 2) == "new" then return self~k(p - 1)
      if self~k(p + 1) == "*" & self~k(p + 2) == "this" & o = p + 3 then return self~classAround(o)
      if self~k(p + 1) == "*" & self~isName(p + 2) & o = p + 3 then do      -- (*shop).total
        d = self~resolve(self~k(p + 2), p + 2)
        if d \== .nil then if d~type \== "" then return d~type
      end
    end
    when self~isName(o) then do
      if self~k(i) == "::" then return k
      b = self~k(o - 1)
      if b == "." | b == "->" | b == "::" then do
        if self~k(o - 2) \== "this" then return "?"
        return self~fieldOf(k, o)
      end
      d = self~resolve(k, o)
      if d == .nil then do                -- a field of the class by its bare name, or another text's class
        t = self~fieldOf(k, o)
        if t \== "?" then return t
        if k~left(1)~dataType("U") | self~kind == "c" then return k
        return "?"
      end
      if wordPos(d~kind, "CLASS TYPE") > 0 then return k
      if d~type == "" | d~type == "[]" then return "?"
      return d~type
    end
    when k == "]" then do                 -- shops[i].total
      p = self~to(o)
      if self~isName(p - 1) & self~kind == "c" & wordPos(self~k(p - 2), ". -> ::") = 0 then do
        d = self~resolve(self~k(p - 1), p - 1)
        if d \== .nil then if d~type \== "" & d~type \== "[]" then return d~type
      end
    end
    otherwise nop
  end
  return "?"
::method fieldOf private                  -- the type of a field of the class round a token
  use strict arg name, tok
  c = self~classAround(tok)
  if c \== "" then do d over self~defs; if d~name == name & d~owner == c & d~type \== "" & d~type \== "[]" then return d~type; end
  return "?"

::routine kindOf
  use strict arg around
  if around == "CLASS" then return "FIELD"
  return "VARIABLE"
::routine ownerOf
  use strict arg names, around, i
  if around \== "CLASS" then return ""
  return names~className(names~in(i))
::routine seenColon
  use strict arg names, a, b
  do i = a to b; if names~k(i) == ":" | names~k(i) == "->" then return .true; end
  return .false
::routine lambda
  use strict arg names, p, e
  q = names~to(p); b = q + 1
  do while names~k(b) \== "{"; b += 1; end
  names~body(b, "BLOCK")
  s = names~addScope("FUNCTION", p, e); s~arrow = .true
  names~parameters(p, s)
  return 0

::requires "OodNames.cls"
