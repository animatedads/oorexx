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

/* CageEstate.cls -- where the Steel Cage plugin has its classes from (v0.86).

   Steel Cage (lane steel-cage) stands on some 240 class files of 14 estate
   folders, which name each other in ::requires.  ooRexx reads REXX_PATH only
   as it starts, so a studio that is running cannot add 14 folders to it.  No
   two of the files have the same name: all are put in ONE folder, where each
   finds the others beside it, as ooRexx looks there first.
     HOME/src      the classes and their tables; HOME/isa: ibm-....isa (the AS/400's processor)
     HOME/screens  the AS/400's; HOME/models: (the cage's own models)
   Where HOME comes from, the first that there is:
   1. laid out with the plugins (plugins/estate/steelcage, tools/plugins.rex)
   2. gathered from ESTATE_PACKAGES into a temporary folder (a studio without a layout)
   3. on a page: fetched as one file, plugins/steelcage.data, when a network is
      first opened (1.4 MB compressed; nobody else waits for it)
   (1 to 3: .CageClasses in CagePlugin.cls; here is what gathers, packs and unpacks.)
   The packages' files are not changed.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
::class CageEstate public
::method FOLDERS class                     -- the estate's folders, the first with a name first (oorexx_steel_cage_v0.1-dev4/bin/needs.txt has the versions)
  return .array~of("oorexx_steel_cage_machines_v0.1-dev9/src", "oorexx_steel_cage_v0.1-dev4/src", "oorexx_cisco_switch_v3.5/src", -
    "oorexx_cloud_emulator_v1.5.1/src", "oorexx_as400_platform_v0.1-dev40/src", "nosqlserver_v0.94-dev1/src", "alchemy_objects_v0.8/src", -
    "oorexx_crypto_v0.1/src", "oorexx_asm_machine_v0.1-dev49/src", "oorexx_pl1_interpreter_v0.6/src", "oorexx_screen_designer_v0.1-dev10/plugins/screens", -
    "oorexx_terminal_machine_v0.22-candidate27/src", "oorexx_snmp_wire_v0.1-dev1/src", "oorexx_queue_fabric_v0.9-dev15/src")
::method gather class                      -- from the estate's packages into dst; two different files of one name are refused
  use strict arg estate, dst
  if SysIsFile(dst"/src/SteelCage.cls") then return 0
  n = 0
  do d over self~folders
    if \SysIsFileDirectory(estate"/"d) then call cageRefuse "Steel Cage needs" d", which is not in" estate
    n += self~take(estate"/"d"/*.cls", dst"/src", .true)
    n += self~take(estate"/"d"/*.txt", dst"/src", .false)
  end
  n += self~take(estate"/oorexx_asm_machine_v0.1-dev49/isa/ibm-*.isa", dst"/isa", .true)
  n += self~take(estate"/oorexx_as400_platform_v0.1-dev40/screens/*.dspf", dst"/screens", .true)
  n += self~take(estate"/oorexx_steel_cage_v0.1-dev4/models/*.cage", dst"/models", .true)
  n += self~take(estate"/oorexx_steel_cage_v0.1-dev4/models/shop/*", dst"/models/shop", .true)
  n += self~take(estate"/oorexx_steel_cage_v0.1-dev4/matches/*.match", dst"/matches", .true)
  return n
::method take class private
  use strict arg mask, dst, strictly
  call cageMakeDirs dst
  call SysFileTree mask, "TK.", "FO"
  do i = 1 to tk.0
    to = dst"/"tk.i~substr(tk.i~lastPos("/") + 1)
    if SysIsFile(to) then do
      if strictly then if cageRead(to) \== cageRead(tk.i) then call cageRefuse "Steel Cage: two different files are named" to~substr(to~lastPos("/") + 1)
      iterate
    end
    call cageWrite to, cageRead(tk.i)
  end
  return tk.0
::method pack class                        -- HOME as one file: a line for each file (bytes, name), an empty line, then their bytes
  use strict arg home, file
  root = .File~new(home)~absolutePath
  call SysFileTree root"/*", "PK.", "FOS"
  names = .array~new
  do i = 1 to pk.0; names~append(pk.i~substr(root~length + 2)); end
  head = .mutableBuffer~new; bytes = .mutableBuffer~new
  do n over names~sort
    t = cageRead(root"/"n); head~append(t~length n || "0a"x); bytes~append(t)
  end
  call cageWrite file, head~string || "0a"x || bytes~string
  return names~items
::method unpack class
  use strict arg all, dst
  parse var all head ("0a0a"x) .
  at = head~length + 3
  do l over head~makeArray("0a"x)
    parse var l size name
    if name~pos("..") > 0 | name~left(1) == "/" then call cageRefuse "Steel Cage: a file of the pack is named" name
    call cageMakeDirs dst"/"name~left(name~lastPos("/") - 1)
    call cageWrite dst"/"name, all~substr(at, size)
    at += size
  end
  if at \== all~length + 1 then call cageRefuse "Steel Cage: the pack is not whole"
  return
::routine cageRefuse public                -- (this file needs none of the designer's: tools/plugins.rex uses it too)
  use strict arg text
  raise syntax 93.900 array(text)
::routine cageRead public
  use strict arg file
  s = .stream~new(file); s~open("read"); t = ""
  if s~chars > 0 then t = s~charIn(1, s~chars)
  s~close
  return t
::routine cageWrite public
  use strict arg file, text
  s = .stream~new(file); s~open("write replace"); s~charOut(text); s~close
  return 0
::routine cageMakeDirs public
  use strict arg path
  at = ""
  if path~left(1) == "/" then at = "/"
  do p over path~makeArray("/")
    if p == "" then iterate
    at = at || p
    if \SysIsFileDirectory(at) then call SysMkDir at
    at = at"/"
  end
  return 0
