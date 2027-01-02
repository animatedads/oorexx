#!/usr/bin/env rexx
/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* mkkit.rex -- assemble the ooDialog Linux kit: the Qt6 renderer, the ooDialog classes it runs, the built
 * ooDialog Designer page, the Designer's tests and examples, and the kit's tools, as one tarball.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-23.
 *
 *   rexx tools/mkkit.rex --version V --wasm OODIALOG_WASM_DIR --designer DESIGNER_PACKAGE_DIR
 *                        --packages ALCHEMY_PACKAGES_DIR --out DIR [--notes FILE]
 *                        [--samples OODIALOG_SAMPLES_DIR [--pdfkit DIR]]
 *
 * --samples (upstream ooRexx's samples/windows/oodialog) puts the renderer's whole suite in the kit
 * (suite/: oodialog-wasm's tests, the samples, and with --pdfkit the print test's tree; tests/steps:
 * the Qt steps), for "kittest.rex --suite".
 *
 * Run in oodialog-qt6 with the library built (build/liboodqt.so).  DESIGNER_PACKAGE_DIR is an
 * oorexx_oodialog_designer package whose site/ has been built (its tools/make.sh).  The alchemy
 * packages give the logging (oorexx_logging_v0.7, oorexx_logging_stream_target_v0.1) and the resource
 * reader (the newest oorexx_win_resources_vN.M, carried as packages/oorexx_win_resources).  --notes FILE is added to VERSIONS.txt (the inputs' commits).
 * Writes DIR/oodialog-linux-kit-V/ and DIR/oodialog-linux-kit-V.tar.gz.
 */
parse arg argline
opt. = ""
do while argline \= ""
  parse var argline word value argline
  if word~left(2) \== "--" | value == "" then do
    .error~lineout("usage: rexx tools/mkkit.rex --version V --wasm DIR --designer DIR --packages DIR --out DIR [--notes FILE]")
    exit 2
  end
  opt.[word~substr(3)~upper] = value
end
here = filespec("location", .context~package~name)~strip("T", "/")
here = here~left(here~lastPos("/") - 1)                 -- oodialog-qt6
progress = .ToolProgress~new("mkkit", .context~package, "RUN")
log = progress~logger
do need over .array~of("VERSION", "WASM", "DESIGNER", "PACKAGES", "OUT")
  if opt.need == "" then do
    log~log(.Log~ERROR, "missing --"need~lower)
    exit 2
  end
end
name = "oodialog-linux-kit-"opt.VERSION
kit = opt.OUT"/"name
-- the resource reader: the newest oorexx_win_resources_vN.M in --packages (v0.2 answers ResourceImage's
-- resourceData), carried as packages/oorexx_win_resources/ so the kit's REXX_PATH does not name a version
call SysFileTree opt.PACKAGES"/oorexx_win_resources_v*", "found.", "DO"
reader = ""; best = -1
do k = 1 to found.0
  v = filespec("name", found.k)~substr(length("oorexx_win_resources_v") + 1)
  parse var v major "." minor
  if \major~datatype("W") | \minor~datatype("W") then iterate
  if major * 1000 + minor > best then do; best = major * 1000 + minor; reader = v; end
end
if reader == "" then reader = "0.1"                     -- (then the missing input is reported below)
readerDir = "oorexx_win_resources_v"reader
log~log(.Log~INFO, "resource reader:" readerDir)
inputs = .array~of(here"/build/liboodqt.so", opt.WASM"/dist/oodWeb.cls", opt.DESIGNER"/site/designer.html", opt.DESIGNER"/site/rexx.wasm", -
  opt.PACKAGES"/oorexx_logging_v0.7/src/LoggingCore.cls", opt.PACKAGES"/oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls", -
  opt.PACKAGES"/"readerDir"/src/WinResources.cls")
do f over inputs                                          -- check the line and the parachute
  if \sysFileExists(f) then do
    log~log(.Log~ERROR, "missing input:" f)
    exit 1
  end
end
log~log(.Log~INFO, "assembling" kit)
address system 'rm -rf "'kit'" && mkdir -p "'kit'"/lib "'kit'"/rexx "'kit'"/renderer-src "'kit'"/tools "'kit'"/tests "'kit'"/designer'
call copy here"/build/liboodqt.so", kit"/lib/"
do f over .array~of("ooDialog.cls", "oodWeb.cls", "ooShapes.cls")
  call copy opt.WASM"/dist/"f, kit"/rexx/"
end
-- oodPrint.cls (printing, oodialog-wasm v0.20.0 on): a program requires it itself; kits 0.1 to 0.5 left it out (v0.19.0)
if sysFileExists(opt.WASM"/dist/oodPrint.cls") then call copy opt.WASM"/dist/oodPrint.cls", kit"/rexx/"
-- from oodialog-wasm v0.31.0 the KDE icons (LGPL) are a file of their own, read from beside oodWeb.cls
kdeFile = sysFileExists(opt.WASM"/dist/oodKdeIcons.txt")
if kdeFile then call copy opt.WASM"/dist/oodKdeIcons.txt", kit"/rexx/"
-- v0.19.0: the host's oodWeb.cls (src/host) stands where ooDialog.cls looks, and ooDialog/WASM's own, unchanged,
-- is in rexx/ood/ with its icons: so .oodn gets the resource reader before the program starts
address system 'mkdir -p "'kit'/rexx/ood" && mv "'kit'/rexx/oodWeb.cls" "'kit'/rexx/ood/"'
if kdeFile then address system 'mv "'kit'/rexx/oodKdeIcons.txt" "'kit'/rexx/ood/"'
call copy here"/src/host/oodWeb.cls", kit"/rexx/"
call copy here"/src/js.cls", kit"/rexx/"
call copy here"/native/oodqt.cpp", kit"/renderer-src/"
call copy here"/native/oodqt_sound.h", kit"/renderer-src/"     -- v0.47.0: without it the library cannot be built from the kit
call copy here"/native/CMakeLists.txt", kit"/renderer-src/"
call copy here"/RENDERER_CONTRACT.md", kit"/renderer-src/"
call copy here"/README.md", kit"/renderer-src/README-renderer.md"
do p over .array~of("oorexx_logging_v0.7/src/LoggingCore.cls", "oorexx_logging_v0.7/src/MethodInterposition.cls", -
                    "oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls", readerDir"/src/WinResources.cls")
  target = kit"/packages/"p
  if p~startsWith("oorexx_win_resources_v") then target = kit"/packages/oorexx_win_resources/src/WinResources.cls"
  address system 'mkdir -p "'filespec("location", target)'"'
  call copy opt.PACKAGES"/"p, target
end
address system 'cp "'here'"/kit/tools/* "'kit'"/tools/'
do f over .array~of("oodqt_test.rex", "OodQtTest.cls", "WindowsNames.cls")
  call copy here"/tools/"f, kit"/tools/"
end
-- in the kit the runner finds its logging beside it, not on REXX_PATH
call rewrite kit"/tools/OodQtTest.cls", '::requires "LogStreamTarget.cls"', '::requires "../packages/oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls"'
if opt.SAMPLES \== "" then do           -- the renderer's whole suite (kittest.rex --suite)
  address system 'mkdir -p "'kit'"/suite/oodialog-wasm "'kit'"/suite/samples'
  address system 'cp -r "'opt.WASM'"/tests "'kit'"/suite/oodialog-wasm/ && cp -r "'opt.SAMPLES'"/. "'kit'"/suite/samples/ && cp -r "'here'"/tests/steps "'here'"/tests/qt "'kit'"/tests/'
  if SysIsFileDirectory(opt.WASM"/demos/oopaint") then   -- ooPaint (v0.21.0): its tests t42 and t43 run with its own folder as the tree
    address system 'mkdir -p "'kit'"/suite/oodialog-wasm/demos && cp -r "'opt.WASM'"/demos/oopaint "'kit'"/suite/oodialog-wasm/demos/'
  if opt.PDFKIT \== "" then address system 'mkdir -p "'kit'"/suite/pdfkit && cp -r "'opt.PDFKIT'"/. "'kit'"/suite/pdfkit/'
  call copy here"/tools/oodqt_suite.rex", kit"/tools/"
end
address system 'cp -r "'here'"/kit/tests/kit "'kit'"/tests/'
address system 'mkdir -p "'kit'"/tests/designer-qt "'kit'"/tests/designer-gen'
address system 'cd "'opt.DESIGNER'"/tests/qt && cp *.rex *.steps *.expect "'kit'"/tests/designer-qt/ && rm -f "'kit'"/tests/designer-qt/make.rex'
address system 'cp "'opt.DESIGNER'"/tests/gen/* "'kit'"/tests/designer-gen/'
address system 'cp -r "'opt.DESIGNER'"/site/. "'kit'"/designer/'
call copy here"/kit/README.md", kit"/"
call rewrite kit"/README.md", "@VERSION@", opt.VERSION        -- the kit's version in its own commands
-- the licences: the kit's own (ooDialog's, CPL 1.0) and those of what it carries
call copy here"/CPLv1.0.txt", kit"/"
hasKde = sysFileExists(opt.WASM"/src/kde/COPYING-ICONS")
if hasKde then call copy opt.WASM"/src/kde/COPYING-ICONS", kit"/rexx/COPYING-ICONS"
-- from oodialog-wasm v0.29.0 its tree states its licence (LICENSE, CPL 1.0) and what each part is under (NOTICE.md)
wasmLicence = sysFileExists(opt.WASM"/LICENSE") & sysFileExists(opt.WASM"/NOTICE.md")
if wasmLicence then do
  call copy opt.WASM"/LICENSE", kit"/rexx/LICENSE-oodialog-wasm.txt"
  call copy opt.WASM"/NOTICE.md", kit"/rexx/NOTICE-oodialog-wasm.md"
end
notice = .array~new
notice~append("ooDialog Linux kit" opt.VERSION "-- licences")
notice~append("")
notice~append("The kit's own files (tools/, tests/kit/, rexx/js.cls, renderer-src/, lib/liboodqt.so) are made available under the")
notice~append("Common Public License v1.0 (CPLv1.0.txt; https://www.oorexx.org/license.html), the licence of ooDialog and ooRexx.")
notice~append("Copyright (c)" left(date("S"), 4) "Tom Dyer, Rasen Falcon, Alchemy project.  Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), Claude (Fable 5.2).")
notice~append("")
notice~append("It carries:")
if wasmLicence then do
  notice~append("- rexx/ooDialog.cls, ood/oodWeb.cls, ooShapes.cls, oodPrint.cls: ooDialog/WASM, by Claude (Fable 5.2) for Tom Dyer: Common Public License")
  notice~append("  v1.0, as its tree states (rexx/LICENSE-oodialog-wasm.txt; what each part is under: rexx/NOTICE-oodialog-wasm.md).")
  notice~append("  ooDialog.cls is generated from ooDialog's own classes and keeps their licence header (IBM, Rexx Language Association).")
end
else do
  notice~append("- rexx/ooDialog.cls, oodWeb.cls, ooShapes.cls: ooDialog/WASM, by Claude (Fable 5.2) for Tom Dyer; no licence is stated in")
  notice~append("  that tree: it is meant to be ooDialog's, CPL 1.0, like this kit.")
end
if opt.SAMPLES \== "" then do
  notice~append("- suite/samples/: the ooDialog samples of ooRexx (samples/windows/oodialog), unchanged: Common Public License v1.0,")
  notice~append("  IBM Corporation and the Rexx Language Association, as each file's header says.")
  notice~append("- suite/oodialog-wasm/tests/ and demos/oopaint/ (ooPaint): ooDialog/WASM's, under its licence above; tests/steps/ and tests/qt/ (the renderer's own tests, kit 0.10): this kit's own.")
end
if hasKde then do
  where = "embedded in rexx/oodWeb.cls"
  if kdeFile then where = "in rexx/ood/oodKdeIcons.txt"
  notice~append("- the KDE Breeze icons" where "(Windows' system images): GNU LGPL version 3 or later, with the")
  notice~append("  clarification in rexx/COPYING-ICONS; https://github.com/KDE/breeze-icons, unchanged copies.")
end
-- from v0.25 the Designer states its licence (CPLv1.0.txt, and NOTICE for the parts that are others')
designerLicence = sysFileExists(opt.DESIGNER"/NOTICE") & sysFileExists(opt.DESIGNER"/CPLv1.0.txt")
if designerLicence then do
  call copy opt.DESIGNER"/NOTICE", kit"/designer/NOTICE-designer.txt"
  notice~append("- designer/: the ooDialog Designer page, by Claude (Opus 5.5) for Tom Dyer (its Database Lab by ChatGPT (GPT-6)): Common")
  notice~append("  Public License v1.0, as its package states (designer/NOTICE-designer.txt says which parts are others').  In it:")
end
else do
  notice~append("- designer/: the ooDialog Designer page, by Claude (Opus 5.5) for Tom Dyer (its Database Lab by ChatGPT (GPT-6)); no licence")
  notice~append("  is stated in its package.  In it:")
end
notice~append("  - the ooRexx/WASM runtime (rexx.wasm, rexx.data, rexx.js, ooRexx*.js, js-realm.js, serve.mjs) by Josep Maria Blasco:")
notice~append("    ooRexx under CPL 1.0 (designer/CPLv1.0.txt), his own code under the Apache License 2.0 (designer/LICENSE-Apache-2.0.txt);")
notice~append("  - polygon-clipping.umd.min.js: MIT licence, in the file;")
if sysIsFileDirectory(kit"/designer/rexx-parser") then -
  notice~append("  - designer/rexx-parser/: Josep Maria Blasco's Rexx Parser, Apache License 2.0, with its LICENSE, LICENSE-CPL and NOTICE;")
else notice~append("  - the Rexx Parser: part of the ooRexx/WASM runtime (parser.cls), under its licences above;")
notice~append("  - designer/ood/: ooDialog/WASM's classes, as rexx/ above;")
notice~append("  - designer/data/ and the plugins: Alchemy packages (alchemy_objects, nosqlserver, oorexx_mapped_objects, oorexx_crypto and")
notice~append("    others): no licence is stated in their packages.")
notice~append("- packages/: Alchemy's oorexx_logging and oorexx_logging_stream_target (the tools' progress log) and oorexx_win_resources")
notice~append("  ("readerDir", the .res/.dll reader, in packages/oorexx_win_resources/): no licence is stated in their packages.")
notice~append("- The Qt 6 libraries are not in the kit: liboodqt.so links to the system's own (LGPL v3).")
call charout kit"/NOTICE.txt", notice~makeString("L", "0a"x) || "0a"x
call charout kit"/NOTICE.txt"
-- what went in
versions = .array~new
versions~append("ooDialog Linux kit" opt.VERSION "-- assembled" date("S") time() "by tools/mkkit.rex")
versions~append("Architecture: Tom Dyer.  Kit and renderer: Claude (Opus 5.5, Fable 5.2, Sonnet 5.6, Opus 5.6).  ooDialog/WASM classes: Claude (Fable 5.2), v0.33.0, v0.34.0 and v0.35.1 Claude (Opus 5.5).")
versions~append("Designer: Claude (Opus 5.5); its Database Lab: ChatGPT (GPT-6).  ooRexx/WASM runtime: Josep Maria Blasco.")
versions~append("")
versions~append("renderer: oodialog-qt6" self_version(here"/native/oodqt.cpp"))
if opt.NOTES \== "" then do
  s = .stream~new(opt.NOTES)
  versions~appendAll(s~arrayIn)
  s~close
end
call charout kit"/VERSIONS.txt", versions~makeString("L", "0a"x) || "0a"x
call charout kit"/VERSIONS.txt"
address system 'chmod +x "'kit'"/tools/*.rex'
address system 'cd "'kit'" && find . -type f ! -name MANIFEST.sha256 | sort | xargs -d "\n" sha256sum > MANIFEST.sha256'
address system 'cd "'opt.OUT'" && tar czf "'name'.tar.gz" "'name'"'
if rc \= 0 then do
  log~log(.Log~ERROR, "tar failed")
  exit 1
end
log~log(.Log~INFO, "wrote" opt.OUT"/"name".tar.gz")
exit 0

copy: procedure expose log
  use arg from, to
  address system 'cp "'from'" "'to'"'
  if rc \= 0 then do
    log~log(.Log~ERROR, "could not copy" from)
    exit 1
  end
  return

rewrite: procedure expose log
  use arg file, old, new
  s = .stream~new(file)
  text = s~charIn(1, s~chars)
  s~close
  if text~pos(old) == 0 then do
    log~log(.Log~ERROR, "rewrite: not found in" file":" old)
    exit 1
  end
  s~open("write replace")
  s~charOut(text~changeStr(old, new))
  s~close
  return

self_version: procedure                    -- the version string the renderer reports
  use arg cpp
  s = .stream~new(cpp)
  text = s~charIn(1, s~chars)
  s~close
  parse var text '"oodqt",' . '"' v '"'          -- the package entry: "oodqt", "N.N.N"
  return "v"v

::requires "LogStreamTarget.cls"
