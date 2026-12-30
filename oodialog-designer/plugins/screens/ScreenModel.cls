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

/* ScreenModel.cls -- a character screen, whatever machine shows it: a file of
   records, a record's fields, and the cells they take.  Nothing here knows
   DDS, 5250 or ooDialog; a ScreenTarget (ScreenTarget.cls) does.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::class ScreenModule public mixinclass Object
::method module_version class
  return "0.1-dev15"
::method module_lastChanged class
  return "2026-12-27"
::method module_version
  return "0.1-dev15"
::method module_lastChanged
  return "2026-12-27"

/* One thing wrong, or worth knowing: ERROR stops the source being written. */
::class ScreenProblem public inherit ScreenModule
::attribute severity get                   -- ERROR or NOTE
::attribute where get                      -- a field's or record's name
::attribute text get
::method init
  expose severity where text
  use strict arg severity, where, text
::method string
  expose severity where text
  return severity":" where":" text

::class ScreenFile public inherit ScreenModule
::attribute name
::attribute rows
::attribute columns
::attribute records get                    -- .Array of ScreenRecord
::attribute entries get                    -- the target's file-level entries, kept as they were read
::attribute trailer                        -- comment lines after the last entry
::method init
  expose records entries
  use strict arg name, rows = 24, columns = 80
  records = .array~new; entries = .array~new
  self~name = name~upper; self~rows = rows; self~columns = columns; self~trailer = .array~new
::method record                            -- by its name, or .nil
  expose records
  use strict arg n
  do r over records
    if r~name == n~upper then return r
  end
  return .nil

::class ScreenRecord public inherit ScreenModule
::attribute name
::attribute fields get
::attribute entries                        -- .Array of ScreenEntry
::attribute comments                       -- comment lines that stand before it
::method init
  expose fields
  use strict arg name
  fields = .array~new
  self~name = name~upper; self~entries = .array~new; self~comments = .array~new
::method field
  expose fields
  use strict arg n
  do f over fields
    if f~name \== "", f~name == n~upper then return f
  end
  return .nil

::method hasKeyword                        -- at the record's own level
  use strict arg keyword
  do e over self~entries
    if e~text~upper == keyword | e~text~upper~abbrev(keyword"(") then return .true
  end
  return .false

/* A keyword entry as the source has it: its condition and its text. */
::class ScreenEntry public inherit ScreenModule
::attribute condition                      -- the target's own columns, verbatim ("" none)
::attribute text
::method init
  use strict arg text, condition = ""
  self~text = text; self~condition = condition

::class ScreenField public inherit ScreenModule
::attribute name                           -- "" a constant
::attribute row                            -- 0: it has no place (hidden, message, program-to-system)
::attribute column
::attribute digits                         -- the program's length
::attribute decimals                       -- "" characters
::attribute shift                          -- the target's type or keyboard shift
::attribute usage                          -- O I B H M P; "" for a constant
::attribute text                           -- a constant's text
::attribute condition
::attribute entries
::attribute comments
::attribute reference                      -- it takes its length from another file
::method init
  use strict arg name = ""
  self~name = name~upper; self~row = 0; self~column = 0; self~digits = 0; self~decimals = ""; self~shift = ""
  self~usage = ""; self~text = ""; self~condition = ""; self~reference = .false
  self~entries = .array~new; self~comments = .array~new
::method isConstant
  return self~name == ""
::method inputCapable
  return self~usage == "I" | self~usage == "B"
::method label                             -- how a person is told which one
  if self~name \== "" then return self~name
  if self~text == "" then if self~entries~items > 0 then return self~entries[1]~text       -- DATE, TIME, SYSNAME...
  return "'"self~text"'"
::method entry                             -- the first keyword entry of that name, its value in brackets; .nil: none
  use strict arg keyword
  do e over self~entries
    if e~text~upper == keyword | e~text~upper~abbrev(keyword"(") then return e
  end
  return .nil
::method valueOf                           -- what stands in a keyword's brackets, "" without it
  use strict arg keyword
  e = self~entry(keyword)
  if e == .nil then return ""
  parse value e~text with "(" v
  if v == "" then return ""
  return v~left(v~length - 1)~strip
::method hasWord                           -- a word in the brackets of any entry of that keyword
  use strict arg keyword, word
  do e over self~entries
    if e~text~upper~abbrev(keyword"(") then do
      parse value e~text~upper with "(" v ")"
      if v~wordPos(word) > 0 then return .true
    end
  end
  return .false
