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

/* RpgTests.cls -- what programs should do, kept beside them as text (NAME.rpgtest):

     test  net pay                a test and its name
     of    PAYROLL                the program it runs
     expect 41.00 hours: 415.00   a line it prints, in order; none: it prints nothing
     value TOTAL = 107            a field when it has ended
     refused DIVIDE_BY_ZERO       it ends in this error
     shows 415.00                 with a screen: that stands on it when the program waits (or has ended)
     send  NAME=Jones; F3         and then this is typed, and the key pressed
     from  kept                   how it came about: kept (from a run here), typed, or real (IBM's own system)

   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                          */

::class RpgTest public
::attribute name
::attribute program
::attribute expect get
::attribute values get                     -- .Array of .Array(field, value)
::attribute refused
::attribute script get                     -- .Array of .Array("shows" | "send", text), in order
::attribute from
::attribute line                           -- where it stands in the document
::attribute said                           -- after a run: PASS, or what differs
::method init
  expose expect values script
  use strict arg name
  script = .array~new; expect = .array~new; values = .array~new
  self~name = name; self~program = ""; self~refused = ""; self~from = "typed"; self~line = 0; self~said = ""
::method play                              -- run, with what is typed at its screens; PASS, or what differs
  expose script
  use strict arg engine, unit, workstation, limit = 400000
  r = engine~run(unit, limit, workstation)
  if r~workstation \== .nil then workstation = r~workstation       -- (a transaction brings its own terminal)
  at = 1
  do while r~status == "WAITING"
    why = self~screenSays(workstation, at)
    if why \== "" then return self~tell(why)
    do while at <= script~items; if script[at][1] == "send" then leave; at += 1; end
    if at > script~items then return self~tell("FAIL: it waits at the screen" workstation~waiting~name", and nothing more is sent")
    why = workstation~answer(script[at][2])
    if why \== "" then return self~tell("FAIL: line '" || script[at][2] || "' cannot be sent:" why)
    at += 1
    r = engine~resume(r, limit)
  end
  if r~status == "RAN" then do
    why = self~screenSays(workstation, at)
    if why \== "" then return self~tell(why)
    do i = at to script~items
      if script[i][1] == "send" then return self~tell("FAIL: it ended before '" || script[i][2] || "' was sent")
    end
  end
  return self~judge(r)
::method tell private
  use strict arg text
  self~said = text
  return text
::method screenSays private
  expose script
  use strict arg workstation, at
  do i = at to script~items
    if script[i][1] == "send" then leave
    if \workstation~shows(script[i][2]) then return "FAIL: the screen does not show '" || script[i][2] || "'"
  end
  return ""
::method judge                             -- an RpgResult against it
  expose expect values
  use strict arg r
  self~said = self~verdict(r)
  return self~said
::method verdict private
  expose expect values
  use strict arg r
  if r~status == "UNAVAILABLE" then return "NOT RUN:" r~message
  if self~refused \== "" then do
    if r~status \== "REFUSED" then return "FAIL: it should end in" self~refused", and it ended well"
    if r~code \== self~refused & r~message~word(1)~strip("T", ":") \== self~refused & r~message~wordPos(self~refused) = 0 then return "FAIL: it should end in" self~refused", and it ended in" r~code r~message
  end
  else if r~status == "REFUSED" then return "FAIL:" r~code "at" r~member "line" r~line":" r~message
  else if r~status == "LIMIT" then return "FAIL:" r~message
  do i = 1 to max(expect~items, r~output~items)
    a = "(nothing)"; b = "(nothing)"
    if i <= expect~items then a = expect[i]
    if i <= r~output~items then b = r~output[i]~strip("T")
    if a \== b then return "FAIL: line" i "should be '" || a || "' and is '" || b || "'"
  end
  if values~items > 0 then do
    if r~session == .nil then return "NOT RUN: this engine shows no fields"
    have = .directory~new
    do v over r~session~values; have[v[1]] = v[3]; end
    do v over values
      h = have[v[1]~upper]
      if h == .nil then return "FAIL: the program has no field" v[1]
      if h \== v[2] then do
        same = .false
        if h~datatype("N") & v[2]~datatype("N") then if h = v[2] then same = .true
        if \same then return "FAIL:" v[1] "should be" v[2] "and is" h
      end
    end
  end
  return "PASS"

::class RpgTests public
::method read class                        -- .Array of RpgTest from a document's text; refused with the line
  use strict arg text
  out = .array~new; t = .nil; n = 0
  do l over text~changeStr("0d"x, "")~makeArray("0a"x)
    n += 1
    if l~strip == "" | l~strip~left(2) == "--" then iterate
    parse var l key rest
    rest = rest~strip("T")
    if key \== "test" & t == .nil then raise syntax 93.900 array("Line" n":" "'"key"' stands before the first test.")
    select case key
      when "test" then do; t = .RpgTest~new(rest~strip); t~line = n; out~append(t); end
      when "of" then t~program = rest~strip~upper
      when "expect" then t~expect~append(rest)
      when "value" then do
        parse var rest f "=" v
        if v == "" then raise syntax 93.900 array("Line" n": a value is FIELD = VALUE.")
        t~values~append(.array~of(f~strip~upper, v~strip))
      end
      when "shows" then t~script~append(.array~of("shows", rest~strip))
      when "send" then t~script~append(.array~of("send", rest~strip))
      when "refused" then t~refused = rest~strip~upper
      when "from" then t~from = rest~strip
      otherwise raise syntax 93.900 array("Line" n": '"key"' is none of test, of, expect, value, shows, send, refused, from.")
    end
  end
  do t over out; if t~program == "" then raise syntax 93.900 array("Line" t~line": the test '"t~name"' names no program (of NAME)."); end
  return out
::method keep class                        -- a run as a test, to be read before it is trusted
  use strict arg name, program, r
  o = .array~of("test" name, "of" program, "from kept")
  if r~status == "REFUSED" then o~append("refused" r~code)
  if r~workstation \== .nil then do h over r~workstation~history; o~append(h[1] h[2]); end
  do l over r~output; o~append(("expect" l)~strip("T")); end
  return o~makeString("L", "0a"x) || "0a"x
