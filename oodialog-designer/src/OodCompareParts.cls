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

/* OodCompareParts.cls -- two texts compared by what is in them: classes,
   methods, routines, functions, paragraphs, steps, headings; not by lines.
   A part that stands elsewhere is moved, not taken out and put in; one with
   another name and much the same code is renamed.
     c = .OodPartsCompare~new(leftText, rightText, options, kind)
     c~entries     -- OodPartPair: name state moved left right (OodPart or .nil)
     c~count("CHANGED")   c~same   c~report
     oodPartsOf(kind, text)               -- one text's parts
   States: SAME; LAYOUT (the same code, laid out another way); COMMENT (only
   the comments differ); CHANGED; RENAMED; LEFT, RIGHT (only there).
   Design: docs/COMPARE.md ("By parts").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

::class OodPart public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-01"
::attribute name                          -- with its class: Shop.add
::attribute kind                          -- class, method, routine, function, paragraph, step, heading, start ...
::attribute from                          -- its lines, the comment above it with it
::attribute to
::attribute at                            -- the line with its name
::attribute text
::attribute code                          -- its tokens as one string; notes: its comments' words
::attribute notes
::attribute body                          -- its tokens without its own name: what a renamed one has in common
::method init
  use strict arg name, kind, at
  self~name = name; self~kind = kind; self~at = at; self~from = at; self~to = at
::method string
  return self~kind self~name self~from"-"self~to

::class OodPartPair public
::attribute left
::attribute right
::attribute state
::attribute moved                         -- it stands elsewhere among the parts both have
::method init
  use strict arg left, right, state
  self~left = left; self~right = right; self~state = state; self~moved = .false
::method name
  if self~left == .nil then return self~right~name
  if self~state == "RENAMED" then return self~left~name "->" self~right~name
  return self~left~name
::method kind
  if self~left == .nil then return self~right~kind
  return self~left~kind
::method differs                          -- laid out anew is no difference
  return self~moved | (self~state \== "SAME" & self~state \== "LAYOUT")

::class OodPartsCompare public
::attribute entries get                   -- in the order of the right text; what is only on the left where it stood
::attribute leftParts get
::attribute rightParts get
::attribute kind get
::method init
  expose entries leftParts rightParts kind
  use strict arg leftText, rightText, options = (.OodCompareOptions~new), kind = ""
  if kind == "" then kind = options~codeKind
  if kind == "" then kind = oodSourceKind("", leftText)
  leftParts = oodPartsOf(kind, leftText); rightParts = oodPartsOf(kind, rightText)
  partner = .identityTable~new            -- a right part's left one
  taken = .identityTable~new
  -- by name: of several with one name, first those with the same code
  byName = .directory~new
  do p over leftParts
    k = nameKey(kind, p)
    if \byName~hasIndex(k) then byName[k] = .array~new
    byName[k]~append(p)
  end
  do pass = 1 to 2
    do q over rightParts
      if partner~hasIndex(q) then iterate
      list = byName~at(nameKey(kind, q))
      if list == .nil then iterate
      do p over list
        if taken~hasIndex(p) then iterate
        if pass = 1 & p~code \== q~code then iterate
        partner[q] = p; taken[p] = q; leave
      end
    end
  end
  -- by what is in them: the most alike of those left over, at least two thirds the same words
  renamed = .identityTable~new
  do forever
    best = 2 / 3; bp = .nil; bq = .nil
    do q over rightParts
      if partner~hasIndex(q) | q~kind == "start" then iterate
      do p over leftParts
        if taken~hasIndex(p) | p~kind \== q~kind then iterate
        if min(words2(p~body), words2(q~body)) < 8 then iterate   -- (too short to say)
        s = alikeKeys(p, q)
        if s > best then do; best = s; bp = p; bq = q; end
      end
    end
    if bq == .nil then leave
    partner[bq] = bp; taken[bp] = bq; renamed[bq] = 1
  end
  -- what both have, in the left's order: the longest rising run stays; the others are moved
  place = .identityTable~new
  do i = 1 to leftParts~items; place[leftParts[i]] = i; end
  seq = .array~new; who = .array~new
  do q over rightParts
    if partner~hasIndex(q) then do; seq~append(place[partner[q]]); who~append(q); end
  end
  stays = risingRun(seq)
  still = .identityTable~new
  do i over stays; still[who[i]] = 1; end
  -- the entries
  entries = .array~new
  done = 0                                -- left parts said so far
  do q over rightParts
    p = partner[q]
    if p \== .nil & still~hasIndex(q) then do
      do i = done + 1 to place[p] - 1
        if \taken~hasIndex(leftParts[i]) then entries~append(.OodPartPair~new(leftParts[i], .nil, "LEFT"))
      end
      done = place[p]
    end
    if p == .nil then do; entries~append(.OodPartPair~new(.nil, q, "RIGHT")); iterate; end
    state = "CHANGED"
    if renamed~hasIndex(q) then state = "RENAMED"
    else if p~text == q~text then state = "SAME"
    else if p~code == q~code then do
      state = "LAYOUT"
      if p~notes \== q~notes & \options~ignoreComments then state = "COMMENT"
    end
    e = .OodPartPair~new(p, q, state)
    e~moved = \still~hasIndex(q)
    entries~append(e)
  end
  do i = done + 1 to leftParts~items
    if \taken~hasIndex(leftParts[i]) then entries~append(.OodPartPair~new(leftParts[i], .nil, "LEFT"))
  end
::method count
  expose entries
  use strict arg state
  n = 0
  do e over entries
    if state == "MOVED" then n += e~moved
    else n += (e~state == state)
  end
  return n
::method same
  expose entries
  do e over entries; if e~differs then return .false; end
  return .true
::method report                           -- a line for each part that differs (all: for every one)
  expose entries
  use strict arg all = .false
  out = .array~new
  do e over entries
    if \all & \e~differs then iterate
    l = "-"; r = "-"
    if e~left \== .nil then l = e~left~from"-"e~left~to
    if e~right \== .nil then r = e~right~from"-"e~right~to
    m = e~state; if e~moved then if m == "SAME" then m = "MOVED"; else m = m"+MOVED"
    out~append(m~left(14) l~left(11) r~left(11) e~kind e~name)
  end
  return out

::routine nameKey                         -- Rexx, COBOL, SQL and JCL names have no case
  use strict arg kind, p
  if wordPos(kind, "rexx cobol sql jcl") > 0 then return p~kind p~name~upper
  return p~kind p~name
::routine words2
  use strict arg t
  if t == "" then return 0
  return t~countStr("00"x) + 1
::routine alikeKeys                       -- 0 to 1: how many tokens two parts have in common
  use strict arg p, q
  a = bagOf(p); b = bagOf(q)
  c = 0
  do k over a~allIndexes
    o = b[k]
    if o \== .nil then c += min(o, a[k])
  end
  return 2 * c / max(1, words2(p~body) + words2(q~body))
::routine bagOf
  use strict arg p
  d = .table~new
  do k over p~body~makeArray("00"x)
    n = d[k]; if n == .nil then n = 0
    d[k] = n + 1
  end
  return d
::routine risingRun                       -- the longest rising run of an array of numbers: its indexes
  use strict arg seq
  tails = .array~new; prev = .array~new
  do i = 1 to seq~items
    lo = 1; hi = tails~items + 1
    do while lo < hi
      mid = (lo + hi) % 2
      if seq[tails[mid]] < seq[i] then lo = mid + 1
      else hi = mid
    end
    if lo > 1 then prev[i] = tails[lo - 1]
    else prev[i] = 0
    tails[lo] = i
  end
  out = .array~new
  if tails~items = 0 then return out
  i = tails[tails~items]
  do while i > 0; out~insert(i, .nil); i = prev[i]; end
  return out

/* ---- one text's parts ---- */
::routine oodPartsOf public
  use strict arg kind, text
  s = oodSourceOf(kind, text)
  select case kind
    when "rexx" then heads = headsOfRexx(s)
    when "python" then heads = headsOfPython(s)
    when "cobol" then heads = headsOfCobol(s)
    when "jcl" then heads = headsOfJcl(s)
    when "sql" then heads = headsOfSql(s)
    when "text" then heads = headsOfText(s)
    when "c", "java", "javascript" then heads = headsOfC(s, kind)
    otherwise heads = .array~new
  end
  out = .array~new
  do h over heads                         -- (one line begins one part)
    if out~items > 0 then if out[out~items]~at >= h~at then iterate
    out~append(h)
  end
  n = s~lines~items
  do i = 1 to out~items                   -- comments straight above a part are its own
    a = out[i]~at; low = 1
    if i > 1 then low = out[i - 1]~at + 1
    do while a > low
      if s~firstOf(a - 1) \= s~firstOf(a) then leave      -- code on the line above
      if s~lines[a - 1]~strip == "" then leave
      a -= 1
    end
    out[i]~from = a
    if i > 1 then out[i - 1]~to = a - 1
  end
  if out~items > 0 then out[out~items]~to = n
  first = n + 1
  if out~items > 0 then first = out[1]~from
  if first > 1 then do                    -- what stands before the first
    p = .OodPart~new("(start)", "start", 1); p~to = first - 1
    out~insert(p, .nil)
  end
  do p over out
    p~text = s~lines~section(p~from, p~to - p~from + 1)~makeString("L", "0a"x)~strip("T", "0a"x)
    p~code = s~lineKeys(p~from, p~to); p~notes = s~note~lineKeys(p~from, p~to)
    p~body = s~lineKeys(p~at + 1, p~to)
  end
  return out
::routine headsOfRexx
  use strict arg s
  out = .array~new; owner = ""
  k = s~key; n = k~items
  do i = 1 to n - 1
    if k[i] \== "O::" then iterate
    what = k[i + 1]~substr(2)~lower
    name = ""
    if i + 2 <= n then if k[i + 2] \== ";" then name = nameIn(s, i + 2)
    select case what
      when "class" then do; owner = name; out~append(.OodPart~new(name, "class", s~line[i])); end
      when "method", "attribute", "constant" then do
        half = ""                         -- an attribute's get and set are two
        if what == "attribute" then do j = i + 3 to n while k[j] \== ";"
          if k[j] == "WGET" | k[j] == "WSET" then half = " "k[j]~substr(2)~lower
        end
        do j = i + 3 to n while k[j] \== ";"
          if k[j] == "WCLASS" then half = half "class"
        end
        if owner \== "" then name = owner"."name
        out~append(.OodPart~new(name || half, what, s~line[i]))
      end
      otherwise out~append(.OodPart~new(name, what, s~line[i]))     -- routine, requires, resource, options, annotate
    end
  end
  return out
::routine nameIn                          -- a token as it is written, its quotes off
  use strict arg s, i
  return s~lines[s~line[i]]~substr(s~col[i], s~len[i])~strip("B", '"')~strip("B", "'")
::routine headsOfPython
  use strict arg s
  out = .array~new; k = s~key; depth = 0
  owners = .array~new; levels = .array~new -- the classes we are in
  inDef = .array~new                      -- the depth of the def we are in: what is inside it is its own
  deco = 0
  do i = 1 to k~items
    if k[i] == "in" then do; depth += 1; iterate; end
    if k[i] == "out" then do
      depth -= 1
      do while levels~items > 0
        if levels[levels~items] < depth then leave
        levels~delete(levels~items); owners~delete(owners~items)
      end
      if inDef~items > 0 then if inDef[1] >= depth then inDef~empty
      iterate
    end
    start = .true                         -- does a statement start here?
    if i > 1 then start = wordPos(k[i - 1], "; in out") > 0
    if start & inDef~items > 0 then if inDef[1] >= depth then inDef~empty   -- (a def on one line has no in and out)
    if \start | inDef~items > 0 then iterate
    if k[i] == "@" then do; if deco = 0 then deco = s~line[i]; iterate; end
    j = i; if k[i] == "async" then j = i + 1
    if j < k~items then if k[j] == "def" | k[j] == "class" then do
      name = (owners~makeString("L", ".")"."k[j + 1])~strip("L", ".")
      what = "function"
      if k[j] == "class" then what = "class"
      else if owners~items > 0 then what = "method"
      at = s~line[i]; if deco > 0 then at = deco
      out~append(.OodPart~new(name, what, at))
      if k[j] == "class" then do; owners~append(k[j + 1]); levels~append(depth); end
      else inDef~append(depth)
    end
    deco = 0
  end
  return out
::routine headsOfCobol
  use strict arg s
  out = .array~new; k = s~key; at = 1; section = ""; inCode = .false
  do e over s~chunkEnd
    n = e - at + 1
    one = k[at]
    select
      when n >= 2 & k[min(at + 1, k~items)] == "DIVISION" then do
        out~append(.OodPart~new(one "DIVISION", "division", s~line[at])); inCode = (one == "PROCEDURE"); section = ""
      end
      when n >= 2 & k[min(at + 1, k~items)] == "SECTION" then do; section = one; out~append(.OodPart~new(one, "section", s~line[at])); end
      when inCode & n = 2 & s~col[at] < 12 then out~append(.OodPart~new(one, "paragraph", s~line[at]))
      otherwise nop
    end
    at = e + 1
  end
  return out
::routine headsOfJcl
  use strict arg s
  out = .array~new; k = s~key; at = 1
  do e over s~chunkEnd
    if e > at then if k[at]~left(2) == "//" then if wordPos(k[at + 1], "JOB EXEC PROC") > 0 then do
      what = "step"; if k[at + 1] \== "EXEC" then what = k[at + 1]~lower
      out~append(.OodPart~new(k[at]~substr(3), what, s~line[at]))
    end
    at = e + 1
  end
  return out
::routine headsOfSql
  use strict arg s
  out = .array~new; k = s~key; at = 1
  do e over s~chunkEnd
    if k[at] == "CREATE" then do i = at + 1 to min(at + 8, e - 1)
      if wordPos(k[i], "TABLE VIEW INDEX PROCEDURE FUNCTION TRIGGER SEQUENCE TYPE") = 0 then iterate
      j = i + 1
      if k[j] == "IF" then j += 3         -- IF NOT EXISTS
      name = ""
      do while j <= e                     -- schema.name
        name ||= k[j]
        if j + 1 > e then leave
        if k[j + 1] \== "." then leave
        name ||= "."; j += 2
      end
      out~append(.OodPart~new(name, k[i]~lower, s~line[at]))
      leave
    end
    at = e + 1
  end
  return out
::routine headsOfText                     -- Markdown's headings
  use strict arg s
  out = .array~new; fence = .false
  do i = 1 to s~lines~items
    l = s~lines[i]
    if l~strip~left(3) == "```" then fence = \fence
    if fence | l~left(1) \== "#" then iterate
    n = l~verify("#") - 1
    if n < 1 | n > 6 then iterate
    if l~substr(n + 1, 1) \== " " then iterate
    out~append(.OodPart~new(l~substr(n + 1)~strip~strip("T", "#")~strip, "heading", i))
  end
  return out
/* Braces.  Where a declaration can stand (outside everything, or straight inside
   a class), what stands before a { says what it is: ... name ( ... ) {  is a
   function, class Name ... {  a class.  Anything else with braces is passed over. */
::routine headsOfC
  use strict arg s, kind
  out = .array~new; k = s~key; n = k~items
  owners = .array~new; open = .array~new  -- for each { we are in: CLASS, PART (a namespace: nothing), or BODY
  start = 1                               -- where the declaration here began
  i = 1
  do while i <= n
    t = k[i]
    if t == ";" | t~left(2) == "##" then start = i + 1      -- (## ...: a line of the preprocessor's)
    else if t~left(1) == "#" & kind == "c" & t~length > 1 & i = start then start = i + 1   -- (a continued one)
    else if t == "}" then do
      if open~items > 0 then do
        if open[open~items] == "CLASS" then owners~delete(owners~items)
        open~delete(open~items)
      end
      start = i + 1
    end
    else if t == "{" then do
      what = "BODY"
      c = 0                               -- class Name, looked for before any ( or =
      do j = start to i - 1
        if k[j] == "(" | k[j] == "=" then leave
        if wordPos(k[j], "class interface struct enum record union trait") > 0 then c = j
      end
      if c > 0 then if c + 1 < i then do
        name = k[c + 1]
        if \isName(name) then c = 0
      end
      else c = 0
      select
        when c > 0 then do
          owners~append(name)
          out~append(.OodPart~new(owners~makeString("L", "."), "class", s~line[start]))
          what = "CLASS"
        end
        when i > start & wordPos(k[start], "namespace extern module") > 0 then what = "PART"
        otherwise do
          f = functionName(k, start, i, kind)
          if f \== "" then do
            p = "function"; if owners~items > 0 then do; p = "method"; f = owners~makeString("L", ".")"."f; end
            out~append(.OodPart~new(f, p, s~line[start]))
          end
        end
      end
      if what == "BODY" then do           -- passed over to its }
        deep = 1
        do while i < n & deep > 0
          i += 1
          if k[i] == "{" then deep += 1
          if k[i] == "}" then deep -= 1
        end
        start = i + 1
      end
      else do; open~append(what); start = i + 1; end
    end
    i += 1
  end
  return out
::routine functionName                    -- "" when what stands before the { at b is no function
  use strict arg k, a, b, kind
  if kind == "javascript" then do         -- const name = (...) => {   const name = function (...) {
    j = a
    do while j < b & wordPos(k[j], "export default async") > 0; j += 1; end
    if j + 2 < b then if wordPos(k[j], "const let var") > 0 & k[j + 2] == "=" then do
      do i = j + 3 to b - 1; if k[i] == "function" | k[i] == "=>" then return k[j + 1]; end
      if k[b - 1] == "=" | k[b - 1] == ">" then return k[j + 1]
      return ""
    end
  end
  do i = a to b - 1                       -- the first ( that a name stands before
    if k[i] == "=" then return ""
    if k[i] \== "(" | i = a then iterate
    if i > a + 1 then if k[i - 2] == "@" then do      -- @Name(...) is no name of the function's
      deep = 1
      do while i < b - 1 & deep > 0
        i += 1
        if k[i] == "(" then deep += 1
        if k[i] == ")" then deep -= 1
      end
      iterate
    end
    if \isName(k[i - 1]) then return ""
    if wordPos(k[i - 1], "if for while switch catch return sizeof do else") > 0 then return ""
    name = k[i - 1]
    j = i - 2
    if j >= a then if k[j] == "~" then do; name = "~"name; j -= 1; end
    do while j > a                        -- Shop::add
      if k[j] \== "::" then leave
      if \isName(k[j - 1]) then leave
      name = k[j - 1]"::"name; j -= 2
    end
    return name
  end
  return ""
::routine isName
  use strict arg t
  if t == "" then return .false
  if t~left(1)~dataType("W") then return .false
  return t~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_$#" || xrange("80"x, "FF"x)) = 0
::requires "OodSource.cls"
::requires "OodCompare.cls"
