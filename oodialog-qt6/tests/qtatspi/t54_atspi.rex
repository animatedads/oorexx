/* t54_atspi: winsystm.cls's WindowsManager, WindowObject and MenuObject on Linux, over AT-SPI with the
   estate's D-Bus connector (v0.31.0).  This program is not an ooDialog program: it starts one
   (t54_target.rex) and drives its window from outside, as upstream's winsystem samples drive Notepad and
   Calculator on Windows: finds it by title, walks the desktop and the window's children, reads class,
   state, coordinates and text, sets the edit's text, presses buttons, reads the menu and runs its items.
   The suite runs it in its own X display, D-Bus session and accessibility bus (tools/atspi_session.sh).
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22. */
address system 'rexx t54_target.rex > t54_target.out 2>&1 &'
mgr = .WindowsManager~new
w = .nil
do 100 while w == .nil                                  -- up to 20 s for the target to come up
  call SysSleep 0.2
  w = mgr~find("AT-SPI target")
end
if w == .nil then do
  say "the target did not come up"
  return 1
end
call SysSleep 0.5
say "found:" w~wClass "[" || w~title || "]" "state" w~state~strip
say "foreground is the target:" (mgr~foregroundWindow~handle == w~handle)
say "on the desktop:" listed(mgr~deskTopWindow, w)
c = w~coordinates
parse var c l "," t "," r "," b
say "coordinates are a box:" (r > l & b > t)
say "style:" w~getStyle
c. = w~enumerateChildren
say "children:" c.0
do i = 1 to c.0
  say "  " i c.i.!Class "[" || c.i.!Title || "]" c.i.!State~strip "children" c.i.!Children
end
first = w~firstChild
say "first, next, last:" first~title "/" first~next~wClass "/" w~firstChild~next~next~title "/" first~next~next~next~next~title
say "previous of Close:" w~findChild("Close")~previous~title
say "owner of the edit is the target:" (w~findChild("Name:")~next~owner~handle == w~handle)
edit = first~next
edit~title = "Ada Lovelace"
say "edit set to [" || edit~title || "]"
m = w~menu
say "menu:" m~items "items:" m~textOf(0) "/" m~textOf(1) "sub" m~isSubMenu(0)
tools = m~findSubMenu("&Tools")
do i = 0 to tools~items - 1
  say "  Tools" i "[" || tools~textOf(i) || "]" "separator" tools~isSeparator(i) "checked" tools~isChecked(i)
end
say "find item by Windows text:" (tools~findItem("&Say hello" || "09"x || "Ctrl+H") \== 0) (tools~findItem("Say hello") \== 0) (tools~findItem("nothing") == 0)
say "process Tools, Upper case:" w~processMenuCommand("&Tools", "&Upper case")
call SysSleep 0.5
say "Upper case checked:" w~menu~findSubMenu("Tools")~isChecked(0)
say "edit now [" || w~findChild("Name:")~next~title || "]"
say "manager menu command:" mgr~processMenuCommand("AT-SPI target", "&Tools", "&Say hello")
w~pushButton("&Loud")
call SysSleep 0.3
w~pushButton("&Press me")
call SysSleep 0.3
signal on syntax name s1
w~sendKey("A")
s1: say "sendKey:" condition("O")~message
signal on syntax name s2
.WindowsRegistry~new
s2: say "registry:" condition("O")~message
mgr~pushButtonInWindow("AT-SPI target", "Close")
do 50 until lines~pos("target: ended") > 0
  call SysSleep 0.2
  lines = charin("t54_target.out", 1, chars("t54_target.out"))
  call stream "t54_target.out", "c", "close"
end
say "the target said:"
do l over lines~makeArray
  if l~left(7) == "target:" then say "  " l
end
say "gone:" (mgr~find("AT-SPI target") == .nil)
return 0

listed: procedure                                       -- is the window among the desktop's children
  use arg desktop, w
  c = desktop~firstChild
  do while c \== .nil
    if c~handle == w~handle then return 1
    c = c~next
  end
  return 0
::requires "winsystm.cls"
