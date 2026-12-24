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

/* OodLayout.cls -- code layout (v0.63): how ooRexx code is laid out, rule by
   rule, from a layout file the person (or the project) chooses.  Everyone
   has a view on indentation; nobody's is imposed: the designer ships a few
   common layouts (in layouts/, each a .layout.txt), and any of them can be copied and
   changed.  No ooDialog: the studio, the page and tools/oodlayout.rex use it.

   A layout file is lines of key = value (blank lines and -- comments are
   passed over):
     name = Classic Rexx            description = ...
     indent.width = 3               spaces a level (or tab.width with indent.tabs)
     indent.tabs = no               yes: a level is a tab
     tab.width = 8                  a tab's width, when tabs are used
     indent.do = yes                a do/loop's body indented a level
     indent.end = outer             END under its DO (outer), or under the body (body)
     indent.select = yes            WHEN and OTHERWISE indented under SELECT
     indent.then = yes              an instruction on the line after THEN or ELSE indented a level
     indent.continuation = 2        spaces more for a line that continues the one before (, or -)
     indent.method = 0              levels for a method's body under its ::METHOD directive
     indent.label = left            a label at the left edge (left), or with the code (code)
     comments.indent = code         a comment alone on a line indented with the code (code), or left as it is (keep)
     keywords.case = keep           the instructions' keywords as written (keep), lower, upper or capital
     space.after.comma = keep       one: one blank after each comma outside strings and comments
     blank.lines.max = 2            at most this many blank lines together (-1: as many as written)
     trailing.blanks = strip        strip: blanks at the ends of lines removed
   A rule not in the file keeps the designer's own (layouts/designer.layout.txt).

   format(text) lays out code: a method's body, or a whole program or class
   file.  It never changes what the code means: only blanks at the starts and
   ends of lines, the case of instruction keywords, a blank after a comma and
   the number of blank lines together.  It checks that: the code's signature
   (every token outside the blanks, keywords' case aside, and its line ends)
   must be the same after, or the layout is refused and the code given back
   as it was (93.900, saying so).

   Which layout: the project's (its layout file), else the person's
   (OOD_LAYOUT, or the file .ood-layout in their home folder: a layout's name
   or a file), else the designer's own.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::class OodLayout public
::attribute rules get                      -- .directory: KEY -> value (upper-case keys)
::attribute source                         -- the file it was read from ("" the defaults)
::method defaults class                    -- the designer's own layout
  d = .directory~new
  d["NAME"] = "ooDialog Designer"
  d["DESCRIPTION"] = "Two spaces a level, END under its DO, keywords as written: what the designer writes."
  d["INDENT.WIDTH"] = 2; d["INDENT.TABS"] = "no"; d["TAB.WIDTH"] = 8
  d["INDENT.DO"] = "yes"; d["INDENT.END"] = "outer"; d["INDENT.SELECT"] = "yes"; d["INDENT.THEN"] = "yes"
  d["INDENT.CONTINUATION"] = 2; d["INDENT.METHOD"] = 0; d["INDENT.LABEL"] = "left"
  d["COMMENTS.INDENT"] = "code"; d["KEYWORDS.CASE"] = "keep"; d["SPACE.AFTER.COMMA"] = "keep"
  d["BLANK.LINES.MAX"] = 2; d["TRAILING.BLANKS"] = "strip"
  return d
::method known class                       -- the rules a layout file may set, and what each may be
  k = .directory~new
  k["NAME"] = "*"; k["DESCRIPTION"] = "*"
  k["INDENT.WIDTH"] = "#"; k["TAB.WIDTH"] = "#"; k["INDENT.CONTINUATION"] = "#"; k["INDENT.METHOD"] = "#"; k["BLANK.LINES.MAX"] = "-#"
  k["INDENT.TABS"] = "yes no"; k["INDENT.DO"] = "yes no"; k["INDENT.SELECT"] = "yes no"; k["INDENT.THEN"] = "yes no"
  k["INDENT.END"] = "outer body"; k["INDENT.LABEL"] = "left code"; k["COMMENTS.INDENT"] = "code keep"
  k["KEYWORDS.CASE"] = "keep lower upper capital"; k["SPACE.AFTER.COMMA"] = "keep one"; k["TRAILING.BLANKS"] = "strip keep"
  return k
::method init
  expose rules
  use strict arg text = ""
  rules = self~class~defaults
  self~source = ""
  if text \== "" then self~read(text)
::method fromFile class                    -- a layout from its file
  use strict arg f
  s = .stream~new(f)
  if s~query("exists") == "" then raise syntax 93.900 array(oodT("layout.err.noFile", f))
  s~open("READ"); t = s~charIn(1, s~chars); s~close
  l = self~new(t)
  l~source = f
  return l
::method read                              -- rules from a layout file's text: each checked; a wrong one refused, saying which line
  expose rules
  use strict arg text
  k = self~class~known
  n = 0
  do line over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    n += 1
    l = line~strip
    if l == "" | l~left(2) == "--" then iterate
    parse var l key "=" value
    key = key~strip~upper; value = value~strip
    if \k~hasIndex(key) then raise syntax 93.900 array(oodT("layout.err.rule", n, key~lower))
    allowed = k[key]
    select
      when allowed == "*" then nop
      when allowed == "#" then if \value~dataType("W") | value < 0 then raise syntax 93.900 array(oodT("layout.err.value", n, key~lower, value, "0, 1, 2 ..."))
      when allowed == "-#" then if \value~dataType("W") | value < -1 then raise syntax 93.900 array(oodT("layout.err.value", n, key~lower, value, "-1, 0, 1 ..."))
      otherwise do
        value = value~lower
        if wordPos(value, allowed) = 0 then raise syntax 93.900 array(oodT("layout.err.value", n, key~lower, value, allowed))
      end
    end
    rules[key] = value
  end
::method rule
  expose rules
  use strict arg key
  return rules[key~upper]
::method name
  return self~rule("name")
::method lines                             -- the layout as a file's lines (all its rules, the defaults' order)
  expose rules
  out = .array~new
  do key over .array~of("NAME", "DESCRIPTION", "INDENT.WIDTH", "INDENT.TABS", "TAB.WIDTH", "INDENT.DO", "INDENT.END", -
      "INDENT.SELECT", "INDENT.THEN", "INDENT.CONTINUATION", "INDENT.METHOD", "INDENT.LABEL", "COMMENTS.INDENT", -
      "KEYWORDS.CASE", "SPACE.AFTER.COMMA", "BLANK.LINES.MAX", "TRAILING.BLANKS")
    out~append(key~lower "=" rules[key])
  end
  return out~makeString("L", "0a"x) || "0a"x

/* ---- the layouts there are, and which one is used ---- */
::method shippedFolder class               -- the designer's layouts: OOD_LAYOUTS, else layouts/ beside src/
  f = value("OOD_LAYOUTS", , "ENVIRONMENT")
  if f \== "" then return f
  here = filespec("location", .context~package~name)
  if SysIsFileDirectory(here || ".." || .File~separator || "layouts") then return here || ".." || .File~separator || "layouts"
  return here~strip("T", .File~separator)   -- (a flat tree, as the page's /home/rexx: the layouts beside the classes)
::method homeFolder class                  -- the person's own: ~/.ood-layouts (a copy they changed goes there)
  h = value("HOME", , "ENVIRONMENT")
  if h == "" then h = value("USERPROFILE", , "ENVIRONMENT")
  return h || .File~separator || ".ood-layouts"
::method available class                   -- .array of .array(id, name, file): the shipped ones, then the person's own
  out = .array~new
  do dir over .array~of(self~shippedFolder, self~homeFolder)
    call SysFileTree dir || .File~separator || "*.layout.txt", "f.", "FO"
    names = .array~new
    do i = 1 to f.0; names~append(f.i); end
    do f over names~sort
      id = filespec("name", f); id = id~left(id~length - 11)
      name = oodLayoutNameOf(f)                -- (a layout file that cannot be read is not offered)
      if name \== .nil then out~append(.array~of(id, name, f))
    end
  end
  return out
::method named class                       -- a layout by its id (a file's name less .layout.txt) or its file
  use strict arg which
  if which == "" then return self~new
  if SysIsFile(which) then return self~fromFile(which)
  do a over self~available
    if a[1]~caselessEquals(which) then return self~fromFile(a[3])
  end
  raise syntax 93.900 array(oodT("layout.err.noFile", which))
::method mine class                        -- the person's choice: OOD_LAYOUT, else the first line of ~/.ood-layout ("" none)
  v = value("OOD_LAYOUT", , "ENVIRONMENT")
  if v \== "" then return v~strip
  f = self~choiceFile
  if \SysIsFile(f) then return ""
  s = .stream~new(f); s~open("READ"); v = s~lineIn; s~close
  return v~strip
::method choiceFile class
  h = value("HOME", , "ENVIRONMENT")
  if h == "" then h = value("USERPROFILE", , "ENVIRONMENT")
  return h || .File~separator || ".ood-layout"
::method chooseMine class                  -- the person's choice kept (the file ~/.ood-layout): answers that file
  use strict arg which
  f = self~choiceFile
  s = .stream~new(f); s~open("WRITE REPLACE"); s~lineOut(which); s~close
  return f
::method chosen class                      -- .array(layout, origin): the project's, else the person's, else the designer's
  use strict arg project = .nil, m = (self~mine)   -- (v0.71: the page gives the person's choice, kept in the browser)
  if project \== .nil then if project~layout \== "" then do
    signal on syntax name notProject
    return .array~of(self~named(project~layout), "PROJECT")
  end
notProject:
  signal off syntax
  if m \== "" then do
    signal on syntax name notMine
    return .array~of(self~named(m), "MINE")
  end
notMine:
  return .array~of(self~new, "DEFAULT")

/* ---- laying out ---- */
::method formatDesign                      -- (v0.71) every event's and method's code of a design laid out; each refused one left as it was; answers how many changed
  use strict arg d                         -- (the studio and the page alike: Code > Lay out all)
  n = 0
  do m over d~methodNames~makeArray(" ")
    if m == "" then iterate
    old = d~getMethod(m)
    new = oodLayoutOr(self, old)
    if new \== old then do; d~setMethod(m, new); n += 1; end
  end
  names = .array~of("form")
  do c over d~controlNames~makeArray(" "); if c \== "" then names~append(c); end
  do c over names
    do ev over d~eventNames(c)~makeArray(" ")
      code = d~getEventCode(c, ev)
      if code == "" then iterate
      new = oodLayoutOr(self, code)
      if new \== code then do; d~setEventCode(c, ev, new); n += 1; end
    end
  end
  return n
::method format                            -- the code laid out; refused (and nothing changed) if its meaning would change
  use strict arg text
  nl = "0a"x
  if text~pos("0d0a"x) > 0 then nl = "0d0a"x
  out = self~layOut(text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x))
  result = out~makeString("L", nl)
  if text~right(nl~length) == nl then result = result || nl
  if oodLayoutSignature(text) \== oodLayoutSignature(result) then raise syntax 93.900 array(oodT("layout.err.meaning"))
  return result
::method layOut private
  use strict arg lines
  r = self~rules
  w = r["INDENT.WIDTH"]
  useTabs = r["INDENT.TABS"] == "yes"
  out = .array~new
  stack = .array~new                       -- open blocks: .directory KIND (DO SELECT) LEVEL OTHERWISE
  ifLevels = .array~new                    -- the level of the last IF at each block depth (for ELSE)
  base = 0                                 -- the level code starts at (a method's body under ::METHOD)
  pending = 0                              -- one more level for the next instruction (after THEN or ELSE)
  cont = 0                                 -- spaces more: the line before continues on this one
  inComment = 0                            -- /* */ depth at the start of the line
  blanks = 0
  maxBlank = r["BLANK.LINES.MAX"]
  do raw over lines
    line = raw
    if r["TRAILING.BLANKS"] == "strip" then line = line~strip("T")
    if inComment > 0 then do                -- inside a comment that began on a line before: as it is
      out~append(line)
      inComment = oodLayoutCommentDepth(raw, inComment)
      blanks = 0
      iterate
    end
    code = line~strip("L")
    if code == "" then do
      blanks += 1
      if maxBlank >= 0, blanks > maxBlank then iterate
      out~append("")
      iterate
    end
    blanks = 0
    parsed = oodLayoutClauses(code)          -- the clauses' first words, its last code token, where its code ends
    if code~left(2) == "::" then do          -- a directive: at the left edge; a method's body under it
      stack = .array~new; ifLevels = .array~new; pending = 0; cont = 0
      out~append(self~caseKeywords(code, parsed))
      base = 0
      w1 = code~substr(3)~word(1)~upper
      if wordPos(w1, "METHOD ROUTINE") > 0 then base = r["INDENT.METHOD"]
      inComment = oodLayoutCommentDepth(raw, 0)
      iterate
    end
    level = base + stack~items
    if stack~items > 0 then level = self~blockBodyLevel(stack)
    first = parsed["FIRST"]                  -- the first clause's first word, upper case ("" a comment line)
    isComment = parsed["COMMENTONLY"]
    if \isComment then do
      select
        when first == "END" & stack~items > 0 then do
          b = stack~lastItem
          level = b["LEVEL"]
          if r["INDENT.END"] == "body" then level += 1
          if b["KIND"] == "SELECT" & r["INDENT.END"] == "body" then level = b["LEVEL"] + (r["INDENT.SELECT"] == "yes")
        end
        when (first == "WHEN" | first == "OTHERWISE") & stack~items > 0 then do
          if stack~lastItem["KIND"] == "SELECT" then level = stack~lastItem["LEVEL"] + (r["INDENT.SELECT"] == "yes")
        end
        when first == "ELSE" then do
          if ifLevels~hasIndex(stack~items + 1) then level = ifLevels[stack~items + 1]
          pending = 0
        end
        otherwise nop
      end
      if pending > 0 & first \== "ELSE" then level += pending
    end
    indent = level * w
    if isComment & r["COMMENTS.INDENT"] == "keep" then text = line
    else if parsed["LABEL"] & r["INDENT.LABEL"] == "left" then text = self~caseKeywords(code, parsed)
    else do
      spaces = indent + cont
      if useTabs then lead = copies("09"x, spaces % w) || copies(" ", spaces // w)
      else lead = copies(" ", spaces)
      text = lead || self~caseKeywords(code, parsed)
    end
    if r["SPACE.AFTER.COMMA"] == "one" then text = oodLayoutCommas(text)
    out~append(text)
    inComment = oodLayoutCommentDepth(raw, 0)
    if isComment then iterate                -- a comment changes nothing of the structure
    -- the structure after this line
    lineLevel = level
    if pending > 0 & first \== "ELSE" then pending = 0
    do c over parsed["CLAUSES"]              -- each clause's first word, in order
      select
        when c == "IF" then ifLevels[stack~items + 1] = lineLevel
        when c == "DO" | c == "LOOP" then do
          b = .directory~new; b["KIND"] = "DO"; b["LEVEL"] = lineLevel; b["OTHERWISE"] = .false
          stack~append(b)
        end
        when c == "SELECT" then do
          b = .directory~new; b["KIND"] = "SELECT"; b["LEVEL"] = lineLevel; b["OTHERWISE"] = .false
          stack~append(b)
        end
        when c == "OTHERWISE" then if stack~items > 0 then stack~lastItem["OTHERWISE"] = .true
        when c == "END" then if stack~items > 0 then do
          stack~delete(stack~items)
          ifLevels~remove(stack~items + 2)
        end
        otherwise nop
      end
    end
    last = parsed["LAST"]                    -- THEN or ELSE at the line's end: the next instruction a level in
    if (last == "THEN" | last == "ELSE") & r["INDENT.THEN"] == "yes" then pending = 1
    if parsed["CONTINUES"] then cont = r["INDENT.CONTINUATION"]
    else cont = 0
  end
  return out
::method blockBodyLevel private            -- the level of the code in the innermost block
  use strict arg stack
  r = self~rules
  b = stack~lastItem
  if b["KIND"] == "SELECT" then do
    l = b["LEVEL"] + (r["INDENT.SELECT"] == "yes")
    if b["OTHERWISE"] then l += 1
    return l
  end
  return b["LEVEL"] + (r["INDENT.DO"] == "yes")
::method caseKeywords private              -- the clauses' instruction keywords in the layout's case
  use strict arg code, parsed
  how = self~rules["KEYWORDS.CASE"]
  if how == "keep" then return code
  ks = parsed["KEYWORDAT"]
  do k = ks~items to 1 by -1                -- (from the right, as they were found from the left: the positions stay right)
    parse value ks[k] with at "," len
    word = code~substr(at, len)
    select
      when how == "lower" then new = word~lower
      when how == "upper" then new = word~upper
      otherwise new = word~left(1)~upper || word~substr(2)~lower
    end
    code = code~overlay(new, at)
  end
  return code

/* ---- the routines: a line's clauses, comments, the signature ---- */

-- a line of code read as ooRexx reads it, far enough to lay it out: each
-- clause's first word (clauses end at ; and after THEN, ELSE and OTHERWISE),
-- where each instruction keyword is (to change its case), the last token
-- before any comment, whether it continues on the next line (, or - at its
-- end), whether it is only a comment, whether it is a label
::routine oodLayoutClauses public
  use strict arg code
  d = .directory~new
  clauses = .array~new; at = .array~new
  keywords = "ADDRESS ARG CALL DO DROP ELSE END EXIT EXPOSE FORWARD GUARD IF INTERPRET ITERATE LEAVE LOOP NOP NUMERIC OPTIONS",
    "OTHERWISE PARSE PROCEDURE PULL PUSH QUEUE RAISE REPLY RETURN SAY SELECT SIGNAL THEN TRACE USE WHEN"
  i = 1; n = code~length
  startClause = .true
  lastTok = ""; continues = .false; onlyComment = .true; label = .false
  do while i <= n
    ch = code~substr(i, 1)
    select
      when ch == " " | ch == "09"x then i += 1
      when code~substr(i, 2) == "--" then leave                       -- a line comment: the rest
      when code~substr(i, 2) == "/*" then do                          -- a comment: to its end, or the line's
        j = code~pos("*/", i + 2)
        if j = 0 then leave
        i = j + 2
      end
      when ch == '"' | ch == "'" then do                              -- a string, its doubled quotes inside
        j = i + 1
        do forever
          k = code~pos(ch, j)
          if k = 0 then do; j = n + 1; leave; end
          if code~substr(k + 1, 1) == ch then j = k + 2
          else do; j = k + 1; leave; end
        end
        onlyComment = .false
        lastTok = "STRING"; startClause = .false
        i = j
      end
      when ch == ";" then do
        onlyComment = .false
        startClause = .true; lastTok = ";"; i += 1
      end
      when oodLayoutSymbolChar(ch) then do
        j = i
        do while j <= n, oodLayoutSymbolChar(code~substr(j, 1)); j += 1; end
        word = code~substr(i, j - i)
        uw = word~upper
        onlyComment = .false
        rest = code~substr(j)~strip("L")
        if startClause then do
          isKeyword = wordPos(uw, keywords) > 0
          if rest~left(1) == "=" & rest~left(2) \== "==" then isKeyword = .false   -- an assignment, not an instruction
          if rest~left(1) == "~" | rest~left(1) == "[" then isKeyword = .false      -- a message to a variable
          if rest~left(1) == ":" & rest~left(2) \== "::" then do                    -- a label
            label = .true
            isKeyword = .false
          end
          if isKeyword then do
            clauses~append(uw); at~append(i || "," || (j - i))
          end
          else clauses~append("")
          startClause = .false
          if wordPos(uw, "THEN ELSE OTHERWISE") > 0 & isKeyword then startClause = .true
        end
        else if wordPos(uw, "THEN ELSE OTHERWISE") > 0 then do                   -- ends the clause before it
          clauses~append(uw); at~append(i || "," || (j - i))
          startClause = .true
        end
        lastTok = uw
        i = j
      end
      otherwise do                                                    -- an operator or a special character
        onlyComment = .false
        lastTok = ch; startClause = .false
        i += 1
      end
    end
  end
  if lastTok == "," then continues = .true
  if lastTok == "-" then continues = .true
  d["CLAUSES"] = clauses
  d["KEYWORDAT"] = at
  d["FIRST"] = ""
  if clauses~items > 0 then d["FIRST"] = clauses[1]
  d["LAST"] = lastTok
  d["CONTINUES"] = continues
  d["COMMENTONLY"] = onlyComment
  d["LABEL"] = label
  return d
::routine oodLayoutOr public                -- code laid out, or as it was when the layout refuses it
  use strict arg l, code
  signal on syntax name refused
  return l~format(code)
refused:
  return code
::routine oodLayoutNameOf                 -- a layout file's name, or .nil when it cannot be read
  use strict arg f
  signal on syntax name bad
  return .OodLayout~fromFile(f)~name
bad:
  return .nil
::routine oodLayoutSymbolChar
  use strict arg c
  return c~verify("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._!?@#$") = 0
::routine oodLayoutCommentDepth public    -- the /* */ depth at the end of a line, given the depth at its start
  use strict arg line, depth
  i = 1; n = line~length
  do while i <= n
    if depth = 0 then do
      ch = line~substr(i, 1)
      if line~substr(i, 2) == "--" then return 0
      if ch == '"' | ch == "'" then do
        k = line~pos(ch, i + 1)
        if k = 0 then return 0
        i = k + 1
        iterate
      end
      if line~substr(i, 2) == "/*" then do; depth = 1; i += 2; iterate; end
      i += 1
    end
    else do
      if line~substr(i, 2) == "/*" then do; depth += 1; i += 2; iterate; end
      if line~substr(i, 2) == "*/" then do; depth -= 1; i += 2; iterate; end
      i += 1
    end
  end
  return depth
::routine oodLayoutCommas public          -- one blank after each comma outside strings and comments
  use strict arg line
  out = ""; i = 1; n = line~length
  do while i <= n
    ch = line~substr(i, 1)
    select
      when line~substr(i, 2) == "--" then do; out = out || line~substr(i); leave; end
      when line~substr(i, 2) == "/*" then do
        j = line~pos("*/", i + 2)
        if j = 0 then do; out = out || line~substr(i); leave; end
        out = out || line~substr(i, j + 2 - i); i = j + 2
      end
      when ch == '"' | ch == "'" then do
        j = i + 1
        do forever
          k = line~pos(ch, j)
          if k = 0 then do; j = n + 1; leave; end
          if line~substr(k + 1, 1) == ch then j = k + 2
          else do; j = k + 1; leave; end
        end
        out = out || line~substr(i, j - i); i = j
      end
      when ch == "," then do
        out = out || ","
        i += 1
        if i <= n then do
          do while i <= n, line~substr(i, 1) == " "; i += 1; end
          if i <= n then out = out || " "
        end
      end
      otherwise do; out = out || ch; i += 1; end
    end
  end
  return out
-- the code's signature: what a layout may not change.  Every character
-- outside blanks, in upper case outside strings and comments (so a keyword's
-- case may change), strings and comments exactly, a mark at each non-blank
-- line's end.  Blank lines, and blanks at a line's start and end and after
-- commas, are not in it.
::routine oodLayoutSignature public
  use strict arg text
  out = .mutableBuffer~new
  depth = 0
  do line over text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
    if line~strip == "" then iterate
    i = 1; n = line~length
    do while i <= n
      ch = line~substr(i, 1)
      if depth > 0 then do
        if line~substr(i, 2) == "/*" then do; depth += 1; out~append("/*"); i += 2; iterate; end
        if line~substr(i, 2) == "*/" then do; depth -= 1; out~append("*/"); i += 2; iterate; end
        if ch \== " " & ch \== "09"x then out~append(ch)
        i += 1
        iterate
      end
      select
        when ch == " " | ch == "09"x then i += 1
        when line~substr(i, 2) == "--" then do
          out~append(line~substr(i)~strip("T")); i = n + 1
        end
        when line~substr(i, 2) == "/*" then do; depth = 1; out~append("/*"); i += 2; end
        when ch == '"' | ch == "'" then do
          j = i + 1
          do forever
            k = line~pos(ch, j)
            if k = 0 then do; j = n + 1; leave; end
            if line~substr(k + 1, 1) == ch then j = k + 2
            else do; j = k + 1; leave; end
          end
          out~append(line~substr(i, j - i)); i = j
        end
        otherwise do; out~append(ch~upper); i += 1; end
      end
    end
    out~append("|")
  end
  return out~string

::requires "OodUi.cls"
