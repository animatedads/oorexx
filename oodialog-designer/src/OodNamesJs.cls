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

/* OodNamesJs.cls -- the names of JavaScript and TypeScript (OodNames.cls).
   Read: function, class, interface, enum, type; const, let, var and their patterns
   { a, b: c, ...d }; parameters; arrows; methods of a class or of an object given to a
   name; this.x = in a class; import, export, require; `${...}`.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
call oodNamesReader .OodNamesJs, "javascript"

::class OodNamesJs public subclass OodNames
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::method reserved
  return .context~package~local~oodJsWords
::method activate class
  w = .directory~new
  do x over ("break case catch class const continue debugger default delete do else enum export extends false finally for function if import in" -
             "instanceof new null return super switch this throw true try typeof var void while with yield await async")~makeArray(" ")
    w[x] = 1
  end
  .context~package~local~oodJsWords = w
::method classBodySeen
  return .false
::method seesLater
  return .true
::method read
  expose objects fresh
  objects = .directory~new                -- "{" of an object's or a pattern's braces -> what it is
  n = self~count
  i = 1
  do while i <= n
    k = self~k(i)
    member = (self~k(i - 1) == "." | self~k(i - 1) == "?.")
    select
      when \self~isWord(i) then do
        if k == "{" then self~brace(i)
        else if k == "(" then self~paren(i)
        else if k == "=>" then if self~isWord(i - 1) then do          -- x => ...
          s = self~addScope("FUNCTION", i - 1, self~bodyEnd(i + 1)); s~arrow = .true
          self~define(i - 1, "PARAMETER", , s)
        end
      end
      when member | self~k(i + 1) == ":" & self~k(self~in(i)) == "{" & objects[self~in(i)] == "OBJECT" then nop
      when k == "function" then self~func(i)
      when k == "class" | (k == "interface" & self~isWord(i + 1)) then self~aClass(i)
      when k == "enum" & self~isWord(i + 1) then do
        self~define(i + 1, "CLASS")
        if self~k(i + 2) == "{" then do
          objects[i + 2] = "ENUM"
          do j = i + 3 to self~to(i + 2) - 1
            if self~in(j) = i + 2 & self~isWord(j) & "{,"~pos(self~k(j - 1)) > 0 then self~define(j, "FIELD", self~k(i + 1))
          end
        end
      end
      when k == "type" & self~isWord(i + 1) & self~k(i + 2) == "=" then self~define(i + 1, "TYPE")
      when wordPos(k, "const let var") > 0 & self~k(i + 1) \== "enum" then self~declaration(i)
      when k == "import" then self~imports(i)
      when k == "export" then self~isModule = .true
      when k == "module" & self~k(i + 1) == "." & self~k(i + 2) == "exports" then self~isModule = .true
      when wordPos(k, "for while if switch with") > 0 & (self~k(i + 1) == "(" | self~k(i + 2) == "(") then do
        p = i + 1; if self~k(p) \== "(" then p += 1
        if k == "for" then self~addScope("BLOCK", p, self~statementEnd(self~to(p) + 1))
      end
      when k == "catch" & self~k(i + 1) == "(" then do
        s = self~addScope("BLOCK", i + 1, self~to(self~to(i + 1) + 1))
        self~pattern(i + 2, self~to(i + 1) - 1, "VARIABLE", s)
      end
      otherwise nop
    end
    i += 1
  end
  self~thisFields
/* { : a block, or an object's braces */
::method brace private
  expose objects
  use strict arg i
  if objects~hasIndex(i) then return
  b = self~k(i - 1)
  object = .false
  select
    when b == "" then nop
    when b~left(1) == "S" & b~right(2) == "${" then object = .true
    when b == ":" then do
      o = self~in(i)
      if self~k(o) == "{" then object = (objects[o] == "OBJECT")
      else object = (o > 0)
      if \object then do j = i - 2 to max(1, i - 200) by -1      -- a ? b : { }
        if self~in(j) \= o then iterate
        if ";{}"~pos(self~k(j)) > 0 | self~k(j) == "case" | self~k(j) == "default" then leave
        if self~k(j) == "?" then do; object = .true; leave; end
      end
    end
    when b~length = 1 & "=([,?!&|+-*/%<>^~"~pos(b) > 0 then object = .true
    when wordPos(b, "return typeof in of default new delete void throw yield await && || ?? ... += == === !== != case extends") > 0 then object = .true
    otherwise nop
  end
  if \object then do
    objects[i] = "BLOCK"
    self~addScope("BLOCK", i, self~to(i))
    return
  end
  objects[i] = "OBJECT"
  owner = ""
  if b == "=" then do                     -- const shop = { ... }, shop.prototype = { ... }, module.exports = { ... }
    if self~isName(i - 2) & self~k(i - 3) \== "." then owner = self~k(i - 2)"{}"
    else if self~k(i - 2) == "prototype" & self~k(i - 3) == "." & self~isName(i - 4) then owner = self~k(i - 4)
  end
  self~members(i, owner, "PROPERTY")
/* what stands in a class's or an object's braces */
::method members private
  expose objects
  use strict arg open, owner, fieldKind
  e = self~to(open)
  j = open + 1
  do while j < e
    if self~in(j) \= open then do; j += 1; iterate; end
    k = self~k(j); b = self~k(j - 1)
    starts = (b == "{" | b == "," | b == ";" | b == "}" | wordPos(b, "static get set async * readonly public private protected abstract declare override") > 0 | b == "#" & wordPos(self~k(j - 2), ". ?.") = 0)
    if \starts & fieldKind == "FIELD" then starts = self~lineAt(j) > self~lineAt(j - 1) & wordPos(b, "= + - * / && || ?? ? : . => |") = 0   -- a field without its ;
    if starts & \self~isWord(j) then do     -- "a b"(x) { }, [a](x) { }
      p = j + 1; if k == "[" then p = self~to(j) + 1
      if self~k(p) == "(" & (k == "[" | k~left(1) == "S" | k~left(1)~dataType("W")) then if self~k(self~to(p) + 1) == "{" then do
        self~funcAt(p, owner, .false)
        j = self~to(p) + 1; iterate
      end
    end
    if \starts | \self~isWord(j) then do; j += 1; iterate; end
    a = self~k(j + 1)
    if a == "?" | a == "!" then a = self~k(j + 2)
    if a == "<" then do t = j + 2 to min(e, j + 40); if self~k(t) == "(" then do; a = "("; leave; end; end
    p = j + 1
    select
      when a == "(" then do
        do while self~k(p) \== "("; p += 1; end
        if k \== "constructor" then do
          if owner == "" then do; d = self~define(j, "PROPERTY"); d~scope = .OodNameScope~new("CLASS", j, j); end
          else d = self~define(j, "METHOD", owner)
        end
        if b == "#" & k \== "constructor" then d~alone = .true
        self~funcAt(p, owner, .false)
        j = self~to(p)
        if self~k(j + 1) == ":" & fieldKind == "FIELD" then do while j < e & self~k(j) \== "{" & self~k(j) \== ";"; j += 1; end   -- (a result's type)
        else j += 1
        iterate
      end
      when a == ":" & fieldKind == "PROPERTY" then do
        d = self~define(j, "PROPERTY", owner); d~scope = .OodNameScope~new("CLASS", j, j)
      end
      when fieldKind == "FIELD" & (a == "=" | a == ":" | a == ";" | a == "}" | self~lineAt(j + 1) > self~lineAt(j)) then do
        if wordPos(k, "static get set async readonly public private protected abstract declare override") = 0 | a == "=" | a == ":" | a == ";" then do
          d = self~define(j, "FIELD", owner); d~type = self~typeFrom(j)
          if b == "#" then d~alone = .true
        end
      end
      otherwise nop                       -- { name }: a use of the name, found as one
    end
    j += 1
  end
::method aClass private
  expose objects
  use strict arg i
  j = i + 1; name = ""
  if self~isName(j) & self~k(j) \== "implements" then do; self~define(j, "CLASS"); name = self~k(j); j += 1; end
  else if self~k(i - 1) == "=" & self~isName(i - 2) then name = self~k(i - 2)
  up = .array~new; depth = 0
  do while j <= self~count & (self~k(j) \== "{" | depth > 0)
    if self~k(j) == "<" then depth += 1
    if self~k(j) == ">" then depth -= 1
    if self~isName(j) & depth <= 0 & wordPos(self~k(j), "implements") = 0 then up~append(self~k(j))
    if self~k(j) == ";" then return
    j += 1
  end
  if name \== "" then self~parents[name] = up
  objects[j] = "CLASS"
  self~addScope("CLASS", j, self~to(j), name)
  self~members(j, name, "FIELD")
/* function name(...) { } */
::method func private
  use strict arg i
  j = i + 1
  if self~k(j) == "*" then j += 1
  name = 0
  if self~isName(j) then do; name = j; j += 1; end
  do while j <= self~count & self~k(j) \== "("; if self~k(j) == "{" | self~k(j) == ";" then return; j += 1; end
  s = self~funcAt(j, "", .false)
  if name = 0 then return
  f = i; if self~k(i - 1) == "async" then f = i - 1
  b = self~k(f - 1)
  statement = (b == "" | wordPos(b, "; { } ) export default else") > 0 | self~lineAt(f) > self~lineAt(f - 1) & wordPos(b, "= ( , : ? => && || return") = 0)
  if statement then self~define(name, "FUNCTION")
  else self~define(name, "FUNCTION", , s)        -- (a function's own name, in an expression, is its own)
/* the scope of a function whose ( is at p, its parameters in it */
::method funcAt private
  expose objects
  use strict arg p, owner, arrow
  q = self~to(p); b = q + 1
  if arrow then do
    do while b <= self~count & self~k(b) \== "=>"; b += 1; end
    b += 1
    e = self~bodyEnd(b)
  end
  else do
    if self~k(b) == ":" then do           -- its result's type
      do while b <= self~count & self~k(b) \== "{" & self~k(b) \== ";"; b += 1; end
    end
    e = q; if self~k(b) == "{" then e = self~to(b)
  end
  if self~k(b) == "{" then objects[b] = "BLOCK"
  s = self~addScope("FUNCTION", p, e, owner)
  s~arrow = arrow
  self~pattern(p + 1, q - 1, "PARAMETER", s)
  return s
::method bodyEnd private                  -- of an arrow: its block, or its expression
  use strict arg b
  if self~k(b) == "{" then return self~to(b)
  return self~expressionEnd(b)
::method expressionEnd private
  use strict arg b
  o = self~in(b)
  if o > 0 then e = self~to(o); else e = self~count + 1
  j = b
  do while j < e
    k = self~k(j)
    if k == "," | k == ";" then return j - 1
    if j > b then if self~lineAt(j) > self~lineAt(j - 1) then if self~endsLine(j) then return j - 1
    if k~length = 1 then if "([{"~pos(k) > 0 then do; j = self~to(j) + 1; iterate; end
    j += 1
  end
  return e - 1
::method endsLine private                 -- does a statement end before this token, which begins a line?
  use strict arg j
  k = self~k(j); b = self~k(j - 1)
  if \self~isWord(j) & k~left(1) \== "S" & k~left(2) \== "nl" & k \== "{" & k \== "}" then return .false
  if wordPos(k, "in instanceof of") > 0 then return .false
  if self~isWord(j - 1) then return wordPos(b, "in of instanceof typeof new delete void return await yield extends const let var async") = 0
  return b~left(1) == "S" | b == ")" | b == "]" | b == "}" | b == "++" | b == "--" | b~left(1)~dataType("W")
::method statementEnd private
  use strict arg b
  if self~k(b) == "{" then return self~to(b)
  if wordPos(self~k(b), "for while if with") > 0 then do
    p = b + 1; if self~k(p) \== "(" then p += 1
    e = self~statementEnd(self~to(p) + 1)
    if self~k(e + 1) == "else" then e = self~statementEnd(e + 2)
    return e
  end
  j = b
  do while j <= self~count
    k = self~k(j)
    if k == ";" then return j
    if k == "}" then return j - 1
    if j > b then if self~lineAt(j) > self~lineAt(j - 1) then if self~endsLine(j) then return j - 1
    if k~length = 1 then if "([{"~pos(k) > 0 then do; j = self~to(j) + 1; iterate; end
    j += 1
  end
  return self~count
::method paren private                    -- ( ... ) => ...
  use strict arg i
  q = self~to(i)
  if self~k(q + 1) == "=>" then do; self~funcAt(i, "", .true); return; end
  if self~k(q + 1) \== ":" then return    -- (a, b): type => ...
  if self~k(i - 1) == ")" | self~isName(i - 1) then return
  do j = q + 2 to min(q + 12, self~count)
    if self~k(j) == "=>" then do; self~funcAt(i, "", .true); return; end
    if wordPos(self~k(j), "; { } , =") > 0 then return
  end
/* const a = 1, { b, c: d } = e */
::method declaration private
  use strict arg i
  where = "HERE"; if self~k(i) == "var" then where = "FUNCTION"
  o = self~in(i); j = i + 1
  e = self~count; if o > 0 then e = self~to(o) - 1
  do while j <= e
    a = j
    if self~k(j) == "{" | self~k(j) == "[" then j = self~to(j) + 1; else j += 1
    from = self~requires(j)
    self~pattern(a, j - 1, "VARIABLE", where, from)
    do while j <= e                       -- to the next one of this declaration
      k = self~k(j)
      if k == "," then leave
      if k == ";" | k == "of" | k == "in" & self~isWord(j - 1) then return
      if self~lineAt(j) > self~lineAt(j - 1) then if self~endsLine(j) then return
      if k~length = 1 then if "([{"~pos(k) > 0 then do; j = self~to(j) + 1; iterate; end
      if k == "=>" then do; j = self~bodyEnd(j + 1) + 1; iterate; end
      j += 1
    end
    j += 1
  end
::method requires private                 -- = require("x"): "x"
  use strict arg j
  if self~k(j) \== "=" then return ""
  j += 1; if self~k(j) == "await" then j += 1
  if (self~k(j) == "require" | self~k(j) == "import") & self~k(j + 1) == "(" & self~k(j + 2)~left(1) == "S" then return unquoted(self~k(j + 2))
  return ""
/* a name, { a, b: c, d = 1, ...e }, [a, b], and parameters with a comma between */
::method pattern private
  expose objects
  use strict arg a, b, kind, where, from = ""
  j = a
  do while j <= b
    k = self~k(j)
    select
      when k == "{" | k == "[" then do
        objects[j] = "PATTERN"
        e = self~to(j) - 1; i = j + 1; depth0 = j
        do while i <= e
          if self~k(i) == "..." then do; i += 1; iterate; end
          if k == "{" & self~k(i) == "[" then i = self~to(i)                 -- [a]: b
          if k == "{" & self~k(i + 1) == ":" then do        -- key: pattern
            was = self~k(i); i += 2
            s = i; if self~k(i) == "{" | self~k(i) == "[" then i = self~to(i)
            d = self~pattern(s, i, kind, where, "")
            if from \== "" & d \== .nil then do; d~kind = "IMPORT"; d~from = from; d~was = was; end
          end
          else if self~k(i) == "{" | self~k(i) == "[" then do; self~pattern(i, self~to(i), kind, where, ""); i = self~to(i); end
          else if self~isName(i) then do
            d = self~define(i, kind, , where)
            if from \== "" then do; d~kind = "IMPORT"; d~from = from; end
          end
          i = self~nextComma(i, e) + 1
        end
        j = self~to(j) + 1
        last = .nil
      end
      when k == "..." then do; j += 1; iterate; end
      when wordPos(k, "public private protected readonly") > 0 & self~isWord(j + 1) then do; j += 1; iterate; end
      when k == "@" then do; j += 2; iterate; end
      when self~isName(j) then do
        last = self~define(j, kind, , where)
        last~type = self~typeFrom(j)
        if from \== "" then do; last~kind = "IMPORT"; last~from = from; last~was = "*"; end
        j += 1
      end
      otherwise do; last = .nil; j += 1; end
    end
    j = self~nextComma(j, b) + 1
  end
  if var("LAST") then return last
  return .nil
::method nextComma private
  use strict arg j, e
  typed = .false; deep = 0                -- (the commas of a type: Map<string, number>)
  do while j <= e
    k = self~k(j)
    if k == "," & deep <= 0 then return j
    if k == ":" then typed = .true
    if k == "=" then do; typed = .false; deep = 0; end
    if typed then deep += k~countStr("<") - k~countStr(">")
    if k~length = 1 then if "([{"~pos(k) > 0 then do; j = self~to(j) + 1; iterate; end
    j += 1
  end
  return e + 1
::method typeFrom private                 -- name: Shop  or  name = new Shop(
  use strict arg j
  a = j + 1; if self~k(a) == "?" | self~k(a) == "!" then a += 1
  if self~k(a) == ":" & self~isName(a + 1) then do
    if wordPos(self~k(a + 2), ", ) ; = }") > 0 | self~k(a + 2) == "" | self~lineAt(a + 2) > self~lineAt(a + 1) then return self~k(a + 1)
    return ""
  end
  if self~k(a) \== "=" then return ""
  if self~k(a + 1) == "new" & self~isName(a + 2) & self~k(a + 3) == "(" then do
    x = self~k(self~to(a + 3) + 1)
    if x \== "." & x \== "?." then return self~k(a + 2)
  end
  if self~k(a + 1) == "{" then return self~k(j)"{}"
  return ""
::method imports private
  use strict arg i
  if self~k(i + 1) == "(" | self~k(i + 1) == "." then return
  self~isModule = .true
  e = i
  do while e <= self~count; if self~k(e)~left(1) == "S" then leave; if self~k(e) == ";" then return; e += 1; end
  from = unquoted(self~k(e))
  j = i + 1
  do while j < e
    k = self~k(j)
    if k == "from" & j = e - 1 then leave
    if k == "type" & self~isWord(j + 1) & self~k(j + 1) \== "from" then do; j += 1; iterate; end
    if self~isName(j) then do
      inner = (self~k(self~in(j)) == "{")
      if self~k(j + 1) == "as" then do
        d = self~define(j + 2, "IMPORT", , "FILE"); d~was = k
        j += 3
      end
      else do
        d = self~define(j, "IMPORT", , "FILE")
        if k \== "*" & \inner then d~was = "*"      -- (the default: not by its name)
        j += 1
      end
      d~from = from
      iterate
    end
    if k == "*" & self~k(j + 1) == "as" then do
      d = self~define(j + 2, "IMPORT", , "FILE"); d~was = "*"; d~from = from
      j += 3; iterate
    end
    j += 1
  end
/* this.x = in a class's methods: its fields */
::method thisFields private
  beside = .OodNameScope~new("CLASS", 0, 0)
  do i = 1 to self~count
    if self~k(i) \== "this" | self~k(i + 1) \== "." | self~k(i + 3) \== "=" | \self~isWord(i + 2) then iterate
    d = self~define(i + 2, "THIS"); d~scope = beside        -- (no bare name)
  end
::method settle private
  self~settle:super
  seen = .set~new; kept = .array~new
  do d over self~defs; if d~owner \== "" then seen~put(d~owner d~name); end
  do d over self~defs
    if d~kind \== "THIS" then do; kept~append(d); iterate; end
    c = self~classAround(d~tok, .true)
    if c == "" then iterate
    if seen~hasIndex(c d~name) then iterate
    seen~put(c d~name)
    d~kind = "FIELD"; d~owner = c; d~type = self~typeFrom(d~tok)
    kept~append(d)
  end
  self~defs~empty; self~defs~appendAll(kept)
/* ---- uses ---- */
::method say
  expose objects
  use strict arg u
  i = u~tok
  b = self~k(i - 1); a = self~k(i + 1)
  if b == "#" & wordPos(self~k(i - 2), ". ?.") > 0 then b = "."
  if u~how == "DEFINED" then do
    if u~def~isMember then return
    o = self~in(i)                        -- const { total } = shop: the name there, too
    if self~k(o) == "{" & objects[o] == "PATTERN" then if b \== ":" & b \== "..." then u~short = self~shortOf(i, u~def)
    return
  end
  if b == "." | b == "?." then do
    u~how = "MEMBER"
    u~cls = self~objectOf(i - 1)
    if self~k(i - 1) == "#" then u~cls = self~objectOf(i - 2)
    u~self = (self~k(i - 2) == "this" | self~k(i - 3) == "this" & self~k(i - 1) == "#")
    return
  end
  o = self~in(i)
  inObject = .false
  if self~k(o) == "{" then inObject = (objects[o] == "OBJECT" | objects[o] == "PATTERN")
  if inObject & a == ":" & "{,"~pos(b) > 0 then do; u~how = "KEY"; u~cls = "?"; return; end
  if a == "as" & self~k(o - 1) == "import" then do; u~how = "IMPORTED"; return; end
  if a == "(" then u~how = "CALLED"
  u~def = self~resolve(u~name, i)
  if inObject & "{,"~pos(b) > 0 & wordPos(a, ", } =") > 0 then if objects[o] == "OBJECT" then u~short = "1"
  if a == ":" & wordPos(b, "; { }") > 0 then u~how = ""          -- a label
  if wordPos(b, "break continue") > 0 & self~lineAt(i) = self~lineAt(i - 1) then u~how = ""
  if b == "as" & self~k(i - 2) \== "" & self~k(o) == "{" & self~k(o - 1) == "export" then u~how = ""   -- (the name outside)
::method shortOf private
  use strict arg i, d
  if d~kind == "IMPORT" then return ""    -- (renamed where it comes from, and here with it)
  return "1"
::method objectOf private                 -- the class of what stands before the . at i
  use strict arg i
  o = i - 1; k = self~k(o)
  select
    when k == "this" | k == "super" then do
      c = self~classAround(o, .true)
      if c == "" then return "?"
      return c
    end
    when k == ")" then do
      p = self~to(o)
      if self~isName(p - 1) & self~k(p - 2) == "new" then return self~k(p - 1)
      if p > 1 then if self~k(p + 1) == "new" & self~isName(p + 2) & self~k(p + 3) == "(" & self~to(p + 3) = o - 1 then return self~k(p + 2)
    end
    when k == "prototype" & self~k(o - 1) == "." & self~isName(o - 2) then return self~k(o - 2)
    when self~isName(o) then do
      b = self~k(o - 1)
      if b == "." then do
        if self~k(o - 2) \== "this" then return "?"
        c = self~classAround(o, .true)
        do d over self~defs; if d~name == k & d~owner == c & d~type \== "" then return self~fieldType(d); end
        return "?"
      end
      if b == "?." | b == "#" then return "?"
      return self~classOfName(k, o)
    end
    otherwise nop
  end
  return "?"
::method fieldType private                -- this.shop = new Shop() and nothing else in the class
  use strict arg d
  do i = 3 to self~count
    if self~k(i) == d~name & i \= d~tok & self~k(i + 1) == "=" & self~k(i - 1) == "." then return "?"
  end
  return d~type

::routine unquoted
  use strict arg k
  return k~substr(3, max(0, k~length - 3))

::requires "OodNames.cls"
