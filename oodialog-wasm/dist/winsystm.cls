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
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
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
/* winsystm.cls for ooDialog off Windows: the Qt6 renderer on Linux, and the other renderers that carry it (the page).
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-22.
 *
 * On Windows, winsystm.cls is ooRexx's own class file for Windows itself (rxwinsys): the registry, the
 * desktop's windows and menus, the event log, program groups and the clipboard.  Eighteen of upstream's
 * ooDialog samples require it, and on Linux they stopped at "Could not find file winsystm.cls".  Most use
 * one class of it: WindowsClipboard (the userGuide exercises through NumberOnlyEditEx.cls, ooRexxTry,
 * stopWatch).  This file gives that class on the system clipboard, through the renderer, with the methods
 * and return values of upstream's.  The classes that drive Windows itself are named, so that a program
 * finds them, and say what they are when a program makes one: on Linux there is no registry, no Notepad
 * and no Program Manager to drive.  VirtualKeyCodes (a mixin of WindowObject and WindowsProgramManager)
 * is not provided.
 *
 *   WindowsClipboard  copy(text), paste, empty, isDataAvailable, makeArray, locale, deinstall, initCode.
 *                     Text is UTF-8, as every ooRexx string on Linux.  The code page arguments of copy and
 *                     paste (rxwinsys converts through UTF-16) are accepted when they say UTF-8 (UTF8,
 *                     65001) or nothing; another code page raises an error, as an unknown one does there.
 *                     locale returns "" (there is no clipboard locale on Linux).  On X11 and Wayland the
 *                     text stays on the clipboard only while the program that put it there runs.
 *   WindowsManager, WindowObject, MenuObject (v0.31.0)
 *                     other programs' windows through AT-SPI, the accessibility service on the D-Bus session
 *                     bus, with the estate's D-Bus connector (dbusoorexx, Apache 2.0) -- see "AT-SPI" below.
 *   WindowsRegistry, WindowsProgramManager, WindowsEventLog
 *                     new raises Error 98.900 naming the class: Windows only.
 *
 * AT-SPI (v0.31.0).  Qt, GTK, LibreOffice and Firefox programs answer it, on X11 and on Wayland; so does every
 * ooDialog program on this renderer.  A handle is "busName objectPath" (an HWND on Windows).  What maps:
 *   WindowsManager    Find(title), ForegroundWindow, WindowAtPosition(x, y), DeskTopWindow,
 *                     PushButtonInWindow(title, text), ProcessMenuCommand(title, popup ..., item), initCode.
 *   WindowObject      Handle, hwnd, Title (an edit's text, as GetWindowText), Title= (an edit's text only),
 *                     WClass (Windows' class for the common controls: Button, Edit, Static, ComboBox, ListBox,
 *                     SysListView32, SysTreeView32, SysTabControl32, msctls_trackbar32, msctls_progress32,
 *                     msctls_updown32, ScrollBar, #32770 for a dialog; else the AT-SPI role), Id (0: AT-SPI
 *                     has no control ids), Coordinates ("left,top,right,bottom" on the screen; 0,0,0,0 where the
 *                     display gives none, as Wayland), State ("Enabled|Disabled Visible|Invisible [Minimized]
 *                     [Foreground]"), getStyle (WS_ bits made from the state), FindChild, ChildAtPosition,
 *                     FirstChild, Next, Previous, First, Last, Owner, EnumerateChildren, PushButton, ToForeground
 *                     (the focus), Menu, IsMenu, ProcessMenuCommand.
 *                     A window's children are its controls: unnamed, unfocusable fillers and panels are seen
 *                     through, and the menu bar is not a child (it is the window's Menu), as on Windows.
 *   MenuObject        Items, TextOf(pos), IdOf(pos), TextOfId(id), IsSubMenu, IsChecked, IsSeparator, SubMenu,
 *                     FindSubMenu, FindItem, ProcessItem.  An id is the whole number that ends the item's
 *                     object path (Qt and GTK 3 number their objects), else the item's handle.  Texts compare as Windows
 *                     programs write them: "&View" finds View, and the part after a tab is ignored.
 *   What Windows does through window messages raises Error 98.900 naming the method: SendMessage,
 *   SendCommand, SendMenuCommand, SendSysCommand, SendMouseClick, SendKey, SendChar, SendKeyDown, SendKeyUp,
 *   Restore, Hide, Minimize, Maximize, Enable, Disable, MoveTo, Resize, FocusItem, FocusNextItem,
 *   FocusPreviousItem, SystemMenu, AssocWindow, ConsoleTitle, BroadcastSettingChanged.
 * Each call opens its own connections and closes them, so a program ends when it ends (dbusoorexx's
 * message loops keep it alive while a connection is open).  WindowsManager~new turns org.a11y.Status
 * IsEnabled on, as a screen reader does: Qt programs answer AT-SPI only then.  Needs dbus.cls and
 * libdbusoorexx.so on REXX_PATH and LD_LIBRARY_PATH (the kit has them), and the accessibility bus
 * (at-spi2-core; a desktop runs it).  Without them WindowsManager~new raises Error 98.900 saying which.
 */

::requires "js.cls"

::class 'WindowsClipboard' public

::method copy
  use arg text, codepage = "", flags = ""
  self~checkCodePage(codepage)
  return self~call("set", text)

::method paste
  use arg codepage = "", flags = "", defaultChar = ""
  self~checkCodePage(codepage)
  return self~call("get")

::method empty
  return self~call("empty")

::method isDataAvailable
  return self~call("has")

::method makeArray
  return self~call("get")~makeArray

::method locale
  return ""

::method deinstall                          -- deprecated there too: does nothing

::attribute initCode get
  return 0

::method call private
  use arg op, text = ""
  renderer = .js~page["__ood"]
  if renderer~typeof("clipboard") \== "function" then
    raise syntax 98.900 array("WindowsClipboard: this ooDialog renderer has no clipboard")
  return renderer~clipboard(op, text)

::method checkCodePage private
  use arg codepage
  if codepage == "" then return
  if "UTF8 UTF-8 65001"~caselessWordPos(codepage) > 0 then return
  raise syntax 98.900 array("WindowsClipboard: code page" codepage "is not supported off Windows; text is UTF-8")

-- The classes of winsystm.cls that drive Windows itself.  Each is here so a program that names it loads;
-- making one says plainly why it cannot work.
::class 'WindowsOnly' mixinclass Object
::method init
  raise syntax 98.900 array(self~class~id "is part of Windows (rxwinsys); off Windows winsystm.cls has WindowsClipboard, and WindowsManager, WindowObject and MenuObject over AT-SPI")

::class 'WindowsRegistry'       public inherit WindowsOnly
::class 'WindowsProgramManager' public inherit WindowsOnly
::class 'WindowsEventLog'       public inherit WindowsOnly

-- ===== Other programs' windows over AT-SPI (v0.31.0) =====================================================

::class 'AtSpi'                                         -- not public: one open pair of connections
::attribute dbus class                                  -- the DBus class of dbus.cls, loaded on first use
::method load class
  expose dbus
  if var("DBUS") then if dbus \== .nil then return dbus
  signal on syntax name noConnector
  pkg = .context~package~loadPackage("dbus.cls")
  dbus = pkg~findClass("DBUS")
  if dbus == .nil then signal noConnector
  return dbus
noConnector:
  raise syntax 98.900 array("WindowsManager off Windows works over AT-SPI on D-Bus (Linux desktops) and needs the estate's D-Bus connector: dbus.cls on REXX_PATH and libdbusoorexx.so on LD_LIBRARY_PATH")

::method open class                                     -- run a block with connections open, then close them
  return self~new(self~load)

::method init
  expose bus abus
  use arg dbus
  address = value("DBUS_SESSION_BUS_ADDRESS", , "ENVIRONMENT")
  if address == "" then raise syntax 98.900 array("WindowsManager off Windows works over AT-SPI on D-Bus (Linux desktops) and needs a D-Bus session bus (DBUS_SESSION_BUS_ADDRESS is not set)")
  bus = dbus~new(address)                               -- private connections, each registered with Hello
  self~hello(bus)
  signal on syntax name noBus
  a11y = bus~message("call", "org.a11y.Bus", "/org/a11y/bus", "org.a11y.Bus", "GetAddress", "s", "")
  abus = dbus~new(a11y)
  self~hello(abus)
  return
noBus:
  bus~close
  raise syntax 98.900 array("WindowsManager off Windows works over AT-SPI on D-Bus (Linux desktops) and needs the accessibility bus (at-spi2-core): org.a11y.Bus does not answer")

::method hello private
  use arg connection
  return connection~message("call", "org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "Hello", "s", "")

::method enable                                         -- org.a11y.Status IsEnabled true, as a screen reader sets it
  expose bus
  signal on syntax name done
  bus~message("call", "org.a11y.Bus", "/org/a11y/bus", "org.freedesktop.DBus.Properties", "Set", "", "ssv", -
              "org.a11y.Status", "IsEnabled", .array~of("useThisSignature=b", 1))
done:
  return 0

::method close
  expose bus abus
  if abus \== .nil then abus~close
  if bus \== .nil then bus~close

::method call                                           -- (handle, interface, member, reply signature [, arg signature, args ...])
  expose abus
  use arg handle, iface, member, reply, sig = ""
  parse var handle busName path
  args = .array~of("call", busName, path, iface, member, reply, sig)
  do i = 6 to arg()
    if arg(i, "E") then args~append(arg(i))
  end
  return abus~sendWith("message", args)

::method try                                            -- call, or .nil when the object does not answer
  signal on syntax name failed
  return self~sendWith("CALL", arg(1, "A"))
failed:
  return .nil

::method property
  use arg handle, name, iface = "org.a11y.atspi.Accessible"
  return self~call(handle, "org.freedesktop.DBus.Properties", "Get", "v", "ss", iface, name)

::method name
  use arg handle
  return self~property(handle, "Name")

::method role
  use arg handle
  return self~call(handle, "org.a11y.atspi.Accessible", "GetRoleName", "s")

::method kids                                           -- the AT-SPI children, as handles
  use arg handle
  list = .array~new
  refs = self~try(handle, "org.a11y.atspi.Accessible", "GetChildren", "a(so)")
  if refs == .nil then return list
  do r over refs
    list~append(r[1] r[2])
  end
  return list

::method parent
  use arg handle
  ref = self~try(handle, "org.freedesktop.DBus.Properties", "Get", "v", "ss", "org.a11y.atspi.Accessible", "Parent")
  if ref == .nil then return ""
  return ref[1] ref[2]

::method states                                         -- the set AT-SPI state numbers, as words
  use arg handle
  numeric digits 12
  st = self~try(handle, "org.a11y.atspi.Accessible", "GetState", "au")
  words = ""
  if st == .nil then return words
  do b = 0 to 63
    w = b % 32 + 1
    if w > st~items then leave
    if st[w] % (2 ** (b // 32)) // 2 = 1 then words = words b
  end
  return words~strip

::method has                                            -- does the state set hold this state (by name)
  use arg handle, state
  names = "ACTIVE 1 CHECKED 4 ENABLED 8 FOCUSABLE 11 FOCUSED 12 ICONIFIED 15 SHOWING 25 VISIBLE 30"
  return wordpos(names~word(names~wordPos(state) + 1), self~states(handle)) > 0

::method extents                                        -- left top width height on the screen, or .nil
  use arg handle
  return self~try(handle, "org.a11y.atspi.Component", "GetExtents", "(iiii)", "u", 0)

::method seeThrough                                     -- a filler or panel with no name that takes no focus
  use arg handle, role
  if role \== "filler" & role \== "panel" then return .false
  if self~name(handle) \== "" then return .false
  return \self~has(handle, "FOCUSABLE")

::method controls                                       -- a window's children as Windows sees them
  use arg handle
  list = .array~new
  do k over self~kids(handle)
    role = self~role(k)
    if role == "menu bar" then iterate
    if self~seeThrough(k, role) then list~appendAll(self~controls(k))
    else list~append(k)
  end
  return list

::method topWindows                                     -- every program's top-level windows
  list = .array~new
  do app over self~kids(.WindowObject~DESKTOP)
    list~appendAll(self~kids(app))
  end
  return list

::method logicalParent                                  -- the window a control is a child of, as on Windows
  use arg handle
  if handle == .WindowObject~DESKTOP then return ""
  p = self~parent(handle)
  do while p \== ""
    role = self~role(p)
    if role == "application" then return .WindowObject~DESKTOP
    if \self~seeThrough(p, role) then return p
    p = self~parent(p)
  end
  return .WindowObject~DESKTOP

::method siblings
  use arg handle
  p = self~logicalParent(handle)
  if p == "" then return .array~of(handle)
  if p == .WindowObject~DESKTOP then return self~topWindows
  return self~controls(p)

::method children
  use arg handle
  if handle == .WindowObject~DESKTOP then return self~topWindows
  return self~controls(handle)

::method same class                                     -- a Windows text against an AT-SPI name
  use arg windowsText, name
  t = windowsText
  if t~pos("09"x) > 0 then t = t~left(t~pos("09"x) - 1)
  t = t~changeStr("&&", "01"x)~changeStr("&", "")~changeStr("01"x, "&")
  n = name
  if n~pos("09"x) > 0 then n = n~left(n~pos("09"x) - 1)
  return t~strip~caselessEquals(n~strip)

::method text                                           -- an edit's text, else the name (GetWindowText)
  use arg handle
  if wordpos(self~role(handle)~changeStr(" ", "_"), "text entry password_text") > 0 then do
    t = self~try(handle, "org.a11y.atspi.Text", "GetText", "s", "ii", 0, -1)
    if t \== .nil then return t
  end
  return self~name(handle)

::method press                                          -- a button's or menu item's first action
  use arg handle
  return self~call(handle, "org.a11y.atspi.Action", "DoAction", "b", "i", 0)

::method menuBar
  use arg handle
  do k over self~kids(handle)
    if self~role(k) == "menu bar" then return k
  end
  return ""

::method menuItems                                      -- a menu bar's or popup's items; a menu item's popup's items
  use arg handle
  role = self~role(handle)
  if role == "menu item" | role == "menu" then do
    do k over self~kids(handle)
      if wordpos(self~role(k)~changeStr(" ", "_"), "popup_menu menu") > 0 then return self~kids(k)
    end
    return .array~new
  end
  return self~kids(handle)

::routine atspi                                          -- one call with the connections open, then closed
  use arg methodName, target                            -- target .AtSpi: a~methodName(args); else target~methodName(a, args)
  args = arg(3, "A")
  a = .AtSpi~open
  signal on syntax name failed
  if target == .AtSpi then answer = a~sendWith(methodName, args)
  else answer = target~sendWith(methodName, .array~of(a)~appendAll(args))
  a~close
  return answer
failed:
  a~close
  raise propagate

::class 'WindowsManager' public
::method init
  call atspi "ENABLE", .AtSpi                           -- raises 98.900 when the connector or the buses are missing
::method initCode
  return 0
::method deinstall
::method DeskTopWindow
  return .WindowObject~new(.WindowObject~DESKTOP)
::method Find
  use arg title
  return atspi("FINDIN", self, title)
::method findIn
  use arg a, title
  do w over a~topWindows
    if .AtSpi~same(title, a~name(w)) then return .WindowObject~new(w)
  end
  return .nil
::method ForegroundWindow
  return atspi("FOREGROUNDIN", self)
::method foregroundIn
  use arg a
  do w over a~topWindows
    if a~has(w, "ACTIVE") then return .WindowObject~new(w)
  end
  return .nil
::method WindowAtPosition
  use arg x, y
  return atspi("ATPOSITIONIN", self, x, y)
::method atPositionIn
  use arg a, x, y
  do w over a~topWindows
    e = a~extents(w)
    if e == .nil then iterate
    if x >= e[1] & x < e[1] + e[3] & y >= e[2] & y < e[2] + e[4] & a~has(w, "SHOWING") then return .WindowObject~new(w)
  end
  return .nil
::method PushButtonInWindow
  use arg title, text
  w = self~Find(title)
  if w \== .nil then w~PushButton(text)
::method ProcessMenuCommand
  if arg() < 2 then return 0
  w = self~Find(arg(1))
  if w == .nil then return 0
  return w~sendWith("PROCESSMENUCOMMAND", arg(2, "A"))
::method ConsoleTitle
  raise syntax 98.900 array("WindowsManager~ConsoleTitle is part of Windows: a terminal's title is not on AT-SPI")
::method "ConsoleTitle="
  raise syntax 98.900 array("WindowsManager~ConsoleTitle= is part of Windows: a terminal's title is not on AT-SPI")
::method BroadcastSettingChanged
  raise syntax 98.900 array("WindowsManager~BroadcastSettingChanged is part of Windows (WM_SETTINGCHANGE)")

::class 'WindowObject' public
::constant DESKTOP "org.a11y.atspi.Registry /org/a11y/atspi/accessible/root"
::attribute hwnd
::method init
  use strict arg hwnd
  self~hwnd = hwnd
::method Handle
  return self~hwnd
::method string
  return self~hwnd
::method Title
  if self~hwnd == self~DESKTOP then return ""
  return atspi("TEXT", .AtSpi, self~hwnd)
::method "Title="
  use arg text
  return atspi("SETTITLEIN", self, text)
::method setTitleIn
  use arg a, text
  if wordpos(a~role(self~hwnd), "text entry") = 0 then
    raise syntax 98.900 array("WindowObject~Title= off Windows sets an edit's text only: AT-SPI cannot retitle a" a~role(self~hwnd))
  return \a~call(self~hwnd, "org.a11y.atspi.EditableText", "SetTextContents", "b", "s", text)
::method WClass
  if self~hwnd == self~DESKTOP then return "#32769"
  role = atspi("ROLE", .AtSpi, self~hwnd)
  roles = "push_button check_box radio_button toggle_button text entry password_text label combo_box list table" -
          "tree_table tree page_tab_list slider progress_bar spin_button scroll_bar dialog"
  classes = "Button Button Button Button Edit Edit Edit Static ComboBox ListBox SysListView32" -
            "SysListView32 SysTreeView32 SysTabControl32 msctls_trackbar32 msctls_progress32 msctls_updown32 ScrollBar #32770"
  n = wordpos(role~changeStr(" ", "_"), roles)
  if n > 0 then return classes~word(n)
  return role
::method Id
  return 0
::method Coordinates
  if self~hwnd == self~DESKTOP then return atspi("DESKTOPRECT", self)
  e = atspi("EXTENTS", .AtSpi, self~hwnd)
  if e == .nil then return "0,0,0,0"
  return e[1]","e[2]","e[1] + e[3]","e[2] + e[4]
::method desktopRect
  use arg a
  r = 0; b = 0
  do w over a~topWindows
    e = a~extents(w)
    if e == .nil then iterate
    r = max(r, e[1] + e[3]); b = max(b, e[2] + e[4])
  end
  return "0,0," || r || "," || b
::method State
  if self~hwnd == self~DESKTOP then return "Enabled Visible "
  st = atspi("STATES", .AtSpi, self~hwnd)
  s = ""
  if wordpos(8, st) > 0 then s = "Enabled"; else s = "Disabled"
  if wordpos(30, st) > 0 then s = s "Visible"; else s = s "Invisible"
  if wordpos(15, st) > 0 then s = s "Minimized"
  if wordpos(1, st) > 0 then s = s "Foreground"
  return s" "
::method getStyle
  numeric digits 12
  st = atspi("STATES", .AtSpi, self~hwnd)
  style = 0
  if wordpos(30, st) > 0 then style += "10000000"~x2d          -- WS_VISIBLE
  if wordpos(8, st) = 0 then style += "08000000"~x2d           -- WS_DISABLED
  if wordpos(15, st) > 0 then style += "20000000"~x2d          -- WS_MINIMIZE
  if atspi("LOGICALPARENT", .AtSpi, self~hwnd) == self~DESKTOP then style += "80C00000"~x2d  -- WS_POPUP WS_CAPTION
  else style += "40000000"~x2d                                  -- WS_CHILD
  return "0x"style~d2x(8)~lower "0x00000000"
::method FindChild
  use arg title
  return atspi("FINDCHILDIN", self, title)
::method findChildIn
  use arg a, title
  do c over a~children(self~hwnd)
    if .AtSpi~same(title, a~name(c)) then return .WindowObject~new(c)
  end
  return .nil
::method ChildAtPosition
  use arg x, y
  return atspi("CHILDATIN", self, x, y)
::method childAtIn
  use arg a, x, y
  do c over a~children(self~hwnd)
    e = a~extents(c)
    if e == .nil then iterate
    if x >= e[1] & x < e[1] + e[3] & y >= e[2] & y < e[2] + e[4] then return .WindowObject~new(c)
  end
  return .nil
::method FirstChild
  return atspi("NTHIN", self, "CHILDREN", 1)
::method First
  return atspi("NTHIN", self, "SIBLINGS", 1)
::method Last
  return atspi("NTHIN", self, "SIBLINGS", -1)
::method Next
  return atspi("STEPIN", self, 1)
::method Previous
  return atspi("STEPIN", self, -1)
::method nthIn
  use arg a, which, n
  list = a~send(which, self~hwnd)
  if list~items = 0 then return .nil
  if n < 0 then return .WindowObject~new(list[list~items])
  return .WindowObject~new(list[n])
::method stepIn
  use arg a, step
  list = a~siblings(self~hwnd)
  at = list~index(self~hwnd)
  if at == .nil then return .nil
  if at + step < 1 | at + step > list~items then return .nil
  return .WindowObject~new(list[at + step])
::method Owner
  p = atspi("LOGICALPARENT", .AtSpi, self~hwnd)
  if p == "" | p == self~DESKTOP then return .nil
  return .WindowObject~new(p)
::method EnumerateChildren
  return atspi("ENUMERATEIN", self)
::method enumerateIn
  use arg a
  wndlist. = ""
  cnt = 0
  do c over a~children(self~hwnd)
    cnt += 1
    w = .WindowObject~new(c)
    wndlist.cnt.!Handle = c
    wndlist.cnt.!Title = a~text(c)
    wndlist.cnt.!Class = w~WClass
    wndlist.cnt.!State = w~State
    wndlist.cnt.!Coordinates = w~Coordinates
    if a~children(c)~items > 0 then wndlist.cnt.!Children = 1
    else wndlist.cnt.!Children = 0
    wndlist.cnt.!Id = 0
  end
  wndlist.0 = cnt
  return wndlist.
::method PushButton
  use arg text
  c = self~FindChild(text)
  if c \== .nil then call atspi "PRESS", .AtSpi, c~hwnd
::method ToForeground
  answer = atspi("TRY", .AtSpi, self~hwnd, "org.a11y.atspi.Component", "GrabFocus", "b")
  if answer == .nil then return 0
  return answer
::method Menu
  m = atspi("MENUBAR", .AtSpi, self~hwnd)
  if m == "" then return .nil
  return .MenuObject~new(m, self)
::method IsMenu
  return 0
::method ProcessMenuCommand
  if arg() < 1 then return 0
  sub = self~Menu
  if sub == .nil then return 0
  do i = 1 to arg() - 1
    sub = sub~FindSubMenu(arg(i))
    if sub == .nil then return 0
  end
  id = sub~FindItem(arg(arg()))
  if id == 0 then return 0
  sub~ProcessItem(id)
  return 1
::method offWindows
  raise syntax 98.900 array("WindowObject~"arg(1) "is part of Windows (window messages); AT-SPI has no equivalent")
::method SendMessage;       self~offWindows("SendMessage")
::method SendCommand;       self~offWindows("SendCommand")
::method SendMenuCommand;   self~offWindows("SendMenuCommand")
::method SendSysCommand;    self~offWindows("SendSysCommand")
::method SendMouseClick;    self~offWindows("SendMouseClick")
::method SendKey;           self~offWindows("SendKey")
::method SendChar;          self~offWindows("SendChar")
::method SendKeyDown;       self~offWindows("SendKeyDown")
::method SendKeyUp;         self~offWindows("SendKeyUp")
::method Restore;           self~offWindows("Restore")
::method Hide;              self~offWindows("Hide")
::method Minimize;          self~offWindows("Minimize")
::method Maximize;          self~offWindows("Maximize")
::method Enable;            self~offWindows("Enable")
::method Disable;           self~offWindows("Disable")
::method MoveTo;            self~offWindows("MoveTo")
::method Resize;            self~offWindows("Resize")
::method FocusItem;         self~offWindows("FocusItem")
::method FocusNextItem;     self~offWindows("FocusNextItem")
::method FocusPreviousItem; self~offWindows("FocusPreviousItem")
::method SystemMenu;        self~offWindows("SystemMenu")
::method AssocWindow;       self~offWindows("AssocWindow")

::class 'MenuObject' subclass WindowObject public
::attribute MainWnd
::method init
  use arg hwnd, main
  self~init:super(hwnd)
  self~MainWnd = main
::method IsMenu
  return 1
::method entries private
  return atspi("MENUITEMS", .AtSpi, self~hwnd)
::method item private                                   -- position from 0, as Windows
  use arg pos
  list = self~entries
  if \datatype(pos, "W") then return ""
  if pos < 0 | pos >= list~items then return ""
  return list[pos + 1]
::method Items
  return self~entries~items
::method TextOf
  use arg pos = ""
  h = self~item(pos)
  if h == "" then return ""
  return atspi("NAME", .AtSpi, h)
::method IdOf                                           -- a whole number, as Windows' command ids, where the
  use arg pos = ""                                      -- item's object path ends in one (Qt, GTK 3); else its handle
  h = self~item(pos)
  if h == "" then return 0
  parse var h . path
  n = path~substr(path~lastPos("/") + 1)
  if path == "/org/a11y/atspi/accessible/"n & datatype(n, "W") then return n
  return h
::method handleOf private                               -- an id back to its item's handle
  use arg id
  if datatype(id, "W") then return self~hwnd~word(1) "/org/a11y/atspi/accessible/"id
  return id
::method TextOfId
  use arg id = ""
  if id == "" | id == 0 then return ""
  return atspi("NAME", .AtSpi, self~handleOf(id))
::method IsSubMenu
  use strict arg pos
  h = self~item(pos)
  if h == "" then return 0
  return atspi("MENUITEMS", .AtSpi, h)~items > 0
::method IsChecked
  use strict arg pos
  h = self~item(pos)
  if h == "" then return 0
  return atspi("HAS", .AtSpi, h, "CHECKED")
::method IsSeparator
  use strict arg pos
  h = self~item(pos)
  if h == "" then return 0
  return atspi("ROLE", .AtSpi, h) == "separator"
::method SubMenu
  use arg pos = ""
  h = self~item(pos)
  if h == "" then return .nil
  if atspi("MENUITEMS", .AtSpi, h)~items = 0 then return .nil
  return .MenuObject~new(h, self~MainWnd)
::method FindSubMenu
  use arg text = ""
  do i = 0 to self~Items - 1
    if .AtSpi~same(text, self~TextOf(i)) then return self~SubMenu(i)
  end
  return .nil
::method FindItem
  use arg text = ""
  do i = 0 to self~Items - 1
    if .AtSpi~same(text, self~TextOf(i)) then return self~IdOf(i)
  end
  return 0
::method ProcessItem
  use arg id
  if id \== 0 & id \== "" then call atspi "PRESS", .AtSpi, self~handleOf(id)
