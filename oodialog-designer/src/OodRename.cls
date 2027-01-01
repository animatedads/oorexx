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

/* OodRename.cls -- a method, attribute, class or routine renamed, with the
   places that use it.
     r = .OodRename~new(places, "total", "METHOD", "Shop")   -- "Shop": whose; "" for a class or routine
     r~uses          -- OodRenameUse: hit, chosen, why
     r~check(new)    -- "" or why that name cannot be taken
     r~apply(new)    -- .array~of(places changed, uses changed, why-nots)
     r~undo
   Rexx does not say what class a variable's object has, so x~total may be
   another class's total.  Each use says why it is taken or left: what is sure is
   chosen, the rest is for the person to choose.  The rule when a case is
   unclear: it is listed and not chosen.
   Design: docs/FINDING.md ("Renaming").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* why: DEFINITION; SELF (sent to self in the class or its family); ONLY (no
   other class has it); OBJECT (the variable holds one, as the method says); CALL, CLASSNAME; VARIABLE (an attribute's variable);
   EVENT (its name in a string on a line that connects or sends);
   not chosen: OTHER (other classes have one too), BUILTIN (ooRexx's or
   ooDialog's classes have one), STRING, FILE (a routine of another file). */
::class OodRenameUse public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute hit
::attribute chosen
::attribute why
::attribute as                            -- "" or how it is written there: "KEEPS" name: new, "KEY" new: name, "AS" name as new
::method init
  use strict arg hit, why, chosen
  self~hit = hit; self~why = why; self~chosen = chosen; self~as = ""

/* A renaming: its uses, doing it and taking it back.  What is renamed, and why, a
   subclass finds: OodRename for Rexx, OodNameRename (OodNameIndex.cls) for other languages. */
::class OodRenaming public
::attribute uses get
::attribute called                        -- the name it has
::method init
  expose uses done called
  use strict arg called
  uses = .array~new; done = .array~new
::method add
  expose uses
  use strict arg hit, why, chosen, as = ""
  u = .OodRenameUse~new(hit, why, chosen)
  u~as = as
  uses~append(u)
::method remark                           -- what is still to be done by hand, or ""
  use strict arg old
  return ""
::method apply
  expose uses done
  use strict arg new
  byPlace = .identityTable~new; order = .array~new
  do u over uses
    if \u~chosen then iterate
    p = u~hit~place
    if \byPlace~hasIndex(p) then do; byPlace[p] = .array~new; order~append(p); end
    u~hit~pieces = u~as
    byPlace[p]~append(u~hit)
  end
  done = .array~new; n = 0; why = .array~new
  do p over order
    was = p~text
    now = self~changed(was, byPlace[p], new)
    if now == .nil then do; why~append(p~label": it has changed since it was searched"); iterate; end
    heading = .false                      -- a form's own method: its name is the design's
    do h over byPlace[p]; if h~length = 0 then heading = .true; end
    if heading then do
      no = p~code~rename(new)
      if no \== "" then do; why~append(p~label":" no); iterate; end
    end
    no = ""
    if now \== was then no = p~put(now)
    if no \== "" then do; why~append(p~label":" no); iterate; end
    done~append(.array~of(p, was, p~text, heading))
    n += byPlace[p]~items
  end
  return .array~of(done~items, n, why)
::method changed                          -- a text with the new name at its hits, or .nil when it is not as it was
  use strict arg text, hits, new
  starts = .table~new                     -- (each place once, in order)
  do h over hits; if h~length > 0 then starts[h~start] = h; end
  order = starts~allIndexes~sortWith(.NumericComparator~new)
  out = .mutableBuffer~new; at = 1
  do i over order
    old = text~substr(i, starts[i]~length)
    if \old~caselessEquals(self~called) then return .nil
    t = self~written(old, new, starts[i])
    if starts[i]~what == "IN A STRING" & old == old~upper & old \== old~lower then t = new~upper
    out~append(text~substr(at, i - at), t)
    at = i + old~length
  end
  out~append(text~substr(at))
  return out~string
::method written                          -- the new name as it is written at one place
  use strict arg old, new, hit
  return new
::method canUndo
  expose done
  return done~items > 0
::method undo                             -- .array~of(places, whyNot)
  expose done
  n = 0; why = .array~new
  do u over done
    if u[1]~text \== u[3] then do; why~append(u[1]~label": it has changed since"); iterate; end
    no = ""
    if u[4] then no = u[1]~code~rename(self~called)
    if no == "" & u[2] \== u[3] then no = u[1]~put(u[2])
    if no == "" then n += 1
    else why~append(u[1]~label":" no)
  end
  done = .array~new
  return .array~of(n, why)


::class OodRename public subclass OodRenaming
::attribute name get
::attribute kind get                      -- METHOD (attributes and constants too), CLASS, ROUTINE
::attribute owner get                     -- the class whose method it is, or ""
::attribute isAttribute get
::method init
  expose places name kind owner index known isAttribute
  use strict arg places, name, kind, owner = "", known = (.array~new)   -- known: more classes whose methods are not the person's (ooDialog's)
  self~init:super(name)
  index = .OodSymbolIndex~new(places)
  self~readFamilies
  isAttribute = .false
  select case kind
    when "METHOD" then self~planMethod
    when "CLASS" then self~planClass
    otherwise self~planRoutine
  end
/* whose: the classes that define a method of this name */
::method owners class
  use strict arg places, name
  out = .array~new
  do s over .OodSymbolIndex~new(places)~definitions(name, "METHOD")
    if s~owner \== "" then if \out~hasItem(s~owner) then out~append(s~owner)
  end
  return out
/* the class that a place's line is in: "" outside of all */
::method ownerAt class
  use strict arg place, line
  if place~code \== .nil then return place~code~form~name
  o = ""
  do s over .OodSymbolIndex~new(.array~of(place))~symbols
    if s~hit~line > line then leave
    select case s~kind
      when "CLASS" then o = s~name
      when "ROUTINE" then o = ""
      otherwise nop
    end
  end
  return o
/* families: what a class inherits from, by the ::class lines */
::method readFamilies private
  expose index parents marks
  parents = .directory~new; marks = .identityTable~new
  do s over index~symbols
    p = s~hit~place
    if \marks~hasIndex(p) then marks[p] = .array~new
    marks[p]~append(s)
    if s~kind \== "CLASS" then iterate
    l = s~hit~lineText; k = s~name~upper
    if \parents~hasIndex(k) then parents[k] = .array~new
    w = l~upper~makeArray(" ")
    take = .false
    do x over w
      x = x~strip("B", '"')~strip("B", "'")
      if x == "" then iterate
      if x~left(2) == "--" | x~left(2) == "/*" then leave
      if wordPos(x, "SUBCLASS MIXINCLASS INHERIT") > 0 then do; take = .true; iterate; end
      if wordPos(x, "PUBLIC PRIVATE METACLASS ABSTRACT") > 0 then do; take = .false; iterate; end
      if take then parents[k]~append(x~substr(x~lastPos(":") + 1))
    end
  end
::method related private                  -- is one of two classes the other, or above it?
  use strict arg a, b
  return self~under(a~upper, b~upper, 0) | self~under(b~upper, a~upper, 0)
::method under private
  expose parents
  use strict arg a, b, deep
  if a == b then return .true
  if deep > 20 then return .false
  up = parents~at(a)
  if up == .nil then return .false
  do p over up; if self~under(p, b, deep + 1) then return .true; end
  return .false
::method classOf private                  -- the class a hit stands in
  expose marks
  use strict arg h
  p = h~place
  if p~code \== .nil then return p~code~form~name
  o = ""
  if marks[p] == .nil then return o
  do s over marks[p]
    if s~hit~line > h~line then leave
    if s~kind == "CLASS" then o = s~name
    if s~kind == "ROUTINE" then o = ""
  end
  return o
::method methodAt private                 -- .array~of(first line, last line) of the method a hit stands in
  expose marks
  use strict arg h
  if h~place~code \== .nil then return .array~of(1, 999999999)
  a = 0; e = 999999999
  do s over marks[h~place]
    if s~kind == "LABEL" then iterate
    if s~hit~line <= h~line then a = s~hit~line
    else do; e = s~hit~line - 1; leave; end
  end
  return .array~of(a, e)
/* ---- a method, attribute or constant ---- */
::method planMethod private
  expose places name owner index known isAttribute
  self~growFamily
  mine = .identityTable~new; others = .false
  do s over index~definitions(name, "METHOD")~~appendAll(index~definitions(name"=", "METHOD"))
    if self~inFamily(s~owner) then do
      mine[s~hit~place] = 1
      if s~kind == "ATTRIBUTE" then isAttribute = .true
      h = s~hit
      if s~name~right(1) == "=" & h~length > 1 then h = .OodHit~new(h~place, h~line, h~column, h~length - 1, h~start, h~lineText, h~what)
      self~add(h, "DEFINITION", .true)
    end
    else others = .true
  end
  builtIn = self~builtIn(name)
  seen = .set~new
  do h over index~references(name)
    where = self~classOf(h)
    select case h~what
      when "SENT" then do
        before = h~lineText~left(h~column - 1)~strip("T", "~")~strip("T")
        toSelf = before~lower~right(4) == "self"
        if toSelf & before~length > 4 then toSelf = "~.abcdefghijklmnopqrstuvwxyz0123456789_!?"~pos(before~lower~substr(before~length - 4, 1)) = 0
        select
          when toSelf & where \== "" & self~inFamily(where) then self~add(h, "SELF", .true)
          when toSelf then self~add(h, "OTHER", .false)
          when self~objectOf(h, before) \== "" then do       -- x = .Shop~new, and x is given nothing else there
            if self~inFamily(self~objectOf(h, before)) then self~add(h, "OBJECT", .true)
            else self~add(h, "OTHER", .false)
          end
          when builtIn then self~add(h, "BUILTIN", .false)
          when others then self~add(h, "OTHER", .false)
          otherwise self~add(h, "ONLY", .true)
        end
      end
      when "IN A STRING" then do
        q = h~lineText~substr(max(1, h~column - 1), 1); r = h~lineText~substr(h~column + h~length, 1)
        if q \== r | (q \== '"' & q \== "'") | h~column = 1 then iterate   -- (a word in a text)
        event = connects(h~lineText~left(h~column - 2))
        if event & \others & \builtIn then self~add(h, "EVENT", .true)
        else if event & where \== "" & self~inFamily(where) then self~add(h, "EVENT", .true)
        else self~add(h, "STRING", .false)
      end
      when "NAMED" then do                -- an attribute's variable, in the methods of its class that expose it
        if \isAttribute | where == "" then iterate
        if \self~inFamily(where) then iterate
        if \where~caselessEquals(owner) then iterate   -- (each class has variables of its own)
        if self~exposes(h) then self~add(h, "VARIABLE", .true)
      end
      otherwise nop
    end
  end
/* whose method it is: the class, those under and above it that have it, and what is under
   those: a Van's and a Car's are both the Vehicle's */
::method growFamily private
  expose index family name owner
  family = .array~of(owner)
  do until \grown
    grown = .false
    do s over index~definitions(name, "METHOD")
      if s~owner == "" | family~hasItem(s~owner) then iterate
      if self~inFamily(s~owner) then do; family~append(s~owner); grown = .true; end
    end
  end
::method inFamily private
  expose family
  use strict arg c
  do f over family; if self~related(c, f) then return .true; end
  return .false
/* the class of what a message is sent to, when the text says it: .Shop~new~total,
   or a variable that in this method only ever gets a .Shop~new; else "" */
::method objectOf private
  use strict arg h, before
  chars = "abcdefghijklmnopqrstuvwxyz0123456789_!?."
  b = before~lower
  i = b~length
  do while i > 0
    if chars~pos(b~substr(i, 1)) = 0 then leave
    i -= 1
  end
  v = b~substr(i + 1)
  if v == "new" then do                   -- .Shop~new~total
    c = b~left(i)~strip("T")
    if c~right(1) \== "~" then return ""
    c = c~left(c~length - 1)~strip("T")
    c = c~substr(c~verify(chars, "N", 1) + 1)
    do while c~verify(chars) > 0; c = c~substr(c~verify(chars) + 1); end
    if c~left(1) == "." then return c~substr(2)
    return ""
  end
  if v == "" | v~pos(".") > 0 | v~left(1)~dataType("W") then return ""
  if i > 0 then if "~)]"~pos(b~substr(i, 1)) > 0 then return ""
  m = self~methodAt(h); lines = h~place~text~makeArray("0a"x)
  if m[1] = 0 & m[2] > lines~items then m[2] = lines~items
  kind = ""
  do n = max(1, m[1]) to min(m[2], lines~items)
    l = lines[n]~strip("T", "0d"x)~lower
    do part over l~makeArray(";")
      w = part~strip~word(1)
      if wordPos(w, "use parse expose drop") > 0 then do
        if part~translate(" ", ",-().")~wordPos(v) > 0 then return ""
        iterate
      end
      c = part~wordPos("over"); if c > 1 then if part~word(c - 1) == v then return ""
      at = part~pos(v)
      do while at > 0
        whole = .true
        if at > 1 then if (chars || "~")~pos(part~substr(at - 1, 1)) > 0 then whole = .false
        rest = part~substr(at + v~length)
        if rest \== "" then if chars~pos(rest~left(1)) > 0 then whole = .false
        if whole then do
          r = rest~strip
          if r~left(1) == "=" & r~left(2) \== "==" then do
            ahead = part~left(at - 1)
            if ahead~words > 0 then if wordPos(ahead~word(ahead~words), "then else do otherwise") = 0 then return ""
            r = r~substr(2)~strip
            parse var r "." name "~" new .
            if r~left(1) \== "." | name~verify(chars) > 0 | (new~left(3) \== "new") then return ""
            if new \== "new" & new~left(4) \== "new(" then return ""
            if new~pos("~") > 0 then return ""
            if kind \== "" & kind \== name then return ""
            kind = name
          end
          else if r~left(2) == "+=" | r~left(2) == "-=" | r~left(3) == "||=" then return ""
        end
        at = part~pos(v, at + v~length)
      end
    end
  end
  return kind
::method exposes private                  -- does the method round a hit expose this variable?
  expose name
  use strict arg h
  m = self~methodAt(h)
  lines = h~place~text~makeArray("0a"x)
  more = .false
  do i = m[1] to min(m[2], lines~items)
    if i < 1 then iterate
    l = lines[i]~strip("T", "0d"x)~strip
    if \more then do
      if l~lower~word(1) \== "expose" then iterate
      l = l~subWord(2)
    end
    more = l~right(1) == "-" | l~right(1) == ","
    c = l~pos("--"); if c > 0 then l = l~left(c - 1)
    if l~translate(" ", ";,-")~caselessWordPos(name) > 0 then return .true
  end
  return .false
::method builtIn private                  -- has one of ooRexx's own classes, or of those known, a method of this name?
  expose known
  use strict arg name
  do c over .environment~allItems~~appendAll(known)
    if \c~isA(.Class) then iterate
    if hasOne(c, name) then return .true
  end
  return .false
/* ---- a class ---- */
::method planClass private
  expose index name
  do s over index~definitions(name, "CLASS"); self~add(s~hit, "DEFINITION", .true); end
  do h over index~references(name)
    select case h~what
      when "CLASS" then self~add(h, "CLASSNAME", .true)
      when "IN A STRING" then do
        q = h~lineText~substr(max(1, h~column - 1), 1); r = h~lineText~substr(h~column + h~length, 1)
        if q == r & (q == '"' | q == "'") & h~column > 1 then self~add(h, "STRING", .false)
      end
      when "NAMED" then if h~lineText~strip~lower~startsWith("::class") then self~add(h, "CLASSNAME", .true)
      otherwise nop
    end
  end
/* ---- a routine, or a label in one file ---- */
::method planRoutine private
  expose index name
  public = .false; labelled = .identityTable~new; own = .identityTable~new
  do s over index~definitions(name, "ROUTINE")
    self~add(s~hit, "DEFINITION", .true)
    if s~kind == "LABEL" then labelled[s~hit~place] = 1
    else if s~hit~lineText~caselessWordPos("public") > 0 then public = .true
    own[s~hit~place] = 1
  end
  do h over index~references(name)
    if h~what \== "CALLED" then do
      if h~what == "NAMED" then if h~lineText~left(h~column - 1)~strip~lower~right(6) == "signal" | h~lineText~left(h~column - 1)~strip~lower~right(4) == "name" then -
        if own~hasIndex(h~place) then self~add(h, "CALL", .true)
      iterate
    end
    if own~hasIndex(h~place) then self~add(h, "CALL", .true)
    else self~add(h, "FILE", public)
  end

::method check                            -- "" or why this cannot be its new name
  expose name kind owner index
  use strict arg new
  if new~strip \== new | new == "" then return .OodUi~text("ren.noName")
  if new~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_!?") > 0 | new~left(1)~dataType("W") then return .OodUi~text("ren.notAName", new)
  if new == name then return .OodUi~text("ren.same")
  if new~caselessEquals(name) then return ""
  do s over index~definitions(new, kind)
    if kind \== "METHOD" then return .OodUi~text("ren.taken", s~string)
    if self~related(s~owner, owner) then return .OodUi~text("ren.taken", s~string)
  end
  return ""
::routine connects                        -- is a string, after this much of its line, an argument that names a method?
  use strict arg l
  l = l~lower~strip("T")
  if l~right(8) == " message" | l~right(8) == ".message" then return .true   -- forward message "..."
  deep = 0
  do i = l~length to 1 by -1              -- the ( it stands in, and the name before that
    c = l~substr(i, 1)
    if c == ")" then deep += 1
    if c == "(" then do
      if deep > 0 then do; deep -= 1; iterate; end
      b = l~left(i - 1)
      n = b~translate(" ", "~.,;=(")~word(b~translate(" ", "~.,;=(")~words)
      return n~contains("connect") | n == "start" | n~left(4) == "send" | n == "hasmethod"
    end
  end
  return l~contains(" connect") | l~contains("~connect")
::routine hasOne
  signal on syntax name no
  use strict arg c, name
  return c~method(name) \== .nil
no:
  return .false

::requires "OodFindFiles.cls"
::requires "OodUi.cls"
