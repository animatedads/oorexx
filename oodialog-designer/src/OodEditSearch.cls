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
::class OodSearchOptions public
::attribute pattern
::attribute replacement
::attribute regex                      -- .true: pattern is an ooRexx regular expression
::attribute matchCase
::attribute wholeWord
::attribute wrap                       -- past the end, go on from the start
::method init
  expose pattern replacement regex matchCase wholeWord wrap
  use strict arg pattern = "", replacement = "", regex = .false, matchCase = .false, wholeWord = .false, wrap = .true
::method copy
  expose pattern replacement regex matchCase wholeWord wrap
  return .OodSearchOptions~new(pattern, replacement, regex, matchCase, wholeWord, wrap)
::method flags                         -- "Rx Aa W" style: what is on, for the find bar
  expose regex matchCase wholeWord
  out = ""
  if regex then out = out "regex"
  if matchCase then out = out "case"
  if wholeWord then out = out "word"
  return out~strip

/* OodSearchMatch: where a match is, and its text. */
::class OodSearchMatch public
::attribute start
::attribute length
::attribute text
::method init
  expose start length text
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
  if \options~regex then return ""
  signal on syntax name bad
  self~regexFor(options)
  return ""
bad:
  return "not a regular expression ooRexx understands:" options~pattern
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

::requires "rxregexp.cls"
