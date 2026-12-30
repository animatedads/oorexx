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

/* CageClasses.cls -- (v0.86; a file of its own v0.89) the folder with the classes of
   Steel Cage and AlchemyOS4: laid out with the plugins, gathered from the estate,
   or fetched on a page.  The network view and the transactions view use it.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */

::class CageClasses public
::method temp class                        -- made once in a session
  if .local~hasIndex("OOD.CAGE.TEMP") then return .local["OOD.CAGE.TEMP"]
  dir = value("TMPDIR", , "ENVIRONMENT")
  if dir == "" then dir = "/tmp"
  temp = SysTempFileName(dir~strip("T", "/")"/steelcage-?????")
  call cageMakeDirs temp
  .local["OOD.CAGE.TEMP"] = temp           -- (.local: this file may be loaded by more than one plugin)
  return temp
::method home class                        -- HOME, made when it has to be; refused in words when it cannot
  use strict arg pluginsDir, workDir
  if \.local~hasIndex("OOD.CAGE.HOME") then .local["OOD.CAGE.HOME"] = self~make(pluginsDir, workDir)
  return .local["OOD.CAGE.HOME"]
::method make class private
  use strict arg pluginsDir, workDir
  if SysIsFile(pluginsDir"/estate/steelcage/src/SteelCage.cls") then return pluginsDir"/estate/steelcage"
  e = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  dst = workDir"/steelcage-classes"
  if e \== "" then if SysIsFileDirectory(e"/".CageEstate~folders[2]) then do; .CageEstate~gather(e, dst); return dst; end
  if oodOnWasm() then do; self~fetch(dst); return dst; end
  call oodRefuse oodT("view.err.noEstate", .CageEstate~folders[2])
::method fetch class private               -- on a page: beside the page (the worker that runs ooRexx asks for it)
  use strict arg dst
  if SysIsFile(dst"/src/SteelCage.cls") then return
  .context~package~loadPackage("fetch.cls")
  call cageMakeDirs dst
  address fetch "TIMEOUT 120"
  address fetch "SAVE plugins/steelcage.data" dst"/pack.data"
  if rc \= 0 then call oodRefuse oodT("plug.err.read", "plugins/steelcage.data", rc)
  .CageEstate~unpack(cageRead(dst"/pack.data"), dst)
  call SysFileDelete dst"/pack.data"
  return
::method terminal class                    -- an AS/400's session asks the screen designer's screenTerminal() for the Terminal Machine, and that
  use strict arg home                      -- looks in the estate's own folders, which a page has not: it is given this copy, unless somebody has found one already
  if \.local~hasIndex("OOD.SCREEN.TERMINAL") then .local["OOD.SCREEN.TERMINAL"] = .context~package~loadPackage(home"/src/DataStream5250.cls")

::requires "OodPlugins.cls"
::requires "CageEstate.cls"
