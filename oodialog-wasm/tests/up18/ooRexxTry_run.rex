/* ooRexxTry_run: upstream's ooRexxTry (samples/windows/oodialog/ooRexxTry), unchanged, on Linux (v0.30.0).
   It needs winsystm.cls for WindowsClipboard and RexxUtil's SysIni for oorexxtry.ini, which only
   ooRexx for Windows has; this renderer's winsystm.cls and winrexxutil.cls give both.  The steps type
   Rexx into the Code box, run it, and check what it said, returned and reported, then copy the Says box to
   the clipboard from the menu (Tools, Copy, Says) and exit; the program writes its window and font to oorexxtry.ini.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22. */
call "ooRexxTry.rex"
say "ini fn" SysIni("oorexxtry.ini", "oorexxtry", "fn") "fs" SysIni("oorexxtry.ini", "oorexxtry", "fs")
says = .WindowsClipboard~new~paste                 -- Tools, Copy, Says put the Says box there
say "clipboard [" || says~strip("T", "0a0d"x) || "]"
say "ooRexxTry ended"
::requires "winsystm.cls"
