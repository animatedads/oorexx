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

/* build.rex -- put the ooRexx Object Editor site together.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/build.rex RUNTIME_DIR OODIALOG_DIST_DIR DESIGNER_EXAMPLES_DIR
   Run in the object editor's directory.  Writes site/: the runtime, the
   page's model (ObjectEditor.cls), ood/ (ooDialog/WASM, so a ::requires
   "ooDialog.cls" loads), and examples/ (Person.cls, and the ooDialog
   Designer's Calculator.rex), OxDocs.cls (it reads ooRexxDoc with ooRexx's
   own parser.cls, in the runtime's library since ooRexx/WASM 0.2.5),
   LibraryProviders.cls with OodDesigner.cls
   (whose design-line reader it shares) and catalogue/alchemy.idx.                                              */
parse arg runtime oodDist designerExamples
if designerExamples == "" then do
  say "usage: rexx tools/build.rex RUNTIME_DIR OODIALOG_DIST_DIR DESIGNER_EXAMPLES_DIR"
  return 1
end
say "build: runtime" runtime
do f over .array~of("ooRexx.js", "ooRexx-worker.js", "rexx.js", "rexx.wasm", "rexx.data", "js-realm.js", "polygon-clipping.umd.min.js", "serve.mjs", "CPLv1.0.txt", "LICENSE-Apache-2.0.txt")
  call copy runtime"/"f, "site/"f
end
call SysMkDir "site/ood"
-- the five files a host loads, all in one folder (ooDialog/WASM v0.31.0+:
-- its KDE icons are oodKdeIcons.txt, no longer inside oodWeb.cls)
do f over .array~of("ooDialog.cls", "oodWeb.cls", "ooShapes.cls", "oodPrint.cls", "oodKdeIcons.txt")
  if stream(oodDist"/"f, "c", "query exists") == "" then raise syntax 93.900 array("build: ooDialog/WASM's dist/"f "is missing: ooDialog/WASM v0.31.0 or later is needed")
  call copy oodDist"/"f, "site/ood/"f
end
-- oodKdeIcons.txt holds KDE Breeze icons (GNU LGPL 3 or later): their licence
-- text and origin go beside it, from ooDialog/WASM's src/kde/ (v0.6)
do f over .array~of("COPYING-ICONS", "SOURCE.txt")
  kde = oodDist"/../src/kde/"f
  if stream(kde, "c", "query exists") == "" then raise syntax 93.900 array("build: ooDialog/WASM's src/kde/"f "is missing: the KDE icons need it beside them")
  call copy kde, "site/ood/"f
end
call copy "src/ObjectEditor.cls", "site/ObjectEditor.cls"
call copy "src/LibraryProviders.cls", "site/LibraryProviders.cls"
call copy designerExamples"/../../src/OodDesigner.cls", "site/OodDesigner.cls"
call copy "src/OxUi.cls", "site/OxUi.cls"
call copy "src/OxDocs.cls", "site/OxDocs.cls"
-- from the ooDialog Designer: its texts and the language support, shared
call copy designerExamples"/../../src/OodNls.cls", "site/OodNls.cls"
call copy designerExamples"/../../src/OodUi.cls", "site/OodUi.cls"
call copy designerExamples"/../oodnls.js", "site/oodnls.js"
-- the plugins (optional extras), as the designer's site has them
call copy designerExamples"/../OodPlugins.cls", "site/OodPlugins.cls"
call copy designerExamples"/../plugins.js", "site/plugins.js"
call copy designerExamples"/../plugins.css", "site/plugins.css"
-- Share the Designer's Database Lab page and its built Alchemy dependencies.
call copy designerExamples"/../database-lab.js", "site/database-lab.js"
call copy designerExamples"/../database-lab.css", "site/database-lab.css"
if stream(designerExamples"/../database-lab/manifest.txt", "c", "query exists") \= "" then do
  call SysMkDir "site/database-lab"
  call copy designerExamples"/../database-lab/manifest.txt", "site/database-lab/manifest.txt"
  call SysFileTree designerExamples"/../database-lab/*.cls", "dbfiles.", "FO"
  do i = 1 to dbfiles.0
    basename = dbfiles.i~substr(dbfiles.i~lastPos("/") + 1)
    call copy dbfiles.i, "site/database-lab/"basename
  end
end
-- every plugin's files, the assist plugin's estate files with them
plugFrom = designerExamples"/../plugins"
call SysFileTree plugFrom"/*", "pf.", "FSO"
do i = 1 to pf.0
  rel = pf.i~substr(pf.i~pos("/plugins/") + 9)
  call makeDirs "site/plugins/"rel~left(max(rel~lastPos("/") - 1, 0))
  call copy pf.i, "site/plugins/"rel
end
say "build: plugins," pf.0 "files"
call SysMkDir "site/catalogue"
call copy "catalogue/alchemy.idx", "site/catalogue/alchemy.idx"
call SysMkDir "site/examples"
call copy "examples/Person.cls", "site/examples/Person.cls"
call copy designerExamples"/Calculator.rex", "site/examples/Calculator.rex"
say "build: done"
return 0

makeDirs: procedure
  use arg mdPath
  mdSoFar = ""
  do mdPart over mdPath~makeArray("/")
    if mdSoFar == "" then mdSoFar = mdPart
    else mdSoFar = mdSoFar"/"mdPart
    call SysMkDir mdSoFar
  end
  return

copy: procedure
  use arg cpFrom, cpTo
  inp = .stream~new(cpFrom)
  if inp~query("exists") == "" then raise syntax 93.900 array("build: missing" cpFrom)
  inp~open("read")
  data = inp~charIn(1, inp~chars)
  inp~close
  out = .stream~new(cpTo)
  out~open("write replace")
  out~charOut(data)
  out~close
  say "  wrote" cpTo "("length(data) "bytes)"
  return
