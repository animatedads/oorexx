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

/* OodEditSearch.cls -- search and replace for OodRichEdit.  How a match is
   found and what replaces it is a handler's: OodSearchHandler is the
   interface; OodRexxSearch, the default, matches with ooRexx's own regular
   expressions (rxregexp.cls) or, with regex off, with pos.  Hand the editor
   another handler (editor~searcher = ...) to change either.
   Design: docs/RICHEDIT.md ("Search and replace").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.5).                                                  */

/* OodSearchOptions: what to look for and how. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodSearchOptions public
::attribute pattern
::attribute replacement
::attribute regex                      -- .true: pattern is an ooRexx regular expression
::attribute matchCase
::attribute wholeWord
::attribute wrap                       -- past the end, go on from the start
::attribute asCode                     -- the pattern is code: its layout does not matter, $1 to $9 stand for any piece
::attribute codeKind                   -- as code: which reader (OodSource.cls); "": text
::method init
  expose pattern replacement regex matchCase wholeWord wrap asCode codeKind
  asCode = .false; codeKind = "rexx"
  use strict arg pattern = "", replacement = "", regex = .false, matchCase = .false, wholeWord = .false, wrap = .true
::method copy
  expose pattern replacement regex matchCase wholeWord wrap asCode codeKind
  o = .OodSearchOptions~new(pattern, replacement, regex, matchCase, wholeWord, wrap)
  o~asCode = asCode; o~codeKind = codeKind
  return o
::method flags                         -- "Rx Aa W" style: what is on, for the find bar
  expose regex matchCase wholeWord asCode
  out = ""
  if regex then out = out "regex"
  if matchCase then out = out "case"
  if wholeWord then out = out "word"
  if asCode then out = out "code"
  return out~strip

/* OodSearchMatch: where a match is, and its text. */
::class OodSearchMatch public
::attribute start
::attribute length
::attribute text
::attribute pieces                     -- as code: what $1 to $9 stood for, by number
::method init
  expose start length text pieces
  pieces = .nil
  use strict arg start, length, text
::method end
  expose start length
  return start + length

/* OodSearchHandler: the interface.  Override either method:
     find(text, options, from, backwards) -> an OodSearchMatch or .nil:
       forwards, the first match starting at or after offset from;
       backwards, the last one ending at or before from
     replacementFor(match, options) -> the text that replaces it
     check(options) -> "" if the pattern can be used, else why not        */
::class OodSearchHandler public
::method find
  use strict arg text, options, from = 1, backwards = .false
  return .nil
::method replacementFor
  use strict arg match, options
  return options~replacement
::method check
  use strict arg options
  return ""
-- every match, in order, none overlapping (for Replace All and the count)
::method findAll
  use strict arg text, options
  out = .array~new
  at = 1
  do forever
    m = self~find(text, options, at, .false)
    if m == .nil then leave
    out~append(m)
    at = m~end
    if m~length = 0 then at += 1          -- an empty match: step past it
    if at > text~length then leave
  end
  return out

/* OodRexxSearch: the default.  Regex on: an ooRexx RegularExpression
   (rxregexp.cls; its syntax, MAXIMAL matching); it has no case-insensitive
   mode, so with Match Case off the pattern and the text are both lowered,
   which is right for letters and leaves escapes alone only if they are not
   letters.  Regex off: the pattern as plain text, by pos or caselessPos.
   Whole Word: a match must not have a word character either side of it.
   The replacement is the replacement text as it stands: rxregexp has no
   groups to refer to. */
::class OodRexxSearch public subclass OodSearchHandler
::attribute wordChars
::method init
  expose wordChars cache
  wordChars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
  cache = .nil
::method check
  use strict arg options
  if options~pattern == "" then return "nothing to find"
  if options~asCode then return oodCodePatternWhy(options)
  if \options~regex then return ""
  signal on syntax name bad
  self~regexFor(options)
  return ""
bad:
  return "not a regular expression ooRexx understands:" options~pattern
::method replacementFor                 -- as code: $1 to $9 are what they stood for in the match
  use strict arg match, options
  r = options~replacement
  if \options~asCode | match~pieces == .nil then return r
  out = ""
  do forever
    p = r~pos("$")
    if p = 0 then return out || r
    d = r~substr(p + 1, 1)
    out ||= r~left(p - 1)
    if d~matchChar(1, "123456789") then if match~pieces~hasIndex(d) then do; out ||= match~pieces[d]; r = r~substr(p + 2); iterate; end
    out ||= "$"; r = r~substr(p + 1)
  end
::method findAll
  use strict arg text, options
  if options~asCode then return self~codeMatches(text, options)
  forward class (super)
::method codeMatches private             -- (kept: the editor asks for the same several times)
  expose codeText codeKey codeFound
  use strict arg text, options
  k = options~pattern || "00"x || options~matchCase || options~codeKind
  if var("CODETEXT") then if codeKey == k then if codeText == text then return codeFound
  codeFound = oodFindCode(text, options)
  codeText = text; codeKey = k
  return codeFound
::method regexFor private               -- one compiled expression per pattern and case
  expose cache cacheKey
  use strict arg options
  p = options~pattern
  if \options~matchCase then p = p~lower
  key = p || "00"x || options~matchCase
  if cache \== .nil & cacheKey == key then return cache
  cache = .RegularExpression~new(p, "MAXIMAL")
  cacheKey = key
  return cache
::method find
  use strict arg text, options, from = 1, backwards = .false
  if self~check(options) \== "" then return .nil
  if options~asCode then do
    last = .nil
    do m over self~codeMatches(text, options)
      if \backwards & m~start >= from then return m
      if backwards then do; if m~end > from then leave; last = m; end
    end
    return last
  end
  if backwards then do                   -- the last match that ends at or before from
    last = .nil
    at = 1
    do forever
      m = self~findFrom(text, options, at)
      if m == .nil then leave
      if m~end > from then leave
      last = m
      at = m~start + max(1, m~length)
    end
    return last
  end
  return self~findFrom(text, options, max(1, from))
::method findFrom private                -- the first match starting at or after from
  use strict arg text, options, from
  hay = text
  if \options~matchCase then hay = hay~lower
  at = from
  do while at <= hay~length + 1
    m = self~firstAt(hay, options, at)
    if m == .nil then return .nil
    if \options~wholeWord | self~isWhole(hay, m) then
      return .OodSearchMatch~new(m[1], m[2], text~substr(m[1], m[2]))
    at = m[1] + 1                        -- not a whole word: look on from the next character
  end
  return .nil
::method firstAt private                 -- [start, length] of the first match in hay at or after at
  use strict arg hay, options, at
  if \options~regex then do
    p = options~pattern
    if \options~matchCase then p = p~lower
    q = hay~pos(p, at)
    if q = 0 then return .nil
    return .array~of(q, p~length)
  end
  re = self~regexFor(options)
  rest = hay~substr(at)
  q = re~pos(rest)
  if q = 0 then return .nil
  return .array~of(at + q - 1, re~position - q + 1)
::method isWhole private
  expose wordChars
  use strict arg hay, m
  before = ""                            -- (no substr(0): Rexx evaluates both sides of an if's &)
  if m[1] > 1 then before = hay~substr(m[1] - 1, 1)
  after = hay~substr(m[1] + m[2], 1)
  return (before == "" | wordChars~pos(before) = 0) & (after == "" | wordChars~pos(after) = 0)

/* ---- as code ----
   The pattern is read by the language's reader, as the text is, and token is
   held against token.  "x=x+1" finds "x = x + 1", also over two lines.
   $1 to $9: any piece of a statement whose brackets are closed, the shortest
   that lets the rest fit; the same number twice is the same piece twice. */
::routine oodCodePattern                  -- .array~of(keys, which are pieces)
  use strict arg options
  p = options~pattern
  do d = 1 to 9; p = p~changeStr("$"d, "OODPIECE"d); end
  s = oodSourceOf(options~codeKind, p)
  keys = .array~new; pieces = .array~new
  n = s~key~items
  if n > 1 then if s~key[n] == ";" & s~len[n] = 0 then n -= 1   -- (the pattern's own end is no statement's end)
  if n > 1 then if s~key[n] == "para" then n -= 1
  do i = 1 to n
    k = s~key[i]
    keys~append(k)
    q = k~pos("OODPIECE")
    if q > 0 & q <= 3 & k~length = q + 8 then pieces[i] = k~right(1)
  end
  return .array~of(keys, pieces)
::routine oodCodePatternWhy public
  use strict arg options
  p = oodCodePattern(options)
  if p[1]~items = 0 then return "no code in it to find"
  if p[2]~items = p[1]~items then return "it needs something besides $1"
  if p[2]~hasIndex(1) then return "it cannot begin with $1"
  return ""
::routine oodFindCode public              -- every match, in order, none overlapping
  use strict arg text, options
  out = .array~new
  p = oodCodePattern(options)
  want = p[1]; pieces = p[2]
  s = oodSourceOf(options~codeKind, text)
  key = s~key
  if \options~matchCase then do
    do i = 1 to want~items; want[i] = want[i]~upper; end
    up = .array~new(key~items)
    do i = 1 to key~items; up[i] = key[i]~upper; end
    key = up
  end
  first = want[1]
  if first~left(1) == "+" & first \== "+" then first = first~substr(2)
  starts = lineStarts(text)
  n = key~items
  i = 1
  do while i <= n
    if key[i] \== first then if key[i] \== "+"first | options~codeKind \== "rexx" then do; i += 1; iterate; end
    taken = .directory~new
    e = fits(key, i + 1, n, want, 2, pieces, taken)
    if e = 0 then do; i += 1; iterate; end
    e -= 1                                -- the match's last token
    a = starts[s~line[i]] + s~col[i] - 1
    b = starts[s~line[e]] + s~col[e] - 1 + s~len[e]
    m = .OodSearchMatch~new(a, b - a, text~substr(a, b - a))
    if pieces~items > 0 then do
      m~pieces = .directory~new
      do d over taken
        t = taken[d]
        x = starts[s~line[t[1]]] + s~col[t[1]] - 1
        y = starts[s~line[t[2]]] + s~col[t[2]] - 1 + s~len[t[2]]
        m~pieces[d] = text~substr(x, y - x)
      end
    end
    out~append(m)
    i = max(e + 1, i + 1)
  end
  return out
::routine fits                            -- the pattern from its item w on, at token i: the token after it, or 0
  use strict arg key, i, n, want, w, pieces, taken
  do while w <= want~items
    if pieces~hasIndex(w) then leave
    if i > n then return 0
    if key[i] \== want[w] then return 0
    i += 1; w += 1
  end
  if w > want~items then return i
  d = pieces[w]
  if taken~hasIndex(d) then do            -- again: the same piece
    t = taken[d]
    do k = t[1] to t[2]
      if i > n then return 0
      if bare(key[i]) \== bare(key[k]) then return 0
      i += 1
    end
    return fits(key, i, n, want, w + 1, pieces, taken)
  end
  depth = 0
  last = 0                                -- (a piece at the pattern's end is as long as the statement lets it be)
  do e = i to n
    k = bare(key[e])
    if k == ";" | k == "para" then leave
    c = k~right(1)
    if k~length <= 2 & k~left(1) \== "W" then select
      when "([{"~pos(c) > 0 then depth += 1
      when ")]}"~pos(c) > 0 then do; depth -= 1; if depth < 0 then leave e; end
      otherwise nop
    end
    if depth > 0 then iterate
    if w = want~items then do; last = e; iterate; end
    taken[d] = .array~of(i, e)
    r = fits(key, e + 1, n, want, w + 1, pieces, taken)
    if r > 0 then return r
    taken~remove(d)
  end
  if last = 0 then return 0
  taken[d] = .array~of(i, last)
  return last + 1
::routine bare
  use strict arg k
  if k~length > 1 & k~left(1) == "+" then return k~substr(2)
  return k
::routine lineStarts                      -- where each line of a text starts, whatever its line ends
  use strict arg text
  out = .array~of(1)
  at = 1; cr = text~pos("0d"x) > 0
  do forever
    p = text~pos("0a"x, at)
    if cr then do
      q = text~pos("0d"x, at)
      if q > 0 & (p = 0 | q < p) then do; p = q; if text~substr(q + 1, 1) == "0a"x then p += 1; end
    end
    if p = 0 then return out
    at = p + 1
    out~append(at)
  end

::requires "OodSource.cls"
::requires "rxregexp.cls"
