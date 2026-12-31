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

/* Dspf5250Target.cls -- the AS/400: a display file's DDS and the 5250 screen.
   The columns are IBM's (DDS for display files, positions 1 through 80):
     6 A   7 comment   7-16 condition   17 R   19-28 name   29 reference
     30-34 length   35 keyboard shift   36-37 decimals   38 usage
     39-41 line   42-44 position   45-80 keywords
   What is not modelled is refused by name and line, never guessed.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "ScreenTarget.cls"

::class Dspf5250Target public subclass ScreenTarget
::method id
  return "as400"
::method title
  return "AS/400 display file (DDS, 5250)"
::method sizes
  return "24x80 27x132"

/* ---- reading ---------------------------------------------------------------- */
::method read
  use strict arg name, lines
  file = .ScreenFile~new(name)
  comments = .array~new
  rec = .nil; fld = .nil
  pending = ""; pendCond = ""; joinAt = ""      -- a keyword entry carried on from the line before
  prevEnd = 0; prevRow = 0
  n = 0
  do l over lines
    n += 1
    l = l~strip("T")
    if l~strip == "" then iterate
    if l~length > 80 then call dspfRefuse n, "it has" l~length "characters; a DDS line has 80"
    if l~pos("09"x) > 0 then call dspfRefuse n, "it holds a TAB; DDS goes by columns"
    if l~substr(7, 1) == "*" then do; comments~append(l); iterate; end
    if l~substr(6, 1)~upper \== "A" & l~substr(6, 1) \== " " then call dspfRefuse n, "position 6 is '"l~substr(6, 1)"'; DDS has A there"
    cond = l~substr(7, 10); type = l~substr(17, 1)~upper; nm = l~substr(19, 10)~strip~upper
    kw = l~substr(45, 36)~strip("T")
    if l~substr(18, 1) \== " " then call dspfRefuse n, "position 18 is reserved"
    if joinAt \== "" then do
      if l~substr(7, 38)~strip \== "" then call dspfRefuse n, "a keyword is carried on from the line before, so positions 7 to 44 are blank"
      if joinAt == "+" then kw = kw~strip("L")
      pending = pending || kw
    end
    else do
      if cond~strip \== "", cond~pos("*") > 0 then call dspfRefuse n, "a display size condition name ("cond~strip") is not modelled"
      if "AO"~pos(cond~left(1)) > 0 & cond~left(1) \== " " then call dspfRefuse n, "a condition of several lines (A or O in position 7) is not modelled"
      if type == "H" then call dspfRefuse n, "a help specification (H in position 17) is not modelled"
      if type \== " " & type \== "R" then call dspfRefuse n, "position 17 is '"type"'; it is R or blank"
      isField = .false
      if type == "R" then do
        if nm == "" then call dspfRefuse n, "the record format has no name"
        if file~record(nm) \== .nil then call dspfRefuse n, "there are two record formats" nm
        rec = .ScreenRecord~new(nm); rec~comments = comments; comments = .array~new
        file~records~append(rec); fld = .nil; prevEnd = 0; prevRow = 0
      end
      else if nm \== "" | l~substr(29, 16)~strip \== "" then isField = .true
      if isField then do
        if rec == .nil then call dspfRefuse n, "a field stands before the first record format"
        fld = self~readField(n, l, nm, cond, prevRow, prevEnd)
        if nm \== "", rec~field(nm) \== .nil then call dspfRefuse n, "there are two fields" nm "in" rec~name
        fld~comments = comments; comments = .array~new
        rec~fields~append(fld)
        cond = ""
      end
      pending = kw~strip("L"); pendCond = cond~strip("T")
    end
    joinAt = ""
    if pending \== "" then do
      last = pending~right(1)
      if last == "+" | last == "-" then do; joinAt = last; pending = pending~left(pending~length - 1); end
    end
    if joinAt == "", pending \== "" then do
      do t over dspfTokens(n, pending)
        select
          when t~left(1) == "'" then do
            if fld == .nil then call dspfRefuse n, "text without a field"
            if \fld~isConstant then call dspfRefuse n, "text in quotes on the named field" fld~name "is not modelled"
            fld~text = t~substr(2, t~length - 2)~changeStr("''", "'")
          end
          when rec == .nil then do
            if t~upper~abbrev("DSPSIZ(") then call dspfSize file, n, t
            file~entries~append(.ScreenEntry~new(t, pendCond))
          end
          when fld == .nil then rec~entries~append(.ScreenEntry~new(t, pendCond))
          otherwise fld~entries~append(.ScreenEntry~new(t, pendCond))
        end
      end
      pending = ""
    end
    if fld \== .nil, joinAt == "" then if fld~row > 0 then do
      prevRow = fld~row
      prevEnd = fld~column + max(1, self~cells(fld)) - 1
    end
  end
  if joinAt \== "" then call dspfRefuse n, "the last line is carried on and nothing follows"
  file~trailer = comments
  if file~records~items = 0 then call dspfRefuse n, "there is no record format (R in position 17)"
  return file

::method readField private
  use strict arg n, l, nm, cond, prevRow, prevEnd
  f = .ScreenField~new(nm)
  f~condition = cond~strip("T")
  len = l~substr(30, 5)~strip; f~shift = l~substr(35, 1)~upper~strip; dec = l~substr(36, 2)~strip
  use = l~substr(38, 1)~upper; row = l~substr(39, 3)~strip; col = l~substr(42, 3)~strip
  f~reference = l~substr(29, 1)~upper == "R"
  do w over .array~of(.array~of(30, 5, "the length"), .array~of(36, 2, "the decimal positions"), .array~of(39, 3, "the line"), .array~of(42, 3, "the position"))
    v = l~substr(w[1], w[2])
    if v~strip == "" | v~strip~left(1) == "+" then iterate
    if v~right(1) == " " then call dspfRefuse n, w[3] "'"v~strip"' does not end in position" w[1] + w[2] - 1 || "; it is put to the right"
  end
  if l~substr(29, 1) \== " " & \f~reference then call dspfRefuse n, "position 29 is R or blank"
  if nm == "" then do
    if l~substr(17, 22)~strip \== "" then call dspfRefuse n, "a constant has nothing in positions 17 to 38"
  end
  else do
    if use == " " then use = "O"
    if "OIBHMP"~pos(use) = 0 then call dspfRefuse n, "the usage '"use"' of" nm "is none of O I B H M P"
    f~usage = use
    if len == "" then do
      if \f~reference & use \== "M" then f~reference = .true         -- (its length is somewhere else: said in problems)
      len = 0
    end
    if \len~dataType("W") then call dspfRefuse n, "the length of" nm "is '"len"'"
    if len < 0 | len~pos("+") > 0 then call dspfRefuse n, "a length relative to another file's ("len") is not modelled"
    if dec \== "" & \dec~dataType("W") then call dspfRefuse n, "the decimal positions of" nm "are '"dec"'"
    f~digits = len + 0
    if dec \== "" then f~decimals = dec + 0
    if wordpos(f~shift, "F L T Z J E O G") > 0 & f~shift \== "" then call dspfRefuse n, "the type" f~shift "of" nm "(floating point, date, time or double-byte) is not modelled"
  end
  if use == "H" | use == "P" | use == "M" then do
    if row col \== " " then if (row || col) \== "" then call dspfRefuse n, nm "has usage" use "and so no place on the screen"
    return f
  end
  if row == "" & col~left(1) \== "+" then call dspfRefuse n, f~label "has no line"
  if col~left(1) == "+" then do
    if prevRow = 0 then call dspfRefuse n, "a place relative to the field before, and there is none"
    gap = col~substr(2)
    if \gap~dataType("W") then call dspfRefuse n, "the position is '"col"'"
    if gap < 1 then call dspfRefuse n, "+0 is no position"
    if row \== "" then if row \= prevRow then call dspfRefuse n, "a relative position is on the line of the field before"
    f~row = prevRow; f~column = prevEnd + gap + 1
    return f
  end
  if \row~dataType("W") | \col~dataType("W") then call dspfRefuse n, "the place of" f~label "is '"row"','"col"'"
  f~row = row + 0; f~column = col + 0
  return f

/* ---- writing ---------------------------------------------------------------- */
::method write
  use strict arg file
  bad = ""
  do p over self~problems(file)
    if p~severity == "ERROR" then bad = bad || "0a"x || p~string
  end
  if bad \== "" then raise syntax 93.900 array("Not written:" bad~substr(2))
  return self~render(file)
::method render                            -- the lines, checked or not
  use strict arg file
  out = .array~new
  do e over file~entries; call dspfEntry out, "", e~condition, e~text; end
  do r over file~records
    out~appendAll(r~comments)
    call dspfEntry out, "R" r~name, "", ""
    do e over r~entries; call dspfEntry out, "", e~condition, e~text; end
    do f over r~fields
      out~appendAll(f~comments)
      place = "      "
      if f~row > 0 then place = f~row~right(3) || f~column~right(3)
      if f~isConstant then do
        call dspfEntry out, copies(" ", 22) || place, f~condition, dspfText(f)
      end
      else do
        ref = " "; if f~reference then ref = "R"
        len = "     "; if f~digits > 0 then len = f~digits~right(5)
        call dspfEntry out, "  " || f~name~left(10) || ref || len || f~shift~left(1) || f~decimals~right(2) || f~usage || place, f~condition, ""
      end
      do e over f~entries; call dspfEntry out, "", e~condition, e~text; end
    end
  end
  out~appendAll(file~trailer)
  return out

/* ---- the screen --------------------------------------------------------------- */
::method isNumeric
  use strict arg f
  return f~decimals \== ""
::method shiftOf                           -- position 35, or its default
  use strict arg f
  if f~shift \== "" then return f~shift
  if f~decimals == "" then return "A"
  if f~entry("EDTCDE") \== .nil | f~entry("EDTWRD") \== .nil then return "Y"
  return "S"
::method cells
  use strict arg f
  if f~isConstant then do
    if f~text \== "" then return f~text~length
    if f~entry("DATE") \== .nil then do                                  -- (*YY: a year of four digits; edit code Y: its slashes)
      d = 6; if f~hasWord("DATE", "*YY") then d = 8
      if f~valueOf("EDTCDE")~upper == "Y" then d += 2
      return d
    end
    if f~entry("TIME") \== .nil then return 8
    if f~entry("SYSNAME") \== .nil then return 8
    if f~entry("USER") \== .nil then return 10
    return 0
  end
  if f~row = 0 | f~digits = 0 then return 0
  if f~decimals == "" then return f~digits
  code = f~valueOf("EDTCDE")~word(1)~upper
  if code \== "" then return self~editedCells(f, code)
  if f~entry("EDTWRD") \== .nil then return dspfQuoted(f~valueOf("EDTWRD"))~length
  sh = self~shiftOf(f)
  if f~inputCapable then do
    if sh == "S" then return f~digits + 1
    if (sh == "N" | sh == "Y") & f~decimals > 0 then return f~digits + 1
  end
  return f~digits
::method editedCells private               -- IBM's edit codes: the digits, the point, the commas, the sign
  use strict arg f, code
  n = f~digits; whole = f~digits - f~decimals
  if code == "X" | code == "Z" then return n
  if code == "Y" then return n + dspfSlashes(n)
  if code == "W" then return n + dspfSlashesW(n)
  if f~decimals > 0 then n += 1
  if "12ABJKNO"~pos(code) > 0 & whole > 3 then n += (whole - 1) % 3
  if "ABCD"~pos(code) > 0 then n += 2
  if "JKLMNOPQ"~pos(code) > 0 then n += 1
  if f~valueOf("EDTCDE")~words > 1 then if f~valueOf("EDTCDE")~word(2) \== "*" then n += 1
  return n

::method problems
  use strict arg file
  out = .array~new
  names = .set~new
  call dspfName out, file~name, "display file"
  do r over file~records
    call dspfName out, r~name, "record format"
    placed = .array~new
    do f over r~fields
      if \f~isConstant then call dspfName out, f~name, "field"
      if f~reference then out~append(.ScreenProblem~new("NOTE", f~label, "its length comes from another file (REF, REFFLD), so its cells are not checked"))
      if f~row = 0 then iterate
      w = self~cells(f)
      call dspfField out, self, f
      if w = 0 then do
        if f~isConstant then out~append(.ScreenProblem~new("NOTE", r~name, "the constant at line" f~row "position" f~column "has no text this knows the length of"))
        iterate
      end
      first = (f~row - 1) * file~columns + f~column
      if f~row > file~rows | f~column > file~columns then
        out~append(.ScreenProblem~new("ERROR", f~label, "line" f~row "position" f~column "is off a screen of" file~rows "by" file~columns))
      else if first = 1 then
        out~append(.ScreenProblem~new("ERROR", f~label, "it begins at line 1 position 1, where its beginning attribute character has no place; move it one to the right"))
      else if first + w - 1 > file~rows * file~columns then
        out~append(.ScreenProblem~new("ERROR", f~label, "it runs off the end of the screen"))
      else if f~column + w - 1 > file~columns & f~isConstant then
        out~append(.ScreenProblem~new("NOTE", f~label, "it wraps to the next line"))
      placed~append(.array~of(first, first + w - 1, f))
    end
    do i = 1 to placed~items
      do j = i + 1 to placed~items
        a = placed[i]; b = placed[j]
        if a[1] > b[1] then do; t = a; a = b; b = t; end
        if b[1] > a[2] + 1 then iterate
        -- conditioned fields may share cells: one of them shows at a time
        if a[3]~condition \== "" | b[3]~condition \== "" then sev = "NOTE"
        else sev = "ERROR"
        what = "it leaves no space after" a[3]~label", where its beginning attribute character stands"
        if b[1] <= a[2] then what = "it overlaps" a[3]~label
        out~append(.ScreenProblem~new(sev, b[3]~label, what "(line" b[3]~row "position" b[3]~column")"))
      end
    end
  end
  self~subfileProblems(out, file)
  return out

/* ---- what a person types for a field: S 7 2 | EDTCDE(J) | -EDTCDE | USAGE B ---- */
::method setField
  use strict arg f, input
  t = input~strip
  if t == "" then return "Type what to set: 30A, 7 2 S, USAGE B, DSPATR(HI UL), EDTCDE(J), or -EDTCDE to take one away."
  if t~left(1) == "-" then do
    k = t~substr(2)~strip~upper
    kept = .array~new
    do e over f~entries
      if e~text~upper \== k & \e~text~upper~abbrev(k"(") then kept~append(e)
    end
    if kept~items = f~entries~items then return f~label "has no" k"."
    f~entries = kept
    return ""
  end
  if t~word(1)~upper == "USAGE" then do
    u = t~word(2)~upper
    if f~isConstant then return "A constant has no usage."
    if wordpos(u, "O I B") = 0 then return "The usage is O, I or B here; H, M and P have no place on a form."
    f~usage = u
    return ""
  end
  if t~left(1)~dataType("W") then do
    if f~isConstant then return "A constant has the length of its text."
    parse upper var t len dec sh .
    if \len~dataType("W") then do
      sh = len~right(1); len = len~left(len~length - 1); dec = ""
    end
    if dec \== "", \dec~dataType("W") then do; sh = dec; dec = ""; end
    if \len~dataType("W") | (sh \== "" & "XANSYWIDM"~pos(sh) = 0) then return "'"t"' is no length: 30A, or 7 2 S for digits, decimals and keyboard shift."
    f~digits = len + 0; f~decimals = dec; f~shift = sh
    return ""
  end
  signal on syntax name notKeyword
  toks = dspfTokens(0, t)
  signal off syntax
  do k over toks
    if k~left(1) == "'" then return "Change a constant's text on the form or in the DDS."
    word = k~upper; if word~pos("(") > 0 then word = word~left(word~pos("(") - 1)
    if word~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789") > 0 | word~length > 10 then return "'"k"' is no keyword of DDS.  Nothing is set."
    kept = .array~new
    do e over f~entries
      if e~condition \== "" | (e~text~upper \== word & \e~text~upper~abbrev(word"(")) then kept~append(e)
    end
    kept~append(.ScreenEntry~new(k))
    f~entries = kept
  end
  return ""
notKeyword:
  return condition("A")[1]

/* ---- the form's controls ------------------------------------------------------- */
::method fromControl                       -- a ScreenField from a control; a text: why there is none on a 5250
  use strict arg c, name, old = .nil
  opts = c~prop("opts")~upper
  w = c~w % self~CELLW
  f = old
  if f == .nil then f = .ScreenField~new(name)
  select case c~type
    when "STATIC", "PUSHBUTTON" then do
      f = .ScreenField~new
      t = c~prop("text")~changeStr("&&", "01"x)~changeStr("&", "")~changeStr("01"x, "&")
      f~text = t~strip("T")
      if old \== .nil then if old~isConstant then do
        f~entries = old~entries; f~condition = old~condition; f~comments = old~comments
      end
      if f~text == "" then return "it has no text"
      if c~type == "PUSHBUTTON" then if dspfKeyOf(f~text) = 0 then
        return "a 5250 has no buttons, only keys: give it the text F3=Exit, say"
    end
    when "EDIT" then do
      if opts~wordPos("MULTILINE") > 0 then return "a field of several lines is not modelled"
      if w < 1 then return "it is narrower than one character"
      if old == .nil then do
        f~digits = w; f~usage = "B"
        if opts~wordPos("NUMBER") > 0 then do; f~shift = "Y"; f~decimals = 0; end
        else if opts~wordPos("UPPER") = 0 then f~entries~append(.ScreenEntry~new("CHECK(LC)"))
        if opts~wordPos("PASSWORD") > 0 then do; f~usage = "I"; f~entries~append(.ScreenEntry~new("DSPATR(ND)")); end
        else if opts~wordPos("READONLY") > 0 then do; f~usage = "O"; f~entries = .array~new; end
      end
      else do
        ro = opts~wordPos("READONLY") > 0
        if ro then f~usage = "O"
        else if f~usage == "O" then f~usage = "B"
        why = self~resize(f, w)
        if why \== "" then return why
      end
    end
    otherwise return "a 5250 has nothing like" c~type
  end
  return f
::method resize private                    -- the program's length that takes w cells; "" or why there is none
  use strict arg f, w
  if self~cells(f) = w then return ""
  was = f~digits
  do d = 1 to w
    f~digits = d
    if f~decimals \== "" then if f~decimals > d then iterate
    if self~cells(f) = w then return ""
  end
  f~digits = was
  return "no length of" f~name "takes" w "cells as it is edited; it needs" self~cells(f) "for" was "digits"
::method toControl                         -- .Array(type, text, opts, cells) for a field; .nil when it has no place
  use strict arg file, record, f
  n = self~cells(f)
  if f~row = 0 | n = 0 then return .nil
  if f~isConstant then do
    if f~text == "" then return .nil                                    -- (DATE, TIME, USER: only in the DDS)
    k = dspfKeyOf(f~text)
    type = "STATIC"
    if k > 0 then if dspfHasKey(file, record, k) then type = "PUSHBUTTON"
    return .array~of(type, f~text~changeStr("&", "&&"), "", n)
  end
  o = ""
  if f~usage == "O" then o = "READONLY"
  if f~hasWord("DSPATR", "ND") & f~inputCapable then o = o "PASSWORD"
  if f~decimals \== "" then if f~decimals = 0 & f~inputCapable then o = o "NUMBER"
  if f~decimals == "" & f~inputCapable & \f~hasWord("CHECK", "LC") then o = o "UPPER"
  return .array~of("EDIT", "", o~strip, n)
::method finishRecord                      -- the keys its texts promise, as CAnn or CFnn
  use strict arg file, record
  do f over record~fields
    if \f~isConstant then iterate
    k = dspfKeyOf(f~text)
    if k = 0 then iterate
    if dspfHasKey(file, record, k) then iterate
    kind = "CF"; if k = 3 | k = 12 then kind = "CA"                     -- leaving: nothing typed is sent
    nn = k~right(2, "0")
    record~entries~append(.ScreenEntry~new(kind || nn"("nn")"))
  end

/* ---- the 5250 data stream: the screen as the machine would send it -------------- */
::method stream
  use strict arg file, record, values = .nil, clear = .true
  if file~rows \= 24 | file~columns \= 80 then raise syntax 93.900 array("The data stream is made for 24 by 80 only.")
  out = "0411"x || "0008"x                                               -- WRITE TO DISPLAY, unlock the keyboard
  if clear then out = "0440"x || out                                     -- CLEAR UNIT before it
  cursor = ""; firstInput = ""
  order = .array~new
  do f over record~fields
    if f~row > 0, f~condition == "", self~cells(f) > 0 then order~append(f)
  end
  order~sortWith(.DspfByPlace~new)
  do i = 1 to order~items
    f = order[i]
    n = self~cells(f)
    at = (f~row - 1) * 80 + f~column
    data = copies(" ", n)
    if f~isConstant & f~text \== "" then data = f~text
    if \f~isConstant, values \== .nil then if values~hasIndex(f~name) then data = values[f~name]~left(n)
    out = out || dspfSba(at - 1)
    attr = self~attribute(f)
    if f~inputCapable then do
      out = out || "1D"x || self~formatWord(f) || attr || d2c(n, 2) || dspfToEbcdic(data)
      if firstInput == "" then firstInput = at
      if f~hasWord("DSPATR", "PC") then cursor = at
    end
    else do
      out = out || attr || dspfToEbcdic(data)
      next = 0; if i < order~items then next = (order[i + 1]~row - 1) * 80 + order[i + 1]~column - 1
      if at + n <= 1920 & next \= at + n then out = out || "20"x
    end
  end
  if cursor == "" then cursor = firstInput
  if cursor \== "" then out = out || "13"x || dspfSba(cursor)~substr(2)
  return out
/* ---- a record as it is at one moment: by the indicators that are on ---- */
::method resolved                          -- indicators: .Directory with IN01 to IN99 -> 1; what is not selected is left out
  use strict arg record, indicators
  r = .ScreenRecord~new(record~name)
  do e over record~entries; if dspfHolds(e~condition, indicators) then r~entries~append(.ScreenEntry~new(e~text)); end
  do f over record~fields
    if \dspfHolds(f~condition, indicators) then iterate
    g = f~copy; g~condition = ""; g~entries = .array~new
    do e over f~entries; if dspfHolds(e~condition, indicators) then g~entries~append(.ScreenEntry~new(e~text)); end
    r~fields~append(g)
  end
  return r
::method keyKind                           -- CA or CF for a key of the record (ENTER: CF), "" when it is none
  use strict arg file, record, key
  if key == "ENTER" then return "CF"
  if key~left(1) \== "F" | \key~substr(2)~datatype("W") then return ""
  nn = key~substr(2)~right(2, "0")
  do list over .array~of(record~entries, file~entries)
    do e over list
      t = e~text~upper~left(4)
      if t == "CA"nn | t == "CF"nn then return t~left(2)
    end
  end
  return ""

/* ---- subfiles: a control record (SFLCTL) and the record of its lines (SFL) ---- */
::method subfile                           -- .Directory RECORD PAGE SIZE HEIGHT FIRST of a control record, or .nil
  use strict arg file, control
  name = dspfRecordWord(control, "SFLCTL")
  if name == "" then return .nil
  r = file~record(name)
  if r == .nil then return .nil
  d = .directory~new
  d["RECORD"] = r
  d["PAGE"] = dspfRecordWord(control, "SFLPAG"); d["SIZE"] = dspfRecordWord(control, "SFLSIZ")
  if \d["PAGE"]~datatype("W") then d["PAGE"] = 1
  if \d["SIZE"]~datatype("W") then d["SIZE"] = d["PAGE"] + 1            -- (a field of the program; IBM: more than a page)
  low = 999; high = 0
  do f over r~fields
    if f~row = 0 then iterate
    low = min(low, f~row)
    high = max(high, f~row + (f~column + max(1, self~cells(f)) - 2) % file~columns)
  end
  if high = 0 then do; low = 1; high = 1; end
  d["FIRST"] = low; d["HEIGHT"] = high - low + 1
  return d
::method line                              -- the fields of a subfile's record on one line of the page; names NAME.number
  use strict arg record, sub, number, place
  out = .array~new
  do f over record~fields
    if f~row = 0 then iterate
    g = f~copy; g~entries = f~entries~copy
    if g~name \== "" then g~name = f~name || "." || number
    g~row = f~row + (place - 1) * sub["HEIGHT"]
    out~append(g)
  end
  return out
::method expanded
  use strict arg file, record
  sub = self~subfile(file, record)
  if sub == .nil then return record
  r = .ScreenRecord~new(record~name)
  r~entries = record~entries
  do i = 1 to sub["PAGE"]; r~fields~appendAll(self~line(sub["RECORD"], sub, i, i)); end
  r~fields~appendAll(record~fields)
  m = self~moreText(record, sub, .true)
  if m \== .nil then r~fields~append(m)
  return r
::method moreText                          -- what SFLEND shows, or .nil.  Its place on the line is this target's decision.
  use strict arg record, sub, more, conditionOn = .true
  use = .nil
  do e over record~entries; if e~text~upper == "SFLEND" | e~text~upper~abbrev("SFLEND(") then use = e; end
  if use == .nil then return .nil
  f = .ScreenField~new
  last = sub["FIRST"] + sub["PAGE"] * sub["HEIGHT"] - 1
  if use~text~upper~pos("*MORE") > 0 then do
    f~text = word("More... Bottom", 2 - more); f~row = last + 1; f~column = 73
    return f
  end
  if \more then return .nil
  f~text = "+"; f~row = last; f~column = 79
  return f
::method pageKey                           -- the program's own PAGEDOWN or PAGEUP (ROLLUP, ROLLDOWN): .true when the DDS has it
  use strict arg file, record, key
  names = "PAGEDOWN ROLLUP"; if key == "PAGEUP" then names = "PAGEUP ROLLDOWN"
  do list over .array~of(record~entries, file~entries)
    do e over list
      w = e~text~upper; if w~pos("(") > 0 then w = w~left(w~pos("(") - 1)
      if names~wordPos(w~strip) > 0 then return .true
    end
  end
  return .false
::constant NOSUBFILE "SFLDROP SFLFOLD SFLLIN SFLMSG SFLMSGID SFLMSGRCD SFLROLVAL SFLSCROLL"
::method subfileProblems private
  use strict arg out, file
  do i = 1 to file~records~items
    r = file~records[i]
    is = r~hasKeyword("SFL")
    next = .nil; if i < file~records~items then next = file~records[i + 1]
    if is then do
      if next == .nil then ok = .false
      else ok = dspfRecordWord(next, "SFLCTL") == r~name
      if \ok then out~append(.ScreenProblem~new("ERROR", r~name, "a subfile's record (SFL): the record behind it must be its control record, SFLCTL("r~name")"))
      shown = 0; do f over r~fields; if f~row > 0 then shown += 1; end
      if shown = 0 then out~append(.ScreenProblem~new("ERROR", r~name, "a subfile's record needs a field that is shown"))
    end
    name = dspfRecordWord(r, "SFLCTL")
    if name == "" then iterate
    before = ""; if i > 1 then before = file~records[i - 1]~name
    if before \== name then do; out~append(.ScreenProblem~new("ERROR", r~name, "SFLCTL("name"): the record" name "must stand right before it")); iterate; end
    if \file~records[i - 1]~hasKeyword("SFL") then out~append(.ScreenProblem~new("ERROR", name, "it has the control record" r~name "and no SFL"))
    do k over .array~of("SFLPAG", "SFLSIZ", "SFLDSP")
      if \r~hasKeyword(k) then out~append(.ScreenProblem~new("ERROR", r~name, "a control record needs" k))
    end
    if \r~hasKeyword("SFLDSPCTL") then out~append(.ScreenProblem~new("NOTE", r~name, "without SFLDSPCTL the program cannot read from it"))
    do k over self~NOSUBFILE~makeArray(" ")
      if r~hasKeyword(k) then out~append(.ScreenProblem~new("NOTE", r~name, k "is kept, and not shown or run here"))
    end
    sub = self~subfile(file, r)
    if sub["SIZE"] < sub["PAGE"] then out~append(.ScreenProblem~new("ERROR", r~name, "SFLSIZ("sub["SIZE"]") is less than SFLPAG("sub["PAGE"]")"))
    end_ = sub["FIRST"] + sub["PAGE"] * sub["HEIGHT"] - 1
    more = self~moreText(r, sub, .true)
    if more \== .nil then end_ = max(end_, more~row)
    if end_ > file~rows then do; out~append(.ScreenProblem~new("ERROR", r~name, "a page of" sub["PAGE"] "records from line" sub["FIRST"] "ends on line" end_", and the screen has" file~rows)); iterate; end
    do f over r~fields
      if f~row = 0 | self~cells(f) = 0 then iterate
      if f~row >= sub["FIRST"] & f~row <= end_ then out~append(.ScreenProblem~new("ERROR", f~label, "it stands on line" f~row", which belongs to the subfile (lines" sub["FIRST"] "to" end_")"))
    end
  end

/* ---- numbers, on the way out and in ---- */
::method shownAs                           -- a program's value ("62.50", characters) as it stands on the screen
  use strict arg f, value
  numeric digits 40
  n = self~cells(f)
  if f~decimals == "" then return value~left(n)
  v = value~strip; if \v~datatype("N") then return value~left(n)
  minus = v < 0
  digits = format(v~abs * 10 ** f~decimals, , 0)~strip~right(f~digits, "0")
  code = f~valueOf("EDTCDE")~word(1)~upper
  whole = digits~left(f~digits - f~decimals); part = digits~right(f~decimals)
  if f~decimals = 0 then part = ""
  if code == "" then do                                                  -- IBM: right-justified, zeros suppressed; the sign in the last place of an input field
    t = digits~strip("L", "0"); if t == "" then t = "0"
    if f~inputCapable & self~shiftOf(f) == "S" then return t~right(n - 1) || word("- .", 2 - minus)~translate(" ", ".")
    if minus then t = "-"t
    return t~right(n)
  end
  if code == "X" then return digits~right(n)
  if code == "Z" then do; t = digits~strip("L", "0"); return t~right(n); end
  if code == "Y" then return dspfDate(digits)~right(n)
  if "1234ABCDJKLMNOPQ"~pos(code) = 0 then return digits~right(n)
  k = pos(code, "1234ABCDJKLMNOPQ") - 1
  commas = k // 4 < 2; zeros = k // 2 = 0; sign = k % 4                   -- sign 0 none, 1 CR, 2 minus behind, 3 minus before
  if v = 0 & \zeros then return copies(" ", n)
  whole = whole~strip("L", "0")
  if commas then do
    t = ""
    do while whole~length > 3; t = ","whole~right(3)t; whole = whole~left(whole~length - 3); end
    whole = whole || t
  end
  if part \== "" then t = whole"."part
  else t = whole
  if t == "" then t = "0"
  if sign = 3 & minus then t = "-"t
  if sign = 1 then t = t || word("CR ..", 2 - minus)~translate(" ", ".")
  if sign = 2 then t = t || word("- .", 2 - minus)~translate(" ", ".")
  return t~right(n)
::method mayType                           -- would the keyboard shift let it be typed?  "" or why not
  use strict arg f, text
  if text~length > self~cells(f) then return f~name "has" self~cells(f) "places, and that has" text~length "characters."
  sh = self~shiftOf(f)
  t = text; if sh == "S" then t = t~strip("B", "-")          -- (the minus stands for the key Field-)
  select
    when sh == "S" | sh == "D" then if t~verify("0123456789") > 0 then return f~name "is a number: its shift" sh "takes digits only, and a minus at an end."
      else return ""
    when sh == "Y" then if t~verify("0123456789+-., ") > 0 then return f~name "is a number: its shift Y takes digits, + - . , and blanks."
      else return ""
    when sh == "X" then if t~upper~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ,.- ") > 0 then return f~name "takes letters, comma, period, dash and blank only (shift X)."
      else return ""
    when sh == "I" then return f~name "takes nothing from the keyboard (shift I)."
    otherwise return ""
  end
  return ""
::method mayBe                             -- VALUES, RANGE, COMP (CMP) of what was typed: "" or why not
  use strict arg f, v                                                     -- v: the text, or the number of a numeric field
  numeric digits 40
  if v~string~strip == "" & f~hasWord("CHECK", "AB") then return ""
  do e over f~entries
    t = e~text~strip; parse var t word "(" rest; word = word~strip~upper
    if wordpos(word, "VALUES RANGE COMP CMP") = 0 then iterate
    rest = rest~left(rest~lastPos(")") - 1); op = ""
    if word~left(1) == "C" then parse upper var rest op rest
    list = .array~new; rest = rest~strip
    do while rest \== ""
      if rest~left(1) == "'" then do
        k = 2; do forever; k = rest~pos("'", k); if k = 0 then do; k = rest~length + 1; leave; end; if rest~substr(k + 1, 1) \== "'" then leave; k += 2; end
        list~append(rest~substr(2, k - 2)~changeStr("''", "'")); rest = rest~substr(k + 1)~strip("L")
      end
      else do; parse var rest one rest; list~append(one); rest = rest~strip("L"); end
    end
    if word == "VALUES" then do
      do x over list; if self~order(f, v, x) = 0 then iterate e; end
      return f~name "must be one of" t~substr(t~pos("(")) || "."
    end
    if word == "RANGE" then do
      if list~items = 2 then if self~order(f, v, list[1]) >= 0 & self~order(f, v, list[2]) <= 0 then iterate
      return f~name "must be from" list[1] "to" list[list~items] || "."
    end
    c = self~order(f, v, list[1])
    select case op
      when "EQ" then ok = c = 0
      when "NE" then ok = c \= 0
      when "LT" then ok = c < 0
      when "NL", "GE" then ok = c >= 0
      when "GT" then ok = c > 0
      otherwise ok = c <= 0
    end
    if \ok then return f~name "must be" op list[1] || "."
  end
  return ""
::method order private                     -- -1, 0, 1: numbers as numbers, text as the AS/400 sorts it
  use strict arg f, a, b
  numeric digits 40
  if f~decimals \== "" & a~datatype("N") & b~datatype("N") then return sign(a - b)
  n = max(a~length, b~length)
  return dspfToEbcdic(a~left(n))~compareTo(dspfToEbcdic(b~left(n)))
::method numberFrom                        -- the number the program gets, or "!" and why there is none
  use strict arg f, text
  numeric digits 40
  sh = self~shiftOf(f)
  minus = text~pos("-") > 0
  if sh == "S" | sh == "D" then do                                       -- digits alone: the point is where the field has it
    t = text~changeStr("-", "")~strip
    if t == "" then return 0
    v = t / 10 ** f~decimals
  end
  else do                                                                -- the point must be typed; commas go, blanks inside are zeros
    t = text~changeStr("-", "")~changeStr("+", "")~changeStr(",", "")
    if sh == "N" then do                                                 -- (letters are dropped, IBM says, and take no place)
      k = ""; do c over t~makeArray(""); if "0123456789. "~pos(c) > 0 then k = k || c; end
      t = k
    end
    t = t~strip~translate("0", " ")
    if t == "" | t == "." then return 0
    if \t~datatype("N") then return "!" f~name": '"text"' is no number."
    v = t
  end
  parse value format(v) with w "." p
  if p~strip("T", "0")~length > f~decimals then return "!" f~name "has" f~decimals "decimal positions, and '"text"' has more."
  if w~strip("L", "0")~length > f~digits - f~decimals then return "!" f~name "has" f~digits - f~decimals "digits before the point, and '"text"' has more."
  if minus & v \= 0 then v = -v
  return format(v)~strip
::method attribute                         -- the 5250 attribute byte, 20 to 3F
  use strict arg f
  if f~hasWord("DSPATR", "ND") then return "27"x
  n = 32
  shown = .false
  do w over .array~of(.array~of("CS", 16), .array~of("BL", 8), .array~of("UL", 4), .array~of("HI", 2), .array~of("RI", 1))
    if f~hasWord("DSPATR", w[1]) then do; n += w[2]; shown = .true; end
  end
  if f~entry("COLOR") \== .nil then do
    i = wordpos(f~valueOf("COLOR")~upper, "GRN WHT RED TRQ YLW PNK BLU")
    if i > 0 then n = x2d(word("20 22 28 30 32 38 3A", i)) + f~hasWord("DSPATR", "RI") + 4 * f~hasWord("DSPATR", "UL")
  end
  else if \shown & f~inputCapable then n += 4                             -- an input field is underlined unless told otherwise
  return d2c(n)
::method formatWord private
  use strict arg f
  sh = self~shiftOf(f)
  n = x2d("4000") + 256 * (max(1, pos(sh, "AXNYWDIS")) - 1)
  if \f~hasWord("CHECK", "LC") then n += x2d("0020")
  if f~hasWord("CHECK", "ME") then n += x2d("0008")
  if f~hasWord("CHECK", "ER") then n += x2d("0080")
  if f~hasWord("CHECK", "FE") then n += x2d("0040")
  if f~hasWord("DSPATR", "PR") then n += x2d("2000")
  if f~hasWord("CHECK", "MF") then n += 7; else if f~hasWord("CHECK", "RB") then n += 6; else if f~hasWord("CHECK", "RZ") then n += 5    -- to the right, when it is left with Field Exit
  return d2c(n, 2)

::class DspfByPlace subclass Comparator
::method compare
  use strict arg a, b
  return ((a~row * 1000 + a~column) - (b~row * 1000 + b~column))~sign

/* the first word in the brackets of a record's keyword, "" without it */
::routine dspfRecordWord
  use strict arg record, keyword
  do e over record~entries
    if e~text~upper~abbrev(keyword"(") then do
      parse value e~text~upper with "(" v ")"
      return v~word(1)
    end
  end
  return ""
/* the condition of positions 7 to 16: up to three indicators, N before one that must be off; all must hold */
::routine dspfHolds
  use strict arg condition, on
  c = condition~left(10)
  do p over .array~of(2, 5, 8)
    i = c~substr(p + 1, 2)
    if \i~datatype("W") then iterate
    is = on["IN"i] == 1
    if (c~substr(p, 1)~upper == "N") = is then return .false
  end
  return .true
::routine dspfDate                         -- edit code Y
  use strict arg d
  n = d~length
  select
    when n < 3 then t = d
    when n = 3 then t = d~left(2)"/"d~substr(3)
    when n = 4 then t = d~left(2)"/"d~substr(3)
    when n = 5 | n = 6 then t = d~left(2)"/"d~substr(3, 2)"/"d~substr(5)
    when n = 7 then t = d~left(3)"/"d~substr(4, 2)"/"d~substr(6)
    otherwise t = d~left(n - 6)"/"d~substr(n - 5, 2)"/"d~right(4)
  end
  if t~left(1) == "0" then t = " "t~substr(2)
  return t

/* ---- helpers --------------------------------------------------------------------- */
::routine dspfRefuse
  use strict arg n, text
  if n = 0 then raise syntax 93.900 array(text)
  raise syntax 93.900 array("Line" n":" text".")
::routine dspfSize
  use strict arg file, n, t
  parse upper var t "(" v ")"
  select
    when v~space == "24 80" | v~space == "24 80 *DS3" | v~space == "*DS3" then nop
    when v~space == "27 132" | v~space == "27 132 *DS4" | v~space == "*DS4" then do; file~rows = 27; file~columns = 132; end
    otherwise call dspfRefuse n, "DSPSIZ("v~space") is not modelled: 24 80, or 27 132"
  end
/* keywords and texts of the functions field, one an item; brackets and quotes kept whole */
::routine dspfTokens
  use strict arg n, s
  out = .array~new
  i = 1
  do while i <= s~length
    if s~substr(i, 1) == " " then do; i += 1; iterate; end
    start = i; depth = 0; quoted = .false
    do while i <= s~length
      ch = s~substr(i, 1)
      if quoted then do
        if ch == "'" then do
          if s~substr(i + 1, 1) == "'" then i += 1
          else do
            quoted = .false
            if depth = 0 then do; i += 1; leave; end
          end
        end
      end
      else select
        when ch == "'" then quoted = .true
        when ch == "(" then depth += 1
        when ch == ")" then do
          depth -= 1
          if depth < 0 then call dspfRefuse n, "a bracket is closed that was not opened"
          if depth = 0 then do; i += 1; leave; end
        end
        when ch == " " & depth = 0 then leave
        otherwise nop
      end
      i += 1
    end
    if quoted then call dspfRefuse n, "a quote is not closed"
    if depth > 0 then call dspfRefuse n, "a bracket is not closed"
    out~append(s~substr(start, i - start))
  end
  return out
/* one entry: columns 7 to 16 condition, 17 to 44 fixed, the text from 45, carried on with "-" */
::routine dspfEntry
  use strict arg out, fixed, condition, text
  head = "     A" || condition~left(10) || fixed~left(28)
  do forever
    if text~length <= 36 then do
      out~append((head || text)~strip("T"))
      return
    end
    out~append(head || text~left(35) || "-")
    text = text~substr(36)
    head = "     A" || copies(" ", 38)
  end
::routine dspfText
  use strict arg f
  if f~text == "" then return ""
  return "'" || f~text~changeStr("'", "''") || "'"
::routine dspfQuoted
  use strict arg t
  t = t~strip
  if t~left(1) == "'" then t = t~substr(2, t~length - 2)~changeStr("''", "'")
  return t
::routine dspfSlashes                      -- edit code Y: a date of 3 to 8 digits has one or two
  use strict arg n
  if n < 3 then return 0
  if n < 5 then return 1
  return 2
::routine dspfSlashesW                     -- edit code W
  use strict arg n
  if n < 5 then return 0
  if n = 5 then return 1
  if n = 7 then return 1
  return 2
::routine dspfName
  use strict arg out, name, what
  a = "ABCDEFGHIJKLMNOPQRSTUVWXYZ$#@"
  if name == "" then why = "it has no name"
  else if name~length > 10 then why = "the name has" name~length "characters; 10 are the most"
  else if a~pos(name~left(1)) = 0 then why = "a name begins with a letter, $, # or @"
  else if name~verify(a"0123456789_") > 0 then why = "a name has letters, digits, $, #, @ and _"
  else return
  out~append(.ScreenProblem~new("ERROR", name, what":" why))
::routine dspfField                        -- the field by itself
  use strict arg out, target, f
  if f~isConstant then do
    if f~text~verify(xrange("20"x, "7E"x)) > 0 then out~append(.ScreenProblem~new("ERROR", f~label, "it has characters outside plain ASCII; their code page is not modelled"))
    return
  end
  sh = target~shiftOf(f)
  if f~decimals == "" & "SY"~pos(sh) > 0 then out~append(.ScreenProblem~new("ERROR", f~name, "the shift" sh "is for numbers: give it decimal positions"))
  if f~decimals \== "" & "XAWM"~pos(sh) > 0 then out~append(.ScreenProblem~new("ERROR", f~name, "the shift" sh "is for characters, and it has decimal positions"))
  if f~decimals \== "" then do
    if f~decimals > f~digits then out~append(.ScreenProblem~new("ERROR", f~name, "more decimal positions than digits"))
    if f~digits > 63 then out~append(.ScreenProblem~new("ERROR", f~name, "more than 63 digits"))
  end
  if f~entry("EDTCDE") \== .nil then do
    code = f~valueOf("EDTCDE")~word(1)~upper
    if f~decimals == "" then out~append(.ScreenProblem~new("ERROR", f~name, "EDTCDE is for numbers"))
    else if sh \== "Y" then out~append(.ScreenProblem~new("ERROR", f~name, "EDTCDE needs Y or blank in position 35, not" sh))
    else if "5678"~pos(code) > 0 & code \== "" then out~append(.ScreenProblem~new("ERROR", f~name, "EDTCDE("code") is the installation's own; its length is not known here"))
    else if code~length \= 1 | "1234ABCDJKLMNOPQWXYZ"~pos(code) = 0 then out~append(.ScreenProblem~new("ERROR", f~name, "there is no edit code" code))
  end
  if f~hasWord("DSPATR", "HI") & f~hasWord("DSPATR", "UL") & f~hasWord("DSPATR", "RI") then
    out~append(.ScreenProblem~new("NOTE", f~name, "HI, UL and RI together show nothing on a 5250, as ND does"))
  do w over .array~of("PR", "MDT", "OID", "SP")
    if f~hasWord("DSPATR", w) & \f~inputCapable then out~append(.ScreenProblem~new("ERROR", f~name, "DSPATR("w") is for input fields only"))
  end
::routine dspfKeyOf                        -- "F3=Exit" alone: 3; else 0
  use strict arg t
  parse upper var t "F" n "=" rest
  if t~left(1)~upper \== "F" | rest == "" | rest~pos("=") > 0 then return 0
  if \n~dataType("W") | n~strip \== n then return 0
  if n < 1 | n > 24 then return 0
  return n + 0
::routine dspfHasKey
  use strict arg file, record, k
  nn = k~right(2, "0")
  do list over .array~of(file~entries, record~entries)
    do e over list
      if e~text~upper~abbrev("CA"nn) | e~text~upper~abbrev("CF"nn) then return .true
    end
  end
  return .false
::routine dspfSba
  use strict arg at
  if at = 0 then return "110100"x                                        -- (before line 1 position 1: only a field may)
  return "11"x || d2c((at - 1) % 80 + 1) || d2c((at - 1) // 80 + 1)
::routine dspfToEbcdic public              -- code page 037, printable ASCII
  use strict arg t
  ascii = xrange("20"x, "7E"x)
  ebcdic = "405A7F7B5B6C507D4D5D5C4E6B604B61F0F1F2F3F4F5F6F7F8F97A5E4C7E6E6F7CC1C2C3C4C5C6C7C8C9D1D2D3D4D5D6D7D8D9E2E3E4E5E6E7E8E9BAE0BBB06D79818283848586878889919293949596979899A2A3A4A5A6A7A8A9C04FD0A1"x
  return t~translate(ebcdic, ascii, "6F"x)
