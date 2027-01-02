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
/* OodEditXml.cls -- what the editor knows about XML: highlighting and       */
/* completion for an editor whose language is OodXmlLanguage.  Pluggable:    */
/* an OodLanguage and an OodAssistProvider for OodRichEdit, added to the     */
/* editor like any other (see oodUseXml at the end).                         */
/*                                                                            */
/* Highlighting maps onto the editor's existing styles only: a tag's         */
/* brackets and name "keyword", an attribute name "directive", an attribute  */
/* value "string", a comment "comment", CDATA "string", a processing         */
/* instruction or declaration "directive", an entity reference "number",     */
/* and text content is left as a gap, which renders as "text".              */
/*                                                                            */
/* Constructs that run over lines carry a state: "comment", "cdata", "pi",   */
/* "decl" (inside <!...>, with the quote appended while inside a quoted      */
/* part), "tag" (inside <...>), and tag" or tag' inside a quoted attribute  */
/* value, remembering which quote.  The next line resumes from its state.    */
/*                                                                            */
/* Completion proposes tag and attribute names already used in the           */
/* document, and the closing form of the innermost open element.             */
/*                                                                            */
/* Architecture: Tom Dyer.  Language/assist infrastructure: Claude          */
/* (Opus 5.5).  XML design and code: Muse (Meta Muse).                      */
/*----------------------------------------------------------------------------*/

/* OodXmlLanguage: XML.  Tolerant by design: it highlights text being
   typed, malformed or not, and never needs the document to parse. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodXmlLanguage public subclass OodLanguage
::method name
  return "xml"
::method keywords
  return .array~new
::method lineComment
  return ""
::method pairs
  return "<>"
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-:."
::method nameStart                     -- may a tag or attribute name start with c?
  use strict arg c
  if c == "" then return .false
  return c~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_:") = 0
::method nameEnd                       -- the column after the name starting at i
  use strict arg text, i
  n = text~length
  do while i <= n
    if text~substr(i, 1)~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-:.") > 0 then leave
    i += 1
  end
  return i
::method tokens
  use strict arg text, stateIn = ""
  runs = .array~new
  n = text~length
  i = 1
  stateOut = ""
  select                                 -- resume a construct from an earlier line
    when stateIn == "comment" then do
      r = self~resume(text, runs, "-->", "comment", "comment")
      i = r[1]; stateOut = r[2]
    end
    when stateIn == "cdata" then do
      r = self~resume(text, runs, "]]>", "string", "cdata")
      i = r[1]; stateOut = r[2]
    end
    when stateIn == "pi" then do
      r = self~resume(text, runs, "?>", "directive", "pi")
      i = r[1]; stateOut = r[2]
    end
    when stateIn~left(4) == "decl" then do
      q = ""
      if stateIn~length > 4 then q = stateIn~substr(5, 1)
      r = self~declScan(text, 1, runs, q)
      i = r[1]; stateOut = r[2]
    end
    when stateIn~left(3) == "tag" then do
      q = ""
      if stateIn~length > 3 then q = stateIn~substr(4, 1)
      r = self~tagContent(text, 1, runs, q)
      i = r[1]; stateOut = r[2]
    end
    otherwise nop
  end
  if stateOut \== "" then return .array~of(runs, stateOut)
  do while i <= n
    c = text~substr(i, 1)
    select
      when text~substr(i, 4) == "<!--" then do
        p = text~pos("-->", i + 4)
        if p = 0 then do
          runs~append(.array~of(i, n - i + 1, "comment"))
          stateOut = "comment"; i = n + 1
        end
        else do
          runs~append(.array~of(i, p + 3 - i, "comment"))
          i = p + 3
        end
      end
      when text~substr(i, 9) == "<![CDATA[" then do
        p = text~pos("]]>", i + 9)
        if p = 0 then do
          runs~append(.array~of(i, n - i + 1, "string"))
          stateOut = "cdata"; i = n + 1
        end
        else do
          runs~append(.array~of(i, p + 3 - i, "string"))
          i = p + 3
        end
      end
      when text~substr(i, 2) == "<?" then do
        p = text~pos("?>", i + 2)
        if p = 0 then do
          runs~append(.array~of(i, n - i + 1, "directive"))
          stateOut = "pi"; i = n + 1
        end
        else do
          runs~append(.array~of(i, p + 2 - i, "directive"))
          i = p + 2
        end
      end
      when text~substr(i, 2) == "<!" then do   -- a doctype or other declaration
        r = self~declScan(text, i, runs, "")
        i = r[1]; stateOut = r[2]
      end
      when text~substr(i, 2) == "</" & self~nameStart(text~substr(i + 2, 1)) then do
        j = self~nameEnd(text, i + 2)
        runs~append(.array~of(i, j - i, "keyword"))
        r = self~tagContent(text, j, runs, "")
        i = r[1]; stateOut = r[2]
      end
      when c == "<" & self~nameStart(text~substr(i + 1, 1)) then do
        j = self~nameEnd(text, i + 1)
        runs~append(.array~of(i, j - i, "keyword"))
        r = self~tagContent(text, j, runs, "")
        i = r[1]; stateOut = r[2]
      end
      when c == "&" then do
        j = self~entityEnd(text, i)
        if j = 0 then i += 1             -- not a reference: plain text
        else do
          runs~append(.array~of(i, j - i, "number"))
          i = j
        end
      end
      otherwise i += 1                   -- text content: a gap, renders as "text"
    end
    if stateOut \== "" then leave
  end
  return .array~of(runs, stateOut)
-- a line that starts inside a comment, CDATA section or processing
-- instruction: run to the closer, or to the end of the line in the state
::method resume private
  use strict arg text, runs, closer, style, state
  n = text~length
  p = text~pos(closer)
  if p = 0 then do
    if n > 0 then runs~append(.array~of(1, n, style))
    return .array~of(n + 1, state)
  end
  runs~append(.array~of(1, p + closer~length - 1, style))
  return .array~of(p + closer~length, "")
-- inside <!...> from column i (quote: the quote being resumed inside, or
-- ""): one "directive" run to the closing >, honouring quoted parts
::method declScan
  use strict arg text, i, runs, quote
  n = text~length
  start = i
  do while i <= n
    c = text~substr(i, 1)
    if quote \== "" then do
      if c == quote then quote = ""
    end
    else if c == '"' | c == "'" then quote = c
    else if c == ">" then do
      runs~append(.array~of(start, i - start + 1, "directive"))
      return .array~of(i + 1, "")
    end
    i += 1
  end
  if n >= start then runs~append(.array~of(start, n - start + 1, "directive"))
  return .array~of(n + 1, "decl"quote)
-- inside a tag from column i (quote: the attribute-value quote being
-- resumed inside, or ""): attribute names, values, and the closing
-- > or />; answers [next column, stateOut]
::method tagContent private
  use strict arg text, i, runs, quote
  n = text~length
  if quote \== "" then do                -- the rest of a quoted attribute value
    p = text~pos(quote, i)
    if p = 0 then do
      if n >= i then runs~append(.array~of(i, n - i + 1, "string"))
      return .array~of(n + 1, "tag"quote)
    end
    runs~append(.array~of(i, p - i + 1, "string"))
    i = p + 1
  end
  do while i <= n
    c = text~substr(i, 1)
    select
      when c == ">" then do
        runs~append(.array~of(i, 1, "keyword"))
        return .array~of(i + 1, "")
      end
      when c == "/" & text~substr(i + 1, 1) == ">" then do
        runs~append(.array~of(i, 2, "keyword"))
        return .array~of(i + 2, "")
      end
      when c == '"' | c == "'" then do
        p = text~pos(c, i + 1)
        if p = 0 then do
          runs~append(.array~of(i, n - i + 1, "string"))
          return .array~of(n + 1, "tag"c)
        end
        runs~append(.array~of(i, p - i + 1, "string"))
        i = p + 1
      end
      when self~nameStart(c) then do
        j = self~nameEnd(text, i)
        runs~append(.array~of(i, j - i, "directive"))
        i = j
      end
      when c == "=" then do
        runs~append(.array~of(i, 1, "operator"))
        i += 1
      end
      otherwise i += 1                   -- blanks, a stray slash
    end
  end
  return .array~of(n + 1, "tag")
-- the column after an entity or character reference at i (&name; &#123;
-- &#x1F;), or 0 if what is there is not one
::method entityEnd private
  use strict arg text, i
  n = text~length
  j = i + 1
  if text~substr(j, 1) == "#" then do
    j += 1
    if text~substr(j, 1) == "x" | text~substr(j, 1) == "X" then do
      j += 1
      start = j
      do while j <= n
        if text~substr(j, 1)~verify("0123456789abcdefABCDEF") > 0 then leave
        j += 1
      end
      if j = start then return 0
    end
    else do
      start = j
      do while j <= n
        if \text~substr(j, 1)~datatype("W") then leave
        j += 1
      end
      if j = start then return 0
    end
  end
  else do
    if \self~nameStart(text~substr(j, 1)) then return 0
    j = self~nameEnd(text, j)
  end
  if text~substr(j, 1) == ";" then return j + 1
  return 0
::method indentAfter
  use strict arg lineText
  base = self~indentAfter:super(lineText)
  counts = self~tagCounts(lineText)
  if counts[1] > counts[2] then return base"  "
  return base
-- [start tags, end tags] on one line, ignoring comments, CDATA sections,
-- processing instructions, declarations and quoted attribute values; a
-- self-closing tag counts as neither, an unterminated start tag as a start
::method tagCounts private
  use strict arg text
  starts = 0; ends = 0
  n = text~length
  i = 1
  do while i <= n
    select
      when text~substr(i, 4) == "<!--" then do
        p = text~pos("-->", i + 4)
        if p = 0 then leave
        i = p + 3
      end
      when text~substr(i, 9) == "<![CDATA[" then do
        p = text~pos("]]>", i + 9)
        if p = 0 then leave
        i = p + 3
      end
      when text~substr(i, 2) == "<?" then do
        p = text~pos("?>", i + 2)
        if p = 0 then leave
        i = p + 2
      end
      when text~substr(i, 2) == "<!" then do
        r = self~declScan(text, i, .array~new, "")
        if r[2] \== "" then leave
        i = r[1]
      end
      when text~substr(i, 2) == "</" & self~nameStart(text~substr(i + 2, 1)) then do
        ends += 1
        p = text~pos(">", i + 2)
        if p = 0 then leave
        i = p + 1
      end
      when text~substr(i, 1) == "<" & self~nameStart(text~substr(i + 1, 1)) then do
        j = self~nameEnd(text, i + 1)
        quote = ""; closed = .false; selfClose = .false
        do while j <= n
          c = text~substr(j, 1)
          if quote \== "" then do
            if c == quote then quote = ""
          end
          else if c == '"' | c == "'" then quote = c
          else if c == ">" then do
            closed = .true
            k = j - 1
            do while k > i
              if (" " || "09"x)~pos(text~substr(k, 1)) = 0 then leave
              k -= 1
            end
            selfClose = (text~substr(k, 1) == "/")
            leave
          end
          j += 1
        end
        if \closed then do; starts += 1; leave; end
        if \selfClose then starts += 1
        i = j + 1
      end
      otherwise i += 1
    end
  end
  return .array~of(starts, ends)

/* OodXmlCompletion: the completion provider.  Opens by itself after <;
   Ctrl+Space anywhere.  After < (or </) it proposes tag names already used
   in the document and the closing form of the innermost open element;
   inside a start tag, after the tag name and a blank, attribute names
   already used.  Tag names are kind KEYWORD, attributes WORD.  The scan
   is tolerant: the text is mid-typing, so nothing here throws on
   malformed or incomplete input. */
::class OodXmlCompletion public subclass OodAssistProvider
::method id
  return "xml"
::method triggers
  return "<"
::method minPrefix
  return 0
::method propose
  use strict arg request
  out = .array~new
  if request~language \== "xml" then return out
  before = request~text~left(request~caret - 1)
  info = self~scan(before)
  whole = self~scan(request~text)
  prefix = request~prefix
  stack = info["STACK"]
  innermost = ""
  if stack~items > 0 then innermost = stack[stack~items]
  -- in tag-name position?  "<" or "</" just typed, or the caret at the
  -- end of a tag name being typed
  endForm = .false
  namePosition = .false
  if before~right(2) == "</" & prefix == "" then do
    namePosition = .true; endForm = .true
  end
  else if before~right(1) == "<" & prefix == "" then namePosition = .true
  else if info["MODE"] == "tag" & info["TAGNAMEEND"] == request~caret then do
    namePosition = .true; endForm = info["TAGISEND"]
  end
  if namePosition then do
    if endForm then do
      if innermost \== "" then do
        if innermost~left(prefix~length)~caselessEquals(prefix) then
          out~append(.OodProposal~new(innermost">", request~prefixStart, request~caret, -
            innermost">", self~id, "KEYWORD", "close <"innermost">"))
      end
      do name over whole["TAGS"]~allIndexes~sort
        if name == innermost then iterate
        if name~length <= prefix~length then iterate
        if \name~left(prefix~length)~caselessEquals(prefix) then iterate
        out~append(.OodProposal~new(name">", request~prefixStart, request~caret, -
          name">", self~id, "KEYWORD", "tag in the text"))
      end
      return out
    end
    if innermost \== "" then do
      if innermost~left(prefix~length)~caselessEquals(prefix) then
        out~append(.OodProposal~new("/"innermost">", request~prefixStart, request~caret, -
          "/"innermost">", self~id, "KEYWORD", "close <"innermost">"))
    end
    do name over whole["TAGS"]~allIndexes~sort
      if name~length <= prefix~length then iterate   -- not the name being typed itself
      if \name~left(prefix~length)~caselessEquals(prefix) then iterate
      out~append(.OodProposal~new(name, request~prefixStart, request~caret, -
        name, self~id, "KEYWORD", "tag in the text"))
    end
    return out
  end
  -- inside a start tag, after the tag name and a blank: attribute names
  if info["MODE"] == "tag" & \info["TAGISEND"] & info["QUOTE"] == "" then do
    if info["TAGNAMEEND"] < request~caret then do
      prev = ""
      if request~prefixStart > 1 then prev = before~substr(request~prefixStart - 1, 1)
      if (" " || "09"x || "0a"x || "0d"x)~pos(prev) > 0 then do
        k = request~prefixStart - 1      -- not in a value position: <a b= |
        do while k > info["TAGSTART"]
          if (" " || "09"x || "0a"x || "0d"x)~pos(before~substr(k, 1)) = 0 then leave
          k -= 1
        end
        if before~substr(k, 1) \== "=" then do
          present = self~presentAttrs(before, info)
          do name over whole["ATTRS"]~allIndexes~sort
            if name~length <= prefix~length then iterate
            if present~hasItem(name) then iterate
            if \name~left(prefix~length)~caselessEquals(prefix) then iterate
            out~append(.OodProposal~new(name, request~prefixStart, request~caret, -
              name, self~id, "WORD", "attribute in the text"))
          end
        end
      end
    end
  end
  return out
-- attribute names already in the tag being typed (before the caret), so
-- they are not proposed again
::method presentAttrs private
  use strict arg before, info
  lang = .OodXmlLanguage~new
  present = .set~new
  text = before~substr(info["TAGNAMEEND"])
  n = text~length
  i = 1
  do while i <= n
    c = text~substr(i, 1)
    if c == '"' | c == "'" then do
      p = text~pos(c, i + 1)
      if p = 0 then leave
      i = p + 1
    end
    else if lang~nameStart(c) then do
      j = lang~nameEnd(text, i)
      present~put(text~substr(i, j - i))
      i = j
    end
    else i += 1
  end
  return present
-- a tolerant scan of a text: the mode it ends in ("text", "comment",
-- "cdata", "pi", "decl", "tag"), the quote open at the end, the stack of
-- open elements, the tag and attribute names used, and the tag being
-- typed at the end (name, end-tag?, where it starts, where its name ends).
-- Comments, CDATA sections, processing instructions and declarations are
-- skipped; self-closing tags open nothing; an end tag pops to its match.
::method scan private
  use strict arg text
  lang = .OodXmlLanguage~new
  stack = .array~new
  tags = .directory~new
  attrs = .directory~new
  mode = "text"; quote = ""
  tagName = ""; tagIsEnd = .false; tagStart = 0; tagNameEnd = 0
  n = text~length
  i = 1
  do while i <= n
    select
      when text~substr(i, 4) == "<!--" then do
        p = text~pos("-->", i + 4)
        if p = 0 then do; mode = "comment"; i = n + 1; end
        else i = p + 3
      end
      when text~substr(i, 9) == "<![CDATA[" then do
        p = text~pos("]]>", i + 9)
        if p = 0 then do; mode = "cdata"; i = n + 1; end
        else i = p + 3
      end
      when text~substr(i, 2) == "<?" then do
        p = text~pos("?>", i + 2)
        if p = 0 then do; mode = "pi"; i = n + 1; end
        else i = p + 2
      end
      when text~substr(i, 2) == "<!" then do
        r = lang~declScan(text, i, .array~new, "")
        if r[2] \== "" then do
          mode = "decl"; quote = ""
          if r[2]~length > 4 then quote = r[2]~substr(5, 1)
          i = n + 1
        end
        else i = r[1]
      end
      when text~substr(i, 2) == "</" & lang~nameStart(text~substr(i + 2, 1)) then do
        j = lang~nameEnd(text, i + 2)
        name = text~substr(i + 2, j - i - 2)
        tags[name] = name
        p = text~pos(">", j)
        if p = 0 then do
          mode = "tag"; tagName = name; tagIsEnd = .true
          tagStart = i; tagNameEnd = j; i = n + 1
        end
        else do
          do k = stack~items to 1 by -1   -- pop to the matching open element
            if stack[k] == name then do
              do while stack~items >= k
                stack~delete(stack~items)
              end
              leave
            end
          end
          i = p + 1
        end
      end
      when text~substr(i, 1) == "<" & lang~nameStart(text~substr(i + 1, 1)) then do
        j = lang~nameEnd(text, i + 1)
        name = text~substr(i + 1, j - i - 1)
        tags[name] = name
        q = ""; closed = .false; selfClose = .false
        do while j <= n
          c = text~substr(j, 1)
          if q \== "" then do
            if c == q then q = ""
            j += 1
          end
          else if c == '"' | c == "'" then do; q = c; j += 1; end
          else if c == ">" then do
            closed = .true
            k = j - 1
            do while k > i
              if (" " || "09"x || "0a"x || "0d"x)~pos(text~substr(k, 1)) = 0 then leave
              k -= 1
            end
            selfClose = (text~substr(k, 1) == "/")
            leave
          end
          else if lang~nameStart(c) then do
            aEnd = lang~nameEnd(text, j)
            attr = text~substr(j, aEnd - j)
            attrs[attr] = attr
            j = aEnd
          end
          else j += 1
        end
        if closed then do
          if \selfClose then stack~append(name)
          i = j + 1
        end
        else do
          mode = "tag"; quote = q; tagName = name; tagIsEnd = .false
          tagStart = i; tagNameEnd = lang~nameEnd(text, i + 1); i = n + 1
        end
      end
      otherwise i += 1
    end
  end
  d = .directory~new
  d["MODE"] = mode; d["QUOTE"] = quote; d["STACK"] = stack
  d["TAGS"] = tags; d["ATTRS"] = attrs
  d["TAGNAME"] = tagName; d["TAGISEND"] = tagIsEnd
  d["TAGSTART"] = tagStart; d["TAGNAMEEND"] = tagNameEnd
  return d

/* oodUseXml: an editor made an XML one: the language, and completion
   first in its list.  Answers the language. */
::routine oodUseXml public
  use strict arg editor
  editor~lang = .OodXmlLanguage~new
  editor~broker~addFirst(.OodXmlCompletion~new)
  return editor~lang

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
