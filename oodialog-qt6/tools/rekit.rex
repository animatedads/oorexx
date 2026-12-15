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
 *   rexx tools/rekit.rex --base KITDIR --version V --out DIR [--notes FILE]
 *
 * mkkit.rex assembles a kit from all its inputs: an oodialog-wasm tree, the built Designer page, the alchemy
 * packages, upstream's samples and the print kit.  When none of those has changed, this takes them from the
 * unpacked kit KITDIR, and takes from this checkout what is the renderer's own: lib/liboodqt.so (build/),
 * renderer-src/, rexx/js.cls and the host rexx/oodWeb.cls, tools/, tests/steps/, tests/qt/, tests/external/,
 * tests/kit/, the kit's README.md and CPLv1.0.txt.  NOTICE.txt is the base kit's, with the new version.
 * VERSIONS.txt says what this kit is based on, then keeps the base kit's lines.  MANIFEST.sha256 is made again,
 * and DIR/oodialog-linux-kit-V.tar.gz written.  The log goes through oorexx_logging (ToolProgress), as mkkit's.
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
    .error~lineout("usage: rexx tools/rekit.rex --base KITDIR --version V --out DIR [--notes FILE]")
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
call copy here"/native/CMakeLists.txt", kit"/renderer-src/"
call copy here"/RENDERER_CONTRACT.md", kit"/renderer-src/"
call copy here"/README.md", kit"/renderer-src/README-renderer.md"
call copy here"/src/host/oodWeb.cls", kit"/rexx/"
call copy here"/src/js.cls", kit"/rexx/"
call copy here"/CPLv1.0.txt", kit"/"
address system 'cp "'here'"/kit/tools/* "'kit'"/tools/'
do f over .array~of("oodqt_test.rex", "OodQtTest.cls", "WindowsNames.cls")
  call copy here"/tools/"f, kit"/tools/"
end
call rewrite kit"/tools/OodQtTest.cls", '::requires "LogStreamTarget.cls"', '::requires "../packages/oorexx_logging_stream_target_v0.1/src/LogStreamTarget.cls"'
do d over .array~of("steps", "qt", "external")
  if \sysIsFileDirectory(here"/tests/"d) then iterate
  address system 'rm -rf "'kit'/tests/'d'" && cp -r "'here'/tests/'d'" "'kit'/tests/"'
end
address system 'rm -rf "'kit'/tests/kit" && cp -r "'here'/kit/tests/kit" "'kit'/tests/"'
call copy here"/kit/README.md", kit"/"
call rewrite kit"/README.md", "@VERSION@", opt.VERSION
call rewrite kit"/NOTICE.txt", "ooDialog Linux kit" baseVersion~strip "--", "ooDialog Linux kit" opt.VERSION "--"
-- what it is
old = .stream~new(base"/VERSIONS.txt")~arrayIn
versions = .array~new
versions~append("ooDialog Linux kit" opt.VERSION "-- assembled" date("S") time() "by tools/rekit.rex from kit" baseVersion~strip)
versions~append("Architecture: Tom Dyer.  Kit and renderer: Claude (Opus 5.5).")
versions~append("")
versions~append("renderer: oodialog-qt6" self_version(here"/native/oodqt.cpp") "(lib/, renderer-src/, rexx/js.cls, rexx/oodWeb.cls, tools/, tests/steps, tests/qt, tests/external, tests/kit: this kit's)")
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
