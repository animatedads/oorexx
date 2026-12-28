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

/* ScreenTarget.cls -- the plugin model for screens: what a kind of terminal
   answers so the designer can draw for it.  A new one (3270 BMS, ISPF) is a
   subclass in a file of its own and one line in targets.txt; the view, the
   form's grid and the picture do not change.

     id title sizes          its name; its screens as "24x80 27x132"
     read(name, lines)       a ScreenFile from its source; refused when it holds
                             something not modelled, with the line
     write(file)             the source, .Array of lines
     cells(field)            how many cells the field takes on the screen
     problems(file)          .Array of ScreenProblem
     setField(field, words)  an entry line typed by a person; "" or why not
     fromControl, toControl  what a form's control is on this terminal

   A cell is 4 dialog units wide and 8 high: that is what a dialog unit is.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::requires "ScreenModel.cls"

::class ScreenTarget public inherit ScreenModule
::constant CELLW 4
::constant CELLH 8
::constant NAMEMAX 10                      -- the longest name of a file here
::method extension                         -- of the source document
  return ".dspf"
::method id
  return ""
::method title
  return ""
::method sizes
  return "24x80"
::method read abstract
::method write abstract
::method cells abstract
::method problems abstract
::method setField abstract
::method fromControl abstract
::method toControl abstract

::method expanded                          -- a record as the screen shows it, a list with all the lines of its page
  use strict arg file, record
  return record

/* The screen as text: each field's cells, inputs as underlines, outputs as the
   letter O, digits as 9.  A cell claimed twice is shown as "?". */
::method picture
  use strict arg file, record, ruler = .true
  blank = copies(" ", file~columns)
  lines = .array~new(file~rows)
  do i = 1 to file~rows; lines[i] = blank; end
  do f over self~expanded(file, record)~fields
    if f~row = 0 then iterate
    n = self~cells(f)
    if n = 0 then iterate
    t = self~sample(f, n)
    r = f~row; c = f~column
    do k = 1 to n
      if r > file~rows then leave
      if c < 1 | c > file~columns then leave
      ch = t~substr(k, 1)
      if lines[r]~substr(c, 1) \== " " then ch = "?"
      lines[r] = lines[r]~overlay(ch, c)
      c += 1
      if c > file~columns then do; c = 1; r += 1; end
    end
  end
  if \ruler then return lines
  out = .array~new
  tens = ""
  do i = 1 to file~columns
    if i // 10 = 0 then tens = tens || (i % 10) // 10
    else if i // 5 = 0 then tens = tens || "+"
    else tens = tens || "."
  end
  out~append("   "tens)
  do i = 1 to file~rows; out~append(i~right(2) || " " || lines[i]); end
  return out
::method sample
  use strict arg f, n
  if f~isConstant & f~text \== "" then return f~text~left(n)
  if f~isConstant then return copies("#", n)                              -- (the machine fills it: a date, the user)
  if f~inputCapable then return copies("_", n)
  if f~decimals \== "" then return copies("9", n)
  return copies("O", n)

/* targets.txt: id, the file it is in, its class. */
::class ScreenTargets public inherit ScreenModule
::method load class                        -- a .Directory  ID -> ScreenTarget, from the plugin's folder
  use strict arg folder
  out = .directory~new
  s = .stream~new(folder"/targets.txt")
  if s~query("exists") == "" then raise syntax 93.900 array("There is no" folder"/targets.txt.")
  do l over s~arrayIn
    if l~strip == "" | l~strip~left(2) == "--" then iterate
    parse var l id file cls .
    p = .context~package~loadPackage(folder"/"file)
    c = p~findClass(cls)
    if c == .nil then raise syntax 93.900 array("targets.txt names" cls", which" file "does not have.")
    out[id~upper] = c~new
  end
  s~close
  return out
