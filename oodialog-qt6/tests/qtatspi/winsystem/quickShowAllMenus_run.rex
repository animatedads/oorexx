/* quickShowAllMenus_run: upstream's winsystem/quickShowAllMenus.rex, unchanged, on Linux (v0.34.0).  It walks
   every top-level window of the desktop with winsystm.cls's WindowsManager and prints each one's menus: here
   over AT-SPI through the estate's D-Bus connector, with t54_target (which has a menu bar) as the window.  The
   program runs as its own process; its menu ids are AT-SPI object numbers and its window handles bus names and
   object paths, which change from run to run, so they are printed as N and H.
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-24. */
address system 'rexx t54_target.rex > t54_target.out 2>&1 &'
mgr = .WindowsManager~new
do 100 while mgr~find("AT-SPI target") == .nil
  call SysSleep 0.2
end
call SysSleep 0.5
address system 'rexx quickShowAllMenus.rex' with output stem out.
say "quickShowAllMenus rc" rc
do i = 1 to out.0
  line = out.i
  do while line~pos("id: ") > 0                          -- the id: digits as N
    at = line~pos("id: ") + 4
    n = verify(line, "0123456789", "N", at)
    if n = 0 then n = line~length + 1
    if n = at then leave
    line = line~left(at - 1) || "N" || line~substr(n)
  end
  if line~pos(" (:") > 0 then do                          -- a window's handle, ":bus /path", as H
    at = line~pos(" (:")
    line = line~left(at) || "(H" || line~substr(line~pos(")", at))
  end
  say line~strip("T")
end
mgr~pushButtonInWindow("AT-SPI target", "Close")
do 50 until lines~pos("target: ended") > 0
  call SysSleep 0.2
  lines = charin("t54_target.out", 1, chars("t54_target.out")); call stream "t54_target.out", "c", "close"
end
say "target ended:" (lines~pos("target: ended") > 0)
return 0
::requires "winsystm.cls"
