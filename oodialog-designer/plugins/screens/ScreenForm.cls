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

/* ScreenForm.cls -- a form of the designer as a character screen, both ways.
   The form carries places, widths and texts; everything only the terminal has
   (edit codes, conditions, keywords, comments) stays in the source, matched by
   name, and is never lost by a change to the form.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "ScreenModel.cls"

::class ScreenForm public inherit ScreenModule
::attribute target
::attribute report                         -- .Array of ScreenProblem from the last toRecord
::method init
  use strict arg target
  self~target = target; self~report = .array~new

::method formName class                    -- a DDS name as a form or control name: # $ @ are none
  use strict arg n
  return n~translate("___", "#$@")
::method sizeOf                            -- "rows columns" of a form of a screen's size, or ""
  use strict arg design
  w = design~getProp("form", "w"); h = design~getProp("form", "h")
  do s over self~target~sizes~makeArray(" ")
    parse var s r "x" c
    if w = c * self~target~CELLW & h = r * self~target~CELLH then return r c
  end
  return ""
::method sizeForm
  use strict arg design, rows, columns
  design~setProp("form", "w", columns * self~target~CELLW)
  design~setProp("form", "h", rows * self~target~CELLH)

/* the form into the file's record of the same name (made when new).  The form
   is moved to whole cells, so what it shows is where the fields are. */
::method toRecord
  use strict arg design, file
  cw = self~target~CELLW; ch = self~target~CELLH
  self~report = .array~new
  size = self~sizeOf(design)
  if size == "" then do
    text = "The form is" design~getProp("form", "w") "by" design~getProp("form", "h") "dialog units; a screen is" self~sizeWords"." "Set its w and h, or make one with New screen."
    raise syntax 93.900 array(text)
  end
  parse var size rows columns
  if file~records~items = 0 then do; file~rows = rows; file~columns = columns; end
  else if file~rows \= rows | file~columns \= columns then raise syntax 93.900 array("The form is" rows"x"columns", the file" file~rows"x"file~columns".")
  if file~columns = 132 & file~records~items = 0 & self~target~id == "as400" then file~entries~append(.ScreenEntry~new("DSPSIZ(27 132 *DS4)"))
  name = design~getProp("form", "name")
  old = .nil
  do r over file~records
    if self~class~formName(r~name)~caselessEquals(name) then old = r
  end
  new = .ScreenRecord~new(name)
  if old \== .nil then do
    new~name = old~name; new~comments = old~comments
    do e over old~entries; new~entries~append(e); end
  end
  used = .identityTable~new
  do c over design~controls
    if c~kind~nonvisual then do
      self~report~append(.ScreenProblem~new("NOTE", c~name, "a" c~type "has no place on the screen: left out"))
      iterate
    end
    col = (c~x / cw)~format(, 0) + 1; row = (c~y / ch)~format(, 0) + 1
    was = self~match(old, c, row, col, used)
    if c~type == "EDIT" then do
      w = max(1, (c~w / cw)~format(, 0)) * cw
      if w \= c~w then design~setGeometry(c~name, c~x, c~y, w, c~h)
    end
    f = self~target~fromControl(c, self~fieldName(c, was), self~copyOf(was))
    if f~isA(.String) then do
      self~report~append(.ScreenProblem~new("ERROR", c~name, f))
      iterate
    end
    if was \== .nil then used[was] = 1
    n = self~target~cells(f)
    if f~isConstant then do                                             -- a text set to the right or the middle of its box
      o = c~prop("opts")~upper; box = (c~w / cw)~format(, 0)
      if box > n & c~type == "STATIC" then do
        if o~wordPos("RIGHT") > 0 then col += box - n
        else if o~wordPos("CENTER") > 0 then col += (box - n) % 2
      end
      if o~wordPos("RIGHT") + o~wordPos("CENTER") > 0 & c~type == "STATIC" then design~setProp(c~name, "opts", (o~changeStr("RIGHT", "")~changeStr("CENTER", ""))~space)
    end
    if col + n - 1 > file~columns then do
      self~report~append(.ScreenProblem~new("ERROR", c~name, "'"c~prop("text")"' runs past the right edge: it begins in column" col "and has" n "characters"))
      iterate
    end
    f~row = row; f~column = col
    design~setGeometry(c~name, (col - 1) * cw, (row - 1) * ch, n * cw, ch)
    new~fields~append(f)
  end
  if old \== .nil then do f over old~fields                              -- what a form cannot show is kept
    if used~hasIndex(f) then iterate
    if self~shown(file, old, f) == .nil then new~fields~append(f)
  end
  self~target~finishRecord(file, new)
  if old == .nil then file~records~append(new)
  else file~records[file~records~index(old)] = new
  return new
::method shown private                     -- the control for a field, .nil when a form cannot show it: no place, or on two lines
  use strict arg file, record, f
  t = self~target~toControl(file, record, f)
  if t \== .nil then if f~column + t[4] - 1 > file~columns then return .nil
  return t
::method sizeWords private
  out = ""
  do s over self~target~sizes~makeArray(" ")
    parse var s r "x" c
    out = out "or" c * self~target~CELLW "by" r * self~target~CELLH "("s")"
  end
  return out~substr(5)
::method fieldName private
  use strict arg c, was
  if was \== .nil then if \was~isConstant then return was~name
  n = c~name~upper
  if n~left(4) == "FLD_" then n = n~substr(5)
  return n
::method match private                     -- the field a control was before
  use strict arg record, c, row, col, used
  if record == .nil then return .nil
  if c~type == "EDIT" then do
    n = c~name; if n~left(4)~caselessEquals("fld_") then n = n~substr(5)
    do f over record~fields
      if \f~isConstant then if self~class~formName(f~name)~caselessEquals(n) then return f
    end
    return .nil
  end
  t = c~prop("text")~changeStr("&&", "01"x)~changeStr("&", "")~changeStr("01"x, "&")~strip("T")
  best = .nil
  do f over record~fields
    if \f~isConstant | used~hasIndex(f) then iterate
    if f~row = row & f~column = col then return f                        -- same place: its text was changed
    if best == .nil & f~text \== "" & f~text == t then best = f          -- same text: it was moved
  end
  return best
::method copyOf private
  use strict arg f
  if f == .nil then return .nil
  g = f~copy
  g~entries = f~entries~copy
  return g

/* a record into a form: its controls placed on the cells, those that are gone
   removed, and the events of those that stay left alone */
::method toForm
  use strict arg file, record, design
  cw = self~target~CELLW; ch = self~target~CELLH
  self~report = .array~new
  self~sizeForm(design, file~rows, file~columns)
  seen = .set~new
  spare = .array~new                                                     -- texts and buttons to use again
  do c over design~controls
    if c~type == "STATIC" | c~type == "PUSHBUTTON" then spare~append(c)
  end
  do f over record~fields
    t = self~shown(file, record, f)
    if t == .nil then do
      if f~row > 0 then self~report~append(.ScreenProblem~new("NOTE", f~label, "it is only in the source: a form cannot show it"))
      iterate
    end
    name = ""
    if f~isConstant then do
      do c over spare
        if c~type == t[1], c~prop("text") == t[2], \seen~hasIndex(c~name~upper) then do; name = c~name; leave; end
      end
    end
    else do
      n = self~class~formName(f~name)
      do c over design~controls
        if c~name~caselessEquals(n) | c~name~caselessEquals("fld_"n) then name = c~name
      end
      if name \== "" then if design~control(name)~type \== t[1] then do; design~removeControl(name); name = ""; end
    end
    if name == "" then do
      name = design~addControl(t[1], 0, 0)
      if \f~isConstant then do
        if self~nameFree(design, n) then design~setProp(name, "name", n)
        else design~setProp(name, "name", "fld_"n)
        name = design~controls~lastItem~name
      end
    end
    if t[2] \== "" then design~setProp(name, "text", t[2])
    if t[1] == "EDIT" then do                                            -- other styles the person chose stay
      keep = ""
      do o over design~control(name)~prop("opts")~makeArray(" ")
        if wordpos(o, "READONLY PASSWORD NUMBER UPPER") = 0 then keep = keep o
      end
      design~setProp(name, "opts", (keep t[3])~space)
    end
    design~setGeometry(name, (f~column - 1) * cw, (f~row - 1) * ch, t[4] * cw, ch)
    seen~put(name~upper)
  end
  gone = .array~new
  do c over design~controls
    if \c~kind~nonvisual & \seen~hasIndex(c~name~upper) then gone~append(c~name)
  end
  do n over gone; design~removeControl(n); end
  return design
::method nameFree private
  use strict arg design, n
  signal on syntax name no
  design~checkName(n, .nil)
  return .true
no:
  return .false
