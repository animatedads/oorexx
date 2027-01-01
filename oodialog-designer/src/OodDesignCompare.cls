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

/* OodDesignCompare.cls -- two designs (forms) compared by what they are:
   controls with their places and properties, events, methods, variables; not
   by the lines of the programs made of them.
     c = .OodDesignCompare~new(leftDesign, rightDesign)
     c~entries      -- OodDesignDifference: kind name what left right
     c~same   c~report
     c~marks(1)     -- for the canvas: control (in capitals) -> LEFT RIGHT MOVED CHANGED, of the left (2: the right)
   Kinds: FORM (a property), CONTROL (only there, renamed, or a property), PLACE
   (moved, sized), EVENT, METHOD, VARIABLE, SHARED, REQUIRES, ORDER (the tab
   order), TEXTS (languages and their texts), OTHER.
   Design: docs/COMPARE.md ("Two designs").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

::class OodDesignDifference public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute kind
::attribute name                          -- a control's, event's or method's name on the left (else: on the right)
::attribute other                         -- a renamed control's name on the right, else the same
::attribute what                          -- the property, or THERE (it is only on one side), NAME, CODE, THREAD, VALUE
::attribute left                          -- .nil: not there
::attribute right
::method init
  use strict arg kind, name, what, left, right, other = (name)
  self~kind = kind; self~name = name; self~what = what; self~left = left; self~right = right; self~other = other
::method isCode
  return self~what == "CODE" | (self~what == "THERE" & (self~kind == "EVENT" | self~kind == "METHOD"))
::method string
  l = self~left; if l == .nil then l = "-"
  r = self~right; if r == .nil then r = "-"
  n = self~name; if self~name \== self~other then n = n "->" self~other
  if self~isCode then return self~kind n self~what
  return self~kind n self~what":" short(l) "->" short(r)

::class OodDesignCompare public
::attribute entries get
::attribute leftDesign get
::attribute rightDesign get
::method init
  expose leftDesign rightDesign entries pairs
  use strict arg leftDesign, rightDesign
  entries = .array~new
  a = leftDesign; b = rightDesign
  do k over both(a~propNames("form")~makeArray(" "), b~propNames("form")~makeArray(" "))
    self~differ("FORM", "form", k, formProp(a, k), formProp(b, k))
  end
  self~pairControls
  do p over pairs
    l = p[1]; r = p[2]
    select
      when r == .nil then self~note("CONTROL", l~name, "THERE", l~type, .nil)
      when l == .nil then self~note("CONTROL", r~name, "THERE", .nil, r~type)
      otherwise do
        if l~name \== r~name then self~note("CONTROL", l~name, "NAME", l~name, r~name, r~name)
        place = .array~of(l~x l~y, r~x r~y); size = .array~of(l~w l~h, r~w r~h)
        if \l~kind~nonvisual then do
          self~differ("PLACE", l~name, "PLACE", place[1], place[2], r~name)
          self~differ("PLACE", l~name, "SIZE", size[1], size[2], r~name)
        end
        do k over both(l~props~allIndexes, r~props~allIndexes)
          self~differ("CONTROL", l~name, k~lower, l~prop(k), r~prop(k), r~name)
        end
      end
    end
  end
  -- the tab order of what both have
  ao = ""; bo = ""; at = .directory~new
  do p over pairs; if p[1] \== .nil & p[2] \== .nil then at[p[2]~name~upper] = p[1]~name; end
  do x over a~controls; do p over pairs; if p[1] == x & p[2] \== .nil then ao = ao x~name; end; end
  do x over b~controls; if at~hasIndex(x~name~upper) then bo = bo at[x~name~upper]; end
  self~differ("ORDER", "form", "ORDER", ao~strip, bo~strip)
  -- the code
  do p over .array~of(.array~of("form", "form"))~~appendAll(self~namePairs)
    seen = .set~new
    do side = 1 to 2
      n = p[side]; if n == "" then iterate
      d = .array~of(a, b)[side]
      do ev over d~eventNames(n)~makeArray(" ")
        if ev == "" | seen~hasItem(ev) then iterate
        seen~put(ev)
        l = ""; r = ""; lt = ""; rt = ""
        if p[1] \== "" then do; l = a~getEventCode(p[1], ev); lt = a~getEventThread(p[1], ev); end
        if p[2] \== "" then do; r = b~getEventCode(p[2], ev); rt = b~getEventThread(p[2], ev); end
        name = p[1]; if name == "" then name = p[2]
        other = p[2]; if other == "" then other = name
        self~code("EVENT", name"."ev, l, r, other"."ev)
        if l \== "" & r \== "" then self~differ("EVENT", name"."ev, "THREAD", lt, rt, other"."ev)
      end
    end
  end
  seen = .set~new
  do m over (a~methodNames b~methodNames)~space~makeArray(" ")
    if m == "" | seen~hasItem(m~upper) then iterate
    seen~put(m~upper)
    self~code("METHOD", m, a~getMethod(m), b~getMethod(m))
  end
  self~named("VARIABLE", a~varNames, b~varNames)
  self~named("SHARED", a~sharedNames, b~sharedNames)
  self~differ("REQUIRES", "form", "REQUIRES", a~requireNames~changeStr("0a"x, " "), b~requireNames~changeStr("0a"x, " "))
  lt = textsOf(a); rt = textsOf(b)
  if lt \== rt then self~note("TEXTS", "form", "TEXTS", lt, rt)
  if entries~items = 0 then if sourceOf(a) \== sourceOf(b) then self~note("OTHER", "form", "OTHER", sourceOf(a), sourceOf(b))
::method note private
  expose entries
  use strict arg kind, name, what, left, right, other = (name)
  entries~append(.OodDesignDifference~new(kind, name, what, left, right, other))
::method differ private
  use strict arg kind, name, what, left, right, other = (name)
  if left == right then return
  self~note(kind, name, what, left, right, other)
::method code private
  use strict arg kind, name, left, right, other = (name)
  if left == right then return
  select
    when left == "" then self~note(kind, name, "THERE", .nil, right, other)
    when right == "" then self~note(kind, name, "THERE", left, .nil, other)
    otherwise self~note(kind, name, "CODE", left, right, other)
  end
::method named private                    -- "name 09 value" lines
  use strict arg kind, left, right
  l = .directory~new; r = .directory~new; names = .array~new
  do pair over .array~of(.array~of(left, l), .array~of(right, r))
    do line over pair[1]~makeArray("0a"x)
      if line == "" then iterate
      parse var line n "09"x v
      pair[2][n~upper] = v
      if \names~hasItem(n~upper) then names~append(n~upper)
      if pair[2] == l | \l~hasIndex(n~upper) then shown.[n~upper] = n
    end
  end
  do n over names
    if l~hasIndex(n) & r~hasIndex(n) then self~differ(kind, shown.[n], "VALUE", l[n], r[n])
    else self~note(kind, shown.[n], "THERE", l[n], r[n])
  end
/* which control is which: by name and kind; then, of those left over, one of the
   same kind with the same id, or with the same text and place */
::method pairControls private
  expose leftDesign rightDesign pairs
  pairs = .array~new; taken = .identityTable~new
  do pass = 1 to 3
    do l over leftDesign~controls
      if taken~hasIndex(l) then iterate
      do r over rightDesign~controls
        if taken~hasIndex(r) | l~type \== r~type then iterate
        select case pass
          when 1 then fits = l~name~caselessEquals(r~name)
          when 2 then fits = l~id == r~id & nearly(l, r)
          otherwise fits = l~prop("text") == r~prop("text") & l~x l~y == r~x r~y
        end
        if \fits then iterate
        taken[l] = r; taken[r] = l
        leave
      end
    end
  end
  do l over leftDesign~controls; pairs~append(.array~of(l, taken[l])); end
  do r over rightDesign~controls; if \taken~hasIndex(r) then pairs~append(.array~of(.nil, r)); end
::method paired                           -- the controls that are one, by name: .array~of(left, right), .nil where there is none
  out = .array~new
  do p over self~namePairs
    l = p[1]; if l == "" then l = .nil
    r = p[2]; if r == "" then r = .nil
    out~append(.array~of(l, r))
  end
  return out
::method namePairs private
  expose pairs
  out = .array~new
  do p over pairs
    l = ""; r = ""
    if p[1] \== .nil then l = p[1]~name
    if p[2] \== .nil then r = p[2]~name
    out~append(.array~of(l, r))
  end
  return out
::method same
  expose entries
  return entries~items = 0
::method marks
  expose entries
  use strict arg side
  out = .directory~new
  do e over entries
    if wordPos(e~kind, "CONTROL PLACE EVENT") = 0 then iterate
    n = e~name; if side = 2 then n = e~other
    if e~kind == "EVENT" then parse var n n "."
    n = n~upper
    select
      when e~kind == "CONTROL" & e~what == "THERE" then do
        if e~left == .nil then do; if side = 2 then out[n] = "RIGHT"; end
        else if side = 1 then out[n] = "LEFT"
      end
      when e~kind == "PLACE" then do; if \out~hasIndex(n) then out[n] = "MOVED"; end
      when out~hasIndex(n) then if out[n] == "MOVED" then out[n] = "CHANGED"
      otherwise out[n] = "CHANGED"
    end
  end
  return out
::method report
  expose entries
  out = .array~new
  do e over entries; out~append(e~string); end
  return out

::routine both                            -- two lists as one, each name once, in order
  use strict arg a, b
  s = .set~new
  do x over a; s~put(x~lower); end
  do x over b; s~put(x~lower); end
  return s~allItems~sort
::routine nearly                          -- the same id says little when a control was taken out and another put in: something else must agree
  use strict arg l, r
  if l~prop("text") == r~prop("text") & l~prop("text") \== "" then return .true
  return l~x l~y == r~x r~y
::routine formProp
  use strict arg d, k
  signal on syntax name none
  return d~getProp("form", k)
none:
  return ""
::routine textsOf
  use strict arg d
  out = ""
  signal on syntax name done
  do l over d~resourceLines
    if l~word(1) == "languages" | l~word(1) == "string" then out = out || l || "0a"x
  end
  do l over d~languages; out = out || l || "0a"x || d~textsIn(l) || "0a"x; end
done:
  return out
::routine sourceOf
  use strict arg d
  t = d~resourceLines
  s = ""
  do l over t; if l~word(1) \== "designer" then s = s || l || "0a"x; end
  return s
::routine short
  use strict arg t
  t = t~string~translate(" ", "0a0d09"x)
  if t~length > 60 then return t~left(57)"..."
  return t

::requires "OodDesigner.cls"
