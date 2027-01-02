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

/*----------------------------------------------------------------------------*/
/* OodEditJson.cls -- what the editor knows about JSON: highlighting and     */
/* completion for an editor whose language is OodJsonLanguage.  Pluggable:   */
/* an OodLanguage and an OodAssistProvider for OodRichEdit, added to the     */
/* editor like any other (see oodUseJson at the end).                        */
/*                                                                            */
/* Highlighting maps onto the editor's existing styles only: an object key  */
/* (a string whose next non-blank character is a colon) is "directive",      */
/* other strings "string", numbers "number", true/false/null "keyword", and  */
/* the punctuation { } [ ] : , "operator".  A line that ends inside an       */
/* unterminated string carries the state "string" to the next line, which    */
/* continues the string run until its closing quote: valid JSON has no       */
/* literal newline in a string, but text being typed often does.             */
/*                                                                            */
/* Completion proposes object keys already used in the document, so key      */
/* spelling stays consistent, and true/false/null outside a string.          */
/*                                                                            */
/* Architecture: Tom Dyer.  Language/assist infrastructure: Claude          */
/* (Opus 5.5).  JSON design and code: Muse (Meta Muse).                     */
/*----------------------------------------------------------------------------*/

/* OodJsonLanguage: JSON.  Strings with backslash escapes (an escaped quote
   does not end the string); the state is "string" while a line ends inside
   one, "" otherwise. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodJsonLanguage public subclass OodLanguage
::method name
  return "json"
::method keywords
  return .array~of("true", "false", "null")
::method lineComment
  return ""
::method pairs
  return "{}[]"
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"
::method tokens
  use strict arg text, stateIn = ""
  runs = .array~new
  n = text~length
  i = 1
  stateOut = ""
  if stateIn == "string" then do         -- inside a string from an earlier line
    i = self~stringEnd(text, 1)
    if i = 0 then do
      if n > 0 then runs~append(.array~of(1, n, "string"))
      return .array~of(runs, "string")
    end
    runs~append(.array~of(1, i, "string"))
    i += 1
  end
  do while i <= n
    c = text~substr(i, 1)
    select
      when c == '"' then do
        start = i
        i = self~stringEnd(text, i + 1)
        if i = 0 then do                 -- unterminated: the rest is string
          runs~append(.array~of(start, n - start + 1, "string"))
          stateOut = "string"
          i = n + 1
        end
        else do
          style = "string"
          j = i + 1                      -- a key is a string before a colon
          do while j <= n
            if (" " || "09"x)~pos(text~substr(j, 1)) = 0 then leave
            j += 1
          end
          if text~substr(j, 1) == ":" then style = "directive"
          runs~append(.array~of(start, i - start + 1, style))
          i += 1
        end
      end
      when "{}[]:,"~pos(c) > 0 then do
        runs~append(.array~of(i, 1, "operator"))
        i += 1
      end
      when c~datatype("W") | (c == "-" & text~substr(i + 1, 1)~datatype("W")) then do
        start = i
        i = self~numberEnd(text, i)
        runs~append(.array~of(start, i - start, "number"))
      end
      when c~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ") = 0 then do
        start = i
        do while i <= n
          if text~substr(i, 1)~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ") > 0 then leave
          i += 1
        end
        w = text~substr(start, i - start)
        if w == "true" | w == "false" | w == "null" then
          runs~append(.array~of(start, i - start, "keyword"))
      end
      otherwise i += 1
    end
  end
  return .array~of(runs, stateOut)
-- the column of the closing quote of a string whose content starts at i,
-- honouring backslash escapes; 0 if the line ends first
::method stringEnd
  use strict arg text, i
  n = text~length
  do while i <= n
    c = text~substr(i, 1)
    if c == "\" then i += 2              -- \" \\ \/ \b \f \n \r \t \uXXXX: the next char is data
    else if c == '"' then return i
    else i += 1
  end
  return 0
-- the column after a JSON number starting at i:
-- optional minus, digits, optional fraction, optional exponent
::method numberEnd private
  use strict arg text, i
  n = text~length
  if text~substr(i, 1) == "-" then i += 1
  do while i <= n
    if \text~substr(i, 1)~datatype("W") then leave
    i += 1
  end
  if text~substr(i, 1) == "." then do
    if text~substr(i + 1, 1)~datatype("W") then do
      i += 1
      do while i <= n
        if \text~substr(i, 1)~datatype("W") then leave
        i += 1
      end
    end
  end
  c = text~substr(i, 1)
  if c == "e" | c == "E" then do
    j = i + 1
    if text~substr(j, 1) == "+" | text~substr(j, 1) == "-" then j += 1
    if text~substr(j, 1)~datatype("W") then do
      i = j
      do while i <= n
        if \text~substr(i, 1)~datatype("W") then leave
        i += 1
      end
    end
  end
  return i
::method indentAfter
  use strict arg lineText
  base = self~indentAfter:super(lineText)
  code = lineText~strip
  if code == "" then return base
  last = code~right(1)
  if last == "{" | last == "[" then return base"  "
  return base

/* OodJsonCompletion: the completion provider.  Opens by itself after a
   double quote; Ctrl+Space anywhere.  Inside a string it proposes the
   object keys already used in the document (consistent spelling is the
   point); outside a string, true/false/null.  Proposals replace the typed
   prefix with the bare key name: the opening quote is already there. */
::class OodJsonCompletion public subclass OodAssistProvider
::method id
  return "json"
::method triggers
  return '"'
::method minPrefix
  return 0
::method propose
  use strict arg request
  out = .array~new
  if request~language \== "json" then return out
  prefix = request~prefix
  if self~inString(request) then do
    seen = .set~new
    do k over self~keys(request)
      name = k[1]
      if seen~hasItem(name) then iterate
      seen~put(name)
      if name~length <= prefix~length then iterate   -- not the key being typed itself
      if \name~left(prefix~length)~caselessEquals(prefix) then iterate
      out~append(.OodProposal~new(name, request~prefixStart, request~caret, name, self~id, "WORD", "key in the text"))
    end
    return self~sorted(out)
  end
  do w over .array~of("true", "false", "null")
    if w~length <= prefix~length then iterate
    if w~left(prefix~length)~caselessEquals(prefix) then
      out~append(.OodProposal~new(w, request~prefixStart, request~caret, w, self~id, "KEYWORD", "keyword"))
  end
  return out
-- proposals in label order, so the list is steady between asks
::method sorted private
  use strict arg proposals
  byLabel = .directory~new
  do p over proposals
    byLabel[p~label] = p
  end
  out = .array~new
  do key over byLabel~allIndexes~sort
    out~append(byLabel[key])
  end
  return out
-- is the caret inside a string?  Scan the text before it, escapes and all.
::method inString private
  use strict arg request
  text = request~text~left(request~caret - 1)
  n = text~length
  inside = .false
  i = 1
  do while i <= n
    c = text~substr(i, 1)
    if inside then do
      if c == "\" then i += 1            -- the escaped character is data
      else if c == '"' then inside = .false
    end
    else if c == '"' then inside = .true
    i += 1
  end
  return inside
-- the object keys of the document: [rawName, openQuote, closeQuote] for
-- every string followed by optional blanks and a colon.  The string the
-- caret is inside is left out, so it is not proposed to itself; the same
-- key used elsewhere still is.  Names are proposed as written (escapes and
-- all), so accepting one cannot break the string it lands in.
::method keys private
  use strict arg request
  text = request~text
  n = text~length
  out = .array~new
  lang = .OodJsonLanguage~new
  i = 1
  do while i <= n
    if text~substr(i, 1) \== '"' then do; i += 1; iterate; end
    close = lang~stringEnd(text, i + 1)
    if close = 0 then leave              -- an unterminated string ends the harvest
    j = close + 1
    do while j <= n
      if (" " || "09"x || "0a"x || "0d"x)~pos(text~substr(j, 1)) = 0 then leave
      j += 1
    end
    if text~substr(j, 1) == ":" then do
      if \(request~prefixStart > i & request~prefixStart <= close) then
        out~append(.array~of(text~substr(i + 1, close - i - 1), i, close))
    end
    i = close + 1
  end
  return out

/* oodUseJson: an editor made a JSON one: the language, and completion
   first in its list.  Answers the language. */
::routine oodUseJson public
  use strict arg editor
  editor~lang = .OodJsonLanguage~new
  editor~broker~addFirst(.OodJsonCompletion~new)
  return editor~lang

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
