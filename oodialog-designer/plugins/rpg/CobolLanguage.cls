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

/* CobolLanguage.cls -- COBOL in the designer's editor, two of them:
     cbl    COBOL/400, for AlchemyOS4 (its compiler: IbmCobol.cls of oorexx_asm_machine)
     cob    ANS COBOL as IBM's compiler IKFCBL00 has it, for AlchemyOS3xx
   Colours, completion, and the slips of columns: 1-6 a number, 7 the indicator, 8-11 area A, 12-72 area B, 73-80 not read.
   The words are in rpg-words.txt.  What a program means is the compiler's to say.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "OodEditLang.cls"
::requires "OodEditAssist.cls"
::requires "OodEditGuard.cls"
::requires "RpgColumns.cls"

::class CobolKit public
::attribute dialect get
::attribute columns get
::attribute language get
::attribute provider get
::attribute guard get
::method init
  expose dialect columns language provider guard
  use strict arg columns, dialect
  language = .CobolLanguage~new(columns, dialect)
  provider = .CobolCompletion~new(self)
  guard = .CobolGuard~new(self)
::method slips
  use strict arg text
  return cobolSlips(self, text)

::class CobolLanguage public subclass OodLanguage
::attribute dialect get
::method init
  expose columns dialect known absent
  use strict arg columns, dialect
  known = .set~new; do w over columns~words(dialect, "WORD"); known~put(w); end
  absent = .set~new; do w over columns~words(dialect, "ABSENT"); absent~put(w); end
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
::method isAbsent                          -- a word of later COBOL that this compiler does not have
  expose absent
  use strict arg w
  return absent~hasItem(w)
::method wordChars
  return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-"
::method indentAfter
  use strict arg lineText
  if lineText~length > 7 & lineText~left(6)~strip == "" then do
    n = lineText~verify(" ")
    if n >= 12 then return " "~copies(n - 1)
    if n >= 8 then return " "~copies(11)
  end
  return self~indentAfter:super(lineText)
::method stateFor                          -- the state behind a line (always ""), and what it is: MARK COMMENT DIRECTIVE LINE
  use strict arg text, stateIn
  c = text~substr(7, 1)
  if text~left(2) == "/*" then return .array~of("", "MARK", self~dialect)
  if c == "*" | c == "/" then return .array~of("", "COMMENT", self~dialect)
  return .array~of("", "LINE", self~dialect)
::method tokens
  use strict arg text, stateIn = ""
  runs = .array~new; n = text~length
  if n = 0 then return .array~of(runs, "")
  what = self~stateFor(text, stateIn)[2]
  if what == "MARK" then do; runs~append(.array~of(1, n, "directive")); return .array~of(runs, ""); end
  if text~left(6)~strip \== "" then runs~append(.array~of(1, min(6, n), "gutter"))
  if what == "COMMENT" then runs~append(.array~of(7, min(n, 72) - 6, "comment"))
  else do
    if n >= 7 & text~substr(7, 1) \== " " then runs~append(.array~of(7, 1, "directive"))
    do t over cobolTokens(text)
      select case t[1]
        when "S" then runs~append(.array~of(t[2], t[3], "string"))
        when "N" then runs~append(.array~of(t[2], t[3], "number"))
        when "O" then runs~append(.array~of(t[2], t[3], "operator"))
        when "W" then if self~isWord(text~substr(t[2], t[3])~upper) then runs~append(.array~of(t[2], t[3], "keyword"))
        otherwise nop
      end
    end
  end
  if n > 72 then runs~append(.array~of(73, n - 72, "gutter"))
  return .array~of(runs, "")

/* a line's columns 8 to 72 as .Array of .Array(kind, column, length): S a literal, X one without its end, N a number, W a word, O a sign */
::routine cobolTokens public
  use strict arg text
  out = .array~new; e = min(72, text~length); i = 8
  letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-"
  do while i <= e
    c = text~substr(i, 1)~upper
    select
      when c == '"' | c == "'" then do
        z = i + 1
        do forever                                                -- a doubled quote stands for one
          z = text~pos(c, z); if z = 0 | z > e then leave
          if z < e & text~substr(z + 1, 1) == c then do; z += 2; iterate; end
          leave
        end
        if z = 0 | z > e then do; out~append(.array~of("X", i, e - i + 1)); return out; end
        out~append(.array~of("S", i, z - i + 1)); i = z + 1
      end
      when letters~pos(c) > 0 then do
        z = text~upper~verify(letters, "N", i); if z = 0 | z > e then z = e + 1
        w = text~substr(i, z - i)
        if w~verify("0123456789") = 0 then do
          if z < e & text~substr(z, 1) == "." then if text~substr(z + 1, 1)~datatype("W") then do; z = text~verify("0123456789", "N", z + 1); if z = 0 | z > e then z = e + 1; end
          out~append(.array~of("N", i, z - i))
        end
        else out~append(.array~of("W", i, z - i))
        i = z
      end
      when c \== " " then do; out~append(.array~of("O", i, 1)); i += 1; end
      otherwise i += 1
    end
  end
  return out

::class CobolCompletion public subclass OodAssistProvider
::method init
  expose kit
  use strict arg kit
::method id
  return "cobol"
::method minPrefix
  return 2
::method propose
  expose kit
  use strict arg request
  out = .array~new
  p = request~prefix~upper; if p == "" then return out
  text = request~text
  lineAt = 1; if request~prefixStart > 1 then lineAt = text~lastPos("0a"x, request~prefixStart - 1) + 1
  before = text~substr(lineAt, request~prefixStart - lineAt)
  if before~length < 7 | before~length > 71 then return out                            -- (the number, the indicator, what is not read)
  if kit~language~stateFor(before, "")[2] \== "LINE" then return out
  t = cobolTokens(before); if t~items > 0 then if t~lastItem[1] == "X" then return out  -- (in a literal)
  seen = .set~new; lower = request~prefix == request~prefix~lower
  do li over .array~of(.array~of("VARIABLE", cobolNames(text), "name"), .array~of("KEYWORD", kit~columns~words(kit~dialect, "WORD"), "word"))
    do w over li[2]
      if w~length <= p~length | w~left(p~length) \== p | seen~hasItem(w) then iterate
      seen~put(w)
      t = w; if lower then t = w~lower
      out~append(.OodProposal~new(t, request~prefixStart, request~caret, t, "cobol", li[1], li[3]))
    end
  end
  return out

::class CobolGuard public subclass OodGuard
::method init
  expose kit
  use strict arg kit
::method id
  return "cobol"
::method stages
  return "TYPE"
::method check
  expose kit
  use strict arg text, stage, ctx, buffer = .nil
  out = .array~new
  do s over cobolSlips(kit, text); out~append(.OodFinding~new(s[1], s[2], "WARN", s[3], s[4], "", "cobol")); end
  return out

/* what can be seen without a compiler: .Array of .Array(place in the text, length, code, words, line) */
::routine cobolSlips public
  use strict arg kit, text
  out = .array~new; at = 1; n = 0; lang = kit~language; open = .false
  do l over text~makeArray("0a"x)
    n += 1; start = at; at += l~length + 1
    if l~strip == "" then iterate
    if l~pos("09"x) > 0 then do; out~append(.array~of(start + l~pos("09"x) - 1, 1, "TAB", "a TAB: COBOL goes by columns, and on the host a TAB is one character", n)); iterate; end
    what = lang~stateFor(l, "")[2]
    if what == "MARK" then iterate
    c = l~substr(7, 1)
    if what \== "COMMENT" & "- Dd"~pos(c) = 0 then do
      out~append(.array~of(start + 6, 1, "INDICATOR", "'"c"' in column 7 is no indicator (blank, *, /, - or D): the text begins in column 8", n)); iterate
    end
    if l~length > 80 then out~append(.array~of(start + 80, l~length - 80, "CARD", "longer than a card of 80", n))
    if l~length > 72 then if l~substr(73, 8)~strip \== "" & l~substr(72, 2)~pos(" ") = 0 then
      out~append(.array~of(start + 72, min(l~length, 80) - 72, "NOT_READ", "columns 73 to 80 are not read: a word or literal is cut at column 72", n))
    if what == "COMMENT" then iterate
    ts = cobolTokens(l)
    do t over ts
      w = l~substr(t[2], t[3])~upper
      if t[1] == "X" then out~append(.array~of(start + t[2] - 1, t[3], "LITERAL", "this literal has no end in this line", n))
      else if t[1] == "W" then if lang~isAbsent(w) then out~append(.array~of(start + t[2] - 1, t[3], "LATER", w "is of a later COBOL; this compiler does not have it", n))
    end
    if ts~items = 0 then iterate
    t = ts[1]; w = l~substr(t[2], t[3])~upper; w2 = ""; if ts~items > 1 then w2 = l~substr(ts[2][2], ts[2][3])~upper
    if t[2] > 11 then if wordpos(w, "FD SD") > 0 | wordpos(w2, "DIVISION SECTION") > 0 | w == "PROGRAM-ID" | (t[1] == "N" & wordpos(w, "01 77") > 0 & w2 \== "") then
      out~append(.array~of(start + t[2] - 1, t[3], "AREA_A", w "must begin in columns 8 to 11", n))
    if t[2] < 12 & t[1] == "W" then if wordpos(w, "MOVE ADD SUBTRACT MULTIPLY DIVIDE COMPUTE IF ELSE PERFORM GO DISPLAY ACCEPT OPEN CLOSE READ WRITE REWRITE CALL STOP") > 0 then
      out~append(.array~of(start + t[2] - 1, t[3], "AREA_B", w "is a statement: it begins in column 12 or behind it", n))
  end
  return out

/* the names a source defines: data, files, paragraphs */
::routine cobolNames public
  use strict arg text
  seen = .set~new
  do l over text~upper~makeArray("0a"x)
    if l~length < 8 | l~substr(7, 1) \== " " then iterate
    ts = cobolTokens(l); if ts~items = 0 then iterate
    w = l~substr(ts[1][2], ts[1][3]); w2 = ""; if ts~items > 1 then w2 = l~substr(ts[2][2], ts[2][3])
    if ts[1][1] == "N" & ts~items > 1 then do; if ts[2][1] == "W" & w2 \== "FILLER" then seen~put(w2); end
    else if wordpos(w, "FD SELECT") > 0 then do; if w2 \== "" then seen~put(w2); end
    else if ts[1][1] == "W" & ts[1][2] < 12 & w2 == "." & ts~items = 2 then seen~put(w)
  end
  return seen~makeArray~sort

/* for .OodLanguages: an editor made one for a file of that kind */
::routine oodUseCbl public
  use strict arg editor
  return cobolUse(editor, "cbl")
::routine oodUseCob public
  use strict arg editor
  return cobolUse(editor, "cob")
::routine cobolUse
  use strict arg editor, dialect
  k = .CobolKit~new(.RpgColumns~new(filespec("location", .context~package~name)~strip("T", "/")), dialect)
  editor~lang = k~language
  return k
