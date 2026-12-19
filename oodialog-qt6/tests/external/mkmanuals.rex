#!/usr/bin/env rexx
/*----------------------------------------------------------------------------*/
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
/* This program and the accompanying materials are made available under      */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution (CPLv1.0.txt).  https://www.oorexx.org/license.html            */
/*----------------------------------------------------------------------------*/
/* mkmanuals.rex -- the fixture for tests/external/manualsgui.qt.steps: three small PDF manuals with a Title,
 * text on each page that pdftotext reads, and a settings file for Shmuel Metz's manuals tool that points at them
 * and starts a recording viewer instead of a real one.
 *
 *   rexx tests/external/mkmanuals.rex DIR
 *
 * writes three PDFs in DIR/docs/pdfs, DIR/catalog with a downloads.txt that names a file that is not there,
 * DIR/viewer.sh (it appends how it was called to DIR/viewer.log) and DIR/manuals.ini.  Then, as the README beside this file says, "manuals.rex ADD FOLDER z/OS 3.2 DIR/docs/pdfs"
 * catalogues them, and manualsgui.qt.steps runs against it.  The PDFs are written by hand (PDF 1.4, one
 * Helvetica font, one content stream a page); no PDF library is needed.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-15. */
parse arg dir .
if dir == "" then do
  .error~lineout("usage: rexx mkmanuals.rex DIR")
  exit 1
end
dir = qualify(dir)
call SysMkDir dir
call SysMkDir dir"/docs"
call SysMkDir dir"/docs/pdfs"
call SysMkDir dir"/catalog"
docs = .array~of(,
  .array~of("zosauth.pdf", "SA23-1371-60 z/OS MVS Programming: Authorized Assembler Services Guide",,
            "Introduction to authorized programs.", "Dynamic allocation with SVC 99 builds a request block.",,
            "Recovery: ESTAE and FRR routines.", "SVC 99 text units: DALDDNAM and DALDSNAM."),,
  .array~of("zvmcp.pdf", "SC24-6290-75 z/VM CP Commands and Utilities Reference",,
            "CP commands overview.", "QUERY VIRTUAL shows the virtual machine.", "LINK and DETACH minidisks.",,
            "SPOOL and TAG commands."),,
  .array~of("odd name's 50%.pdf", "GC28-1234-00 A Manual With 'Quotes' and % in its title",,
            "A page about nothing.", "Dynamic allocation is mentioned here too."))
do d over docs
  call writePdf dir"/docs/pdfs/"d[1], d[2], d~section(3)
end
viewer = dir"/viewer.sh"
call writeLines viewer, .array~of("#!/bin/sh", "# a PDF viewer for the test: records how it was called",,
  'echo "$(date +%T) $*" >>' "'"dir"/viewer.log'")
address system 'chmod +x "'viewer'"'
call writeLines dir"/manuals.ini", .array~of(,
  "; settings for manualsgui.qt.steps (tests/external/mkmanuals.rex)",,
  "[directories]", "documents =" dir"/docs", "catalog =" dir"/catalog", "",,
  "[folders]", "Test PDFs =" dir"/docs/pdfs", "",,
  "[packages]", "managers = auto", "",,
  "[PDF viewers]", "default = recorder", "recorder =" viewer "%f [--page %p]", "",,
  "[web browsers]", "default = recorder", "recorder =" viewer "%u")
-- a download whose file has gone: Show must report it (manuals.cls's "no such document"); 8 columns apart by tabs
call writeLines dir"/catalog/downloads.txt", .array~of(,
  .array~of("# file", "product", "release", "title", "form", "url", "downloaded", "bytes")~makeString("L", "09"x),,
  .array~of(dir"/docs/gone.pdf", "Missing", "1.0", "A manual that has gone", "XX00-0000-00",,
            "https://example.com/gone.pdf", "2026-12-15", "1234")~makeString("L", "09"x))
say "wrote" docs~items "PDFs," viewer"," dir"/catalog/downloads.txt and" dir"/manuals.ini"
return 0

::routine writeLines                                  -- a text file from an array of lines
  use arg file, list
  call SysFileDelete file
  s = .stream~new(file)~~open("write replace")
  do l over list; s~lineout(l); end
  s~close

::routine writePdf                               -- title in the Info dictionary and at the top of each page
  use arg file, title, pages
  objs = .array~new
  objs~append("<< /Type /Catalog /Pages 2 0 R >>")
  kids = ""
  do i = 1 to pages~items; kids = kids (4 + 2 * (i - 1)) "0 R"; end
  objs~append("<< /Type /Pages /Kids [" || kids~strip "] /Count" pages~items ">>")
  objs~append("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
  do i = 1 to pages~items
    text = "BT /F1 14 Tf 56 780 Td (" || esc(title) || ") Tj 0 -40 Td (" || esc(pages[i]) || ") Tj ET"
    objs~append("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents" (5 + 2 * (i - 1)) "0 R >>")
    objs~append("<< /Length" text~length ">>" || "0a"x || "stream" || "0a"x || text || "0a"x || "endstream")
  end
  objs~append("<< /Title (" || esc(title) || ") /Producer (mkmanuals.rex) >>")
  out = "%PDF-1.4" || "0a"x
  at = .array~new
  do i = 1 to objs~items
    at[i] = out~length
    out = out || i "0 obj" || "0a"x || objs[i] || "0a"x || "endobj" || "0a"x
  end
  xref = out~length
  out = out || "xref" || "0a"x || "0" (objs~items + 1) || "0a"x || "0000000000 65535 f " || "0a"x
  do i = 1 to objs~items; out = out || at[i]~right(10, "0") "00000 n " || "0a"x; end
  out = out || "trailer" || "0a"x || "<< /Size" (objs~items + 1) "/Root 1 0 R /Info" objs~items "0 R >>" || "0a"x
  out = out || "startxref" || "0a"x || xref || "0a"x || "%%EOF" || "0a"x
  call SysFileDelete file
  s = .stream~new(file)~~open("write replace")
  s~charout(out)
  s~close

::routine esc                                    -- a PDF string's own \ ( and )
  use arg t
  return t~changeStr("\", "\\")~changeStr("(", "\(")~changeStr(")", "\)")
