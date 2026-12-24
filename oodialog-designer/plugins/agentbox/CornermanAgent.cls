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

/* CornermanAgent.cls -- the agent box's adapter for the estate's Cornerman
   Code-Assist (oorexx_cornerman_code_assist: architecture Tom Dyer, code
   ChatGPT).  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   Not a language model: it reads the program the design writes into
   Code-Assist's index and says, from that index, where the open method is
   defined and what uses it (what a change could break).  That is the
   estate's rule for every coding agent, asked of the estate before code is
   written; so the box asks it first, by default, and gives what it found to
   the agent as evidence.  Chosen on its own, its evidence is the answer.

   Through Code-Assist's trusted local CLI, bin/code-assist, which sets its
   own REXX_PATH (POSIX shell; not on Windows):
     code-assist scan FOLDER form form-line 1 form:1 SHARD
     code-assist query MANIFEST lookup form.Class.method 5
     code-assist query MANIFEST impact form.Class.method 20 2
   Its answers are KEY=VALUE lines in blocks headed TARGET, EVIDENCE n and
   NESTED ...  Only ooRexx is indexed; dynamic dispatch is not, and the
   index never certifies a change as safe: the box says both. */

::requires "AgentCore.cls"

::class CornermanAgent public subclass AgentAdapter
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::method proposes
  return .false

::method settingLines
  return "cornerman.home" || "09"x || "text" || "09"x || self~plugin~nls("set.cornermanHome")

-- the Code-Assist package: the setting, else the newest in ESTATE_PACKAGES
::method home
  h = self~plugin~setting("cornerman.home", "")~strip
  if h \== "" then return h~strip("T", "/")
  estate = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if estate == "" then return ""
  call SysFileTree estate || "/oorexx_cornerman_code_assist_v*", "ca.", "DO"
  newest = ""
  do i = 1 to ca.0
    if versionAfter(ca.i, newest) then newest = ca.i
  end
  return newest

::method program
  h = self~home
  if h == "" then return "code-assist"
  return h || "/bin/code-assist"

::method programPath
  p = self~program
  if SysIsFile(p) then return p
  return ""

::method unavailable
  if self~plugin~onPage then return self~plugin~nls("err.page")
  if .RexxInfo~platform~caselessPos("WINDOWS") > 0 then return self~plugin~nls("err.notFound", "code-assist", "cornerman.home")
  if self~home == "" then return self~plugin~nls("err.noHome")
  return self~unavailable:super

-- it has something to say only with a program and an open method
::method canSay
  use strict arg job
  if job~program == "" then return .false
  return job~member \== ""

::method selector
  use strict arg job
  return "form." || job~member

::method commands
  expose sections
  use strict arg job, folder, prompt
  sections = .directory~new
  p = self~plugin
  tree = folder || "/cornerman"
  call SysMkDir tree
  call writeText tree || "/" || job~programName, job~program
  shard = folder || "/cornerman.psv"
  manifest = folder || "/cornerman.manifest"
  call writeText manifest, shard || "0a"x
  exe = self~programPath
  sel = self~selector(job)
  scan = .AgentCommand~new(.array~of(exe, "scan", tree, "form", "form-line", "1", "form:1", shard), folder, p~nls("log.scan"))
  look = .AgentCommand~new(.array~of(exe, "query", manifest, "lookup", sel, "5"), folder, p~nls("log.lookup", job~member))
  hits = .AgentCommand~new(.array~of(exe, "query", manifest, "impact", sel, "20", "2"), folder, p~nls("log.impact", job~member))
  return .array~of(scan, look, hits)

-- each command's lines kept under its step: SCAN, QUERY lookup, QUERY impact
::method begin
  expose sections current
  use strict arg run, command
  current = command~words[2]~upper
  if current == "QUERY" then current = command~words[4]~upper
  sections[current] = .array~new
  return

::method readLine
  expose sections current
  use strict arg run, line
  sections[current]~append(line)
  return

-- the evidence, a line each
::method finish
  expose sections
  use strict arg run
  p = self~plugin
  member = run~job~member
  out = .array~new
  look = blocks(sections["LOOKUP"])
  defined = .false
  do b over look
    if b[1] \== "EVIDENCE" then iterate
    d = b[2]
    out~append(p~nls("cm.defined", member, at(d, "PATH"), at(d, "START_LINE"), at(d, "END_LINE")))
    defined = .true
    leave
  end
  if \defined then out~append(p~nls("cm.notDefined", member))
  hits = blocks(sections["IMPACT"])
  head = .directory~new
  if hits~items > 0 then head = hits[1][2]
  callers = .array~new
  do b over hits
    if b[1] \== "EVIDENCE" then iterate
    callers~append(p~nls("cm.caller", unform(at(b[2], "CONSUMER")), at(b[2], "LINE")))
  end
  total = at(head, "TOTAL")
  if \datatype(total, "W") then total = callers~items
  if total = 0 then out~append(p~nls("cm.noCallers", member))
  else do
    shown = .array~new
    do c over callers
      if shown~items = 5 then leave
      shown~append(c)
    end
    list = shown~makeString("L", "; ")
    if total > shown~items then list = list || "; ..." || (total - shown~items)
    out~append(p~nls("cm.callers", total, member, at(head, "PROVEN", 0), at(head, "UNRESOLVED", 0), list))
    if at(head, "SAFE_TO_CHANGE", 0) \== "1" then out~append(p~nls("cm.review"))
  end
  return out~makeString("L", "0a"x)


-- Code-Assist's report as blocks: (name, directory of KEY=VALUE); the
-- first block is the report's head ("HEAD"); TARGET, EVIDENCE n and NESTED
-- ... lines start the others
::routine blocks
  use strict arg lines
  out = .array~new
  if lines == .nil then return out
  cur = .directory~new
  out~append(.array~of("HEAD", cur))
  do l over lines
    l = l~strip
    if l == "" then iterate
    if l~pos("=") = 0 then do
      cur = .directory~new
      out~append(.array~of(l~word(1)~upper, cur))
      iterate
    end
    parse var l key "=" value
    cur[key~upper] = value
  end
  return out

::routine at
  use strict arg d, key, default = ""
  v = d[key]
  if v == .nil then return default
  return v

-- form.Class.method -> Class.method
::routine unform
  use strict arg s
  if s~left(5)~caselessEquals("form.") then return s~substr(6)
  return s

-- a package folder's version after another's (v0.1-dev3 after v0.1-dev2)
::routine versionAfter
  use strict arg a, b
  if b == "" then return .true
  va = a~substr(a~lastPos("_v") + 2)
  vb = b~substr(b~lastPos("_v") + 2)
  pa = va~translate(" ", ".-")
  pb = vb~translate(" ", ".-")
  do i = 1 to max(pa~words, pb~words)
    x = pa~word(i); y = pb~word(i)
    if x == y then iterate
    if x == "" then return .false
    if y == "" then return .true
    if datatype(x~changeStr("dev", ""), "W") & datatype(y~changeStr("dev", ""), "W") then return x~changeStr("dev", "") > y~changeStr("dev", "")
    return x > y
  end
  return .false
