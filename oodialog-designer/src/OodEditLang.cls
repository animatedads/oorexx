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

/* OodEditLang.cls -- pluggable languages and styles for OodRichEdit.
   A language turns one line into runs of styles and says how to indent;
   the editor caches the state each line ends in.  Hand the editor any
   subclass of OodLanguage.  Design: docs/RICHEDIT.md.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */

/* OodLanguage: plain text, and the interface.  Subclass and override:
     tokens(text, stateIn) -> .array~of(runs, stateOut); runs: an Array of
       [startCol, length, styleName], in order (gaps are "text")
     indentAfter(lineText) -> what the next line starts with
     keywords -> an Array of words for completion
     pairs, wordChars, lineComment, name                                     */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodLanguage public
::method name
  return "plain"
::method tokens
  use strict arg text, stateIn = ""
  return .array~of(.array~new, "")
::method indentAfter                   -- the line's own leading blanks
  use strict arg lineText
  p = lineText~verify(" " || "09"x)
  if p = 0 then return lineText          -- all blank: keep it
  return lineText~left(p - 1)
::method keywords
  return .array~new
::method pairs                         -- opening and closing characters, side by side
  return "()[]{}"
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_"
::method lineComment
  return ""
::method isWordChar
  use strict arg c
  return c \== "" & (c >> "7f"x | self~wordChars~pos(c) > 0)   -- (v0.109: a letter that is no ASCII one is part of a word)

::class OodPlainLanguage public subclass OodLanguage

/* OodRexxLanguage: ooRexx.  Block comments nest, and run over lines: the
   state is the nesting depth.  Strings in either quote, with the doubled
   quote inside.  Directives (::class ...), keywords of instructions, numbers,
   ~ and other operators. */
::class OodRexxLanguage public subclass OodLanguage
::method name
  return "rexx"
::method keywordSet class
  expose set
  if var("SET") then return set
  set = .set~new
  words = "address arg call do drop else end exit expose forward guard if interpret iterate" -
          "leave loop nop numeric otherwise parse procedure pull push queue raise reply return" -
          "say select signal then trace use when catch finally over to by for while until with" -
          "value var on off name strict"
  do w over words~makeArray(" ")
    set~put(w)
  end
  return set
::method keywords
  return self~class~keywordSet~allItems~sort
::method lineComment
  return "--"
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.!?"
::method tokens
  use strict arg text, stateIn = ""
  depth = 0
  if datatype(stateIn, "W") then depth = stateIn
  runs = .array~new
  n = text~length
  i = 1
  if depth > 0 then do                   -- inside a comment from an earlier line
    start = 1
    i = self~commentEnd(text, 1, depth)
    depth = self~depthLeft
    runs~append(.array~of(start, i - start, "comment"))
  end
  else if text~strip("L")~left(2) == "::" then do   -- a directive: the whole word after ::
    p = text~pos("::")
    q = text~verify(" ", "M", p + 2)
    if q = 0 then q = n + 1
    runs~append(.array~of(p, q - p, "directive"))
    i = q
  end
  do while i <= n
    c = text~substr(i, 1)
    select
      when c == "/" & text~substr(i + 1, 1) == "*" then do
        start = i
        i = self~commentEnd(text, i + 2, 1)
        depth = self~depthLeft
        runs~append(.array~of(start, i - start, "comment"))
      end
      when c == "-" & text~substr(i + 1, 1) == "-" then do
        runs~append(.array~of(i, n - i + 1, "comment"))
        i = n + 1
      end
      when c == '"' | c == "'" then do
        start = i
        i += 1
        do forever
          q = text~pos(c, i)
          if q = 0 then do; i = n + 1; leave; end
          if text~substr(q + 1, 1) == c then do; i = q + 2; iterate; end
          i = q + 1
          leave
        end
        runs~append(.array~of(start, i - start, "string"))
      end
      when c~datatype("N") | (c == "." & text~substr(i + 1, 1)~datatype("W")) then do
        start = i
        do while i <= n
          ch = text~substr(i, 1)
          if \(ch~datatype("W") | ch == "." | ch~upper == "E") then leave
          i += 1
        end
        runs~append(.array~of(start, i - start, "number"))
      end
      when self~isWordChar(c) then do
        start = i
        do while i <= n
          if \self~isWordChar(text~substr(i, 1)) then leave
          i += 1
        end
        w = text~substr(start, i - start)
        if self~class~keywordSet~hasItem(w~lower) then runs~append(.array~of(start, i - start, "keyword"))
      end
      when "~=<>+-*/%|&\,;()[]"~pos(c) > 0 then do
        runs~append(.array~of(i, 1, "operator"))
        i += 1
      end
      otherwise i += 1
    end
  end
  stateOut = ""
  if depth > 0 then stateOut = depth
  return .array~of(runs, stateOut)
::method commentEnd private            -- the column after a comment that is depth deep at column i
  expose left
  use strict arg text, i, depth
  n = text~length
  do while i <= n & depth > 0
    two = text~substr(i, 2)
    if two == "/*" then do; depth += 1; i += 2; end
    else if two == "*/" then do; depth -= 1; i += 2; end
    else i += 1
  end
  left = depth
  return i
::method depthLeft private
  expose left
  return left
::method indentAfter
  use strict arg lineText
  base = self~indentAfter:super(lineText)
  code = lineText~strip
  if code~words = 0 then return base       -- an empty line (word(0) is an error: Enter on a blank line, v0.50)
  w = code~word(1)~lower
  last = code~word(code~words)~lower
  if w == "do" | w == "loop" | w == "select" | last == "do" | last == "select" then return base"  "
  return base

/* OodEditStyles: style name -> [colour, bold].  Colours are ooDialog's: a
   palette index (0-19) or a COLORREF number.  One table is one theme. */
::class OodEditStyles public
::method init
  expose map
  map = .directory~new
  -- COLORREF numbers (BGR): red + 256*green + 65536*blue
  self~set("text",      0)
  self~set("keyword",   self~rgb(0, 0, 160), .true)
  self~set("directive", self~rgb(128, 0, 128), .true)
  self~set("string",    self~rgb(160, 40, 0))
  self~set("comment",   self~rgb(0, 120, 0))
  self~set("number",    self~rgb(0, 110, 120))
  self~set("operator",  self~rgb(90, 90, 90))
  self~set("gutter",    self~rgb(130, 130, 130))
  self~set("ghost",     self~rgb(150, 150, 150))
::method rgb
  use strict arg r, g, b
  return r + 256 * g + 65536 * b
::method set
  expose map
  use strict arg name, colour, bold = .false
  map[name] = .array~of(colour, bold)
::method colour
  expose map
  use strict arg name
  if map~hasIndex(name) then return map[name][1]
  return map["text"][1]
::method bold
  expose map
  use strict arg name
  if map~hasIndex(name) then return map[name][2]
  return .false

/* OodLineStates: the state each line starts in, kept with the buffer.  A
   change marks lines from its first line as unknown; asking for a line
   computes forward from the last known one. */
::class OodLineStates public
::method init
  expose lang starts
  use strict arg lang
  starts = .array~new
  starts[1] = ""
::attribute lang
::method invalidateFrom
  expose starts
  use strict arg line
  do i = starts~items to max(line + 1, 2) by -1
    starts~delete(i)
  end
::method stateAt                        -- the state line n starts in
  expose lang starts
  use strict arg buf, n
  k = starts~items
  do while k < n
    starts[k + 1] = lang~tokens(buf~line(k), starts[k])[2]
    k += 1
  end
  return starts[n]
::method runs                           -- the runs of line n
  expose lang
  use strict arg buf, n
  return lang~tokens(buf~line(n), self~stateAt(buf, n))[1]
