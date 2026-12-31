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

/* PliLanguage.cls -- PL/I in the designer's editor: colours, completion, and
   the slips of a card: the text is columns 2 to 72, and a comment or a
   string may run over lines but must end.  PL/I has no reserved words, so no
   word is ever marked as wrong.  The words to colour are in rpg-words.txt.
   What a program means is the interpreter's to say.
   Architecture: Tom Dyer.  Code: Claude (Sonnet 5.6).                       */

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
::requires "OodEditGuard.cls"
::requires "RpgColumns.cls"

::class PliKit public
::attribute dialect get
::attribute columns get
::attribute language get
::attribute provider get
::attribute guard get
::method init
  expose dialect columns language provider guard
  use strict arg columns, dialect = "pli"
  language = .PliLanguage~new(columns, dialect)
  provider = .PliCompletion~new(self)
  guard = .PliGuard~new(self)
::method slips
  use strict arg text
  return pliSlips(text)

::class PliLanguage public subclass OodLanguage
::attribute dialect get
::method init
  expose columns dialect known
  use strict arg columns, dialect
  known = .set~new; do w over columns~words(dialect, "WORD"); known~put(w); end
::method name
  expose dialect
  return dialect
::method keywords
  expose columns dialect
  return columns~words(dialect, "WORD")~copy
::method isWord
  expose known
  use strict arg w
  return known~hasItem(w)
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_#@$"
::method indentAfter
  use strict arg lineText
  t = self~indentAfter:super(lineText)
  if t == "" then return " "                                              -- (column 1 is not read)
  return t
::method stateFor                          -- "" or the comment "C" or string "S'" still open, and what the line is
  expose dialect
  use strict arg text, stateIn
  p = pliScan(text, stateIn)
  what = "LINE"
  if stateIn == "C" & p[1]~items = 1 then if p[1][1][1] == "C" then what = "COMMENT"
  return .array~of(p[2], what, dialect)
::method tokens
  use strict arg text, stateIn = ""
  p = pliScan(text, stateIn)
  runs = .array~new; n = text~length
  if n > 0 then if text~left(1) \== " " then runs~append(.array~of(1, 1, "gutter"))
  do t over p[1]
    select case t[1]
      when "C" then runs~append(.array~of(t[2], t[3], "comment"))
      when "S" then runs~append(.array~of(t[2], t[3], "string"))
      when "N" then runs~append(.array~of(t[2], t[3], "number"))
      when "O" then runs~append(.array~of(t[2], t[3], "operator"))
      when "W" then if self~isWord(text~substr(t[2], t[3])~upper) then runs~append(.array~of(t[2], t[3], "keyword"))
      otherwise nop
    end
  end
  if n > 72 then runs~append(.array~of(73, n - 72, "gutter"))
  return .array~of(runs, p[2])

/* columns 2 to 72 of a line: .Array(tokens, state behind it).  A token is
   .Array(kind, column, length): C comment, S string, N number, W word, O sign.
   The state is "" or "C" (in a comment) or "S" and the quote (in a string). */
::routine pliScan public
  use strict arg text, state = ""
  out = .array~new; e = min(72, text~length); i = 2
  letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_#@$"
  do while i <= e
    if state == "C" then do
      z = text~pos("*/", i)
      if z = 0 | z + 1 > e then do; out~append(.array~of("C", i, e - i + 1)); i = e + 1; end
      else do; out~append(.array~of("C", i, z + 2 - i)); i = z + 2; state = ""; end
      iterate
    end
    if state \== "" then do                              -- in a string; a doubled quote stands for one
      q = state~substr(2); z = i
      do forever
        z = text~pos(q, z)
        if z = 0 | z > e then do; out~append(.array~of("S", i, e - i + 1)); i = e + 1; leave; end
        if z < e & text~substr(z + 1, 1) == q then do; z += 2; iterate; end
        out~append(.array~of("S", i, z - i + 1)); i = z + 1; state = ""; leave
      end
      iterate
    end
    c = text~substr(i, 1)~upper
    select
      when text~substr(i, 2) == "/*" then do
        z = text~pos("*/", i + 2)
        if z = 0 | z + 1 > e then do; out~append(.array~of("C", i, e - i + 1)); i = e + 1; state = "C"; end
        else do; out~append(.array~of("C", i, z + 2 - i)); i = z + 2; end
      end
      when c == "'" | c == '"' then do
        z = i + 1
        do forever
          z = text~pos(c, z)
          if z = 0 | z > e then do; out~append(.array~of("S", i, e - i + 1)); i = e + 1; state = "S" || c; leave; end
          if z < e & text~substr(z + 1, 1) == c then do; z += 2; iterate; end
          out~append(.array~of("S", i, z - i + 1)); i = z + 1; leave
        end
      end
      when letters~pos(c) > 0 then do
        z = text~upper~verify(letters, "N", i); if z = 0 | z > e then z = e + 1
        w = text~substr(i, z - i)
        if w~left(1)~datatype("W") then out~append(.array~of("N", i, z - i))
        else out~append(.array~of("W", i, z - i))
        i = z
      end
      when c \== " " then do; out~append(.array~of("O", i, 1)); i += 1; end
      otherwise i += 1
    end
  end
  return .array~of(out, state)

::class PliCompletion public subclass OodAssistProvider
::method init
  expose kit
  use strict arg kit
::method id
  return "pli"
::method minPrefix
  return 2
::method propose
  expose kit
  use strict arg request
  out = .array~new
  p = request~prefix~upper; if p == "" then return out
  text = request~text
  state = ""; at = 1; before = ""
  do l over text~left(request~prefixStart - 1)~makeArray("0a"x)
    before = l; scan = pliScan(l, state); state = scan[2]
  end
  if state \== "" then return out                                          -- (in a comment or a string)
  seen = .set~new; lower = request~prefix == request~prefix~lower
  do li over .array~of(.array~of("VARIABLE", pliNames(text), "name"), .array~of("KEYWORD", kit~columns~words(kit~dialect, "WORD"), "word"))
    do w over li[2]
      if w~length <= p~length | w~left(p~length) \== p | seen~hasItem(w) then iterate
      seen~put(w)
      t = w; if lower then t = w~lower
      out~append(.OodProposal~new(t, request~prefixStart, request~caret, t, "pli", li[1], li[3]))
    end
  end
  return out

::class PliGuard public subclass OodGuard
::method init
  expose kit
  use strict arg kit
::method id
  return "pli"
::method stages
  return "TYPE"
::method check
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  do s over pliSlips(text); out~append(.OodFinding~new(s[1], s[2], "WARN", s[3], s[4], "", "pli")); end
  return out

/* what can be seen without a compiler: .Array of .Array(place in the text, length, code, words, line) */
::routine pliSlips public
  use strict arg text
  out = .array~new; at = 1; n = 0; state = ""; opened = .nil
  do l over text~changeStr("0d"x, "")~makeArray("0a"x)
    n += 1; start = at; at += l~length + 1
    if l~pos("09"x) > 0 then out~append(.array~of(start + l~pos("09"x) - 1, 1, "TAB", "a TAB: a card has columns, and on the host a TAB is one character", n))
    if l~length > 80 then out~append(.array~of(start + 80, l~length - 80, "CARD", "longer than a card of 80", n))
    tail = ""; if l~length > 72 then tail = l~substr(73, 8)~strip
    if tail \== "" & \tail~datatype("W") then
      out~append(.array~of(start + 72, min(l~length, 80) - 72, "NOT_READ", "columns 73 to 80 are not read: what stands there is lost", n))
    if l~length > 0 then if l~left(1) \== " " then
      out~append(.array~of(start, 1, "COLUMN_1", "column 1 is not read: the text begins in column 2", n))
    before = state
    scan = pliScan(l, state); state = scan[2]
    if state == "" then opened = .nil
    else if state \== before | before == "" then do
      t = scan[1]~lastItem
      if t \== .nil then opened = .array~of(start + t[2] - 1, t[3], n)
    end
  end
  if state \== "" & opened \== .nil then do
    if state == "C" then out~append(.array~of(opened[1], opened[2], "COMMENT", "this comment has no end", opened[3]))
    else out~append(.array~of(opened[1], opened[2], "STRING", "this string has no end", opened[3]))
  end
  return out

/* the names a source declares or labels.  In a DECLARE: the word at its head
   and behind each comma of its own, or every word of a factored list (A, B). */
::routine pliNames public
  use strict arg text
  seen = .set~new; state = ""; declaring = .false; head = .false; depth = 0; factored = .false; label = ""
  do l over text~upper~makeArray("0a"x)
    scan = pliScan(l, state); state = scan[2]
    do t over scan[1]
      if t[1] == "C" | t[1] == "S" then iterate
      w = l~substr(t[2], t[3])
      if w == ":" & label \== "" then seen~put(label)
      label = ""; if t[1] == "W" then label = w
      if \declaring then do
        if w == "DCL" | w == "DECLARE" then do; declaring = .true; head = .true; depth = 0; factored = .false; end
        iterate
      end
      select
        when w == "(" then do; if head & depth = 0 then factored = .true; depth += 1; end
        when w == ")" then do; depth -= 1; if depth = 0 & factored then do; factored = .false; head = .false; end; end
        when w == "," then do; if depth = 0 then head = .true; end
        when w == ";" then declaring = .false
        when t[1] == "W" then do
          if factored | (head & depth = 0) then seen~put(w)
          if \factored then head = .false
        end
        otherwise nop                                                     -- (a level number stands before its name)
      end
    end
  end
  return seen~makeArray~sort

/* for .OodLanguages: an editor made one for a file of that kind */
::routine oodUsePli public
  use strict arg editor
  k = .PliKit~new(.RpgColumns~new(filespec("location", .context~package~name)~strip("T", "/")), "pli")
  editor~lang = k~language
  return k
