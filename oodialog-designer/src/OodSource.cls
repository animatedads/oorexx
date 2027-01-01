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

/* OodSource.cls -- a source text read as code: its tokens, each with where it
   stands.  What its language says does not matter is not there: how lines
   are broken and indented, how many blanks, and in Rexx the case of symbols
   and which quotes a string has.  Two texts with the same tokens are the
   same code, however two people lay it out.
     s = oodSourceOf("rexx", text)      -- an OodSource
     s~key[i]  s~line[i]  s~col[i]  s~len[i]    the tokens of the code
     s~note                             -- the comments' words: an OodSource of its own
     oodSourceKind("a.cbl", text)       -- which reader a file needs
   The rule when a case is unclear: two texts are different.  A layout shown
   as a change costs a glance; a change hidden as layout costs a day.
   Design: docs/COMPARE.md ("As code").  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */

/* The tokens of one text, as arrays side by side.  A chunk is a statement,
   or what comes nearest to it: chunkEnd[k] is its last token. */
::class OodSource public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-30"
::attribute kind get
::attribute lines get
::attribute key get
::attribute line get
::attribute col get
::attribute len get
::attribute chunkEnd get
::attribute note                          -- the comments: an OodSource; .nil in one that is itself comments
::method init
  expose kind lines key line col len chunkEnd note
  use strict arg kind, lines
  key = .array~new; line = .array~new; col = .array~new; len = .array~new; chunkEnd = .array~new
  note = .nil
::method add
  expose key line col len
  use strict arg k, l, c, n
  key~append(k); line~append(l); col~append(c); len~append(n)
::method dropLast                         -- the last token was only a habit
  expose key line col len chunkEnd
  n = key~items
  key~delete(n); line~delete(n); col~delete(n); len~delete(n)
  k = chunkEnd~items
  if k > 0 then if chunkEnd[k] = n then chunkEnd~delete(k)
::method endChunk
  expose key chunkEnd
  n = key~items
  if n = 0 then return
  if chunkEnd~items > 0 then if chunkEnd[chunkEnd~items] = n then return
  chunkEnd~append(n)
::method chunkKeys                        -- each chunk as one string
  expose key chunkEnd
  self~endChunk
  out = .array~new(chunkEnd~items)
  a = 1
  do e over chunkEnd
    out~append(key~section(a, e - a + 1)~makeString("L", "00"x))
    a = e + 1
  end
  return out
::method lineKeys                         -- the tokens of lines a to b as one string
  expose key line
  use strict arg a, b
  self~firstOf(1)
  i = self~firstOf(a); e = self~firstOf(b + 1) - 1
  if e < i then return ""
  return key~section(i, e - i + 1)~makeString("L", "00"x)
::method firstOf                          -- the first token on line n or after it (tokens~items + 1: none)
  expose line first lines
  use strict arg n
  if \var("FIRST") then do
    first = .array~new(lines~items + 1)
    t = 1
    do l = 1 to lines~items + 1
      do while t <= line~items
        if line[t] >= l then leave
        t += 1
      end
      first[l] = t
    end
  end
  return first[max(1, min(n, lines~items + 1))]
::method without                          -- the same without the tokens of some lines (an array with those lines' indexes)
  expose kind lines key line col len chunkEnd note
  use strict arg gone
  s = .OodSource~new(kind, lines)
  k = 1
  do i = 1 to key~items
    if \gone~hasIndex(line[i]) then s~add(key[i], line[i], col[i], len[i])
    if k <= chunkEnd~items then if chunkEnd[k] = i then do; s~endChunk; k += 1; end
  end
  if note \== .nil then s~note = note~without(gone)
  return s

/* ---- which reader ---- */
::routine oodSourceKinds public
  return .array~of("rexx", "c", "java", "javascript", "css", "sql", "cobol", "jcl", "python", "json", "xml", "text")
::routine oodSourceKind public            -- by the file's type, else by what the text looks like
  use strict arg name, text = ""
  n = name~translate("/", "\")
  n = n~substr(n~lastPos("/") + 1)
  type = ""
  if n~pos(".") > 0 then type = n~substr(n~lastPos(".") + 1)~lower
  t = .context~package~local~oodSourceTypes
  if t == .nil then do
    t = .directory~new
    do e over .array~of("rexx rex rexx cls rxj orx exec rxs frm testgroup", "c c h cc cpp cxx hpp hxx inl cs m mm", "java java kt scala groovy", -
       "javascript js mjs cjs ts jsx tsx", "css css scss less", "sql sql ddl db2 sqlrpgle", "cobol cbl cob cpy cobol pco cblle", -
       "jcl jcl proc prc jcls", "python py pyw", "json json", "xml xml xsd xsl xslt svg xhtml html htm rss xaml", "text txt md markdown mkd log")
      parse var e k rest
      do x over rest~makeArray(" "); t[x] = k; end
    end
    .context~package~local~oodSourceTypes = t
  end
  if type \== "" then if t~hasIndex(type) then return t[type]
  head = text~left(4000)
  first = head~makeArray("0a"x)[1]
  if first == .nil then return "text"
  select
    when first~left(2) == "#!" & first~caselessPos("rexx") > 0 then return "rexx"
    when first~left(2) == "#!" & first~caselessPos("python") > 0 then return "python"
    when first~left(2) == "//" & first~caselessPos(" JOB ") > 0 then return "jcl"
    when first~strip~left(5) == "<?xml" then return "xml"
    when head~caselessPos("IDENTIFICATION DIVISION") > 0 then return "cobol"
    when first~strip~left(2) == "/*" | head~pos("0a"x"::") > 0 then return "rexx"
    otherwise return "text"
  end

/* oodSourceOf: read, or taken from the last few read (a comparison asks for
   the side that nobody has typed in again and again). */
::routine oodSourceOf public
  use strict arg kind, text
  kept = .context~package~local~oodSourceKept
  if kept == .nil then do; kept = .array~new; .context~package~local~oodSourceKept = kept; end
  do i = 1 to kept~items
    if kept[i][1] == kind then if kept[i][2] == text then return kept[i][3]
  end
  select case kind
    when "rexx" then s = readRexx(text)
    when "cobol" then s = readCobol(text)
    when "jcl" then s = readJcl(text)
    when "python" then s = readPython(text)
    when "xml" then s = readXml(text)
    when "text" then s = readProse(text)
    otherwise s = readC(text, kind)
  end
  s~endChunk; s~note~endChunk
  kept~append(.array~of(kind, text, s))
  if kept~items > 4 then kept~delete(1)
  return s

::routine started                         -- a new OodSource with its comments beside it
  use strict arg kind, text
  s = .OodSource~new(kind, linesOf(text))
  s~note = .OodSource~new("text", s~lines)
  return s
::routine linesOf
  use strict arg text
  if text == "" then return .array~new
  text = text~changeStr("0d0a"x, "0a"x)~changeStr("0d"x, "0a"x)
  return text~makeArray("0a"x)
/* a piece of a comment: its words; a rule of stars or dashes is layout */
::routine noted
  use strict arg s, l, c, text
  at = 1; n = text~length
  do forever
    a = text~verify(" " || "09"x, "N", at)
    if a = 0 then return
    e = text~verify(" " || "09"x, "M", a)
    if e = 0 then e = n + 1
    w = text~substr(a, e - a)
    b = w~verify("*-=/#+|_~", "N")
    if b > 0 then do                      -- (what is left of "/*** note ***/" is "note")
      z = w~reverse~verify("*-=/#+|_~", "N")
      s~note~add(w~substr(b, w~length - z - b + 2), l, c + a + b - 2, w~length - z - b + 2)
    end
    at = e
  end

/* ---- Rexx ----
   Dropped: line ends that end nothing (inside a clause going on, in a
   comment), empty clauses, the case of symbols, the quotes of strings, the
   length of a run of blanks.  Kept: a line end that ends a clause is a ";";
   a blank between two operands is an operator, so an operand that touches
   the one before it is marked: a(b) is a call and a (b) is not. */
::routine readRexx
  use strict arg text
  s = started("rexx", text)
  sym = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.!?"
  op3 = "\== **= //= ||= &&= >>= <<= \>> \<<"
  op2 = "== \= <> >< >= <= \> \< >> << ** // || && ~~ :: += -= *= /= %= |= &="
  not1 = "AC"x; not2 = "C2AC"x
  depth = 0                               -- of comments
  blank = .true                           -- a blank, or a line end, since the last token
  fresh = .true                           -- a clause may start here: no end needed
  owed = .false                           -- a line end was there: it ends the clause unless what follows says otherwise
  operand = .false                        -- the last token ends an operand
  words = 0; isIf = .false; first = ""    -- of the clause so far
  raw = ""                                -- in a ::resource: the line that ends it
  n = 0
  do text1 over s~lines
    n += 1
    l = text1; len = l~length; i = 1
    if n = 1 then if l~left(2) == "#!" then do; s~add("R"l, 1, 1, len); s~endChunk; iterate; end
    if raw \== "" then do
      if l~strip("T")~left(raw~length)~caselessEquals(raw) then do; s~add("Rend", n, 1, len); raw = ""; end
      else s~add("R"l, n, 1, len)
      s~endChunk
      fresh = .true; owed = .false; operand = .false; words = 0
      iterate
    end
    more = ""                             -- a , or - that may turn out to be the line's last: it goes on
    do forever
      if depth > 0 then do                -- in a comment
        at = i
        do while depth > 0
          x = l~pos("*/", at); y = l~pos("/*", at)
          if x = 0 & y = 0 then leave
          if y > 0 & (x = 0 | y < x) then do; depth += 1; at = y + 2; end
          else do; depth -= 1; at = x + 2; end
        end
        if depth > 0 then do; call noted s, n, i, l~substr(i); i = len + 1; leave; end
        call noted s, n, i, l~substr(i, at - i)
        i = at
      end
      j = l~verify(" " || "09"x, "N", i)
      if j = 0 then leave
      if j > i then blank = .true
      i = j
      c = l~substr(i, 1); two = l~substr(i, 2)
      if two == "/*" then do; depth = 1; i += 2
        if i > len then leave
        iterate
      end
      if two == "--" then do; call noted s, n, i, l~substr(i); i = len + 1; leave; end
      -- a token
      if more \== "" then do; s~add("O"more~word(1), n, more~word(2), 1); more = ""; end
      select
        when sym~pos(c) > 0 then do
          e = l~verify(sym, "N", i); if e = 0 then e = len + 1
          w = l~substr(i, e - i)
          if "eE"~pos(w~right(1)) > 0 then if w~length > 1 & w~verify("0123456789.") = w~length then if "+-"~pos(l~substr(e, 1)) > 0 then
            if l~substr(e + 1, 1)~dataType("W") then do      -- 1e+5
              e = l~verify("0123456789", "N", e + 1); if e = 0 then e = len + 1
              w = l~substr(i, e - i)
            end
          k = "W"w~upper; starts = .true; ends = .true
        end
        when c == '"' | c == "'" then do
          e = i + 1
          do forever
            q = l~pos(c, e)
            if q = 0 then do; e = len + 1; leave; end
            if l~substr(q + 1, 1) == c then do; e = q + 2; iterate; end
            e = q + 1; leave
          end
          v = l~substr(i + 1, max(0, e - i - 2))~changeStr(c || c, c)
          k = "S"v
          if e <= len then do
            h = l~substr(e, 1)~upper
            if h == "X" | h == "B" then if sym~pos(l~substr(e + 1, 1)) = 0 | e = len then do
              k = h || v~upper; e += 1
            end
          end
          starts = .true; ends = .true
        end
        when c == ";" then do
          i += 1
          if \fresh then do; s~add(";", n, i - 1, 1); s~endChunk; end
          fresh = .true; owed = .false; operand = .false; words = 0; blank = .true
          iterate
        end
        when c == "," | (c == "-" & two \== "-=") then do   -- perhaps the line goes on
          if owed then do; call clauseEnds; end
          more = c i; i += 1; operand = .false; fresh = .false; blank = .false
          iterate
        end
        otherwise do
          if two == not2 then do; c = "\"; two = "\"l~substr(i + 2, 1); wide = 1; end
          else if c == not1 then do; c = "\"; two = "\"l~substr(i + 1, 1); wide = 0; end
          else wide = 0
          three = two || l~substr(i + 2 + wide, 1)
          select
            when three~length = 3 & op3~wordPos(three) > 0 then k = "O"three
            when two~length = 2 & op2~wordPos(two) > 0 then k = "O"two
            otherwise k = "O"c
          end
          e = i + k~length - 1 + wide
          if k == "O<>" | k == "O><" then k = "O\="
          starts = (c == "(" | c == "["); ends = (c == ")" | c == "]")
        end
      end
      if owed then do                     -- the line end before this token
        if \(isIf & k == "WTHEN") then call clauseEnds
        owed = .false
      end
      if starts & operand & \blank then k = "+"k   -- it touches the operand before it
      s~add(k, n, i, e - i)
      words += 1
      if words = 1 then do; first = k; isIf = (k == "WIF" | k == "WWHEN"); end
      if words = 2 & isIf & k == "O=" then isIf = .false
      operand = ends; blank = .false; fresh = .false
      select
        when isIf & k == "WTHEN" then call opens
        when words = 1 & (k == "WELSE" | k == "WOTHERWISE") then if \l~substr(e)~strip~startsWith("=") then call opens
        when words = 2 & k == "O:" then call opens
        otherwise nop
      end
      i = e
      if i > len then leave
    end
    if more \== "" then do; blank = .true; iterate; end        -- the clause goes on: as a blank
    if depth = 0 & \fresh then owed = .true
    if depth = 0 then do
      blank = .true
      if first == "O::" then do
        call clauseEnds; owed = .false; first = ""
        if text1~strip~substr(3)~strip~word(1)~caselessEquals("resource") then do
          raw = "::END"
          parse upper var text1 . " END " d
          if d~strip \== "" then raw = text1~right(d~length)~strip~strip("B", '"')~strip("B", "'")
        end
      end
    end
  end
  return s
clauseEnds:                               -- a line end that ends a clause: a ";" after the last token
  if \fresh then do
    z = s~key~items
    s~add(";", s~line[z], s~col[z] + s~len[z] - 1, 0)
    s~endChunk
  end
  fresh = .true; operand = .false; words = 0; blank = .true
  return
opens:                                    -- after THEN, ELSE, a label: a line end or a ; says nothing
  fresh = .true; operand = .false; words = 0; isIf = .false; blank = .true
  s~endChunk
  return

/* ---- C and its kin, Java, JavaScript, CSS, SQL, JSON ----
   Habits that say nothing are left out too: a comma before a closing bracket
   (not in SQL), the last ; before a } in CSS and JavaScript, where C cuts a long
   string into pieces that follow each other, and which quotes JavaScript has. */
::routine readC
  use strict arg text, kind
  s = started(kind, text)
  word = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_$" || xrange("80"x, "FF"x)
  ops = "<<<= >>>= === !== >>> <<= >>= ... **= &&= ||= ??= -> ++ -- << >> <= >= == != && || += -= *= /= %= &= |= ^= :: => ?. ?? ** <>"
  js = (kind == "javascript"); sql = (kind == "sql"); css = (kind == "css")
  lineNote = "//"
  if sql then lineNote = "--"
  if css | kind == "json" then lineNote = "00"x
  if sql | css then word = word || "@#"
  if css then word = word || "-%"
  inNote = .false; inText = .false; blank = .true
  holes = .array~new                      -- of each `text ${ that stands open: how many { its hole has open
  n = 0; go = .false                      -- go: a # line that goes on
  last = ""
  do l over s~lines
    n += 1; len = l~length; i = 1
    if inText then do                     -- a `text` over several lines, as it is
      e = tickPiece(l, 1, holes)
      inText = (e <= 0); e = abs(e)
      s~add("S"l~left(e), n, 1, e)
      i = e + 1; last = "S"; if e > 0 then if l~substr(e, 1) == "{" then last = "("
      if inText then iterate
    end
    if kind == "c" & \inNote then if go | l~strip~left(1) == "#" then do   -- the preprocessor's: a line is a line
      x = l~pos("//"); part = l
      if x > 0 then if l~left(x)~countStr('"') // 2 = 0 then do; part = l~left(x - 1); call noted s, n, x, l~substr(x); end
      a = part~verify(" " || "09"x, "N")
      if part~pos("/*") = 0 then do
        if a > 0 then s~add("#"part~translate(" ", "09"x)~space(1), n, a, part~strip("T")~length - a + 1)
        go = (part~strip("T")~right(1) == "\")
        if \go then s~endChunk
        last = ";"; blank = .true
        iterate
      end
    end
    go = .false
    if js & \inNote then if wordPos(last, "return break continue throw yield") > 0 then s~add("nl", s~line[s~line~items], s~col[s~col~items], 0)
    do while i <= len
      if inNote then do
        x = l~pos("*/", i)
        if x = 0 then do; call noted s, n, i, l~substr(i); i = len + 1; leave; end
        call noted s, n, i, l~substr(i, x - i)
        i = x + 2; inNote = .false
        iterate
      end
      j = l~verify(" " || "09"x, "N", i)
      if j = 0 then leave
      if j > i then blank = .true
      i = j
      c = l~substr(i, 1); two = l~substr(i, 2)
      if two == "/*" then do; inNote = .true; i += 2; iterate; end
      if two == lineNote then do; call noted s, n, i, l~substr(i); i = len + 1; leave; end
      select
        when word~pos(c) > 0 | (c == "." & (css | js) & l~substr(i + 1, 1)~dataType("W")) then do
          e = l~verify(word, "N", i); if e = 0 then e = len + 1
          if c == "." then e = numberOn(l, i + 1, word)
          if c~dataType("W") then do                  -- 1.5e-3
            do while e <= len
              if l~substr(e, 1) == "." then e = numberOn(l, e + 1, word)
              else if "+-"~pos(l~substr(e, 1)) > 0 & "eE"~pos(l~substr(e - 1, 1)) > 0 & l~substr(i, 2)~lower \== "0x" then e = numberOn(l, e + 1, word)
              else leave
            end
          end
          k = l~substr(i, e - i)
          if c == "." then k = "0"k       -- .5 is 0.5
          if sql then k = k~upper
        end
        when js & c == "`" then do
          e = tickPiece(l, i + 1, holes)
          inText = (e <= 0); e = max(i, abs(e)) + 1
          k = "S"l~substr(i, e - i)
        end
        when js & c == "}" & holes~items > 0 & holes[max(1, holes~items)] = 0 then do       -- the hole ends, its text goes on
          holes~delete(holes~items)
          e = tickPiece(l, i + 1, holes)
          inText = (e <= 0); e = max(i, abs(e)) + 1
          k = "S"l~substr(i, e - i)
        end
        when c == '"' | c == "'" then do
          if sql then do
            e = i + 1
            do forever
              q = l~pos(c, e)
              if q = 0 then do; e = len + 1; leave; end
              if l~substr(q + 1, 1) == c then do; e = q + 2; iterate; end
              e = q + 1; leave
            end
          end
          else e = quoteEnd(l, i)
          k = l~substr(i, e - i)
          if js | css then if k~length > 1 & k~right(1) == c then if k~verify("'" || '"', "M", 2) = k~length then k = '"' || k~substr(2, k~length - 2) || '"'
          if kind == "c" & c == '"' then do
            call cString s, l, n, i, e, last == "string"
            last = "string"; blank = .false; i = e
            iterate
          end
          k = "S"k
        end
        when js & c == "/" & regexMay(last) then do          -- a regular expression: its blanks count
          e = regexEnd(l, i)
          k = "S"l~substr(i, e - i)
        end
        otherwise do
          k = c
          do w = min(4, len - i + 1) to 2 by -1
            if (" "ops" ")~pos(" "l~substr(i, w)" ") > 0 & l~substr(i, w)~pos(" ") = 0 then do; k = l~substr(i, w); leave; end
          end
          e = i + k~length
          if js & (k == "++" | k == "--") & blank & s~line~items > 0 then if s~line[s~line~items] < n then k = "nl"k   -- (a line end before it ends the statement)
          if css & blank then if ".#:[*-"~pos(c) > 0 & ",;{}>+~("~pos(last~right(1)) = 0 then k = " "k     -- "a .b" is not "a.b"
        end
      end
      if last == "," then if k == "}" | ((js | kind == "json") & (k == ")" | k == "]")) then do
        z = s~key~items                   -- (but [a,,] has a hole)
        if z > 1 then if "{[(,"~pos(s~key[z - 1]~right(1)) = 0 | s~key[z - 1]~length > 1 then if \sql then s~dropLast
      end
      if last == ";" & k == "}" & (js | css) then if s~key~items > 0 then if s~key[s~key~items] == ";" then s~dropLast
      if holes~items > 0 then do
        if k == "{" then holes[holes~items] = holes[holes~items] + 1
        if k == "}" then holes[holes~items] = holes[holes~items] - 1
      end
      s~add(k, n, i, e - i)
      last = k; blank = .false
      if k~length > 2 & k~left(1) == "S" & js then if k~right(2) == "${" then last = "("
      if k == ";" | k == "{" | k == "}" then s~endChunk
      i = e
    end
    blank = .true
  end
  return s
/* a C string: its words and signs, each a token, so that a change is seen at its word
   and "one " "two" is "one two" */
::routine cString
  use strict arg s, l, n, i, e, goesOn
  if goesOn then s~dropLast               -- (the quote that ended the piece before)
  else s~add('"', n, i, 1)
  stop = e                                -- the closing quote's column, if there is one
  if e - 1 > i & l~substr(e - 1, 1) == '"' then stop = e - 1
  word = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_" || xrange("80"x, "FF"x)
  at = i + 1
  do while at < stop
    c = l~substr(at, 1)
    if c == "\" then do                   -- "\n" is one; "\12" and "\x1f" with all that follows, for "\1" "2" is not "\12"
      x = at + 2
      if "xXuU01234567"~pos(l~substr(at + 1, 1)) > 0 then x = l~verify(word, "N", at + 1)
    end
    else if word~pos(c) > 0 then x = l~verify(word, "N", at)
    else x = at + 1
    if x = 0 | x > stop then x = stop
    s~add('"'l~substr(at, x - at), n, at, x - at)
    at = x
  end
  s~add('"', n, max(i, e - 1), 1)
::routine numberOn
  use strict arg l, at, word
  e = l~verify(word, "N", at)
  if at > l~length then return at
  if e = 0 then e = l~length + 1
  return e
::routine quoteEnd                        -- the column after a string that starts at i; \ escapes; the line's end ends it
  use strict arg l, i
  c = l~substr(i, 1); e = i + 1
  do forever
    q = l~pos(c, e)
    if q = 0 then return l~length + 1
    b = q - 1
    do while b > i & l~substr(max(b, 1), 1) == "\"; b -= 1; end
    if (q - 1 - b) // 2 = 0 then return q + 1
    e = q + 1
  end
::routine tickPiece                       -- a piece of a `text`: the column of its ` or of the { of a ${; less than 0: the line's end
  use strict arg l, at, holes
  do while at <= l~length
    c = l~substr(at, 1)
    if c == "\" then at += 1
    else if c == "`" then return at
    else if c == "$" & l~substr(at + 1, 1) == "{" then do; holes~append(0); return at + 1; end
    at += 1
  end
  return -l~length
/* an f"text {with} holes", from column i to before e: its pieces, and what stands in the
   holes as tokens; open: a hole stands open from the line before.  Answers: does one still? */
::routine formatted
  use strict arg s, l, n, i, e, open, word
  a = i                                   -- where the piece begins
  at = i
  do forever
    if \open then do
      do while at < e
        c = l~substr(at, 1)
        if c == "{" then if l~substr(at + 1, 1) == "{" then at += 1; else leave
        at += 1
      end
      if at >= e then do; if e > a then s~add("S"l~substr(a, e - a), n, a, e - a); return .false; end
      at += 1
      s~add("S"l~substr(a, at - a), n, a, at - a)
    end
    open = .true; deep = 0
    do while at < e
      c = l~substr(at, 1); two = l~substr(at, 2)
      select
        when c == " " | c == "09"x then do; at += 1; iterate; end
        when deep = 0 & (c == "}" | c == ":" | (c == "!" & two \== "!=") | (c == "=" & two \== "==" & "}!:"~pos(l~substr(at + 1)~strip~left(1)) > 0)) then do; open = .false; leave; end
        when c == '"' | c == "'" then do; x = quoteEnd(l, at); k = "S"l~substr(at, x - at); end
        when word~pos(c) > 0 then do
          x = l~verify(word, "N", at); if x = 0 then x = l~length + 1
          if c~dataType("W") then if l~substr(x, 1) == "." then x = numberOn(l, x + 1, word)
          k = l~substr(at, x - at)
        end
        otherwise do
          x = at + 1; k = c
          if wordPos(two, "** // << >> <= >= == != :=") > 0 then do; x = at + 2; k = two; end
          if "([{"~pos(c) > 0 then deep += 1
          if ")]}"~pos(c) > 0 then deep -= 1
        end
      end
      s~add(k, n, at, x - at)
      at = x
    end
    if open then return .true             -- (the line ends in the hole)
    a = at                                -- ":>5}" and what follows, up to the next hole
  end
::routine regexMay                        -- may a / after this token start a regular expression?
  use strict arg last
  if last == "" then return .true
  if wordPos(last, "return typeof case in of delete void throw new else do") > 0 then return .true
  return "(,=:[!&|?{};+-*%<>~^"~pos(last~right(1)) > 0 & last~left(1) \== "S"
::routine regexEnd
  use strict arg l, i
  set = .false
  do e = i + 1 to l~length
    c = l~substr(e, 1)
    select
      when c == "\" then e += 1
      when c == "[" then set = .true
      when c == "]" then set = .false
      when c == "/" & \set then do
        do e = e + 1 while e <= l~length
          if \l~substr(e, 1)~dataType("A") then leave
        end
        return e
      end
      otherwise nop
    end
  end
  return i + 1                            -- none: a / it is

/* ---- COBOL: also from cards ----
   Fixed form: 1-6 and 73-80 are the deck's numbers, 7 says what the card
   is.  Case does not count, nor do the commas and semicolons between
   operands. */
::routine readCobol
  use strict arg text
  s = started("cobol", text)
  cards = 0; other = 0
  do l over s~lines
    if l~strip == "" then iterate
    if l~length >= 7 & " *-/Dd"~pos(l~substr(7, 1)) > 0 & (l~left(6)~strip == "" | l~left(6)~dataType("W")) then cards += 1
    else if l~left(6)~strip == "" | (l~strip~length <= 6 & l~strip~dataType("W")) then cards += 0
    else other += 1
  end
  fixed = cards > 0 & other * 20 <= cards
  word = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
  n = 0
  do l over s~lines
    n += 1; i = 1
    if fixed then do
      l = l~left(min(72, l~length))
      c = l~substr(7, 1)
      if c == "*" | c == "/" then do; call noted s, n, 8, l~substr(8); iterate; end
      if c == "-" | c == "D" | c == "d" then s~add("card"c~upper, n, 7, 1)
      i = 8
    end
    len = l~length
    do while i <= len
      i = l~verify(" " || "09"x, "N", i)
      if i = 0 then leave
      c = l~substr(i, 1)
      if l~substr(i, 2) == "*>" then do; call noted s, n, i, l~substr(i + 2); leave; end
      select
        when word~pos(c) > 0 then do
          e = l~verify(word, "N", i); if e = 0 then e = len + 1
          do while l~substr(e, 1) == "." & word~pos(l~substr(e + 1, 1)) > 0 & e < len   -- 1.5, and a picture's 9.99
            x = l~verify(word, "N", e + 1); e = x; if x = 0 then e = len + 1
          end
          k = l~substr(i, e - i)~upper
        end
        when c == '"' | c == "'" then do
          e = i + 1
          do forever
            q = l~pos(c, e)
            if q = 0 then do; e = len + 1; leave; end
            if l~substr(q + 1, 1) == c then do; e = q + 2; iterate; end
            e = q + 1; leave
          end
          k = "S"l~substr(i, e - i)
        end
        when (c == "," | c == ";") & (i = len | l~substr(i + 1, 1) == " ") then do; i += 1; iterate; end
        otherwise do
          k = c; e = i + 1
          if wordPos(l~substr(i, 2), "** >= <= <> ==") > 0 then do; k = l~substr(i, 2); e = i + 2; end
        end
      end
      s~add(k, n, i, e - i)
      if k == "." then s~endChunk
      i = e
    end
  end
  return s

/* ---- JCL: 73-80 are the deck's numbers; what follows the operands is a remark ---- */
::routine readJcl
  use strict arg text
  s = started("jcl", text)
  n = 0; go = .false
  do l over s~lines
    n += 1
    if l~left(2) \== "//" & l~left(2) \== "/*" then do      -- data: every column of it
      s~add("R"l~strip("T"), n, 1, l~strip("T")~length); s~endChunk; go = .false
      iterate
    end
    if l~left(3) == "//*" then do; call noted s, n, 4, l~substr(4, max(0, min(l~length, 72) - 3)); iterate; end
    l = l~left(min(l~length, 72))
    if l~left(2) == "/*" then do; s~add(l~strip("T"), n, 1, l~strip("T")~length); s~endChunk; iterate; end
    i = 3
    if \go then do                        -- the name, the operation
      e = l~pos(" ", 3); if e = 0 then e = l~length + 1
      s~add("//"l~substr(3, e - 3), n, 1, e - 1)
      i = l~verify(" ", "N", e)
      if i = 0 then do; s~endChunk; iterate; end
      e = l~pos(" ", i); if e = 0 then e = l~length + 1
      s~add(l~substr(i, e - i), n, i, e - i)
      i = e
    end
    i = l~verify(" ", "N", i)
    if i = 0 then do; s~endChunk; go = .false; iterate; end
    quoted = .false; a = i; go = .false
    do i = i to l~length + 1              -- the operands: up to a blank that is in no quotes
      c = l~substr(i, 1)
      if c == "'" then quoted = \quoted
      if quoted & i <= l~length then iterate
      if c == " " | c == "," | i > l~length then do
        if i > a then s~add(l~substr(a, i - a), n, a, i - a)
        if c == "," then do
          s~add(",", n, i, 1); a = i + 1
          if l~substr(i + 1, 1) == " " then do; go = .true; i += 1; leave; end
          iterate
        end
        leave
      end
    end
    if i <= l~length then call noted s, n, i, l~substr(i)
    if \go then s~endChunk
  end
  return s

/* ---- Python: how deep a line stands counts, not how wide a step is ---- */
::routine readPython
  use strict arg text
  s = started("python", text)
  word = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_" || xrange("80"x, "FF"x)
  ops = "**= //= >>= <<= ... -> := ** // << >> <= >= == != += -= *= /= %= &= |= ^= @="
  opened = .array~new                     -- of each open bracket: is a comma before its end only a habit?
  steps = .array~of(0); open = 0; long = ""; go = .false; n = 0; f = .false; hole = .false     -- f: the long text is an f"""text"""
  do l over s~lines
    n += 1; i = 1; len = l~length
    if long \== "" then do                -- in a """text""": as it is
      e = l~pos(long)
      x = e + 3; if e = 0 then x = len + 1
      if f then hole = formatted(s, l, n, 1, x, hole, word)
      else s~add("S"l~left(x - 1), n, 1, x - 1)
      if e = 0 then iterate
      i = x; long = ""
    end
    else if open = 0 & \go then do
      a = l~verify(" " || "09"x, "N")
      if a = 0 then iterate
      if l~substr(a, 1) \== "#" then do
        w = 0
        do x = 1 to a - 1
          if l~substr(x, 1) == " " then w += 1
          else w = (w % 8 + 1) * 8
        end
        if w > steps[steps~items] then do; steps~append(w); s~add("in", n, a, 0); end
        do while w < steps[steps~items]; steps~delete(steps~items); s~add("out", n, a, 0); end
        if w \= steps[steps~items] then s~add("odd", n, a, 0)
      end
    end
    go = .false; some = (i > 1)            -- (a long text that ends here ends a statement, too)
    do while i <= len
      i = l~verify(" " || "09"x, "N", i)
      if i = 0 then leave
      c = l~substr(i, 1)
      if c == "#" then do; call noted s, n, i, l~substr(i); leave; end
      if c == "\" & l~substr(i + 1)~strip == "" then do; go = .true; leave; end
      some = .true
      select
        when c == '"' | c == "'" then do
          three = copies(c, 3)
          if l~substr(i, 3) == three then do
            x = l~pos(three, i + 3)
            e = x + 3; if x = 0 then do; long = three; e = len + 1; end
          end
          else e = quoteEnd(l, i)
          z = s~key~items
          f = .false                      -- is it f"..."?  Then what stands in its { } is code
          if z > 0 then if s~line[z] = n & s~col[z] + s~len[z] = i & s~len[z] <= 2 then f = s~key[z]~lower~verify("rft") = 0 & s~key[z]~lower~verify("ft", "M") > 0
          if f then do
            hole = formatted(s, l, n, i, e, .false, word)
            i = e; iterate
          end
          k = "S"l~substr(i, e - i)
          if e - i > 2 & l~substr(i, 3) \== three then if k~right(1) == c & k~verify("'" || '"', "M", 3) = k~length then k = 'S"'k~substr(3, k~length - 3)'"'
        end
        when word~pos(c) > 0 then do
          e = l~verify(word, "N", i); if e = 0 then e = len + 1
          if c~dataType("W") then if l~substr(e, 1) == "." then e = numberOn(l, e + 1, word)
          k = l~substr(i, e - i)
        end
        otherwise do
          k = c
          do w = min(3, len - i + 1) to 2 by -1
            if (" "ops" ")~pos(" "l~substr(i, w)" ") > 0 & l~substr(i, w)~pos(" ") = 0 then do; k = l~substr(i, w); leave; end
          end
          e = i + k~length
          z = s~key~items
          if "([{"~pos(c) > 0 then do      -- f(a,) is f(a), (a,) is not (a), (a, b,) is (a, b); a[1,] is not a[1]
            open += 1
            before = ""; if z > 0 then before = s~key[z]
            touches = (z > 0); if touches then touches = word~pos(before~right(1)) > 0 | before~right(1) == ")" | before~right(1) == "]"
            if touches then touches = wordPos(before, "return in and or not if else elif while for yield assert del import from print is lambda") = 0
            opened~append(c == "{" | (c == "(" & touches) | (c == "[" & \touches))
          end
          if k == "," & opened~items > 0 then if z > 0 then do
            opened[opened~items] = opened[opened~items] + 2    -- (0 or 1, and 2 for each comma)
          end
          if ")]}"~pos(c) > 0 then do
            open = max(0, open - 1)
            if opened~items > 0 then do
              v = opened[opened~items]; opened~delete(opened~items)
              if s~key[max(1, z)] == "," & (v // 2 = 1 | v >= 4) then s~dropLast
            end
          end
        end
      end
      s~add(k, n, i, e - i)
      i = e
    end
    if open = 0 & \go & long == "" & s~key~items > 0 then if s~key[s~key~items] \== ";" then if some then do
      s~add(";", n, max(1, len), 0); s~endChunk
    end
  end
  return s

/* ---- XML and HTML: how elements and texts are broken into lines and
   indented does not count.  Nor does a blank between a text and the tag next to
   it: an indenting editor puts them there.  In a page's running text that
   blank is seen; there, compare without this. ---- */
::routine readXml
  use strict arg text
  s = started("xml", text)
  inTag = .false; until = ""; n = 0; space = " " || "09"x
  do l over s~lines
    n += 1; i = 1; len = l~length
    do while i <= len
      if until \== "" then do             -- a comment, or CDATA
        x = l~pos(until, i)
        e = x + until~length; if x = 0 then e = len + 1
        if until == "-->" then do
          stop = e; if x > 0 then stop = x
          call noted s, n, i, l~substr(i, stop - i)
        end
        else s~add("R"l~substr(i, e - i), n, i, e - i)
        if x > 0 then until = ""
        i = e
        iterate
      end
      j = l~verify(space, "N", i)
      if j = 0 then leave
      i = j; c = l~substr(i, 1)
      select
        when l~substr(i, 4) == "<!--" then do; until = "-->"; i += 4; iterate; end
        when l~substr(i, 9) == "<![CDATA[" then do; until = "]]>"; s~add("<![CDATA[", n, i, 9); i += 9; iterate; end
        when inTag then do
          select
            when c == '"' | c == "'" then do
              e = l~pos(c, i + 1); if e = 0 then e = len
              k = "S"l~substr(i + 1, max(0, e - i - 1)); e += 1
              if k~pos('"') > 0 then k = k || c
            end
            when c == ">" | l~substr(i, 2) == "/>" | l~substr(i, 2) == "?>" then do
              k = ">"; e = i + 1; if c \== ">" then do; k = l~substr(i, 2); e = i + 2; end
              inTag = .false
            end
            when c == "=" then do; k = "="; e = i + 1; end
            otherwise do
              e = l~verify(space"=>/'" || '"', "M", i + 1); if e = 0 then e = len + 1
              k = l~substr(i, e - i)
            end
          end
        end
        when c == "<" then do
          e = l~verify(space"/>", "M", i + 2); if e = 0 then e = len + 1
          k = l~substr(i, e - i); inTag = .true
        end
        otherwise do                      -- a word of the text
          e = l~verify(space"<", "M", i); if e = 0 then e = len + 1
          k = "T"l~substr(i, e - i)
        end
      end
      s~add(k, n, i, e - i)
      if k == ">" | k == "/>" | k == "?>" then s~endChunk
      i = e
    end
  end
  return s

/* ---- a text for people: words; a paragraph's end counts, a line's does not ---- */
::routine readProse
  use strict arg text
  s = started("text", text)
  n = 0; space = " " || "09"x; gap = .false; fence = .false
  do l over s~lines
    n += 1
    if l~strip~left(3) == "```" then do; fence = \fence; s~add("R"l~strip, n, 1, l~length); s~endChunk; gap = .false; iterate; end
    if fence then do; s~add("R"l~strip("T"), n, 1, l~length); s~endChunk; iterate; end
    a = l~verify(space, "N")
    if a = 0 then do; gap = .true; iterate; end
    c = l~substr(a, 1)
    -- a heading, a list's item, a table's row starts a line of its own
    if gap | "#*-+|>"~pos(c) > 0 | l~substr(a)~word(1)~strip("T", ".")~dataType("W") then if s~key~items > 0 then do
      z = s~key~items; s~add("para", s~line[z], s~col[z] + s~len[z] - 1, 0); s~endChunk
    end
    gap = .false
    do while a > 0
      e = l~verify(space, "M", a); if e = 0 then e = l~length + 1
      k = l~substr(a, e - a)
      s~add(k, n, a, e - a)
      if ".!?:"~pos(k~right(1)) > 0 then s~endChunk
      a = l~verify(space, "N", e)
      if e > l~length then a = 0
    end
  end
  return s
