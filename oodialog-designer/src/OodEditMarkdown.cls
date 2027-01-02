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
/* OodEditMarkdown.cls -- what the editor knows about Markdown:             */
/* highlighting and completion for an editor whose language is              */
/* OodMarkdownLanguage.  Pluggable: an OodLanguage and an                   */
/* OodAssistProvider for OodRichEdit, added to the editor like any other    */
/* (see oodUseMarkdown at the end).                                         */
/*                                                                            */
/* Highlighting is CommonMark-flavoured and line-based, mapping onto the    */
/* editor's existing styles only: ATX headings "directive"; fence lines,    */
/* list and quote markers, rules, table pipes and link brackets             */
/* "operator"; code (fenced, indented, inline), link text and titles        */
/* "string"; emphasis and inline HTML tags "keyword"; link destinations     */
/* and autolinks "number"; blockquote markers and HTML comments             */
/* "comment".  Two constructs carry state over lines: a fenced code block   */
/* (the state remembers the fence character and run length, so only a       */
/* closing fence of the same character and at least that length ends it)    */
/* and an HTML comment.  Everything else is decided within the line,        */
/* which is an approximation of CommonMark: see the README for where it     */
/* knowingly differs (setext underlines, indented code against list         */
/* continuation, table rows, emphasis nesting).                             */
/*                                                                            */
/* Completion proposes heading anchors (GitHub-style slugs harvested from   */
/* the document's ATX headings, fenced code excluded) inside a link         */
/* destination starting with #, and reference labels defined in the         */
/* document inside a reference link.                                        */
/*                                                                            */
/* Architecture: Tom Dyer.  Language/assist infrastructure: Claude          */
/* (Opus 5.5).  Markdown design and code: Muse (Meta Muse), at Tom's       */
/* invitation.                                                              */
/*----------------------------------------------------------------------------*/

/* OodMarkdownLanguage: Markdown.  The state is "" normally,
   "fence<char><count>" inside a fenced code block (for example "fence`3"
   or "fence~4"), and "comment" inside an HTML comment. */
::options digits 18                       -- (v0.106) an offset in a text of gigabytes has more than nine digits
::class OodMarkdownLanguage public subclass OodLanguage
::method name
  return "markdown"
::method keywords
  return .array~new
::method lineComment
  return ""
::method pairs
  return "[]()"
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"
::method tokens
  use strict arg text, stateIn = ""
  runs = .array~new
  n = text~length
  if stateIn~left(5) == "fence" then do  -- inside a fenced code block
    fenceChar = stateIn~substr(6, 1)
    fenceCount = stateIn~substr(7)
    if self~fenceClose(text, fenceChar, fenceCount) then do
      start = self~firstNonBlank(text)
      runs~append(.array~of(start, n - start + 1, "operator"))
      return .array~of(runs, "")
    end
    if n > 0 then runs~append(.array~of(1, n, "string"))
    return .array~of(runs, stateIn)
  end
  if stateIn == "comment" then do        -- inside an HTML comment
    e = text~pos("-->")
    if e = 0 then do
      if n > 0 then runs~append(.array~of(1, n, "comment"))
      return .array~of(runs, "comment")
    end
    runs~append(.array~of(1, e + 2, "comment"))
    return .array~of(runs, self~inline(runs, text, e + 3))
  end
  if text~strip == "" then return .array~of(runs, "")
  fence = self~fenceOpen(text)
  if fence \== .nil then do
    runs~append(.array~of(fence[3], n - fence[3] + 1, "operator"))
    return .array~of(runs, "fence" || fence[1] || fence[2])
  end
  if self~headingLevel(text) > 0 then do
    runs~append(.array~of(1, n, "directive"))
    return .array~of(runs, "")
  end
  if self~isRule(text) | self~isSetextEquals(text) | self~isTableDelimiter(text) then do
    runs~append(.array~of(1, n, "operator"))
    return .array~of(runs, "")
  end
  ref = self~refDefParts(text)
  if ref \== .nil then do                -- [label]: destination "title"
    runs~append(.array~of(ref[3] - 1, 1, "operator"))
    runs~append(.array~of(ref[3], ref[4] - ref[3], "string"))
    runs~append(.array~of(ref[4], 2, "operator"))
    if ref[6] >= ref[5] then runs~append(.array~of(ref[5], ref[6] - ref[5] + 1, "number"))
    if ref[7] > 0 then runs~append(.array~of(ref[7], ref[8] - ref[7] + 1, "string"))
    return .array~of(runs, "")
  end
  q = self~quoteEnd(text)
  if q > 0 then do                       -- blockquote markers, then inline
    start = self~firstNonBlank(text)
    runs~append(.array~of(start, q - start, "comment"))
    return .array~of(runs, self~inline(runs, text, q))
  end
  lm = self~listMarker(text)
  if lm \== .nil then do                 -- list marker, checkbox, then inline
    runs~append(.array~of(lm[1], lm[2] - lm[1], "operator"))
    from = lm[3]
    box = text~substr(from, 3)
    if box == "[ ]" | box == "[x]" | box == "[X]" then do
      after = text~substr(from + 3, 1)
      if after == "" | self~isBlank(after) then do
        runs~append(.array~of(from, 3, "operator"))
        from += 3
      end
    end
    return .array~of(runs, self~inline(runs, text, from))
  end
  if self~indentWidth(text) >= 4 then do -- indented code block
    runs~append(.array~of(1, n, "string"))
    return .array~of(runs, "")
  end
  return .array~of(runs, self~inline(runs, text, 1))
::method indentAfter
  use strict arg lineText
  base = self~indentAfter:super(lineText)
  q = self~quoteEnd(lineText)
  if q > 0 then do                       -- keep the quote going, markers and all
    if lineText~substr(q)~strip == "" then return base   -- an empty quote ends
    prefix = lineText~left(q - 1)
    if \self~isBlank(prefix~right(1)) then prefix = prefix || " "
    return prefix
  end
  lm = self~listMarker(lineText)
  if lm \== .nil then do                 -- align under the item text
    if lineText~substr(lm[3])~strip == "" then return base   -- an empty item ends the list
    return copies(" ", lm[4])
  end
  return base

/* Block-level recognition.  headingText and refDefParts are also used by
   the completion provider's harvest, so they are not private. */

/* the ATX heading level of a line (1 to 6), 0 if it is not a heading:
   up to three blanks of indent, the hashes, then a blank or the line end */
::method headingLevel
  use strict arg text
  if self~indentWidth(text) > 3 then return 0
  i = self~firstNonBlank(text)
  run = self~runLen(text, i, "#")
  if run < 1 | run > 6 then return 0
  next = text~substr(i + run, 1)
  if next \== "" & \self~isBlank(next) then return 0
  return run
/* the text of an ATX heading, closing hashes removed; .nil if the line is
   not a heading, "" for an empty one */
::method headingText
  use strict arg text
  level = self~headingLevel(text)
  if level = 0 then return .nil
  i = self~firstNonBlank(text) + level
  t = text~substr(i)~strip("B", " " || "09"x || "0d"x)
  if t~right(1) == "#" then do           -- a closing sequence of hashes
    j = t~length
    do while j > 0 & t~substr(j, 1) == "#"
      j -= 1
    end
    if j = 0 then t = ""
    else if self~isBlank(t~substr(j, 1)) then t = t~left(j - 1)~strip("T", " " || "09"x)
  end
  return t
/* a reference definition line, [label]: destination "title", as
   [label, destination, labelStart, labelClose, destStart, destEnd,
   titleStart, titleEnd] (title 0, 0 when there is none; destination ""
   with destEnd before destStart when empty); .nil if the line is not one */
::method refDefParts
  use strict arg text
  n = text~length
  if self~indentWidth(text) > 3 then return .nil
  i = self~firstNonBlank(text)
  if text~substr(i, 1) \== "[" then return .nil
  close = self~labelClose(text, i + 1)
  if close = 0 then return .nil
  label = text~substr(i + 1, close - i - 1)
  if label~strip == "" then return .nil
  if text~substr(close + 1, 1) \== ":" then return .nil
  k = self~skipBlanks(text, close + 2)
  if k > n then return .nil              -- a destination on the next line is not read
  dest = self~destAt(text, k)
  if dest == .nil then return .nil
  url = text~substr(dest[1], max(dest[2] - dest[1] + 1, 0))
  if url~left(1) == "<" & url~right(1) == ">" then url = url~substr(2, url~length - 2)
  k = self~skipBlanks(text, dest[3])
  titleStart = 0; titleEnd = 0
  if k <= n then do
    title = self~titleAt(text, k)
    if title == .nil then return .nil
    titleStart = title[1]; titleEnd = title[2]
    k = self~skipBlanks(text, title[3])
  end
  if k <= n then return .nil             -- trailing matter: not a definition
  return .array~of(label, url, i + 1, close, dest[1], dest[2], titleStart, titleEnd)
/* an opening fence as [character, runLength, startColumn], .nil if the
   line does not open one.  A backtick fence's info string may not itself
   contain a backtick (CommonMark), which keeps inline code at the start
   of a line from opening a block. */
::method fenceOpen private
  use strict arg text
  if self~indentWidth(text) > 3 then return .nil
  i = self~firstNonBlank(text)
  c = text~substr(i, 1)
  if c \== "`" & c \== "~" then return .nil
  run = self~runLen(text, i, c)
  if run < 3 then return .nil
  if c == "`" & text~substr(i + run)~pos("`") > 0 then return .nil
  return .array~of(c, run, i)
/* a closing fence: same character, at least the opening run, blanks only
   after it */
::method fenceClose private
  use strict arg text, fenceChar, fenceCount
  if self~indentWidth(text) > 3 then return .false
  i = self~firstNonBlank(text)
  if text~substr(i, 1) \== fenceChar then return .false
  run = self~runLen(text, i, fenceChar)
  if run < fenceCount then return .false
  return text~substr(i + run)~strip == ""
/* a horizontal rule: three or more of -, * or _, blanks allowed between,
   nothing else.  A --- line is read as a rule even under a paragraph,
   where CommonMark would make it a setext heading underline: the line
   alone cannot tell. */
::method isRule private
  use strict arg text
  if self~indentWidth(text) > 3 then return .false
  s = text~strip~changeStr(" ", "")~changeStr("09"x, "")
  if s~length < 3 then return .false
  c = s~left(1)
  if "-*_"~pos(c) = 0 then return .false
  return s~verify(c) = 0
/* a setext underline of equals signs, styled as a rule for the same
   reason */
::method isSetextEquals private
  use strict arg text
  if self~indentWidth(text) > 3 then return .false
  s = text~strip
  if s == "" then return .false
  return s~verify("=") = 0
/* a table delimiter row: only pipes, dashes, colons and blanks, with at
   least one pipe and one dash.  Whether a table is really there cannot
   be known from the line alone. */
::method isTableDelimiter private
  use strict arg text
  s = text~strip
  if s~pos("|") = 0 | s~pos("-") = 0 then return .false
  return s~verify("|-: " || "09"x) = 0
/* the column where a blockquote's content starts (after the > markers,
   nested ones included, each with one optional blank), 0 if the line is
   not a blockquote */
::method quoteEnd private
  use strict arg text
  n = text~length
  i = self~firstNonBlank(text)
  if text~substr(i, 1) \== ">" then return 0
  do while text~substr(i, 1) == ">"
    i += 1
    if self~isBlank(text~substr(i, 1)) then i += 1
  end
  return min(i, n + 1)
/* a list item marker as [markerStart, markerEnd, contentColumn,
   contentIndent], .nil if the line does not start an item.  contentIndent
   is the column count indentAfter aligns to: the indent, the marker, and
   the blanks after it (one when there are five or more, as CommonMark
   reads the rest as code). */
::method listMarker private
  use strict arg text
  n = text~length
  i = self~firstNonBlank(text)
  c = text~substr(i, 1)
  if "-*+"~pos(c) > 0 then markerEnd = i + 1
  else do
    j = i
    do while j <= n & self~isDigit(text~substr(j, 1)) & j - i < 9
      j += 1
    end
    if j = i then return .nil            -- no digits
    if text~substr(j, 1) \== "." & text~substr(j, 1) \== ")" then return .nil
    markerEnd = j + 1
  end
  next = text~substr(markerEnd, 1)
  if next \== "" & \self~isBlank(next) then return .nil
  content = self~skipBlanks(text, markerEnd)
  blanks = content - markerEnd
  if blanks >= 1 & blanks <= 4 then indent = (i - 1) + (markerEnd - i) + blanks
  else indent = (i - 1) + (markerEnd - i) + 1
  return .array~of(i, markerEnd, content, indent)

/* Inline recognition.  inline() appends runs for the text from a column
   and answers the state the line ends in ("" or "comment").  Constructs
   are taken left to right, so whichever starts first wins: a code span
   shields emphasis markers inside it, and emphasis shields its content
   as one run. */
::method inline private
  use strict arg runs, text, from
  n = text~length
  i = from
  do while i <= n
    c = text~substr(i, 1)
    select
      when c == "\" then do              -- an escape: the next character is data
        if i < n & self~isPunct(text~substr(i + 1, 1)) then i += 2
        else i += 1
      end
      when c == "`" then do
        run = self~runLen(text, i, "`")
        close = self~codeSpanEnd(text, i + run, run)
        if close > 0 then do
          runs~append(.array~of(i, close - i, "string"))
          i = close
        end
        else i += run                    -- an unclosed run is literal text
      end
      when c == "<" then do
        if text~substr(i, 4) == "<!--" then do
          e = text~pos("-->", i + 4)
          if e = 0 then do
            runs~append(.array~of(i, n - i + 1, "comment"))
            return "comment"
          end
          runs~append(.array~of(i, e + 3 - i, "comment"))
          i = e + 3
        end
        else do
          e = self~autolinkEnd(text, i)
          if e > 0 then do
            runs~append(.array~of(i, e - i, "number"))
            i = e
          end
          else do
            e = self~htmlTagEnd(text, i)
            if e > 0 then do
              runs~append(.array~of(i, e - i, "keyword"))
              i = e
            end
            else i += 1                  -- a comparison, not a tag
          end
        end
      end
      when c == "[" | (c == "!" & text~substr(i + 1, 1) == "[") then do
        link = self~linkAt(text, i)
        if link == .nil then i += 1
        else do
          do r over link[2]
            runs~append(r)
          end
          i = link[1]
        end
      end
      when c == "*" | c == "_" | c == "~" then do
        e = self~emphasisEnd(text, i)
        if e > 0 then do
          runs~append(.array~of(i, e - i, "keyword"))
          i = e
        end
        else i += self~runLen(text, i, c)
      end
      when c == "|" then do
        runs~append(.array~of(i, 1, "operator"))
        i += 1
      end
      otherwise i += 1
    end
  end
  return ""
/* the column after a code span whose opening run of runLength backticks
   ends before from: the next backtick run of exactly that length closes
   it (CommonMark), 0 if the line ends first */
::method codeSpanEnd private
  use strict arg text, from, runLength
  n = text~length
  i = from
  do while i <= n
    if text~substr(i, 1) == "`" then do
      run = self~runLen(text, i, "`")
      if run = runLength then return i + run
      i += run
    end
    else i += 1
  end
  return 0
/* the column after an emphasis span opening at i (**bold**, __bold__,
   *italic*, _italic_, ~~struck~~), 0 if there is none.  Simplified
   flanking: an opener may not be followed by a blank, a closer may not
   be preceded by one, and underscore emphasis may not open or close
   inside a word (snake_case_name stays plain), where asterisk emphasis
   may.  The content is one run, nesting and all. */
::method emphasisEnd private
  use strict arg text, i
  n = text~length
  c = text~substr(i, 1)
  run = self~runLen(text, i, c)
  if c == "~" & run < 2 then return 0
  bold = run >= 2
  next = text~substr(i + run, 1)
  if next == "" | self~isBlank(next) then return 0
  if c == "_" & i > 1 then do
    if self~isAlnum(text~substr(i - 1, 1)) then return 0
  end
  j = i + run
  do while j <= n
    ch = text~substr(j, 1)
    select
      when ch == "\" & j < n & self~isPunct(text~substr(j + 1, 1)) then j += 2
      when ch == "`" then do             -- a code span inside is content
        r2 = self~runLen(text, j, "`")
        e = self~codeSpanEnd(text, j + r2, r2)
        if e > 0 then j = e
        else j += r2
      end
      when ch == c then do
        r2 = self~runLen(text, j, c)
        if bold & r2 < 2 then j += r2    -- a single marker inside bold is content
        else if self~isBlank(text~substr(j - 1, 1)) then j += r2
        else if c == "_" & self~isAlnum(text~substr(j + r2, 1)) then j += r2
        else return j + r2
      end
      otherwise j += 1
    end
  end
  return 0
/* a link or image at i ([text](destination "title"), [text][label],
   [text][], ![alt](destination)) as [endColumn, runs], .nil if the text
   at i is not one.  A shortcut reference [text] alone is not styled:
   whether it is a link depends on a definition elsewhere. */
::method linkAt private
  use strict arg text, i
  n = text~length
  bracket = i
  if text~substr(i, 1) == "!" then bracket = i + 1
  close = self~bracketClose(text, bracket + 1)
  if close = 0 then return .nil
  runs = .array~new
  runs~append(.array~of(i, bracket - i + 1, "operator"))
  if close > bracket + 1 then runs~append(.array~of(bracket + 1, close - bracket - 1, "string"))
  after = text~substr(close + 1, 1)
  if after == "(" then do
    k = self~skipBlanks(text, close + 2)
    dest = self~destAt(text, k)
    if dest == .nil then return .nil
    k = self~skipBlanks(text, dest[3])
    title = .nil
    if text~substr(k, 1) \== ")" then do
      title = self~titleAt(text, k)
      if title == .nil then return .nil
      k = self~skipBlanks(text, title[3])
    end
    if text~substr(k, 1) \== ")" then return .nil
    runs~append(.array~of(close, 2, "operator"))
    if dest[2] >= dest[1] then runs~append(.array~of(dest[1], dest[2] - dest[1] + 1, "number"))
    if title \== .nil then runs~append(.array~of(title[1], title[2] - title[1] + 1, "string"))
    runs~append(.array~of(k, 1, "operator"))
    return .array~of(k + 1, runs)
  end
  if after == "[" then do
    labelClose = self~labelClose(text, close + 2)
    if labelClose = 0 then return .nil
    runs~append(.array~of(close, 2, "operator"))
    if labelClose > close + 2 then
      runs~append(.array~of(close + 2, labelClose - close - 2, "string"))
    runs~append(.array~of(labelClose, 1, "operator"))
    return .array~of(labelClose + 1, runs)
  end
  return .nil
/* the column of the ] matching a [ whose content starts at from, with
   nested brackets counted and escapes and code spans skipped; 0 if the
   line ends first */
::method bracketClose private
  use strict arg text, from
  n = text~length
  depth = 1
  j = from
  do while j <= n
    ch = text~substr(j, 1)
    select
      when ch == "\" & j < n & self~isPunct(text~substr(j + 1, 1)) then j += 2
      when ch == "`" then do
        r2 = self~runLen(text, j, "`")
        e = self~codeSpanEnd(text, j + r2, r2)
        if e > 0 then j = e
        else j += r2
      end
      when ch == "[" then do; depth += 1; j += 1; end
      when ch == "]" then do
        depth -= 1
        if depth = 0 then return j
        j += 1
      end
      otherwise j += 1
    end
  end
  return 0
/* the column of the ] ending a reference label whose content starts at
   from (no nesting; escapes honoured); 0 if there is none */
::method labelClose private
  use strict arg text, from
  n = text~length
  j = from
  do while j <= n
    ch = text~substr(j, 1)
    if ch == "\" & j < n & self~isPunct(text~substr(j + 1, 1)) then j += 2
    else if ch == "]" then return j
    else if ch == "[" then return 0
    else j += 1
  end
  return 0
/* a link destination at k as [start, end, nextColumn]: <...> (blanks
   allowed inside, as in CommonMark, but no unescaped <), or a run of
   non-blank characters with balanced parentheses.  An empty destination
   answers end before start.  .nil if what is at k cannot be a
   destination. */
::method destAt private
  use strict arg text, k
  n = text~length
  if text~substr(k, 1) == "<" then do
    e = text~pos(">", k + 1)
    if e = 0 then return .nil
    inside = text~substr(k + 1, e - k - 1)
    if inside~pos("<") > 0 then return .nil
    return .array~of(k, e, e + 1)
  end
  depth = 0
  j = k
  do while j <= n
    ch = text~substr(j, 1)
    if ch == "\" & j < n & self~isPunct(text~substr(j + 1, 1)) then j += 2
    else if self~isBlank(ch) then leave
    else if ch == "(" then do; depth += 1; j += 1; end
    else if ch == ")" then do
      if depth = 0 then leave
      depth -= 1; j += 1
    end
    else j += 1
  end
  if depth > 0 then return .nil
  return .array~of(k, j - 1, j)
/* a link title at k ("...", '...' or (...)) as [start, end, nextColumn],
   .nil if there is none */
::method titleAt private
  use strict arg text, k
  n = text~length
  c = text~substr(k, 1)
  if c == '"' | c == "'" then do
    j = k + 1
    do while j <= n
      ch = text~substr(j, 1)
      if ch == "\" & j < n & self~isPunct(text~substr(j + 1, 1)) then j += 2
      else if ch == c then return .array~of(k, j, j + 1)
      else j += 1
    end
    return .nil
  end
  if c == "(" then do
    j = k + 1
    do while j <= n
      ch = text~substr(j, 1)
      if ch == "\" & j < n & self~isPunct(text~substr(j + 1, 1)) then j += 2
      else if ch == "(" then return .nil
      else if ch == ")" then return .array~of(k, j, j + 1)
      else j += 1
    end
  end
  return .nil
/* the column after an autolink at i (<scheme:...> or <name@host>), 0 if
   there is none.  Bare addresses in text are not linkified, as in
   CommonMark. */
::method autolinkEnd private
  use strict arg text, i
  e = text~pos(">", i + 1)
  if e = 0 then return 0
  inside = text~substr(i + 1, e - i - 1)
  if inside == "" | inside~pos(" ") > 0 | inside~pos("09"x) > 0 | inside~pos("<") > 0 then return 0
  colon = inside~pos(":")
  if colon >= 3 & colon <= 33 then do    -- a scheme of 2 to 32 characters
    scheme = inside~left(colon - 1)
    if self~isLetter(scheme~left(1)) then
      if scheme~substr(2)~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+.-") = 0 then
        return e + 1
  end
  at = inside~pos("@")
  if at > 1 & inside~pos("@", at + 1) = 0 then do
    local = inside~left(at - 1)
    domain = inside~substr(at + 1)
    if local~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.!#$%&'*+/=?^_`{|}~-") = 0 then
      if domain~pos(".") > 1 & domain~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-") = 0 then
        if self~isAlnum(domain~right(1)) then return e + 1
  end
  return 0
/* the column after an inline HTML tag at i (<name ...>, </name>,
   <?...?>, <!DOCTYPE ...>), 0 if the < does not start one, so a
   comparison stays plain text */
::method htmlTagEnd private
  use strict arg text, i
  n = text~length
  c = text~substr(i + 1, 1)
  if c == "?" then do
    e = text~pos("?>", i + 2)
    if e = 0 then return 0
    return e + 2
  end
  if c == "!" then do                    -- a declaration (comments are earlier)
    c3 = text~substr(i + 2, 1)
    if \self~isLetter(c3) & c3 \== "[" then return 0
    return self~tagScan(text, i + 2)
  end
  j = i + 1
  if text~substr(j, 1) == "/" then j += 1
  if \self~isLetter(text~substr(j, 1)) then return 0
  j += 1
  do while j <= n
    ch = text~substr(j, 1)
    if \self~isAlnum(ch) & ch \== "-" then leave
    j += 1
  end
  ch = text~substr(j, 1)
  if ch \== "" & \self~isBlank(ch) & ch \== "/" & ch \== ">" then return 0
  return self~tagScan(text, j)
/* the column after the > ending a tag, quoted attribute values honoured;
   0 if the line ends first */
::method tagScan private
  use strict arg text, from
  n = text~length
  j = from
  do while j <= n
    ch = text~substr(j, 1)
    if ch == '"' | ch == "'" then do
      e = text~pos(ch, j + 1)
      if e = 0 then return 0
      j = e + 1
    end
    else if ch == ">" then return j + 1
    else j += 1
  end
  return 0

/* Small character helpers. */
::method isBlank private
  use strict arg c
  return c == " " | c == "09"x
::method isDigit private
  use strict arg c
  return c \== "" & "0123456789"~pos(c) > 0
::method isLetter private
  use strict arg c
  return c \== "" & c~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ") = 0
::method isAlnum private
  use strict arg c
  return c \== "" & c~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") = 0
::method isPunct private
  use strict arg c
  return c \== "" & ('!"#$%&' || "'" || '()*+,-./:;<=>?@[\]^_`{|}~')~pos(c) > 0
::method runLen private                  -- the length of the run of c at i
  use strict arg text, i, c
  n = text~length
  j = i
  do while j <= n & text~substr(j, 1) == c
    j += 1
  end
  return j - i
::method firstNonBlank private           -- the first non-blank column, n + 1 if none
  use strict arg text
  p = text~verify(" " || "09"x)
  if p = 0 then return text~length + 1
  return p
::method indentWidth private             -- leading blanks in columns, a tab counting four
  use strict arg text
  n = text~length
  width = 0
  i = 1
  do while i <= n
    c = text~substr(i, 1)
    if c == " " then width += 1
    else if c == "09"x then width += 4
    else leave
    i += 1
  end
  return width
::method skipBlanks private              -- the first non-blank column at or after i
  use strict arg text, i
  n = text~length
  do while i <= n & self~isBlank(text~substr(i, 1))
    i += 1
  end
  return i

/* OodMarkdownCompletion: the completion provider.  Opens by itself after
   a # typed in a link destination, offering the document's heading
   anchors; Ctrl+Space in a reference link offers the reference labels
   defined in the document.  Headings and definitions inside fenced code
   or HTML comments are not harvested, and nothing is proposed while the
   caret itself is in one. */
::class OodMarkdownCompletion public subclass OodAssistProvider
::method id
  return "markdown"
::method triggers
  return "#"
::method minPrefix
  return 0
::method propose
  use strict arg request
  out = .array~new
  if request~language \== "markdown" then return out
  before = request~before
  prefix = request~prefix
  if before~length < prefix~length then return out
  head = before~left(before~length - prefix~length)
  context = ""
  if head~right(3) == "](#" then context = "anchor"
  else if head~right(2) == "][" then context = "reference"
  else if head~right(1) == "[" then do
    prev = ""
    if head~length >= 2 then prev = head~substr(head~length - 1, 1)
    if prev \== "!" & prev \== "]" then context = "reference"
  end
  if context == "" then return out
  scan = self~scan(request)
  if scan[3] \== "" then return out      -- the caret is in code or a comment
  if context == "anchor" then do
    do a over scan[1]
      if a[1]~length <= prefix~length then iterate   -- not the anchor as typed
      if a[1]~left(prefix~length)~caselessEquals(prefix) then
        out~append(.OodProposal~new(a[1], request~prefixStart, request~caret, a[1], self~id, "WORD", a[2]))
    end
  end
  else do
    do r over scan[2]
      if r[1]~length <= prefix~length then iterate
      if r[1]~left(prefix~length)~caselessEquals(prefix) then
        out~append(.OodProposal~new(r[1], request~prefixStart, request~caret, r[1], self~id, "WORD", r[2]))
    end
  end
  return out
/* One pass over the document, in the language's own states:
   [anchors, references, caretState], anchors as [slug, headingText] and
   references as [label, destination], both in document order, harvested
   only from lines that start in the normal state.  Duplicate headings
   take -1, -2 suffixes as GitHub's anchors do; the first definition of
   a reference label wins, as in CommonMark. */
::method scan private
  use strict arg request
  lang = .OodMarkdownLanguage~new
  text = request~text
  if text == "" then lines = .array~of("")
  else lines = text~makeArray("0a"x)
  caretLine = text~left(request~caret - 1)~countStr("0a"x) + 1
  anchors = .array~new
  references = .array~new
  seenSlugs = .set~new
  seenLabels = .set~new
  caretState = ""
  state = ""
  do idx = 1 to lines~items
    line = lines[idx]
    if line~right(1) == "0d"x then line = line~left(line~length - 1)
    if idx = caretLine then caretState = state
    if state == "" then do
      heading = lang~headingText(line)
      if heading \== .nil & heading \== "" then do
        slug = self~slugify(heading)
        if slug \== "" then do
          candidate = slug
          suffix = 0
          do while seenSlugs~hasItem(candidate)
            suffix += 1
            candidate = slug || "-" || suffix
          end
          seenSlugs~put(candidate)
          anchors~append(.array~of(candidate, heading))
        end
      end
      ref = lang~refDefParts(line)
      if ref \== .nil then do
        key = self~labelKey(ref[1])
        if \seenLabels~hasItem(key) then do
          seenLabels~put(key)
          references~append(.array~of(ref[1], ref[2]))
        end
      end
    end
    state = lang~tokens(line, state)[2]
  end
  return .array~of(anchors, references, caretState)
/* a heading's anchor, GitHub-style: the rendered text lowercased,
   punctuation dropped, blanks as hyphens.  Inline markup is reduced to
   its text first (a link to its text, emphasis and code markers off);
   single underscores are kept, as GitHub keeps them in snake_case. */
::method slugify private
  use strict arg heading
  t = self~linkTextOnly(heading)
  t = t~changeStr("**", "")~changeStr("__", "")~changeStr("~~", "")
  t = t~changeStr("`", "")~changeStr("*", "")
  out = ""
  i = 1
  n = t~length
  do while i <= n
    c = t~substr(i, 1)
    if c == "\" & i < n then do          -- an escaped character is itself
      c = t~substr(i + 1, 1)
      i += 1
    end
    lc = c~lower
    if lc~verify("abcdefghijklmnopqrstuvwxyz0123456789_-") = 0 then out = out || lc
    else if c == " " | c == "09"x then out = out || "-"
    i += 1
  end
  return out
/* heading text with links and images reduced to their text, so the
   destination's letters do not leak into the slug */
::method linkTextOnly private
  use strict arg t
  out = ""
  i = 1
  n = t~length
  do while i <= n
    c = t~substr(i, 1)
    bracket = 0
    if c == "[" then bracket = i
    else if c == "!" & t~substr(i + 1, 1) == "[" then bracket = i + 1
    if bracket > 0 then do
      close = t~pos("]", bracket + 1)
      if close > 0 then do
        after = t~substr(close + 1, 1)
        if after == "(" | after == "[" then do
          closer = ")"
          if after == "[" then closer = "]"
          e = t~pos(closer, close + 2)
          if e > 0 then do
            out = out || t~substr(bracket + 1, close - bracket - 1)
            i = e + 1
            iterate
          end
        end
      end
    end
    out = out || c
    i += 1
  end
  return out
/* a reference label's matching key: case folded, blanks collapsed, as
   CommonMark matches labels */
::method labelKey private
  use strict arg label
  words = label~lower~makeArray(" " || "09"x)
  key = ""
  do w over words
    if w \== "" then key = key w
  end
  return key~strip

/* oodUseMarkdown: an editor made a Markdown one: the language, and
   completion first in its list.  Answers the language. */
::routine oodUseMarkdown public
  use strict arg editor
  editor~lang = .OodMarkdownLanguage~new
  editor~broker~addFirst(.OodMarkdownCompletion~new)
  return editor~lang

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
