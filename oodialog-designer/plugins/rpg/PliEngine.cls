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

/* PliEngine.cls -- PL/I members, on the estate's PL/I interpreter
   (oorexx_pl1_interpreter, lane rexxmas-pl1), in its PL/I (F) flavour, the
   compiler of MVS.  Its files are used as they are.  Step goes through its
   PlBench, which runs the program again to the statement wanted.
   Architecture: Tom Dyer.  Code of this file: Claude (Sonnet 5.6).  The
   interpreter: the rexxmas-pl1 lane.                                        */

::requires "RpgEngine.cls"
::requires "OodPluginViews.cls"

::class PliEngine public subclass RpgEngine
::method id
  return "rexxmas-pl1"
::method languages
  return "pli"
::method title
  if self~used == "" then return "PL/I interpreter"
  return "PL/I interpreter ("self~used~substr(self~used~lastPos("-") + 1)", PL/I (F) flavour)"
::method unavailable
  expose bench used
  if var("BENCH") then return ""
  do p over self~packages~makeArray(" ")
    f = pliEstate(self~host, p)
    if f == "" then iterate
    signal on syntax name no
    bench = .context~package~loadPackage(f)
    used = p
    return ""
  end
  return "none of" self~packages "is here"
no:
  return condition("O")~message
::method used
  expose used
  if var("USED") then return used
  return ""
::method interpreter private               -- one set up as the MVS compiler reads
  expose bench
  use strict arg limit
  e = bench~findClass("PlEngine")~new
  e~dialect = bench~findClass("PlDialectF")~new
  e~margins = .array~of(2, 72)
  e~maxSteps = limit
  return e
::method check
  use strict arg unit
  why = self~unavailable
  if why \== "" then return self~gone(why)
  x = self~interpreter(1)~check(unit~lines)
  if x["outcome"] == "CHECKED" then return .RpgResult~new("OK")
  return self~refusal(unit, x)
::method run
  expose bench
  use strict arg unit, limit = 400000, workstation = .nil
  why = self~unavailable
  if why \== "" then return self~gone(why)
  e = self~interpreter(limit)
  source = unit~lines~copy
  x = e~run(source)
  if x["outcome"] == "REFUSE" then do
    if x["code"] == "STEP_LIMIT" then do
      r = .RpgResult~new("LIMIT")
      r~code = "STEP_LIMIT"; r~message = "it had not ended after" limit "statements"
      w = unit~whereIs(x["line"]); r~member = w[1]; r~line = w[2]
    end
    else r = self~refusal(unit, x)
  end
  else if x["outcome"] == "RETURN" then r = .RpgResult~new("RAN")
  else r = self~refusal(unit, x)
  -- (a program the parser refused never began: there is nothing to step in)
  if x["steps"] \== .nil then if x["steps"] > 0 then do
    b = bench~findClass("PlBench")~new(e, source)
    r~session = .PliSession~new(b, unit, x)
  end
  r~unit = unit; r~workstation = .nil
  r~steps = 0; if x["steps"] \== .nil then r~steps = x["steps"]
  r~output = .array~new
  if x["output"] \== .nil then r~output = x["output"]~changeStr("0d"x, "")~makeArray("0a"x)
  return r
::method gone private
  use strict arg why
  r = .RpgResult~new("UNAVAILABLE"); r~message = why
  return r
::method refusal private                   -- REFUSE, CONDITION or INTERNAL, with the line the person wrote
  use strict arg unit, x
  r = .RpgResult~new("REFUSED")
  select case x["outcome"]
    when "CONDITION" then do
      r~code = x["name"]; r~message = x["what"]
      r~hint = "The condition was raised and no ON-unit took it."
      if x["oncode"] \== .nil then r~hint = r~hint "ONCODE" x["oncode"]"."
    end
    when "INTERNAL" then do
      r~code = "ENGINE_FAILED"; r~message = x["what"]
      r~hint = "This is a defect of the interpreter, not of the program."
    end
    otherwise r~code = x["code"]; r~message = x["what"]; r~hint = ""
  end
  w = unit~whereIs(x["line"])
  r~member = w[1]; r~line = w[2]
  return r

/* The run, to go through statement by statement, either way. */
::class PliSession public
::method init
  expose bench unit now at line
  use strict arg bench, unit, now
  at = now["steps"]; line = 0
  self~note
::method note private                      -- where it stands, where the result says
  expose now line
  l = now["line"]
  if l \== .nil then if l > 0 then line = l
::method go private
  expose bench now at
  use strict arg n
  now = bench~goto(n)
  at = now["steps"]
  self~note
::method settle
  return
::method atEnd
  return .true
::method ended
  expose now
  return now["outcome"] \== "PAUSED"
::method start
  self~go(0)
  return .true
::method forward
  expose now at
  if self~ended then return .false
  self~go(at + 1)
  return .true
::method back
  expose at
  if at <= 0 then return .false
  self~go(at - 1)
  return .true
::method statement                         -- .Array(member, line); at the end, the program's last line
  expose unit now line
  if now["outcome"] == "RETURN" then return unit~whereIs(unit~lines~items)
  return unit~whereIs(line)
::method output
  expose now
  if now["output"] == .nil then return .array~new
  return now["output"]~changeStr("0d"x, "")~makeArray("0a"x)
::method values                            -- .Array of .Array(name, type, value): the block it stands in, then the main one
  expose now
  out = .array~new; seen = .set~new
  blocks = .array~new
  if now["frames"] \== .nil then do f over now["frames"]; blocks~append(f["vars"]); end
  if now["vars"] \== .nil then blocks~append(now["vars"])
  do b over blocks
    do n over b~allIndexes~sort
      if seen~hasItem(n) then iterate
      seen~put(n)
      out~append(.array~of(n, "", b[n]~string))
    end
  end
  return out

::routine pliEstate
  use strict arg host, p
  signal on syntax name none
  return oodEstateUse(host, .array~of(p"/src"), "PlBench.cls")
none:
  return ""
