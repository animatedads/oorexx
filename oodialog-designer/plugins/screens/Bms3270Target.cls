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

/* Bms3270Target.cls -- MVS and the 3270: a map set in BMS macros (DFHMSD,
   DFHMDI, DFHMDF), read, checked and written; its 3270 data stream; and the
   same screen as assembler for a TSO program on a plain MVS 3.8 (Tso3270.cls).
   A field's column is its first character; the attribute byte stands before it
   (BMS's POS names that one).  An entry field gets an attribute behind it too,
   where typing stops.  What is not modelled is refused with its line: OCCURS,
   GRPNAME, XINIT, GINIT, partitions, maps not at line 1 column 1.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */
::requires "ScreenTarget.cls"

::class Bms3270Target public subclass ScreenTarget
::constant COLOURS "BLUE RED PINK GREEN TURQUOISE YELLOW NEUTRAL"
::constant ATTRIBUTES "ASKIP PROT UNPROT NUM BRT NORM DRK IC FSET DET"
::constant NAMEMAX 7
::method id
  return "mvs"
::method title
  return "Screens (MVS, 3270)"
::method extension
  return ".bms"
::method sizes
  return "24x80 32x80 43x80 27x132"

/* ---- the source ---- */
::method read
  use strict arg name, lines
  file = .ScreenFile~new(name); record = .nil; last = .nil; remarks = .array~new; ended = .false; sized = .false
  do st over bmsStatements(lines)
    parse value st with n "|" rest
    if rest~left(1) == "*" then do; remarks~append(rest); iterate; end
    if ended then iterate
    label = ""; if rest~left(1) \== " " then parse var rest label rest
    parse value rest~strip("L") with op operands
    op = op~upper; label = label~upper
    ops = bmsOperands(n, operands)
    select case op
      when "PRINT", "TITLE", "EJECT", "SPACE" then nop
      when "END" then ended = .true
      when "DFHMSD" then do
        if bmsValue(ops, "TYPE")~upper == "FINAL" then iterate
        if label \== "" then file~name = label
        do o over ops; file~entries~append(.ScreenEntry~new(o)); end
        file~trailer = .array~new
        if remarks~items > 0 then do; do r over remarks; file~trailer~append(r); end; remarks = .array~new; end
      end
      when "DFHMDI" then do
        if label == "" then call bmsRefuse n, "a map needs a name"
        record = .ScreenRecord~new(label); record~comments = remarks; remarks = .array~new
        do o over ops
          parse upper var o k "=" v
          if k == "SIZE" then do
            parse var v "(" r "," c ")"
            if self~sizes~wordPos(r"x"c) = 0 then do; if \r~datatype("W") | \c~datatype("W") then call bmsRefuse n, "SIZE="v "is not two numbers"; if r > 43 | c > 132 | c < 80 & \(r <= 24) then call bmsRefuse n, "a map of" r "by" c "is not modelled"; end
            if self~sizes~wordPos(r"x"c) = 0 then call bmsRefuse n, "a map smaller than the screen ("r "by" c") is not modelled: one of" self~sizes
            if sized & (file~rows \= r | file~columns \= c) then call bmsRefuse n, "two map sizes in one set are not modelled"
            file~rows = r; file~columns = c; sized = .true; iterate
          end
          if (k == "LINE" | k == "COLUMN") & v \== "1" then call bmsRefuse n, k"="v": only maps at line 1, column 1 are modelled"
          record~entries~append(.ScreenEntry~new(o))
        end
        file~records~append(record); last = .nil
      end
      when "DFHMDF" then do
        if record == .nil then call bmsRefuse n, "a field before the first DFHMDI"
        f = self~readField(n, label, ops, file)
        if f~isConstant & f~text~strip == "" & f~digits <= 1 & self~protects(f) & last \== .nil then if last~inputCapable then
          if self~place(file, f~row, f~column) = self~place(file, last~row, last~column) + self~cells(last) + 1 then iterate       -- (the attribute that ends an entry field: write puts it back)
        f~comments = remarks; remarks = .array~new
        record~fields~append(f); last = f
      end
      otherwise call bmsRefuse n, op "is not a BMS macro this knows"
    end
  end
  if remarks~items > 0 then file~trailer~appendAll(remarks)
  return file
::method readField private
  use strict arg n, label, ops, file
  f = .ScreenField~new(label); at = 0; f~digits = -1; f~usage = ""; attributes = ""
  do o over ops
    parse var o k "=" v; k = k~upper
    select case k
      when "POS" then do
        if v~left(1) == "(" then do
          parse var v "(" r "," c ")"
          if \r~datatype("W") | \c~datatype("W") then call bmsRefuse n, "POS="v "is not two numbers"
          at = (r - 1) * file~columns + c
        end
        else do; if \v~datatype("W") then call bmsRefuse n, "POS="v "is not a number"; at = v + 1; end
      end
      when "LENGTH" then do; if \v~datatype("W") then call bmsRefuse n, "LENGTH="v "is not a number"; f~digits = v + 0; end
      when "INITIAL" then f~text = v~substr(2, v~length - 2)~changeStr("''", "'")~changeStr("&&", "&")
      when "ATTRB" then attributes = v~upper~translate("   ", "(),")~space
      when "OCCURS", "GRPNAME", "XINIT", "GINIT", "OUTLINE", "SOSI", "TRANSP", "VALIDN", "PS", "CASE" then call bmsRefuse n, k "is not modelled"
      when "COLOR", "HILIGHT", "JUSTIFY", "PICIN", "PICOUT" then f~entries~append(.ScreenEntry~new(k"("v~translate("  ", "()")~space")"))
      otherwise call bmsRefuse n, k "is not an operand of DFHMDF that this knows"
    end
  end
  if at = 0 then call bmsRefuse n, "a field without POS is not modelled"
  do w over attributes~makeArray(" "); if self~ATTRIBUTES~wordPos(w) = 0 then call bmsRefuse n, "ATTRB has no" w; end
  if attributes \== "" then f~entries~append(.ScreenEntry~new("ATTRB("attributes")"))
  f~row = at % file~columns + 1; f~column = at // file~columns + 1          -- one behind the attribute
  if f~digits < 0 then f~digits = f~text~length
  if f~name \== "" then f~usage = word("B O", 1 + self~protects(f))
  else if \self~protects(f) & attributes~wordPos("UNPROT") > 0 then f~usage = "B"
  if f~hasWord("ATTRB", "NUM") then f~shift = "N"
  return f
::method protects                          -- can nobody type here?  (BMS: ASKIP when ATTRB is left out; with it, UNPROT is the default)
  use strict arg f
  if f~entry("ATTRB") == .nil then return .true
  if f~hasWord("ATTRB", "ASKIP") | f~hasWord("ATTRB", "PROT") then return .true
  return f~isConstant & \f~hasWord("ATTRB", "UNPROT")
::method place
  use strict arg file, r, c
  return (r - 1) * file~columns + c - 1                                   -- from 0, as the 3270 counts
::method write
  use strict arg file
  do x over self~problems(file); if x~severity == "ERROR" then raise syntax 93.900 array(x~string"."); end
  out = .array~new; set = .array~new
  do l over file~trailer; out~append(l); end
  do e over file~entries; set~append(e~text); end
  if set~items = 0 then set = .array~of("TYPE=&SYSPARM", "MODE=INOUT", "LANG=ASM", "CTRL=FREEKB", "TIOAPFX=YES")
  call bmsPut out, file~name, "DFHMSD", set
  do r over file~records
    out~appendAll(r~comments)
    ops = .array~of("SIZE=("file~rows","file~columns")")
    do e over r~entries; ops~append(e~text); end
    call bmsPut out, r~name, "DFHMDI", ops
    placed = self~inOrder(file, r)
    do i = 1 to placed~items
      f = placed[i]; out~appendAll(f~comments)
      at = self~place(file, f~row, f~column) - 1
      ops = .array~of("POS=("at % file~columns + 1","at // file~columns + 1")", "LENGTH="self~cells(f))
      a = f~valueOf("ATTRB"); if a \== "" then ops~append("ATTRB=("a~changeStr(" ", ",")")")
      do e over f~entries
        parse value e~text with k "(" v; if k~upper == "ATTRB" then iterate
        v = v~left(v~length - 1)
        if k~upper == "JUSTIFY" then v = "("v~changeStr(" ", ",")")"
        ops~append(k"="v)
      end
      if f~text \== "" then ops~append("INITIAL='"f~text~changeStr("'", "''")~changeStr("&", "&&")"'")
      call bmsPut out, f~name, "DFHMDF", ops
      if self~stopper(file, placed, i) > 0 then do                           -- where typing stops
        p = at + self~cells(f) + 1
        call bmsPut out, "", "DFHMDF", .array~of("POS=("p % file~columns + 1","p // file~columns + 1")", "LENGTH=1", "ATTRB=(ASKIP)")
      end
    end
  end
  call bmsPut out, "", "DFHMSD", .array~of("TYPE=FINAL")
  out~append("         END")
  return out
::method inOrder                           -- the fields as they stand on the screen
  use strict arg file, record
  keyed = .array~new
  do f over record~fields; keyed~append(self~place(file, f~row, f~column)~right(6, "0") || keyed~items~right(4, "0")); end
  out = .array~new
  do k over keyed~sort; out~append(record~fields[k~right(4) + 1]); end
  return out
::method stopper                           -- behind entry field i: 0 the next field's attribute ends it, 1 one is needed, 2 needed, and the next attribute follows at once
  use strict arg file, placed, i
  f = placed[i]; if \f~inputCapable then return 0
  p = self~place(file, f~row, f~column) + self~cells(f)
  if i < placed~items then do
    n = self~place(file, placed[i + 1]~row, placed[i + 1]~column) - 1
    if n = p then return 0
    if n = p + 1 then return 2
  end
  return 1
::method shiftOf
  use strict arg f
  return f~shift
::method cells
  use strict arg f
  if f~isConstant then return max(f~digits, f~text~length)
  return f~digits

/* ---- what is wrong ---- */
::method problems
  use strict arg file
  out = .array~new; all = .set~new
  call bmsName out, file~name, "map set"
  do r over file~records
    call bmsName out, r~name, "map"
    placed = self~inOrder(file, r); cursors = 0; endAt = -1; before = ""
    do i = 1 to placed~items
      f = placed[i]; w = self~cells(f); p = self~place(file, f~row, f~column)
      if \f~isConstant then do
        call bmsName out, f~name, "field"
        if all~hasIndex(f~name) then out~append(.ScreenProblem~new("ERROR", f~name, "the name is there twice")); else all~put(f~name)
      end
      if f~text~verify(xrange("20"x, "7E"x)) > 0 then out~append(.ScreenProblem~new("ERROR", f~label, "it has characters outside plain ASCII; their code page is not modelled"))
      if f~isConstant & f~entry("ATTRB") \== .nil then if \f~hasWord("ATTRB", "ASKIP") & \f~hasWord("ATTRB", "PROT") & \f~hasWord("ATTRB", "UNPROT") then out~append(.ScreenProblem~new("ERROR", f~label, "ATTRB without ASKIP or PROT makes a text that anybody can type over"))
      if w < 1 then out~append(.ScreenProblem~new("ERROR", f~label, "it has no length"))
      if w > 256 then out~append(.ScreenProblem~new("ERROR", f~label, "it is longer than 256, the most BMS takes"))
      if f~text~length > w then out~append(.ScreenProblem~new("ERROR", f~label, "INITIAL is longer than LENGTH"))
      if f~row < 1 | f~row > file~rows | f~column < 1 | f~column > file~columns then do; out~append(.ScreenProblem~new("ERROR", f~label, "line" f~row "position" f~column "is off a screen of" file~rows "by" file~columns)); iterate; end
      if p = 0 then do; out~append(.ScreenProblem~new("ERROR", f~label, "it begins at line 1 position 1, where its attribute byte has no place; move it one to the right")); iterate; end
      if p + w > file~rows * file~columns then out~append(.ScreenProblem~new("ERROR", f~label, "it runs off the end of the screen"))
      else if (p // file~columns) + w > file~columns then out~append(.ScreenProblem~new("NOTE", f~label, "it wraps to the next line"))
      if p - 1 < endAt then do
        what = "it leaves no space after" before", where its attribute byte stands"; if p < endAt then what = "it overlaps" before
        out~append(.ScreenProblem~new("ERROR", f~label, what "(line" f~row "position" f~column")"))
      end
      if f~hasWord("ATTRB", "IC") then cursors += 1
      c = f~valueOf("COLOR")~upper; if c \== "" & c \== "DEFAULT" & self~COLOURS~wordPos(c) = 0 then out~append(.ScreenProblem~new("ERROR", f~label, "there is no colour" c))
      if self~stopper(file, placed, i) = 2 then out~append(.ScreenProblem~new("ERROR", f~label, "one blank to the next field is too few: BMS needs two cells behind an entry field, or none"))
      endAt = p + w; before = f~label
    end
    if cursors > 1 then out~append(.ScreenProblem~new("NOTE", r~name, "ATTRB=IC stands" cursors "times; the last one gets the cursor"))
  end
  return out

/* ---- what a person types: 30 | UNPROT BRT | -BRT | COLOR=RED | -COLOR | INITIAL='x' ---- */
::method setField
  use strict arg f, input
  t = input~strip; help = "Type what to set: a length, attributes such as UNPROT NUM BRT, -BRT to take one away, COLOR=RED, HILIGHT=UNDERLINE, INITIAL='text'."
  if t == "" then return help
  if t~datatype("W") then do; if t < 1 then return "A length is 1 or more."; f~digits = t + 0; if f~text~length > t then f~text = f~text~left(t); return ""; end
  if t~upper~abbrev("INITIAL='") & t~right(1) == "'" then do; f~text = t~substr(10, t~length - 10)~changeStr("''", "'"); f~digits = max(f~digits, f~text~length); return ""; end
  parse upper var t k "=" v; k = k~strip; v = v~strip
  gone = ""; if t~left(1) == "-" & wordpos(k~substr(2), "COLOR HILIGHT JUSTIFY PICIN PICOUT") > 0 then gone = k~substr(2)
  if gone \== "" | (v \== "" & wordpos(k, "COLOR HILIGHT JUSTIFY PICIN PICOUT") > 0) then do
    if k == "COLOR" & (self~COLOURS "DEFAULT")~wordPos(v) = 0 then return "The colours are" self~COLOURS "DEFAULT."
    if k == "HILIGHT" & wordpos(v, "OFF BLINK REVERSE UNDERLINE") = 0 then return "HILIGHT is OFF, BLINK, REVERSE or UNDERLINE."
    kept = .array~new
    do e over f~entries; if \e~text~upper~abbrev((gone || k~copies(gone == ""))"(") then kept~append(e); end
    if gone == "" then kept~append(.ScreenEntry~new(k"("v~translate("   ", "(),")~space")"))
    f~entries = kept; return ""
  end
  has = f~valueOf("ATTRB")~upper
  do w over t~upper~translate("  ", ",")~space~makeArray(" ")
    off = w~left(1) == "-"; if off then w = w~substr(2)
    if self~ATTRIBUTES~wordPos(w) = 0 then return "'"w"' is no attribute." help
    if wordpos(w, "ASKIP PROT UNPROT") > 0 then drop = "ASKIP PROT UNPROT"; else if wordpos(w, "BRT NORM DRK") > 0 then drop = "BRT NORM DRK"; else drop = w
    left = ""; do h over has~makeArray(" "); if drop~wordPos(h) = 0 then left = left h; end
    has = left~strip; if \off then if wordpos(w, "ASKIP PROT UNPROT") > 0 then has = (w has)~strip; else has = (has w)~strip
  end
  if f~isConstant & has \== "" then do; k = 0; do w over .array~of("ASKIP", "PROT", "UNPROT"); if has~wordPos(w) > 0 then k = 1; end; if k = 0 then has = "ASKIP" has; end      -- (BMS: without it UNPROT)
  call bmsAttributes f, has
  if f~name \== "" then f~usage = word("B O", 1 + self~protects(f))
  f~shift = word("N", 1 + \f~hasWord("ATTRB", "NUM"))
  return ""

/* ---- the form's controls ---- */
::method fromControl
  use strict arg c, name, old = .nil
  opts = c~prop("opts")~upper; w = c~w % self~CELLW
  select case c~type
    when "STATIC", "PUSHBUTTON" then do
      f = .ScreenField~new; f~text = c~prop("text")~changeStr("&&", "01"x)~changeStr("&", "")~changeStr("01"x, "&")~strip("T")
      if f~text == "" then return "it has no text"
      f~digits = f~text~length
      if old \== .nil then if old~isConstant then do; f~entries = old~entries; f~comments = old~comments; end
      return f
    end
    when "EDIT" then do
      if opts~wordPos("MULTILINE") > 0 then return "a field of several lines is not modelled"
      if w < 1 then return "it is narrower than one character"
      f = old; if f == .nil then f = .ScreenField~new(name~changeStr("_", "#")~left(7)~strip)      -- (a control has no #, BMS has no _)
      f~digits = w; if f~text~length > w then f~text = f~text~left(w)
      shut = opts~wordPos("READONLY") > 0
      if old == .nil then do
        a = word("UNPROT ASKIP", 1 + shut)
        if \shut & opts~wordPos("NUMBER") > 0 then a = a "NUM"
        if \shut & opts~wordPos("PASSWORD") > 0 then a = a "DRK"
        call bmsAttributes f, a
      end
      else if shut \= self~protects(f) then why = self~setField(f, word("UNPROT ASKIP", 1 + shut))
      f~usage = word("B O", 1 + shut); f~shift = word("N", 1 + \f~hasWord("ATTRB", "NUM"))
      return f
    end
    otherwise return "a 3270 has nothing like" c~type
  end
::method toControl
  use strict arg file, record, f
  n = self~cells(f); if f~row = 0 | n = 0 then return .nil
  if f~isConstant then do; if f~text~strip == "" then return .nil; return .array~of("STATIC", f~text~changeStr("&", "&&"), "", n); end
  if \f~inputCapable then return .array~of("EDIT", "", "READONLY", n)
  o = ""; if f~hasWord("ATTRB", "DRK") then o = "PASSWORD"
  if f~hasWord("ATTRB", "NUM") then o = o "NUMBER"
  return .array~of("EDIT", "", o~strip, n)
::method finishRecord                      -- (every key of a 3270 comes in: there is nothing to declare)
  use strict arg file, record

/* ---- the screen as a 3270 takes it ----
   pieces: .Array of .Array(address of the attribute from 0, its bytes, field or .nil, text), in the order of the screen */
::method pieces
  use strict arg file, record, values = .nil
  out = .array~new; placed = self~inOrder(file, record)
  do i = 1 to placed~items
    f = placed[i]; p = self~place(file, f~row, f~column) - 1
    t = f~text; if values \== .nil & f~name \== "" then if values[f~name] \== .nil then t = values[f~name]
    out~append(.array~of(p, self~attribute(f), f, t~left(self~cells(f))))
    if self~stopper(file, placed, i) > 0 then out~append(.array~of(p + 1 + self~cells(f), "1DF0"x, .nil, ""))
  end
  return out
::method attribute                         -- the order and bytes that begin a field
  use strict arg f
  v = 0
  if self~protects(f) then v = 32
  if f~hasWord("ATTRB", "NUM") | f~hasWord("ATTRB", "ASKIP") | f~entry("ATTRB") == .nil | (f~isConstant & v = 32 & \f~hasWord("ATTRB", "PROT")) then v += 16
  if f~hasWord("ATTRB", "BRT") then v += 8; else if f~hasWord("ATTRB", "DRK") then v += 12; else if f~hasWord("ATTRB", "DET") then v += 4
  if f~hasWord("ATTRB", "FSET") then v += 1
  b = bmsSixBits(v); more = ""; n = 1
  c = self~COLOURS~wordPos(f~valueOf("COLOR")~upper); if c > 0 & f~valueOf("COLOR") \== "" then do; more = more || "42"x || d2c(240 + c); n += 1; end
  h = wordpos(f~valueOf("HILIGHT")~upper, "BLINK REVERSE - UNDERLINE"); if h > 0 & f~valueOf("HILIGHT") \== "" then do; more = more || "41"x || d2c(240 + h); n += 1; end
  if more == "" then return "1D"x || b
  return "29"x || d2c(n) || "C0"x || b || more
::method cursorField                       -- where the cursor starts: ATTRB=IC, else the first entry field; .nil
  use strict arg file, record
  ic = .nil; first = .nil
  do f over self~inOrder(file, record); if f~hasWord("ATTRB", "IC") then ic = f; if first == .nil & f~inputCapable then first = f; end
  if ic \== .nil then return ic
  return first
::method address class                     -- SBA's two bytes, 12 bits
  use strict arg p
  return bmsSixBits(p % 64) || bmsSixBits(p // 64)
::method stream                            -- ERASE/WRITE, keyboard free, marks off
  use strict arg file, record, values = .nil
  s = "F5C3"x; cur = self~cursorField(file, record)
  do p over self~pieces(file, record, values)
    s = s || "11"x || self~class~address(p[1]) || p[2]
    if p[3] \== .nil then do; if p[3] == cur then s = s || "13"x; if p[4]~strip \== "" then s = s || dspfToEbcdic(p[4]~strip("T")); end
  end
  return s

/* the Terminal Machine's 3270 (code: ChatGPT) reads the stream: "" or what differs */
::method screenOn
  use strict arg machine, file, record, values = .nil
  machine = self~with3270(machine)
  space = machine~findClass("PresentationSpace3270")~new(file~rows, file~columns)
  dec = machine~findClass("DataStream3270")~new(space)
  r = dec~applyHostRecord(self~stream(file, record, values))
  if \r~ok then raise syntax 93.900 array("The Terminal Machine's 3270 refused the screen:" r~code r~detail)
  return .array~of(space, dec)
::method with3270 private                  -- the package of the Terminal Machine that has the 3270, beside the one that was loaded
  expose package
  use strict arg machine
  if var("PACKAGE") then return package
  if machine~findClass("PresentationSpace3270") \== .nil then package = machine
  else package = .context~package~loadPackage(filespec("location", machine~name)"DataStream3270.cls")
  return package
::method wireCheck
  use strict arg machine, file, record
  signal on syntax name no
  space = self~screenOn(machine, file, record)[1]
  signal off syntax
  got = self~textOf(machine, space)
  want = .array~new; do i = 1 to file~rows; want~append(copies(" ", file~columns)); end
  inputs = 0
  do f over record~fields
    if f~inputCapable then inputs += 1
    if f~hasWord("ATTRB", "DRK") then iterate
    p = self~place(file, f~row, f~column)
    do k = 1 to f~text~length; q = p + k - 1; r = q % file~columns + 1; want[r] = want[r]~overlay(f~text~substr(k, 1), q // file~columns + 1); end
  end
  do i = 1 to file~rows; if got[i] \== want[i] then return "Line" i "differs: the 3270 shows '"got[i]~strip("T")"', the design '"want[i]~strip("T")"'."; end
  n = 0
  do x over space~fields
    if x~protected then iterate
    n += 1; q = (x~address + 1) // (file~rows * file~columns); found = .nil
    do f over record~fields; if f~inputCapable then if self~place(file, f~row, f~column) = q then found = f; end
    if found == .nil then return "The 3270 has an entry field at" q "that the design does not."
    if space~fieldDataBytes(x)~length \= self~cells(found) then return found~label "has" space~fieldDataBytes(x)~length "cells on the 3270 and" self~cells(found) "here."
    if x~numeric \= found~hasWord("ATTRB", "NUM") then return found~label "is numeric on one and not on the other."
  end
  if n \= inputs then return "The 3270 has" n "entry fields; the map has" inputs"."
  return ""
no:
  return condition("O")~message
::method textOf                            -- the screen as lines; nulls, attributes and what is dark are blanks
  use strict arg machine, space
  t = space~text(self~with3270(machine)~findClass("CodePage3270Registry")~forName("37"))~translate(" ", "00"x)~makeArray("0a"x)
  out = .array~new; do i = 1 to space~rows; l = t[i]; if l == .nil then l = ""; out~append(l~left(space~columns)); end
  return out
::method tryOut                            -- NAME=text; NAME=text; KEY -> .Array(status, the screen and what the program gets)
  use strict arg machine, file, record, input
  signal on syntax name no
  pair = self~screenOn(machine, file, record); space = pair[1]; dec = pair[2]
  signal off syntax
  cp = self~with3270(machine)~findClass("CodePage3270Registry")~forName("37"); key = "ENTER"
  do part over input~makeArray(";")
    if part~strip == "" then iterate
    if part~pos("=") = 0 then do; key = part~strip~upper; if key~left(1) == "F" then key = "P"key; iterate; end
    parse var part name "=" v; v = v~strip; f = record~field(name~strip)
    if f == .nil then return .array~of("The map" record~name "has no field" name~strip~upper".", "")
    if \f~inputCapable then return .array~of(f~name "takes no input.", "")
    if v~length > self~cells(f) then return .array~of(f~name "has" self~cells(f) "places, and that has" v~length "characters.", "")
    if f~shift == "N" & v~verify("0123456789.- ") > 0 then return .array~of(f~name "is numeric (NUM): digits, period and minus only.", "")
    r = space~setInputTextAt(f~row, f~column, v, cp)
    if \r~ok then return .array~of("The 3270 refused it:" r~code r~detail, "")
  end
  codes = "ENTER CLEAR PA1 PA2 PA3"; if codes~wordPos(key) = 0 & \(key~left(2) == "PF" & key~substr(3)~datatype("W")) then return .array~of(key "is not a key of a 3270.", "")
  if key~left(2) == "PF" then if key~substr(3) < 1 | key~substr(3) > 24 then return .array~of(key "is not a key of a 3270.", "")
  out = .array~new; i = 0; do l over self~textOf(machine, space); i += 1; out~append(i~right(2) l~strip("T")); end
  out~append(""); out~append("The program gets" key "and:")
  if wordpos(key, "CLEAR PA1 PA2 PA3") > 0 then out~append("  nothing else: these keys bring no fields")
  else do f over record~fields
    if \f~inputCapable then iterate
    x = space~fieldAt(self~place(file, f~row, f~column)); if \x~modified then iterate
    v = space~fieldText(x, cp)~translate(" ", "00"x)~strip("T"); if f~hasWord("ATTRB", "DRK") then v = copies("*", v~length)
    out~append("  *" f~name~left(8) "'"v"'")
  end
  return .array~of(record~name "worked on the 3270 of the Terminal Machine, key" key".", out~makeString("L", "0a"x))
no:
  return .array~of(condition("O")~message, "")

/* ---- helpers ---- */
::routine bmsSixBits                       -- the 3270's table of printable bytes for six bits
  use strict arg v
  return "40C1C2C3C4C5C6C7C8C94A4B4C4D4E4F50D1D2D3D4D5D6D7D8D95A5B5C5D5E5F6061E2E3E4E5E6E7E8E96A6B6C6D6E6FF0F1F2F3F4F5F6F7F8F97A7B7C7D7E7F"x~subChar(v + 1)
::routine bmsAttributes
  use strict arg f, words
  kept = .array~new
  do e over f~entries; if \e~text~upper~abbrev("ATTRB(") then kept~append(e); end
  if words \== "" then kept~insert(.ScreenEntry~new("ATTRB("words")"), .nil)
  f~entries = kept
::routine bmsRefuse
  use strict arg n, text
  raise syntax 93.900 array("Line" n":" text".")
::routine bmsName
  use strict arg out, name, what
  if name == "" then why = "it has no name"
  else if name~length > 7 then why = "the name has" name~length "characters; 7 are the most, BMS adds one"
  else if name~verify("ABCDEFGHIJKLMNOPQRSTUVWXYZ$#@0123456789") > 0 | name~left(1)~datatype("W") then why = "a name has letters, digits, $, # and @, and begins with no digit"
  else return
  out~append(.ScreenProblem~new("ERROR", name, what":" why))
::routine bmsStatements                    -- card images -> "line|statement", continuations (column 72) put together
  use strict arg lines
  out = .array~new; open = ""; from = 0; n = 0
  do l over lines
    n += 1; card = l~left(72)
    if open \== "" then do; if card~left(15) \= "" then call bmsRefuse n, "a continuation line begins in column 16"; text = open || card~substr(16, 56); end
    else do; if l~strip == "" then iterate; if l~left(1) == "*" then do; out~append(n"|"l~strip("T")); iterate; end; text = card~left(71); from = n; end
    if card~substr(72, 1) \== " " then do; if bmsQuotes(text) then open = text; else open = text~strip("T"); iterate; end
    open = ""; out~append(from"|"text)
  end
  if open \== "" then call bmsRefuse n, "the last line is continued, and nothing follows"
  return out
::routine bmsQuotes                        -- is an apostrophe open at the end?
  use strict arg t
  return t~countStr("'") // 2 = 1
::routine bmsOperands                      -- A=(1,2),B='x, y' comment -> A=(1,2) and B='x, y'
  use strict arg n, t
  out = .array~new; t = t~strip("L"); depth = 0; quote = .false; one = ""
  do i = 1 to t~length
    c = t~subChar(i)
    select
      when c == "'" then do; quote = \quote; one = one || c; end
      when quote then one = one || c
      when c == " " then leave
      when c == "(" then do; depth += 1; one = one || c; end
      when c == ")" then do; depth -= 1; one = one || c; end
      when c == "," & depth = 0 then do; if one \== "" then out~append(one); one = ""; end
      otherwise one = one || c
    end
  end
  if quote then call bmsRefuse n, "a text has no closing apostrophe"
  if depth \= 0 then call bmsRefuse n, "a bracket is not closed"
  if one \== "" then out~append(one)
  return out
::routine bmsValue
  use strict arg ops, keyword
  do o over ops; parse var o k "=" v; if k~upper == keyword then return v; end
  return ""
::routine bmsPut                           -- a macro call on as many cards as it needs
  use strict arg out, label, op, operands
  line = label~left(8) op" "; line = line~left(16)
  if op~length > 6 then line = label~left(8) op" "
  col = line~length; n = operands~items
  do i = 1 to n
    o = operands[i]; if i < n then o = o","
    if line~length + o~length > 71 & line~strip \== "" & line~length > 15 & line~length > col then do; out~append(line~left(71)"X"); line = copies(" ", 15); col = 15; end
    do while line~length + o~length > 71                                    -- (only a text is that long: it goes on in column 16)
      k = 71 - line~length; out~append(line || o~left(k)"X"); line = copies(" ", 15); o = o~substr(k + 1)
    end
    line = line || o
  end
  out~append(line~strip("T"))
::requires "Dspf5250Target.cls"
