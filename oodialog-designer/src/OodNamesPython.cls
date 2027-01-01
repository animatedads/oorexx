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

/* OodNamesPython.cls -- the names of Python (OodNames.cls).
   Read: def, class, lambda, what is assigned to, for, with ... as, except ... as, import,
   global and nonlocal, self.x = in a class, the names in f"{...}", f(name=...).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
call oodNamesReader .OodNamesPython, "python"

::class OodNamesPython public subclass OodNames
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method reserved
  return .context~package~local~oodPythonWords
::method activate class
  w = .directory~new
  do x over ("False None True and as assert async await break class continue def del elif else except finally for from global if import in" -
             "is lambda nonlocal not or pass raise return try while with yield")~makeArray(" ")
    w[x] = 1
  end
  .context~package~local~oodPythonWords = w
::method read
  expose globals selfOf
  globals = .array~new                    -- .array~of(name, token, how)
  selfOf = .identityTable~new             -- a method's scope -> what it calls its object
  n = self~count
  self~isModule = .true                   -- (a file is a module, always)
  do i = 1 to n
    k = self~k(i); b = self~k(i - 1)
    select
      when self~source~len[i] = 0 then nop
      when b == "." then nop
      when k == "def" & self~isName(i + 1) then self~def(i)
      when k == "class" & self~isName(i + 1) then self~aClass(i)
      when k == "lambda" then do
        e = i + 1
        do while e <= n & self~k(e) \== ":"; if "([{"~pos(self~k(e)) > 0 & self~k(e)~length = 1 then e = self~to(e); e += 1; end
        s = self~addScope("FUNCTION", i, self~expressionEnd(e + 1)); s~arrow = .true; s~head = e
        self~parameters(i + 1, e - 1, s)
      end
      when k == "import" | k == "from" then do
        if k == "import" then good = \self~inFrom(i)
        else do; good = self~begins(i); if good then good = self~k(self~next(i, "import")) == "import"; end
        if good then self~imports(i)
      end
      when (k == "global" | k == "nonlocal") & self~isName(i + 1) then do
        do j = i + 1 to n while self~source~len[j] > 0 & self~k(j) \== ";"
          if self~isName(j) then globals~append(.array~of(self~k(j), j, k))
        end
      end
      when k == "for" then self~forLoop(i)
      when k == "as" then if \self~inFrom(i) then do
        if self~isName(i + 1) then self~define(i + 1, "VARIABLE", , "FUNCTION")
        else if self~k(i + 1) == "(" then self~targets(i + 2, self~to(i + 1) - 1, "FUNCTION")
      end
      when k == ":=" & self~isName(i - 1) then self~define(i - 1, "VARIABLE", , "FUNCTION")
      when self~in(i) = 0 & self~begins(i) then self~assignment(i)
      otherwise nop
    end
  end
  self~selfFields
::method begins private                   -- does a statement begin here?
  use strict arg i
  b = self~k(i - 1)
  if b == "" | b == ";" then return .true
  if self~source~len[i - 1] = 0 then return .true
  if b \== ":" then return .false
  j = i - 2                               -- if x: y = 1
  do while j > 0 & self~lineAt(j) = self~lineAt(i)
    if self~k(j) == ";" then leave
    if self~in(j) = 0 then if wordPos(self~k(j), "if else elif while for try except finally with def class") > 0 then return .true
    j -= 1
  end
  return .false
::method next private                     -- the next word of this kind in the statement, or 0
  use strict arg i, word
  do j = i + 1 to self~count
    if self~k(j) == ";" then return 0
    if self~k(j) == word then return j
  end
  return 0
::method inFrom private                   -- in an import statement?
  use strict arg i
  do j = i - 1 to 1 by -1
    k = self~k(j)
    if k == ";" | (self~source~len[j] = 0 & self~in(j) = 0) then return .false
    if k == "from" then return self~begins(j)
    if k == "import" then return .true
  end
  return .false
::method blockEnd private                 -- of a def or class whose : is at c
  use strict arg c
  j = c + 1
  if self~k(j) == ";" & self~source~len[j] = 0 then j += 1
  if \(self~k(j) == "in" & self~source~len[j] = 0) then do       -- on its line
    do j = c + 1 to self~count; if self~k(j) == ";" & self~source~len[j] = 0 then return j; end
    return self~count
  end
  deep = 0
  do j = j to self~count
    if self~source~len[j] \= 0 then iterate
    if self~k(j) == "in" then deep += 1
    if self~k(j) == "out" then do; deep -= 1; if deep = 0 then return j; end
  end
  return self~count
::method colon private                    -- the : that ends a head
  use strict arg i
  do j = i to self~count
    k = self~k(j)
    if k == ":" then return j
    if k == ";" then return j
    if k~length = 1 then if "([{"~pos(k) > 0 then j = self~to(j)
  end
  return self~count
::method def private
  expose selfOf
  use strict arg i
  self~define(i + 1, "FUNCTION")          -- (a class's: a method; settled when the scopes are known)
  p = i + 2
  do while p <= self~count & self~k(p) \== "("; if self~k(p) == ";" then return; p += 1; end
  c = self~colon(self~to(p) + 1)
  s = self~addScope("FUNCTION", p, self~blockEnd(c))
  s~head = c
  first = self~parameters(p + 1, self~to(p) - 1, s)
  d = i - 1                               -- @staticmethod: no self
  static = .false
  do while d > 0 & self~lineAt(d) >= self~lineAt(i) - 3; if self~k(d) == "staticmethod" & self~k(d - 1) == "@" then static = .true; if self~k(d) == "def" then leave; d -= 1; end
  if \static then selfOf[s] = first
::method parameters private               -- the first one's name
  use strict arg a, b, s
  first = ""; j = a
  do while j <= b
    do while j <= b & (self~k(j) == "*" | self~k(j) == "**" | self~k(j) == "/"); j += 1; end
    if self~k(j) == "," then do; j += 1; iterate; end
    if self~isName(j) & j <= b then do
      d = self~define(j, "PARAMETER", , s)
      if self~k(j + 1) == ":" & self~isName(j + 2) & wordPos(self~k(j + 3), ", ) =") > 0 then d~type = self~k(j + 2)
      if first == "" then first = self~k(j)
    end
    do while j <= b & self~k(j) \== ","
      if self~k(j)~length = 1 then if "([{"~pos(self~k(j)) > 0 then j = self~to(j)
      if self~k(j) == "lambda" then do while j < b & self~k(j) \== ":"; j += 1; end
      j += 1
    end
    j += 1
  end
  return first
::method aClass private
  use strict arg i
  self~define(i + 1, "CLASS")
  up = .array~new; c = i + 2
  if self~k(c) == "(" then do
    do j = c + 1 to self~to(c) - 1
      if self~isName(j) & self~in(j) = c & self~k(j + 1) \== "=" & self~k(j + 1) \== "." then up~append(self~k(j))
    end
    c = self~to(c) + 1
  end
  self~parents[self~k(i + 1)] = up
  self~addScope("CLASS", c, self~blockEnd(c), self~k(i + 1))
::method expressionEnd private
  use strict arg b
  j = b
  do while j <= self~count
    k = self~k(j)
    if k == "," | k == ";" | k == ")" | k == "]" | k == "}" then return j - 1
    if k~length = 1 then if "([{"~pos(k) > 0 then j = self~to(j)
    j += 1
  end
  return self~count
::method forLoop private
  use strict arg i
  e = i + 1
  do while e <= self~count & self~k(e) \== "in"; if self~k(e) == ";" then return; e += 1; end
  o = self~in(i)
  if o = 0 then do; self~targets(i + 1, e - 1, "FUNCTION"); return; end
  s = self~addScope("BLOCK", o, self~to(o))         -- [x for x in y]: its own
  first = .true
  do j = o + 1 to i - 1; if self~in(j) = o & self~k(j) == "for" then first = .false; end
  if first then do
    do j = e + 1 to self~to(o) - 1; if self~in(j) = o & wordPos(self~k(j), "for if async") > 0 then leave; end
    s~outA = e + 1; s~outB = j - 1
  end
  self~targets(i + 1, e - 1, s)
::method targets private                  -- a, (b, c), *d; not a.b, not a[i]
  use strict arg a, b, where
  do j = a to b
    k = self~k(j)
    if k == "[" & (self~isName(j - 1) | self~k(j - 1) == ")" | self~k(j - 1) == "]") then do; j = self~to(j); iterate; end
    if \self~isName(j) then iterate
    if self~k(j - 1) == "." | self~k(j + 1) == "." | self~k(j + 1) == "(" then iterate
    if self~k(j + 1) == "[" then iterate
    self~define(j, "VARIABLE", , where)
  end
::method assignment private               -- a = b = ..., a, b = ..., a: int = ..., a += 1
  use strict arg i
  from = i; j = i
  do while j <= self~count
    k = self~k(j)
    if k == ";" & self~in(j) = 0 then return
    if self~source~len[j] = 0 & k \== ";" then return
    if k == ":" & j = i + 1 & self~isName(i) then do     -- a: int
      d = self~define(i, "VARIABLE", , "FUNCTION")
      if self~isName(i + 2) & (self~k(i + 3) == "=" | self~k(i + 3) == ";") then d~type = self~k(i + 2)
      return
    end
    if k == ":" | k == "lambda" then return
    if k == "=" then do
      a = self~defs~items
      self~targets(from, j - 1, "FUNCTION")
      if self~defs~items = a + 1 & from = j - 1 then self~defs[a + 1]~type = self~typeFrom(j + 1)
      from = j + 1
    end
    else if wordPos(k, "+= -= *= /= //= %= @= &= |= ^= >>= <<= **=") > 0 then do; self~targets(from, j - 1, "FUNCTION"); return; end
    if k~length = 1 then if "([{"~pos(k) > 0 then j = self~to(j)
    j += 1
  end
::method typeFrom private                 -- Shop(...) and nothing after it
  use strict arg j
  if self~isName(j) & self~k(j + 1) == "(" then if self~k(self~to(j + 1) + 1) == ";" then if self~k(j)~left(1)~dataType("U") then return self~k(j)
  return ""
::method imports private
  use strict arg i
  from = ""; j = i + 1
  if self~k(i) == "from" then do
    do while self~k(j) \== "import"; from = from || self~k(j); j += 1; end
    j += 1
  end
  do while j <= self~count & self~k(j) \== ";"
    if \self~isName(j) then do; j += 1; iterate; end
    was = self~k(j); e = j
    if from == "" then do while self~k(e + 1) == "."; e += 2; was = was"."self~k(e); end
    at = j; if self~k(e + 1) == "as" then at = e + 2
    d = self~define(at, "IMPORT", , "FUNCTION")
    d~given = (at \= j)
    if from == "" then do; d~from = was; if at = j & e > j then d~from = self~k(j); d~was = "*"; end
    else do; d~from = from; if at \= j then d~was = was; end
    j = max(at, e) + 1
  end
/* self.x = in a method: its class's field */
::method selfFields private
  beside = .OodNameScope~new("CLASS", 0, 0)
  do i = 2 to self~count - 2
    if self~k(i) \== "." | \self~isWord(i + 1) | \self~isName(i - 1) then iterate
    if self~k(i + 2) \== "=" & self~k(i + 2) \== ":" & self~k(i + 2) \== "," then iterate
    if self~k(i - 2) == "." | self~in(i) > 0 then iterate
    if self~k(i + 2) \== "=" & \self~begins(i - 1) & self~k(i - 2) \== "," then iterate
    d = self~define(i + 1, "SELF"); d~scope = beside        -- (no bare name)
  end
::method settle private
  expose globals
  self~settle:super
  kept = .array~new
  do g over globals                       -- global x in a function: the file's x
    s = self~scopeAt(g[2]); nm = g[1]
    if s~names~hasIndex(nm) then do
      o = s~up
      if g[3] == "global" then do while o~up \== .nil; o = o~up; end
      else do while o~up \== .nil & \(o~kind == "FUNCTION" & o~names~hasIndex(nm)); o = o~up; end
      do d over self~defs; if d~name == nm & d~scope == s then d~scope = o; end
      if \o~names~hasIndex(nm) then o~names[nm] = s~names[nm]
      s~names~remove(nm)
    end
  end
  seen = .directory~new
  do d over self~defs
    if d~kind == "SELF" then iterate
    s = d~scope
    if s~kind == "CLASS" then do          -- in a class's own lines
      d~owner = s~owner
      if d~kind == "FUNCTION" then d~kind = "METHOD"; else if d~kind == "VARIABLE" then d~kind = "FIELD"
      seen[s~owner d~name] = 1
    end
  end
  do d over self~defs
    if d~kind \== "SELF" then do; kept~append(d); iterate; end
    c = self~selfClass(d~tok - 2)
    if c == "" then iterate
    if seen~hasIndex(c d~name) then iterate
    seen[c d~name] = 1
    d~kind = "FIELD"; d~owner = c; d~type = self~typeFrom(d~tok + 2)
    kept~append(d)
  end
  self~defs~empty; self~defs~appendAll(kept)
::method selfClass private                -- the class whose object the name at a token is, or ""
  expose selfOf
  use strict arg i
  nm = self~k(i); s = self~scopeAt(i)
  do while s \== .nil
    if s~kind == "FUNCTION" then if selfOf~hasIndex(s) then if s~up~kind == "CLASS" then do
      if selfOf[s] == nm then return s~up~owner
      return ""
    end
    else if s~names~hasIndex(nm) then return ""
    s = s~up
  end
  return ""
/* ---- uses ---- */
::method say
  use strict arg u
  i = u~tok
  if u~how == "DEFINED" then return
  if self~touchesString(i) then do; u~how = ""; return; end      -- f"..."
  b = self~k(i - 1); a = self~k(i + 1)
  if b == "." then do
    if self~inFrom(i) then do; u~how = ""; return; end
    u~how = "MEMBER"
    u~cls = self~objectOf(i - 2)
    u~self = self~selfClass(i - 2) \== "" & self~k(i - 3) \== "."
    return
  end
  if b == "@" then do; u~def = self~resolve(u~name, i); return; end
  o = self~in(i)
  if a == "=" & self~k(o) == "(" & (b == "(" | b == ",") then do
    u~how = "KEYWORD"; u~cls = "?"
    if self~isName(o - 1) then do; u~call = self~k(o - 1); if self~k(o - 2) == "." then u~call = "."u~call; end
    return
  end
  if (b == "from" | b == "import" | b == "," | b == "(") & self~inFrom(i) & self~k(i + 1) == "as" then do     -- from x import total as t
    u~how = "IMPORTED"; return
  end
  if b == "from" & self~begins(i - 1) then do; u~how = ""; return; end     -- a module's name
  if a == "(" then u~how = "CALLED"
  u~def = self~resolve(u~name, i)
::method objectOf private                 -- the class of what stands before a .
  use strict arg o
  k = self~k(o)
  if k == ")" then do
    p = self~to(o)
    if self~k(p - 1) == "super" then do; c = self~classAround(o); if c \== "" then return c; end
    if self~isName(p - 1) & self~k(p - 2) \== "." then if self~k(p - 1)~left(1)~dataType("U") then return self~classOfName(self~k(p - 1), p - 1)
    return "?"
  end
  if \self~isName(o) then return "?"
  if self~k(o - 1) == "." then do
    c = self~selfClass(o - 2)
    if c \== "" then do d over self~defs; if d~name == k & d~owner == c & d~type \== "" then return self~fieldType(d); end
    return "?"
  end
  c = self~selfClass(o)
  if c \== "" then return c
  return self~classOfName(k, o)
::method fieldType private
  use strict arg d
  do i = 3 to self~count
    if self~k(i) == d~name & i \= d~tok & self~k(i + 1) == "=" & self~k(i - 1) == "." then return "?"
  end
  return d~type

::requires "OodNames.cls"
