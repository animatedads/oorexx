/* oodbuild.rex -- build dist/ for ooDialog/WASM.
 * Architecture: Tom Dyer.  Code: Claude (Fable 5.2).
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * This program and the accompanying materials are made available under the terms of the
 * Common Public License v1.0, which accompanies this distribution (file LICENSE), the
 * licence of ooDialog itself. A copy is also at https://www.oorexx.org/license.html
 * usage: rexx tools/oodbuild.rex   (from the project directory)
 * Steps, each logged: generate ooDialog.cls from upstream; embed the page
 * runtime into oodWeb.cls; write the KDE icons (src/kde, taken by tools/oodkde.rex) to
 * dist/oodKdeIcons.txt, a file of their own because their licence is another;
 * copy ooShapes.cls. */
say "oodbuild: generating ooDialog.cls"
call "tools/oodgen.rex" "upstream/ooDialog src/patches.txt dist"
if result \== 0 then do
  say "oodbuild: generator failed, rc" result
  return 1
end
say "oodbuild: embedding oodialog-web.js into oodWeb.cls"
js = .stream~new("src/oodialog-web.js")~~open("READ")
jsLines = js~arrayIn
js~close
in = .stream~new("src/oodWeb.cls")~~open("READ")
out = .stream~new("dist/oodWeb.cls")~~open("WRITE REPLACE")
do line over in~arrayIn
  if line == "@@OODJS@@" then do jl over jsLines
    out~lineout(jl)
  end
  else out~lineout(line)
end
in~close
/* SysIni (v0.43.0): the routines of src/winrexxutil.cls go into oodWeb.cls, so that no page or
   kit that loads the layer needs one more file.  src/winrexxutil.cls is the ooDialog Qt6 chat's
   file (oodialog-qt6/src/winrexxutil.cls), kept byte for byte; its header is not repeated. */
say "oodbuild: adding the routines of winrexxutil.cls (SysIni) to oodWeb.cls"
util = .stream~new("src/winrexxutil.cls")~~open("READ")
utilLines = util~arrayIn
util~close
out~lineout("")
out~lineout("/* From winrexxutil.cls (ooDialog Qt6 renderer, Claude (Opus 5.5) for Tom Dyer; CPL 1.0): RexxUtil")
out~lineout("   functions that only ooRexx for Windows has.  Added here by tools/oodbuild.rex, unchanged. */")
started = .false
do line over utilLines
  if \started then if line~strip~left(2) == "::" then started = .true
  if started then out~lineout(line)
end
out~close
/* The KDE icons go to a file of their own, not into oodWeb.cls: they are under the GNU LGPL
   and oodWeb.cls is under the CPL.  One line for each row of src/kde-icons.map:
   type id symbol name base64(SVG). */
say "oodbuild: writing the KDE icons of src/kde to dist/oodKdeIcons.txt"
map = .stream~new("src/kde-icons.map")~~open("READ")
icons = .stream~new("dist/oodKdeIcons.txt")~~open("WRITE REPLACE")
icons~lineout("# KDE Breeze icons, unchanged, from https://github.com/KDE/breeze-icons")
icons~lineout("# Licence: GNU Lesser General Public License, version 3 or later (see COPYING-ICONS).")
icons~lineout("# This file is data only and is not under the licence of ooDialog/WASM.")
icons~lineout("# The SVG files it is made from are in src/kde of the port, and in kde/ of a package.")
icons~lineout("# Each line: type id symbol name base64(SVG).  Made by tools/oodbuild.rex.")
rows = 0
do row over map~arrayIn
  row = row~strip
  if row == "" | row~left(1) == "#" then iterate
  parse var row type id symbol file .
  name = filespec("NAME", file)
  svg = .stream~new("src/kde/"name)
  if svg~open("READ") \== "READY:" then do
    say "oodbuild: FAIL src/kde/"name "is missing; run tools/oodkde.rex"
    return 1
  end
  bytes = svg~charIn(1, svg~chars)
  svg~close
  icons~lineout(type id symbol name bytes~encodeBase64)
  rows = rows + 1
end
map~close
icons~close
say "oodbuild:" rows "icon rows"
say "oodbuild: copying ooShapes.cls"
shapes = .stream~new("src/ooShapes.cls")~~open("READ")
copy = .stream~new("dist/ooShapes.cls")~~open("WRITE REPLACE")
copy~arrayOut(shapes~arrayIn)
shapes~close
copy~close
say "oodbuild: copying oodPrint.cls"
printFrom = .stream~new("src/oodPrint.cls")~~open("READ")
printTo = .stream~new("dist/oodPrint.cls")~~open("WRITE REPLACE")
printTo~arrayOut(printFrom~arrayIn)
printFrom~close
printTo~close
say "oodbuild: copying winsystm.cls"                    -- (v0.43.0) the Qt6 chat's file, byte for byte: WindowsClipboard off Windows
sysFrom = .stream~new("src/winsystm.cls")~~open("READ")
sysTo = .stream~new("dist/winsystm.cls")~~open("WRITE REPLACE")
sysTo~arrayOut(sysFrom~arrayIn)
sysFrom~close
sysTo~close
say "oodbuild: copying the five .cls files and oodKdeIcons.txt to site/ for the demo page"
do name over .array~of("ooDialog.cls", "oodWeb.cls", "ooShapes.cls", "oodPrint.cls", "winsystm.cls", "oodKdeIcons.txt")
  from = .stream~new("dist/"name)~~open("READ")
  to = .stream~new("site/"name)~~open("WRITE REPLACE")
  to~arrayOut(from~arrayIn)
  from~close
  to~close
end
say "oodbuild: done"
return 0
