/* displayWindowTree_run: upstream's winsystem/displayWindowTree.rex, unchanged, on Linux (v0.34.0).  It lists the
   desktop's top-level windows with winsystm.cls's WindowsManager and shows the one picked as a tree of its
   controls.  Here that is AT-SPI through the estate's D-Bus connector, and the window is t54_target's, which
   this program starts first and closes after.  The steps check the list and the tree (handles, coordinates and
   object paths change from run to run, so they are matched as patterns).
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-24. */
address system 'rexx t54_target.rex > t54_target.out 2>&1 &'
mgr = .WindowsManager~new
do 100 while mgr~find("AT-SPI target") == .nil
  call SysSleep 0.2
end
call SysSleep 0.5
call "displayWindowTree.rex"
say "displayWindowTree returned" result
mgr~pushButtonInWindow("AT-SPI target", "Close")
do 50 until lines~pos("target: ended") > 0
  call SysSleep 0.2
  lines = charin("t54_target.out", 1, chars("t54_target.out")); call stream "t54_target.out", "c", "close"
end
say "target ended:" (lines~pos("target: ended") > 0)
return 0
::requires "winsystm.cls"
