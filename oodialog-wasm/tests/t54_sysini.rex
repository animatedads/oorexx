/* t54: SysIni off Windows (v0.43.0).  ooRexx for Windows has SysIni in RexxUtil; the ooDialog
   Qt6 chat wrote it in Rexx for .ini files (winrexxutil.cls), and the layer carries its routines,
   so a program that requires ooDialog.cls has SysIni on every renderer.  upstream's ooRexxTry
   keeps its window's place and font with it.  In the browser the file is in the page's file
   system, so it lasts as long as the page.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2); SysIni by Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
ini = "t54.ini"
say "set [" || SysIni(ini, "Window", "left", "120") || "] [" || SysIni(ini, "Window", "top", "40") || "] [" || SysIni(ini, "Font", "name", "Courier New") || "]"
say "get" SysIni(ini, "Window", "left") SysIni(ini, "window", "TOP") "[" || SysIni(ini, "Font", "name") || "]"
say "missing key" SysIni(ini, "Window", "width") "missing app" SysIni(ini, "Nothing", "left")
say "change [" || SysIni(ini, "Window", "left", "300") || "]" SysIni(ini, "Window", "left")
say "delete key [" || SysIni(ini, "Window", "top", "DELETE:") || "]" SysIni(ini, "Window", "top")
say "delete app [" || SysIni(ini, "Font", "DELETE:") || "]" SysIni(ini, "Font", "name")
say "file:" linein(ini) "/" linein(ini)
signal on syntax name all
call SysIni ini, "ALL:"
say "ALL: accepted"
exit
all:
say "ALL:" condition("O")~code
::requires "ooDialog.cls"
