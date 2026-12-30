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

/* CicsScript.cls -- (v0.89) a transaction's script: its maps (BMS), programs
   (COBOL with EXEC CICS), files and transactions, then what a person types and
   what must be on the screen.  The form is that of the screen designer's
   Kicks.rex (lane screen-designer), so one script serves both systems:

     job FILE.jcl            IDCAMS cards that define and fill a VSAM file
     map FILE.bms            program FILE.cob       the file's name is the name there
     file DDNAME DATASET     transaction ID PROGRAM
     screen MAP              the map whose fields the lines behind it name
     enter ID                send NAME=text; NAME=text; KEY
     shows TEXT              shows not TEXT         refused TEXT

   The files are documents of the project.  A system (CicsSystem) is asked the
   same things whatever it is: CicsOs4.cls is AlchemyOS4, CicsMvs.cls is KICKS
   on AlchemyOS3xx.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class CicsStep public
::attribute line                           -- in the script, from 1
::attribute at                             -- where it begins in the text, from 1
::attribute size
::attribute verb
::attribute rest
::attribute state                          -- "" not done, OK, WRONG
::attribute said                           -- why it is wrong
::method init
  use strict arg line, at, text
  self~line = line; self~at = at; self~size = text~length; self~state = ""; self~said = ""
  parse value text~translate(" ", "09"x)~strip with verb rest
  self~verb = verb~lower; self~rest = rest~strip
::method text
  return (self~verb self~rest)~strip

::class CicsScript public
::attribute steps get
::attribute screen get                     -- the last one, an .array of lines
::constant MAKES "job map program file transaction"
::constant TALKS "screen enter send shows refused"
::method init
  expose steps files screen
  use strict arg text, files               -- files: a .directory, the file's name in capitals -> its lines
  steps = .array~new; screen = .array~new; at = 1; n = 0
  do l over text~changeStr("0d"x, "")~makeArray("0a"x)
    n += 1
    if l~strip \== "" & l~strip~left(1) \== "#" then steps~append(.CicsStep~new(n, at, l))
    at += l~length + 1
  end
::method transactions                      -- the ids, in capitals
  expose steps
  out = .array~new
  do s over steps; if s~verb == "transaction" then out~append(s~rest~word(1)~upper); end
  return out
::method missing                           -- the first step that cannot be: .nil when all can
  expose steps files
  talk = .false; maps = .set~new
  do s over steps
    select case s~verb
      when "job", "map", "program" then do
        lines = files[s~rest~upper]
        if lines == .nil then return self~wrong(s, "noFile", s~rest)
        if s~verb == "map" then do m over cicsMapNames(lines); maps~put(m); end
      end
      when "file", "transaction" then if s~rest~words \= 2 then return self~wrong(s, "twoWords", s~verb)
      when "screen" then if \maps~hasIndex(s~rest~upper) then return self~wrong(s, "noMap", s~rest)
      when "enter", "shows", "refused" then if s~rest == "" then return self~wrong(s, "whatFor", s~verb)
      when "send" then nop
      otherwise return self~wrong(s, "noVerb", s~verb)
    end
    if self~MAKES~wordPos(s~verb) > 0 & talk then return self~wrong(s, "tooLate", s~verb)
    if self~TALKS~wordPos(s~verb) > 0 then talk = .true
  end
  return .nil
::method wrong private
  use strict arg s, key, word
  s~state = "WRONG"; s~said = key || "09"x || word
  return s
::method setUp                             -- the steps before the terminal, and its start; the step that failed, or .nil
  expose steps files
  use strict arg system
  do s over steps
    if self~MAKES~wordPos(s~verb) = 0 then leave
    lines = .nil; name = s~rest
    if wordPos(s~verb, "job map program") > 0 then do; lines = files[name~upper]; name = cicsBare(name); end
    s~said = system~setUp(s~verb, name, lines)
    s~state = "OK"
    if s~said \== "" then do; s~state = "WRONG"; return s; end
  end
  system~start
  return .nil
::method talk                              -- the steps at the terminal; the first that failed, or .nil
  expose steps screen
  use strict arg system
  why = ""
  do s over steps
    ok = .true; t = s~rest
    select case s~verb
      when "screen" then s~said = system~fields(t~upper)
      when "enter" then do; why = system~enter(t); s~said = why; screen = system~rows; end
      when "send" then do; why = system~send(t); screen = system~rows; end
      when "shows" then do
        want = .true
        if t~word(1) == "not" then do; want = .false; t = t~subWord(2); end
        ok = cicsHas(screen, t) == want
      end
      when "refused" then do; ok = why \== "" & why~pos(t) > 0; if \ok then s~said = why; if ok then why = ""; end
      otherwise iterate
    end
    if s~verb == "send" & why \== "" then do   -- (refused: right when the script says so behind it)
      k = steps~index(s) + 1
      if k > steps~items then ok = .false; else ok = steps[k]~verb == "refused"
      if \ok then s~said = why
    end
    else if s~said \== "" then ok = .false
    s~state = "OK"
    if \ok then do; s~state = "WRONG"; return s; end
  end
  return .nil

/* ---- what both systems answer.  "" means: done; anything else is why not ---- */
::class CicsSystem public
::method setUp abstract                    -- verb, name (for file and transaction: two words), lines
::method start abstract                    -- the region and a terminal
::method fields abstract                   -- the map whose fields are named from here on
::method enter abstract                    -- a transaction's id, on an empty screen
::method send abstract                     -- NAME=text; NAME=text; KEY
::method rows abstract                     -- the screen, 24 lines
::method close abstract
::method notes                             -- what was done to the sources on their way there: .array of lines
  return .array~new

/* ---- */
::routine cicsBare public                  -- SHOPSET.bms -> SHOPSET
  use strict arg file
  if file~pos(".") > 1 then file = file~left(file~pos(".") - 1)
  return file~strip~upper
::routine cicsMapNames public              -- the maps of a map set
  use strict arg lines
  out = .array~new
  do l over lines
    if l~left(1) == "*" then iterate
    if l~left(1) \== " " & l~word(2)~upper == "DFHMDI" then out~append(l~word(1)~upper)
  end
  return out
::routine cicsHas public                   -- is TEXT on the screen?  An entry field's empty places may be drawn as _
  use strict arg rows, text
  t = text~translate(" ", "_")
  do r over rows; if r~translate(" ", "_")~pos(t) > 0 then return .true; end
  return .false
