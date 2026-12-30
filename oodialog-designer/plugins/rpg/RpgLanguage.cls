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

/* RpgLanguage.cls -- RPG III, RPG IV (columns and free form) and CL in the
   designer's editor: colours by column, completion that knows which column it
   is in, and the slips of columns marked while typing.  What a program means is
   the engine's to say (RpgEngine.cls), when asked.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
::requires "OodEditGuard.cls"
::requires "RpgColumns.cls"

/* The kit a project document carries: language, provider, guard. */
::class RpgKit public
::attribute dialect get
::attribute columns get
::attribute language get
::attribute provider get
::attribute guard get
::method init
  expose dialect columns language provider guard
  use strict arg columns, dialect
  language = .RpgLanguage~new(columns, dialect)
  provider = .RpgCompletion~new(self)
  guard = .RpgColumnGuard~new(self)

/* The state a line begins in: DIALECT, or DIALECT and a word: FREE (all of it),
   BLOCK (between /FREE and /END-FREE), DATA (behind **), REM (in a CL comment). */
::method slips
  use strict arg text
  return rpgSlips(self, text)

::class RpgLanguage public subclass OodLanguage
::attribute dialect get
::method init
  expose columns dialect ops bifs keys free
  use strict arg columns, dialect
  ops = .directory~new
  do d over .array~of("rpg", "rpgle", "clp")
    s = .set~new; do w over columns~words(d, "OP"); s~put(w); end
    ops[d] = s
  end
  bifs = .set~new; do w over columns~words("rpgle", "BIF"); bifs~put(w); end
  keys = .set~new; do w over columns~words("rpgle", "KEYWORD"); keys~put(w); end
  free = .set~new; do w over columns~words("rpgle", "FREE"); free~put(w); end
::method name
  expose dialect
  return dialect
::method isOperation
  expose ops
  use strict arg d, w
  return ops[d]~hasItem(w)
::method keywords
  expose columns dialect
  out = columns~words(dialect, "OP")~copy
  if dialect == "rpgle" then do; out~appendAll(columns~words("rpgle", "FREE")); out~appendAll(columns~words("rpgle", "KEYWORD")); end
  return out
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_#@$%-"
::method indentAfter                       -- the next line of a sheet begins on the same sheet
  use strict arg lineText
  if lineText~length >= 6 & lineText~left(5)~strip == "" & "HFDEILCOP"~pos(lineText~substr(6, 1)~upper) > 0 & lineText~substr(7, 1) \== "*" then return lineText~left(6)
  return self~indentAfter:super(lineText)
::method stateFor                          -- the state behind a line, and what the line is: MARK COMMENT DIRECTIVE DATA FREE SHEET CL
  expose dialect
  use strict arg text, stateIn
  parse var stateIn d mode
  if d == "" then d = dialect
  u = text~upper
  mark = rpgMark(u)
  if mark \== "" & mode \== "FREE" then return .array~of(mark, "MARK", mark)
  if mode == "DATA" then return .array~of(d "DATA", "DATA", d)
  if d == "dds" then return .array~of(d, "DDS", d)
  if d == "clp" then do
    parse value rpgClRest(text, mode == "REM") with open
    if open then return .array~of(d "REM", "CL", d)
    return .array~of(d, "CL", d)
  end
  if u~strip == "**FREE" then return .array~of(d "FREE", "DIRECTIVE", d)
  if mode == "FREE" then return .array~of(d "FREE", "FREE", d)
  if text~left(2) == "**" then return .array~of(d "DATA", "DATA", d)
  w = u~strip
  if w == "/FREE" then return .array~of(d "BLOCK", "DIRECTIVE", d)
  if w == "/END-FREE" then return .array~of(d, "DIRECTIVE", d)
  if mode == "BLOCK" then return .array~of(d "BLOCK", "FREE", d)
  if text~substr(7, 1) == "*" then return .array~of(d, "COMMENT", d)
  if text~substr(7, 1) == "/" | text~substr(7, 1) == "+" then return .array~of(d, "DIRECTIVE", d)
  if text~left(7)~strip == "" then return .array~of(d, "FREE", d)
  return .array~of(d, "SHEET", d)
::method tokens
  expose columns ops bifs keys free
  use strict arg text, stateIn = ""
  st = self~stateFor(text, stateIn)
  runs = .array~new
  n = text~length
  if n = 0 then return .array~of(runs, st[1])
  select case st[2]
    when "MARK", "DIRECTIVE" then runs~append(.array~of(1, n, "directive"))
    when "COMMENT" then runs~append(.array~of(1, n, "comment"))
    when "DATA" then runs~append(.array~of(1, n, "string"))
    when "FREE" then self~words(runs, text, 1, n, "free")
    when "CL" then self~words(runs, text, 1, n, "cl", stateIn~word(2) == "REM")
    when "DDS" then do
      if text~substr(7, 1) == "*" then runs~append(.array~of(1, n, "comment"))
      else self~words(runs, text, 1, n, "dds")
    end
    otherwise do
      if text~left(5)~strip \== "" then runs~append(.array~of(1, min(5, n), "gutter"))
      if n >= 6 then runs~append(.array~of(6, 1, "directive"))
      sh = columns~sheetOf(st[3], text)
      if sh \== .nil then do v over columns~values(st[3], text)
        f = v[1]; a = f[2]; b = min(f[3], n)
        select
          when f[1] == "OP" then do
            w = text~substr(a, b - a + 1)~strip~upper; if w~pos("(") > 1 then w = w~left(w~pos("(") - 1)
            style = "text"; if ops[st[3]]~hasItem(w) then style = "keyword"
            runs~append(.array~of(a, b - a + 1, style))
          end
          when f[1] == "NOTE" then runs~append(.array~of(a, b - a + 1, "comment"))
          when wordpos(f[1], "EXPR KEYWORDS CONST F1 F2") > 0 then self~words(runs, text, a, b, "free")
          when v[2]~strip~datatype("N") then runs~append(.array~of(a, b - a + 1, "number"))
          when wordpos(f[1], "TYPE DES DEVICE DEF DS LEVEL COND HI LO EQ IND ADD") > 0 then runs~append(.array~of(a, b - a + 1, "operator"))
          otherwise nop
        end
      end
      if n > 80 then runs~append(.array~of(81, n - 80, "comment"))
    end
  end
  return .array~of(runs, st[1])
::method words private                     -- words, literals, numbers and comments between two columns
  expose ops bifs keys free
  use strict arg runs, text, a, b, kind, remark = .false
  i = a
  letters = self~wordChars
  do while i <= b
    c = text~substr(i, 1)
    if remark | (kind == "cl" & text~substr(i, 2) == "/*") then do
      from = i; if \remark then from = i + 2
      e = text~pos("*/", from)
      if e = 0 | e > b then e = b; else e += 1
      runs~append(.array~of(i, e - i + 1, "comment")); i = e + 1; remark = .false
      iterate
    end
    if kind == "free" & text~substr(i, 2) == "//" then do; runs~append(.array~of(i, b - i + 1, "comment")); return; end
    select
      when c == "'" then do
        e = i + 1
        do forever
          e = text~pos("'", e)
          if e = 0 | e > b then do; e = b; leave; end
          if text~substr(e + 1, 1) == "'" then do; e += 2; iterate; end
          leave
        end
        runs~append(.array~of(i, e - i + 1, "string")); i = e + 1
      end
      when c~datatype("W") then do
        e = text~verify("0123456789.", "N", i); if e = 0 | e > b then e = b + 1
        runs~append(.array~of(i, e - i, "number")); i = e
      end
      when letters~pos(c) > 0 | c == "*" | c == "&" then do
        e = text~verify(letters, "N", i + 1); if e = 0 | e > b then e = b + 1
        w = text~substr(i, e - i)~upper
        style = ""
        select
          when w~length > 1 & (c == "*" | c == "&") then style = "directive"
          when kind == "cl" & ops["clp"]~hasItem(w) then style = "keyword"
          when kind == "free" & (free~hasItem(w) | bifs~hasItem(w) | keys~hasItem(w)) then style = "keyword"
          otherwise nop
        end
        if style \== "" then runs~append(.array~of(i, e - i, style))
        i = e
      end
      when "+-/=<>();:"~pos(c) > 0 then do; runs~append(.array~of(i, 1, "operator")); i += 1; end
      otherwise i += 1
    end
  end

/* Completion: operations in the operation's columns, names of the program and
   functions in the others.  It asks the sheet, not the word before. */
::class RpgCompletion public subclass OodAssistProvider
::method init
  expose kit
  use strict arg kit
::method id
  return "rpg"
::method minPrefix
  return 2
::method propose
  expose kit
  use strict arg request
  out = .array~new
  p = request~prefix~upper
  if p == "" then return out
  text = request~text
  lineAt = 1; if request~prefixStart > 1 then lineAt = text~lastPos("0a"x, request~prefixStart - 1) + 1
  e = text~pos("0a"x, lineAt); if e = 0 then e = text~length + 1
  line = text~substr(lineAt, e - lineAt)
  col = request~prefixStart - lineAt + 1
  state = ""; what = "FREE"; d = kit~dialect
  k = 0
  lang = kit~language
  do l over text~left(lineAt - 1)~makeArray("0a"x); state = lang~stateFor(l, state)[1]; end
  st = lang~stateFor(line, state); what = st[2]; d = st[3]
  if wordpos(what, "COMMENT DATA MARK DIRECTIVE") > 0 then return out
  lists = .array~new; names = .true
  c = kit~columns
  select
    when what == "CL" then lists~append(.array~of("OP", c~words("clp", "OP")))
    when what == "SHEET" then do
      f = .nil
      sh = c~sheetOf(d, line)
      if sh \== .nil then do x over sh~fields; if col >= x[2] & col <= x[3] then f = x; end
      if f == .nil then return out
      if f[1] == "OP" then do; lists~append(.array~of("OP", c~words(d, "OP"))); names = .false; end
      else if f[1] == "KEYWORDS" then lists~append(.array~of("KEYWORD", c~words(d, "KEYWORD")))
      else if f[1] == "EXPR" then lists~append(.array~of("BIF", c~words(d, "BIF")))
      else if f[2] = f[3] | f[4] == "R" then return out
    end
    when what == "FREE" then do; lists~append(.array~of("FREE", c~words(d, "FREE"))); lists~append(.array~of("BIF", c~words(d, "BIF"))); end
    otherwise nop
  end
  if names then lists~append(.array~of("NAME", rpgNames(c, lang, text)))
  seen = .set~new
  lower = request~prefix == request~prefix~lower
  do li over lists
    kind = "KEYWORD"; if li[1] == "NAME" then kind = "VARIABLE"
    do w over li[2]
      if w~length <= p~length | w~left(p~length)~upper \== p | seen~hasItem(w~upper) then iterate
      seen~put(w~upper)
      t = w; if lower then t = w~lower
      out~append(.OodProposal~new(t, request~prefixStart, request~caret, t, "rpg", kind, li[1]~lower))
    end
  end
  return out

/* The slips of columns, while typing.  A mark, never a stop. */
::class RpgColumnGuard public subclass OodGuard
::method init
  expose kit
  use strict arg kit
::method id
  return "rpg"
::method stages
  return "TYPE"
::method check
  expose kit
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  at = 1
  do s over rpgSlips(kit, text)
    out~append(.OodFinding~new(s[1], s[2], "WARN", s[3], s[4], "", "rpg"))
  end
  return out

/* .Array of .Array(start, length, code, words, line) */
::routine rpgSlips public
  use strict arg kit, text
  out = .array~new
  c = kit~columns; lang = kit~language
  state = ""; at = 1; n = 0
  do l over text~makeArray("0a"x)
    n += 1
    st = lang~stateFor(l, state); state = st[1]
    if l~pos("09"x) > 0 & (st[2] == "SHEET") then out~append(.array~of(at + l~pos("09"x) - 1, 1, "TAB", "a TAB: RPG goes by columns, and only blanks fill them", n))
    if st[2] == "SHEET" then do
      if c~sheetOf(st[3], l) == .nil then do
        if l~length >= 6 & l~substr(6, 1) \== " " then out~append(.array~of(at + 5, 1, "SHEET", "'"l~substr(6, 1)"' in column 6 is no specification of this RPG", n))
      end
      else do
        o = c~outside(st[3], l)
        if o~items > 0 then out~append(.array~of(at + o[1] - 1, 1, "OUTSIDE", "column" o[1] "belongs to no field of" c~sheetOf(st[3], l)~title, n))
        do f over c~askew(st[3], l)
          side = "ends in column" f[3]; if f[4] == "L" then side = "begins in column" f[2]
          out~append(.array~of(at + f[2] - 1, max(1, min(f[3], l~length) - f[2] + 1), "ASKEW", f[1] side, n))
        end
        do v over c~values(st[3], l)
          if v[1][1] \== "OP" then iterate
          w = v[2]~strip~upper; if w~pos("(") > 1 then w = w~left(w~pos("(") - 1)~strip
          if \lang~isOperation(st[3], w) then out~append(.array~of(at + v[1][2] - 1, v[1][3] - v[1][2] + 1, "OPERATION", "'"w"' is no operation; does it begin in column" v[1][2]"?", n))
        end
        if st[3] == "rpgle" & l~length > 80 then if l~substr(81)~strip \== "" & l~length > 100 then out~append(.array~of(at + 100, 1, "LONG", "the line is longer than 100 columns", n))
      end
    end
    at += l~length + 1
  end
  return out

/* the names a source defines */
::routine rpgNames public
  use strict arg columns, lang, text
  out = .set~new
  state = ""
  do l over text~makeArray("0a"x)
    st = lang~stateFor(l, state); state = st[1]
    select case st[2]
      when "SHEET" then do v over columns~values(st[3], l)
        n = v[1][1]; w = v[2]~strip
        s = l~substr(6, 1)~upper
        if (n == "NAME" | n == "FIELD" | n == "FILE") | (s == "C" & n == "RESULT") | (s == "C" & n == "F1" & wordpos(l~substr(26, 10)~strip~upper l~substr(28, 5)~strip~upper, "KLIST PLIST TAG BEGSR") > 0) then
          if w~pos(",") = 0 & w~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_#@$") = 0 & \w~left(1)~datatype("W") then out~put(w)
      end
      when "FREE" then do
        w = l~strip~word(1)~upper
        if wordpos(w, "DCL-S DCL-C DCL-DS DCL-F DCL-PROC DCL-PR DCL-SUBF DCL-PARM BEGSR") > 0 & w \== "" then do
          x = l~strip~word(2)~strip("T", ";"); if x \== "" & x \== "*N" then out~put(x)
        end
      end
      when "DDS" then if l~substr(17, 1) \== "K" & l~substr(19, 10)~strip \== "" then out~put(l~substr(19, 10)~strip)
      when "CL" then if l~strip~upper~word(1) == "DCL" then do; parse upper var l . "&" x " "; x = x~strip("T", ")"); if x \== "" then out~put("&" || x); end
      otherwise nop
    end
  end
  return out~allItems~sort

/* the comment that begins another program of the same source, as the engine has it */
::routine rpgMark public
  use strict arg u
  do m over .array~of("CRTCLPGM: clp", "CRTRPGPGM: rpg", "CRTBNDRPG: rpgle", "CRTPF: dds", "CRTDSPF: dds")
    p = u~pos(m~word(1))
    if p > 0 then if u~left(p - 1)~strip~verify("/* ") = 0 & u~pos("/*") > 0 then return m~word(2)
  end
  return ""
::routine rpgClRest                        -- does a CL comment stay open behind this line?
  use strict arg text, open
  i = 1
  do forever
    if open then do; p = text~pos("*/", i); if p = 0 then return .true; i = p + 2; open = .false; end
    else do; p = text~pos("/*", i); if p = 0 then return .false; i = p + 2; open = .true; end
  end

/* for .OodLanguages: an editor made one for a file of that kind */
::routine oodUseRpg public
  use strict arg editor
  return rpgUse(editor, "rpg")
::routine oodUseRpgle public
  use strict arg editor
  return rpgUse(editor, "rpgle")
::routine oodUseClp public
  use strict arg editor
  return rpgUse(editor, "clp")
::routine rpgUse
  use strict arg editor, dialect
  k = .RpgKit~new(.RpgColumns~new(filespec("location", .context~package~name)~strip("T", "/")), dialect)
  editor~lang = k~language
  return k
