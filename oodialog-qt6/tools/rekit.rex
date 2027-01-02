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
/*----------------------------------------------------------------------------*/
/* rekit.rex -- a new kit from an existing one and this renderer checkout, when only the renderer's side has changed.
 *
 *   rexx tools/rekit.rex --base KITDIR --version V --out DIR [--notes FILE] [--wasm TREE] [--dbus PACKAGE]
 *
 * mkkit.rex assembles a kit from all its inputs: an oodialog-wasm tree, the built Designer page, the alchemy
 * packages, upstream's samples and the print kit.  When none of those has changed, this takes them from the
 * unpacked kit KITDIR, and takes from this checkout what is the renderer's own: lib/liboodqt.so (build/),
 * renderer-src/, rexx/js.cls and the host rexx/oodWeb.cls (with --wasm, rexx/winsystm.cls is the layer's), tools/, tests/steps/, tests/qt/, tests/qtsamples/, tests/external/,
 * tests/kit/, the kit's README.md and CPLv1.0.txt.  NOTICE.txt is the base kit's, with the new version.
 * VERSIONS.txt says what this kit is based on, then keeps the base kit's lines.  MANIFEST.sha256 is made again,
 * and DIR/oodialog-linux-kit-V.tar.gz written.  The log goes through oorexx_logging (ToolProgress), as mkkit's.
 * With --wasm TREE (an oodialog-wasm tree) the ooDialog/WASM classes in rexx/ and the suite's tests and ooPaint
 * come from TREE as well, with its LICENSE, NOTICE.md and the icons' COPYING (v0.24.0); the Designer page keeps its
 * own classes (designer/ood/), as built.
 * With --dbus PACKAGE (an oorexx_dbus_native_connector package, built with its build.sh; v0.31.0) the kit carries
 * the estate's D-Bus connector for winsystm.cls's WindowsManager: rexx/dbus.cls, lib/libdbusoorexx.so and the
 * package itself in packages/, with its Apache 2.0 LICENSE.  tools/ gets this checkout's suite, sweep and
 * atspi_session.sh, and tests/qtatspi.
 *
 * Run it with REXX_PATH naming the base kit's logging packages, e.g.
 *   REXX_PATH=KITDIR/packages/oorexx_logging_v0.7/src:KITDIR/packages/oorexx_logging_stream_target_v0.1/src
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-15 (the container that held mkkit's inputs had
 * gone; the renderer's fixes for v0.23.1 needed a kit without them). */
parse arg argline
opt. = ""
do while argline \= ""
  parse var argline word value argline
  if word~left(2) \== "--" | value == "" then do
    .error~lineout("usage: rexx tools/rekit.rex --base KITDIR --version V --out DIR [--notes FILE] [--wasm TREE] [--dbus PACKAGE] [--extensions PACKAGE --designer PACKAGE]")
    exit 2
  end
  opt.[word~substr(3)~upper] = value
end
here = filespec("location", .context~package~name)~strip("T", "/")
here = here~left(here~lastPos("/") - 1)                 -- oodialog-qt6
progress = .ToolProgress~new("rekit", .context~package, "RUN")
log = progress~logger
do need over .array~of("BASE", "VERSION", "OUT")
  if opt.need == "" then do
    log~log(.Log~ERROR, "missing --"need~lower)
    exit 2
  end
end
base = qualify(opt.BASE)~strip("T", "/")
if \sysFileExists(base"/VERSIONS.txt") | \sysFileExists(base"/lib/liboodqt.so") then do
  log~log(.Log~ERROR, base "is not an unpacked kit (no VERSIONS.txt or lib/liboodqt.so)")
  exit 1
end
if \sysFileExists(here"/build/liboodqt.so") then do
  log~log(.Log~ERROR, "no build/liboodqt.so in" here": build the renderer first")
  exit 1
end
parse value .stream~new(base"/VERSIONS.txt")~lineIn with "kit" baseVersion " --"
name = "oodialog-linux-kit-"opt.VERSION
kit = qualify(opt.OUT)"/"name
log~log(.Log~INFO, "from kit" baseVersion~strip "("base") to" kit)
address system 'rm -rf "'kit'" && mkdir -p "'opt.OUT'" && cp -a "'base'" "'kit'"'
if rc \= 0 then do
  log~log(.Log~ERROR, "could not copy the base kit")
  exit 1
end
-- the renderer's own parts, from this checkout
call copy here"/build/liboodqt.so", kit"/lib/"
call copy here"/native/oodqt.cpp", kit"/renderer-src/"
call copy here"/native/oodqt_sound.h", kit"/renderer-src/"     -- v0.47.0: without it the library cannot be built from the kit
call copy here"/native/CMakeLists.txt", kit"/renderer-src/"
call copy here"/RENDERER_CONTRACT.md", kit"/renderer-src/"
call copy here"/OPTIONS_AUDIT.md", kit"/renderer-src/"
call copy here"/README.md", kit"/renderer-src/README-renderer.md"
call copy here"/src/host/oodWeb.cls", kit"/rexx/"
call copy here"/src/js.cls", kit"/rexx/"
-- winsystm.cls and SysIni (v0.35.0): one source, the layer's.  With --wasm, rexx/winsystm.cls is the layer's
-- dist/winsystm.cls (below); SysIni comes inside its oodWeb.cls, so the kit has no winrexxutil.cls (kits 0.16 to
-- 0.20 had the renderer's copy)
call SysFileDelete kit"/rexx/winrexxutil.cls"
call copy here"/CPLv1.0.txt", kit"/"
wasmLine = ""
if opt.WASM \== "" then do                         -- ooDialog/WASM's classes and its tests from TREE (as mkkit lays them out)
  w = qualify(opt.WASM)~strip("T", "/")
  do f over .array~of("ooDialog.cls", "ooShapes.cls", "oodPrint.cls")
    call copy w"/dist/"f, kit"/rexx/"
  end
  call copy w"/dist/oodWeb.cls", kit"/rexx/ood/"
  call copy w"/dist/oodKdeIcons.txt", kit"/rexx/ood/"
  if \sysFileExists(w"/dist/winsystm.cls") then do        -- v0.35.0: the only copy of winsystm.cls is the layer's
    log~log(.Log~ERROR, "no" w"/dist/winsystm.cls: winsystm.cls comes from ooDialog/WASM v0.43.1 or later")
    exit 1
  end
  call copy w"/dist/winsystm.cls", kit"/rexx/"
  call copy w"/src/kde/COPYING-ICONS", kit"/rexx/COPYING-ICONS"
  call copy w"/LICENSE", kit"/rexx/LICENSE-oodialog-wasm.txt"
  call copy w"/NOTICE.md", kit"/rexx/NOTICE-oodialog-wasm.md"
  address system 'rm -rf "'kit'/suite/oodialog-wasm" && mkdir -p "'kit'/suite/oodialog-wasm/demos" && cp -r "'w'/tests" "'kit'/suite/oodialog-wasm/" && cp -r "'w'/demos/oopaint" "'kit'/suite/oodialog-wasm/demos/"'
  parse value .stream~new(w"/dist/oodWeb.cls")~charIn(1, 4000) with '::method module_version class' . 'return "' wv '"'
  wasmLine = "ooDialog/WASM:" wv "(rexx/ and suite/oodialog-wasm, from the oodialog-wasm tree given), with its own LICENSE, NOTICE.md and COPYING-ICONS; designer/ood/ as the base kit"
  log~log(.Log~INFO, "ooDialog/WASM" wv "from" w)
end
address system 'cp "'here'"/kit/tools/* "'kit'"/tools/'
-- the suite and the sweep too (v0.31.0: before, a new kit kept its base kit's suite, so its kittest --suite
-- ran the tests that base kit knew, not this checkout's), and the AT-SPI tests' session script
do f over .array~of("oodqt_test.rex", "OodQtTest.cls", "WindowsNames.cls", "oodqt_suite.rex", "oodqt_sweep.rex", "oodqt_round.rex", "atspi_session.sh")
  call copy here"/tools/"f, kit"/tools/"
end
call rewrite kit"/tools/OodQtTest.cls", '::requires "LogStreamTarget.cls"', '::requires "../packages/oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls"'
do d over .array~of("steps", "qt", "qtsamples", "qtatspi", "external")
  if \sysIsFileDirectory(here"/tests/"d) then iterate
  address system 'rm -rf "'kit'/tests/'d'" && cp -r "'here'/tests/'d'" "'kit'/tests/"'
end
address system 'mkdir -p "'kit'/demos" && cp "'here'/tests/qt/t65_sounddemo.rex" "'kit'/demos/sounddemo.rex"'     -- v0.47.0: one source, the test's
address system 'rm -rf "'kit'/tests/kit" && cp -r "'here'/kit/tests/kit" "'kit'/tests/"'
call copy here"/kit/README.md", kit"/"
call rewrite kit"/README.md", "@VERSION@", opt.VERSION
if charin(kit"/NOTICE.txt", 1, chars(kit"/NOTICE.txt"))~pos("Coding: Claude (Opus 5.5), Claude (Fable 5.2).") > 0 then     -- v0.48.0: kits up to 0.32 only
  call rewrite kit"/NOTICE.txt", "Coding: Claude (Opus 5.5), Claude (Fable 5.2).", "Coding: Claude (Opus 5.5, Fable 5.2, Sonnet 5.6, Opus 5.6)."     -- v0.47.0: everyone who coded
call stream kit"/NOTICE.txt", "C", "CLOSE"
call rewrite kit"/NOTICE.txt", "ooDialog Linux kit" baseVersion~strip "--", "ooDialog Linux kit" opt.VERSION "--"
-- --extensions PACKAGE --designer PACKAGE (v0.44.0): the demos of oorexx_oodialog_extensions, with the classes of the
-- ooDialog Designer it stands on, into extensions/
if opt.EXTENSIONS \== "" then do
  pack = opt.EXTENSIONS~strip("T", "/"); d = opt.DESIGNER~strip("T", "/")
  if \sysFileExists(pack"/src/OodDock.cls") | \sysFileExists(d"/src/OodSplitter.cls") then do
    log~log(.Log~ERROR, "--extensions needs src/OodDock.cls and --designer needs src/OodSplitter.cls")
    exit 1
  end
  address system 'rm -rf "'kit'/docking" "'kit'/extensions" && mkdir "'kit'/extensions" && cp "'pack'"/src/*.cls "'pack'"/README.md "'pack'"/PLAN.md "'pack'"/examples/*.rex "'kit'/extensions/"'
  do f over .array~of("OodSplitter.cls", "OodSurface.cls", "OodSurfaceDlg.cls", "OodPropertyGrid.cls", "OodFormCanvas.cls")
    call copy d"/src/"f, kit"/extensions/"
  end
  log~log(.Log~INFO, "extensions from" pack)
end
-- --dbus PACKAGE (v0.31.0): the estate's D-Bus connector (dbusoorexx, Apache 2.0), built, for winsystm.cls's
-- WindowsManager over AT-SPI: dbus.cls to rexx/, libdbusoorexx.so to lib/, the package (source, LICENSE, build.sh)
-- to packages/
dbusLine = ""
if opt.DBUS \== "" then do
  d = opt.DBUS~strip("T", "/")
  if \sysFileExists(d"/.build/libdbusoorexx.so") then do
    log~log(.Log~ERROR, "no" d"/.build/libdbusoorexx.so: run the package's build.sh first")
    exit 1
  end
  call copy d"/upstream/dbus.cls", kit"/rexx/"
  call copy d"/.build/libdbusoorexx.so", kit"/lib/"
  pkgName = filespec("name", d)
  address system 'rm -rf "'kit'/packages/'pkgName'" && mkdir -p "'kit'/packages/'pkgName'" && cd "'d'" && tar cf - --exclude=./.build . | tar xf - -C "'kit'/packages/'pkgName'"'
  notice = .stream~new(kit"/NOTICE.txt")~charIn(1, 100000)
  if notice~pos("dbusoorexx") = 0 then do               -- its licence, once, beside the Qt line
    entry = "- rexx/dbus.cls, lib/libdbusoorexx.so and packages/"pkgName"/: dbusoorexx, the native ooRexx D-Bus connector"     || "0a"x || -
            "  by Rony G. Flatscher (ooRexx sandbox, unchanged; qualified in the estate by ChatGPT): Apache License 2.0," || "0a"x || -
            "  packages/"pkgName"/upstream/LICENSE.  libdbusoorexx.so links to the system's libdbus-1 (AFL 2.1 or GPL 2)." || "0a"x
    at = notice~pos("- The Qt 6 libraries are not in the kit")
    if at > 0 then notice = notice~left(at - 1) || entry || notice~substr(at)
    else notice = notice || entry
    call SysFileDelete kit"/NOTICE.txt"
    call charout kit"/NOTICE.txt", notice
    call charout kit"/NOTICE.txt"
  end
  dbusLine = "D-Bus connector: dbusoorexx (Apache 2.0; packages/"pkgName", rexx/dbus.cls, lib/libdbusoorexx.so built from it with its build.sh)"
  log~log(.Log~INFO, "D-Bus connector from" d)
end
-- what it is
old = .stream~new(base"/VERSIONS.txt")~arrayIn
versions = .array~new
versions~append("ooDialog Linux kit" opt.VERSION "-- assembled" date("S") time() "by tools/rekit.rex from kit" baseVersion~strip)
versions~append("Architecture: Tom Dyer.  Kit and renderer: Claude (Opus 5.5, Fable 5.2, Sonnet 5.6, Opus 5.6).")
versions~append("")
versions~append("renderer: oodialog-qt6" self_version(here"/native/oodqt.cpp") "(lib/, renderer-src/, rexx/js.cls, rexx/oodWeb.cls, tools/, tests/steps, tests/qt, tests/qtsamples, tests/qtatspi, tests/external, tests/kit: this kit's)")
if wasmLine \== "" then versions~append(wasmLine)
if dbusLine \== "" then versions~append(dbusLine)
if opt.NOTES \== "" then versions~appendAll(.stream~new(opt.NOTES)~arrayIn)
versions~append("")
versions~append("everything else as kit" baseVersion~strip", whose VERSIONS.txt was:")
do l over old; versions~append("  "l); end
call SysFileDelete kit"/VERSIONS.txt"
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
return 0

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
  parse var text '"oodqt",' . '"' v '"'
  return "v"v

::requires "LogStreamTarget.cls"
