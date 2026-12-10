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

/* Stage the Alchemy Database Lab in the editor's isolated WASM session.
 * Architecture: Tom Dyer. Code: ChatGPT (GPT-6).
 * This is a dependency closure, not an SQL implementation.
 * The editor's own interpreter is never loaded with DatabaseRow/Error etc.
 *
 * rexx tools/database.rex ESTATE_PACKAGES_DIR OUTPUT_DIRECTORY
 */
parse arg estate destination .
if estate = "" | destination = "" then do
  say "usage: rexx tools/database.rex ESTATE_PACKAGES_DIR OUTPUT_DIRECTORY"
  exit 2
end
lab = estate || "/oorexx_oodialog_database_lab_v0.1.3/src/OodDatabaseLab.cls"
if stream(lab, "c", "query exists") = "" then lab = estate || "/oorexx_oodialog_database_lab_v0.1.2/src/OodDatabaseLab.cls"
if stream(lab, "c", "query exists") = "" then lab = estate || "/oorexx_oodialog_database_lab_v0.1/src/OodDatabaseLab.cls"
if stream(lab, "c", "query exists") = "" then do
  say "database: Alchemy oorexx_oodialog_database_lab_v0.1 not yet installed; panel will explain"
  exit 0
end
call SysMkDir destination
manifest = .array~new
-- Package locations pin the supported versions; files come entirely from
-- transitive ::requires, not a hand-maintained dependency file list.
roots = .array~of( -
  estate || "/oorexx_oodialog_database_lab_v0.1.3/src", -
  estate || "/oorexx_oodialog_database_lab_v0.1.2/src", -
  estate || "/oorexx_oodialog_database_lab_v0.1/src", -
  estate || "/nosqlserver_v0.92-dev1/src", -
  estate || "/alchemy_objects_v0.8/src", -
  estate || "/oorexx_crypto_v0.1/src", -
  estate || "/oorexx_oodialog_designer_v0.8/src")
todo = .queue~new
todo~queue(lab)
seen = .directory~new
do while todo~items > 0
  entry = todo~pull
  name = entry~substr(entry~lastPos("/") + 1)
  if seen~hasIndex(name~upper) then do
    if seen[name~upper] \== entry then raise syntax 93.900 array("database: dependency collision" name)
    iterate
  end
  seen[name~upper] = entry
  call copy entry, destination || "/" || name
  manifest~append(name)
  do req over requiresOf(entry)
    parse var req reqName reqKind
    if reqKind~caselessEquals("LIBRARY") | wordpos(reqName~upper, "JSON.CLS CSVSTREAM.CLS YAML.CLS") > 0 then iterate
    from = ""
    do root over roots while from == ""
      if SysIsFile(root || "/" || reqName) then from = root || "/" || reqName
    end
    if from == "" then raise syntax 93.900 array("database: missing dependency" reqName "from" entry)
    todo~queue(from)
  end
end
call write destination || "/manifest.txt", manifest~sort~makeString("L", "0a"x) || "0a"x
say "database: staged" manifest~items "Alchemy library files"
exit 0

requiresOf: procedure
  use arg file
  rqOut = .array~new
  sourceFile = .stream~new(file)
  if sourceFile~query("exists") == "" then raise syntax 93.900 array("database: missing source" file)
  do line over sourceFile~arrayIn
    line = line~strip
    if \line~left(10)~caselessEquals("::requires") then iterate
    rest = line~substr(11)~strip
    quote = rest~left(1)
    if quote \== '"' & quote \== "'" then iterate
    parse var rest (quote) reqName (quote) reqKind .
    rqOut~append(reqName reqKind)
  end
  sourceFile~close
  return rqOut

copy: procedure
  use arg from, to
  inp = .stream~new(from)
  if inp~query("exists") = "" then raise syntax 93.900 array("database: missing Alchemy dependency" from)
  inp~open("read")
  contents = inp~charIn(1, inp~chars)
  inp~close
  call write to, contents
  return

write: procedure
  use arg to, contents
  out = .stream~new(to)
  out~open("write replace")
  out~charOut(contents)
  out~close
  return
