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

/* t30_portable.rex -- the portable plugin with no dialog
   (plugins/portable): its map, the scan of code as ooRexx reads it, the
   targets, the findings and their fixes, a program's report and library
   plan, and the map's routines checked against the ooRexx this runs on:
   each one the map says is on this platform is registered here, each one
   it says is not is not.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t30_portable.rex   (REXX_PATH: src, tests, plugins/portable) */
checks = 0; fails = 0
nl = "0a"x
.OodUi~use("")
map = .PortableMap~beside

say "the map"
call check "entries, each with kind, on, from, what and portable", map~entries~items >= 60 & complete(map)
call check "  each says what every platform it is not on has instead", counterparts(map)
call check "  each portable line starts yes, partly or no", portables(map)
call check "  a name is found by kind, in any case", map~entry("class", "windowsclipboard")~hasIndex("LINUX") & map~entry("routine", "SYSKILL")~hasIndex("WINDOWS")
call check "  every ooRexx Windows extension class is there", hasAll(map, "class", "WindowsRegistry WindowsProgramManager WindowsEventLog WindowsManager WindowObject MenuObject WindowsClipboard VirtualKeyCodes OLEObject OLEVariant")
call check "  every rxunixsys function is there", hasAll(map, "routine", unixExtensions())
call check "  missingOn: a Windows item lacks Linux and the page", map~missingOn(map~entry("class", "WindowsClipboard"), "windows linux wasm") == "linux wasm"
call check "  missingOn: a Unix item lacks Windows and the page", map~missingOn(map~entry("routine", "SysKill"), "windows linux wasm") == "windows wasm"

say "the map against this ooRexx (" || .RexxInfo~platform || ")"
here = "windows"
if .RexxInfo~platform~caselessPos("WINDOWS") = 0 then here = "unix"
page = wordPos(.RexxInfo~platform~upper, "EMSCRIPTEN NODE BROWSER") > 0   -- ooRexx in WebAssembly: the map's wasm, not its unix (v0.80)
if here == "unix" then ok = .context~package~loadLibrary("rxunixsys")
wrong = ""
do e over map~entries
  if e["KIND"] \== "routine" then iterate
  do n over e["NAMES"]~makeArray(" ")
    registered = rxfuncquery(n) = 0
    if page then do                      -- the page: some Unix routines are registered, few of them work, and the map promises none
      if registered & e["ON"] == "windows" then wrong = wrong n
    end
    else if (e["ON"] == here) \= registered then wrong = wrong n
  end
end
if page then call check "no routine the map keeps to Windows is registered on the page", wrong == "", wrong
else call check "every routine the map puts on" here "is registered here, every other is not", wrong == "", wrong
wrong = ""
do e over map~entries
  if \e~hasIndex("FIX") then iterate
  n = e["FIX"]
  if n~pos("(") > 0 then n = n~left(n~pos("(") - 1)
  if rxfuncquery(n) \= 0 then wrong = wrong n
end
call check "every fix's call is registered here", wrong == "", wrong

say "the scan reads code as ooRexx does"
src = .array~new
src~append("/* SysKill and .WindowsClipboard in a comment")                  -- 1
src~append("   still a comment: SysWinVer() /* nested */ SysIni() */")      -- 2
src~append("cb = .WindowsClipboard~new  -- .WindowsRegistry in a line comment") -- 3
src~append("say 'SysDriveMap() in a string' SysWinVer()")                   -- 4
src~append("x.WindowsRegistry = 1; say obj~SysKill(1)")                     -- 5
src~append("call SysIni 'f', 'a', 'k'")                                     -- 6
src~append("p = 'C:\prog\x.exe'; q = ""/home/tom/x""")                       -- 7
src~append("address cmd 'dir'")                                             -- 8
src~append("address 'bash' 'ls'")                                           -- 9
src~append("say SysQueryProcess( 'tid' ) SysQueryProcess(""PID"")")        -- 10
src~append("::requires ""winsystm.cls""")                                   -- 11
src~append("::requires 'rxunixsys' LIBRARY")                                -- 12
src~append("::class Mine subclass WindowsManager")                          -- 13
uses = .PortableScanner~new(map)~scan(src)
found = ""
do u over uses
  found = found u~line":"u~name
end
found = found~strip
call checkEq "what is found, in order", found, "3:WindowsClipboard 4:SysWinVer 6:SysIni 7:DRIVE 7:UNIXROOT 8:CMD 9:BASH 10:SysQueryProcess(""TID"") 11:winsystm.cls 12:rxunixsys 13:WindowsManager"
call check "  not in comments (nested, across lines, line comments)", wordpos("1:SysKill", found) = 0 & wordpos("2:SysWinVer", found) = 0 & wordpos("3:WindowsRegistry", found) = 0
call check "  not in strings, not a compound variable's tail, not a message", wordpos("4:SysDriveMap", found) = 0 & wordpos("5:WindowsRegistry", found) = 0 & wordpos("5:SysKill", found) = 0
call check "  columns: where the code wrote it", uses[1]~column = 6 & uses[2]~column = 33
call check "  the targets that lack each", uses[1]~missing == "linux wasm" & uses[6]~missing == "linux wasm" & uses[7]~missing == "windows wasm"
win = .PortableScanner~new(map)~scan(src, "windows")
call check "for Windows only: only the Unix items", itemNames(win) == "UNIXROOT BASH rxunixsys"
lin = .PortableScanner~new(map)~scan(src, "linux")
call check "for Linux only: only the Windows items", itemNames(lin)~wordPos("BASH") = 0 & itemNames(lin)~wordPos("WindowsClipboard") > 0

say "the plugin"
p = .PortablePlugin~new("portable")
p~language("en")
call check "provides diagnose, fix and port", p~provides == "diagnose fix port"
call check "a setting for the targets, all three by default", p~settingLines~pos("targets") = 1 & p~targets == "windows linux wasm"
code = .array~of("say SysWinVer() SysGetpid()", "cb = .WindowsClipboard~new", "cb2 = .WindowsClipboard~new", "w = .WindowsManager~new")
fs = p~diagnose(code)
call check "one finding a use", fs~items = 5
call check "  the first use: what it is, where only, each target's counterpart, portable", fs[3]~message~pos("WindowsClipboard is on Windows only") = 1 & fs[3]~message~pos("Linux: no class") > 0 & fs[3]~message~pos("In the page (ooRexx/WASM): the page's navigator.clipboard") > 0 & fs[3]~message~pos("Portable: yes") > 0
call check "  a later use points at the first", fs[4]~message == "WindowsClipboard again: see line 2."
call check "  a note where a counterpart exists, a warning where none can be portable", fs[3]~severity == "note" & fs[5]~severity == "warning"
call check "  fixable ones say so and carry a fix", fs[1]~message~pos("change it to SysVersion") > 0 & fs[1]~fixId == "1:5:SysWinVer" & fs[3]~fixId == ""
fixed = p~fix(code, fs[1]~fixId)
call checkEq "fix: SysWinVer -> SysVersion", fixed[1], "say SysVersion() SysGetpid()"
fixed = p~fix(fixed, p~diagnose(fixed)[1]~fixId)
call checkEq "fix: SysGetpid() -> SysQueryProcess(""PID"")", fixed[1], "say SysVersion() SysQueryProcess(""PID"")"
call check "  the fixed line runs here", runs(fixed[1])
call check "  a fix where the code has moved: no change", p~fix(.array~of("  say SysWinVer()"), "1:5:SysWinVer")[1] == "  say SysWinVer()"
p~setSetting("targets", "windows")
fw = p~diagnose(code)
call check "targets windows: only the Unix item is said", fw~items = 1 & fw[1]~message~pos("SysGetpid is on Unix only") = 1
p~setSetting("targets", "windows linux wasm")
.OodUi~use("de")
p~language("de")
call check "German: the plugin's own texts", p~diagnose(code)[3]~message~pos("gibt es nur unter Windows") > 0
p~language("en")
.OodUi~use("")
call check "every English key has a German one, with the same %n", sameKeys(.PortablePlugin)

say "a program's report and its library plan"
r = p~report(src~makeString("L", nl))
call check "each item once, with its lines", r~items~items = 11 & r~items[1]["LINES"]~makeString("L", ",") == "3"
ls = r~lines("== test")
call check "the report: title, each item, what each target has", ls[1] == "== test" & ls~makeString("L", nl)~pos("WindowsClipboard (class, Windows only:") > 0 & ls~makeString("L", nl)~pos("  The page (ooRexx/WASM): ") > 0
pl = r~plan
call check "the plan: yes, partly and no", pl["YES"]~items > 0 & pl["PARTLY"]~items > 0 & pl["NO"]~items = 1 & pl["NO"][1]~pos("WindowsManager:") = 1
call check "an empty program: nothing to report", .PortableReport~new(.array~new)~lines~items = 1

call check "module_version and module_lastChanged on every class", versioned()
say "t30_portable:" checks - fails "of" checks "checks passed"
return fails > 0

check:
  use arg label, ok, why = ""
  checks += 1
  if ok == 1 then say "  ok  " label
  else do
    say "  FAIL" label why
    fails += 1
  end
  return

checkEq:
  use arg ceLabel, ceGot, ceWant
  checks += 1
  if ceGot == ceWant then say "  ok  " ceLabel
  else do
    say "  FAIL" ceLabel
    say "       got: " ceGot
    say "       want:" ceWant
    fails += 1
  end
  return

complete: procedure
  use arg m
  do e over m~entries
    do k over .array~of("KIND", "ON", "FROM", "WHAT", "PORTABLE")
      if \e~hasIndex(k) then return .false
    end
    if wordpos(e["KIND"], "class routine requires address text path") = 0 then return .false
    if wordpos(e["ON"], "windows unix") = 0 then return .false
  end
  return .true

counterparts: procedure
  use arg m
  do e over m~entries
    do t over m~missingOn(e, "windows linux wasm")~makeArray(" ")
      if \e~hasIndex(t~upper) then return .false
    end
  end
  return .true

portables: procedure
  use arg m
  do e over m~entries
    if wordpos(e["PORTABLE"]~word(1)~strip("T", ":"), "yes partly no") = 0 then return .false
  end
  return .true

hasAll: procedure
  use arg m, kind, names
  do n over names~makeArray(" ")
    if m~entry(kind, n) == .nil then return .false
  end
  return .true

-- ooRexx's Unix extensions (rxunixsys), as unixextensions.pdf of 5.3.0 r13938 lists them
unixExtensions: procedure
  return "SysAccess SysChmod SysChown SysChroot SysClose SysCrypt SysEuidaccess SysGetDirList SysGetErrno SysGetErrnoMsg SysGetSID" -
    "SysGetegid SysGeteuid SysGetgid SysGetgrgid SysGetgrnam SysGethostname SysGetpgrp SysGetpid SysGetppid SysGetpwnam SysGetpwuid" -
    "SysGetservbyname SysGetservbyport SysGetsizeofptr SysGettid SysGetuid SysGetxattr SysKill SysLchown SysLink SysListxattr" -
    "SysMkdirUnix SysRemovexattr SysRmdirUnix SysSetegid SysSeteuid SysSetgid SysSetpgid SysSetpgrp SysSetsid SysSetuid SysSetxattr" -
    "SysSignal SysStat SysSymlink SysUmask SysUnLink SysUname SysWordexp"

itemNames: procedure
  use arg uses
  out = ""
  do u over uses
    if wordpos(u~name, out) = 0 then out = out u~name
  end
  return out~strip

runs: procedure
  use arg line
  signal on syntax name bad
  r = .Routine~new("t", line~changeStr("say ", "x = "))
  r~call
  return .true
bad:
  return .false

sameKeys: procedure
  use arg cls
  en = .directory~new; de = .directory~new
  do l over cls~package~resources["STRINGS.EN"]
    if l~strip == "" | l~left(2) == "--" then iterate
    parse var l k "=" v
    en[k~strip] = v~countStr("%")
  end
  do l over cls~package~resources["STRINGS.DE"]
    if l~strip == "" | l~left(2) == "--" then iterate
    parse var l k "=" v
    de[k~strip] = v~countStr("%")
  end
  do k over en~allIndexes
    if \de~hasIndex(k) then return .false
    if de[k] \= en[k] then return .false
  end
  return .true

versioned: procedure
  do c over .array~of(.PortablePlugin, .PortableMap, .PortableUse, .PortableScanner, .PortableReport)
    if c~module_version \== "0.1.0" | c~module_lastChanged \== "2026-12-12" then return .false
  end
  return .true

::requires "OodUi.cls"
::requires "PortablePlugin.cls"
