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

/* RpgColumns.cls -- RPG by its columns, so that nobody counts them: which sheet
   a line is on, what stands in each of its fields, and a field put into a line
   on its side of its columns.  The sheets are data (rpg-columns.txt).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::class RpgSheet public
::attribute id get
::attribute title get
::attribute fields get                     -- .Array of .Array(name, from, to, align, words)
::method init
  expose id title fields
  use strict arg id, title
  fields = .array~new
::method field                             -- by name, or .nil
  expose fields
  use strict arg name
  do f over fields; if f[1] == name~upper then return f; end
  return .nil

::class RpgColumns public
::method module_version class
  return "0.1-dev8"
::method module_lastChanged class
  return "2026-12-27"
::method module_version
  return "0.1-dev8"
::method module_lastChanged
  return "2026-12-27"
::method init
  expose sheets words folder
  use strict arg folder
  sheets = .directory~new; words = .directory~new
  sh = .nil
  do l over rpgLines(folder"/rpg-columns.txt")
    if l~strip == "" | l~strip~left(2) == "--" then iterate
    if l~word(1) == "sheet" then do
      parse var l . dialect id title
      sh = .RpgSheet~new(id, title); sheets[(dialect"."id)~upper] = sh
      iterate
    end
    parse var l name from to align text
    sh~fields~append(.array~of(name, from + 0, to + 0, align, text~strip))
  end
  key = ""
  do l over rpgLines(folder"/rpg-words.txt")
    if l~strip == "" | l~strip~left(2) == "--" then iterate
    if l~word(1) == "words" then do; key = (l~word(2)"."l~word(3))~upper; words[key] = .array~new; iterate; end
    words[key]~appendAll(l~space~makeArray(" "))
  end
::method words                             -- the words of a kind: OP BIF KEYWORD FREE
  expose words
  use strict arg dialect, kind
  w = words[(dialect"."kind)~upper]
  if w == .nil then return .array~new
  return w
::method sheet
  expose sheets
  use strict arg dialect, id
  return sheets[(dialect"."id)~upper]

/* which sheet a line is on; .nil: a comment, a directive, an empty line, no RPG by columns */
::method sheetOf
  use strict arg dialect, line
  if dialect == "pli" then return .nil                                   -- (PL/I has no columns for fields)
  s = line~substr(6, 1)~upper
  if line~strip == "" | s == " " | wordpos(line~substr(7, 1), "* / +") > 0 then return .nil
  if dialect == "rpg" then do
    select case s
      when "I" then do
        if line~substr(19, 2)~upper == "DS" then return self~sheet("rpg", "ID")
        if line~substr(7, 14)~strip \== "" then return self~sheet("rpg", "IR")
        return self~sheet("rpg", "IF")
      end
      when "O" then do
        if line~substr(7, 16)~strip \== "" then return self~sheet("rpg", "OR")
        return self~sheet("rpg", "OF")
      end
      otherwise return self~sheet("rpg", s)
    end
  end
  select case s
    when "I" then do
      if line~substr(7, 14)~strip \== "" then return self~sheet("rpgle", "IR")
      return self~sheet("rpgle", "IF")
    end
    when "O" then do
      if line~substr(7, 14)~strip \== "" then return self~sheet("rpgle", "OR")
      return self~sheet("rpgle", "OF")
    end
    when "C" then do
      op = line~substr(26, 10)~strip~upper
      if op~pos("(") > 1 then op = op~left(op~pos("(") - 1)
      if op == "" & line~substr(7, 19)~strip == "" then return self~sheet("rpgle", "CX")        -- an expression carried on
      if wordpos(op, "EVAL EVALR EVAL-CORR IF ELSEIF DOW DOU WHEN FOR CALLP RETURN ON-ERROR SORTA DATA-INTO XML-INTO XML-SAX") > 0 & op \== "" then return self~sheet("rpgle", "CX")
      return self~sheet("rpgle", "C")
    end
    otherwise return self~sheet("rpgle", s)
  end
/* two readings of the same columns: AND and OR lines, and ADD or DEL where the spaces stand */
::method shown private
  use strict arg sheet, f, line
  if sheet~id \== "IR" & sheet~id \== "OR" then return .true
  a = sheet~field("ANDOR"); is = wordpos(line~substr(a[2], 3)~strip~upper, "AND OR") > 0
  if is then return wordpos(f[1], "FILE SEQ TYPE ADD SPACEB SPACEA") = 0 | f[2] > a[3]
  if f[1] == "ANDOR" then return .false
  d = sheet~field("ADD")
  if d \== .nil then do
    w = line~substr(d[2], 3)~strip~upper
    word = wordpos(w, "ADD DEL") > 0 | (w == "F" & line~substr(d[2], 1)~upper == "F")
    if f[1] == "ADD" then return word
    if f[1]~left(5) == "SPACE" & f[2] <= d[3] then return \word
  end
  return .true
::method values                            -- .Array of .Array(field, text) for the fields that are not blank
  use strict arg dialect, line
  out = .array~new
  sh = self~sheetOf(dialect, line)
  if sh == .nil then return out
  do f over sh~fields
    if \self~shown(sh, f, line) then iterate
    v = line~substr(f[2], f[3] - f[2] + 1)
    if v~strip == "" then iterate
    if f[4] \== "!" then v = v~strip; else v = v~strip("T")
    out~append(.array~of(f, v))
  end
  return out
/* positions that hold something and are in no field of the sheet: the classic slip */
::method outside
  use strict arg dialect, line
  out = .array~new
  sh = self~sheetOf(dialect, line)
  if sh == .nil then return out
  last = 80; if dialect == "rpg" then last = 74                          -- (75 to 80: the program's name)
  do i = 7 to min(line~length, last)
    if line~substr(i, 1) == " " then iterate
    in = .false
    do f over sh~fields
      if i >= f[2] & i <= f[3] then if self~shown(sh, f, line) then do; in = .true; leave; end
    end
    if \in then out~append(i)
  end
  return out
/* and what stands on the wrong side of its field: "12 " where numbers end at the right */
::method askew
  use strict arg dialect, line
  out = .array~new
  sh = self~sheetOf(dialect, line)
  if sh == .nil then return out
  do f over sh~fields
    if f[4] == "!" | f[2] = f[3] then iterate
    if \self~shown(sh, f, line) then iterate
    v = line~substr(f[2], f[3] - f[2] + 1)
    if v~strip == "" then iterate
    if f[4] == "R" & v~right(1) == " " & v~strip~datatype("W") then out~append(f)
    if f[4] == "L" & v~left(1) == " " then out~append(f)
  end
  return out
/* a value into a field; the line, or a refusal in words */
::method put
  use strict arg dialect, line, name, value
  sh = self~sheetOf(dialect, line)
  if sh == .nil then raise syntax 93.900 array("This line has no fields: it is a comment, a directive or free form.")
  f = sh~field(name)
  if f == .nil then do
    names = ""; do x over sh~fields; names = names x[1]; end
    raise syntax 93.900 array(sh~title "has no field" name~upper". It has:" names~strip)
  end
  w = f[3] - f[2] + 1
  if value~length > w then raise syntax 93.900 array(f[1] "has" w "columns, and '"value"' has" value~length)
  if f[4] == "R" & value~strip~datatype("W") then v = value~strip~right(w)
  else v = value~left(w)
  if f[4] == "L" then v = value~strip~left(w)
  return line~left(max(line~length, f[2] - 1))~overlay(v, f[2])~strip("T")
/* a new line on a sheet: "C OP=ADD F1=A" */
::method blank
  use strict arg dialect, kind
  s = kind~left(1)~upper
  if self~sheet(dialect, s) == .nil & self~sheet(dialect, s"F") == .nil then raise syntax 93.900 array("There is no" s "specification in" dialect".")
  return "     "s

/* what a person types: NAME=value NAME='a value with blanks' -> .Array of .Array(name, value) */
::method pairs class
  use strict arg text
  out = .array~new
  t = text~strip
  do while t \== ""
    e = t~pos("=")
    if e < 2 then raise syntax 93.900 array("'"t"' is no NAME=value.")
    n = t~left(e - 1)~strip~upper
    if n~words \= 1 then raise syntax 93.900 array("'"n"' is no name of a field.")
    t = t~substr(e + 1)
    q = t~left(1)
    if q == '"' then do                                                  -- in double quotes: whole, so RPG's own quotes stay
      p = t~pos('"', 2)
      if p = 0 then raise syntax 93.900 array("A double quote is not closed.")
      out~append(.array~of(n, t~substr(2, p - 2))); t = t~substr(p + 1)~strip
    end
    else if q == "'" then do                                             -- a literal of RPG: its quotes belong to it
      p = 2
      do forever
        p = t~pos("'", p)
        if p = 0 then raise syntax 93.900 array("A quote is not closed.")
        if t~substr(p + 1, 1) \== "'" then leave
        p += 2
      end
      out~append(.array~of(n, t~left(p))); t = t~substr(p + 1)~strip
    end
    else do
      parse var t v t
      out~append(.array~of(n, v)); t = t~strip
    end
  end
  return out

::routine rpgLines public
  use strict arg name
  s = .stream~new(name)
  if s~query("exists") == "" then raise syntax 93.900 array("There is no" name)
  a = s~arrayIn; s~close
  return a
