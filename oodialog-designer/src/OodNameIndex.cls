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

/* OodNameIndex.cls -- the names of several texts in other languages than Rexx
   together: what the name at a caret is, where it is defined, where it is used, and
   renaming it.
     x = .OodNameIndex~new(places)
     e = x~entities(place, line, column)    -- what the name there may mean, the likeliest first: OodNameEntity
     x~uses(e[1])                           -- OodRenameUse: hit, chosen, why
     r = .OodNameRename~new(x, e[1]);  r~check(new);  r~apply(new);  r~undo       -- as OodRename
   Only texts of the caret's own language are looked at.
   Design: docs/FINDING.md ("Names in other languages").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* What a name means.  reach: LOCAL (a part of its text), FILE (its text, and what takes it from there),
   MEMBER (a class's or a table's), SHARED (a table, a program: every text). */
::class OodNameEntity public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute name
::attribute reach
::attribute def                           -- the OodName
::attribute place
::attribute owner
::method init
  expose name reach def place owner
  use strict arg name, reach, def, place, owner = ""
::method string
  expose def place
  return def~string "("place~label":" def~line")"

::class OodNameIndex public
::attribute places get
::method init
  expose places read
  use strict arg places
  read = .identityTable~new
::method kindOf class                     -- the reader a place's text needs, "" when it is Rexx, or none
  use strict arg p
  if p~isRexx | p~kind == "CODE" then return ""
  k = ""; l = p~label
  if wordPos(l~substr(l~lastPos(".") + 1)~lower, "m mm") > 0 & l~pos(".") > 0 then return ""        -- (Objective-C)
  if p~hasMethod("LANG") then k = langKind(p~lang)
  if k == "" then do
    t = ""
    if l~pos(".") = 0 then t = p~text
    k = oodNamesKind(l, t)
  end
  return k
::method names                            -- a place's OodNames, or .nil
  expose read
  use strict arg p
  if read~hasIndex(p) then return read[p]
  n = .nil
  signal on syntax name unread
  k = self~class~kindOf(p)
  if k \== "" then n = oodNamesOf(k, p~text)
unread:
  read[p] = n
  return n
::method sameKind private                 -- the places in one language, the one asked from first
  expose places
  use strict arg place
  k = self~class~kindOf(place)
  out = .array~of(place)
  do p over places
    if p == place then iterate
    if self~class~kindOf(p) == k then out~append(p)
  end
  return out
::method has private                      -- is a name in a text at all?
  use strict arg p, name
  signal on syntax name no
  return p~text~caselessPos(name) > 0
no:
  return .false
/* ---- what a name is ---- */
::method useAt
  use strict arg place, line, column
  n = self~names(place)
  if n == .nil then return .nil
  return n~useAt(line, column)
::method entities
  use strict arg place, line, column
  out = .array~new
  n = self~names(place)
  if n == .nil then return out
  u = n~useAt(line, column)
  if u == .nil then return out
  near = self~sameKind(place)
  self~readParents(near, place)
  self~settled(n, u)
  if u~how == "KEYWORD" then do           -- f(name=1): f's parameter
    do e over self~parameters(near, u); out~append(e); end
    return out
  end
  d = u~def
  if d \== .nil then if d~kind == "METHOD" & d~name == d~owner then do        -- a constructor: its class
    do p over near
      m = self~names(p); if m == .nil then iterate
      do x over m~defs; if x~kind == "CLASS" & x~name == d~name then do; out~append(self~entityOf(x, p)); return out; end; end
    end
  end
  if u~how == "IMPORTED" then do x over n~defs; if x~tok = u~tok + 2 then d = x; end
  if d \== .nil then if d~kind == "IMPORT" then do       -- what it is where it comes from
    was = d~was; if was == "" then was = d~name
    if was == "*" then do                 -- a module, by its name here
      out~append(.OodNameEntity~new(d~name, "FILE", d, place)); return out
    end
    if d~was \== "" & d~was \== d~name & u~how \== "IMPORTED" then do       -- import total as t: t is a name of its own
      out~append(.OodNameEntity~new(d~name, "FILE", d, place)); return out
    end
    from = self~moduleOf(near, d~from)
    if from \== .nil then do x over self~names(from)~defs
      if x~name == was & \x~isMember & \x~isLocal then do; out~append(.OodNameEntity~new(was, "FILE", x, from)); leave; end
    end
    if out~items = 0 & u~how \== "IMPORTED" then out~append(.OodNameEntity~new(d~name, "FILE", d, place))     -- from outside these texts
    return out
  end
  if d \== .nil then if \d~isMember then do
    c = self~memberAround(near, u, d)     -- a class's own member comes before what stands outside the class
    if c \== .nil then out~append(c)
    out~append(self~entityOf(d, place))
    return out
  end
  if d \== .nil then do; out~append(self~entityOf(d, place)); return out; end
  if u~cls~left(7) == "module:" then do
    from = self~moduleOf(near, u~cls~substr(8))
    if from \== .nil then do x over self~names(from)~defs; if x~name == u~name & \x~isMember & \x~isLocal then return .array~of(.OodNameEntity~new(u~name, "FILE", x, from)); end
  end
  first = .array~new; rest = .array~new
  do p over near                          -- not in this text: everything of that name that can be seen from it
    if \self~has(p, u~name) then iterate
    m = self~names(p); if m == .nil then iterate
    do x over m~defs
      if m~fold(x~name) \== m~fold(u~name) | x~kind == "IMPORT" then iterate
      if x~isMember then do
        known = u~cls \== "" & u~cls~left(1) \== "?"
        if self~owns(u~cls, x~owner) then first~append(self~entityOf(x, p))
        else if \known & (u~how == "MEMBER" | u~how == "KEY") then rest~append(self~entityOf(x, p))
        else if known & \self~isClass(u~cls) & u~how == "MEMBER" then rest~append(self~entityOf(x, p))
      end
      else if \x~isLocal & u~how \== "MEMBER" & u~how \== "KEY" & \(x~alone & p \== place) then first~append(self~entityOf(x, p))
      else if p == place & u~cls == "?" & \x~isMember then rest~append(self~entityOf(x, p))
    end
  end
  seen = .set~new
  do e over first~~appendAll(rest)        -- (a method's other definitions in its family are the same one)
    k = e~reach e~owner e~name; if e~reach \== "MEMBER" then k = k e~place~identityHash e~def~line
    if seen~hasIndex(k) then iterate
    seen~put(k); out~append(e)
  end
  return out
::method entityOf
  use strict arg d, place
  if d~isMember | d~kind == "PROPERTY" then return .OodNameEntity~new(d~name, "MEMBER", d, place, d~owner)
  if wordPos(d~kind, "TABLE VIEW INDEX PROCEDURE PROGRAM") > 0 then return .OodNameEntity~new(d~name, "SHARED", d, place)
  if d~isLocal then return .OodNameEntity~new(d~name, "LOCAL", d, place)
  return .OodNameEntity~new(d~name, "FILE", d, place)
::method memberAround private
  use strict arg near, u, d
  if d~isLocal | u~cls == "" | u~cls~left(1) == "?" | u~how == "DEFINED" then return .nil
  do p over near
    if \self~has(p, u~name) then iterate
    m = self~names(p); if m == .nil then iterate
    do x over m~defs; if x~isMember & x~name == u~name then if self~related(x~owner, u~cls) then return self~entityOf(x, p); end
  end
  return .nil
::method parameters private
  use strict arg near, u
  out = .array~new
  f = u~call~strip("L", ".")
  do p over near
    if \self~has(p, f) then iterate
    m = self~names(p); if m == .nil then iterate
    do x over m~defs
      if x~kind \== "PARAMETER" | x~name \== u~name then iterate
      if self~functionOf(m, x) == f | (self~functionOf(m, x) == "__init__" & self~classOfParameter(m, x) == f) then out~append(self~entityOf(x, p))
    end
  end
  return out
::method functionOf private               -- the name of the function whose parameter it is
  use strict arg m, d
  return m~k(d~scope~a - 1)
::method classOfParameter private
  use strict arg m, d
  s = d~scope~up
  if s == .nil then return ""
  return s~owner
/* ---- classes ---- */
::method readParents private
  expose parents classes spaces whole
  use strict arg near, place
  parents = .directory~new; classes = .directory~new; spaces = .set~new; whole = .set~new
  do p over near
    m = self~names(p); if m == .nil then iterate
    spaces~putAll(m~spaces)
    do c over m~parents
      if \parents~hasIndex(c) then parents[c] = .array~new
      do b over m~parents[c]; parents[c]~append(self~real(m, b)); end
    end
    do d over m~defs
      if d~kind == "CLASS" then whole~put(d~name)
      if d~kind == "CLASS" then classes[m~fold(d~name)] = 1
      if d~owner \== "" then classes[d~owner] = 1
    end
  end
::method settled private                  -- a use, with what only the texts together tell
  expose spaces
  use strict arg m, u
  u~cls = self~real(m, u~cls)
  if u~how == "MEMBER" & u~cls \== "" then if spaces~hasIndex(u~cls) then do      -- till::Shop
    u~how = "NAMED"; u~cls = ""
    u~def = m~resolve(u~name, 0)
  end
::method hasClass                         -- is a class itself in these texts, not only its methods?
  expose whole
  use strict arg c
  return whole~hasIndex(c)
::method baseElsewhere                    -- a class above it that is in none of these texts, or ""
  expose parents whole
  use strict arg c, deep = 0
  if deep > 20 | \parents~hasIndex(c) then return ""
  do p over parents[c]
    if \whole~hasIndex(p) then return p
    b = self~baseElsewhere(p, deep + 1)
    if b \== "" then return b
  end
  return ""
::method real private                     -- a class by its own name: import Shop as Store
  use strict arg m, c
  if c == "" | c~left(1) == "?" | c~pos(":") > 0 | c~right(1) == "}" then return c
  d = m~resolve(c, 0)
  if d \== .nil then if d~kind == "IMPORT" & d~was \== "" & d~was \== "*" then return d~was
  return c
::method isClass private
  expose classes
  use strict arg c
  return classes~hasIndex(c)
::method under private
  expose parents
  use strict arg a, b, deep = 0
  if a == b then return .true
  if deep > 20 | \parents~hasIndex(a) then return .false
  do p over parents[a]; if self~under(p, b, deep + 1) then return .true; end
  return .false
::method related private
  use strict arg a, b
  return self~under(a, b) | self~under(b, a)
::method owns private                     -- is a member of class o what a use with this cls may mean, surely?
  use strict arg cls, o
  if cls == "" then return .false
  if cls~left(1) == "?" then return cls~length > 1 & cls~substr(2)~wordPos(o) > 0
  return self~related(cls, o)
::method sameFamily
  use strict arg a, b
  return self~related(a, b)
/* ---- modules: "./shop.js", "shop", "lib.shop" ---- */
::method moduleOf private
  use strict arg near, from
  w = lastPart(from)
  do p over near; if lastPart(p~label) == w then return p; end
  return .nil
::method from private
  use strict arg d, place
  return lastPart(d~from) == lastPart(place~label)
/* ---- uses ---- */
::method uses
  use strict arg e
  out = .OodRenaming~new(e~name)
  near = self~sameKind(e~place)
  self~readParents(near, e~place)
  select case e~reach
    when "LOCAL" then self~usesLocal(out, e, near)
    when "MEMBER" then self~usesMember(out, e, near)
    when "SHARED" then self~usesShared(out, e, near)
    otherwise self~usesFile(out, e, near)
  end
  return out~uses
::method hit
  expose starts
  use strict arg p, u, what = (u~how)
  if \var("STARTS") then starts = .identityTable~new
  if \starts~hasIndex(p) then starts[p] = lineStarts(p~text)
  l = ""
  s = self~names(p)~source
  if u~line <= s~lines~items then l = s~lines[u~line]
  return .OodHit~new(p, u~line, u~col, u~len, starts[p][u~line] + u~col - 1, l, what)
::method usesLocal private
  use strict arg out, e, near
  n = self~names(e~place)
  do u over n~usesOf(e~name)
    if u~def \== e~def then iterate
    as = ""; if u~short \== "" then as = "KEEPS"
    if u~how == "DEFINED" then out~add(self~hit(e~place, u), "DEFINITION", .true, as)
    else out~add(self~hit(e~place, u), "SAME", .true, as)
  end
  if e~def~kind \== "PARAMETER" | n~kind \== "python" then return
  f = self~functionOf(n, e~def); c = ""
  if f == "__init__" then do; f = self~classOfParameter(n, e~def); end
  several = 0                             -- f(name=1)
  lambda = \n~isName(e~def~scope~a - 1) & f \== self~classOfParameter(n, e~def)
  do p over near
    m = self~names(p); if m == .nil then iterate
    do d over m~defs                      -- how many of that name have such a parameter
      if d~kind \== "PARAMETER" | d~name \== e~name then iterate
      if self~functionOf(m, d) == f | (self~functionOf(m, d) == "__init__" & self~classOfParameter(m, d) == f) then several += 1
    end
  end
  do p over near
    if \self~has(p, e~name) then iterate
    m = self~names(p); if m == .nil then iterate
    do u over m~usesOf(e~name)
      if u~how \== "KEYWORD" then iterate
      c = u~call
      if c~left(1) \== "." then c = self~real(m, c)
      if c~strip("L", ".") == f then do
        sure = several = 1
        if \sure & c == u~call & c~left(1) \== "." then do         -- the function itself is called, by its name
          g = m~resolve(f, u~tok)
          if g \== .nil then sure = (p == e~place & g~tok = e~def~scope~a - 1)
        end
        out~add(self~hit(p, u), "ARGUMENT", sure)
      end
      else if lambda then out~add(self~hit(p, u), "ARGUMENT", .false)
    end
  end
::method usesMember private
  use strict arg out, e, near
  name = e~name; family = .array~of(e~owner); others = .false
  kind = self~names(e~place)~kind
  all = .array~new
  do p over near
    if \self~has(p, name) then iterate
    m = self~names(p); if m == .nil then iterate
    do d over m~defs
      if \d~isMember | m~fold(d~name) \== m~fold(name) then iterate
      if kind == "java" then if (d~kind == "METHOD") \= (e~def~kind == "METHOD") then iterate
      all~append(d~owner)
    end
  end
  do until \grown
    grown = .false
    do o over all
      if family~hasItem(o) then iterate
      if inFamily(self, family, o) then do; family~append(o); grown = .true; end
    end
  end
  do o over all; if \inFamily(self, family, o) then others = .true; end
  builtIn = oodIsBuiltIn(kind, name)
  do p over near
    if \self~has(p, name) then iterate
    m = self~names(p); if m == .nil then iterate
    if p \== e~place & e~def~alone & e~owner~right(2) \== "{}" & kind \== "c" & kind \== "java" then iterate
    do u over m~usesOf(name)
      h = self~hit(p, u)
      self~settled(m, u)
      if kind == "java" & u~how \== "IN A STRING" then do          -- a field and a method may share a name there
        if u~how == "DEFINED" then do; if (u~def~kind == "METHOD") \= (e~def~kind == "METHOD") then iterate; end
        else if (u~called | m~k(u~tok - 1) == "::") \= (e~def~kind == "METHOD") then iterate
      end
      select
        when u~how == "DEFINED" then do
          if u~def~isMember | u~def~kind == "PROPERTY" then do
            if e~owner == "" then do      -- a key of an object that has no name
              if u~def == e~def then out~add(h, "DEFINITION", .true); else if u~def~owner == "" then out~add(h, "OTHER", .false)
            end
            else if inFamily(self, family, u~def~owner) then out~add(h, "DEFINITION", .true)
          end
          else if u~short \== "" then out~add(h, "PATTERN", .false, "KEY")      -- const { total } = shop
        end
        when u~how == "IN A STRING" then out~add(h, "STRING", .false)
        when u~how == "KEY" | u~how == "KEYWORD" then if u~how == "KEY" then out~add(h, "OTHER", .false)
        when u~def \== .nil & \(u~how == "MEMBER") then do
          if u~def~isMember then do; if inFamily(self, family, u~def~owner) then out~add(h, "BARE", .true); end
          else if \u~def~isLocal & u~cls \== "" then if inFamily(self, family, u~cls) then out~add(h, "BARE", .true)
        end
        when u~how \== "MEMBER" then if u~cls \== "" then if inFamily(self, family, u~cls) then out~add(h, "BARE", .true)
        when u~cls~left(7) == "module:" then nop
        when u~cls~left(1) == "?" & u~cls~length > 1 then do                    -- one of a statement's tables
          have = 0; unknown = .false
          do t over u~cls~substr(2)~makeArray("|")       -- the nearest SELECT whose tables have it
            do w over t~makeArray(" ")
              if all~hasItem(w) then have += 1
              if \self~isClass(w) then unknown = .true
            end
            if have > 0 then leave
          end
          if unknown then t = u~cls~substr(2)~translate(" ", "|")
          if t~wordPos(e~owner) = 0 then iterate
          if have = 1 & \unknown then out~add(h, "TABLE", .true)
          else out~add(h, "OTHER", .false)
        end
        when u~cls == "?" | \self~isClass(u~cls) then do
          if kind == "sql" then do; if u~cls == "?" then iterate; out~add(h, "OTHER", .false); end      -- (a view's: perhaps this one's)
          else if builtIn then out~add(h, "BUILTIN2", .false)
          else if others | e~owner == "" then out~add(h, "OTHER", .false)
          else out~add(h, "ONLY", .true)
        end
        when inFamily(self, family, u~cls) then do
          if u~self then out~add(h, "SELF2", .true)
          else if kind == "sql" then out~add(h, "TABLE", .true)
          else out~add(h, "OBJECT", .true)
        end
        otherwise nop                     -- another class's, and the text says so
      end
    end
  end
::method usesShared private
  use strict arg out, e, near
  do p over near
    if \self~has(p, e~name) then iterate
    m = self~names(p); if m == .nil then iterate
    do u over m~usesOf(e~name)
      h = self~hit(p, u)
      select
        when u~how == "DEFINED" then if u~def~kind == e~def~kind then out~add(h, "DEFINITION", .true)
        when u~how == "IN A STRING" then do
          called = (m~k(u~tok - 1) == "CALL")
          if called then out~add(h, "CALL", .true); else out~add(h, "STRING", .false)
        end
        when u~how == "TABLE" | u~how == "CALLED" then out~add(h, "NAMED", .true)
        otherwise nop
      end
    end
  end
::method usesFile private
  use strict arg out, e, near
  d = e~def; name = e~name; kind = self~names(e~place)~kind
  c = (kind == "c" | kind == "java")
  type = (wordPos(d~kind, "CLASS TYPE") > 0)
  several = 0                             -- other texts with one of this name of their own
  do p over near
    if p == e~place | \self~has(p, name) then iterate
    m = self~names(p); if m == .nil then iterate
    do x over m~defs
      if m~fold(x~name) \== m~fold(name) | x~isMember | x~isLocal | x~kind == "IMPORT" then iterate
      if kind == "c" & x~kind == d~kind & d~kind == "FUNCTION" & \x~alone & \d~alone then iterate     -- declared there
      several += 1
    end
  end
  do p over near
    if \self~has(p, name) then iterate
    m = self~names(p); if m == .nil then iterate
    here = (p == e~place)
    do u over m~usesOf(name)
      self~settled(m, u)
      h = self~hit(p, u); as = ""
      if u~short \== "" then as = "KEEPS"
      x = u~def
      if u~how == "IMPORTED" | u~how == "KEY" & \here then do y over m~defs; if y~tok = u~tok + 2 & y~was == name & y~kind == "IMPORT" then x = y; end
      xIs = ""; if x \== .nil then xIs = x~kind x~owner
      select
        when u~how == "DEFINED" & type & xIs == "METHOD" name then out~add(h, "DEFINITION", .true)           -- its constructor
        when u~how == "MEMBER" & type & u~cls == name then out~add(h, "DEFINITION", .true)
        when here & x == d then do
          if u~how == "DEFINED" & d~kind == "IMPORT" & d~was == "" & as == "" then as = "AS"       -- what it is called where it comes from stays
          if u~how == "DEFINED" & d~kind == "IMPORT" & d~was == "*" & \d~given & kind == "python" then as = "AS"
          if u~how == "DEFINED" then out~add(h, "DEFINITION", .true, as); else out~add(h, "SAME", .true, as)
        end
        when u~how == "IN A STRING" then if here | kind \== "cobol" then out~add(h, "STRING", .false)
        when here & u~cls == "?" & x == .nil & wordPos(kind, "cobol") > 0 then out~add(h, "OTHER", .false)
        when u~cls~left(2) == "?"d~kind~left(1) & kind == "jcl" then do
          if u~cls~substr(2) == d~kind & here then out~add(h, "OTHER", .false)
        end
        when here then nop
        when u~cls~left(7) == "module:" & u~how == "MEMBER" then do
          if lastPart(u~cls~substr(8)) == lastPart(e~place~label) then out~add(h, "IMPORT", .true)
        end
        when u~how == "MEMBER" then nop
        when x \== .nil then do
          if x~kind == "IMPORT" then do
            if \self~from(x, e~place) then iterate
            if x~was == "" | u~how == "IMPORTED" | u~how == "KEY" then out~add(h, "IMPORT", .true, as)
          end
          else if x~isLocal | x~isMember then nop
          else if kind == "c" & \d~alone & \x~alone then do          -- declared there, defined here
            if x~kind == d~kind & d~kind == "FUNCTION" then do; w = "SAME"; if u~how == "DEFINED" then w = "DEFINITION"; out~add(h, w, .true); end
            else if x~kind == d~kind then out~add(h, "FILE2", .false)
          end
        end
        when u~how == "KEY" | u~how == "KEYWORD" then nop
        when d~alone then nop
        when kind == "cobol" then do      -- a name of a copied text
          do w over m~copies; if w~caselessEquals(lastPart(e~place~label)) then do; out~add(h, "COPY", .true); leave; end; end
        end
        when c then out~add(h, "FILE2", several = 0)
        when kind == "javascript" then out~add(h, "FILE2", several = 0 & \m~isModule & \self~names(e~place)~isModule, as)
        otherwise out~add(h, "FILE2", .false)
      end
    end
  end
/* ---- definitions and uses as the finder's windows show them ---- */
::method references                       -- every use of the name at a place, in every text of its language, as hits
  use strict arg place, name
  out = .array~new
  do p over self~sameKind(place)
    if \self~has(p, name) then iterate
    m = self~names(p); if m == .nil then iterate
    do u over m~usesOf(name); out~append(self~hit(p, u)); end
  end
  return out
::method hitOf                            -- an entity's definition as a hit
  use strict arg e
  m = self~names(e~place)
  do u over m~usesOf(e~name)
    if u~how == "DEFINED" & u~line = e~def~line & u~col = e~def~col then return self~hit(e~place, u, "DEFINED")
  end
  u = .OodNameUse~new(e~name, 0, e~def~line, e~def~col, e~name~length)
  return self~hit(e~place, u, "DEFINED")
::method symbols                          -- what a place defines: .array~of(name, kind, line, depth)
  use strict arg place
  out = .array~new
  m = self~names(place)
  if m == .nil then return out
  seen = .set~new
  do d over m~defs
    if d~isLocal & \d~isMember | wordPos(d~kind, "PARAMETER IMPORT") > 0 then iterate
    if d~kind == "PROPERTY" & d~owner == "" then iterate
    k = d~line d~col; if seen~hasIndex(k) then iterate
    seen~put(k)
    out~append(.array~of(d~name, d~kind, d~line, d~owner \== "" & d~kind \== "CLASS", d~col))
  end
  return out~sortWith(.OodRowOrder~new)
/* an entity after its texts have changed: what now stands at its definition */
::method again
  use strict arg e, newName
  m = self~names(e~place)
  if m == .nil then return .nil
  best = .nil
  do d over m~defs
    if d~name \== newName | d~line \= e~def~line then iterate
    if best == .nil then best = d
    else if abs(d~col - e~def~col) < abs(best~col - e~def~col) then best = d
  end
  if best == .nil then return .nil
  return self~entityOf(best, e~place)

::class OodRowOrder subclass Comparator
::method compare
  use strict arg x, y
  if x[3] \= y[3] then return sign(x[3] - y[3])
  return sign(x[5] - y[5])

/* ---- renaming ---- */
::class OodNameRename public subclass OodRenaming
::attribute entity get
::method init
  expose index entity kind
  use strict arg index, entity
  self~init:super(entity~name)
  kind = index~class~kindOf(entity~place)
  self~uses~appendAll(index~uses(entity))
::method written
  expose kind
  use strict arg old, new, hit
  if wordPos(kind, "sql cobol") > 0 then do        -- (as the place has it: ws-total stays small)
    if old == old~lower & old \== old~upper then new = new~lower
    else if old == old~upper & old \== old~lower then new = new~upper
  end
  if kind == "jcl" then new = new~upper
  select case hit~pieces
    when "KEEPS" then return old":" new
    when "KEY" then return new":" old
    when "AS" then return old "as" new
    otherwise return new
  end
::method remark                           -- what is still to be done by hand, or ""
  expose index entity kind
  use strict arg old
  if kind == "java" & entity~def~kind == "CLASS" then if lastPart(entity~place~label) == old then return .OodUi~text("ren.file", entity~place~label)
  if kind == "c" & entity~reach == "MEMBER" then if \index~hasClass(entity~owner) then return .OodUi~text("ren.elsewhere", entity~owner)
  if entity~reach == "MEMBER" & entity~def~kind == "METHOD" then do
    b = index~baseElsewhere(entity~owner)
    if b \== "" then return .OodUi~text("ren.base", b)
  end
  return ""
::method check
  expose index entity kind
  use strict arg new
  if new~strip \== new | new == "" then return .OodUi~text("ren.noName")
  if \oodMayBeName(kind, new) then return .OodUi~text("ren.notAName", new)
  if new == entity~name then return .OodUi~text("ren.same")
  m = index~names(entity~place)
  f = m~fold(new); o = entity~name
  if o~left(2) == "__" & o~right(2) == "__" | (kind == "c" & o~left(1) == "_" & entity~def~kind == "CONSTANT") | (o == "main" & wordPos(kind, "c java") > 0 & entity~reach \== "LOCAL") then return .OodUi~text("ren.special", o)
  if m~reserved~hasIndex(f) then return .OodUi~text("ren.notAName", new)
  if f == m~fold(entity~name) then return ""
  done = .identityTable~new; family = .array~new
  do u over self~uses                     -- would it mean another thing where it is written?
    if \u~chosen then iterate
    p = u~hit~place
    if \done~hasIndex(p) then done[p] = index~names(p)~usesOf(new)
    if done[p]~items = 0 then iterate
    n = index~names(p)
    do x over n~defs
      if n~fold(x~name) \== f then iterate
      if entity~reach == "MEMBER" then do
        if x~isMember then if index~sameFamily(x~owner, entity~owner) then return .OodUi~text("ren.taken", x~string)
        if n~classNamesSeen & u~why == "BARE" then if \x~isMember & x~line <= u~hit~line then return .OodUi~text("ren.taken", x~string)
        iterate
      end
      if x~isMember & \n~classNamesSeen then iterate
      if entity~reach == "LOCAL" & x~isLocal then if x~scope~b < entity~def~scope~a | x~scope~a > entity~def~scope~b then iterate
      if entity~reach == "LOCAL" & \x~isLocal then do       -- one from outside, used where the new one would hide it
        hidden = .false
        do y over done[p]; if y~how \== "MEMBER" & y~tok >= entity~def~scope~a & y~tok <= entity~def~scope~b then hidden = .true; end
        if \hidden then iterate
      end
      return .OodUi~text("ren.taken", x~string)
    end
    if entity~reach \== "MEMBER" then do x over done[p]     -- used there, and defined elsewhere
      if wordPos(x~how, "MEMBER KEY KEYWORD") > 0 | x~how == "IN A STRING" | x~def \== .nil then iterate
      if entity~reach == "LOCAL" then if x~tok < entity~def~scope~a | x~tok > entity~def~scope~b then iterate
      return .OodUi~text("ren.taken", new "("p~label":" x~line")")
    end
  end
  do u over self~uses                     -- COBOL's column 72, JCL's 71
    if \u~chosen | wordPos(kind, "cobol jcl") = 0 then iterate
    byLine = 0
    do x over self~uses; if x~chosen & x~hit~place == u~hit~place & x~hit~line = u~hit~line then byLine += new~length - x~hit~length; end
    l = u~hit~lineText; most = 72; if kind == "jcl" then most = 71
    if kind == "cobol" then if \fixedCard(l) then iterate
    if l~left(most)~strip("T")~length + byLine > most then return .OodUi~text("ren.column", u~hit~place~label, u~hit~line, most)
  end
  return ""
/* in a card of 80 columns what stands in 73 to 80 stays there */
::method changed
  expose kind
  use strict arg text, hits, new
  now = self~changed:super(text, hits, new)
  if now == .nil | wordPos(kind, "cobol jcl") = 0 then return now
  was = text~makeArray("0a"x); is = now~makeArray("0a"x)
  lines = .set~new; do h over hits; lines~put(h~line); end
  do l over lines
    if l > was~items | l > is~items then iterate
    if was[l]~strip("T", "0d"x)~length <= 72 then iterate
    if kind == "cobol" then if \fixedCard(was[l]) then iterate
    by = is[l]~length - was[l]~length
    body = is[l]~left(72 + by); tail = was[l]~substr(73)
    is[l] = body~strip("T")~left(72) || tail
  end
  out = is~makeString("L", "0a"x)
  if now~right(1) == "0a"x then out = out || "0a"x
  return out

/* the files a program's names may come from or go to: those of its language beside it,
   and what it imports or includes by a path */
::routine oodNamePlacesBeside public
  use strict arg path, kind, text, most = 400
  sep = .File~separator
  folder = filespec("location", .File~new(path)~absolutePath)
  masks = .directory~of(.array~of("c", "*.c *.cc *.cpp *.cxx *.h *.hh *.hpp *.hxx *.cs"), .array~of("java", "*.java"), -
    .array~of("javascript", "*.js *.mjs *.cjs *.jsx *.ts *.tsx"), .array~of("python", "*.py"), .array~of("sql", "*.sql *.ddl"), -
    .array~of("cobol", "*.cbl *.cob *.cpy *.cobol"), .array~of("jcl", "*.jcl *.prc"))
  out = .array~new; seen = .set~new
  do p over oodFolderPlaces(folder, masks[kind], .false)
    if out~items >= most then leave
    if .File~new(p~path)~length > 1000000 then iterate
    seen~put(.File~new(p~path)~absolutePath); out~append(p)
  end
  want = .array~new
  select case kind
    when "javascript", "python" then do
      n = oodNamesOf(kind, text)
      do d over n~defs
        if d~kind \== "IMPORT" then iterate
        if kind == "javascript" & d~from~left(1) == "." then do e over .array~of("", ".js", ".mjs", ".ts", ".tsx", ".jsx", "/index.js", "/index.ts"); want~append(d~from || e); end
        if kind == "python" & d~from~pos(".") > 1 then want~append(d~from~translate("/", ".")".py")
      end
    end
    when "c" then do l over text~makeArray("0a"x)
      parse var l "#" w '"' f '"'
      if w~strip == "include" & f \== "" then want~append(f)
    end
    otherwise nop
  end
  do w over want
    f = .File~new(folder || w)
    if \f~exists | f~isDirectory then iterate
    if seen~hasIndex(f~absolutePath) then iterate
    seen~put(f~absolutePath)
    out~append(.OodFilePlace~new(f~absolutePath, w))
  end
  return out
::routine fixedCard
  use strict arg l
  a = l~left(6)
  return a~strip == "" | a~strip~dataType("W")
::routine inFamily
  use strict arg index, family, c
  do f over family; if index~sameFamily(c, f) then return .true; end
  return .false
::routine lastPart                        -- ./lib/shop.js, lib.shop: shop
  use strict arg t
  t = t~translate("/", "\")
  t = t~substr(t~lastPos("/") + 1)
  p = t~lastPos(".")
  if p > 1 then do
    e = t~substr(p + 1)~lower
    if wordPos(e, "js mjs cjs ts jsx tsx py pyw c cc cpp cxx h hh hpp java cs sql cbl cob cpy cobol pco jcl cbk copy") > 0 then return t~left(p - 1)
    return t~substr(p + 1)
  end
  return t
::routine lineStarts                      -- where each line begins, as OodSource counts them
  use strict arg text
  out = .array~of(1); at = 1
  do forever
    p = text~verify("0d0a"x, "M", at)
    if p = 0 then leave
    at = p + 1
    if text~substr(p, 2) == "0d0a"x then at = p + 2
    out~append(at)
  end
  return out
::routine langKind                        -- the editor's name of a language -> the reader
  use strict arg l
  select case l
    when "c", "cpp", "csharp" then return "c"
    when "java", "javascript", "python", "sql", "cobol", "jcl" then return l
    when "typescript" then return "javascript"
    otherwise return ""
  end
::routine oodMayBeName public
  use strict arg kind, t
  letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
  select case kind
    when "cobol" then return t~length <= 30 & t~verify(letters"0123456789-") = 0 & t~verify(letters, "M") > 0 & t~left(1) \== "-" & t~right(1) \== "-"
    when "jcl" then return t~length <= 8 & t~verify(letters"0123456789@#$") = 0 & \t~left(1)~dataType("W")
    when "javascript", "java" then more = "_$"
    when "sql" then more = "_$@#"
    otherwise more = "_"
  end
  return t~verify(letters"0123456789"more || xrange("80"x, "FF"x)) = 0 & \t~left(1)~dataType("W")
::routine oodIsBuiltIn public             -- a member that the language's own classes have
  use strict arg kind, name
  all = .context~package~local~oodBuiltIns
  if all == .nil then do
    all = .directory~new
    t = .resources["BUILTINS"]
    k = ""
    do l over t
      if l~left(1) == "=" then do; do x over l~substr(2)~makeArray(" "); all[x] = .set~new; end; k = l~substr(2); iterate; end
      do w over l~makeArray(" "); do x over k~makeArray(" "); all[x]~put(w); end; end
    end
    .context~package~local~oodBuiltIns = all
  end
  if \all~hasIndex(kind) then return .false
  return all[kind]~hasIndex(name)
::resource BUILTINS
=javascript
length push pop shift unshift slice splice concat join reverse sort map filter reduce reduceRight forEach some every find findIndex findLast includes indexOf lastIndexOf
keys values entries flat flatMap fill from of at charAt charCodeAt codePointAt split replace replaceAll match matchAll search substring substr trim trimStart trimEnd
toLowerCase toUpperCase padStart padEnd repeat startsWith endsWith localeCompare normalize get set has delete clear add size next done value return throw then catch finally
resolve reject all race any apply call bind name prototype constructor toString valueOf hasOwnProperty toJSON toFixed toPrecision parse stringify log error warn info debug
message stack cause now getTime getDate getDay getMonth getFullYear getHours getMinutes getSeconds setTime toISOString test exec source flags index input groups lastIndex
id className classList style children parentNode parentElement firstChild lastChild nextSibling innerHTML innerText textContent value checked selected disabled hidden title
href src type data dataset width height top left right bottom x y focus blur click select submit reset open close play pause load send write read on off once emit end pipe
append prepend remove before after insertBefore appendChild removeChild querySelector querySelectorAll getElementById getAttribute setAttribute addEventListener
removeEventListener dispatchEvent target currentTarget key code button detail preventDefault stopPropagation body head document window location history status ok json text
blob headers method url port host hostname path pathname query params request response exports default start stop state props render item items options files file content
=python
append extend insert remove pop clear index count sort reverse copy keys values items get update setdefault popitem add discard union intersection difference issubset
format join split rsplit splitlines strip lstrip rstrip replace find rfind startswith endswith lower upper title capitalize center ljust rjust zfill encode decode isdigit
isalpha isalnum isspace islower isupper partition rpartition translate read write readline readlines writelines close open flush seek tell name mode args run start stop
join wait send recv connect cursor execute executemany fetchone fetchall commit rollback year month day hour minute second date time now today strftime strptime isoformat
path exists mkdir unlink parent stem suffix group groups match search sub compile dump dumps load loads info debug warning error exception put empty full set is_set result
submit map shutdown real imag shape size dtype reshape sum mean min max std data T id value type status text json headers content url
=java
length size get set add remove put contains containsKey containsValue isEmpty clear keySet values entrySet getKey getValue iterator hasNext next toString equals hashCode
getClass compareTo compare charAt substring indexOf lastIndexOf split trim replace startsWith endsWith toLowerCase toUpperCase format valueOf parseInt append insert
reverse stream map filter collect forEach reduce toList sorted limit skip count sum min max findFirst orElse isPresent of run call accept apply test close read write
println print printf flush start join sleep wait notify interrupt name ordinal getMessage printStackTrace getCause addAll removeAll sort push pop peek poll offer first last
=c
size length empty begin end rbegin rend cbegin cend push_back pop_back push_front pop_front push pop front back top insert erase clear find count at data emplace
emplace_back resize reserve capacity swap assign append substr compare c_str first second get reset release lock unlock join detach load store exchange wait notify_one
notify_all str good eof fail open close read write getline put seekg tellg flush what name value type key Length Count Add Remove Contains Clear ToString Equals GetHashCode
Key Value Keys Values Select Where First Last Any All Sum Min Max OrderBy ToList ToArray Split Trim Replace Substring IndexOf StartsWith EndsWith Dispose Invoke
::END

::requires "OodNames.cls"
::requires "OodFindFiles.cls"
::requires "OodNamesC.cls"
::requires "OodNamesJs.cls"
::requires "OodNamesPython.cls"
::requires "OodNamesHost.cls"
::requires "OodRename.cls"
::requires "OodUi.cls"
