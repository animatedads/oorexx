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

/* OodCopybook.cls -- (v0.111) the fields of a record as a COBOL copybook describes them: where each lies
   in the record's bytes, what it holds, and a typed value as its bytes.
     c = .OodCopybook~new(text)             -- c~records: one for each level 01 (or 77); c~problems: what was not understood
     r = c~records[1]                       -- r~name, r~length, r~fields
     f = r~fields[3]                        -- f~name "CUST-NAME(2)", f~at (from 0), f~length, f~about "PIC X(20)", f~isGroup, f~depth
     f~read(bytes, set, little)             -- its value as text; set: an OodCharSet; little: binary numbers with the little end first
     f~write(typed, bytes, set, little)     -- the field's new bytes; .nil: it does not go in
   Lengths are those of IBM's compilers: COMP and COMP-5 take 2, 4 or 8 bytes.  A table that depends on a field is
   taken with its largest number.  Not done: SYNCHRONIZED's filling bytes, COPY in a copybook, level 66 (each is told in problems).
   Design: docs/HEX.md ("Records").  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::options digits 40

::class OodCopybook public
::constant module_version "0.1.0"
::constant module_lastChanged "2027-01-02"
::constant MOST 5000                      -- fields of one record, tables written out
::attribute records get
::attribute problems get
::method init
  expose records problems
  use strict arg text
  records = .array~new; problems = .array~new
  path = .array~new; root = .nil
  do s over copyStatements(text)
    parse var s line (.OodCopybook~TAB) s
    w = copyWords(s)
    if w~items = 0 then iterate
    level = w[1]
    if \level~dataType("W") then do
      if "COPY REPLACE"~wordPos(level~upper) > 0 then problems~append(line level)   -- (a program's other lines are no fields)
      root = .nil; path~empty; iterate
    end
    level += 0
    if level = 88 then iterate
    if level = 66 | level < 1 | (level > 49 & level \= 77) then do; problems~append(line s~left(min(60, s~length))); iterate; end
    n = .OodCopyItem~new(level, w, line, problems)
    if level = 77 then level = 1
    do while path~items > 0; if path~lastItem~level < level then leave; path~delete(path~items); end
    if path~items = 0 then do
      if level = 1 | records~items = 0 | root == .nil then do; records~append(n); root = n; end
      else records~append(n)
    end
    else path~lastItem~parts~append(n)
    path~append(n)
  end
  do i = 1 to records~items; records[i] = .OodCopyRecord~new(records[i], problems); end
::constant TAB "09"x

/* One description, as it is written. */
::class OodCopyItem
::attribute level get
::attribute name get
::attribute parts get
::attribute picture get
::attribute usage
::attribute times get
::attribute redefines get
::attribute sign                          -- "", TRAILING, LEADING; and SEPARATE
::attribute line get
::method init
  expose level name parts picture usage times redefines sign line
  use strict arg level, w, line, problems
  name = "FILLER"; parts = .array~new; picture = ""; usage = ""; times = 1; redefines = ""; sign = ""
  known = "PIC PICTURE USAGE OCCURS REDEFINES SIGN VALUE VALUES SYNC SYNCHRONIZED JUST JUSTIFIED BLANK EXTERNAL GLOBAL IS COMP COMP-1 COMP-2 COMP-3 COMP-4 COMP-5 COMPUTATIONAL COMPUTATIONAL-1 COMPUTATIONAL-2 COMPUTATIONAL-3 COMPUTATIONAL-4 COMPUTATIONAL-5 BINARY PACKED-DECIMAL DISPLAY NATIONAL INDEX POINTER LEADING TRAILING"
  i = 2
  if w~items >= 2 then if known~wordPos(w[2]~upper) = 0 then do; name = w[2]~upper; i = 3; end
  do while i <= w~items
    u = w[i]~upper; i += 1
    is = 0; if i <= w~items then if w[i]~upper == "IS" then is = 1
    select
      when u == "PIC" | u == "PICTURE" then do; i += is; if i <= w~items then picture = w[i]~upper; i += 1; end
      when u == "USAGE" then i += is
      when u == "REDEFINES" then do; if i <= w~items then redefines = w[i]~upper; i += 1; end
      when u == "OCCURS" then do
        if i <= w~items then if w[i]~dataType("W") then times = w[i] + 0
        i += 1
        if i < w~items then if w[i]~upper == "TO" then do; if w[i + 1]~dataType("W") then times = w[i + 1] + 0; i += 2; end
        do while i <= w~items             -- TIMES, DEPENDING ON x, ASCENDING KEY IS x y, INDEXED BY x y
          v = w[i]~upper
          if v == "TIMES" then i += 1
          else if "DEPENDING ASCENDING DESCENDING INDEXED"~wordPos(v) > 0 then do
            i += 1
            do while i <= w~items; v = w[i]~upper; if known~wordPos(v) > 0 & v \== "IS" then leave; if "ASCENDING DESCENDING INDEXED DEPENDING"~wordPos(v) > 0 then leave; i += 1; end
          end
          else leave
        end
      end
      when u == "VALUE" | u == "VALUES" then do
        i += is
        if i <= w~items then if w[i]~upper == "ALL" then i += 1
        i += 1
      end
      when u == "SIGN" then i += is
      when u == "LEADING" | u == "TRAILING" then do
        sign = u
        if i <= w~items then if w[i]~upper == "SEPARATE" then do; sign = u "SEPARATE"; i += 1; end
        if i <= w~items then if w[i]~upper == "CHARACTER" then i += 1
      end
      when u == "SYNC" | u == "SYNCHRONIZED" then problems~append(line name u)
      when "JUST JUSTIFIED RIGHT LEFT EXTERNAL GLOBAL IS"~wordPos(u) > 0 then nop
      when u == "BLANK" then i += 1 + (i <= w~items & w[min(i, w~items)]~upper == "WHEN")
      otherwise do
        v = copyUsage(u)
        if v == "" then problems~append(line name u)
        else usage = v
      end
    end
  end

/* A record: its items laid out. */
::class OodCopyRecord public
::attribute name get
::attribute length get
::attribute fields get
::method init
  expose name length fields problems full
  use strict arg item, problems
  name = item~name; fields = .array~new; full = .false
  self~sizes(item, "", "")
  length = item~usage["ALL"]
  self~layOut(item, 0, "", 0)
  if full then problems~append(item~line name "OCCURS")
::method sizes private                    -- of one occurrence, and of all; usage and sign come down from the group
  expose problems
  use strict arg item, usage, sign
  if item~usage \== "" then usage = item~usage
  if item~sign \== "" then sign = item~sign
  d = .directory~new; d["USAGE"] = usage; d["SIGN"] = sign; d["TYPE"] = .nil
  if item~parts~items = 0 then do
    d["TYPE"] = copyType(item~picture, usage, sign)
    if d["TYPE"]["BYTES"] = 0 then problems~append(item~line item~name item~picture)
    d["ONE"] = d["TYPE"]["BYTES"]
  end
  else do
    at = 0; most = 0; starts = .directory~new; where = .array~new
    do p over item~parts
      self~sizes(p, usage, sign)
      if p~redefines \== "" then if starts~hasIndex(p~redefines) then at = starts[p~redefines]
        else problems~append(p~line p~name "REDEFINES" p~redefines)
      where~append(at); starts[p~name] = at
      at += p~usage["ALL"]
      most = max(most, at)
      if p~redefines \== "" then at = most
    end
    d["ONE"] = most; d["WHERE"] = where
  end
  d["ALL"] = d["ONE"] * item~times
  item~usage = d
::method layOut private
  expose fields full
  use strict arg item, at, index, depth
  d = item~usage
  do k = 1 to item~times
    if fields~items >= .OodCopybook~MOST then do; full = .true; return; end
    i = index; if item~times > 1 then i = (index k)~strip
    label = item~name; if i \== "" then label = label"("i~changeStr(" ", ",")")"
    fields~append(.OodCopyField~new(label, at, d["ONE"], d["TYPE"], depth, item))
    do j = 1 to item~parts~items; self~layOut(item~parts[j], at + d["WHERE"][j], i, depth + 1); end
    at += d["ONE"]
  end
::method fieldAt                          -- the number of the smallest field that holds a byte (from 0); 0: none
  expose fields
  use strict arg at
  best = 0
  do i = 1 to fields~items
    f = fields[i]
    if f~isGroup | at < f~at | at >= f~at + f~length then iterate
    if best = 0 then best = i
    else if f~length < fields[best]~length then best = i
  end
  return best

::class OodCopyField public
::attribute name get
::attribute at get
::attribute length get
::attribute depth get
::attribute about get
::method init
  expose name at length type depth about
  use strict arg name, at, length, type, depth, item
  about = ""
  if type \== .nil then do
    if item~picture \== "" then about = "PIC" item~picture
    about = (about item~usage["USAGE"])~strip
  end
::method isGroup; expose type; return type == .nil
::method read
  expose length type
  use strict arg b, set, little = .false
  if type == .nil | b~length < length | length = 0 then return ""
  b = b~left(length)
  select case type["KIND"]
    when "X", "E" then return set~shown(b)~strip("T")
    when "N" then return .OodCharSet~of(5 - little)~shown(b)~strip("T")
    when "Z" then return self~scaled(copyZoned(b, set, type["SIGN"]))
    when "P" then do
      h = b~c2x; d = h~left(h~length - 1); s = h~right(1)
      if \d~dataType("W") | "ABCDEF"~pos(s) = 0 | d~pos(" ") > 0 then return copyHex(b)
      if s == "B" | s == "D" then d = "-"d
      return self~scaled(d)
    end
    when "B" then do
      if little then b = b~reverse
      if type["SIGN"] == "NONE" then return self~scaled(b~c2d)
      return self~scaled(b~c2d(length))
    end
    when "F" then do
      if set~isEbcdic then return oodHexFloat(b)
      if little then b = b~reverse
      return oodIeee(b)
    end
    otherwise do; if little then b = b~reverse; return b~c2d; end
  end
::method scaled private                   -- a whole number with its point put in
  expose type
  use strict arg n
  if \n~dataType("W") then return n       -- (no number: shown as it is)
  s = ""; if n < 0 then s = "-"
  n = abs(n)~string; k = type["SCALE"]
  if k < 0 & n \= 0 then return s || n || copies("0", -k)
  if k < 0 then return 0
  if k = 0 then return s || n
  n = n~right(max(n~length, k + 1), "0")
  return s || n~left(n~length - k)"."n~right(k)
::method write
  expose length type
  use strict arg typed, b, set, little = .false
  if type == .nil | b~length < length then return .nil
  b = b~left(length); kind = type["KIND"]
  if kind == "X" | kind == "E" then do
    t = set~bytesOf(typed); if t == .nil then return .nil
    if t~length > length then return .nil
    return t || set~bytesOf(" ")~copies(length)~left(length - t~length)
  end
  if kind == "N" then do
    c = .OodCharSet~of(5 - little); t = c~bytesOf(typed); if t == .nil then return .nil
    if t~length > length then return .nil
    return t || c~bytesOf(" ")~copies(length)~left(length - t~length)
  end
  typed = typed~strip
  if kind == "F" then do
    if set~isEbcdic then return oodHexFloatBytes(typed, length)
    r = oodIeeeBytes(typed, length)
    if r \== .nil & little then return r~reverse
    return r
  end
  if \typed~dataType("N") then return .nil
  n = typed * 10 ** type["SCALE"]
  if \n~dataType("W") then return .nil    -- (more places than the field has)
  n = n~format(, 0)~strip
  if n < 0 & type["SIGN"] == "NONE" then return .nil
  d = abs(n)~string
  select case kind
    when "B", "I" then do
      bits = length * 8 - (type["SIGN"] \== "NONE" & kind == "B")
      if abs(n) >= 2 ** bits then return .nil
      r = n~d2c(length); if little then r = r~reverse
      return r
    end
    when "P" then do
      if d~length > type["DIGITS"] then return .nil
      s = "C"; if type["SIGN"] == "NONE" then s = "F"
      if n < 0 then s = "D"
      return (d~right(length * 2 - 1, "0") || s)~x2c
    end
    otherwise do
      if d~length > type["DIGITS"] then return .nil
      return copyZonedBytes(d~right(type["DIGITS"], "0"), n < 0, b, set, type["SIGN"])
    end
  end

/* Text into statements: "line" TAB "01 NAME PIC X(8)".  Columns 1 to 6 and from 73 on do not
   count when the text is in COBOL's old form. */
::routine copyStatements
  use strict arg text
  lines = text~changeStr("0d"x, "")~translate(" ", "09"x)~makeArray("0a"x)
  old = .false; free = .false
  do l over lines
    if l~strip == "" then iterate
    if l~left(7)~strip == "" then iterate
    if l~left(6)~strip == "" | l~left(6)~dataType("W") then do; if l~length >= 7 then if " *-/Dd"~pos(l~subchar(7)) > 0 then old = .true; end
    else free = .true
  end
  out = .array~new; now = ""; first = 0; quote = ""
  do i = 1 to lines~items
    l = lines[i]
    if old & \free then do; if l~length < 8 then iterate; if "*/"~pos(l~subchar(7)) > 0 then iterate; l = l~substr(8, min(65, l~length - 7)); end
    else if l~strip~left(1) == "*" then iterate
    k = 1
    do while k <= l~length
      c = l~subchar(k)
      if quote \== "" then do; now ||= c; if c == quote then quote = ""; k += 1; iterate; end
      if c == "*" then if l~substr(k, min(2, l~length - k + 1)) == "*>" then leave
      if c == "'" | c == '"' then do; quote = c; now ||= c; k += 1; iterate; end
      if c == "." then do
        if k = l~length then e = " "
        else e = l~subchar(k + 1)
        if e == " " then do
          if now~strip \== "" then out~append(first || "09"x || now~strip)
          now = ""; first = 0; k += 1; iterate
        end
      end
      if c \== " " & first = 0 then first = i
      now ||= c; k += 1
    end
    if quote == "" then now ||= " "
    quote = ""
  end
  if now~strip \== "" then out~append(first || "09"x || now~strip)
  return out
::routine copyWords                       -- words; what stands in quotes is one; commas and semicolons before a blank part them
  use strict arg s
  out = .array~new; w = ""; quote = ""
  do i = 1 to s~length
    c = s~subchar(i)
    if quote \== "" then do; w ||= c; if c == quote then quote = ""; iterate; end
    if c == "'" | c == '"' then do; quote = c; w ||= c; iterate; end
    if (c == "," | c == ";") & (i = s~length | s~substr(min(i + 1, s~length), 1) == " ") then c = " "
    if c == " " then do; if w \== "" then out~append(w); w = ""; iterate; end
    w ||= c
  end
  if w \== "" then out~append(w)
  return out
::routine copyUsage
  use strict arg u
  u = u~changeStr("COMPUTATIONAL", "COMP")
  select case u
    when "COMP", "COMP-4", "BINARY" then return "COMP"
    when "COMP-5", "COMP-1", "COMP-2", "COMP-3", "DISPLAY", "NATIONAL", "INDEX", "POINTER" then return u
    when "PACKED-DECIMAL" then return "COMP-3"
    otherwise return ""
  end
::routine copyType                        -- what a picture and a usage make: KIND, BYTES, DIGITS, SCALE, SIGN
  use strict arg picture, usage, sign
  t = .directory~new; t["DIGITS"] = 0; t["SCALE"] = 0; t["SIGN"] = "NONE"; t["BYTES"] = 0; t["KIND"] = "X"
  select case usage
    when "COMP-1" then do; t["KIND"] = "F"; t["BYTES"] = 4; return t; end
    when "COMP-2" then do; t["KIND"] = "F"; t["BYTES"] = 8; return t; end
    when "INDEX", "POINTER" then do; t["KIND"] = "I"; t["BYTES"] = 4; return t; end
    otherwise nop
  end
  p = ""; rest = picture                  -- X(3) written out as XXX
  do while rest \== ""
    parse var rest a "(" n ")" more
    if rest~pos("(") = 0 then do; p ||= rest; leave; end
    if a == "" | \n~dataType("W") then return t
    p ||= a || a~right(1)~copies(n - 1); rest = more
  end
  if p == "" then return t
  if p~verify("9SVP") = 0 then do
    t["DIGITS"] = p~countStr("9"); before = p
    if p~pos("V") > 0 then do; t["SCALE"] = p~substr(p~pos("V") + 1)~countStr("9") + p~substr(p~pos("V") + 1)~countStr("P"); end
    else if p~right(1) == "P" then t["SCALE"] = -p~countStr("P")
    else if p~strip("L", "S")~left(1) == "P" then t["SCALE"] = p~countStr("P") + t["DIGITS"]
    if p~pos("S") > 0 then do; t["SIGN"] = "TRAILING"; if sign \== "" then t["SIGN"] = sign; end
    d = t["DIGITS"]
    select case usage
      when "COMP", "COMP-5" then do; t["KIND"] = "B"; t["BYTES"] = 2; if d > 4 then t["BYTES"] = 4; if d > 9 then t["BYTES"] = 8; if d > 18 then t["BYTES"] = 0; end
      when "COMP-3" then do; t["KIND"] = "P"; t["BYTES"] = d % 2 + 1; end
      otherwise do; t["KIND"] = "Z"; t["BYTES"] = d + (t["SIGN"]~pos("SEPARATE") > 0); end
    end
    return t
  end
  if p~verify("NG") = 0 then do; t["KIND"] = "N"; t["BYTES"] = p~length * 2; return t; end
  if p~verify("AX9") > 0 then t["KIND"] = "E"
  t["BYTES"] = p~length - p~countStr("V") - p~countStr("P") - p~countStr("S")
  return t
::routine copyHex                         -- bytes that are no such value
  use strict arg b
  return "'" || b~c2x || "'x"
/* Digits as characters, the sign over the last or the first one: in EBCDIC C and F plus, D and B minus; in ASCII what
   IBM's characters become ({ A ... I plus, } J ... R minus), or p to y for minus, as GnuCOBOL and Micro Focus have it. */
::routine copyZoned
  use strict arg b, set, sign
  minus = .false; n = b~length
  if sign~pos("SEPARATE") > 0 then do
    k = n; if sign~word(1) == "LEADING" then k = 1
    s = set~shown(b~substr(k, 1)); if s \== "+" & s \== "-" then return copyHex(b)
    minus = (s == "-"); d = b~delStr(k, 1); k = 0
  end
  else do; d = b; k = n; if sign == "LEADING" then k = 1; end
  out = ""
  do i = 1 to d~length
    c = d~subchar(i)
    if set~isEbcdic then do
      h = c~c2x; z = h~left(1); v = h~right(1)
      if \v~dataType("W") then return copyHex(b)
      if z \== "F" then do; if i \= k | "ABCDE"~pos(z) = 0 then return copyHex(b); minus = ("BD"~pos(z) > 0); end
    end
    else do
      v = c
      if \c~dataType("W") then do
        if i \= k then return copyHex(b)
        v = "{ABCDEFGHI"~pos(c) - 1
        if v < 0 then do; minus = .true; v = "}JKLMNOPQR"~pos(c) - 1; if v < 0 then v = "pqrstuvwxy"~pos(c) - 1; end
        if v < 0 then return copyHex(b)
      end
    end
    out ||= v
  end
  if minus then return "-"out
  return out
::routine copyZonedBytes
  use strict arg d, minus, b, set, sign
  lead = (sign~word(1) == "LEADING")
  if sign~pos("SEPARATE") > 0 then do
    s = "+"; if minus then s = "-"
    if lead then return set~bytesOf(s || d)
    return set~bytesOf(d || s)
  end
  r = set~bytesOf(d)
  if sign == "NONE" then return r
  k = d~length; if lead then k = 1
  v = d~subchar(k); old = b~subchar(k)
  if set~isEbcdic then do
    z = "C"; if minus then z = "D"
    else if old~c2x~left(1) == "F" then z = "F"   -- (a plus that is written F stays F)
    return r~overlay((z || v)~x2c, k)
  end
  ibm = ("{ABCDEFGHI}JKLMNOPQR"~pos(old) > 0)
  if minus then do; if ibm then c = "}JKLMNOPQR"~subchar(v + 1); else c = "pqrstuvwxy"~subchar(v + 1); end
  else do; c = v; if ibm then c = "{ABCDEFGHI"~subchar(v + 1); end
  return r~overlay(c, k)

::requires "OodBytes.cls"
