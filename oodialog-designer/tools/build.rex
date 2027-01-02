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

/* build.rex -- put the ooDialog Designer site together.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/build.rex RUNTIME_DIR OODIALOG_DIST_DIR OBJECT_EDITOR_DIR ESTATE_PACKAGES_DIR
     RUNTIME_DIR        Josep Maria Blasco's oorexxwasm-web release, unpacked
     OODIALOG_DIST_DIR  ooDialog/WASM's dist/, v0.31.0 or later (ooDialog.cls, oodWeb.cls,
                        ooShapes.cls, oodPrint.cls, oodKdeIcons.txt)
     OBJECT_EDITOR_DIR  the Object Editor (its reflection, library providers, Libraries panel)
     (v0.25: no REXX_PARSER_DIR.  The Rexx Parser is part of ooRexx since trunk
     r13591; the runtime, ooRexx/WASM 0.2.5 or later, has parser.cls in its library.)
     ESTATE_PACKAGES_DIR  the Alchemy estate's packages/ (or a folder of links to
                        them): Boston Crab v0.26 (PitfallChecker.cls) for the Boston
                        Crab and assist plugins, and for the assist plugin the AI
                        stack: alchemy_objects v0.8, crypto v0.1, secret_broker v0.2,
                        ai_access v0.6, ai_provider_anthropic v0.5,
                        ai_provider_openai_compat v0.6, laid out as in the estate
   Run in the designer's directory.  Writes site/: the page, the runtime,
   OodDesigner.cls, ood/ (ooDialog/WASM) and examples/ (made by
   tests/calculator.rex, threads.rex, views.rex and gadgets.rex through OodDesign). */
parse arg runtime oodDist objEd estate
if estate == "" then do
  say "usage: rexx tools/build.rex RUNTIME_DIR OODIALOG_DIST_DIR OBJECT_EDITOR_DIR ESTATE_PACKAGES_DIR"
  return 1
end
sep = "/"
call log "build: runtime" runtime
do f over .array~of("ooRexx.js", "ooRexx-worker.js", "rexx.js", "rexx.wasm", "rexx.data", "js-realm.js", "polygon-clipping.umd.min.js", "serve.mjs", "CPLv1.0.txt", "LICENSE-Apache-2.0.txt")
  call copy runtime || sep || f, "site" || sep || f
end
call log "build: ooDialog/WASM" oodDist
-- (v0.72) its version, read from its oodWeb.cls, said and checked: the designer needs batched
-- drawing (v0.37.0, gdiBatch); an older dist (a checkout left behind) is refused, not shipped
needOod = "0.37.0"
haveOod = oodVersion(oodDist"/oodWeb.cls")
call log "build: ooDialog/WASM version" haveOod
if oodVersionBelow(haveOod, needOod) then raise syntax 93.900 array("build: ooDialog/WASM" haveOod "in" oodDist "is older than the" needOod "the designer needs (batched drawing): update that checkout")
if oodVersionBelow(haveOod, "0.39.0") then call log "build: WARNING ooDialog/WASM" haveOod "has no back buffer (v0.39.0): a paint on the page may be seen half drawn"
call SysMkDir "site" || sep || "ood"
-- the five files a host loads, all in one folder (ooDialog/WASM v0.31.0+:
-- its KDE icons are oodKdeIcons.txt, no longer inside oodWeb.cls)
do f over .array~of("ooDialog.cls", "oodWeb.cls", "ooShapes.cls", "oodPrint.cls", "oodKdeIcons.txt")
  if stream(oodDist"/"f, "c", "query exists") == "" then raise syntax 93.900 array("build: ooDialog/WASM's dist/"f "is missing: ooDialog/WASM v0.31.0 or later is needed")
  call copy oodDist || sep || f, "site" || sep || "ood" || sep || f
end
-- oodKdeIcons.txt holds KDE Breeze icons (GNU LGPL 3 or later): their licence
-- text and origin go beside it, from ooDialog/WASM's src/kde/ (v0.25)
do f over .array~of("COPYING-ICONS", "SOURCE.txt")
  kde = oodDist"/../src/kde/"f
  if stream(kde, "c", "query exists") == "" then raise syntax 93.900 array("build: ooDialog/WASM's src/kde/"f "is missing: the KDE icons need it beside them")
  call copy kde, "site/ood/"f
end
-- (v0.66) ooDialog/WASM's names for Windows paths, for the studio's page
do f over .array~of(oodDist"/oodfiles.js", oodDist"/../site/oodfiles.js")
  if stream(f, "c", "query exists") \== "" then do; call copy f, "site/ood/oodfiles.js"; leave; end
end
call copy "src" || sep || "OodDesigner.cls", "site" || sep || "OodDesigner.cls"
call copy "src/OodGraph.cls", "site/OodGraph.cls"
call copy "src/OodAndroidGen.cls", "site/OodAndroidGen.cls"   -- (v0.94: OodDesigner.cls requires it)
call copy "src/OodComponent.cls", "site/OodComponent.cls"
call copy "src/OodComponents.cls", "site/OodComponents.cls"
call copy "src/OodBoundGraph.cls", "site/OodBoundGraph.cls"
call copy "src/OodNls.cls", "site/OodNls.cls"
call copy "src/OodPlugins.cls", "site/OodPlugins.cls"
-- the plugins: optional extras, each in its folder, listed in index.txt,
-- with the estate files they need (tools/plugins.rex, which run_all.rex uses too)
address system 'rexx tools/plugins.rex . "'estate~strip'" site/plugins'
if rc \= 0 then raise syntax 93.900 array("build: tools/plugins.rex failed:" rc)
-- The Database Lab is optional in an older estate, but complete when its
-- Alchemy package exists; unlike the normal editor it gets its own interpreter.
address system 'rexx tools/database.rex "'estate~strip'" site/database-lab'
if rc \= 0 then raise syntax 93.900 array("build: tools/database.rex failed:" rc)
call copy "src/OodUi.cls", "site/OodUi.cls"
-- (v0.71) the project (tabs, documentation pages, the bundle) and the layouts, for the page
call copy "src/OodProject.cls", "site/OodProject.cls"
call copy "src/OodLayout.cls", "site/OodLayout.cls"
-- (v0.75) what a plugin with views requires (none has ooDialog code): read when such a plugin is switched on
do f over .array~of("OodPluginViews.cls", "OodLanguages.cls", "OodFlowModel.cls", "OodFlowLayout.cls", "OodFlowView.cls", "OodFlowSvg.cls", "OodEditLang.cls", "OodEditAssist.cls", "OodEditModel.cls", "OodCells.cls", "OodEditGuard.cls")
  call copy "src/"f, "site/"f
end
call SysFileTree "layouts/*.layout.txt", "lt.", "FO"
names = .array~new
do i = 1 to lt.0
  n = filespec("name", lt.i)
  call copy lt.i, "site/"n
  names~append(n)
end
call write "site/layouts.txt", names~sort~makeString("L", "0a"x)
-- the game pieces a program made with the designer can ::requires (v0.30)
call copy "src/OodGame.cls", "site/OodGame.cls"
-- the Libraries panel and what it runs on: the Object Editor's reflection
-- and the library providers, with the Alchemy index
call copy objEd"/src/ObjectEditor.cls", "site/ObjectEditor.cls"
call copy objEd"/src/LibraryProviders.cls", "site/LibraryProviders.cls"
call copy objEd"/src/OxUi.cls", "site/OxUi.cls"
call copy objEd"/site/libraries.js", "site/libraries.js"
call copy objEd"/site/libraries.css", "site/libraries.css"
call SysMkDir "site/catalogue"
call copy objEd"/catalogue/alchemy.idx", "site/catalogue/alchemy.idx"
-- (v0.83) that index is as old as the day it was made; the estate is here, so it is made again
-- (tools/libindex.rex, the Object Editor's).  Without its clone beside packages/, the old one stays, said.
clone = estate~strip~strip("T", "/")
if clone~right(9) == "/packages" then clone = clone~left(clone~length - 9)
ed = .File~new(objEd)~absolutePath
oldPath = value("REXX_PATH", ed"/src" || .File~pathSeparator || .File~new("src")~absolutePath || .File~pathSeparator || value("REXX_PATH", , "ENVIRONMENT"), "ENVIRONMENT")
address system 'rexx "'ed'/tools/libindex.rex" "'clone'" packages/ alchemy site/catalogue/alchemy.new' with output stem said.
made = rc = 0 & SysIsFile("site/catalogue/alchemy.new")
call value "REXX_PATH", oldPath, "ENVIRONMENT"
if made then do
  call SysFileDelete "site/catalogue/alchemy.idx"
  call SysFileMove "site/catalogue/alchemy.new", "site/catalogue/alchemy.idx"
  call log "build: the library index made from the estate --" said.[said.0]
end
else call log "build: the library index is the Object Editor's own, not made from the estate (libindex.rex:" rc")"
call SysMkDir "site" || sep || "examples"
call write "site/examples/Calculator.rex", .calcDesign~build~generate
call write "site/examples/Threads.rex", .threadsDesign~build~generate
call write "site/examples/Contacts.rex", .viewsDesign~build~generate
call write "site/examples/Gadgets.rex", .gadgetsDesign~build~generate
call write "site/examples/ContactsDE.rex", .contactsDeDesign~build~generate
call write "site/examples/People.rex", .peopleDesign~build~generate
call write "site/examples/Mover.rex", .moverDesign~build~generate
call write "site/examples/Platformer.rex", .platformerDesign~build~generate
-- the data a bound design (People) runs with: the object layer, the example
-- classes and database (tools/data.rex)
address system 'rexx tools/data.rex . "'estate~strip'" site/data'
if rc \= 0 then raise syntax 93.900 array("build: tools/data.rex failed:" rc)
-- (v0.66) the studio (oodstudio.rex) on the page: studio.html runs it under
-- ooDialog/WASM on the files tools/wiretree.rex lays out (the designer's
-- classes, its plugins and the estate files they need), listed for the page
address system 'rexx tools/wiretree.rex . "'estate~strip'" site/studio site/plugins'
if rc \= 0 then raise syntax 93.900 array("build: tools/wiretree.rex failed:" rc)
call studioFiles "site/studio", "site/studio-files.json", "site/studio-files.data"
call log "build: done"
return 0

studioFiles: procedure                     -- the studio's files, relative to its folder, as a JSON list; and all in one
  use arg dir, out, bundle                 -- file (v0.82): a line of JSON, [[name, bytes], ...], then their bytes in that order
  call SysFileTree dir"/*", "sf.", "FOS"
  full = .File~new(dir)~absolutePath     -- (SysFileTree answers full paths)
  names = .array~new
  do i = 1 to sf.0
    names~append(sf.i~substr(length(full) + 2)~changeStr("\", "/"))
  end
  names = names~sort
  text = "["
  do i = 1 to names~items
    if i > 1 then text = text","
    text = text || '"' || names[i]~changeStr("\", "\\")~changeStr('"', '\"') || '"'
  end
  call write out, text"]"
  index = "["; bytes = .mutableBuffer~new
  do i = 1 to names~items
    s = .stream~new(dir"/"names[i]); s~open("READ")
    data = ""; if s~chars > 0 then data = s~charIn(1, s~chars)
    s~close
    if i > 1 then index = index","
    index = index || '["' || names[i]~changeStr("\", "\\")~changeStr('"', '\"') || '",' || data~length || "]"
    bytes~append(data)
  end
  s = .stream~new(bundle); s~open("WRITE REPLACE"); s~charOut(index"]" || "0a"x); s~charOut(bytes~string); s~close
  return

makeDirs: procedure
  use arg mdPath
  mdSoFar = ""
  do mdPart over mdPath~makeArray("/")
    if mdSoFar == "" then mdSoFar = mdPart
    else mdSoFar = mdSoFar"/"mdPart
    call SysMkDir mdSoFar
  end
  return

oodVersion: procedure                      -- the version oodWeb.cls says (OodDlg~module_version), or "0" when it says none
  use arg file
  if stream(file, "c", "query exists") == "" then return "0"
  s = .stream~new(file); text = s~charIn(1, s~chars); s~close
  at = text~pos("::class OodDlg")
  if at = 0 then return "0"
  m = text~pos("::method module_version class", at)
  if m = 0 then return "0"
  parse value text~substr(m) with . 'return "' v '"' .
  if v == "" then return "0"
  return v
oodVersionBelow: procedure                 -- version a below version b (dotted numbers)
  use arg a, b
  a = a~makeArray("."); b = b~makeArray(".")
  do i = 1 to max(a~items, b~items)
    x = 0; y = 0
    if i <= a~items then if a[i]~datatype("W") then x = a[i]
    if i <= b~items then if b[i]~datatype("W") then y = b[i]
    if x < y then return .true
    if x > y then return .false
  end
  return .false

log: procedure
  use arg logText
  say logText
  return

copy: procedure
  use arg cpFrom, cpTo
  inp = .stream~new(cpFrom)
  if inp~query("exists") == "" then raise syntax 93.900 array("build: missing" cpFrom)
  inp~open("read")
  data = inp~charIn(1, inp~chars)
  inp~close
  call write cpTo, data
  return

write: procedure
  use arg wrTo, wrData
  out = .stream~new(wrTo)
  out~open("write replace")
  out~charOut(wrData)
  out~close
  say "  wrote" wrTo "("length(wrData) "bytes)"
  return

::requires "OodDesigner.cls"
::requires "calculator.rex"
::requires "threads.rex"
::requires "views.rex"
::requires "gadgets.rex"
::requires "languages.rex"
::requires "people.rex"
::requires "mover.rex"
::requires "platformer.rex"
