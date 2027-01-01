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

/* OodDesignTake.cls -- (v0.103) a difference between two designs taken over from one to
   the other.
     t = .OodDesignTake~new(leftDesign, rightDesign)
     t~compared                       -- the OodDesignCompare as they are now
     why = t~take(entry, "LEFT")      -- the left has it: the right gets it; "": done, else why not
     n = t~takeAll("LEFT")            -- everything; .array~of(how many, why-nots)
     t~undo                           -- "" when there is nothing to take back, else "LEFT" or "RIGHT": which one changed
     t~changed(1)                     -- has the left been changed?  (2: the right)
   A design refuses what it would refuse anybody (a name that is taken); then it is
   as it was.
   Design: docs/COMPARE.md ("Two designs").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */
::class OodDesignTake public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute compared get
::attribute designs get
::method init
  expose designs compared steps marks
  use strict arg left, right
  designs = .array~of(left, right); steps = .array~new; marks = .array~of(0, 0)
  compared = .OodDesignCompare~new(left, right)
::method changed
  expose marks
  use strict arg side
  return marks[side] \= 0
::method kept                             -- what one side is now has been saved
  expose marks steps
  use strict arg side
  marks[side] = 0
  do s over steps; if s[1] = side then s[3] = 1; end        -- (an earlier state is a changed one, from now on)
::method canUndo
  expose steps
  return steps~items > 0
::method undo
  expose designs steps marks compared
  if steps~items = 0 then return ""
  s = steps[steps~items]; steps~delete(steps~items)
  designs[s[1]]~takeState(s[2])
  marks[s[1]] = s[3]
  compared = .OodDesignCompare~new(designs[1], designs[2])
  return "LEFT RIGHT"~word(s[1])
::method take
  expose designs steps marks compared
  use strict arg e, from
  a = 1; if from~upper == "RIGHT" then a = 2
  b = 3 - a
  was = designs[b]~state
  signal on syntax name refused
  self~carry(e, designs[a], designs[b], a)
  signal off syntax
  steps~append(.array~of(b, was, marks[b])); marks[b] = 1
  compared = .OodDesignCompare~new(designs[1], designs[2])
  return ""
refused:
  designs[b]~takeState(was)
  return said(condition("O"))
::method takeAll                          -- as one step
  expose designs steps marks compared
  use strict arg from
  a = 1; if from~upper == "RIGHT" then a = 2
  b = 3 - a
  was = designs[b]~state; before = steps~items; mark = marks[b]
  n = 0; why = .array~new
  do round = 1 to 6                       -- (a name may be free only after another has gone)
    why~empty; some = .false
    todo = compared~entries
    do i = todo~items to 1 by -1          -- what is to go goes first, and every change is looked at as it then is
      if here(todo[i], a) == .nil & todo[i]~what == "THERE" then do; w = self~take(todo[i], from); if w == "" then do; n += 1; some = .true; end; end
    end
    do e over todo
      if here(e, a) == .nil & e~what == "THERE" then iterate
      if \self~stillThere(e) then iterate
      w = self~take(e, from)
      if w == "" then do; n += 1; some = .true; end
      else why~append(e~name":" w)
    end
    if compared~same | \some then leave
  end
  do while steps~items > before; steps~delete(steps~items); end
  if n > 0 then steps~append(.array~of(b, was, mark))
  return .array~of(n, why)
::method stillThere private
  expose compared
  use strict arg e
  do x over compared~entries
    if x~kind == e~kind & x~name == e~name & x~what == e~what then return .true
  end
  return .false
/* one difference: to gets what from has */
::method carry private
  use strict arg e, from, to, a
  value = here(e, a)
  mine = e~name; its = e~other            -- its name in from, in to
  if a = 2 then do; mine = e~other; its = e~name; end
  select case e~kind
    when "FORM" then to~setProp("form", e~what, value)
    when "PLACE" then do
      s = from~control(mine); t = to~control(its)
      if e~what == "PLACE" then do; t~x = s~x; t~y = s~y; end      -- (as it is there, over the form's edge, too)
      else do; t~w = s~w; t~h = s~h; end
    end
    when "CONTROL" then select
      when e~what == "THERE" & value == .nil then to~removeControl(mine)        -- (a control of one side only has one name)
      when e~what == "THERE" then self~copyControl(from, to, mine)
      when e~what == "NAME" then to~renameControl(to~control(its), mine)
      otherwise self~property(from, to, from~control(mine), to~control(its), e~what)
    end
    when "EVENT" then do
      parse var mine n "." ev; parse var its t "."
      if e~what == "THREAD" then to~setEventThread(t, ev, value)
      else do
        if value == .nil then value = ""
        to~setEventCode(t, ev, value)
        if value \== "" then self~thread(from, to, n, t, ev)
      end
    end
    when "METHOD" then do; if value == .nil then value = ""; to~setMethod(mine, value); end
    when "VARIABLE" then if value == .nil then to~removeVar(mine); else to~setVar(mine, value)
    when "SHARED" then if value == .nil then to~removeShared(mine); else to~setShared(mine, value)
    when "REQUIRES" then do
      do r over to~requireNames~makeArray("0a"x); to~removeRequire(r); end
      do r over from~requireNames~makeArray("0a"x); if r \== "" then to~addRequire(r); end
    end
    when "ORDER" then self~order(from, to)
    when "TEXTS" then self~texts(from, to)
    otherwise to~takeState(from~state)    -- (OTHER: nothing else differs, but an id, or where a timer's sign stands)
  end
::method thread private
  use strict arg from, to, n, t, ev
  w = from~getEventThread(n, ev)
  if w \== "" & w \== "timer" then if to~getEventThread(t, ev) \== w then to~setEventThread(t, ev, w)
::method property private                 -- as the design that has it keeps it
  use strict arg from, to, s, t, key
  v = s~prop(key)
  if wordPos(key~lower, from~propNames(s~name)~lower) > 0 & wordPos(key~lower, to~propNames(t~name)~lower) > 0 then do
    signal on syntax name asIs            -- (what it refuses, a page on a tab that it has not, stays refused)
    to~setProp(t~name, key, v)
    return
  end
  t~setProp(key, v)
  return
asIs:
  raise syntax 93.900 array(said(condition("O")))
::method copyControl private
  use strict arg from, to, name
  s = from~control(name)
  new = to~addControl(s~type, s~x, s~y)
  t = to~control(new)
  if \new~caselessEquals(s~name) | new \== s~name then to~renameControl(t, s~name)
  idFree = .true
  do c over to~controls; if c \== t & c~id == s~id then idFree = .false; end
  if idFree then t~id = s~id
  if \s~kind~nonvisual then do; t~x = s~x; t~y = s~y; t~w = s~w; t~h = s~h; end
  do k over s~props~allIndexes
    if t~prop(k) \== s~prop(k) then t~setProp(k, s~prop(k))
  end
  page = s~prop("page")                   -- on a page only where that page is
  if page~pos(":") > 0 then do
    parse var page tab ":"
    there = .false
    do c over to~controls; if c~name~caselessEquals(tab) then there = .true; end
    if \there then t~setProp("page", "")
  end
  do ev over from~eventNames(s~name)~makeArray(" ")
    if ev == "" then iterate
    code = from~getEventCode(s~name, ev)
    if code == "" then iterate
    to~setEventCode(t~name, ev, code)
    self~thread(from, to, s~name, t~name, ev)
  end
  -- its place in the tab order: after the one that stands before it there
  list = to~controls; before = .nil
  do c over from~controls
    if c == s then leave
    do x over list; if x~name~caselessEquals(c~name) & x \== t then before = x; end
  end
  list~delete(list~index(t))
  if before == .nil then list~insert(t, .nil); else list~insert(t, list~index(before))
::method order private                    -- the controls both have, in the order of the other; the rest where they are
  expose compared
  use strict arg from, to
  list = to~controls; wanted = .array~new
  pairs = .directory~new
  do p over compared~paired
    x = 1; y = 2; if compared~rightDesign == from then do; x = 2; y = 1; end
    if p[x] == .nil | p[y] == .nil then iterate
    pairs[p[x]~upper] = p[y]
  end
  do c over from~controls; if pairs~hasIndex(c~name~upper) then wanted~append(to~control(pairs[c~name~upper])); end
  n = 0; out = .array~new
  do c over list
    if wanted~hasItem(c) then do; n += 1; out~append(wanted[n]); end
    else out~append(c)
  end
  list~empty; list~appendAll(out)
::method texts private                    -- the languages, and every key's text in them
  use strict arg from, to
  langs = from~languages~makeString("L", " ")
  if to~languages~items > 0 & from~languages~items > 0 then if to~languages[1] \== from~languages[1] then to~setLanguages("")
  if to~languages~makeString("L", " ") \== langs then to~setLanguages(langs)
  if from~languages~items = 0 then return
  keys = from~nlsKeys; its = to~nlsKeys
  have = .set~new; do k over its; have~put(k~upper); end
  theirs = .set~new; do k over keys; theirs~put(k~upper); end
  do k over its                           -- an event's text that is not there goes
    if \theirs~hasIndex(k~upper) & to~userString(k) \== .nil then to~removeString(k)
  end
  do k over keys
    if \have~hasIndex(k~upper) then do
      if from~userString(k) == .nil then iterate        -- (a control's that is not here)
      to~addString(k, from~baseText(k))
    end
    do l over from~languages
      t = from~stringIn(l, k)
      if to~stringIn(l, k) == t then iterate
      if l == from~baseLanguage & t == "" & from~userString(k) \== .nil then iterate
      to~setString(l, k, t)
    end
  end

::routine here                            -- what an entry has on one side
  use strict arg e, side
  if side = 1 then return e~left
  return e~right
::routine said
  use strict arg c
  if c~message == .nil then return c~errortext
  return c~message

::requires "OodDesignCompare.cls"
::requires "OodUi.cls"
