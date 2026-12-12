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

/* PortablePlugin.cls -- an optional extra for the ooDialog Designer and the
   ooRexx Object Editor: what in the code ties it to Windows or to Unix, and
   what the other platforms (Windows, Linux, ooRexx/WASM in a page) have
   instead.  Architecture: Tom Dyer.  Design and code: Claude (Opus 5.5).
   German: Claude (Opus 5.5), for a native speaker to check.

   The map is portable.txt: ooRexx's Windows extensions (winsystm.cls with
   its DDE Program Manager, orexxole.cls), RexxUtil's Windows-only and
   Unix-only functions, ooRexx's Unix extensions (rxunixsys), the ADDRESS
   environments, and paths written for one platform.  Each entry says what
   the others have, and whether a portable library class could give the
   same calls everywhere: the plan for that library is the map's
   "portable" lines (PortableReport~plan).

   As a plugin it diagnoses: one finding at an item's first use, with what
   each target platform has instead; a later use of the same item gets a
   short finding pointing at the first.  It fixes only where the map names
   a call that is the same on every platform (SysWinVer -> SysVersion,
   SysGetpid() -> SysQueryProcess("PID")).  The targets are a setting: by
   default Windows, Linux and the page. */

::requires "OodPlugins.cls"
::requires "PortableCore.cls"

::class PortablePlugin public subclass OodPlugin
::method module_version class
  return "0.1.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.1.0"
::method module_lastChanged
  return "2026-12-12"

::method init
  expose map
  use strict arg id
  self~init:super(id)
  map = .nil
  self~setSetting("targets", "windows linux wasm")

::method resources unguarded
  return .resources

::method provides unguarded
  return "diagnose fix port"

::method settingLines unguarded
  return "targets" || "09"x || "text" || "09"x || self~nls("set.targets")

-- the map: through the host (the page reads it over http), else beside this file
::method map
  expose map
  if map \== .nil then return map
  if self~host~isA(.OodPluginHost) then map = .PortableMap~new(self~host~readText("portable/portable.txt"))
  else map = .PortableMap~beside
  return map

::method targets
  t = self~setting("targets", "windows linux wasm")~lower~space
  out = ""
  do w over t~makeArray(" ")
    if wordpos(w, "windows linux wasm") > 0 then out = out w
  end
  if out == "" then out = "windows linux wasm"
  return out~strip

::method diagnose
  use strict arg lines, context = ""
  out = .array~new
  first = .directory~new
  do u over .PortableScanner~new(self~map)~scan(lines, self~targets)
    k = u~entry["KIND"]":"u~name~upper
    fixId = ""
    if u~entry~hasIndex("FIX") then fixId = u~line":"u~column":"u~name
    sev = "note"
    if u~entry~hasIndex("PORTABLE") then if u~entry["PORTABLE"]~word(1)~strip("T", ":") == "no" then sev = "warning"
    if first~hasIndex(k) then do
      out~append(.OodFinding~new(self~id, "PORT", u~line, u~column, sev, self~nls("again", u~name, first[k]), fixId))
      iterate
    end
    first[k] = u~line
    out~append(.OodFinding~new(self~id, "PORT", u~line, u~column, sev, self~message(u), fixId))
  end
  return out

-- one finding's text: what it is, where it is only, what each target has instead
::method message
  use strict arg u
  e = u~entry
  on = self~nls("on." || e["ON"])
  t = self~nls("only", u~name, on, e["FROM"])
  do p over u~missing~makeArray(" ")
    t = t "" self~nls("target." || p) || ": " || e[p~upper]~strip("T", ".") || "."
  end
  if e~hasIndex("PORTABLE") then t = t "" self~nls("portable", e["PORTABLE"]~strip("T", "."))
  if e~hasIndex("FIX") then t = t "" self~nls("fixable", e["FIX"])
  return t

-- fixId: line:column:name, as diagnose gave it; the use is found again in
-- these lines, so a fix is only made where it still applies
::method fix
  use strict arg lines, fixId
  parse var fixId line ":" col ":" name
  do u over .PortableScanner~new(self~map)~scan(lines, "windows linux wasm")
    if u~line \= line | u~column \= col | \u~name~caselessEquals(name) then iterate
    to = u~entry["FIX"]
    if to == .nil then return lines
    out = lines~copy
    l = out[line]
    len = u~written~length
    if to~pos("(") > 0 then do                 -- a call: the old one's () goes with it
      if l~substr(col + len, 2) \== "()" then return lines
      len = len + 2
    end
    out[line] = l~left(col - 1) || to || l~substr(col + len)
    return out
  end
  return lines

-- a whole program's report (text lines), and the library plan, for the page
-- and tools/portcheck.rex
::method report unguarded
  use strict arg text, targets = ""
  if targets == "" then targets = self~targets
  lines = text~changeStr("0d0a"x, "0a"x)~makeArray("0a"x)
  return .PortableReport~new(.PortableScanner~new(self~map)~scan(lines, targets))

::resource strings.en
set.targets = The platforms the code should run on (windows linux wasm)
on.windows = Windows
on.unix = Unix
target.windows = Windows
target.linux = Linux
target.wasm = In the page (ooRexx/WASM)
only = %1 is on %2 only (%3).
portable = Portable: %1.
fixable = The plugin can change it to %1, which is the same on every platform.
again = %1 again: see line %2.
::END

::resource strings.de
-- Deutsch: übersetzt von Claude (Opus 5.5); bitte von einem Muttersprachler prüfen
set.targets = Die Plattformen, auf denen der Code laufen soll (windows linux wasm)
on.windows = Windows
on.unix = Unix
target.windows = Windows
target.linux = Linux
target.wasm = In der Seite (ooRexx/WASM)
only = %1 gibt es nur unter %2 (%3).
portable = Portabel: %1.
fixable = Das Plugin kann es in %1 ändern, das auf jeder Plattform dasselbe ist.
again = %1 wieder: siehe Zeile %2.
::END
