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

/* MachineInterfaceEngine.cls -- the estate's own RPG III, RPG IV and CL, on its
   emulator of the AS/400 platform's Machine Interface (oorexx_asm_machine).
   Its files are used as they are.
   Architecture: Tom Dyer.  Code of this file: Claude (Opus 5.6).  Engine:
   Claude (Opus 5.6, Fable 5.2).                                              */

::requires "RpgEngine.cls"
::requires "OodPluginViews.cls"

::class MachineInterfaceEngine public subclass RpgEngine
::method id
  return "ibm-mi"
::method languages
  return "rpg rpgle clp cbl"
::method title
  if self~used == "" then return "Machine Interface emulator"
  return "Machine Interface emulator ("self~used~substr(self~used~lastPos("-") + 1)")"
::method unavailable
  expose engine used
  if var("ENGINE") then return ""
  do p over self~packages~makeArray(" ")
    f = miEstate(self~host, p)
    if f == "" then iterate
    signal on syntax name no
    engine = .context~package~loadPackage(f)
    used = p
    return ""
  end
  return "none of" self~packages "is here"
no:
  return condition("O")~message
::method used                              -- the package it runs on, "" before the first time
  expose used
  if var("USED") then return used
  return ""
::method cls private
  expose engine
  use strict arg name
  return engine~findClass(name)
::method translate private                 -- the program as source of the Machine Interface
  expose engine
  use strict arg unit
  chip = word("ibm-rpg ibm-rpgle ibm-cl ibm-cobol", wordpos(unit~dialect, "rpg rpgle clp cbl"))
  if unit~dialect == "cbl" then if \self~cls("IbmLanguages")~isLanguage(chip) then do; t = "this version of oorexx_asm_machine has no COBOL; it is there since dev49"; raise syntax 93.900 array(t); end
  return self~cls("IbmLanguages")~translate(unit~lines, chip)
::method build private
  use strict arg unit
  return self~cls("AsmMachines")~build("ibm-mi", self~translate(unit))
::method check
  use strict arg unit
  why = self~unavailable
  if why \== "" then return self~gone(why)
  source = .nil
  signal on syntax name refused
  source = self~translate(unit)
  ignore = self~cls("AsmMachines")~build("ibm-mi", source)
  return .RpgResult~new("OK")
refused:
  return self~refusal(unit, self~faultOf(condition("O")), source)
::method run
  use strict arg unit, limit = 400000, workstation = .nil
  why = self~unavailable
  if why \== "" then return self~gone(why)
  source = .nil
  signal on syntax name refused
  source = self~translate(unit)
  m = self~cls("AsmMachines")~build("ibm-mi", source)
  signal off syntax
  if workstation \== .nil & m~environment~hasMethod("WORKSTATION=") then m~environment~workstation = workstation
  else workstation = .nil
  if workstation \== .nil & m~environment~hasMethod("GRAPHICS=") then if workstation~hasMethod("GRAPHICS") then m~environment~graphics = workstation~graphics
  return self~outcome(m, unit, workstation, limit)
refused:
  return self~refusal(unit, self~faultOf(condition("O")), source)
::method resume                            -- on from where the program waited
  use strict arg ran, limit = 400000
  m = ran~session~machine
  ran~session~settle
  return self~outcome(m, ran~unit, ran~workstation, limit)
::method outcome private
  use strict arg m, unit, workstation, limit
  how = m~run(limit)
  r = .RpgResult~new("RAN")
  s = .MachineInterfaceSession~new(m, unit)
  waits = .false
  if how == "REFUSED" & workstation \== .nil then waits = workstation~waiting \== .nil
  select
    when waits then do
      r = .RpgResult~new("WAITING")
      r~message = workstation~waiting~name
    end
    when how == "REFUSED" then r = self~refusal(unit, m~fault, m~program~source)
    when how == "STEP_LIMIT" then do
      r = .RpgResult~new("LIMIT")
      r~code = "STEP_LIMIT"; r~message = "it had not ended after" limit "instructions"
    end
    otherwise nop
  end
  r~session = s; r~unit = unit; r~workstation = workstation
  if r~status == "LIMIT" | waits then do; w = s~statement; r~member = w[1]; r~line = w[2]; end
  r~steps = m~steps
  r~output = rpgOutput(m)
  return r
::method gone private
  use strict arg why
  r = .RpgResult~new("UNAVAILABLE"); r~message = why
  return r
::method faultOf private
  expose engine
  use strict arg c
  a = c~additional
  if a~isA(.array) then if a~items > 0 then if a[1]~hasMethod("CODE") & a[1]~hasMethod("HINT") then return a[1]
  d = .directory~new
  d~code = "ENGINE_FAILED"; d~message = "the engine itself failed:" c~message "(" || c~code || ")"; d~hint = "This is a defect of the engine, not of the program."; d~line = 0
  return d
::method refusal private                   -- a fault, with the line the person wrote
  use strict arg unit, f, source
  r = .RpgResult~new("REFUSED")
  r~code = f~code; r~message = f~message; r~hint = f~hint
  n = f~line
  if source~isA(.array) then n = miLine(source, n)                       -- (its line is one of the translation)
  w = unit~whereIs(n)
  r~member = w[1]; r~line = w[2]
  return r

/* The run, to go through statement by statement, either way. */
::class MachineInterfaceSession public
::attribute machine get
::method init
  expose machine unit source
  use strict arg machine, unit
  source = machine~program~source
::method at private                        -- the line of the one source whose statement begins here, 0: inside one
  expose machine source
  n = machine~program~lineAt(machine~cpu~pc)
  if n = 0 then return 0
  return miMark(source[n])
::method atEnd                             -- as far as it has run, not stepped back
  expose machine
  return machine~steps = machine~recordedSteps
::method statement                         -- .Array(member, line) of the statement the program stands in
  expose machine unit source
  return unit~whereIs(miLine(source, machine~program~lineAt(machine~cpu~pc)))
::method settle                            -- a refused step changed nothing: the machine stands before it again
  expose machine
  if machine~status == "REFUSED" then ignore = machine~back
::method ended
  expose machine
  return machine~status \== "READY"
::method start                             -- back to the first statement; .false when the tape does not reach so far
  expose machine
  ok = machine~goTo(max(0, machine~oldestStep - 1))
  if self~at = 0 then self~forward
  return ok & machine~oldestStep <= 1
::method forward                           -- to where the next statement begins
  expose machine
  moved = .false
  self~settle
  do forever
    if machine~steps < machine~recordedSteps then ok = machine~forward
    else ok = machine~step
    if \ok then return moved
    moved = .true
    if machine~status \== "READY" then return .true
    if self~at > 0 then return .true
  end
::method back
  expose machine
  self~settle
  do forever
    if machine~steps < machine~oldestStep then return .false
    if \machine~back then return .false
    if self~at > 0 then return .true
  end
::method output
  expose machine
  return rpgOutput(machine)
::method values                            -- .Array of .Array(name, type, value) of the program it stands in
  expose machine source
  out = .array~new
  n = machine~program~lineAt(machine~cpu~pc)
  if n = 0 then n = 1
  first = 1; name = ""
  do i = n to 1 by -1
    if source[i]~pos("QPRCRTPG:") > 0 then do; first = i; parse value source[i] with "QPRCRTPG:" name .; leave; end
  end
  names = machine~program~symbols
  do i = first + 1 to source~items
    l = source[i]
    if l~pos("QPRCRTPG:") > 0 then leave
    parse var l "DCL DD" f type rest
    if f == "" | f~left(1) == "." | f~pos("(") > 0 then iterate
    a = names[f]; if a == .nil then a = names[name":"f]
    if a == .nil then iterate
    out~append(.array~of(f, type, self~valueAt(a, type)))
  end
  return out
::method valueAt private
  expose machine
  use strict arg a, type
  parse var type kind "(" d "," p ")"
  if p == "" then parse var type kind "(" d ")"
  if p == "" then p = 0
  if \d~datatype("W") then return "?"
  select case kind
    when "PKD" then n = d % 2 + 1
    otherwise n = d
  end
  m = machine~memory~peek(a, n)
  v = m~left(n)
  if m~substr(n + 1, n)~pos("0") > 0 then return "(never set)"
  numeric digits 40
  select case kind
    when "CHAR" then return "'" || rpgAscii(v)~strip("T") || "'"
    when "BIN" then return rpgPoint(c2d(v, n), p)
    when "PKD" then do
      h = c2x(v); s = h~right(1); h = h~left(h~length - 1)
      if \h~datatype("W") then return "X'"c2x(v)"' (no number)"
      if s == "D" | s == "B" then h = "-"h
      return rpgPoint(h + 0, p)
    end
    when "ZND" then do
      h = c2x(v); t = ""
      do i = 2 to h~length by 2; t = t || h~substr(i, 1); end
      if \t~datatype("W") then return "X'"h"' (no number)"
      if h~substr(h~length - 1, 1) == "D" then t = "-"t
      return rpgPoint(t + 0, p)
    end
    otherwise return "X'"c2x(v)"'"
  end

::routine miEstate
  use strict arg host, p
  signal on syntax name none
  return oodEstateUse(host, .array~of(p"/src"), "AsmMachines.cls")
none:
  return ""
::routine rpgPoint
  use strict arg n, p
  numeric digits 40
  if p = 0 then return n
  return format(n / 10 ** p, , p)~strip
::routine rpgAscii
  use strict arg v
  ebcdic = "405A7F7B5B6C507D4D5D5C4E6B604B61F0F1F2F3F4F5F6F7F8F97A5E4C7E6E6F7CC1C2C3C4C5C6C7C8C9D1D2D3D4D5D6D7D8D9E2E3E4E5E6E7E8E9BAE0BBB06D79818283848586878889919293949596979899A2A3A4A5A6A7A8A9C04FD0A1"x
  return v~translate(xrange("20"x, "7E"x), ebcdic, ".")
::routine rpgOutput
  use strict arg m
  out = m~environment~output~changeStr("0D"x, "")
  a = out~makeArray("0a"x)
  return a
/* The translation says which statement an instruction came from in a comment
   at the end of its line: the number is that of the line in the one source. */
::routine miMark
  use strict arg l
  p = l~lastPos("/*"); if p = 0 then return 0
  if l~strip("T")~right(2) \== "*/" then return 0
  w = l~substr(p + 2)~strip~word(1)
  if w~datatype("W") then return w
  return 0
::routine miLine
  use strict arg source, n
  if \n~datatype("W") then return 0
  do i = min(n, source~items) to 1 by -1
    if source[i]~pos("QPRCRTPG:") > 0 then return 0
    k = miMark(source[i])
    if k > 0 then return k
  end
  return 0
