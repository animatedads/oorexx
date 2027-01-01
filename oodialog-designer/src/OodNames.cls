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

/* OodNames.cls -- what the names of a program mean, for the languages that are
   not Rexx: C, C++, C#, Java; JavaScript and TypeScript; Python; SQL; COBOL; JCL.
   A text is read by OodSource into tokens; a reader for its language finds the
   definitions and how far each can be seen, and a use finds its definition by that.
     n = oodNamesOf("python", text)     -- an OodNames; .nil: no reader for it
     n~defs                             -- OodName: name, kind, owner, line, col
     n~useAt(line, col)                 -- the OodNameUse there, or .nil
     n~usesOf("total")                  -- each with how it is used, and its definition when it is in this text
   Several texts together, and renaming: OodNameIndex.cls.
   This is a reading, not a compiler: it knows no macros, no build, and of types only
   what stands there.  The rule when a case is unclear: the use says "?", and the person
   is asked.
   Design: docs/FINDING.md ("Names in other languages").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* A definition.  kind: CLASS TYPE FUNCTION METHOD FIELD PROPERTY VARIABLE PARAMETER
   CONSTANT IMPORT LABEL; TABLE COLUMN VIEW PROCEDURE INDEX; PROGRAM SECTION PARAGRAPH
   DATA FILE; JOB STEP DD PROC SYMBOL.  tok 0: it has no place of its own. */
::class OodName public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute name
::attribute kind
::attribute owner                         -- the class (or table) it belongs to, or ""
::attribute tok
::attribute line
::attribute col
::attribute scope                         -- the OodNameScope it can be seen in
::attribute type                          -- the class its value is of, where the text says so, or ""
::attribute from                          -- an import: what from; ""
::attribute was                           -- an import: its name there, when it is another one; ""
::attribute given                         -- an import: its name here is written there (import a as b)
::attribute alone                         -- not to be seen outside its text (static, #private)
::method init
  expose name kind owner tok line col scope type from was given alone
  use strict arg name, kind, tok, line, col, owner = ""
  scope = .nil; type = ""; from = ""; was = ""; given = .false; alone = .false
::method isMember
  expose kind owner
  return owner \== "" & wordPos(kind, "METHOD FIELD PROPERTY CONSTANT COLUMN") > 0
::method isLocal                          -- to be seen only in a part of its text
  expose scope
  if scope == .nil then return .false
  return wordPos(scope~kind, "FILE CLASS") = 0
::method string
  expose name kind owner
  t = kind~lower name
  if owner \== "" then t = t "of" owner~changeStr("{}", "")
  return t

/* Where names can be seen: tokens from to to.  kind FILE CLASS FUNCTION BLOCK. */
::class OodNameScope public
::attribute kind
::attribute a
::attribute b
::attribute owner                         -- a class's name; a method's class
::attribute arrow                         -- a function that has its "this" from outside
::attribute head                          -- where its head ends: what a parameter is given there is from outside (Python); 0: that is nothing special
::attribute outA                          -- tokens in it that are read from outside: what the first for of [x for x in y] goes over
::attribute outB
::attribute up
::attribute names
::method init
  expose kind a b owner arrow head outA outB up names
  use strict arg kind, a, b, owner = ""
  arrow = .false; head = 0; outA = 0; outB = 0; up = .nil; names = .directory~new

/* A use.  how: DEFINED, CALLED, MEMBER (after . or ->), NAMED, KEYWORD (f(name=1)), KEY, IN A STRING.
   def: its definition in this text or .nil.  cls: of a member, whose: a class's name, "?" when the
   text does not say; of a bare name, the class it stands in, where that may be meant.
   short: { name } that stands for name: name. */
::class OodNameUse public
::attribute name
::attribute tok
::attribute line
::attribute col
::attribute len
::attribute how
::attribute def
::attribute cls
::attribute self                          -- by this or self
::attribute short
::attribute called                        -- a ( follows it
::attribute call                          -- KEYWORD: the function that is called
::method init
  expose name tok line col len how def cls self short call called
  use strict arg name, tok, line, col, len
  how = "NAMED"; def = .nil; cls = ""; self = .false; short = ""; call = ""; called = .false

::class OodNames public
::attribute kind get
::attribute source get
::attribute defs get
::attribute parents get                   -- class -> .array of the classes it inherits from
::attribute spaces                        -- C++ and C#: the namespaces it has
::attribute isModule                      -- it has imports or exports: its names are its own
::method init
  expose kind source defs parents isModule key line col len n scopes extras file folds
  use strict arg kind, source
  key = source~key; line = source~line; col = source~col; len = source~len
  n = key~items
  defs = .array~new; parents = .directory~new; isModule = .false; self~spaces = .set~new; extras = .array~new
  file = .OodNameScope~new("FILE", 0, n + 1)
  scopes = .array~of(file)
  folds = wordPos(kind, "sql cobol jcl") > 0
  self~pair
  self~read
  self~settle
::method foldsCase
  expose folds
  return folds
::method read abstract

/* ---- for the readers ---- */
::method pair private                     -- each bracket's partner, and the bracket each token stands in (0: none)
  expose key n match encl
  match = .array~new(n); encl = .array~new(n)
  open = .array~new
  do i = 1 to n
    k = key[i]
    match[i] = 0
    if k~length = 1 then if ")]}"~pos(k) > 0 then do
      want = "([{"~substr(")]}"~pos(k), 1)
      do j = open~items to 1 by -1; if key[open[j]] == want then leave; end
      if j > 0 then do
        match[i] = open[j]; match[open[j]] = i
        do while open~items >= j; open~delete(open~items); end
      end
    end
    if open~items > 0 then encl[i] = open[open~items]; else encl[i] = 0
    if k~length = 1 then if "([{"~pos(k) > 0 then open~append(i)
  end
  do j over open; match[j] = n + 1; end   -- (one that nobody closes goes to the end)
::method k                                -- a token, "" beyond the ends
  expose key n
  use strict arg i
  if i < 1 | i > n then return ""
  return key[i]
::method to                               -- a bracket's partner
  expose match n
  use strict arg i
  if i < 1 | i > n then return n + 1
  return match[i]
::method in
  expose encl n
  use strict arg i
  if i < 1 | i > n then return 0
  return encl[i]
::method count
  expose n
  return n
::method lineAt
  expose line n
  use strict arg i
  if i < 1 then return 0
  return line[min(i, n)]
::method isWord                           -- a name or a keyword, and no string (a string's token is longer than what it stands for)
  expose key len n
  use strict arg i
  if i < 1 | i > n then return .false
  k = key[i]
  if k~length \= len[i] | len[i] = 0 then return .false
  c = k~left(1)
  return c~dataType("M") | c == "_" | c == "$" | c == "@" | c >> "7F"x
::method isName
  expose key
  use strict arg i
  if \self~isWord(i) then return .false
  return \self~reserved~hasIndex(key[i])
::method reserved                         -- a set of words that are no names
  return .directory~new
::method define                           -- where: "HERE", "FUNCTION" (the function round it), "FILE", or a scope
  expose defs line col
  use strict arg i, kind, owner = "", where = "HERE"
  d = .OodName~new(self~written(i), kind, i, line[i], col[i], owner)
  d~scope = where
  defs~append(d)
  return d
::method written                          -- a token as it stands there (SQL's and COBOL's are kept in capitals)
  expose key line col len folds
  use strict arg i
  if \folds then return key[i]
  return self~source~lines[line[i]]~substr(col[i], len[i])
::method addScope
  expose scopes n
  use strict arg kind, a, b, owner = ""
  s = .OodNameScope~new(kind, a, min(b, n + 1), owner)
  scopes~append(s)
  return s
::method scopesNow
  expose scopes
  return scopes
::method extraDefined                     -- a definition inside a token
  expose extras
  use strict arg d, line, at
  extras~append(.array~of(d~name, d~tok, line, at, "DEFINED", d, ""))
::method addExtra
  expose extras
  use strict arg name, tok, line, at, before, obj
  extras~append(.array~of(name, tok, line, at, before, obj, ""))
::method extraBut                         -- without some words
  expose extras
  use strict arg tok, line, at, text, words
  a = extras~items
  self~extra(tok, line, at, text)
  do i = extras~items to a + 1 by -1
    if wordPos(extras[i][1], words) > 0 then extras~delete(i)
  end
/* names inside a token: a preprocessor's line, JCL's operands */
::method extra
  expose extras
  use strict arg tok, line, at, text      -- at: the column text starts in
  word = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_$" || xrange("80"x, "FF"x)
  i = 1; before = ""; obj = ""
  do while i <= text~length
    c = text~substr(i, 1)
    select
      when c == " " | c == "09"x then i += 1
      when c == '"' | c == "'" then do
        e = text~pos(c, i + 1); if e = 0 then e = text~length
        before = "S"; obj = ""; i = e + 1
      end
      when word~pos(c) > 0 then do
        e = text~verify(word, "N", i); if e = 0 then e = text~length + 1
        w = text~substr(i, e - i)
        if \c~dataType("W") then extras~append(.array~of(w, tok, line, at + i - 1, before, obj, text~substr(e)~strip("L")~left(1)))
        obj = w; before = "W"; i = e
      end
      otherwise do
        if c == ">" & before == "-" then c = "."
        before = c; i += 1
      end
    end
  end
/* ---- after reading: which scope each token is in, and the definitions put into theirs ---- */
::method settle private
  expose scopes defs n scopeOf file
  order = scopes~stableSortWith(.OodScopeOrder~new)
  scopeOf = .array~new(n)
  stack = .array~of(order[1]); s = 2
  do i = 1 to n
    do while stack~items > 1; if stack[stack~items]~b >= i then leave; stack~delete(stack~items); end
    do while s <= order~items
      if order[s]~a > i then leave
      if order[s]~b >= i then do; order[s]~up = stack[stack~items]; stack~append(order[s]); end
      s += 1
    end
    scopeOf[i] = stack[stack~items]
  end
  do d over defs
    w = d~scope
    if w~isA(.String) then do
      if d~tok = 0 | w == "FILE" then s = file
      else s = scopeOf[d~tok]
      if w == "FUNCTION" then do while s~kind == "BLOCK" & s~up \== .nil; s = s~up; end
      if w == "OUT" then if s~up \== .nil then s = s~up
      d~scope = s
    end
    nm = self~fold(d~name)
    if d~isMember & d~scope~kind \== "CLASS" & d~kind \== "CONSTANT" then iterate   -- (to be reached by its class only)
    if \d~scope~names~hasIndex(nm) then d~scope~names[nm] = d
  end
::method fold
  expose folds
  use strict arg t
  if folds then return t~upper
  return t
::method scopeAt
  expose scopeOf file n
  use strict arg i
  if i < 1 | i > n then return file
  return scopeOf[i]
::method seesLater                        -- may a name be used in its scope before it is defined?
  return .true
::method classNamesSeen                   -- is a class's member seen by its bare name inside the class?
  return .false
::method classBodySeen                    -- or in the class's own lines, outside its methods?
  return .true
/* the definition a bare name at a token has, or .nil */
::method resolve
  use strict arg name, tok
  nm = self~fold(name)
  s = self~scopeAt(tok); first = .true
  do while s~head > 0 & s~head >= tok | s~outA > 0 & tok >= s~outA & tok <= s~outB; s = s~up; end
  do while s \== .nil
    if s~names~hasIndex(nm) then do
      d = s~names[nm]; good = .true
      if s~kind == "CLASS" then good = self~classNamesSeen | (first & self~classBodySeen)
      if s~kind \== "CLASS" & s~kind \== "FILE" & \self~seesLater then good = d~tok <= tok
      if good then return d
    end
    first = .false
    s = s~up
  end
  return .nil
::method classAround                      -- the class a token stands in; thisOnly: whose "this" it has there
  use strict arg tok, thisOnly = .false
  s = self~scopeAt(tok)
  do while s \== .nil
    if s~owner \== "" then return s~owner
    if thisOnly & s~kind == "FUNCTION" & \s~arrow then return ""
    s = s~up
  end
  return ""
/* ---- uses ---- */
::method usesOf
  expose key line col len extras n folds kind
  use strict arg name
  out = .array~new
  nm = self~fold(name)
  defined = .directory~new
  do d over self~defs; if self~fold(d~name) == nm & d~tok > 0 then defined[d~tok] = d; end
  size = name~length
  do i over self~positions(nm)
    if \self~isName(i) then iterate
    u = .OodNameUse~new(key[i], i, line[i], col[i], len[i])
    if i < n then u~called = (key[i + 1] == "(")
    if defined~hasIndex(i) then do; u~how = "DEFINED"; u~def = self~whole(defined[i]); end
    self~say(u)
    if u~how \== "" then out~append(u)
  end
  do x over extras
    if self~fold(x[1]) \== nm then iterate
    u = .OodNameUse~new(x[1], x[2], x[3], x[4], size)
    if x[5] == "DEFINED" then do; u~how = "DEFINED"; u~def = self~whole(x[6]); end
    else self~sayExtra(u, x[5], x[6], x[7])
    if u~how \== "" then out~append(u)
  end
  do i = 1 to n                           -- a string that reads so, as a whole
    if len[i] \= size + 2 then iterate
    if key[i]~length \= size + 3 | key[i]~left(1) \== "S" then iterate
    if ('"`' || "'")~pos(key[i]~substr(2, 1)) = 0 then iterate
    if self~fold(key[i]~substr(3, size)) \== nm then iterate
    u = .OodNameUse~new(key[i]~substr(3, size), i, line[i], col[i] + 1, size)
    u~how = "IN A STRING"
    self~sayString(u)
    if u~how \== "" then out~append(u)
  end
  if kind == "c" then do i = 1 to n - 2   -- (a C string is a token for each word)
    if key[i] == '"' & key[i + 1] == '"'nm & key[i + 2] == '"' then do
      u = .OodNameUse~new(name, i + 1, line[i + 1], col[i + 1], size); u~how = "IN A STRING"; out~append(u)
    end
  end
  return out~sortWith(.OodUseOrder~new)
::method positions private                -- where a token is
  expose key n at
  use strict arg nm
  if \var("AT") then do
    at = .directory~new
    do i = 1 to n
      k = key[i]
      if \at~hasIndex(k) then at[k] = .array~new
      at[k]~append(i)
    end
  end
  if at~hasIndex(nm) then return at[nm]
  return .array~new
::method whole                            -- a name defined twice in one scope is one name: the first
  use strict arg d
  if d~isMember then return d
  f = d~scope~names[self~fold(d~name)]
  if f == .nil then return d
  return f
::method useAt
  expose key line col len extras
  use strict arg l, c
  f = self~source~firstOf(l)
  do i = f to key~items
    if line[i] > l then leave
    if c >= col[i] & c <= col[i] + len[i] then if self~isName(i) then do u over self~usesOf(key[i])
      if u~line = l & u~col = col[i] then return u
    end
  end
  do x over extras
    if x[3] = l & c >= x[4] & c <= x[4] + x[1]~length then do u over self~usesOf(x[1])
      if u~line = l & u~col = x[4] then return u
    end
  end
  return .nil
::method touchesString                    -- the f of f"..."
  expose key line col len n
  use strict arg i
  if i >= n then return .false
  return line[i] = line[i + 1] & col[i] + len[i] = col[i + 1] & (key[i + 1]~left(1) == '"' | key[i + 1]~length > len[i + 1] & wordPos(key[i + 1]~left(2), "S' S""") > 0)
::method say                              -- how a token is used (u~how "": it is no use of a name)
  use strict arg u
  i = u~tok
  if u~how == "DEFINED" then return
  if self~k(i + 1) == "(" then u~how = "CALLED"
  u~def = self~resolve(u~name, i)
  if self~classNamesSeen then u~cls = self~classAround(i)
::method sayExtra
  use strict arg u, before, obj, after
  if before == "." then do
    u~how = "MEMBER"; u~cls = "?"
    if obj == "this" | obj == "self" then do; c = self~classAround(u~tok, .true); if c \== "" then do; u~cls = c; u~self = .true; end; end
    else if obj \== "" then u~cls = self~classOfName(obj, u~tok)
    return
  end
  if after == "(" then u~how = "CALLED"
  u~def = self~resolve(u~name, u~tok)
  if self~classNamesSeen then u~cls = self~classAround(u~tok)
::method sayString
  use strict arg u
/* the class of what a name holds: where the text says it, else "?" */
::method classOfName
  use strict arg name, tok
  d = self~resolve(name, tok)
  if d == .nil then return name           -- (perhaps a class of another text: who asks knows them all)
  select
    when wordPos(d~kind, "CLASS TYPE") > 0 then return d~name
    when d~kind == "IMPORT" then if d~was == "*" then return "module:"d~from; else if d~was \== "" then return d~was; else return d~name
    when d~type \== "" then if self~onlyOnce(d) then return d~type
    otherwise nop
  end
  return "?"
::method onlyOnce                         -- a variable whose type is known from what it is given is given nothing else
  expose key n once
  use strict arg d
  if \var("ONCE") then once = .identityTable~new
  if once~hasIndex(d) then return once[d]
  good = .true
  do i over self~positions(self~fold(d~name))
    if i = d~tok then iterate
    if self~k(i + 1) \== "=" then iterate
    if wordPos(self~k(i - 1), ". -> ?.") > 0 then iterate
    if self~resolve(d~name, i) == d then do; good = .false; leave; end
  end
  once[d] = good
  return good

::class OodScopeOrder subclass Comparator
::method compare
  use strict arg x, y
  if x~a \= y~a then return sign(x~a - y~a)
  return sign(y~b - x~b)
::class OodUseOrder subclass Comparator
::method compare
  use strict arg x, y
  if x~line \= y~line then return sign(x~line - y~line)
  return sign(x~col - y~col)

/* ---- the readers ---- */
::routine oodNamesKind public             -- the reader a file needs, "" when there is none
  use strict arg label, text = ""
  k = oodSourceKind(label, text)
  if k == "c" then if wordPos(label~substr(label~lastPos(".") + 1)~lower, "m mm") > 0 then return ""   -- (Objective-C's messages are not read)
  if wordPos(k, "c java javascript python sql cobol jcl") = 0 then return ""
  return k
::routine oodNamesOf public               -- read, or one of the last forty
  use strict arg kind, text
  kept = .context~package~local~oodNamesKept
  if kept == .nil then do; kept = .array~new; .context~package~local~oodNamesKept = kept; end
  do i = 1 to kept~items
    if kept[i][1] == kind then if kept[i][2] == text then return kept[i][3]
  end
  readers = .context~package~local~oodNamesReaders
  if readers == .nil then return .nil
  if \readers~hasIndex(kind) then return .nil
  n = readers[kind]~new(kind, oodSourceOf(kind, text))
  kept~append(.array~of(kind, text, n))
  if kept~items > 40 then kept~delete(1)
  return n
::routine oodNamesReader public           -- a reader makes itself known: call oodNamesReader .itsClass, "c", "java"
  use arg class
  readers = .context~package~local~oodNamesReaders
  if readers == .nil then do; readers = .directory~new; .context~package~local~oodNamesReaders = readers; end
  do i = 2 to arg(); readers[arg(i)] = class; end
  return 0

::requires "OodSource.cls"
