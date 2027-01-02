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

/* run_all.rex -- the ooDialog Designer's ooRexx tests, each in a process of
   its own (t05 must start with nothing set up), in a scratch directory (t01
   and t03 write files).  A running log: one line as each test starts and
   one as it ends, with its result.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx run_all.rex PACKAGE_ROOT [test ...]
     REXX_PATH must hold PACKAGE_ROOT/src and PACKAGE_ROOT/tests.  t02
     needs ooRexx's own parser.cls (the Rexx Parser, part of ooRexx since
     trunk r13591; ooRexx/WASM 0.2.5): on an ooRexx without it, t02 is
     skipped, and says so (v0.25).  t06 to t09 need the
     plugins laid out with the estate files they use: with ESTATE_PACKAGES
     set (the estate's packages/), tools/plugins.rex lays them out in the
     scratch directory (if that fails, they fail); else the built
     site/plugins is used; else they are skipped, and say so.  So is t27
     (the agent box, v0.49), which also needs a POSIX system.  For t07 to t09 this adds the plugin's paths (plugins/index.txt) to REXX_PATH, since ooRexx
     reads REXX_PATH only as it starts.
   Exit: the number of tests that failed.

   The log is written with SAY, not through oorexx_logging: its v0.7 targets
   are memory and queue targets, which hold events for later; none writes a
   line as it happens, and a run log that appears only at the end is the black
   box this log exists to avoid. */
-- PACKAGE_ROOT may hold blanks (C:\Users\A B\Downloads\...): a shell removes
-- the quotes and ooRexx joins the words, so the test names (tNN_name) are
-- taken from the end and the rest is the root; quotes left by a Windows
-- shell are removed.  (v0.19: before, the first word was the root.)
parse arg all
all = all~strip
names = ""
do while all~words > 1
  w = all~word(all~words)
  if \(w~left(1)~caselessEquals("t") & w~substr(2, 2)~datatype("W") & w~substr(4, 1) == "_") then leave
  names = w names
  all = all~subWord(1, all~words - 1)
end
root = all~strip
if root~left(1) == '"' & root~right(1) == '"' & root~length > 1 then root = root~substr(2, root~length - 2)
if root == "" then do
  say "usage: rexx run_all.rex PACKAGE_ROOT [test ...]"
  return 99
end
root = .File~new(root)~absolutePath       -- the tests run in a scratch directory
tests = .array~new
if names~strip == "" then names = "t01_model t02_graph t03_nls t04_ui t05_fresh t06_plugins t07_assist t08_git t09_ssc t10_binding t11_game t12_richedit t13_assist t14_search t15_scroll_drop t16_flowchart t17_components t18_studio t19_codeflow t20_classes t21_json_xml t22_languages t23_markdown t24_scm_plugins t25_scm_real t26_wire t27_agentbox t28_wire_design t29_database t30_portable t31_components t32_reader t33_project t34_views t35_layout t36_rules t37_rule_library t38_rule_dependencies t39_surface t40_page_views t41_page_files t42_undo t43_cage t44_errorplace t45_cics t46_compare t47_edittools t48_compareview t49_findfiles t50_dialogs t51_source t52_editor t53_android t54_androidwire t55_screens t56_twopanes t57_parts t58_rename t59_designcompare t60_names t61_namesrun t62_designtake t63_spell t64_bytes t65_large t66_bytediff t67_foldermerge t68_tables t69_commands t70_tablemerge t71_archive t72_pdf t73_tablemerge3 t74_characters t75_page_classes t76_charsets t77_archivemerge t78_words t79_copybook"
do t over names~space~makeArray(" ")
  tests~append(t)
end
scratch = SysTempFileName("/tmp/oodd-tests-?????")
call SysMkDir scratch
parse version v
say "run_all: ooRexx" v
say "run_all:" tests~items "tests, in" scratch
-- the plugins, with the estate files they use
plugins = ""
estate = value("ESTATE_PACKAGES", , "ENVIRONMENT")
if estate \== "" then do
  say "run_all: plugins laid out from" estate
  address system 'rexx "'root'/tools/plugins.rex" "'root'" "'estate'" "'scratch'/plugins" > "'scratch'/plugins.log" 2>&1'
  if rc = 0 then plugins = scratch"/plugins"
  else do
    say "run_all: tools/plugins.rex failed ("rc"): see" scratch"/plugins.log"
    plugins = "FAILED"            -- asked for, and not there: t06 to t09 fail
  end
end
else if SysFileExists(root"/site/plugins/index.txt") then plugins = root"/site/plugins"
if plugins == "" then say "run_all: no plugins laid out (ESTATE_PACKAGES, or tools/build.rex): t06 to t09 are skipped"
-- what each needs as arguments
needs = .directory~new
needs["T04_UI"] = root"/site"
needs["T06_PLUGINS"] = plugins
needs["T07_ASSIST"] = plugins
needs["T08_GIT"] = plugins
needs["T09_SSC"] = plugins
needs["T24_SCM_PLUGINS"] = plugins
needs["T25_SCM_REAL"] = plugins
needs["T27_AGENTBOX"] = plugins
-- REXX_PATH entries a test needs beyond the caller's
paths = .directory~new
if plugins \== "" & plugins \== "FAILED" then do
  paths["T07_ASSIST"] = pluginPaths(root, plugins, "assist")
  paths["T08_GIT"] = pluginPaths(root, plugins, "git")
  paths["T09_SSC"] = pluginPaths(root, plugins, "ssc")
  paths["T24_SCM_PLUGINS"] = plugins"/svn" || .File~pathSeparator || plugins"/cvs"
  paths["T25_SCM_REAL"] = paths["T24_SCM_PLUGINS"]
  paths["T27_AGENTBOX"] = pluginPaths(root, plugins, "agentbox")
end
-- t11 (OodGame.cls) also runs against the game core, oorexx_game_core, when
-- the estate has it (its newest version); without it those checks skip (v0.29)
if estate \== "" then do
  call SysFileTree estate"/oorexx_game_core_v*", "gc.", "DO"
  newest = ""
  do i = 1 to gc.0
    if gc.i > newest then newest = gc.i
  end
  if newest \== "" then do
    paths["T11_GAME"] = newest
    say "run_all: t11 runs against the game core in" newest
  end
end
-- t26 (Wire): the wire plugin, with Wire's own ooRexx runtime from the
-- estate package wire_direct_linux, laid out by tools/plugins.rex (v0.47)
needs["T26_WIRE"] = plugins
needs["T28_WIRE_DESIGN"] = plugins
needs["T29_DATABASE"] = plugins
needs["T31_COMPONENTS"] = plugins                 -- the components (v0.57): logon, mainframe, their estate files
needs["T32_READER"] = plugins                     -- the evidence reader (v0.58)
needs["T34_VIEWS"] = plugins                      -- plugin views (v0.62): Queue Fabric, Storage Fabric, Inspector Clouseau
needs["T43_CAGE"] = plugins                       -- Steel Cage on a view (v0.86)
needs["T36_RULES"] = plugins                      -- business rules (v0.64): ChatGPT's engine, laid out with the plugins
needs["T40_PAGE_VIEWS"] = plugins                 -- (v0.75) plugin views on the page: the rules plugin through the host
needs["T38_RULE_DEPENDENCIES"] = plugins          -- rule dependencies (v0.68): the engine's dev7 or later (else its checks skip, said)
needs["T37_RULE_LIBRARY"] = plugins               -- the rule library (v0.65): the engine's dev6 or later (else its checks skip, said)
-- t30 (portability, v0.52): the plugin's own folder, from the source; it needs nothing laid out
paths["T30_PORTABLE"] = root"/plugins/portable"
if plugins \== "" & plugins \== "FAILED" then do
  paths["T26_WIRE"] = plugins"/wire" || .File~pathSeparator || pluginPaths(root, plugins, "wire") || .File~pathSeparator || root"/examples/wire/mailreader"
  paths["T28_WIRE_DESIGN"] = paths["T26_WIRE"]
  paths["T29_DATABASE"] = plugins"/database" || .File~pathSeparator || pluginPaths(root, plugins, "database") || .File~pathSeparator || paths["T26_WIRE"]
  paths["T31_COMPONENTS"] = plugins"/logon" || .File~pathSeparator || plugins"/mainframe" || .File~pathSeparator || plugins"/estate/oorexx_crypto_v0.1/src"
  paths["T32_READER"] = plugins"/reader"
  paths["T43_CAGE"] = plugins"/cage"
  paths["T45_CICS"] = plugins"/cics" || .File~pathSeparator || plugins"/cage"
end
skipped = .array~new
failed = .array~new
-- t02 (the graph) needs ooRexx's parser.cls, which uses THROW: an older
-- ooRexx has neither, so loading it fails
parserVersion = parserLoads()
hasParser = parserVersion \== ""
-- which parser: its version, and so which tree API OodGraph reads (v0.26)
if hasParser then say "run_all: Rexx Parser" parserVersion "(ooRexx's parser.cls)"
if \hasParser then say "run_all: this ooRexx has no parser.cls (the Rexx Parser, part of ooRexx since trunk r13591; ooRexx/WASM 0.2.5): t02 is skipped"
-- t07 to t09 start their stand-in servers with a POSIX shell (node in the
-- background, kill): on Windows they are skipped, and say so
posixOnly = "T07_ASSIST T08_GIT T09_SSC T24_SCM_PLUGINS T25_SCM_REAL T27_AGENTBOX"
onWindows = .RexxInfo~platform~caselessPos("WINDOWS") > 0
do t over tests
  file = root"/tests/"t".rex"
  if \SysFileExists(file) then do
    say "run_all: MISSING" t
    failed~append(t)
    iterate
  end
  if needs~hasIndex(t~upper) & needs[t~upper] == "FAILED" then do
    say "run_all: FAIL" t "-- the plugins could not be laid out"
    failed~append(t)
    iterate
  end
  if needs~hasIndex(t~upper) & needs[t~upper] == "" then do
    say "run_all: SKIP" t "(no plugins laid out)"
    skipped~append(t)
    iterate
  end
  if \hasParser, t~upper == "T02_GRAPH" then do
    say "run_all: SKIP" t "(this ooRexx has no parser.cls: ooRexx trunk r13591+ or ooRexx/WASM 0.2.5 has it)"
    skipped~append(t)
    iterate
  end
  if onWindows, wordpos(t~upper, posixOnly) > 0 then do
    say "run_all: SKIP" t "(its stand-in servers need a POSIX shell; run it on Linux or macOS)"
    skipped~append(t)
    iterate
  end
  say "run_all: RUN" t
  started = time("E")
  args = ""
  if needs~hasIndex(t~upper) then args = '"'needs[t~upper]'"'
  -- the test runs in the scratch directory, with its REXX_PATH entries
  -- first; both set from Rexx, so that no shell syntax is needed (v0.19:
  -- "cd ... && REXX_PATH=... rexx" ran only in a POSIX shell)
  oldPath = value("REXX_PATH", , "ENVIRONMENT")
  if paths~hasIndex(t~upper) then call value "REXX_PATH", paths[t~upper] || .File~pathSeparator || oldPath, "ENVIRONMENT"
  here = directory()
  call directory scratch
  address system 'rexx "'file'"' args
  code = rc
  call directory here
  call value "REXX_PATH", oldPath, "ENVIRONMENT"
  took = format(time("E") - started, , 2)
  if code = 0 then say "run_all: PASS" t "("took"s)"
  else do
    say "run_all: FAIL" t "-- exit" code "("took"s)"
    failed~append(t)
  end
end
if skipped~items > 0 then say "run_all: skipped:" skipped~makeString("L", " ")
say "run_all:" tests~items - failed~items - skipped~items "of" tests~items "tests passed" || -
  copies(";  failed: " || failed~makeString("L", " "), failed~items > 0)
return failed~items

-- a plugin's paths = entries in plugins/index.txt, as REXX_PATH entries
-- under the laid-out plugins
-- does this ooRexx have the Rexx Parser (parser.cls) and run it?  Its
-- version ("1.0 20261126"), or "" when it has none
parserLoads: procedure
  signal on syntax name noParser
  p = .context~package~loadPackage("parser.cls")
  c = p~findClass("Rexx.Parser")
  if c == .nil then return "(version unknown)"
  if \c~hasMethod("VERSION") then return "(version unknown)"
  return c~version
noParser:
  return ""

pluginPaths: procedure
  use arg ppRoot, ppPlugins, ppId
  ppIn = .stream~new(ppRoot"/plugins/index.txt")
  ppCur = ""
  ppOut = ""
  do ppLine over ppIn~arrayIn
    ppS = ppLine~strip
    if ppS~word(1) == "plugin" then ppCur = ppS~word(2)
    if ppCur \== ppId then iterate
    parse var ppS ppKey "=" ppValue
    if ppKey~strip \== "paths" then iterate
    do ppP over ppValue~space~makeArray(" ")
      if ppOut \== "" then ppOut = ppOut || .File~pathSeparator
      ppOut = ppOut || ppPlugins"/"ppP
    end
  end
  ppIn~close
  return ppOut

