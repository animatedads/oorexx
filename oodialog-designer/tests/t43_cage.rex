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

/* t43_cage.rex -- (v0.86) Steel Cage on a view: a network made, opened, typed
   at, a cable cut and mended, wound back; the machines of a model that says
   "uses" and of one that does not; a cloud; an AS/400 with the project's own
   source; a match and its judge; the classes as one file.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
estate = value("ESTATE_PACKAGES", , "ENVIRONMENT")
if estate == "" | \SysIsFileDirectory(estate"/oorexx_steel_cage_v0.1-dev4") then do
  say "t43_cage: skipped, no Steel Cage in ESTATE_PACKAGES"; exit 0
end
checks = 0; fails = 0
work = SysTempFileName("/tmp/t43????"); call SysMkDir work
pr = .OodProject~new("Net")
p = .CagePlugin~new; p~host = .nil
v = p~openView("cage", .T43Context~new(pr, work))
ignore = .CageClasses~home("", work)   -- its classes gathered from the estate, and from here on there is none, as on a page: whatever still looks for the estate's folders fails here too
call value "ESTATE_PACKAGES", "", "ENVIRONMENT"
call check "without a network: no rows, and what to do", v~rows~items == 0 & v~detail(0)~pos("New") > 0
call check "Enter does nothing yet", v~enterAct == ""
call check "a name is needed, and a plain one", v~act("new", 0, "") \== "" & v~act("new", 0, "../x")~pos("../x") == 1 & pr~docs~items == 0
v~act("new", 0, "office")
call check "New: a document of the project", pr~docs~items == 1 & pr~docs[1]~file == "office.cage" & v~chosenRow == 1
call check "  its text is edited in the view", v~doc(1) == pr~docs[1]
s = v~act("open", 1, "")
call check "Open: five machines" s, s~pos("5 machines") > 0 & v~rows~items == 5 & v~doc(1) == .nil
call check "Enter types now", v~enterAct == "type" & v~actions[1][1] == "type"
call check "a ping over the router", v~act("type", 4, "ping -c 1 10.0.20.40")~pos(" 0% packet loss") > 0 & v~chosenRow == 4
call check "  what it showed is in the detail, the last first", v~detail(4)~pos("ADMIN> ping -c 1 10.0.20.40") > 0
call check "NAME: line, wherever one is", v~act("type", 0, "OFFICE: Test-NetConnection 10.0.20.40 -Port 22")~pos("True") > 0 & v~chosenRow == 5
call check "ssh from machine to machine", v~act("type", 4, "ssh user@10.0.20.40 hostname") == "ADMIN: web"
v~act("cable", 3, "")
call check "Cut / mend: the row and the chart say so", v~rows[3][4]~pos("NO LINK") > 0 & v~graph(0)~node("M_WEB")~state == "FAILED"
call check "  and the ping fails", v~act("type", 4, "ping -c 1 10.0.20.40")~pos("100% packet loss") > 0
v~act("cable", 3, "")
call check "  the same button mends it", v~rows[3][4]~pos("NO LINK") == 0 & v~act("back", 0, "")~pos("mended") > 0 & v~rows[3][4]~pos("NO LINK") > 0
call check "Step back twice: the cable is whole", v~act("back", 0, "")~pos("ping") > 0 & v~act("back", 0, "")~pos("WEB") > 0 & v~rows[3][4]~pos("NO LINK") == 0
call check "  the ping works", v~act("type", 4, "ping -c 1 10.0.20.40")~pos(" 0% packet loss") > 0
v~act("type", 1, "configure terminal; interface GigabitEthernet0/3; shutdown; end")
call check "a port shut at the switch is a dead line too", v~rows[3][4]~pos("NO LINK") > 0
call check "Spoil without a fault names them; with one it is done", v~act("spoil", 4, "")~pos("loss-every") > 0 & v~act("spoil", 4, "loss 100")~pos("loss") > 0
v~act("rematch", 0, "")
call check "Rematch: all as at the start", v~rows[3][4]~pos("NO LINK") == 0 & v~detail(4)~pos("ADMIN>") == 0 & v~act("back", 0, "")~pos("Nothing") == 1
call check "the router has no console, and it says so", v~act("type", 2, "show ip route")~pos("EDGE") == 1
call check "  it has a cable for each leg: which one is asked for", v~act("cable", 2, "")~pos("EDGE:1, EDGE:2") > 0 & v~act("cable", 2, "EDGE:2")~pos("EDGE:2") == 1
call check "  that leg gone, the other network is out of reach", v~act("type", 4, "ping -c 1 10.0.20.40")~pos("100% packet loss") > 0
v~act("cable", 2, "EDGE:2")
v~act("power", 3, "")
call check "Power off: the row and the chart say so, and nobody can type there", v~rows[3][4] == "POWER OFF" & v~graph(0)~node("M_WEB")~state == "FAILED" & v~act("type", 3, "hostname")~pos("is off") > 0
v~act("power", 3, "")
call check "  and on again", v~act("type", 4, "ping -c 1 10.0.20.40")~pos(" 0% packet loss") > 0
g = v~graph(1)
call check "the chart: five nodes, four lines, the chosen one marked", g~nodes~items == 5 & g~edges~items == 4 & g~node("M_CORE")~state == "CURRENT"
v~graphEvent("CLICK", g~node("M_ADMIN"), 1)
call check "  a click chooses the machine", v~chosenRow == 4
v~act("close", 0, "")
call check "Close: the networks again", v~rows~items == 1 & v~graph(1) == .nil

pr~docs[1]~setText("switch CORE" || "0a"x || "box B1 10.0.0.1 vlan 1 port 1")
call check "a model that the cage refuses: its reason, and nothing is open", v~act("open", 1, "")~pos("box") > 0 & v~cage == .nil

-- the cage's own model with a cloud; the project's own source on its AS/400
pr~addDoc("MINE", "MINE.pf", "     A          R MINEREC" || "0a"x || "     A            NR             5S 0" || "0a"x)
s = v~act("new", 0, "far hybrid"); n = v~chosenRow
s = v~act("open", n, "")
call check "hybrid: a cloud, two AS/400s, a terminal" s, v~plan~find("PLANT") > 0 & v~plan~machines[v~plan~find("PLANT")]~cloud == "IBMC"
call check "  the PC pings the machine in the cloud", v~act("type", 0, "WEB: ping -c 1 10.3.1.10")~pos(" 0% packet loss") > 0
call check "  the project's own file is on the AS/400", v~act("type", 0, "PROD: WRKOBJ OBJ(SHOP/MINE)") == "PROD: MINE *FILE SHOP PF"
k = v~rows~items
v~act("type", 0, "IBMC: create-instance NEW1 back 10.3.1.30 plant az-a vsi")
call check "  a server started in the cloud is a machine to type at", v~rows~items == k + 1 & v~act("type", 0, "NEW1: hostname") == "NEW1: NEW1"
v~act("back", 0, ""); v~act("back", 0, "")
call check "  and is gone again when that is undone", v~rows~items == k
call check "a terminal that is not connected says what to do", v~act("type", 0, "PC1: QSECOFR; SESAME")~pos("connect") > 0
call check "  connect: the sign on display", v~act("type", 0, "PC1: connect PROD") == "PC1: Sign On"
s = v~act("type", 0, "PC1: QSECOFR; SESAME"); d = v~detail(v~plan~find("PC1"))
call check "  the fields in their order, Enter pressed" s, s~pos("Main Menu") > 0
call check "  a hidden field is not shown", d~pos("SESAME; ENTER") == 0 & d~pos("*****; ENTER") > 0
call check "  too many fields, too long a text: said, and nothing is sent", v~act("type", 0, "PC1: 1; 2; 3")~pos("only") > 0
call check "  a key alone", v~act("type", 0, "PC1: F3")~pos("Main Menu") == 0
v~act("close", 0, "")

v~act("new", 0, "round ring"); v~act("open", v~chosenRow, "")
k = v~plan~find("CORE1-CORE2")
call check "ring: three switches, their cables have rows and lines", k > 0 & v~graph(0)~edges~items == 6
v~act("cable", k, "")
call check "  one of them cut: the others carry it", v~rows[k][4]~pos("CUT") > 0 & v~act("type", 0, "B: ping -c 1 10.0.10.3")~pos(" 0% packet loss") > 0
v~act("close", 0, "")
v~act("new", 0, "both terminals"); v~act("open", v~chosenRow, "")
v~act("type", 0, "BLUE: connect PROD")
call check "a 3270 signs on as well", v~act("type", 0, "BLUE: QSECOFR; SESAME")~pos("Main Menu") > 0
v~act("close", 0, "")

do
  pr2 = .OodProject~new("Night"); v2 = p~openView("cage", .T43Context~new(pr2, work))
  v2~act("new", 0, "night 3am")
  call check "3am brings its network too, and it has the machines it was written for", pr2~docs~items == 2
  s = v2~act("open", v2~chosenRow, "")
  call check "  opened" s, v2~match \== .nil & v2~detail(0)~pos("3am") > 0
  s = v2~act("judge", 0, "")
  call check "  the judge" s, s~pos("6 of 10") > 0 & v2~detail(0)~pos("FAILED") > 0 & v2~detail(0)~pos("DROP") == 0
  v2~act("type", 0, "CORE: configure terminal; interface GigabitEthernet0/1; switchport access vlan 20; end")
  v2~act("type", 0, "CORE: configure terminal; ip access-list extended EDGE; no 15; end")
  s = v2~act("judge", 0, "")
  call check "  mended:" s, s~pos("10 of 10") > 0
  call check "  the clerk's terminal shows the sign on display", v2~act("type", 0, "PC1: connect PROD")~pos("Sign On") > 0
end

-- its classes as one file, for the pages
home = .CageClasses~home("", work)
n = .CageEstate~pack(home, work"/pack.data")
.CageEstate~unpack(cageRead(work"/pack.data"), work"/again")
call SysFileTree work"/again/*", "a.", "FOS"
call check "packed and unpacked:" n "files, the same", a.0 == n & cageRead(work"/again/src/SteelCage.cls") == cageRead(estate"/oorexx_steel_cage_v0.1-dev4/src/SteelCage.cls")

say "t43_cage:" checks - fails "of" checks "checks passed"
return fails
check:
  use arg what, ok
  checks += 1
  if ok then say "  ok  " what
  else do; fails += 1; say "  FAIL" what; end
  return
::class T43Context
::attribute project
::attribute runFolder
::method init
  use strict arg project, folder
  self~project = project; self~runFolder = folder
::method design
  return .nil
::requires "OodProject.cls"
::requires "CagePlugin.cls"
