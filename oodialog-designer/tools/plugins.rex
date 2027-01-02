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

/* plugins.rex -- lay the designer's plugins out for a page or a test run:
   index.txt, each plugin's folder, plugins/common/, and the estate files the
   plugins that call out need, followed from their ::requires and laid out
   under OUT_DIR/estate/ as the estate lays them out (their ::requires
   "../inspector/..." need that); index.txt's paths = entries put estate/...
   and common on REXX_PATH.  Each plugin's files.txt lists its files.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/plugins.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OUT_DIR
     ESTATE_PACKAGES_DIR: the estate's packages/ (Alchemy's repository has
     them all), or a folder of links to: oorexx_slam_bostoncrab_v0.26,
     alchemy_objects_v0.8, oorexx_crypto_v0.1, oorexx_secret_broker_v0.2,
     oorexx_ai_access_v0.6, oorexx_ai_provider_anthropic_v0.5,
     oorexx_ai_provider_openai_compat_v0.6, wire_direct_linux_v0.1-dev45,
     oorexx_logging_v0.7 (the agent box's progress log, v0.49).
   Used by tools/build.rex (OUT_DIR site/plugins) and tests/run_all.rex. */
parse arg root estate dst .
if dst == "" then do
  say "usage: rexx tools/plugins.rex DESIGNER_ROOT ESTATE_PACKAGES_DIR OUT_DIR"
  return 1
end
src = root"/plugins"
call makeDirs dst
call SysMkDir dst"/bostoncrab"
call copy src"/index.txt", dst"/index.txt"
call copy src"/bostoncrab/BostonCrabPlugin.cls", dst"/bostoncrab/BostonCrabPlugin.cls"
call copy estate"/oorexx_slam_bostoncrab_v0.26/tests/PitfallChecker.cls", dst"/bostoncrab/PitfallChecker.cls"
call SysMkDir dst"/common"
call copy estate"/oorexx_slam_bostoncrab_v0.26/tests/PitfallChecker.cls", dst"/common/PitfallChecker.cls"
call SysFileTree src"/common/*.cls", "cm.", "FO"
do i = 1 to cm.0
  call copy cm.i, dst"/common/"cm.i~substr(cm.i~lastPos("/") + 1)
end
-- Muse's svn and cvs: one file each, needing only OodPlugins.cls (v0.46)
do id over .array~of("svn", "cvs")
  call SysMkDir dst"/"id
  call copy src"/"id"/"id~left(1)~upper || id~substr(2)"Plugin.cls", dst"/"id"/"id~left(1)~upper || id~substr(2)"Plugin.cls"
end
do id over .array~of("assist", "git", "ssc", "wire", "agentbox", "database", "portable", "logon", "mainframe", "reader", "queues", "storage", "clouseau", "rules", "screens", "rpg")
  call layoutPlugin id, estate
end
-- the wire plugin: all of Wire's ooRexx runtime, not only what its own files
-- require, so a Wire application can compose Wire's other classes (the
-- MailReader composes WireMailReaderBehaviour and its projections) (v0.47)
call layoutWhole "wire", estate, "wire_direct_linux_v0.1-dev45/rexx"
-- the database plugin: the native lab's dialog too, which is loaded only when opened (v0.51)
call layoutWhole "database", estate, "oorexx_oodialog_database_lab_native_v0.2/src"
-- the components (v0.57): what their runtimes load when a program runs,
-- from ESTATE_PACKAGES (on the page, the studio points it at plugins/estate)
call layoutWhole "logon", estate, "oorexx_crypto_v0.1/src"
call layoutWhole "mainframe", estate, "oorexx_crypto_v0.1/src"
call layoutWhole "mainframe", estate, "alchemy_objects_v0.8/src"
call layoutWhole "mainframe", estate, "oorexx_terminal_machine/src"
do id over .array~of("queues", "storage")                 -- (v0.62) the fabrics' views load these by path
  call layoutWhole id, estate, "oorexx_crypto_v0.1/src"
  call layoutWhole id, estate, "alchemy_objects_v0.8/src"
end
call layoutWhole "queues", estate, "oorexx_queue_fabric_v0.9-dev10/src"
call layoutWhole "storage", estate, "oorexx_storage_fabric_v0.1-dev24-zoning2/src"
call layoutWhole "clouseau", estate, "oorexx_inspector_clouseau/lib"
do v over .array~of("oorexx_business_rules_v0.1-dev13", "oorexx_business_rules_v0.1-dev12", "oorexx_business_rules_v0.1-dev11", "oorexx_business_rules_v0.1-dev10", "oorexx_business_rules_v0.1-dev6", "oorexx_business_rules_v0.1-dev3")   -- (v0.64; v0.73 dev13: the editor session) the engine, newest the estate has, loaded by path when a view opens
  if SysIsFileDirectory(estate"/"v) then do; call layoutWhole "rules", estate, v; leave; end
end
-- character screens and RPG (v0.85; v0.88 with COBOL: oorexx_screen_designer v0.1-dev24): what their views load by path
call layoutWhole "screens", estate, "oorexx_crypto_v0.1/src"
call layoutWhole "screens", estate, "alchemy_objects_v0.8/src"
call layoutWhole "screens", estate, "oorexx_terminal_machine_v0.22-candidate27/src"
call layoutWhole "rpg", estate, "oorexx_asm_machine_v0.1-dev76/src"
call layoutWhole "rpg", estate, "oorexx_asm_machine_v0.1-dev76/isa", "ibm-*.isa"      -- (the instruction sets are data)
call layoutWhole "rpg", estate, "oorexx_pl1_interpreter_v0.45/src"                  -- (dev24: PL/I members)
-- the comparison's archives and documents (v0.108, src/OodArchive.cls): no plugin, so no list; the studio's tree takes the whole folder
c = "oorexx_compress_v0.1-dev6"; if \SysIsFileDirectory(estate"/"c) then c = "oorexx_compress_v0.1-dev5"   -- (v0.109: dev6 unpacks in a tenth of the time)
do v over .array~of("oorexx_archive_v0.1-dev1", c)
  call makeDirs dst"/estate/"v"/src"
  call SysFileTree estate"/"v"/src/*.cls", "ar.", "FO"
  do i = 1 to ar.0; call copy ar.i, dst"/estate/"v"/src/"ar.i~substr(ar.i~lastPos("/") + 1); end
  call log "plugins:" v":" ar.0 "files"
end
-- Steel Cage (v0.86): its classes in one folder, and for the pages as one file, fetched when a network is first opened
call makeDirs dst"/cage"
do f over .array~of("CagePlugin.cls", "CageEstate.cls", "CageClasses.cls"); call copy src"/cage/"f, dst"/cage/"f; end
call write dst"/cage/files.txt", "cage/CagePlugin.cls" || "0a"x || "cage/CageEstate.cls" || "0a"x || "cage/CageClasses.cls" || "0a"x
-- transactions (v0.89): AlchemyOS4 out of the same folder; for MVS a program that is started as a process of its own, so not on a page
call makeDirs dst"/cics"
list = "cage/CageEstate.cls" || "0a"x || "cage/CageClasses.cls" || "0a"x
do f over .array~of("CicsPlugin.cls", "CicsScript.cls", "CicsOs4.cls", "CicsMvs.cls"); call copy src"/cics/"f, dst"/cics/"f; list = list || "cics/"f || "0a"x; end
if dst~right(12) \== "site/plugins" then call copy src"/cics/CicsDesk.rex", dst"/cics/CicsDesk.rex"
call write dst"/cics/files.txt", list
cageEstate = .context~package~loadPackage(.File~new(src"/cage/CageEstate.cls")~absolutePath)~findClass("CageEstate")
if dst~right(12) == "site/plugins" then do
  tmp = SysTempFileName("/tmp/steelcage????")
  n = cageEstate~gather(estate, tmp)
  call log "plugins: cage:" cageEstate~pack(tmp, dst"/steelcage.data") "files in steelcage.data"
  address system 'rm -r "'tmp'"'
end
else call log "plugins: cage:" cageEstate~gather(estate, dst"/estate/steelcage") "files"
call log "plugins: laid out in" dst
return 0

-- every .cls (or lwWhat) of an estate folder, laid out under estate/ and added to the
-- plugin's files.txt
layoutWhole: procedure expose dst
  use arg lwId, estate, lwDir, lwWhat = "*.cls"
  call makeDirs dst"/estate/"lwDir
  list = dst"/"lwId"/files.txt"
  have = .stream~new(list)~arrayIn
  added = 0
  call SysFileTree estate"/"lwDir"/"lwWhat, "lw.", "FO"
  do i = 1 to lw.0
    rel = "estate/"lwDir"/"lw.i~substr(lw.i~lastPos("/") + 1)
    if have~hasItem(rel) then iterate
    call copy lw.i, dst"/"rel
    have~append(rel); added += 1
  end
  call write list, have~makeString("L", "0a"x) || "0a"x
  call log "plugins:" lwId"," added "more files of" lwDir
  return

-- one plugin that calls out: its folder's files, and the closure of its
-- main file's ::requires (beside the requiring file, then plugins/common,
-- then the estate's folders), as files.txt
layoutPlugin: procedure expose src dst
  use arg bpId, estate
  call SysMkDir dst"/"bpId
  listed = .array~new
  call SysFileTree src"/"bpId"/*.cls", "own.", "FO"
  do i = 1 to own.0
    name = own.i~substr(own.i~lastPos("/") + 1)
    call copy own.i, dst"/"bpId"/"name
    listed~append(bpId"/"name)
  end
  -- its data files (the agent box's agents.txt), files.txt being written here
  call SysFileTree src"/"bpId"/*.txt", "own.", "FO"
  do i = 1 to own.0
    name = own.i~substr(own.i~lastPos("/") + 1)
    if name == "files.txt" then iterate
    call copy own.i, dst"/"bpId"/"name
    listed~append(bpId"/"name)
  end
  if dst~right(12) \== "site/plugins" then do              -- (v0.88) programs that a view starts as a process of their own: not on a page
    call SysFileTree src"/"bpId"/*.rex", "own.", "FO"
    do i = 1 to own.0
      name = own.i~substr(own.i~lastPos("/") + 1)
      call copy own.i, dst"/"bpId"/"name
      listed~append(bpId"/"name)
    end
  end
  main = src"/"bpId"/"bpId~left(1)~upper || bpId~substr(2)"Plugin.cls"
  if bpId == "ssc" then main = src"/ssc/SscPlugin.cls"
  if \SysIsFile(main) then return                          -- not written yet
  stack = .array~of("wire_direct_linux_v0.1-dev45/rexx", "oorexx_oodialog_database_lab_native_v0.2/src", -
    "oorexx_oodialog_database_lab_v0.1.3/src", "oorexx_mapped_objects_v0.1/src", "nosqlserver_v0.92-dev1/src", "alchemy_objects_v0.8/src", "oorexx_crypto_v0.1/src", "oorexx_secret_broker_v0.2/src", -
    "oorexx_ai_access_v0.6/src", "oorexx_ai_provider_anthropic_v0.5/src", "oorexx_ai_provider_openai_compat_v0.6/src", -
    "oorexx_logging_v0.7/src")
  skip = "OODPLUGINS.CLS JSON.CLS FETCH.CLS CSVSTREAM.CLS YAML.CLS RXREGEXP.CLS OODIALOG.CLS"   -- (ooDialog.cls: the runner's own, v0.57)
  todo = .queue~new
  todo~queue(.array~of(src"/"bpId, main))
  seen = .set~new
  do while todo~items > 0
    parse value todo~pull~makeString("L", "09"x) with fromDir "09"x fromFile
    do l over requiresOf(fromFile)
      parse var l name kind
      if kind~caselessEquals("LIBRARY") | skip~wordPos(name~upper) > 0 then iterate
      found = ""; rel = ""
      if fromDir == src"/"bpId then do
        if SysIsFile(fromDir"/"name) then do                   -- its own, copied: follow its ::requires too (v0.47)
          if \seen~hasIndex("own:"name) then do; seen~put("own:"name); todo~queue(.array~of(fromDir, fromDir"/"name)); end
          iterate
        end
      end
      if SysIsFile(src"/../src/"name) then iterate             -- the designer's own (v0.47: the wire plugin's OodWireRenderer.cls)
      else if fromDir~left(length(estate)) == estate then do  -- beside an estate file
        if SysIsFile(fromDir"/"name) then do; found = fromDir"/"name; rel = "estate/"found~substr(length(estate) + 2); end
      end
      if found == "" then if SysIsFile(dst"/common/"name) then do; found = dst"/common/"name; rel = "common/"name; end
      do d over stack while found == ""
        if SysIsFile(estate"/"d"/"name) then do; found = estate"/"d"/"name; rel = "estate/"d"/"name; end
      end
      if found == "" then raise syntax 93.900 array("build:" bpId "needs" name "(from" fromFile"), not in the estate")
      if seen~hasIndex(rel) then iterate
      seen~put(rel)
      if rel~left(7) == "estate/" then do
        call makeDirs dst"/"rel~left(rel~lastPos("/") - 1)
        call copy found, dst"/"rel
      end
      listed~append(rel)
      todo~queue(.array~of(found~left(found~lastPos("/") - 1), found))
    end
  end
  call write dst"/"bpId"/files.txt", listed~makeString("L", "0a"x) || "0a"x
  call log "plugins:" bpId"," listed~items "files"
  return

-- the ::requires of a file: name [LIBRARY], one an item
requiresOf: procedure
  use arg rqFile
  rqOut = .array~new
  rqIn = .stream~new(rqFile)
  if rqIn~query("exists") == "" then raise syntax 93.900 array("build: missing" rqFile)
  do rqLine over rqIn~arrayIn
    rqS = rqLine~strip
    if \rqS~left(10)~caselessEquals("::requires") then iterate
    rqRest = rqS~substr(11)~strip
    rqQ = rqRest~left(1)
    if rqQ \== '"' & rqQ \== "'" then iterate
    parse var rqRest (rqQ) rqName (rqQ) rqKind .
    rqOut~append(rqName rqKind)
  end
  rqIn~close
  return rqOut

makeDirs: procedure
  use arg mdPath
  mdSoFar = ""
  if mdPath~left(1) == "/" then mdSoFar = "/"
  do mdPart over mdPath~makeArray("/")
    if mdPart == "" then iterate
    if mdSoFar == "" | mdSoFar == "/" then mdSoFar = mdSoFar || mdPart
    else mdSoFar = mdSoFar"/"mdPart
    call SysMkDir mdSoFar
  end
  return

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

