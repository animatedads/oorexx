/* oodWeb.cls -- the native layer of ooDialog for ooRexx/WASM.
 *
 * Architecture: Tom Dyer.  Code: Claude (Fable 5.2).
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * This program and the accompanying materials are made available under the terms of the
 * Common Public License v1.0, which accompanies this distribution (file LICENSE), the
 * licence of ooDialog itself. A copy is also at https://www.oorexx.org/license.html
 *
 * ooDialog.cls (generated from upstream by oodgen.rex) sends every call that
 * the Windows DLL used to answer to .oodn, with the name of the DLL function
 * as the message: .oodn~wb_getText(self, "GETTEXT", args).  The methods of
 * .OodNative below are those functions, written in Rexx over the page-side
 * runtime (oodialog-web.js, embedded at the end of this file), which they
 * reach through Josep Maria Blasco's js.cls.
 *
 * A function that is not here yet raises SYNTAX 98.900 naming itself, so
 * what is missing is always visible; .oodn~implemented lists what is here.
 */
.local~oodn = .OodNative~new
/* In the browser the page's part (window.__ood) is installed now, not at the first dialog
   (v0.43.0): winsystm.cls's WindowsClipboard asks the page for it and may be used before any
   dialog is made.  Only on ooRexx/WASM: another renderer's page is its own, and is there already. */
if .rexxInfo~platform == "EMSCRIPTEN" then do
  signal on syntax name oodPageLater             -- (a run without the page: the first dialog will say so)
  .oodn~webRaw
end
oodPageLater:
signal off syntax
.local~constDirUsage = "use never"
.local~systemErrorCode = 0

::requires "js.cls"
::requires "ooShapes.cls"

/*============================================================================*/
/* State of a dialog (what CPlainBaseDialog is to the DLL).                    */
/*============================================================================*/
::class OodDlg
::method module_version class
  return "0.45.0"
::method module_lastChanged class
  return "2026-12-29"
::attribute key unguarded
::attribute rexxSelf unguarded
::attribute library unguarded
::attribute resourceID unguarded
::attribute dlgID unguarded
::attribute autoDetect unguarded
::attribute fontName unguarded
::attribute fontSize unguarded
::attribute sizeX unguarded
::attribute sizeY unguarded
::attribute factorX unguarded
::attribute factorY unguarded
::attribute pixelCX unguarded
::attribute pixelCY unguarded
::attribute initCode unguarded
::attribute live unguarded            -- the dialog exists in the page
::attribute templateActive unguarded  -- create() has run, controls may be added
::attribute spec unguarded            -- x y cx cy title opts of create()
::attribute template unguarded        -- the controls, in creation order
::attribute dataTable unguarded       -- (id kind) of the controls connected to data attributes
::attribute cmdTable unguarded        -- WM_COMMAND connections: (id code method)
::attribute controls unguarded        -- control objects handed out, by "id class"
::attribute kinds unguarded           -- kind of control, by id
::attribute notifyTable unguarded     -- WM_NOTIFY connections: (id event method keyword)
::attribute store unguarded           -- user data of items, by "id item"
::attribute menu unguarded            -- the menu bar's OodMenu, if one is attached
::attribute pageInfo unguarded        -- a property sheet page's state, else .nil
::attribute sheet unguarded           -- a property sheet's state, else .nil
::attribute embed unguarded           -- (parent key, x, y in pixels) of a dialog shown inside another, else .nil
::attribute wmTable unguarded          -- dialog message connections: (event method)
::attribute ctlInfo unguarded         -- a ControlDialog's state, else .nil
::attribute keyTable unguarded        -- key press connections: (method, set of key codes, filter)
::attribute deferred unguarded        -- operations asked for before the dialog exists: (id name a b c)
::attribute contextMethod unguarded   -- the method of the context menu event
::attribute parentDlg unguarded
::attribute ownerDialog unguarded
::attribute catPages unguarded          -- a CategoryDialog's pages: their OodDlg, by page number, else .nil
::attribute catMain unguarded           -- a CategoryDialog page: the OodDlg of its dialog, else .nil
::method init
  expose key rexxSelf library resourceID dlgID autoDetect fontName fontSize sizeX sizeY factorX factorY -
         pixelCX pixelCY initCode live templateActive spec template dataTable cmdTable controls kinds -
         parentDlg ownerDialog notifyTable store menu contextMethod deferred keyTable pageInfo sheet embed ctlInfo wmTable catPages catMain
  use arg key, rexxSelf, library, resourceID
  dlgID = -1
  autoDetect = .true
  fontName = "MS Shell Dlg"
  fontSize = 8
  sizeX = 0; sizeY = 0; factorX = 1; factorY = 1; pixelCX = 0; pixelCY = 0
  initCode = 0
  live = .false
  templateActive = .false
  spec = .nil
  template = .array~new
  dataTable = .array~new
  cmdTable = .array~new
  controls = .directory~new
  kinds = .directory~new
  notifyTable = .array~new
  store = .directory~new
  deferred = .array~new
  keyTable = .array~new
  ctlInfo = .nil
  wmTable = .array~new
  pageInfo = .nil
  sheet = .nil
  embed = .nil
  menu = .nil
  contextMethod = ""
  parentDlg = .nil
  ownerDialog = .nil
  catPages = .nil
  catMain = .nil
::method hwnd unguarded
  expose key
  return "0x"d2x(key * 65536)~right(16, "0")

/* State of a menu object: a menu bar, a popup menu, or a popup of a template. */
::class OodMenu
::method module_version class
  return "0.39.0"
::method module_lastChanged class
  return "2026-12-12"
::attribute rexxSelf unguarded
::attribute isBar unguarded
::attribute wID unguarded
::attribute items unguarded           -- directories: id text flags popup
::attribute stack unguarded           -- template levels still open: (menu, closes its parent too)
::attribute pending unguarded         -- (id method) to connect when a dialog is known
::attribute dlg unguarded             -- the dialog attached or assigned to
::attribute owner unguarded           -- the menu this popup is in
::attribute autoConnect unguarded
::attribute autoMethod unguarded
::method init
  expose rexxSelf isBar wID items stack pending dlg owner autoConnect autoMethod
  use arg rexxSelf, isBar
  wID = -1
  items = .array~new
  stack = .queue~new
  stack~push(.array~of(self, .false))
  pending = .array~new
  dlg = .nil
  owner = .nil
  autoConnect = .false
  autoMethod = ""

/* State of a control object. */
::class OodCtl
::method module_version class
  return "0.39.0"
::method module_lastChanged class
  return "2026-12-12"
::attribute dlg unguarded             -- its dialog's OodDlg
::attribute id unguarded
::attribute kind unguarded
::method init
  expose dlg id kind
  use arg dlg, id, kind
::method hwnd unguarded
  expose dlg id
  return "0x"d2x(dlg~key * 65536 + id)~right(16, "0")

/*============================================================================*/
/* The native layer.                                                           */
/*============================================================================*/
::class OodNative public
::method module_version class
  return "0.39.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version unguarded
  return self~class~module_version
::method module_lastChanged unguarded
  return self~class~module_lastChanged

::method init
  expose dialogs nextKey pkg msgResults nextToken appAutoDetect defFontName defFontSize
  self~resourceProvider = .nil
  dialogs = .directory~new
  nextKey = 0
  nextToken = 0
  msgResults = .directory~new
  pkg = .nil
  appAutoDetect = .true
  defFontName = "MS Shell Dlg"
  defFontSize = 8

/* The names of the DLL functions answered here. */
::method implemented unguarded
  names = .array~new
  sup = self~class~methods(.nil)
  do while sup~available
    if sup~index~pos("_") > 0 then names~append(sup~index)
    sup~next
  end
  return names~sort

::method unknown unguarded
  use arg name, args
  if name~right(9) == "_INIT_CLS" then return 0        -- class set-up the DLL needed, nothing here
  if name~left(3) == "SM_" then return self~systemMetric(name)
  if name == "OS_ISVERSION" then return args[2]~pos("ATLEAST") > 0   -- newer than every Windows it asks about
  if name~left(5) == "OS_IS" then return .false                      -- not a 64-bit Windows
  what = name
  if args~items >= 2 then what = name "(method" args[2]")"
  raise syntax 98.900 array("ooDialog/WASM: native function" what "is not implemented yet")

/* .SM: system metrics.  The page's sizes where they exist, Windows' usual values otherwise. */
::method systemMetric unguarded
  use arg name
  parse var name "SM_" metric "_CLS"
  if metric == "CXSCREEN" | metric == "CYSCREEN" then do
    parse value self~web~screen with w h
    if metric == "CXSCREEN" then return w
    return h
  end
  usual = "CXFIXEDFRAME 3 CYFIXEDFRAME 3 CXSIZE 36 CYSIZE 22 CYCAPTION 23 CXVSCROLL 17 CYHSCROLL 17 CXICON 32 CYICON 32" -
          "CXSMICON 16 CYSMICON 16 CXCURSOR 32 CYCURSOR 32 CXDRAG 4 CYDRAG 4 CYMENU 20 CMOUSEBUTTONS 3"
  p = usual~wordPos(metric)
  if p > 0 then return usual~word(p + 1)
  return 0

/*---- the page ----------------------------------------------------------------*/
/* deliver(path, title, mime): hand a file of the program's file system to the user.  The page
   shows it with Print, Open, Save and Close.  Answers the number of bytes; -1 if the file
   cannot be read.  (The standby printer: see oodPrint.cls.) */
::method deliver unguarded
  use strict arg path, title = "", mime = ""
  file = .stream~new(path)
  if file~query("EXISTS") == "" then return -1
  if file~open("READ SHARED") \== "READY:" then return -1
  bytes = file~charIn(1, file~chars)
  file~close
  name = filespec("NAME", path~changeStr("\", "/"))
  if mime == "" then do
    ext = name~substr(name~lastPos(".") + 1)~upper
    types = .directory~new
    types~pdf = "application/pdf"
    types~txt = "text/plain"
    types~csv = "text/csv"
    types~html = "text/html"
    types~png = "image/png"
    types~jpg = "image/jpeg"
    mime = types[ext]
    if mime == .nil then mime = "application/octet-stream"
  end
  if title == "" then title = name
  return self~web~deliver(name, mime, bytes~c2x, title)
/* Drawing calls are batched (v0.37.0).  A GDI call that answers nothing (line, rectangle,
   arc, pixel, flood, fillRect, text) is queued; the queue goes to the page in one call
   (gdiBatch) before any other call to the page, at freeDC, after each page event, in the
   pump and sleep loops, and at 500 calls.  So drawing keeps its order with everything else,
   and a frame drawn between getDC and freeDC appears at once, not one shape at a time.
   Each call crossed from the worker to the page by itself before (about 0.45 ms). */
::method web unguarded             -- the page's __ood; what was drawn and is still queued goes first
  if self~gdiQueue~items > 0 then self~gdiFlush
  return self~webRaw
::method gdiQueue unguarded
  expose gdiQueue
  if \var("GDIQUEUE") then gdiQueue = .OodGdiQueue~new
  return gdiQueue
::method gdiBatching unguarded     -- does the renderer take gdiBatch?  (one written before v0.37.0 need not)
  expose gdiBatching
  if var("GDIBATCHING") then return gdiBatching
  gdiBatching = .false
  signal on syntax name noBatch
  if self~webRaw~typeof("gdiBatch") == "function" then gdiBatching = .true
noBatch:
  return gdiBatching
::method gdiFlush unguarded        -- send what is queued, in one call (the queue keeps its lock while it sends)
  self~gdiQueue~flush(self~webRaw, 500)
/* (v0.39.0) The page draws on an off-screen copy of each canvas and shows it when told: a
   paint is done.  gdiShow sends what is queued, then has the page show every canvas drawn on,
   in one step.  It is called at freeDC, after each event, in the pump every 0.2 s and at a
   sleep; the flush before a call that answers (getTextExtent, a pen, a font) sends the
   drawing without showing it, so an erase is never seen before what is drawn over it. */
::method gdiShow unguarded
  self~gdiFlush
  if self~gdiShowing then self~webRaw~gdiShow
::method gdiShowing unguarded      -- does the renderer take gdiShow?  (one written before v0.39.0 shows each batch itself)
  expose gdiShowing
  if var("GDISHOWING") then return gdiShowing
  gdiShowing = .false
  signal on syntax name noShow
  if self~webRaw~typeof("gdiShow") == "function" then gdiShowing = .true
noShow:
  return gdiShowing
::method webRaw                    -- the page's __ood, loading the runtime the first time
  expose web
  if var("WEB") then return web
  page = .js~page
  if page["__ood"] == .js~undefined then do
    source = .resources~oodjs~makeString("L", "0a"x)
    page~js.invokeStrict("eval", source)
  end
  web = page["__ood"]
  web~setHandler(.js~handler(self, "PAGEEVENT"))
  self~kdeTable                      -- the system images, which the message box also uses
  return web

::method newKey
  expose nextKey
  nextKey = nextKey + 1
  return nextKey

::method register
  expose dialogs
  use arg d
  dialogs[d~key] = d
::method deregister
  expose dialogs
  use arg d
  dialogs~remove(d~key)
::method dialogOf unguarded
  expose dialogs
  use arg key
  return dialogs[key]

/* The state of a dialog or control object. */
::method peer unguarded
  use arg obj
  return obj~oodPeer

/* (key, id) of a window object: id 0 is the dialog itself. */
::method target unguarded
  use arg obj
  p = obj~oodPeer
  if p~isA(.OodDlg) then return .array~of(p, 0)
  return .array~of(p~dlg, p~id)

::method op unguarded              -- an operation on a window object, in the page
  use arg obj, name, a = "", b = "", c = ""
  t = self~target(obj)
  if \t[1]~live then return ""
  return self~web~op(t[1]~key, t[2], name, a, b, c)

::method ctlOp unguarded           -- the same, by dialog state and control ID
  use arg d, id, name, a = "", b = "", c = ""
  if \d~live then return ""
  return self~web~op(d~key, id, name, a, b, c)

::method winMsg unguarded          -- a Win32 message to a control
  use arg d, id, msg, wParam = 0, lParam = 0
  if \d~live then return 0
  if id > 0 then do
    answer = self~userMessage(d, id, self~number(msg), self~number(wParam), self~number(lParam))
    if answer \== .nil then return answer
  end
  return self~web~msg(d~key, id, self~number(msg), self~number(wParam), self~number(lParam))

::method number unguarded          -- 0x00F5, a handle, or a number, as a number
  use arg v
  numeric digits 40                  -- (a handle or a 64-bit value has more than nine digits)
  if v~isA(.String) then do
    if v~left(2)~upper == "0X" then return x2d(v~substr(3))
    if v~datatype("N") then return v
    if v == .true then return 1
  end
  return 0

/*---- events from the page ----------------------------------------------------*/
::method pageEvent unguarded
  expose msgResults
  use arg key, kind, id, code, extra
  select
    when kind == "MSGBOX" then msgResults[id] = code
    when kind == "CMD" then self~command(key, id, code)
    when kind == "NOTIFY" then self~notify(key, id, code, extra)
    when kind == "CTX" then self~contextMenu(key, id, code, extra)
    when kind == "KEY" then self~keyPress(key, id, code, extra)
    when kind == "WM" then self~wmEvent(key, code, extra)
    when kind == "MOUSE" then self~mouseEvent(key, id, code, extra)
    when kind == "GC" then self~grandChildEvent(key, id, code)
    when kind == "TT" then self~ttEvent(key, id, code, extra)
    when kind == "CD" then self~cdEvent(key, id, extra)
    when kind == "SB" then self~sbEvent(key, id, code, extra)
    when kind == "DROP" then self~dropEvent(key, id, code, extra)
    otherwise nop
  end

/* The dialog's own messages: connectResize, connectMove, connectSizeMoveEnded, and since
 * v0.35.0 connectHelp, connectActivate, connectResizing and connectPosChanged (sent when
 * the dialog is moved or sized by the user).  A method name left out is upstream's default (onResize, onHelp ...). */
::method en_connectWmEvent unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  event = ""
  if msg == "CONNECTRESIZE" then event = "RESIZE"
  if msg == "CONNECTMOVE" then event = "MOVE"
  if msg == "CONNECTSIZEMOVEENDED" then event = "SIZEMOVEENDED"
  if msg == "CONNECTHELP" then event = "HELP"
  if msg == "CONNECTACTIVATE" then event = "ACTIVATE"
  if msg == "CONNECTRESIZING" then event = "RESIZING"
  if msg == "CONNECTPOSCHANGED" then event = "POSCHANGED"
  if msg == "CONNECTDROPFILES" then return self~en_connectDropFiles(self_, msg, a)   -- upstream's since r14160
  if event == "" then do
    say "ooDialog/WASM:" msg~substr(8) "is connected but is not produced yet"
    return .true
  end
  method = self~opt(a, 1)
  if method == "" then method = "on" || msg~substr(8)
  d~wmTable~append(.array~of(event, method~upper))
  d~cmdTable~append(.array~of(0, event, ""))
  if d~live then self~web~sub(d~key, 0, event)
  return .true
/* Files dropped from the desktop (v0.38.0; upstream's connectDropFiles since trunk r14160, through
   en_connectWmEvent, with the control's object as a fourth argument from port v0.41.1).
   The page keeps the dropped files' bytes and sends ("DROP", id, n, "x y count"): n names the
   drop, id is the control under the point.  Here each file is copied, in pieces of 768 KiB
   (dropFile answers base64), to /drop/n/name; then the page forgets the drop and the
   dialog's method gets (files, point, id).  A renderer whose files are on a real disk (Qt)
   may answer dropPath(n, i) with the file's own name: then that name is given, not a copy. */
::method en_connectDropFiles unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  do i = d~cmdTable~items to 1 by -1
    if d~cmdTable[i][2] == "DROPFILES" then d~cmdTable~delete(i)
  end
  if msg == "DISCONNECTDROPFILES" then do
    d~store~remove("DROPFILES")
    if d~live then self~ctlOp(d, 0, "dropFiles", 0)
    return .true
  end
  method = self~opt(a, 1)
  if method == "" then method = "onDropFiles"
  d~store["DROPFILES"] = method~upper
  d~cmdTable~append(.array~of(0, "DROPFILES", ""))
  if d~live then self~ctlOp(d, 0, "dropFiles", 1)
  return .true
::method dropEvent unguarded
  use arg key, id, n, extra
  parse var extra x y count .
  d = self~dialogOf(key)
  method = .nil
  if d \== .nil then method = d~store["DROPFILES"]
  if method == .nil then do
    self~web~dropFree(n)
    return
  end
  hasPath = .false                     -- (does the renderer give real file names?)
  signal on syntax name noPath
  hasPath = (self~web~typeof("dropPath") == "function")
noPath:
  signal off syntax
  dir = "/drop/"n"/"
  made = .false
  files = .array~new
  do i = 0 to count - 1
    if hasPath then do
      path = self~web~dropPath(n, i)
      if path \== "" then do
        files~append(path)
        iterate
      end
    end
    name = self~web~dropName(n, i)~translate("__", "/\")
    if name == "" | name == "." | name == ".." then name = "file"i
    size = self~web~dropSize(n, i)
    if \made then do
      call SysMkDir "/drop"
      call SysMkDir dir~strip("T", "/")
      made = .true
    end
    out = .stream~new(dir || name)
    if out~open("WRITE REPLACE") \== "READY:" then do
      say "ooDialog/WASM: a dropped file could not be written to" dir || name
      iterate
    end
    do at = 0 by 786432 while at < size
      out~charOut(self~web~dropFile(n, i, at, 786432)~decodeBase64)
    end
    out~close
    files~append(dir || name)
  end
  self~web~dropFree(n)
  if files~items == 0 then return
  ctl = .nil                           -- (files, point, id, control), as upstream's since r14160
  if id > 0 then if d~kinds[id] \== .nil then ctl = self~pbdlg_getNewControl(d~rexxSelf, "GETNEWCONTROL", .array~of(id))
  self~invoke(d~rexxSelf, method, .array~of(files, self~classOf("Point")~new(x, y), id, ctl))

::method wmEvent unguarded         -- the arguments are wParam and lParam, as for WM_SIZE and WM_MOVE
  use arg key, event, extra
  d = self~dialogOf(key)
  if d == .nil then return
  sep = self~sep
  parse var extra first (sep) second
  do entry over d~wmTable
    if entry[1] \== event then iterate
    if event == "HELP" then do         -- (id, "WINDOW", x, y, context id, the control or the dialog), as upstream's DLL
      parse var extra id (sep) x (sep) y
      sender = d~rexxSelf
      if id > 0 then if d~kinds[id] \== .nil then sender = self~pbdlg_getNewControl(d~rexxSelf, "GETNEWCONTROL", .array~of(id))
      self~invoke(d~rexxSelf, entry[2], .array~of(id, "WINDOW", x, y, 0, sender))
      iterate
    end
    if event == "ACTIVATE" then do     -- (flag, the other dialog's handle, the focused control's handle, isMinimized); it must reply
      parse var extra flag (sep) other (sep) focusId
      hOther = self~handleOf(other, 0)
      if other == 0 then hOther = "0x0000000000000000"
      hFocus = self~handleOf(key, focusId)
      if focusId == 0 then hFocus = "0x0000000000000000"
      self~invokeResult(d~rexxSelf, entry[2], .array~of(flag, hOther, hFocus, .false))
      iterate
    end
    if event == "RESIZING" then do     -- (rect, edge); on .true the dialog takes the Rect as the method left it
      parse var first l t r b
      rect = self~classOf("Rect")~new(l, t, r, b)
      if self~invokeResult(d~rexxSelf, entry[2], .array~of(rect, second)) == .true then
        if rect~left \== l | rect~top \== t | rect~right \== r | rect~bottom \== b then
          self~ctlOp(d, 0, "sizing", rect~left rect~top rect~right rect~bottom)
      iterate
    end
    if event == "SIZEMOVEENDED" | event == "RASIZEENDED" then args = .array~new
    else if event == "POSCHANGED" then args = .array~of(0, 0)      -- (upstream gives 0 and the address of a WINDOWPOS, which a program cannot read)
    else args = .array~of(0, second * 65536 + first)
    self~invoke(d~rexxSelf, entry[2], args)
  end

::method handleOf unguarded        -- the handle of a dialog (id 0) or of one of its controls
  use arg key, id
  return "0x"d2x(key * 65536 + id)~right(16, "0")

/* Track bar events: DRAG while the thumb moves, ENDTRACK when it is let go. */
::method en_connectTrackBarEvent unguarded
  use arg self_, msg, a
  return self~connectNotify(self_, a, "DRAG TRACK ENDTRACK TRACK POSITION TRACK UP TRACK DOWN TRACK PAGEUP TRACK PAGEDOWN TRACK TOP TRACK BOTTOM TRACK")

/* Key presses: connectKeyPress(method, keys, filter), connectFKeyPress(method). */
::method keySet unguarded          -- "ALL", "FKEYS", "65-90", "13, 27" ... as a set of virtual key codes
  use arg keys
  codes = .set~new
  do token over keys~translate(" ", ",")~upper~makeArray(" ")
    low = 0
    high = -1
    select
      when token == "ALL" then do
        low = 1; high = 255
      end
      when token == "FKEYS" then do
        low = 112; high = 135
      end
      when token == "ALPHA" then do
        low = 65; high = 90
      end
      when token == "NUMERIC" then do
        low = 48; high = 57
      end
      when token == "ALPHANUMERIC" then do
        low = 48; high = 90
      end
      when token~pos("-") > 1 then parse var token low "-" high
      when token~datatype("W") then do
        low = token; high = token
      end
      otherwise nop
    end
    if low~datatype("W") then if high~datatype("W") then do code = low to high
      codes~put(code)
    end
  end
  return codes
::method connectKeys unguarded
  use arg dlg, method, keys, filter
  d = dlg~oodPeer
  d~keyTable~append(.array~of(method~upper, self~keySet(keys), filter~upper))
  d~cmdTable~append(.array~of(0, "KEY", ""))
  if d~live then self~web~sub(d~key, 0, "KEY")
  return 0
::method en_connectKeyPress unguarded
  use arg self_, msg, a
  return self~connectKeys(self_, a[1], a[2], self~opt(a, 3))
::method en_connectFKeyPress unguarded
  use arg self_, msg, a
  return self~connectKeys(self_, a[1], "FKEYS", "")
::method en_disconnectKeyPress unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  keep = .array~new
  do entry over d~keyTable
    if a~hasIndex(1) then if entry[1] \== a[1]~upper then keep~append(entry)
  end
  d~keyTable = keep
  return 0
::method en_hasKeyPressConnection unguarded
  use arg self_, msg, a
  do entry over self_~oodPeer~keyTable
    if \a~hasIndex(1) then return .true
    if entry[1] == a[1]~upper then return .true
  end
  return .false
::method keyPress unguarded        -- the method gets (key code, shift, control, alt, info); a control's method also the control
  use arg key, code, mods, focusId = 0
  d = self~dialogOf(key)
  if d == .nil then return
  shift = (mods~pos("S") > 0)
  control = (mods~pos("C") > 0)
  alt = (mods~pos("A") > 0)
  do entry over d~keyTable
    if \entry[2]~hasIndex(code) then iterate
    filter = entry[3]
    if filter~wordPos("NONE") > 0 then if shift | control | alt then iterate
    if filter~wordPos("SHIFT") > 0 then if \shift then iterate
    if filter~wordPos("CONTROL") > 0 then if \control then iterate
    if filter~wordPos("ALT") > 0 then if \alt then iterate
    if entry~items > 3 then do      -- connected by a control: only while it has the focus
      if entry[4] \== focusId then iterate
      self~invoke(d~rexxSelf, entry[1], .array~of(code, shift, control, alt, mods, self~controlObject(d, entry[4])))
    end
    else self~invoke(d~rexxSelf, entry[1], .array~of(code, shift, control, alt, mods))
  end
::method controlObject unguarded   -- the control object the program has for an ID; .nil if it has none
  use arg d, id
  do name over d~controls~allIndexes
    if name~word(1) == id then return d~controls[name]
  end
  return .nil
/* connectKeyPress and its family for a control: as the dialog's, but the method runs only
   while that control has the focus, and gets the control as its sixth argument. */
::method dlgctrl_connectKeyPress unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  self~connectKeys(p~dlg~rexxSelf, a[1], a[2], self~opt(a, 3))
  p~dlg~keyTable[p~dlg~keyTable~items]~append(p~id)
  return 0
::method dlgctrl_connectFKeyPress unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  self~connectKeys(p~dlg~rexxSelf, a[1], "FKEYS", "")
  p~dlg~keyTable[p~dlg~keyTable~items]~append(p~id)
  return 0
::method dlgctrl_disconnectKeyPress unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  keep = .array~new
  do entry over p~dlg~keyTable
    mine = (entry~items > 3)
    if mine then mine = (entry[4] == p~id)
    if mine then if a~hasIndex(1) then mine = (entry[1] == a[1]~upper)
    if \mine then keep~append(entry)
  end
  p~dlg~keyTable = keep
  return 0
::method dlgctrl_hasKeyPressConnection unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  do entry over p~dlg~keyTable
    if entry~items < 4 then iterate
    if entry[4] \== p~id then iterate
    if \a~hasIndex(1) then return .true
    if entry[1] == a[1]~upper then return .true
  end
  return .false

/* WM_CONTEXTMENU: the method gets the window's handle and the position. */
::method contextMenu unguarded
  use arg key, id, x, y
  d = self~dialogOf(key)
  if d == .nil then return
  if d~contextMethod == "" then return
  self~invoke(d~rexxSelf, d~contextMethod, .array~of("0x"d2x(key * 65536 + id)~right(16, "0"), x, y))

/* WM_COMMAND: the connected method, or OK / Cancel / Help for IDs 1, 2, 9. */
::method command unguarded
  use arg key, id, code
  d = self~dialogOf(key)
  if d == .nil then return
  dlg = d~rexxSelf
  if d~sheet \== .nil then if code == 0 then if self~sheetButton(d, id) then return
  if self~userMessage(d, 0, 273, code * 65536 + id, key * 65536 + id) \== .nil then return
  if code == 0 then if id == 1 | id == 2 then if d~store["TOD"] \== .nil then do     -- a tab owner's Ok and Cancel
    connected = .false
    do entry over d~cmdTable
      if entry[1] == id then if entry[3] \== "" then connected = .true
    end
    if \connected then do
      if id == 1 then self~invoke(dlg, "TABOWNEROK", .array~new)
      else self~invoke(dlg, "TABOWNERCANCEL", .array~new)
      return
    end
  end
  method = ""
  do entry over d~cmdTable
    if entry[1] \== id then iterate
    if entry[3] == "" then iterate
    if entry[2] \== "*" then if entry[2] \== code then iterate
    method = entry[3]
    leave
  end
  if method \== "" then if code == 0 then if wordPos(id, "1 2 9") > 0 then if \dlg~hasMethod(method) then
    method = ""                      -- (v0.35.1) a connection to a method the dialog has not, as connectAllCommandEvents makes
                                     -- for a menu item "Exit" with id IDOK: the default OK, CANCEL or HELP runs (upstream's BinaryMenuBar)
  if method == "" then do
    if code \== 0 then return
    select
      when id == 1 then method = "OK"
      when id == 2 then method = "CANCEL"
      when id == 9 then method = "HELP"
      otherwise return
    end
  end
  wParam = code * 65536 + id
  lParam = "0x"d2x(key * 65536 + id)~right(16, "0")
  ctl = .nil                         -- (wParam, lParam, id, notify code, control), as upstream's genericCommandInvoke; .nil for a menu item
  if d~live then if d~kinds[id] \== .nil then ctl = self~pbdlg_getNewControl(dlg, "GETNEWCONTROL", .array~of(id))
  self~invoke(dlg, method, .array~of(wParam, lParam, id, code, ctl))

/* Send an event method whose answer is wanted; .nil if it gives none or fails. */
::method invokeResult unguarded
  use arg dlg, method, args
  signal on syntax
  call = .message~new(dlg, method, "A", args)
  call~send
  if call~hasResult then return call~result
  return .nil
syntax:
  say "ooDialog/WASM: error in event method" method":" condition("O")~message
  return .nil

/* Send an event method.  An error in it is reported and the dialog goes on. */
::method invoke unguarded
  expose handlerDepth
  use arg dlg, method, args
  if \var("HANDLERDEPTH") then handlerDepth = 0
  handlerDepth = handlerDepth + 1  -- (msSleep asks: is an event method running?)
  signal on syntax                 -- (a class may answer events in UNKNOWN, as the DLL allowed)
  dlg~sendWith(method, args)
  handlerDepth = handlerDepth - 1
  return
syntax:
  handlerDepth = handlerDepth - 1
  co = condition("O")
  say "ooDialog: error in event method" method": rc" rc "line" sigl condition("C") condition("D")
  if co \== .nil then do
    say "  " co~message
    if co~traceback \== .nil then do line over co~traceback
      say line
    end
  end
  return

/* The seam for a system-classes file (WindowsManager, WindowObject, MenuObject of
   winsystm.cls, done for this machine): the dialogs now on the page, as their own
   ooDialog objects, oldest first.  Everything else such a file needs is ooDialog's
   public API on those objects (title, hwnd, moveTo, resizeTo, show, menuBar ...). */
::method windows unguarded
  expose dialogs
  found = .array~new
  keys = dialogs~allIndexes~sort
  do key over keys
    d = dialogs[key]
    if d~live then if d~embed == .nil then found~append(d~rexxSelf)
  end
  return found

/* winTimer("START", ms) answers a timer; winTimer("WAIT", timer) returns at its next
   tick; winTimer("STOP", timer).  The wait takes the page's events, as msSleep does. */
::method winTimer_rtn unguarded
  expose timers
  use arg , , a
  numeric digits 20
  if \var("TIMERS") then timers = .directory~new
  mode = self~opt(a, 1)~upper
  select
    when mode~abbrev("STA") then do
      ms = 0
      if a~hasIndex(2) then if a[2]~datatype("N") then ms = a[2]
      id = timers~items + 1
      do while timers~hasIndex(id)
        id = id + 1
      end
      timers[id] = .array~of(ms, time("F") + ms * 1000)
      return id
    end
    when mode~abbrev("STO") then do
      if a~hasIndex(2) then timers~remove(a[2])
      return 0
    end
    when mode~abbrev("W") then do
      if \a~hasIndex(2) then return 1
      t = timers[a[2]]
      if t == .nil then return 1
      left = (t[2] - time("F")) / 1000
      if left > 0 then self~msSleep_rtn(.nil, "", .array~of(left))
      t[2] = max(t[2] + t[1] * 1000, time("F"))
      return 0
    end
    otherwise return 1
  end

::method onPumpThread unguarded    -- is the caller below pumpUntilFinished on the call stack?
  do frame over .context~stackFrames
    if frame~name == "PUMPUNTILFINISHED" then return .true
  end
  return .false

::method handlerOutlivedDialogs unguarded
  expose handlerDepth dialogs
  if \var("HANDLERDEPTH") then return .false
  if handlerDepth < 1 then return .false
  do d over dialogs~allItems       -- a dialog marked finished is only waiting for this method to return
    if d~live then if d~rexxSelf~finished \== .true then return .false
  end
  return .true

/* Take the page's events on this thread until the dialog is finished. */
::method pumpUntilFinished unguarded
  use arg dlg
  do while \dlg~finished
    self~gdiShow                      -- (drawing of a thread that keeps its DC is shown within 0.2 s)
    event = .js~nextEvent(0.2)
    if event \== .nil then do
      event~dispatch
      self~gdiShow                    -- (what the event drew appears whole)
    end
  end

/*---- symbolic IDs ------------------------------------------------------------*/
::method putDefaultSymbols unguarded
  use arg dir
  dir["IDOK"] = 1
  dir["IDCANCEL"] = 2
  dir["IDHELP"] = 9
  dir["IDC_STATIC"] = -1
  dir["IDI_DLG_OODIALOG"] = 11
  dir["IDI_DLG_APPICON"] = 12
  dir["IDI_DLG_APPICON2"] = 13
  dir["IDI_DLG_OOREXX"] = 14
  dir["IDI_DLG_DEFAULT"] = 12

::method resolveId unguarded       -- a number, or a symbol of the constDir; -1 if unknown
  use arg obj, rxID
  if rxID~isA(.String) then do
    if rxID~datatype("W") then return rxID
    name = rxID~strip~upper
    if name == "" then return -1
    usage = .constDirUsage
    own = .nil
    if obj \== .nil then if obj~hasMethod("CONSTDIR") then own = obj~constDir
    global = .constDir
    if usage == "use only" | usage == "use first" then do
      if global \== .nil then if global~hasIndex(name) then return global[name]
    end
    if usage \== "use only" then do
      if own \== .nil then if own~hasIndex(name) then return own[name]
    end
    if usage == "use last" then do
      if global \== .nil then if global~hasIndex(name) then return global[name]
    end
  end
  return -1

::method global_resolveSymbolicId unguarded   -- resolveSymbolicId(symbol): by the global .constDir
  use arg self_, msg, a
  return self~resolveId(.nil, a[1])
::method rsrcUtils_resolveResourceID unguarded
  use arg self_, msg, a
  return self~resolveId(self_, a[1])
::method rsrcUtils_checkID unguarded
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id == -1 then self~messageDialog_rtn(.nil, "", .array~of("Resource ID" a[1] "could not be resolved", 0, "ooDialog Error", "OK", "ERROR"))
  return id
::method rsrcUtils_idError unguarded
  use arg self_, msg, a
  return -1
::method rsrcUtils_resolveIconID_pvt unguarded
  use arg self_, msg, a
  if a[1]~datatype("W") then return a[1]
  id = self~resolveId(self_, a[1])
  if id == -1 then return 0
  return id

/*---- ApplicationManager and DlgUtil ------------------------------------------*/
::method dlgutil_init_cls          -- the DLL makes .application here
  expose pkg
  use arg self_, msg, a
  pkg = self_~package
  app = pkg~findClass("ApplicationManager")~new(0)
  .local~application = app
  return 0

::method classOf unguarded         -- a class of ooDialog.cls by name
  expose pkg
  use arg name
  return pkg~findClass(name)

::method app_init
  use arg self_, msg, a
  dir = .directory~new
  .local~constDir = dir
  self_~constDir = dir
  self~putDefaultSymbols(dir)
  .local~constDirUsage = "use never"
  return
::method app_initAutoDetection unguarded
  expose appAutoDetect
  use arg self_, msg, a
  a[1]~autoDetect = appAutoDetect
  return 0
::method app_autoDetection
  expose appAutoDetect
  use arg self_, msg, a
  if a~hasIndex(1) then appAutoDetect = (a[1] == .true)
  else appAutoDetect = .true
  return 0
::method setUsage
  use arg mode
  first = mode~strip~left(1)~upper
  select
    when first == "O" then .local~constDirUsage = "use only"
    when first == "F" then .local~constDirUsage = "use first"
    when first == "L" then .local~constDirUsage = "use last"
    when first == "N" then .local~constDirUsage = "use never"
    otherwise return .false
  end
  return .true
::method addSymbols                -- a header file, or a collection of symbols
  use arg app, src
  if src~isA(.String) then return app~parseIncludeFile(src)
  if src~hasMethod("SUPPLIER") then do
    sup = src~supplier
    do while sup~available
      .constDir[sup~index~upper] = sup~item
      sup~next
    end
    return .true
  end
  return .false
::method app_useGlobalConstDir
  use arg self_, msg, a
  if \self~setUsage(a[1]) then return .false
  if a~hasIndex(2) then return self~addSymbols(self_, a[2])
  return .true
::method app_addToConstDir
  use arg self_, msg, a
  return self~addSymbols(self_, a[1])
::method app_setDefaults
  expose appAutoDetect defFontName defFontSize
  use arg self_, msg, a
  if a~hasIndex(1) then if \self~setUsage(a[1]) then return .false
  if a~hasIndex(2) then if \self~addSymbols(self_, a[2]) then return .false
  if a~hasIndex(3) then appAutoDetect = (a[3] == .true)
  if a~hasIndex(4) then defFontName = a[4]
  if a~hasIndex(5) then defFontSize = a[5]
  return .true
::method app_defaultFont
  expose defFontName defFontSize
  use arg self_, msg, a
  if a~hasIndex(1) then defFontName = a[1]
  if a~hasIndex(2) then defFontSize = a[2]
  return .true
::method app_defaultIcon unguarded
  return .true
::method app_requiredOS unguarded
  return .true
/* .application~srcDir: the directory of the program that was started, not of this
   file (PARSE SOURCE here names oodWeb.cls; in the browser both sit in one directory,
   on another system they do not).  The program is the bottom of the call stack. */
::method app_srcDir_atr unguarded
  expose appSrcDir
  if var("APPSRCDIR") then return appSrcDir
  frames = .context~stackFrames
  bottom = frames[frames~items]
  program = ""
  signal on syntax name noPackage
  program = bottom~executable~package~name
noPackage:
  if program == "" then do
    parse source . . program
    return filespec("LOCATION", program)
  end
  appSrcDir = filespec("LOCATION", program)
  return appSrcDir

::method dlgutil_loWord_cls unguarded
  use arg self_, msg, a
  return self~number(a[1]) // 65536
::method dlgutil_hiWord_cls unguarded
  use arg self_, msg, a
  return (self~number(a[1]) % 65536) // 65536
::method dlgutil_makeLPARAM_cls unguarded
  use arg self_, msg, a
  return ((a[2] + 65536) // 65536) * 65536 + ((a[1] + 65536) // 65536)
::method dlgutil_makeWPARAM_cls unguarded
  use arg self_, msg, a
  return ((a[2] + 65536) // 65536) * 65536 + ((a[1] + 65536) // 65536)
::method dlgutil_and_cls unguarded
  use arg self_, msg, a
  numeric digits 20
  x = self~number(a[1])~d2c(8)
  y = self~number(a[2])~d2c(8)
  return bitand(x, y)~c2d
::method dlgutil_or_cls unguarded
  use arg self_, msg, a
  numeric digits 20
  acc = "00000000 00000000"x
  do v over a
    acc = bitor(acc, self~number(v)~d2c(8))
  end
  return acc~c2d
::method dlgutil_version_cls unguarded
  use arg self_, msg, a
  return "ooDialog 4.2.5 for ooRexx/WASM" self~module_version "(upstream r14160; native layer oodWeb.cls)"
::method dlgutil_comctl32Version_cls unguarded
  return "6.10"
::method dlgutil_screenSize_cls unguarded
  use arg self_, msg, a
  parse value self~web~screen with w h
  return .array~of(w % 2, h % 2, w, h)
::method dlgutil_getSystemMetrics_cls unguarded
  use arg self_, msg, a
  parse value self~web~screen with w h
  if a[1] == 0 then return w
  if a[1] == 1 then return h
  return 0

/* DlgUtil's arithmetic (oodUtilities.cpp). */
::method dlgutil_shiftLeft_cls unguarded       -- unsigned, 64 bits
  use arg self_, msg, a
  numeric digits 40
  amount = 1
  if a~hasIndex(2) then amount = a[2]
  return (self~number(a[1]) * 2 ** amount) // 18446744073709551616
::method dlgutil_shiftRight_cls unguarded
  use arg self_, msg, a
  numeric digits 40
  amount = 1
  if a~hasIndex(2) then amount = a[2]
  return self~number(a[1]) % 2 ** amount
::method dlgutil_sShiftLeft_cls unguarded      -- signed, 64 bits
  use arg self_, msg, a
  numeric digits 40
  amount = 1
  if a~hasIndex(2) then amount = a[2]
  n = (self~number(a[1]) * 2 ** amount) // 18446744073709551616
  if n < 0 then n = n + 18446744073709551616
  if n >= 9223372036854775808 then n = n - 18446744073709551616
  return n
::method dlgutil_sShiftRight_cls unguarded     -- the sign stays
  use arg self_, msg, a
  numeric digits 40
  amount = 1
  if a~hasIndex(2) then amount = a[2]
  n = self~number(a[1])
  if n >= 0 then return n % 2 ** amount
  return -((-n + 2 ** amount - 1) % 2 ** amount)
::method dlgutil_signed32_cls unguarded
  use arg self_, msg, a
  numeric digits 20
  n = self~number(a[1]) // 4294967296
  if n >= 2147483648 then return n - 4294967296
  return n
::method dlgutil_unsigned32_cls unguarded
  use arg self_, msg, a
  numeric digits 20
  n = self~number(a[1])
  if n < 0 then return n + 4294967296
  return n
::method dlgutil_signed_cls unguarded          -- (a pointer-sized number: 64 bits)
  use arg self_, msg, a
  numeric digits 40
  n = self~number(a[1])
  if n >= 9223372036854775808 then return n - 18446744073709551616
  return n
::method dlgutil_unsigned_cls unguarded
  use arg self_, msg, a
  numeric digits 40
  n = self~number(a[1])
  if n < 0 then return n + 18446744073709551616
  return n
::method dlgutil_sloWord_cls unguarded         -- the low word, signed
  use arg self_, msg, a
  numeric digits 40
  n = self~number(a[1])
  if n < 0 then n = n + 18446744073709551616
  n = n // 65536
  if n >= 32768 then return n - 65536
  return n
::method dlgutil_shiWord_cls unguarded         -- the high word of the low 32 bits, signed
  use arg self_, msg, a
  numeric digits 40
  n = self~number(a[1])
  if n < 0 then n = n + 18446744073709551616
  n = (n % 65536) // 65536
  if n >= 32768 then return n - 65536
  return n
::method dlgutil_handleToPointer_cls unguarded
  use arg self_, msg, a
  return a[1]
::method dlgutil_threadID_cls unguarded
  return 1
::method dlgutil_errMsg_cls unguarded          -- (Windows' text for a system error code: there is no Windows)
  use arg self_, msg, a
  return "No description available"
::method dlgutil_screenArea_cls unguarded      -- the work area as a Rect
  use arg self_
  parse value self~web~screen with w h
  return self~classOf("Rect")~new(0, 0, w, h)
::method dlgutil_windowFromPoint_cls unguarded -- the handle of the window at a point of the screen; 0 if none
  use arg self_, msg, a
  parse value self~web~windowAt(a[1]~x, a[1]~y) with key id
  if key == "" then return 0
  return "0x"d2x(key * 65536 + id)~right(16, "0")
::method dlgutil_halt_cls unguarded
  return 0
::method dlgutil_terminate_cls unguarded
  return 0

/* SM: system metrics as class attributes (oodUtilities.cpp).  The values are those of a
   Windows desktop at 96 DPI with its usual settings, except the screen, which is the page. */
::method sm_cxScreen_cls unguarded
  parse value self~web~screen with w .
  return w
::method sm_cyScreen_cls unguarded
  parse value self~web~screen with . h
  return h
::method sm_cMouseButtons_cls unguarded
  return 3
::method sm_cxCursor_cls unguarded
  return 32
::method sm_cyCursor_cls unguarded
  return 32
::method sm_cxDrag_cls unguarded
  return 4
::method sm_cyDrag_cls unguarded
  return 4
::method sm_cxFixedFrame_cls unguarded
  return 3
::method sm_cyFixedFrame_cls unguarded
  return 3
::method sm_cxIcon_cls unguarded
  return 32
::method sm_cyIcon_cls unguarded
  return 32
::method sm_cxSmIcon_cls unguarded
  return 16
::method sm_cySmIcon_cls unguarded
  return 16
::method sm_cxSize_cls unguarded
  return 36
::method sm_cySize_cls unguarded
  return 22
::method sm_cxVScroll_cls unguarded
  return 17
::method sm_cyHScroll_cls unguarded
  return 17
::method sm_cyCaption_cls unguarded
  return 23
::method sm_cyMenu_cls unguarded
  return 20
::method sm_menuDropAlignment_cls unguarded
  return 0
/* SPI: system parameters.  A page cannot change the system: a value that is set is kept for
   this run and answered back, and nothing else changes. */
::method spiValues unguarded
  expose spiTable
  if \var("spiTable") then do
    spiTable = .directory~new
    spiTable~dragWidth = 4
    spiTable~dragHeight = 4
    spiTable~menuAnimation = .false
    spiTable~menuFade = .false
    spiTable~mouseHoverWidth = 4
    spiTable~mouseHoverHeight = 4
    spiTable~mouseHoverTime = 400
    spiTable~wheelScrollLines = 3
    spiTable~updateFlag = 0
  end
  return spiTable
::method spi_init_cls unguarded
  return 0
::method spi_getDragWidth_cls unguarded
  return self~spiValues~dragWidth
::method spi_setDragWidth_cls unguarded
  use arg self_, msg, a
  self~spiValues~dragWidth = a[1]
::method spi_getDragHeight_cls unguarded
  return self~spiValues~dragHeight
::method spi_setDragHeight_cls unguarded
  use arg self_, msg, a
  self~spiValues~dragHeight = a[1]
::method spi_getMenuAnimation_cls unguarded
  return self~spiValues~menuAnimation
::method spi_setMenuAnimation_cls unguarded
  use arg self_, msg, a
  self~spiValues~menuAnimation = (a[1] == .true)
::method spi_getMenuFade_cls unguarded
  return self~spiValues~menuFade
::method spi_setMenuFade_cls unguarded
  use arg self_, msg, a
  self~spiValues~menuFade = (a[1] == .true)
::method spi_getMouseHoverWidth_cls unguarded  -- (one native for the attribute and its setter)
  use arg self_, msg, a
  if msg~right(1) == "=" then self~spiValues~mouseHoverWidth = a[1]
  else return self~spiValues~mouseHoverWidth
::method spi_getMouseHoverHeight_cls unguarded
  use arg self_, msg, a
  if msg~right(1) == "=" then self~spiValues~mouseHoverHeight = a[1]
  else return self~spiValues~mouseHoverHeight
::method spi_getMouseHoverTime_cls unguarded
  use arg self_, msg, a
  if msg~right(1) == "=" then self~spiValues~mouseHoverTime = a[1]
  else return self~spiValues~mouseHoverTime
::method spi_getWheelScrollLines_cls unguarded
  return self~spiValues~wheelScrollLines
::method spi_setWheelScrollLines_cls unguarded
  use arg self_, msg, a
  self~spiValues~wheelScrollLines = a[1]
::method spi_getUpdateFlag_cls unguarded
  return self~spiValues~updateFlag
::method spi_setUpdateFlag_cls unguarded
  use arg self_, msg, a
  self~spiValues~updateFlag = a[1]
::method spi_setWorkArea_cls unguarded
  return 0
::method spi_getNonClientMetrics_cls unguarded -- a directory of the sizes and fonts of a window's frame
  use arg self_
  d = .directory~new
  d~borderWidth = 1
  d~scrollWidth = 17
  d~scrollHeight = 17
  d~captionWidth = 36
  d~captionHeight = 22
  d~smCaptionWidth = 22
  d~smCaptionHeight = 22
  d~menuWidth = 19
  d~menuHeight = 19
  d~paddedBorderWidth = 4
  return d
::method spi_setNonClientMetrics_cls unguarded
  return 0
/* OS: which Windows this is.  It is none: the answers are those of a current 64-bit Windows,
   which is what a program that asks wants to hear before it uses a newer control. */
::method os_isVersion unguarded
  use arg self_, msg
  if msg~left(9) == "ISATLEAST" then return .true
  return (msg == "ISWINDOWS10" | msg == "ISW10")
::method os_is64bit unguarded
  return .true
::method os_is32on64bit unguarded
  return .false
::method os_settingChanged unguarded
  return 0
::method os_shellChangeNotify unguarded
  return 0

/* Windows by handle (ooDialog.cpp): a handle of this port is dialog key * 65536 + control ID. */
::method windowOfHandle unguarded  -- an array (dialog peer, id); .nil if the handle is not a live window
  use arg handle
  n = self~number(handle)
  if \n~datatype("W") | n < 65536 then return .nil
  d = self~dialogOf(n % 65536)
  if d == .nil then return .nil
  if \d~live then return .nil
  return .array~of(d, n // 65536)
::method pbdlg_getWindowText unguarded
  use arg self_, msg, a
  w = self~windowOfHandle(a[1])
  if w == .nil then return ""
  return self~ctlOp(w[1], w[2], "getText")
::method pbdlg_setWindowText unguarded -- 0 on success, 1 if there is no such window
  use arg self_, msg, a
  w = self~windowOfHandle(a[1])
  if w == .nil then return 1
  if self~ctlOp(w[1], w[2], "setText", a[2]) == 1 then return 0
  return 1
::method pbdlg_showWindow unguarded    -- showWindow, hideWindow and their Fast forms
  use arg self_, msg, a
  w = self~windowOfHandle(a[1])
  if w == .nil then return 1
  if msg~left(4) == "HIDE" then self~ctlOp(w[1], w[2], "hide")
  else self~ctlOp(w[1], w[2], "show")
  return 0
::method pbdlg_sendMessageToControl unguarded  -- sendMessageToControl(id, msg, wParam, lParam)
  use arg self_, msg, a
  d = self_~oodPeer
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  return self~winMsg(d, id, a[2], a[3], a[4])
::method pbdlg_sendMessageToWindow unguarded   -- sendMessageToWindow(hwnd, msg, wParam, lParam)
  use arg self_, msg, a
  w = self~windowOfHandle(a[1])
  if w == .nil then return -1
  return self~winMsg(w[1], w[2], a[2], a[3], a[4])
::method pbdlg_putControl unguarded    -- (keeps a control object alive: the port keeps them all)
  return 0
::method dlgctrl_putInBag unguarded
  return 0
::method pbdlg_dumpMessageTable unguarded
  return 0
::method dlgctrl_setWindowTheme unguarded
  return 0
::method dlgctrl_textSize unguarded    -- textSize(text, size): the Size object takes the text's size in pixels, in the control's font
  use arg self_, msg, a
  p = self_~oodPeer
  parse value self~ctlOp(p~dlg, p~id, "textSize", a[1]) with w h .
  if w == "" then return .false
  a[2]~width = w
  a[2]~height = h
  return .true
::method dlgctrl_redrawRect unguarded  -- (the browser redraws by itself)
  return 0
::method dlgctrl_clearRect unguarded
  return 0

/* ReBar and ReBarBandInfo (oodReBar.cpp).  A band holds another control of the same dialog.
   A ReBarBandInfo's peer is a directory.  Bands are numbered from 1 in Rexx.  The page keeps
   id, text, style, child, width and colours of each band; the rest of what a ReBarBandInfo
   says (the other sizes, image index, item data, chevron) is kept here, by the band's id, and
   answered back, and changes nothing that is drawn. */
::method rbbi_init_cls unguarded
  return 0
::method rbbi_unInit unguarded
  return 0
::method rbbi_init unguarded       -- ReBarBandInfo~new(child, text, style, itemData, id, cx, mask)
  use arg self_, msg, a
  info = .directory~new
  if a~hasIndex(1) then info~child = a[1]
  if a~hasIndex(2) then info~text = a[2]
  if a~hasIndex(3) then info~style = a[3]~upper
  if a~hasIndex(4) then info~itemData = a[4]
  if a~hasIndex(5) then info~id = self~resolveId(.nil, a[5])
  if a~hasIndex(6) then info~cx = a[6]
  if a~hasIndex(7) then info~mask = a[7]~upper
  self_~oodPeer = info
  return 0
::method rbbi_child unguarded
  use arg self_
  return self_~oodPeer~child
::method rbbi_setChild unguarded
  use arg self_, msg, a
  self_~oodPeer~child = a[1]
::method rbbi_id unguarded
  use arg self_
  return self~lviGet(self_, "ID", 0)
::method rbbi_setId unguarded
  use arg self_, msg, a
  self_~oodPeer~id = self~resolveId(.nil, a[1])
::method rbbi_style unguarded
  use arg self_
  return self~lviGet(self_, "STYLE", "")
::method rbbi_setStyle unguarded
  use arg self_, msg, a
  self_~oodPeer~style = a[1]~upper
::method rbbi_mask unguarded       -- the mask given, or the one that follows from what is set
  use arg self_
  info = self_~oodPeer
  if info~hasIndex("MASK") then return info~mask
  names = "CHILD CHILD TEXT TEXT STYLE STYLE ITEMDATA LPARAM ID ID CX SIZE CLRBACK COLORS CLRFORE COLORS BITMAPBACK BACKGROUND IMAGEINDEX IMAGE CXMINCHILD CHILDSIZE CYMINCHILD CHILDSIZE CXIDEAL IDEALSIZE CXHEADER HEADERSIZE CHEVRONLOCATION CHEVRONLOCATION CHEVRONSTATE CHEVRONSTATE"
  mask = ""
  do i = 1 to names~words by 2
    if info~hasIndex(names~word(i)) then if mask~wordPos(names~word(i + 1)) == 0 then mask = mask names~word(i + 1)
  end
  return mask~strip
::method rbbi_setMask unguarded
  use arg self_, msg, a
  self_~oodPeer~mask = a[1]~upper
::method rbbi_bitmapBack unguarded
  use arg self_
  return self~lviGet(self_, "BITMAPBACK", .nil)
::method rbbi_setBitmapBack unguarded
  use arg self_, msg, a
  self_~oodPeer["BITMAPBACK"] = a[1]
::method rbbi_chevronLocation unguarded
  use arg self_
  return self~lviGet(self_, "CHEVRONLOCATION", .nil)
::method rbbi_setChevronLocation unguarded
  use arg self_, msg, a
  self_~oodPeer["CHEVRONLOCATION"] = a[1]
::method rbbi_chevronState unguarded
  use arg self_
  return self~lviGet(self_, "CHEVRONSTATE", "")
::method rbbi_setChevronState unguarded
  use arg self_, msg, a
  self_~oodPeer["CHEVRONSTATE"] = a[1]
::method rbbi_clrBack unguarded
  use arg self_
  return self~lviGet(self_, "CLRBACK", 4278190080)
::method rbbi_setClrBack unguarded
  use arg self_, msg, a
  self_~oodPeer["CLRBACK"] = a[1]
::method rbbi_clrFore unguarded
  use arg self_
  return self~lviGet(self_, "CLRFORE", 4278190080)
::method rbbi_setClrFore unguarded
  use arg self_, msg, a
  self_~oodPeer["CLRFORE"] = a[1]
::method rbbi_cx unguarded
  use arg self_
  return self~lviGet(self_, "CX", 0)
::method rbbi_setCx unguarded
  use arg self_, msg, a
  self_~oodPeer["CX"] = a[1]
::method rbbi_cxHeader unguarded
  use arg self_
  return self~lviGet(self_, "CXHEADER", 0)
::method rbbi_setCxHeader unguarded
  use arg self_, msg, a
  self_~oodPeer["CXHEADER"] = a[1]
::method rbbi_cxIdeal unguarded
  use arg self_
  return self~lviGet(self_, "CXIDEAL", 0)
::method rbbi_setCxIdeal unguarded
  use arg self_, msg, a
  self_~oodPeer["CXIDEAL"] = a[1]
::method rbbi_cxMinChild unguarded
  use arg self_
  return self~lviGet(self_, "CXMINCHILD", 0)
::method rbbi_setCxMinChild unguarded
  use arg self_, msg, a
  self_~oodPeer["CXMINCHILD"] = a[1]
::method rbbi_cyChild unguarded
  use arg self_
  return self~lviGet(self_, "CYCHILD", 0)
::method rbbi_setCyChild unguarded
  use arg self_, msg, a
  self_~oodPeer["CYCHILD"] = a[1]
::method rbbi_cyIntegral unguarded
  use arg self_
  return self~lviGet(self_, "CYINTEGRAL", 0)
::method rbbi_setCyIntegral unguarded
  use arg self_, msg, a
  self_~oodPeer["CYINTEGRAL"] = a[1]
::method rbbi_cyMaxChild unguarded
  use arg self_
  return self~lviGet(self_, "CYMAXCHILD", 0)
::method rbbi_setCyMaxChild unguarded
  use arg self_, msg, a
  self_~oodPeer["CYMAXCHILD"] = a[1]
::method rbbi_cyMinChild unguarded
  use arg self_
  return self~lviGet(self_, "CYMINCHILD", 0)
::method rbbi_setCyMinChild unguarded
  use arg self_, msg, a
  self_~oodPeer["CYMINCHILD"] = a[1]
::method rbbi_imageIndex unguarded
  use arg self_
  return self~lviGet(self_, "IMAGEINDEX", -1)
::method rbbi_setImageIndex unguarded
  use arg self_, msg, a
  self_~oodPeer["IMAGEINDEX"] = a[1]
::method rbbi_itemData unguarded
  use arg self_
  return self~lviGet(self_, "ITEMDATA", .nil)
::method rbbi_setItemData unguarded
  use arg self_, msg, a
  self_~oodPeer["ITEMDATA"] = a[1]
::method rbbi_text unguarded
  use arg self_
  return self~lviGet(self_, "TEXT", "")
::method rbbi_setText unguarded
  use arg self_, msg, a
  self_~oodPeer["TEXT"] = a[1]
::method rbJson unguarded          -- what a ReBarBandInfo says to the page, as JSON; only what the info has
  use arg info
  json = ""
  if info~hasIndex("ID") then json = json',"id":'info~id
  if info~hasIndex("TEXT") then json = json',"text":'self~ttJson(info~text)
  if info~hasIndex("STYLE") then json = json',"style":'self~ttJson(info~style)
  if info~hasIndex("CX") then json = json',"cx":'info~cx
  if info~hasIndex("CHILD") then do
    child = 0
    if info~child \== .nil then child = info~child~oodPeer~id
    json = json',"child":'child
  end
  if info~hasIndex("CLRBACK") then if info~clrBack \== 4278190080 then json = json',"bg":"'self~colorOf(info~clrBack)'"'
  if info~hasIndex("CLRFORE") then if info~clrFore \== 4278190080 then json = json',"fg":"'self~colorOf(info~clrFore)'"'
  return "{"json~substr(2)"}"
::method rbKeep unguarded          -- what the page does not keep of a band, by the band's id
  use arg self_, info
  if \info~hasIndex("ID") then return
  p = self_~oodPeer
  kept = p~dlg~store[p~id "rbband" info~id]
  if kept == .nil then kept = .directory~new
  do name over info~allIndexes
    kept[name] = info[name]
  end
  kept~remove("MASK")
  p~dlg~store[p~id "rbband" info~id] = kept
::method rbInfoArg unguarded
  use arg a
  if \a~hasIndex(1) then raise syntax 93.903 array(1)
  if \a[1]~isA(self~classOf("ReBarBandInfo")) then raise syntax 93.948 array(1, "ReBarBandInfo")
  return a[1]~oodPeer
::method rebar_insertBand unguarded    -- insertBand(bandInfo, index): omitted index: the band is the last
  use arg self_, msg, a
  info = self~rbInfoArg(a)
  at = -1
  if a~hasIndex(2) then at = a[2] - 1
  if \info~hasIndex("ID") then do      -- a band is known by its id: one without gets the next free one
    p = self_~oodPeer
    next = p~dlg~store[p~id "rbnext"]
    if next == .nil then next = 60000
    p~dlg~store[p~id "rbnext"] = next + 1
    info~id = next
  end
  self~rbKeep(self_, info)
  return self~op(self_, "rb.insert", at, self~rbJson(info)) == 1
::method rebar_setBandInfo unguarded   -- setBandInfo(bandInfo, index)
  use arg self_, msg, a
  info = self~rbInfoArg(a)
  described = self~op(self_, "rb.get", a[2] - 1)
  if described == "" then return .false
  if \info~hasIndex("ID") then do
    parse var described '"id":' id ','
    info~id = id
    self~rbKeep(self_, info)
    info~remove("ID")
  end
  else self~rbKeep(self_, info)
  return self~op(self_, "rb.set", a[2] - 1, self~rbJson(info)) == 1
::method rebar_getBandInfo unguarded   -- getBandInfo(index, mask): a ReBarBandInfo; .nil if there is no such band
  use arg self_, msg, a
  described = self~op(self_, "rb.get", a[1] - 1)
  if described == "" then return .nil
  p = self_~oodPeer
  parse var described '"id":' id ',"text":"' text '","style":"' style '","child":' child ',"cx":' cx ','
  band = self~classOf("ReBarBandInfo")~new
  info = band~oodPeer
  kept = p~dlg~store[p~id "rbband" id]
  if kept \== .nil then do name over kept~allIndexes
    info[name] = kept[name]
  end
  info~id = id
  info~text = text~changeStr('\"', '"')~changeStr("\\", "\")
  info~style = style
  info~cx = cx
  if child > 0 then info~child = self~controlObject(p~dlg, child)
  return band
::method rebar_deleteBand unguarded
  use arg self_, msg, a
  return self~op(self_, "rb.del", a[1] - 1) == 1
::method rebar_getBandCount unguarded
  use arg self_
  return self~op(self_, "rb.count")
::method rebar_idToIndex unguarded     -- 0 if no band has that id
  use arg self_, msg, a
  return self~op(self_, "rb.indexOf", a[1]) + 1
::method rebar_moveBand unguarded
  use arg self_, msg, a
  return self~op(self_, "rb.move", a[1] - 1, a[2] - 1) == 1
::method rebar_showBand unguarded      -- showBand(index, show): omitted: the band is hidden
  use arg self_, msg, a
  show = .false
  if a~hasIndex(2) then show = (a[2] == .true)
  return self~op(self_, "rb.show", a[1] - 1, show) == 1
::method rebar_setBandWidth unguarded
  use arg self_, msg, a
  return self~op(self_, "rb.set", a[1] - 1, '{"cx":'a[2]'}') == 1
::method rebar_maximizeBand unguarded  -- the band takes what is left of its row
  use arg self_, msg, a
  self~op(self_, "rb.set", a[1] - 1, '{"cx":0}')
  return 0
::method rebar_minimizeBand unguarded  -- (a band is as narrow as its control: nothing to do)
  return 0
::method rebar_getRect unguarded       -- the band's rectangle in the bar; .nil if there is no such band or it is hidden
  use arg self_, msg, a
  parse value self~op(self_, "rb.rect", a[1] - 1) with left top right bottom
  if left == "" then return .nil
  return self~classOf("Rect")~new(left, top, right, bottom)
::method rebar_getBarHeight unguarded
  use arg self_
  return self~op(self_, "rb.height")
::method rebar_getRowCount unguarded
  use arg self_
  return self~op(self_, "rb.rows")
::method rebar_getRowHeight unguarded  -- the height of the row the band is in
  use arg self_, msg, a
  parse value self~op(self_, "rb.rect", a[1] - 1) with . top . bottom
  if top == "" then return 0
  return bottom - top
::method rebar_hitTestInfo unguarded   -- hitTestInfo(point | x, y, directory): the band's index, 0 if none; the directory takes component
  use arg self_, msg, a
  if a[1]~isA(.String) then do
    x = a[1]
    y = a[2]
    info = a[3]
  end
  else do
    x = a[1]~x
    y = a[1]~y
    info = a[2]
  end
  parse value self~op(self_, "rb.hit", x, y) with index component
  if info \== .nil then do
    info~component = component~strip
    info~band = index + 1
  end
  return index + 1
::method rbColor unguarded
  use arg self_, which, a, set
  p = self_~oodPeer
  old = p~dlg~store[p~id which]
  if old == .nil then old = 4278190080      -- CLR_DEFAULT
  if set then do
    color = 4278190080
    if a~hasIndex(1) then color = a[1]
    p~dlg~store[p~id which] = color
    css = ""
    if color \== 4278190080 then css = self~colorOf(color)
    if which == "rbbk" then self~op(self_, "rb.colors", css, "")
    else self~op(self_, "rb.colors", "", css)
  end
  return old
::method rebar_getBkColor unguarded
  use arg self_, msg, a
  return self~rbColor(self_, "rbbk", a, .false)
::method rebar_setBkColor unguarded    -- answers the colour before
  use arg self_, msg, a
  return self~rbColor(self_, "rbbk", a, .true)
::method rebar_getTextColor unguarded
  use arg self_, msg, a
  return self~rbColor(self_, "rbtext", a, .false)
::method rebar_setTextColor unguarded
  use arg self_, msg, a
  return self~rbColor(self_, "rbtext", a, .true)
::method rebar_getBandBorders unguarded
  return self~classOf("Rect")~new(4, 2, 4, 2)
::method rebar_getBandMargins unguarded
  return self~classOf("Rect")~new(0, 0, 0, 0)
::method rbKept unguarded          -- get or set something that is only kept; answers what was there
  use arg self_, name, value, set
  p = self_~oodPeer
  old = p~dlg~store[p~id name]
  if set then p~dlg~store[p~id name] = value
  return old
::method rebar_getBarInfo unguarded    -- the bar's image list; .nil if none
  use arg self_
  return self~rbKept(self_, "rbimages", .nil, .false)
::method rebar_setBarInfo unguarded
  use arg self_, msg, a
  return self~rbKept(self_, "rbimages", a[1], .true)
::method rebar_getColorScheme unguarded
  use arg self_
  scheme = self~rbKept(self_, "rbscheme", .nil, .false)
  if scheme \== .nil then return scheme
  scheme = .directory~new
  scheme~clrBtnHighlight = 4278190080
  scheme~clrBtnShadow = 4278190080
  return scheme
::method rebar_setColorScheme unguarded    -- setColorScheme(directory) or setColorScheme(highlight, shadow)
  use arg self_, msg, a
  if a[1]~isA(.Directory) then scheme = a[1]
  else do
    scheme = .directory~new
    scheme~clrBtnHighlight = a[1]
    scheme~clrBtnShadow = 4278190080
    if a~hasIndex(2) then scheme~clrBtnShadow = a[2]
  end
  self~rbKept(self_, "rbscheme", scheme, .true)
  return 0
::method rebar_getExtendedStyle unguarded
  use arg self_
  style = self~rbKept(self_, "rbex", "", .false)
  if style == .nil then return ""
  return style
::method rebar_setExtendedStyle unguarded  -- setExtendedStyle(mask, style): answers the style before
  use arg self_, msg, a
  old = self~rebar_getExtendedStyle(self_)
  self~rbKept(self_, "rbex", self~opt(a, 2)~upper, .true)
  return old
::method rebar_getPalette unguarded
  return 0
::method rebar_setPalette unguarded
  return 0
::method rebar_setParent unguarded     -- (a control stays with its dialog) answers the dialog
  use arg self_
  return self_~oodPeer~dlg~rexxSelf
::method rebar_setWindowTheme unguarded
  return 0
::method rebar_pushChevron unguarded
  return 0
::method rebar_sizeToRect unguarded    -- (the bar is as wide as the dialog)
  return .true

/* ToolBar and TbButton (oodToolBar.cpp).  A TbButton's peer is a directory.  Buttons are
   numbered from 1 in Rexx.  The page keeps command ID, text, style and state of each button;
   item data and what was said about images are kept here, by command ID.  Images are not
   drawn: a button shows its text. */
::method tbb_init_cls unguarded
  return 0
::method tbb_init unguarded        -- TbButton~new(cmdID, text, style, state, itemData, bitmapID)
  use arg self_, msg, a
  info = .directory~new
  info~cmdID = 0
  if a~hasIndex(1) then info~cmdID = self~resolveId(.nil, a[1])
  info~text = ""
  if a~hasIndex(2) then info~text = a[2]
  info~style = self~opt(a, 3)~upper
  if info~style == "" then info~style = "BUTTON"
  info~state = self~opt(a, 4)~upper
  info~itemData = .nil
  if a~hasIndex(5) then info~itemData = a[5]
  info~bitmapID = -2                -- (I_IMAGENONE)
  if a~hasIndex(6) then info~bitmapID = a[6]
  self_~oodPeer = info
  return 0
::method tbb_cmdID unguarded
  use arg self_
  return self_~oodPeer~cmdID
::method tbb_setCmdID unguarded
  use arg self_, msg, a
  self_~oodPeer~cmdID = self~resolveId(.nil, a[1])
::method tbb_text unguarded
  use arg self_
  return self_~oodPeer~text
::method tbb_setText unguarded
  use arg self_, msg, a
  self_~oodPeer~text = a[1]
::method tbb_style unguarded
  use arg self_
  return self_~oodPeer~style
::method tbb_setStyle unguarded
  use arg self_, msg, a
  self_~oodPeer~style = a[1]~upper
::method tbb_state unguarded
  use arg self_
  return self_~oodPeer~state
::method tbb_setState unguarded
  use arg self_, msg, a
  self_~oodPeer~state = a[1]~upper
::method tbb_itemData unguarded
  use arg self_
  return self_~oodPeer~itemData
::method tbb_setItemData unguarded
  use arg self_, msg, a
  self_~oodPeer~itemData = a[1]
::method tbb_bitmapID unguarded
  use arg self_
  return self_~oodPeer~bitmapID
::method tbb_setBitmapID unguarded
  use arg self_, msg, a
  self_~oodPeer~bitmapID = a[1]
::method tbb_assignBitmapID unguarded  -- assignBitmapID(bitmapID, imageListID, offset): offset is added
  use arg self_, msg, a
  id = a[1]
  if a~hasIndex(3) then id = id + a[3]
  self_~oodPeer~bitmapID = id
  return 0
::method tbPut unguarded           -- one TbButton into the tool bar at a 0-based index (-1: the end)
  use arg self_, button, at
  if \button~isA(self~classOf("TbButton")) then raise syntax 93.948 array(1, "TbButton")
  info = button~oodPeer
  p = self_~oodPeer
  text = info~text
  if text~datatype("W") then do       -- a number is an index into the strings given with addString
    pool = p~dlg~store[p~id "tbstrings"]
    if pool \== .nil then if text >= 1 & text <= pool~items then text = pool[text]
  end
  if text == .nil then text = ""
  self~op(self_, "tb.insert", at, info~cmdID || self~sep || text || self~sep || info~style || self~sep || info~state || self~sep || info~bitmapID)
  if info~itemData \== .nil then self~setItemDataOf(p~dlg, p~id, "tb" info~cmdID, info~itemData)
  return .true
::method tb_addButtons unguarded   -- addButtons(array of TbButton): at the end
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  do i = 1 to a[1]~size
    if \a[1]~hasIndex(i) then raise syntax 93.900 array("The buttons array can not be sparse; index" i "is missing")
    self~tbPut(self_, a[1][i], -1)
  end
  return .true
::method tb_insertButton unguarded -- insertButton(tbButton, index): the button goes before the button at that index
  use arg self_, msg, a
  if a[2] < 1 then raise syntax 93.907 array(2, 1, 4294967295, a[2])
  return self~tbPut(self_, a[1], a[2] - 1)
::method tb_buttonCount unguarded
  use arg self_
  return self~op(self_, "tb.count")
::method tb_commandToIndex unguarded   -- 0 if there is no such command ID
  use arg self_, msg, a
  return self~op(self_, "tb.indexOf", self~resolveId(self_~oodPeer~dlg~rexxSelf, a[1])) + 1
::method tb_indexTocommand unguarded
  use arg self_, msg, a
  parse value self~op(self_, "tb.get", a[1] - 1) with cmd (self~sep) .
  if cmd == "" then return 0
  return cmd
::method tbButtonOf unguarded      -- a TbButton from what the page answers
  use arg self_, described
  if described == "" then return .nil
  parse var described cmd (self~sep) text (self~sep) style (self~sep) state (self~sep) image
  p = self_~oodPeer
  return self~classOf("TbButton")~new(cmd, text, style, state, self~itemData(p~dlg, p~id, "tb" cmd), image)
::method tb_getButton unguarded    -- getButton(index): a TbButton; .nil if there is no such button
  use arg self_, msg, a
  return self~tbButtonOf(self_, self~op(self_, "tb.get", a[1] - 1))
::method tb_getButtonText unguarded    -- by command ID; .nil if there is no such button
  use arg self_, msg, a
  described = self~op(self_, "tb.byCmd", self~resolveId(self_~oodPeer~dlg~rexxSelf, a[1]))
  if described == "" then return .nil
  parse var described . (self~sep) text (self~sep) .
  return text
::method tb_getButtonTextEx unguarded
  forward message "tb_getButtonText"
::method tb_setButtonText unguarded    -- setButtonText(text, cmdID)
  use arg self_, msg, a
  return self~op(self_, "tb.setText", self~resolveId(self_~oodPeer~dlg~rexxSelf, a[2]), a[1]) == 1
::method tbState unguarded
  use arg self_, a, word, on
  return self~op(self_, "tb.setState", self~resolveId(self_~oodPeer~dlg~rexxSelf, a[1]), word, on) == 1
::method tb_checkButton unguarded  -- checkButton(cmdID, check)
  use arg self_, msg, a
  on = .true
  if a~hasIndex(2) then on = (a[2] == .true)
  return self~tbState(self_, a, "CHECKED", on)
::method tb_enableButton unguarded
  use arg self_, msg, a
  on = .true
  if a~hasIndex(2) then on = (a[2] == .true)
  return self~tbState(self_, a, "ENABLED", on)
::method tbHas unguarded
  use arg self_, a, word
  return self~op(self_, "tb.has", self~resolveId(self_~oodPeer~dlg~rexxSelf, a[1]), word) == 1
::method tb_isButtonChecked unguarded
  use arg self_, msg, a
  return self~tbHas(self_, a, "CHECKED")
::method tb_isButtonEnabled unguarded
  use arg self_, msg, a
  return self~tbHas(self_, a, "ENABLED")
::method tb_isButtonHidden unguarded
  use arg self_, msg, a
  return self~tbHas(self_, a, "HIDDEN")
::method tb_isButtonHighlighted unguarded
  use arg self_, msg, a
  return self~tbHas(self_, a, "MARKED")
::method tb_isButtonIndeterminate unguarded
  use arg self_, msg, a
  return self~tbHas(self_, a, "INDETERMINATE")
::method tb_isButtonPressed unguarded
  use arg self_, msg, a
  return self~tbHas(self_, a, "PRESSED")
::method tb_autoSize unguarded     -- (the bar sizes itself to its buttons)
  return 0
::method tb_addString unguarded    -- addString(array of strings): the index (from 1) of the first one added; 0 on failure
  use arg self_, msg, a
  p = self_~oodPeer
  if \a[1]~isA(.Array) then return 0     -- (a ResourceImage's string table: no binary resources here)
  pool = p~dlg~store[p~id "tbstrings"]
  if pool == .nil then do
    pool = .array~new
    p~dlg~store[p~id "tbstrings"] = pool
  end
  first = pool~items + 1
  do text over a[1]
    pool~append(text)
  end
  return first
::method tb_changeBitmap unguarded -- changeBitmap(cmdID, bitmapID, imageListID, offset)
  use arg self_, msg, a
  id = a[2]
  if a~hasIndex(4) then id = id + a[4]
  return self~op(self_, "tb.setImage", self~resolveId(self_~oodPeer~dlg~rexxSelf, a[1]), id) == 1
::method tbImages unguarded        -- what the program said about the tool bar's images
  use arg self_
  p = self_~oodPeer
  images = p~dlg~store[p~id "tbimages"]
  if images == .nil then do
    images = .directory~new
    images~count = 0
    images~size = .nil
    p~dlg~store[p~id "tbimages"] = images
  end
  return images
::method tb_addBitmap unguarded    -- addBitmap(source, count, id): the index of the first new image
  use arg self_, msg, a
  images = self~tbImages(self_)
  first = images~count
  count = 1
  if a~hasIndex(2) then count = a[2]
  images~count = first + count
  return first
::method tb_loadImages unguarded   -- (the system's button images: STDSMALL has 15, VIEWSMALL 12, HISTSMALL 5)
  use arg self_, msg, a
  images = self~tbImages(self_)
  first = images~count
  word = a[1]~upper
  count = 15
  if word~left(4) == "VIEW" then count = 12
  if word~left(4) == "HIST" then count = 5
  images~count = first + count
  return first
::method tb_setBitmapSize unguarded
  use arg self_, msg, a
  images = self~tbImages(self_)
  if images~count > 0 then return .false     -- (only before any bitmap is added)
  if a[1]~isA(.String) then images~size = self~classOf("Size")~new(a[1], a[2])
  else images~size = a[1]
  return .true
::method tbList unguarded          -- get or set one of the tool bar's image lists; answers the list before
  use arg self_, which, a, set
  images = self~tbImages(self_)
  old = images[which]
  if set then do
    images[which] = a[1]
    self~ilPush(self_, a[1], which)     -- (NORMAL, HOT, DISABLED, PRESSED: the page draws the one that fits the button's state)
  end
  return old
::method tb_getImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "NORMAL", a, .false)
::method tb_setImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "NORMAL", a, .true)
::method tb_getDisabledImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "DISABLED", a, .false)
::method tb_setDisabledImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "DISABLED", a, .true)
::method tb_getHotImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "HOT", a, .false)
::method tb_setHotImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "HOT", a, .true)
::method tb_getPressedImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "PRESSED", a, .false)
::method tb_setPressedImageList unguarded
  use arg self_, msg, a
  return self~tbList(self_, "PRESSED", a, .true)
::method tb_getExtendedStyle unguarded
  use arg self_
  style = self~tbImages(self_)~exStyle
  if style == .nil then return ""
  return style
::method tb_setExtendedStyle unguarded -- answers the style before
  use arg self_, msg, a
  old = self~tb_getExtendedStyle(self_)
  self~tbImages(self_)~exStyle = a[1]~upper
  return old
/* customize (v0.42.0): Windows' Customize Toolbar dialog, an ooDialog dialog here (OodTbCustomize
   in oodExtras.cls), modal, with the notices of TB_CUSTOMIZE in the order of Wine's toolbar.c:
   BEGINADJUST; QUERYINSERT (index: the button count + 1); without a .true for it the dialog is not
   shown; INITCUSTOMIZE (.false: no Help button); QUERYDELETE for each button (its answer: may it be
   removed); GETBUTTONINFO from index 1 until it is not answered .true; the dialog; ENDADJUST.
   The arguments are upstream's (oodToolBar.cpp: tbnSimple, tbnQuery, tbnGetButtonInfo, ...). */
::method tbnAsk unguarded          -- the answer of the program's method for a tool bar notice; .nil if none is connected
  use arg tb, event, args
  p = tb~oodPeer
  answer = .nil
  do entry over p~dlg~notifyTable
    if entry[1] \== p~id | entry[2] \== event then iterate
    answer = self~invokeResult(p~dlg~rexxSelf, entry[3], args)
  end
  return answer
::method tbnTell unguarded         -- tbnSimple: (id, code, toolBar)
  use arg tb, event
  codes = "BEGINADJUST 4294966593 ENDADJUST 4294966592 TOOLBARCHANGE 4294966588 CUSTHELP 4294966587"
  self~tbnAsk(tb, event, .array~of(tb~oodPeer~id, codes~word(codes~wordPos(event) + 1), tb))
::method tbButtonAt unguarded      -- the TbButton at a 0-based index
  use arg tb, at
  return self~tbButtonOf(tb, self~op(tb, "tb.get", at))
::method tbCustInsert unguarded    -- the dialog's Add and moves: QUERYINSERT, then the button goes in at a 0-based index
  use arg tb, button, at
  if self~tbnAsk(tb, "QUERYINSERT", .array~of(tb~oodPeer~id, at + 1, button, tb)) \== .true then return .false
  self~tbPut(tb, button, at)
  return .true
::method tbCustDelete unguarded    -- TB_DELETEBUTTON: DELETINGBUTTON (id, command id, toolBar), then the button goes
  use arg tb, at
  button = self~tbButtonAt(tb, at)
  if button == .nil then return .nil
  self~tbnAsk(tb, "DELETINGBUTTON", .array~of(tb~oodPeer~id, button~cmdID, tb))
  self~op(tb, "tb.delete", at)
  return button
::method tbCustMove unguarded      -- the dialog's Move Up and Move Down: QUERYINSERT, then out and in again
  use arg tb, from, to
  button = self~tbButtonAt(tb, from)
  if button == .nil then return .false
  if self~tbnAsk(tb, "QUERYINSERT", .array~of(tb~oodPeer~id, to + 1, button, tb)) \== .true then return .false
  self~tbCustDelete(tb, from)
  self~tbPut(tb, button, to)
  return .true
::method tbCustRemovable unguarded -- QUERYDELETE for the button at a 0-based index
  use arg tb, at
  return self~tbnAsk(tb, "QUERYDELETE", .array~of(tb~oodPeer~id, at + 1, self~tbButtonAt(tb, at), tb)) == .true
::method tb_customize unguarded
  use arg self_
  p = self_~oodPeer
  id = p~id
  self~tbnTell(self_, "BEGINADJUST")
  count = self~op(self_, "tb.count")
  if self~tbnAsk(self_, "QUERYINSERT", .array~of(id, count + 1, self~classOf("TbButton")~new, self_)) == .true then do
    help = (self~tbnAsk(self_, "INITCUSTOMIZE", .array~of(id, self_)) \== .false)
    current = .array~new
    removable = .array~new
    do i = 0 to count - 1
      current~append(self~tbButtonAt(self_, i))
      removable~append(self~tbCustRemovable(self_, i))
    end
    available = .array~new
    do i = 1 to 4096                 -- (Windows stops at the first answer that is not .true)
      button = self~classOf("TbButton")~new
      if self~tbnAsk(self_, "GETBUTTONINFO", .array~of(id, i, 127, button, self_)) \== .true then leave
      if button~style~wordPos("SEP") > 0 then iterate
      if self~op(self_, "tb.indexOf", button~cmdID) >= 0 then iterate
      button~text = button~text~left(min(button~text~length, 127))
      at = available~items + 1       -- in order of command id, as Windows' list
      do k = 1 to available~items
        if available[k]~cmdID > button~cmdID then do
          at = k
          leave
        end
      end
      if at == 1 then available~insert(button, .nil)
      else available~insert(button, at - 1)
    end
    self~classOf("OodTbCustomize")~new(self, self_, current, removable, available, help)~execute("SHOWTOP")
  end
  self~tbnTell(self_, "ENDADJUST")
  return 0

/* StatusBar (oodStatusBar.cpp).  Parts are numbered from 1 in Rexx. */
::method stb_setParts unguarded    -- setParts(array of right edges in pixels; -1: to the end)
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  edges = ""
  do i = 1 to a[1]~size
    if \a[1]~hasIndex(i) then raise syntax 93.900 array("The edges array can not be sparse; index" i "is missing")
    if \a[1][i]~datatype("W") then raise syntax 93.900 array("The edges array must hold whole numbers; found" a[1][i])
    edges = edges a[1][i]
  end
  return self~op(self_, "sb.setParts", edges~strip) == 1
::method stb_getParts unguarded    -- getParts(array): the number of parts; the array takes their right edges
  use arg self_, msg, a
  edges = self~op(self_, "sb.parts")~makeArray(" ")
  if a~hasIndex(1) then do i = 1 to edges~items
    a[1][i] = edges[i]
  end
  return edges~items
::method stb_setText unguarded     -- setText(text, index, type)
  use arg self_, msg, a
  return self~op(self_, "sb.setText", a[2] - 1, a[1]) == 1
::method stb_getText unguarded     -- getText(index, directory): the directory, if given, takes the draw type
  use arg self_, msg, a
  if self~op(self_, "sb.has", a[1] - 1) \== 1 then return ""
  if a~hasIndex(2) then a[2]~drawType = "LOWERBORDERS"
  return self~op(self_, "sb.text", a[1] - 1)
::method stb_getTextLength unguarded
  use arg self_, msg, a
  if self~op(self_, "sb.has", a[1] - 1) \== 1 then return 0
  if a~hasIndex(2) then a[2]~drawType = "LOWERBORDERS"
  return self~op(self_, "sb.text", a[1] - 1)~length
::method stb_setTipText unguarded  -- setTipText(text, index)
  use arg self_, msg, a
  return self~op(self_, "sb.setTip", a[2] - 1, a[1]) == 1
::method stb_getTipText unguarded
  use arg self_, msg, a
  return self~op(self_, "sb.tip", a[1] - 1)
::method stb_simple unguarded      -- simple(.true | .false): one text instead of the parts
  use arg self_, msg, a
  on = .true
  if a~hasIndex(1) then on = (a[1] == .true)
  self~op(self_, "sb.simple", on)
  return 0
::method stb_isSimple unguarded
  use arg self_
  return self~op(self_, "sb.isSimple") == 1
::method stb_getRect unguarded     -- the part's rectangle in the bar; .nil if there is no such part
  use arg self_, msg, a
  parse value self~op(self_, "sb.rect", a[1] - 1) with left top right bottom
  if left == "" then return .nil
  return self~classOf("Rect")~new(left, top, right, bottom)
::method stb_getBorders unguarded  -- horizontal border, vertical border, gap between parts
  return .array~of(0, 1, 1)
::method stb_setMinHeight unguarded
  use arg self_, msg, a
  self~op(self_, "sb.minHeight", a[1])
  return 0
::method stb_setBkColor unguarded  -- answers the colour before (CLR_DEFAULT the first time)
  use arg self_, msg, a
  p = self_~oodPeer
  old = p~dlg~store[p~id "bk"]
  if old == .nil then old = 4278190080
  p~dlg~store[p~id "bk"] = a[1]
  if a[1] == 4278190080 then self~op(self_, "sb.bk", "")
  else self~op(self_, "sb.bk", self~colorOf(a[1]))
  return old
::method stb_setIcon unguarded     -- setIcon(icon, part): the picture before the part's text; .nil takes it away
  use arg self_, msg, a
  p = self_~oodPeer
  p~dlg~store[p~id "icon" a[2]] = a[1]
  key = ""
  if a[1] \== .nil then if a[1]~hasMethod("oodPeer") then key = a[1]~oodPeer
  self~ctlOpWhenLive(p~dlg, p~id, "sb.icon", a[2] - 1, key)
  return .true
::method stb_getIcon unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  return p~dlg~store[p~id "icon" a[1]]

/* The old names of DynamicDialog's create methods (oodUser.cpp): the same arguments in the
   old order.  Each row: the new method, then for each old argument its new position. */
::method dyndlgOldName unguarded
  use arg self_, a, method, positions
  args = .array~new
  do i = 1 to positions~words
    if a~hasIndex(i) then args[positions~word(i)] = a[i]
  end
  return self_~sendWith(method, args)
::method dyndlg_addButton unguarded          -- addButton(id, x, y, cx, cy, text, msgToRaise, opts, loadOptions)
  use arg self_, msg, a
  return self~dyndlgOldName(self_, a, "createPushButton", "1 2 3 4 5 7 8 6 9")
::method dyndlg_addRadioButton unguarded     -- addRadioButton / addCheckBox(id, attributeName, x, y, cx, cy, text, opts, loadOptions)
  use arg self_, msg, a
  method = "createCheckBox"
  if msg == "ADDRADIOBUTTON" then method = "createRadioButton"
  return self~dyndlgOldName(self_, a, method, "1 8 2 3 4 5 7 6 9")
::method dyndlg_addGroupBox unguarded        -- addGroupBox(x, y, cx, cy, text, opts, id)
  use arg self_, msg, a
  return self~dyndlgOldName(self_, a, "createGroupBox", "2 3 4 5 7 6 1")
::method dyndlg_addEntryLine unguarded       -- addEntryLine / addPasswordLine(id, attributeName, x, y, cx, cy, opts)
  use arg self_, msg, a
  method = "createEdit"
  if msg == "ADDPASSWORDLINE" then method = "createPasswordEdit"
  return self~dyndlgOldName(self_, a, method, "1 7 2 3 4 5 6")
::method dyndlg_addMethod unguarded          -- addListBox, addComboBox, addTreeControl, addListControl, addSliderControl, addTabControl
  use arg self_, msg, a
  names = "ADDLISTBOX createListBox ADDCOMBOBOX createComboBox ADDTREECONTROL createTreeView ADDLISTCONTROL createListView ADDSLIDERCONTROL createTrackBar ADDTABCONTROL createTab"
  at = names~wordPos(msg)
  if at == 0 then raise syntax 93.900 array('the method "'msg'" has no create method')
  return self~dyndlgOldName(self_, a, names~word(at + 1), "1 7 2 3 4 5 6")
::method dyndlg_init_cls unguarded
  return 0

/* The dialog's background, tab stops; the list-view's colours, styles and columns. */
::method sysColorOf unguarded      -- a COLOR_ index of Windows as a CSS colour
  use arg index
  colors = "#c8c8c8 #000000 #99b4d1 #bfcddb #f0f0f0 #ffffff #646464 #000000 #000000 #000000 #b4b4b4 #f4f7fc #ababab #0078d7 #ffffff #f0f0f0 #a0a0a0 #6d6d6d #000000 #000000 #ffffff #696969 #e3e3e3 #000000 #ffffe1 #f0f0f0 #0066cc #b9d1ea #d7e4f2 #0078d7 #f0f0f0"
  if \index~datatype("W") then return ""
  if index < 0 | index >= colors~words then return ""
  return colors~word(index + 1)
::method pbdlg_backgroundColor unguarded   -- backgroundColor(colour, isColorRef) / backgroundSysColor(index)
  use arg self_, msg, a
  if msg == "BACKGROUNDSYSCOLOR" then css = self~sysColorOf(a[1])
  else css = self~colorOf(a[1])
  if css == "" then return .false
  self~ctlOpWhenLive(self_~oodPeer, 0, "color", css, "")
  return .true
::method pbdlg_tiledBackgroundBitmap unguarded
  use arg self_, msg, a
  key = self~imageKey(a[1])
  if key == "" then return 1
  self~ctlOpWhenLive(self_~oodPeer, 0, "backdrop", key, "TILE")
  return 0
::method pbdlg_setTabGroup unguarded   -- setTabStop(id, add) / setGroup(id, add): groups are not kept
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  add = .true
  if a~hasIndex(2) then add = (a[2] == .true)
  if msg == "SETTABSTOP" then self~ctlOp(self_~oodPeer, id, "tabStop", add)
  return 0
::method lv_setColor unguarded     -- bkColor=, textColor=, textBkColor=
  use arg self_, msg, a
  p = self_~oodPeer
  p~dlg~store[p~id msg~strip("T", "=")] = a[1]
  background = p~dlg~store[p~id "BKCOLOR"]
  if background == .nil then background = p~dlg~store[p~id "TEXTBKCOLOR"]
  foreground = p~dlg~store[p~id "TEXTCOLOR"]
  css = ""
  if background \== .nil then css = self~colorOf(background)
  fg = ""
  if foreground \== .nil then fg = self~colorOf(foreground)
  self~op(self_, "color", css, fg)
  return 0
::method lv_getColor unguarded     -- bkColor, textColor, textBkColor: -1 if none was set
  use arg self_, msg
  p = self_~oodPeer
  color = p~dlg~store[p~id msg]
  if color == .nil then return -1
  return color
::method lv_stringWidthPx unguarded
  use arg self_, msg, a
  parse value self~op(self_, "textSize", a[1]) with w .
  if \w~datatype("N") then return 0
  return w
::method lv_getColumnOrder unguarded   -- the columns from left to right: they are never moved
  use arg self_
  order = .array~new
  do c = 0 to self~op(self_, "lv.colCount") - 1
    order~append(c)
  end
  return order
::method lv_setColumnOrder unguarded   -- (columns cannot be moved: true only for the order they have)
  use arg self_, msg, a
  count = self~op(self_, "lv.colCount")
  if a[1]~items \== count then return .false
  do c = 1 to count
    if a[1][c] \== c - 1 then return .false
  end
  return .true
::method lv_addRemoveStyle unguarded   -- addStyle / removeStyle: a view keyword changes the view
  use arg self_, msg, a
  if msg == "ADDSTYLE" then self~lvViewStyle(self_, a[1])
  return 0
::method lv_replaceStyle unguarded     -- replaceStyle(remove, add)
  use arg self_, msg, a
  self~lvViewStyle(self_, a[2])
  return 0
::method lvViewStyle unguarded
  use arg self_, style
  do word over style~upper~makeArray(" ")
    if "ICON SMALLICON LIST REPORT"~wordPos(word) > 0 then self~op(self_, "lv.view", word)
  end

/* Item data of a combo box and a tree-view; lines of an edit; margins of a button. */
::method cb_setItemData unguarded  -- setItemData(index, data): index from 1; answers the data that was there
  use arg self_, msg, a
  p = self_~oodPeer
  uid = self~op(self_, "optUid", a[1] - 1)
  if uid == 0 then return .nil
  old = self~itemData(p~dlg, p~id, uid)
  data = .nil
  if a~hasIndex(2) then data = a[2]
  self~setItemDataOf(p~dlg, p~id, uid, data)
  return old
::method cb_getItemData unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  uid = self~op(self_, "optUid", a[1] - 1)
  if uid == 0 then return .nil
  return self~itemData(p~dlg, p~id, uid)
::method cb_removeItemData unguarded
  use arg self_, msg, a
  return self~cb_setItemData(self_, msg, .array~of(a[1]))
::method cb_getCue unguarded
  use arg self_
  return self~op(self_, "getCue")
::method e_getCue unguarded
  use arg self_
  return self~op(self_, "getCue")
/* sortChildrenCB(parent, method, param): the direct children of the item are put in the order
   a method of the dialog gives.  The method gets the item data of two children and param,
   and answers a negative number, 0 or a positive number. */
::method tv_sortChildrenCB unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  parent = self~tvItem(a, 1)
  dlg = p~dlg~rexxSelf
  if \dlg~hasMethod(a[2]) then raise syntax 93.900 array('sortChildrenCB: the dialog has no method "'a[2]'"')
  param = .nil
  if a~hasIndex(3) then param = a[3]
  keys = .array~new
  do h over self~op(self_, "tv.kids", parent)~makeArray(" ")
    keys~append(.array~of(self~itemData(p~dlg, p~id, h), h))
  end
  if keys~items < 2 then return .true
  order = ""
  do pair over keys~stableSortWith(.OodCallOrder~new(dlg, a[2], param))
    order = order pair[2]
  end
  return self~op(self_, "tv.order", parent, order~strip) == 1
::method tv_removeItemData unguarded   -- answers the data that was there
  use arg self_, msg, a
  p = self_~oodPeer
  item = self~tvItem(a, 1)
  old = self~itemData(p~dlg, p~id, item)
  self~setItemDataOf(p~dlg, p~id, item, .nil)
  return old
::method tv_getItemHeight unguarded
  use arg self_
  return self~op(self_, "rowHeight")
::method e_lineFromIndex unguarded -- the line (from 1) that holds a character index (from 1); omitted: the caret's line
  use arg self_, msg, a
  at = -1
  if a~hasIndex(1) then at = a[1] - 1
  return self~op(self_, "lineOf", at) + 1
::method e_lineIndex unguarded     -- the character index (from 1) of the start of a line (from 1); 0 if there is no such line
  use arg self_, msg, a
  line = -1
  if a~hasIndex(1) then line = a[1] - 1
  return self~op(self_, "lineStart", line) + 1
::method e_lineLength unguarded
  use arg self_, msg, a
  line = -1
  if a~hasIndex(1) then line = a[1] - 1
  return self~op(self_, "lineLen", line)
::method e_setTabStops unguarded   -- one tab stop, in dialog units, repeats: about four dialog units to a character
  use arg self_, msg, a
  if a[1]~items < 1 then return .false
  self~op(self_, "tabSize", max(1, a[1][1] % 4))
  return .true
::method e_getRect unguarded       -- the formatting rectangle: the client area less the padding
  use arg self_
  parse value self~op(self_, "pad", "") with left top right bottom
  size = self_~getRealSize
  return self~classOf("Rect")~new(left, top, size~width - right, size~height - bottom)
::method e_setRect unguarded
  use arg self_, msg, a
  size = self_~getRealSize
  r = a[1]
  self~op(self_, "pad", max(0, r~top) max(0, size~width - r~right) max(0, size~height - r~bottom) max(0, r~left))
  return 0
::method e_showBallon unguarded    -- (a balloon tip of an edit is not shown)
  return .false
::method e_hideBallon unguarded
  return .false
::method bc_getTextMargin unguarded
  use arg self_
  parse value self~op(self_, "pad", "") with left top right bottom
  return self~classOf("Rect")~new(left, top, right, bottom)
::method bc_setTextMargin unguarded
  use arg self_, msg, a
  r = a[1]
  self~op(self_, "pad", r~top r~right r~bottom r~left)
  return .true

/*---- PlainBaseDialog ---------------------------------------------------------*/
/* The fifth argument of a dialog's init (checkDlgType of ooDialog.cpp).  For a ControlDialog
   it is the owner dialog.  A ControlDlgInfo or TabOwnerDlgInfo is not ported: it is kept. */
::method dialogOwnerData
  use arg dlg, ownerData
  if ownerData == .nil then return
  if dlg~isA(self~classOf("ControlDialog")) then do
    if ownerData~isA(self~classOf("PlainBaseDialog")) then dlg~oodPeer~ownerDialog = ownerData
    else if ownerData~isA(self~classOf("ControlDlgInfo")) then do
      dlg~oodPeer~store["ownerData"] = ownerData
      self~cdiApply(dlg, ownerData)
    end
    else raise syntax 93.900 array("argument 5 must be a PlainBaseDialog or a ControlDialogInfo object; found" ownerData)
  end
  else dlg~oodPeer~store["ownerData"] = ownerData
  if dlg~isA(self~classOf("TabOwnerDialog")) then self~tod_tabOwnerDlgInit(dlg)
::method dialogInit                -- from PlainBaseDialog~init (patches.txt)
  expose defFontName defFontSize
  use arg dlg, library, resource
  d = .OodDlg~new(self~newKey, dlg, library, resource)
  d~fontName = defFontName
  d~fontSize = defFontSize
  dlg~oodPeer = d
  return d

::method pbdlg_setDefaultFont_cls
  expose defFontName defFontSize
  use arg self_, msg, a
  defFontName = a[1]
  if a~hasIndex(2) then defFontSize = a[2]
  return 0
::method pbdlg_getFontName_cls unguarded
  expose defFontName
  return defFontName
::method pbdlg_getFontSize_cls unguarded
  expose defFontSize
  return defFontSize

::method pbdlg_getAutoDetect unguarded
  use arg self_
  return self_~oodPeer~autoDetect
::method pbdlg_setAutoDetect unguarded
  use arg self_, msg, a
  self_~oodPeer~autoDetect = (a[1] == .true)
  return
::method pbdlg_getDlgHandle unguarded
  use arg self_
  d = self_~oodPeer
  if \d~live then return 0
  return d~hwnd
::method pbdlg_getDlgID unguarded
  use arg self_
  return self_~oodPeer~dlgID
::method pbdlg_setDlgID unguarded
  use arg self_, msg, a
  self_~oodPeer~dlgID = a[1]
  return
::method pbdlg_getFontNameSize unguarded
  use arg self_, msg
  if msg == "FONTNAME" then return self_~oodPeer~fontName
  return self_~oodPeer~fontSize
::method pbdlg_setFontName_pvt unguarded
  use arg self_, msg, a
  self_~oodPeer~fontName = a[1]
  return
::method pbdlg_setFontSize_pvt unguarded
  use arg self_, msg, a
  self_~oodPeer~fontSize = a[1]
  return
::method pbdlg_setDlgFont unguarded
  use arg self_, msg, a
  self_~oodPeer~fontName = a[1]
  if a~hasIndex(2) then self_~oodPeer~fontSize = a[2]
  return
::method pbdlg_getLibrary unguarded
  use arg self_
  return self_~oodPeer~library
::method pbdlg_getResourceID unguarded
  use arg self_
  return self_~oodPeer~resourceID
::method pbdlg_getParentDlg_pvt unguarded
  use arg self_
  return self_~oodPeer~parentDlg
::method pbdlg_setParentDlg_pvt unguarded
  use arg self_, msg, a
  self_~oodPeer~parentDlg = a[1]
  return
::method pbdlg_getOwnerDialog unguarded
  use arg self_
  return self_~oodPeer~ownerDialog
::method pbdlg_setOwnerDialog unguarded
  use arg self_, msg, a
  self_~oodPeer~ownerDialog = a[1]
  return
::method pbdlg_isDialogActive unguarded
  use arg self_
  return self_~oodPeer~live
::method pbdlg_get unguarded
  use arg self_
  return self_~dlgHandle
::method pbdlg_unInit unguarded
  return

::method pbdlg_show unguarded      -- show(options), restore()
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~live then return .false
  options = "NORMAL"
  if a~hasIndex(1) then options = a[1]
  self~web~show(d~key, options~upper)
  if options~upper~pos("HIDE") == 0 then self~gdiPaintAll(d)      -- Windows paints the owner-drawn controls now
  return .true
::method pbdlg_toTheTop unguarded
  use arg self_
  self~op(self_, "top")
  return 0
::method pbdlg_doMinMax unguarded
  use arg self_, msg
  if msg == "ISMAXIMIZED" | msg == "ISMINIMIZED" then return .false
  return 0
::method pbdlg_center unguarded
  return 0

::method pbdlg_stopIt unguarded              -- leaving(), the page's dialog goes away, finalStopIt()
  use arg self_, msg, a
  d = self_~oodPeer
  code = -1
  if d~live then do
    if self_~finished then self_~leaving
    self~finishChildren(d)
    self~web~destroy(d~key)
    d~live = .false
    self~deregister(d)
    self~finishOwned(self_)
    code = 0
  end
  if a~hasIndex(1) then self_~finalStopIt(a[1])
  else self_~finalStopIt
  return code

::method pbdlg_getControlText unguarded
  use arg self_, msg, a
  return self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), "getText")
::method pbdlg_setControlText unguarded
  use arg self_, msg, a
  if self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), "setText", a[2]) == 1 then return 0
  return 1
::method pbdlg_getControlHandle unguarded   -- getControlHandle(id, hDlg): hDlg, a dialog's handle, is optional
  use arg self_, msg, a
  d = self_~oodPeer
  if a~hasIndex(2) then do
    w = self~windowOfHandle(a[2])
    if w == .nil then return 0
    d = w[1]
  end
  id = self~resolveId(self_, a[1])
  if self~ctlOp(d, id, "exists") \== 1 then return 0
  return "0x"d2x(d~key * 65536 + id)~right(16, "0")
::method pbdlg_getControlID unguarded
  use arg self_, msg, a
  return self~number(a[1]) // 65536
::method pbdlg_enableDisableControl unguarded
  use arg self_, msg, a
  self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), "enable", (msg == "ENABLECONTROL"))
  return 0
::method pbdlg_showControl unguarded
  use arg self_, msg, a
  opName = "show"
  if msg~left(4) == "HIDE" then opName = "hide"
  self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), opName)
  return 0
::method pbdlg_focusControl unguarded
  use arg self_, msg, a
  self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), "focus")
  return 0
::method pbdlg_setFocus unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  previous = self~pbdlg_getFocus(self_)
  self~ctlOp(d, self~number(a[1]) // 65536, "focus")
  return previous
::method pbdlg_getFocus unguarded
  use arg self_
  d = self_~oodPeer
  id = self~ctlOp(d, 0, "focusId")
  if id == "" | id == 0 then return 0
  return "0x"d2x(d~key * 65536 + id)~right(16, "0")
::method pbdlg_tabTo unguarded
  use arg self_, msg
  self~ctlOp(self_~oodPeer, 0, "tab", (msg == "TABTONEXT"))
  return 0

/* A control object: newEdit(id), newPushButton(id) ... */
::method pbdlg_newControl unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~live then return .nil
  id = self~resolveId(self_, a[1])
  if id < 1 then return .nil
  d = self~catOwnerOf(self_, d, id, a)                 -- a CategoryDialog: a control of a page
  if self~ctlOp(d, id, "exists") \== 1 then return .nil
  name = msg~substr(4)
  if name == "PUSHBUTTON" then name = "BUTTON"
  if name == "CONTROL" then return .nil
  cacheKey = id name
  cached = d~controls[cacheKey]
  if cached \== .nil then return cached
  cls = self~classOf(name)
  if cls == .nil then return .nil
  ctl = cls~new(self_, id, .OodCtl~new(d, id, d~kinds[id]))
  d~controls[cacheKey] = ctl
  return ctl
::method pbdlg_getNewControl unguarded  -- newControl(id): the object of whatever control has that ID
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~live then return .nil
  id = self~resolveId(self_, a[1])
  if id < 1 then return .nil
  kind = self~catOwnerOf(self_, d, id, a)~kinds[id]
  if kind == .nil then return .nil
  kinds = "BUTTON CHECK RADIO GROUP STATIC FRAME IMAGE EDIT LIST COMBO PROGRESS LISTVIEW TREEVIEW TAB UPDOWN TRACKBAR DATETIMEPICKER MONTHCALENDAR"
  names = "PUSHBUTTON CHECKBOX RADIOBUTTON GROUPBOX STATIC STATIC STATIC EDIT LISTBOX COMBOBOX PROGRESSBAR LISTVIEW TREEVIEW TAB UPDOWN TRACKBAR DATETIMEPICKER MONTHCALENDAR"
  at = kinds~wordPos(kind~word(1)~upper)
  if at == 0 then return .nil
  return self~pbdlg_newControl(self_, "NEW"names~word(at), a)
::method pbdlg_newControlEx unguarded   -- newUpDown, newReBar, newStatusBar, newToolBar ...
  forward message "pbdlg_newControl"
::method dlgctrl_unInit unguarded
  return

/*---- dialog data: controls <-> data attributes --------------------------------*/
::method pbdlg_connect_ControName unguarded
  use arg self_, msg, a
  kind = self~dataKind(msg~substr(8))
  if kind == "" then return -1
  if a~hasIndex(2) then id = self_~addAttribute(a[1], a[2])
  else id = self_~addAttribute(a[1])
  if id == -1 then return -1
  self_~oodPeer~dataTable~append(.array~of(id, kind))
  return 0

::method dataKind unguarded        -- the kind of control of a connectXxx / getXxxData name
  use arg name
  select
    when name~abbrev("EDIT") then return "EDIT"
    when name~abbrev("CHECKBOX") then return "CHECK"
    when name~abbrev("RADIOBUTTON") then return "RADIO"
    when name~abbrev("LISTBOX") then return "LIST"
    when name~abbrev("COMBOBOX") then return "COMBO"
    otherwise return ""
  end

::method connectCreated unguarded  -- connectCreatedControl() of oodUser.cpp
  use arg dlg, rxID, id, attributeName, kind
  if attributeName == "" then attributeName = "DATA"id
  dlg~addAttribute(rxID, attributeName)
  dlg~oodPeer~dataTable~append(.array~of(id, kind))
  return 0

::method getData unguarded         -- the data of one control
  use arg d, id, kind
  select
    when kind == "CHECK" | kind == "RADIO" then return self~winMsg(d, id, 240)
    when kind == "UPDOWN" then return self~winMsg(d, id, 1138)
    when kind == "TRACKBAR" then return self~winMsg(d, id, 1024)
    when kind == "TAB" then do
      current = self~winMsg(d, id, 4875)
      if current < 0 then return ""
      return self~ctlOp(d, id, "tab.text", current)
    end
    when kind == "LISTVIEW" then return self~ctlOp(d, id, "lv.next", -1, "SELECTED")
    when kind == "TREEVIEW" then return self~ctlOp(d, id, "tv.text", self~ctlOp(d, id, "tv.special", "SELECTED"))
    when kind == "DATETIMEPICKER" | kind == "MONTHCALENDAR" | kind == "SCROLLBAR" | kind == "PROGRESS" then return ""
    when kind == "LIST" then do
      if self~listMulti(d, id) then return self~ctlOp(d, id, "selItems")
      return self~ctlOp(d, id, "getText")
    end
    otherwise return self~ctlOp(d, id, "getText")
  end

::method listMulti unguarded           -- may a list box have several items selected?  (EXTSEL by itself too, v0.45.0)
  use arg d, id
  opts = self~kindOpts(d, id)
  return opts~pos("MULTI") > 0 | opts~pos("EXTSEL") > 0

::method setData unguarded
  use arg d, id, kind, data
  select
    when kind == "CHECK" | kind == "RADIO" then do
      if data~datatype("W") then self~winMsg(d, id, 241, data)
      else self~winMsg(d, id, 241, 0)
    end
    when kind == "LIST" then do
      if self~listMulti(d, id) then do
        self~winMsg(d, id, 389, 0, -1)
        do n over data~makeArray(" ")
          if n~datatype("W") then if n > 0 then self~winMsg(d, id, 389, 1, n - 1)
        end
      end
      else if data \== "" then self~ctlOp(d, id, "selectText", data)
    end
    when kind == "COMBO" then do
      if data \== "" then self~ctlOp(d, id, "selectText", data)
    end
    when kind == "UPDOWN" then do
      if data~datatype("W") then self~winMsg(d, id, 1137, 0, data)
    end
    when kind == "TRACKBAR" then do
      if data~datatype("W") then self~winMsg(d, id, 1029, 1, data)
    end
    when kind == "TAB" then do
      if data \== "" then self~ctlOp(d, id, "tab.selectText", data)
    end
    when kind == "EDIT" | kind == "STATIC" then self~ctlOp(d, id, "setText", data)
    when kind == "LISTVIEW" | kind == "TREEVIEW" | kind == "DATETIMEPICKER" | kind == "MONTHCALENDAR" | kind == "SCROLLBAR" | kind == "PROGRESS" then nop
    otherwise self~ctlOp(d, id, "setText", data)
  end
  return 0

::method kindOpts unguarded        -- the creation options of a control
  use arg d, id
  do c over d~template
    if c["id"] == id then return c["opts"]
  end
  return ""

::method kindOf unguarded
  use arg d, id
  do entry over d~dataTable
    if entry[1] == id then return entry[2]
  end
  k = d~kinds[id]
  if k == .nil then return "EDIT"
  if k == "BUTTON" | k == "STATIC" | k == "GROUP" then return "EDIT"
  return k

::method pbdlg_putDlgDataInStem_pvt unguarded
  use arg self_, msg, a
  stem = a[1]
  do d over self~dataPeers(self_)
    do entry over d~dataTable
      stem[entry[1]] = self~getData(d, entry[1], entry[2])
    end
  end
  return 0
::method pbdlg_setDlgDataFromStem_pvt unguarded
  use arg self_, msg, a
  stem = a[1]
  do d over self~dataPeers(self_)
    do entry over d~dataTable
      id = entry[1]
      if \stem~hasIndex(id) then iterate
      self~setData(d, id, entry[2], stem[id])
    end
  end
  return 0
::method dataPeers unguarded        -- the peers whose controls hold a dialog's data: it, and a CategoryDialog's pages
  use arg self_
  d = self_~oodPeer
  if d~catMain \== .nil then d = d~catMain
  peers = .array~of(d)
  if d~catPages \== .nil then do p over d~catPages
    peers~append(p)
  end
  return peers
::method pbdlg_getControlData unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  id = self~resolveId(self_, a[1])
  kind = self~dataKind(msg~substr(4))
  if kind == "" then kind = self~kindOf(d, id)
  return self~getData(d, id, kind)
::method pbdlg_setControlData unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  id = self~resolveId(self_, a[1])
  kind = self~dataKind(msg~substr(4))
  if kind == "" then kind = self~kindOf(d, id)
  return self~setData(d, id, kind, a[2])
::method dlgctrl_data unguarded
  use arg self_
  p = self_~oodPeer
  return self~getData(p~dlg, p~id, self~kindOf(p~dlg, p~id))
::method dlgctrl_dataEquals unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  self~setData(p~dlg, p~id, self~kindOf(p~dlg, p~id), a[1])
  return

/*---- DynamicDialog: the dialog template ---------------------------------------*/
::method dyndlg_dynamicInit unguarded
  return 0
::method dyndlg_getBasePtr unguarded
  use arg self_
  if self_~oodPeer~templateActive then return 1
  return 0
::method dyndlg_getActivePtr unguarded
  use arg self_
  if self_~oodPeer~templateActive then return 1
  return 0
::method dyndlg_getDialogItemCount unguarded
  use arg self_
  return self_~oodPeer~template~items
::method dyndlg_setBasePtr unguarded
  return
::method dyndlg_setActivePtr unguarded
  return
::method dyndlg_setDialogItemCount unguarded
  return

::method dyndlg_create unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  spec = .StringTable~new
  spec["key"] = d~key
  spec["x"] = a[1]; spec["y"] = a[2]; spec["cx"] = a[3]; spec["cy"] = a[4]
  spec["title"] = ""
  if a~hasIndex(5) then spec["title"] = a[5]
  spec["opts"] = ""
  if a~hasIndex(6) then spec["opts"] = a[6]~upper
  if a~hasIndex(8) then if a[8] \== "" then d~fontName = a[8]
  if a~hasIndex(9) then if a[9]~datatype("W") then if a[9] > 0 then d~fontSize = a[9]
  d~spec = spec
  d~sizeX = a[3]
  d~sizeY = a[4]
  d~templateActive = .true
  self_~defineDialog
  return .true

::method dyndlg_startParentDialog unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~templateActive then return .false
  spec = d~spec
  spec["fontName"] = d~fontName
  spec["fontSize"] = d~fontSize
  if a~hasIndex(2) then if a[2] == .true then spec["modeless"] = 1
  if d~embed \== .nil then do
    spec["parent"] = d~embed[1]
    spec["px"] = d~embed[2]
    spec["py"] = d~embed[3]
  end
  answer = self~web~create(spec, d~template)
  parse var answer fx fy pw ph
  d~factorX = fx
  d~factorY = fy
  d~pixelCX = pw
  d~pixelCY = ph
  d~live = .true
  if d~store["RA"] \== .nil then self~ctlOp(d, 0, "ra.init", self~raSpec(d))
  d~templateActive = .false
  self~register(d)
  do entry over d~cmdTable
    self~web~sub(d~key, entry[1], entry[2])
  end
  if d~menu \== .nil then self~menuSync(d~menu)
  do entry over d~deferred
    self~web~op(d~key, entry[1], entry[2], entry[3], entry[4], entry[5])
  end
  d~deferred~empty
  if d~store["TOD"] \== .nil then self~todStart(self_)      -- a tab owner: its tabs and start pages
  return .true

::method dyndlg_stop unguarded
  use arg self_
  d = self_~oodPeer
  if d~live then do
    self~web~destroy(d~key)
    d~live = .false
    self~deregister(d)
  end
  return

/* One control more in the template (or in the live dialog). */
::method addItem unguarded
  use arg dlg, kind, rxID, x, y, cx, cy, opts, text
  d = dlg~oodPeer
  if \d~templateActive then if \d~live then return -2
  id = -1
  if rxID \== .nil then id = self~resolveId(dlg, rxID)
  c = .StringTable~new
  c["kind"] = kind; c["id"] = id
  c["x"] = x; c["y"] = y; c["cx"] = cx; c["cy"] = cy
  c["opts"] = opts~upper
  c["text"] = text
  d~template~append(c)
  if id > 0 then d~kinds[id] = kind
  if d~live then self~web~addControl(d~key, c)
  return id

::method opt unguarded             -- an optional string argument
  use arg a, i
  if a~hasIndex(i) then return a[i]
  return ""

::method textExtent unguarded      -- the size in dialog units a text needs, in the dialog's font
  use arg d, text
  parse value self~web~measure(text, d~fontName, d~fontSize) with width height .
  return .array~of(width, height)

::method factors unguarded         -- pixels per dialog unit of a dialog, before or after it exists
  use arg d
  if d~live then return .array~of(d~factorX, d~factorY)
  parse value self~web~measure("x", d~fontName, d~fontSize) with . . . . fx fy
  return .array~of(fx, fy)

::method convertUnits unguarded    -- a Point, Size or Rect converted in place
  use arg obj, fx, fy, toPixels
  select
    when obj~hasMethod("RIGHT") then names = .array~of("LEFT", fx, "TOP", fy, "RIGHT", fx, "BOTTOM", fy)
    when obj~hasMethod("WIDTH") then names = .array~of("WIDTH", fx, "HEIGHT", fy)
    otherwise names = .array~of("X", fx, "Y", fy)
  end
  do i = 1 to names~items by 2
    value = obj~send(names[i])
    if toPixels then value = (value * names[i + 1])~format(, 0)
    else value = (value / names[i + 1])~format(, 0)
    obj~send(names[i]"=", value)
  end
  return .true

::method pbdlg_pixel2dlgUnit unguarded
  use arg self_, msg, a
  f = self~factors(self_~oodPeer)
  return self~convertUnits(a[1], f[1], f[2], .false)
::method pbdlg_dlgUnit2pixel unguarded
  use arg self_, msg, a
  f = self~factors(self_~oodPeer)
  return self~convertUnits(a[1], f[1], f[2], .true)

::method pbdlg_getTextSizeDu unguarded
  use arg self_, msg, a
  extent = self~textExtent(self_~oodPeer, a[1])
  return .Size~new(extent[1], extent[2])
::method pbdlg_getTextSizeDlg unguarded
  use arg self_, msg, a
  d = self~dlgOf(self_)
  fontName = d~fontName
  fontSize = d~fontSize
  if a~hasIndex(2) then fontName = a[2]
  if a~hasIndex(3) then fontSize = a[3]
  parse value self~web~measure(a[1], fontName, fontSize) with width height .
  return .Size~new(width, height)
::method dlgctrl_getTextSizeDlg unguarded
  forward message "pbdlg_getTextSizeDlg"
::method pbdlg_getTextSizeTitleBar unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  parse value self~web~measure(a[1], d~fontName, d~fontSize) with . . width height .
  return .Size~new(width, height)
::method wb_getTextSizePx unguarded
  use arg self_, msg, a
  d = self~dlgOf(self_)
  parse value self~web~measure(a[1], d~fontName, d~fontSize) with . . width height .
  return .Size~new(width, height)
::method wb_getTextSizeScreen unguarded
  forward message "wb_getTextSizePx"

::method dyndlg_createPushButton unguarded
  use arg self_, msg, a
  opts = self~opt(a, 6)
  text = self~opt(a, 7)
  id = self~addItem(self_, "BUTTON", a[1], a[2], a[3], a[4], a[5], opts, text)
  if id < 1 then return id
  if id < 3 | id == 9 then return 0
  method = self~opt(a, 8)~space(0)
  loadOptions = self~opt(a, 9)~upper
  if loadOptions~pos("CONNECTBUTTONS") > 0 then method = self~methodName(text)
  if method \== "" then self~addCommand(self_, id, 0, method)
  return 0

::method methodName unguarded      -- a button's label as a method name
  use arg text
  return text~changeStr("&", "")~space(0)~translate("", ".:?!")~space(0)

::method dyndlg_createRadioButton unguarded   -- also createCheckBox
  use arg self_, msg, a
  opts = self~opt(a, 6)
  text = self~opt(a, 7)
  kind = "RADIO"
  if msg == "CREATECHECKBOX" then kind = "CHECK"
  cx = 0
  cy = 10
  if a~hasIndex(4) then cx = a[4]
  else cx = self~textExtent(self_~oodPeer, text)[1] + 12
  if a~hasIndex(5) then cy = a[5]
  id = self~addItem(self_, kind, a[1], a[2], a[3], cx, cy, opts, text)
  if id < 1 then return id
  if self_~autoDetect then do
    attribute = self~opt(a, 8)
    if attribute == "" then attribute = text
    self~connectCreated(self_, a[1], id, attribute, kind)
  end
  loadOptions = self~opt(a, 9)~upper
  if kind == "RADIO" then if loadOptions~pos("CONNECTRADIOS") > 0 then self~addCommand(self_, id, 0, "ID"self~methodName(text))
  if kind == "CHECK" then if loadOptions~pos("CONNECTCHECKS") > 0 then self~addCommand(self_, id, 0, "ID"self~methodName(text))
  return 0

::method dyndlg_createGroupBox unguarded
  use arg self_, msg, a
  rxID = -1
  if a~hasIndex(1) then rxID = a[1]
  id = self~addItem(self_, "GROUP", rxID, a[2], a[3], a[4], a[5], self~opt(a, 6), self~opt(a, 7))
  if id < -1 then return id
  return 0

::method dyndlg_createStaticText unguarded
  use arg self_, msg, a
  rxID = -1
  if a~hasIndex(1) then rxID = a[1]
  text = self~opt(a, 7)
  extent = self~textExtent(self_~oodPeer, text)
  cx = extent[1]
  cy = extent[2]
  if a~hasIndex(4) then cx = a[4]
  if a~hasIndex(5) then cy = a[5]
  id = self~addItem(self_, "STATIC", rxID, a[2], a[3], cx, cy, self~opt(a, 6), text)
  if id < -1 then return id
  return 0

::method dyndlg_createStatic unguarded
  use arg self_, msg, a
  rxID = -1
  if a~hasIndex(1) then rxID = a[1]
  opts = self~opt(a, 6)~upper
  kind = "STATIC"
  if opts~pos("RECT") > 0 | opts~pos("FRAME") > 0 | opts~pos("ETCHED") > 0 then kind = "FRAME"
  id = self~addItem(self_, kind, rxID, a[2], a[3], a[4], a[5], opts, self~opt(a, 7))
  if id < -1 then return id
  return 0

::method dyndlg_createStaticFrame unguarded   -- createBlackRect, createGrayFrame, createEtchedHorizontal ...
  use arg self_, msg, a
  rxID = -1
  if a~hasIndex(1) then rxID = a[1]
  id = self~addItem(self_, "FRAME", rxID, a[2], a[3], a[4], a[5], self~opt(a, 6) msg~substr(7), "")
  if id < -1 then return id
  return 0

::method dyndlg_createEdit unguarded
  use arg self_, msg, a
  cy = 12
  if a~hasIndex(5) then cy = a[5]
  opts = self~opt(a, 6)
  if msg == "CREATEPASSWORDEDIT" then opts = opts "PASSWORD"
  id = self~addItem(self_, "EDIT", a[1], a[2], a[3], a[4], cy, opts, "")
  if id < 1 then return id
  if self_~autoDetect then self~connectCreated(self_, a[1], id, self~opt(a, 7), "EDIT")
  return 0

::method dyndlg_createListBox unguarded
  use arg self_, msg, a
  id = self~addItem(self_, "LIST", a[1], a[2], a[3], a[4], a[5], self~opt(a, 6), "")
  if id < 1 then return id
  if self_~autoDetect then self~connectCreated(self_, a[1], id, self~opt(a, 7), "LIST")
  return 0

::method dyndlg_createComboBox unguarded
  use arg self_, msg, a
  id = self~addItem(self_, "COMBO", a[1], a[2], a[3], a[4], a[5], self~opt(a, 6), "")
  if id < 1 then return id
  if self_~autoDetect then self~connectCreated(self_, a[1], id, self~opt(a, 7), "COMBO")
  return 0

::method dyndlg_createProgressBar unguarded
  use arg self_, msg, a
  id = self~addItem(self_, "PROGRESS", a[1], a[2], a[3], a[4], a[5], self~opt(a, 6), "")
  if id < 1 then return id
  return 0

::method dyndlg_addIconResource unguarded     -- addIconResource(id, fileName): kept for .Image~userIcon; 0, -1 for a bad ID
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  self_~oodPeer~store["ICON" id] = a[2]
  return 0

::method dyndlg_createNamedControl unguarded  -- createListView, createTreeView, createTab, createUpDown, createTrackBar ...
  use arg self_, msg, a
  kind = msg~substr(7)
  id = self~addItem(self_, kind, a[1], a[2], a[3], a[4], a[5], self~opt(a, 6), "")
  if id < 1 then return id
  if "STATUSBAR TOOLBAR REBAR"~wordPos(kind) > 0 then return 0     -- (these have no data)
  if self_~autoDetect then self~connectCreated(self_, a[1], id, self~opt(a, 7), kind)
  return 0

/*---- ResDialog and BinaryMenuBar: binary Windows resources -----------------------------*/
/* This layer does not read .dll or .res files.  A resource reader is plugged in:
 *     .oodn~resourceProvider = anObject
 * and must answer two messages.
 *   dialogTemplate(library, id)  ->  .nil, or a directory with
 *       x y cx cy (dialog units), title, opts (the style keywords of UserDialog~create),
 *       fontName, fontSize, and controls: an array, in creation order, of directories
 *       kind id x y cx cy text opts
 *       kind is one of BUTTON CHECK RADIO GROUP STATIC FRAME EDIT LIST COMBO PROGRESS
 *       LISTVIEW TREEVIEW TAB UPDOWN TRACKBAR DATETIMEPICKER, and TOOLBAR STATUSBAR REBAR; opts are the style
 *       keywords the createXxx methods of DynamicDialog take.
 *   menuTemplate(library, id)    ->  .nil, or an array of directories, depth first:
 *       depth (0 is the bar) id text flags (CHECKED GRAYED SEPARATOR RADIO ...)
 * library is the name given to ResDialog~new, as a path of this file system; id is numeric. */
::attribute resourceProvider unguarded

::method needProvider unguarded
  use arg what
  if self~resourceProvider \== .nil then return self~resourceProvider
  if .js~hasMethod("resourceProvider") then do     -- v0.44.0: a host's js.cls may have one (asked for by lane oorexx-android)
    self~resourceProvider = .js~resourceProvider
    if self~resourceProvider \== .nil then return self~resourceProvider
  end
  raise syntax 98.900 array("ooDialog/WASM:" what "needs a reader of binary Windows resources; set .oodn~resourceProvider (see oodWeb.cls)")

::method resTemplate unguarded     -- the dialog's template from the resource reader; .false if there is none
  use arg self_, library, rxID
  d = self_~oodPeer
  provider = self~needProvider("a dialog from a resource file")
  id = self~resolveId(self_, rxID)
  t = provider~dialogTemplate(self~path(library), id)
  if t == .nil then return .false
  spec = .StringTable~new
  spec["key"] = d~key
  spec["x"] = t~x; spec["y"] = t~y; spec["cx"] = t~cx; spec["cy"] = t~cy
  spec["title"] = t~title
  spec["opts"] = t~opts~upper
  if t~hasIndex("FONTNAME") then d~fontName = t~fontName
  if t~hasIndex("FONTSIZE") then d~fontSize = t~fontSize
  d~spec = spec
  d~sizeX = t~cx
  d~sizeY = t~cy
  d~templateActive = .true
  do c over t~controls
    cid = self~addItem(self_, c~kind, c~id, c~x, c~y, c~cx, c~cy, c~opts, c~text)
    if cid > 0 then if "EDIT CHECK RADIO LIST COMBO"~wordPos(c~kind) > 0 then d~dataTable~append(.array~of(cid, c~kind))
  end
  return .true
::method resdlg_startDialog_pvt unguarded
  use arg self_, msg, a
  if \self~resTemplate(self_, a[1], a[2]) then return .false
  return self~dyndlg_startParentDialog(self_, msg, .array~of(a[3], a[4]))
::method resdlg_getDataTableIDs_pvt unguarded
  use arg self_
  ids = .array~new
  do d over self~dataPeers(self_)
    do entry over d~dataTable
      ids~append(entry[1])
    end
  end
  return ids

/*---- ControlDialog: a dialog shown inside its owner dialog ---------------------------------------*/
::method ctlInfoOf unguarded
  use arg dlg
  d = dlg~oodPeer
  if d~ctlInfo == .nil then do
    info = .directory~new
    info~extraOptions = ""
    info~initializing = .true
    info~pageTitle = ""
    info~wasActivated = .false
    d~ctlInfo = info
  end
  return d~ctlInfo
::method cd_init unguarded
  return 0
::method cd_init_cls unguarded
  return 0
/* customDrawControl(id, "ListView" | "TreeView", method, flags): the method (onCustomDraw if
   omitted) is asked how to draw each row in view (lvSimpleCustomDraw of oodListView.cpp).
   It gets one LvCustomDrawSimple or TvCustomDrawSimple, sets clrText, clrTextBk, font and
   reply on it, and answers .true to have them used.  A reply with CDRF_NOTIFYSUBITEMDRAW from
   a list-view's row asks the method again for each of its columns. */
::method cd_customDrawControl unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  id = self~resolveId(self_, a[1])
  if id < 1 then return .false
  name = self~opt(a, 2)~upper
  if name \== "LISTVIEW" & name \== "TREEVIEW" then raise syntax 93.900 array('customDrawControl: custom draw is not implemented for "'a[2]'"; ListView and TreeView are')
  method = "onCustomDraw"
  if a~hasIndex(3) then if a[3] \== "" then method = a[3]
  d~store["CD" id] = .array~of(name, method)
  self~ctlOpWhenLive(d, id, "cd.on")
  return .true
::method cdCss unguarded           -- a colour of a custom draw answer: '' if none was set
  use arg color
  if color == .nil then return '""'
  if color == 4278190080 | color == 4294967295 then return '""'      -- CLR_DEFAULT, CLR_NONE
  return '"'self~colorOf(color)'"'
::method cdFont unguarded
  use arg font
  if font == .nil then return '""'
  return self~ttJson(self~gdiFontCss(font))
::method cdAskOne unguarded        -- one question to the program; the paint as JSON fields, or "" if it answered no
  use arg dlg, method, cls, info
  answer = self~invokeResult(dlg, method, .array~of(self~classOf(cls)~new(info)))
  if answer \== .true then return ""
  return self~cdCss(info~clrText)","self~cdCss(info~clrTextBk)","self~cdFont(info~font)
::method cdEvent unguarded         -- the page drew rows: ask the program about each
  use arg key, id, rows
  d = self~dialogOf(key)
  if d == .nil then return
  entry = d~store["CD" id]
  if entry == .nil then return
  dlg = d~rexxSelf
  json = ""
  if entry[1] == "LISTVIEW" then do
    parse var rows first last .
    columns = self~ctlOp(d, id, "lv.colCount")
    do i = first to last
      if \d~live then return
      uid = self~ctlOp(d, id, "lv.uid", i)
      if uid == 0 then leave
      info = .directory~new
      info~drawStage = 65537         -- CDDS_ITEMPREPAINT
      info~item = i
      info~subItem = 0
      info~id = id
      info~itemData = self~itemData(d, id, uid)
      info~reply = 0
      paint = self~cdAskOne(dlg, entry[2], "LvCustomDrawSimple", info)
      if paint == "" then iterate
      cells = "[-1,"paint"]"
      if info~reply~datatype("W") then if info~reply // 64 >= 32 then do c = 0 to columns - 1    -- CDRF_NOTIFYSUBITEMDRAW
        sub = .directory~new
        sub~drawStage = 196609       -- CDDS_SUBITEMPREPAINT
        sub~item = i
        sub~subItem = c
        sub~id = id
        sub~itemData = info~itemData
        sub~reply = 0
        subPaint = self~cdAskOne(dlg, entry[2], "LvCustomDrawSimple", sub)
        if subPaint \== "" then cells = cells",["c","subPaint"]"
      end
      if json \== "" then json = json","
      json = json"["uid",["cells"]]"
    end
  end
  else do item over rows~makeArray(" ")
    if \d~live then return
    parse var item h ":" level
    info = .directory~new
    info~drawStage = 65537
    info~item = self~tvHandle(h)
    info~level = level
    info~id = id
    info~itemData = self~itemData(d, id, h)
    info~reply = 0
    paint = self~cdAskOne(dlg, entry[2], "TvCustomDrawSimple", info)
    if paint == "" then iterate
    if json \== "" then json = json","
    json = json"["h","paint"]"
  end
  self~ctlOp(d, id, "cd.paint", "["json"]")         -- (always: the page waits for the answer before it asks again)
::method lvcds_init_cls unguarded
  return 0
::method lvcds_init unguarded      -- (made by cdEvent with the directory that is its state)
  use arg self_, msg, a
  if \a~hasIndex(1) then raise syntax 93.900 array("The LvCustomDrawSimple class can not be instantiated from Rexx code")
  if \a[1]~isA(.Directory) then raise syntax 93.900 array("The LvCustomDrawSimple class can not be instantiated from Rexx code")
  self_~oodPeer = a[1]
  return 0
::method lvcds_getDrawStage unguarded
  use arg self_
  return self_~oodPeer~drawStage
::method lvcds_getID unguarded
  use arg self_
  return self_~oodPeer~id
::method lvcds_getItem unguarded
  use arg self_
  return self_~oodPeer~item
::method lvcds_getItemData unguarded
  use arg self_
  return self_~oodPeer~itemData
::method lvcds_getSubItem unguarded
  use arg self_
  return self_~oodPeer~subItem
::method lvcds_setClrText unguarded
  use arg self_, msg, a
  self_~oodPeer~clrText = a[1]
::method lvcds_setClrTextBk unguarded
  use arg self_, msg, a
  self_~oodPeer~clrTextBk = a[1]
::method lvcds_setFont unguarded
  use arg self_, msg, a
  self_~oodPeer~font = a[1]
::method lvcds_setReply unguarded
  use arg self_, msg, a
  self_~oodPeer~reply = a[1]
::method tvcds_init_cls unguarded
  return 0
::method tvcds_init unguarded
  use arg self_, msg, a
  if \a~hasIndex(1) then raise syntax 93.900 array("The TvCustomDrawSimple class can not be instantiated from Rexx code")
  if \a[1]~isA(.Directory) then raise syntax 93.900 array("The TvCustomDrawSimple class can not be instantiated from Rexx code")
  self_~oodPeer = a[1]
  return 0
::method tvcds_getDrawStage unguarded
  use arg self_
  return self_~oodPeer~drawStage
::method tvcds_getID unguarded
  use arg self_
  return self_~oodPeer~id
::method tvcds_getItem unguarded
  use arg self_
  return self_~oodPeer~item
::method tvcds_getItemData unguarded
  use arg self_
  return self_~oodPeer~itemData
::method tvcds_getLevel unguarded
  use arg self_
  return self_~oodPeer~level
::method tvcds_setClrText unguarded
  use arg self_, msg, a
  self_~oodPeer~clrText = a[1]
::method tvcds_setClrTextBk unguarded
  use arg self_, msg, a
  self_~oodPeer~clrTextBk = a[1]
::method tvcds_setFont unguarded
  use arg self_, msg, a
  self_~oodPeer~font = a[1]
::method tvcds_setReply unguarded
  use arg self_, msg, a
  self_~oodPeer~reply = a[1]
::method cd_controlDlgInit unguarded
  return 0
::method cd_get_extraOptions unguarded
  use arg self_
  return self~ctlInfoOf(self_)~extraOptions
::method cd_set_extraOptions unguarded
  use arg self_, msg, a
  self~ctlInfoOf(self_)~extraOptions = a[1]
  return
::method cd_get_initializing unguarded
  use arg self_
  return self~ctlInfoOf(self_)~initializing
::method cd_set_initializing unguarded
  use arg self_, msg, a
  self~ctlInfoOf(self_)~initializing = (a[1] == .true)
  return
::method cd_get_isManaged unguarded
  use arg self_
  return self~ctlInfoOf(self_)~managed == .true
::method cd_get_pageTitle unguarded
  use arg self_
  return self~ctlInfoOf(self_)~pageTitle
::method cd_set_pageTitle unguarded
  use arg self_, msg, a
  self~ctlInfoOf(self_)~pageTitle = a[1]
  return
::method cd_get_wasActivated unguarded
  use arg self_
  return self~ctlInfoOf(self_)~wasActivated

::method startInOwner unguarded    -- make the dialog inside its owner, at its template's position
  use arg self_
  d = self_~oodPeer
  owner = d~ownerDialog
  if owner == .nil then return 0
  od = owner~oodPeer
  if \od~live then return 0
  if \d~templateActive then return 0
  left = (d~spec["x"] * od~factorX)~format(, 0)
  top = (d~spec["y"] * od~factorY)~format(, 0)
  d~embed = .array~of(od~key, left, top)
  if \self~dyndlg_startParentDialog(self_, "", .array~new) then return 0
  self~ctlInfoOf(self_)~wasActivated = .true
  self~raPage(self_)
  self~web~show(d~key, "NORMAL")
  return d~hwnd
::method dyndlg_startChildDialog unguarded
  use arg self_
  if self_~oodPeer~catMain \== .nil then return self~catStartPage(self_)
  return self~startInOwner(self_)
::method resCtrlDlg_startDialog_pvt unguarded
  use arg self_, msg, a
  if \self~resTemplate(self_, a[1], a[2]) then return .false
  return self~startInOwner(self_) \== 0

/*---- test(): upstream's debugging hooks --------------------------------------------------------
   Each method named test (zTest for a list-view, routineTest) is a hook the ooDialog developers
   change while they debug.  Here each prints what upstream's r13953 prints, where that means
   something off Windows, and answers what upstream answers. */
::method lv_zTest unguarded
  say "zTest() no test at this time"
  return .true
::method dlgutil_test_cls unguarded
  say "_WIN64 is NOT defined"
  say "No test at this time."
  return 0
::method psdlg_test unguarded
  say "No test set up at this time"
  return 0
::method mouse_test unguarded       -- upstream adds CS_DBLCLKS to the window's class: the page always sends double clicks
  return .true
::method menu_test unguarded
  return 0
::method bc_test unguarded          -- prints stem.3.text, read two ways
  use arg self_, msg, a
  stm = a[1]
  if \stm~hasIndex(3) then do
    say "stm.3 is null"
    if \stm~hasIndex("3.TEXT") then say "Get stm ->3.text didn't work"
    else say "Get stm ->3.text text="stm["3.TEXT"]
  end
  else do
    s = stm[3]
    found = .false
    if s~isA(.Stem) then found = s~hasIndex("TEXT")
    if found then say "Get stm.3.text text="s["TEXT"]
    else say "Get stm.3 ->text didn't work"
  end
  return 0
::method bc_test_cls unguarded
  return 0
::method userdlg_test unguarded
  say "No test at this time"
  return 0
::method bff_test unguarded         -- upstream's hook asks the Windows shell for the Printers folder: no answer here
  return
::method pbdlg_test unguarded
  say "BCN_DROPDOWN == 0xfffffb20, -1248"
  return
::method tv_test unguarded
  say "No current test."
  return .true
::method routineTest_rtn unguarded  -- the caller's package name (the generated routine passes it)
  use arg , , a
  name = a[1]
  say "Package name="name
  return name

/*---- CategoryDialog (deprecated upstream): pages that are dialogs of one Rexx object -------------
   Upstream makes each page a child window of the dialog, from a template of its own, and the
   page's messages go to the same Rexx object.  Here each page is an OodDlg of its own (its own
   key, template and controls) whose rexxSelf is the category dialog.  The page shares the
   dialog's WM_COMMAND and WM_NOTIFY tables, so an event of a page's control runs the method
   connected on the dialog.  While a page is being defined (from createCategoryDialog until
   startChildDialog) the dialog's oodPeer is the page's, so the createXxx and connectXxx calls of
   the page's method go to the page; startChildDialog sets it back. */
::method catdlg_createCategoryDialog unguarded  -- (x, y, cx, cy, fontName, fontSize, expected)
  use arg self_, msg, a
  d = self_~oodPeer
  if d~catMain \== .nil then d = d~catMain           -- the last page was not started
  if \d~live then return .false
  catalog = self_~catalog
  page = catalog["category"]
  if d~catPages == .nil then d~catPages = .array~new
  p = .OodDlg~new(self~newKey, self_, d~library, d~resourceID)
  p~catMain = d
  p~cmdTable = d~cmdTable
  p~notifyTable = d~notifyTable
  p~fontName = d~fontName
  p~fontSize = d~fontSize
  if a~hasIndex(5) then if a[5] \== "" then p~fontName = a[5]
  if a~hasIndex(6) then if a[6]~datatype("W") then if a[6] > 0 then p~fontSize = a[6]
  spec = .StringTable~new
  spec["key"] = p~key
  spec["x"] = a[1]; spec["y"] = a[2]; spec["cx"] = a[3]; spec["cy"] = a[4]
  spec["title"] = ""
  spec["opts"] = ""
  p~spec = spec
  p~sizeX = a[3]
  p~sizeY = a[4]
  p~templateActive = .true
  p~embed = .array~of(d~key, (a[1] * d~factorX)~format(, 0), (a[2] * d~factorY)~format(, 0))
  d~catPages[page] = p
  catalog["base"][page] = p~hwnd
  self_~oodPeer = p
  return .true

::method catStartPage unguarded     -- startChildDialog for a page: made hidden, shown by showWindow
  use arg self_
  p = self_~oodPeer
  d = p~catMain
  ok = self~dyndlg_startParentDialog(self_, "", .array~new)
  self_~oodPeer = d
  if \ok then return 0
  return p~hwnd

::method catPage unguarded          -- the OodDlg of a page: the page asked for, or the current one
  use arg self_, a, at
  d = self_~oodPeer
  if \d~live then raise syntax 98.900 array("The underlying Windows dialog of" self_~objectName "does not exist")
  if a~hasIndex(at) then page = a[at]
  else page = self_~catalog["category"]
  if \page~datatype("W") | page < 1 then raise syntax 93.900 array("Argument" at", the category page number, must be a positive whole number; found" page)
  if d~catPages == .nil then p = .nil
  else p = d~catPages[page]
  if p == .nil then raise syntax 93.900 array("Argument" at", the category page number, is not a page of this dialog; found" page)
  return p

::method catdlg_getControlDataPage unguarded    -- getXxxDataPage(id, page)
  use arg self_, msg, a
  p = self~catPage(self_, a, 2)
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  kind = self~dataKind(msg~substr(4))
  if kind == "" then kind = self~kindOf(p, id)
  return self~getData(p, id, kind)
::method catdlg_setControlDataPage unguarded    -- setXxxDataPage(id, data, page)
  use arg self_, msg, a
  p = self~catPage(self_, a, 3)
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  kind = self~dataKind(msg~substr(4))
  if kind == "" then kind = self~kindOf(p, id)
  return self~setData(p, id, kind, a[2])
::method catdlg_sendMessageToCategoryControl unguarded  -- (id, msg, wParam, lParam, page)
  use arg self_, msg, a
  p = self~catPage(self_, a, 5)
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  if self~ctlOp(p, id, "exists") \== 1 then return -1
  return self~winMsg(p, id, a[2], a[3], a[4])

::method catOwnerOf unguarded       -- the peer a control of a category dialog is in: its page, else the dialog
  use arg self_, d, id, a
  if d~catPages == .nil then return d
  if a~hasIndex(2) then if a[2]~datatype("W") then if a[2] == 0 | a[2] > 9000 then return d
  if a~hasIndex(2) then page = a[2]
  else page = self_~catalog["category"]
  if \page~datatype("W") then return d
  p = d~catPages[page]
  if p == .nil then return d
  if self~ctlOp(p, id, "exists") == 1 then return p
  return d

/* Windows destroys an owned window with its owner.  The owned dialog's own
   thread is waiting in waitForDialog: mark it finished and it runs its own stopIt. */
::method finishOwned unguarded
  expose dialogs
  use arg owner
  do owned over dialogs~allItems
    if owned~ownerDialog \== owner then iterate
    if \owned~live then iterate
    if owned~embed \== .nil then iterate
    owned~rexxSelf~finished = .true
  end

::method finishChildren unguarded  -- the dialogs shown inside a dialog end with it, each destroyed by name first
  expose dialogs                     -- (v0.40.0: a renderer must not be left to find them; Qt6 crashed on the next dialog)
  use arg d
  do child over dialogs~allItems
    if child~embed == .nil then iterate
    if child~embed[1] \== d~key then iterate
    if child~live then self~web~destroy(child~key)
    child~live = .false
    self~deregister(child)
    child~rexxSelf~finished = .true
  end

/* setWindowPos(hwndBehind, rect | point, size | x, y, cx, cy, opts): pixels in the parent's client area. */
::method wb_setWindowPos unguarded
  use arg self_, msg, a
  if self_~oodPeer~isA(.OodCtl) then if self_~oodPeer~kind == "TOOLTIP" then do    -- a tip is placed in screen pixels
    if a[2]~isA(.String) then self~ctlOp(self_~oodPeer~dlg, self_~oodPeer~id, "tip.pos", a[2], a[3])
    else self~ctlOp(self_~oodPeer~dlg, self_~oodPeer~id, "tip.pos", a[2]~x, a[2]~y)
    return .true
  end
  opts = ""
  nums = .array~new
  do i = 2 to a~size
    if \a~hasIndex(i) then iterate
    v = a[i]
    select
      when v~isA(.String) then do
        if v~datatype("N") then nums~append(v)
        else opts = v~upper
      end
      when v~hasMethod("WIDTH") then do
        nums~append(v~width)
        nums~append(v~height)
      end
      when v~hasMethod("RIGHT") then do
        nums~append(v~left); nums~append(v~top)
        nums~append(v~right); nums~append(v~bottom)      -- (a point / size rectangle: right and bottom are the width and height)
      end
      otherwise do
        nums~append(v~x)
        nums~append(v~y)
      end
    end
  end
  if nums~items >= 2 then if opts~pos("NOMOVE") == 0 then self~op(self_, "move", nums[1], nums[2])
  if nums~items >= 4 then if opts~pos("NOSIZE") == 0 then self~op(self_, "size", nums[3], nums[4])
  if opts~pos("SHOWWINDOW") > 0 then self~op(self_, "show")
  if opts~pos("HIDEWINDOW") > 0 then self~op(self_, "hide")
  return .true
::method wb_moveSizeWindow unguarded
  forward message "wb_setWindowPos"

/*---- property sheets -------------------------------------------------------------------------*/
/* A property sheet is drawn by this layer as an ordinary dialog: a tab control (ID 12320),
 * the pages as dialogs embedded in it, and OK / Cancel / Apply (12321) / Help buttons.
 * A page's dialog is made the first time the page is shown, as Windows does. */
::method pageInit unguarded        -- from the pages' init methods (patches.txt)
  use arg page, kind, pageOpts, connectOpts, expected
  info = .directory~new
  info~kind = kind
  info~opts = pageOpts~upper
  info~connectOpts = connectOpts
  info~expected = expected
  info~title = ""
  info~cx = 0
  info~cy = 0
  info~sheet = .nil
  info~number = -1
  info~activated = .false
  page~oodPeer~pageInfo = info
  return 0
::method pageInfoOf unguarded
  use arg page
  return page~oodPeer~pageInfo
::method psp_init_propertySheetPage unguarded
  return .true
::method psp_getcx unguarded       -- cx, cy
  use arg self_, msg
  if msg == "CX" then return self~pageInfoOf(self_)~cx
  return self~pageInfoOf(self_)~cy
::method psp_setcx unguarded
  use arg self_, msg, a
  if msg == "CX=" then self~pageInfoOf(self_)~cx = a[1]
  else self~pageInfoOf(self_)~cy = a[1]
  return
::method psp_setSize unguarded
  use arg self_, msg, a
  info = self~pageInfoOf(self_)
  first = a[1]
  if first~isA(.String) then do
    info~cx = first
    info~cy = a[2]
  end
  else do
    info~cx = first~width
    info~cy = first~height
  end
  return 0
::method psp_getPageTitle unguarded
  use arg self_, msg
  if msg == "PAGETITLE" then return self~pageInfoOf(self_)~title
  return ""
::method psp_setPageTitle unguarded
  use arg self_, msg, a
  if msg == "PAGETITLE=" then self~pageInfoOf(self_)~title = a[1]
  return
::method psp_pageID_atr unguarded
  use arg self_
  return self_~oodPeer~hwnd
::method psp_pageNumber_atr unguarded
  use arg self_
  return self~pageInfoOf(self_)~number + 1
::method psp_propSheet_atr unguarded
  use arg self_
  return self~pageInfoOf(self_)~sheet
::method psp_wasActivated_atr unguarded
  use arg self_
  return self~pageInfoOf(self_)~activated
::method psp_getWantNotification unguarded
  return .false
::method psp_setWantNotification unguarded
  return
::method psp_setResources_atr unguarded
  return
::method psp_setTabIcon_atr unguarded
  return

::method psp_initTemplate unguarded            -- the page's controls: from its .rc file, or from defineDialog
  use arg self_
  d = self_~oodPeer
  info = d~pageInfo
  if info~kind == "RC" then do
    if self_~loadFrame(info~expected) \== 0 then return 1
    return self_~loadItems(info~connectOpts)
  end
  if info~kind == "RES" then do
    if \self~resTemplate(self_, self_~library, self_~resourceID) then return 1
    info~cx = d~sizeX
    info~cy = d~sizeY
    if info~title == "" then info~title = d~spec["title"]
    return 0
  end
  self~pageTemplate(self_, info~cx, info~cy)
  self_~defineDialog
  return 0
::method pageTemplate unguarded
  use arg page, cx, cy
  d = page~oodPeer
  spec = .StringTable~new
  spec["key"] = d~key
  spec["x"] = 0; spec["y"] = 0; spec["cx"] = cx; spec["cy"] = cy
  spec["title"] = d~pageInfo~title
  spec["opts"] = ""
  d~spec = spec
  d~sizeX = cx
  d~sizeY = cy
  d~templateActive = .true
  return 0
::method rcpspdlg_startTemplate unguarded      -- (cx, cy, title, fontName, fontSize, expected), from loadFrame
  use arg self_, msg, a
  d = self_~oodPeer
  info = d~pageInfo
  info~cx = a[1]
  info~cy = a[2]
  if info~title == "" then info~title = a[3]
  if a[4] \== "" then d~fontName = a[4]
  if a[5]~datatype("W") then if a[5] > 0 then d~fontSize = a[5]
  return self~pageTemplate(self_, a[1], a[2])

::method sheetInit unguarded       -- from PropertySheetDialog~init (patches.txt)
  use arg sheet, pages, opts
  info = .directory~new
  info~pages = pages
  info~opts = opts~upper
  info~outcome = "NOTFINISHED"
  info~current = 0
  sheet~oodPeer~sheet = info
  do i = 1 to pages~items
    pageInfo = self~pageInfoOf(pages[i])
    pageInfo~sheet = sheet
    pageInfo~number = i - 1
  end
  return 0

::method psdlg_execute unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  info = d~sheet
  pages = info~pages
  width = 100
  height = 60
  do page over pages                 -- every page's template, to know the sheet's size
    page~initTemplate
    pageInfo = self~pageInfoOf(page)
    width = max(width, pageInfo~cx)
    height = max(height, pageInfo~cy)
  end
  first = pages[1]~oodPeer
  d~fontName = first~fontName
  d~fontSize = first~fontSize
  spec = .StringTable~new
  spec["key"] = d~key
  spec["x"] = 0; spec["y"] = 0; spec["cx"] = width + 14; spec["cy"] = height + 48
  spec["title"] = self_~caption
  spec["opts"] = "CENTER"
  if info["MODELESS"] == .true then spec["modeless"] = 1     -- shown by popup or popupAsChild
  d~spec = spec
  d~sizeX = width + 14
  d~sizeY = height + 48
  d~templateActive = .true
  self~addItem(self_, "TAB", 12320, 4, 4, width + 6, height + 20, "", "")
  -- A wizard has no tabs: Back, Next and Finish walk through the pages
  -- (ID_WIZBACK 12323, ID_WIZNEXT 12324, ID_WIZFINISH 12325 of prsht.h).
  info~wizard = self~isWizard(info~opts)
  if info~wizard then buttons = .array~of(.array~of(12323, "< &Back", "DISABLED"), .array~of(12324, "&Next >", "DEFAULT"), .array~of(12325, "Finish", ""), .array~of(2, "Cancel", ""))
  else buttons = .array~of(.array~of(1, "OK", "DEFAULT"), .array~of(2, "Cancel", ""))
  if \info~wizard then if info~opts~wordPos("NOAPPLYNOW") == 0 then buttons~append(.array~of(12321, "&Apply", "DISABLED"))
  if info~opts~wordPos("HASHELP") > 0 then buttons~append(.array~of(9, "Help", ""))
  x = width + 10 - buttons~items * 54
  do b over buttons
    self~addItem(self_, "BUTTON", b[1], x, height + 29, 50, 14, b[3], b[2])
    x = x + 54
  end
  d~notifyTable~append(.array~of(12320, "SELCHANGE", "@SHEETTAB", "SELCHANGE"))
  d~cmdTable~append(.array~of(12320, "SELCHANGE", ""))
  if \self~dyndlg_startParentDialog(self_, msg, .array~new) then return -1
  if info~wizard then self~ctlOp(d, 12325, "hide")
  else do page over pages
    self~ctlOp(d, 12320, "tab.ins", -1, self~pageInfoOf(page)~title)
  end
  start = self_~startPage
  if \start~datatype("W") then start = 1
  if start < 1 | start > pages~items then start = 1
  self~sheetActivate(self_, start, .false)
  self_~initDialog
  self~web~show(d~key, "NORMAL")
  self~pumpUntilFinished(self_)
  do page over pages
    pd = page~oodPeer
    if pd~pageInfo~activated then do
      if pd~live then do
        self~web~destroy(pd~key)
        pd~live = .false
        self~deregister(pd)
      end
    end
  end
  self_~stopIt
  if info~outcome == "CLOSEDOK" then do
    if info~restart \== .nil then if info~restart > 0 then return info~restart   -- PSM_RESTARTWINDOWS, PSM_REBOOTSYSTEM
    return 1
  end
  return 2

/* Show page number index; make its dialog the first time. */
::method sheetActivate unguarded
  use arg sheet, index, leaveCurrent
  d = sheet~oodPeer
  info = d~sheet
  pages = info~pages
  if index < 1 | index > pages~items then return .false
  if info~current == index then return .true
  if leaveCurrent then if info~current > 0 then do
    if pages[info~current]~killActive(sheet) \== .true then do
      self~winMsg(d, 12320, 4876, info~current - 1)      -- the tab goes back to the page that refused
      return .false
    end
  end
  page = pages[index]
  pd = page~oodPeer
  pageInfo = pd~pageInfo
  if \pageInfo~activated then do
    parse value self~ctlOp(d, 12320, "tab.rect") with left top .
    pd~embed = .array~of(d~key, left + 4, top + 4)
    if \self~dyndlg_startParentDialog(page, "", .array~new) then return .false
    pageInfo~activated = .true
    page~pageCreate(sheet)
    page~execute
  end
  if info~current > 0 then self~web~show(pages[info~current]~oodPeer~key, "HIDE")
  info~current = index
  self~winMsg(d, 12320, 4876, index - 1)
  self~web~show(pd~key, "NORMAL")
  page~setActive(sheet)
  return .true

::method sheetTab unguarded        -- the user chose a tab
  use arg sheet
  d = sheet~oodPeer
  self~sheetActivate(sheet, self~winMsg(d, 12320, 4875) + 1, .true)

/* OK, Cancel, Apply, Help of a sheet.  .true: the command was the sheet's own. */
::method sheetButton unguarded
  use arg d, id
  info = d~sheet
  sheet = d~rexxSelf
  pages = info~pages
  select
    when id == 1 | id == 12321 then do
      isOk = (id == 1)
      if info~current > 0 then if pages[info~current]~killActive(sheet) \== .true then return .true
      do i = 1 to pages~items
        page = pages[i]
        if \self~pageInfoOf(page)~activated then iterate
        if page~apply(isOk, i, info~current, sheet) \== 0 then do
          self~sheetActivate(sheet, i, .false)
          return .true
        end
      end
      if \isOk then do
        self~ctlOp(d, 12321, "enable", 0)
        return .true
      end
      info~outcome = "CLOSEDOK"
      sheet~initCode = 1
      sheet~finished = .true
    end
    when id == 2 then do
      do page over pages
        if \self~pageInfoOf(page)~activated then iterate
        if page~queryCancel(sheet) \== .true then return .true
      end
      do page over pages
        if self~pageInfoOf(page)~activated then page~reset(.true, sheet)
      end
      info~outcome = "CLOSEDCANCEL"
      sheet~initCode = 2
      sheet~finished = .true
    end
    when id == 9 then do
      if info~current > 0 then pages[info~current]~help(sheet)
    end
    when id == 12323 | id == 12324 then do     -- Back, Next: 0 the neighbour page, -1 stay, else the page to show
      if info~current < 1 then return .true
      page = pages[info~current]
      if id == 12323 then answer = page~wizBack(sheet)
      else answer = page~wizNext(sheet)
      if answer == -1 then return .true
      target = info~current + 1
      if id == 12323 then target = info~current - 1
      if answer \== 0 then do
        wanted = self~sheetPageIndex(sheet, answer)
        if wanted > 0 then target = wanted
      end
      self~sheetActivate(sheet, target, .true)
    end
    when id == 12325 then do                   -- Finish: anything but 0 keeps the wizard open
      if info~current > 0 then do
        if pages[info~current]~killActive(sheet) \== .true then return .true
        if pages[info~current]~wizFinish(sheet) \== 0 then return .true
      end
      info~outcome = "CLOSEDOK"
      sheet~initCode = 1
      sheet~finished = .true
    end
    otherwise return .false
  end
  return .true

::method isWizard unguarded
  use arg opts
  do word over .array~of("WIZARD", "WIZARD97", "WIZARDLITE", "AEROWIZARD")
    if opts~caselessWordPos(word) > 0 then return .true
  end
  return .false
::method sheetPageIndex unguarded  -- a page object, a page number or a page id as a page number; 0 if it is none
  use arg sheet, which
  pages = sheet~oodPeer~sheet~pages
  do i = 1 to pages~items
    if pages[i] == which then return i
  end
  if which~isA(.string) then do
    if which~datatype("W") then if which >= 1 & which <= pages~items then return which
    do i = 1 to pages~items
      if pages[i]~pageID == which then return i
    end
  end
  return 0
/* setWizButtons(opts): BACK enables Back; NEXT shows Next; FINISH shows Finish in
   its place; DISABLEDFINISH shows Finish disabled. */
::method psdlg_setWizButtons unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~live then return 0
  if \d~sheet~wizard then return 0
  opts = self~opt(a, 1)~upper
  self~ctlOp(d, 12323, "enable", (opts~wordPos("BACK") > 0))
  finish = (opts~wordPos("FINISH") > 0 | opts~wordPos("DISABLEDFINISH") > 0)
  if finish then do
    self~ctlOp(d, 12324, "hide")
    self~ctlOp(d, 12325, "show")
    self~ctlOp(d, 12325, "enable", (opts~wordPos("DISABLEDFINISH") == 0))
  end
  else do
    self~ctlOp(d, 12325, "hide")
    self~ctlOp(d, 12324, "show")
    self~ctlOp(d, 12324, "enable", (opts~wordPos("NEXT") > 0))
  end
  return 0
::method psdlg_querySiblings unguarded   -- querySiblings(arg1, arg2): each page made so far is asked, until one answers other than 0
  use arg self_, msg, a
  do page over self_~oodPeer~sheet~pages
    if \self~pageInfoOf(page)~activated then iterate
    answer = page~queryFromSibling(a[1], a[2], self_)
    if answer \== 0 then return answer
  end
  return 0
::method psdlg_setNextText unguarded
  use arg self_, msg, a
  if self_~oodPeer~live then self~ctlOp(self_~oodPeer, 12324, "setText", a[1])
  return 0
::method psdlg_setFinishText unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~live then return 0
  self~ctlOp(d, 12325, "setText", a[1])
  self~ctlOp(d, 12324, "hide")
  self~ctlOp(d, 12325, "show")
  return 0
::method psdlg_getResult unguarded
  use arg self_
  return self_~oodPeer~sheet~outcome
::method psdlg_setCurSel unguarded -- setCurSel(index, hPage)
  use arg self_, msg, a
  if \self_~oodPeer~live then return .false
  if \a~hasIndex(1) then return .false
  return self~sheetActivate(self_, a[1], .true)
::method psdlg_getPage unguarded
  use arg self_, msg, a
  page = self_~oodPeer~sheet~pages[a[1]]
  if page == .nil then return .nil
  return page
::method psdlg_pageToIndex unguarded
  use arg self_, msg, a
  return self~pageInfoOf(a[1])~number + 1
::method psdlg_getTabControl unguarded
  use arg self_
  return self_~newTab(12320)
::method psdlg_changed unguarded
  use arg self_
  self~ctlOp(self_~oodPeer, 12321, "enable", 1)
  return 0
::method psdlg_unchanged unguarded
  use arg self_
  return 0
::method psdlg_setTitle unguarded
  use arg self_, msg, a
  self~ctlOp(self_~oodPeer, 0, "setText", a[1])
  return 0
::method psdlg_cancelToClose unguarded
  use arg self_
  self~ctlOp(self_~oodPeer, 1, "setText", "Close")
  self~ctlOp(self_~oodPeer, 2, "enable", 0)
  return 0
::method psdlg_getCurrentPageHwnd unguarded
  use arg self_
  info = self_~oodPeer~sheet
  if info~current == 0 then return 0
  return info~pages[info~current]~oodPeer~hwnd

/*---- EventNotification ---------------------------------------------------------*/
::method en_init_eventNotification unguarded
  return .true

::method addCommand unguarded      -- addCommandMessage() of the DLL
  use arg dlg, id, code, method
  d = dlg~oodPeer
  d~cmdTable~append(.array~of(id, code, method~upper))
  if d~live then self~web~sub(d~key, id, code)
  return .true

::method connectByKeyword unguarded
  use arg self_, a, words, prefix
  id = self~resolveId(self_, a[1])
  if id == -1 then return -1
  event = a[2]~strip~upper
  code = ""
  do i = 1 to words~words by 2
    if words~word(i) == event then do
      code = words~word(i + 1)
      leave
    end
  end
  if code == "" then return -1
  method = self~opt(a, 3)
  if method == "" then method = "on" || event
  if prefix == "BN" then if code == 0 then if id < 3 | id == 9 then return 0
  self~addCommand(self_, id, code, method)
  return 0

::method en_connectButtonEvent unguarded
  use arg self_, msg, a
  if a~hasIndex(2) then if a[2]~strip~upper == "HOTITEM" then return self~connectNotify(self_, a, "HOTITEM HOTITEM")   -- BCN_HOTITEMCHANGE, a WM_NOTIFY (v0.41.0)
  return self~connectByKeyword(self_, a, "CLICKED 0 PAINT 1 HILITE 2 UNHILITE 3 DISABLE 4 DBLCLK 5 GOTFOCUS 6 LOSTFOCUS 7", "BN")
::method en_connectEditEvent unguarded
  use arg self_, msg, a
  return self~connectByKeyword(self_, a, "GOTFOCUS 256 LOSTFOCUS 512 CHANGE 768 UPDATE 1024 ERRSPACE 1280 MAXTEXT 1281 HSCROLL 1537 VSCROLL 1538", "EN")
::method en_connectListBoxEvent unguarded
  use arg self_, msg, a
  if a~hasIndex(2) then if a[2]~strip~upper == "KEYDOWN" then return self~connectNotify(self_, a, "KEYDOWN VKEYTOITEM")   -- WM_VKEYTOITEM, list boxes made with KEYINPUT (v0.41.0)
  return self~connectByKeyword(self_, a, "SELCHANGE 1 DBLCLK 2 SELCANCEL 3 GOTFOCUS 4 LOSTFOCUS 5 ERRSPACE -2", "LBN")
::method en_connectComboBoxEvent unguarded
  use arg self_, msg, a
  return self~connectByKeyword(self_, a, "SELCHANGE 1 DBLCLK 2 GOTFOCUS 3 LOSTFOCUS 4 CHANGE 5 UPDATE 6 DROPDOWN 7 CLOSEUP 8 SELENDOK 9 SELENDCANCEL 10 ERRSPACE -1", "CBN")
::method en_connectStaticEvent unguarded
  use arg self_, msg, a
  return self~connectByKeyword(self_, a, "CLICK 0 DBLCLK 1 ENABLE 2 DISABLE 3", "STN")
::method en_connectCommandEvents unguarded
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id == -1 then return -1
  self~addCommand(self_, id, "*", a[2])
  return 0

::method dlgctrl_connectEvent unguarded      -- control~connectEvent(event, methodName): as the dialog's connectXxxEvent
  use arg self_, msg, a
  p = self_~oodPeer
  dlg = p~dlg~rexxSelf
  args = .array~of(p~id, a[1])
  if a~hasIndex(2) then args[3] = a[2]
  kind = p~dlg~kinds[p~id]
  select
    when kind == "BUTTON" | kind == "CHECK" | kind == "RADIO" then return self~en_connectButtonEvent(dlg, msg, args)
    when kind == "EDIT" then return self~en_connectEditEvent(dlg, msg, args)
    when kind == "LIST" then return self~en_connectListBoxEvent(dlg, msg, args)
    when kind == "COMBO" then return self~en_connectComboBoxEvent(dlg, msg, args)
    when kind == "STATIC" then return self~en_connectStaticEvent(dlg, msg, args)
    when kind == "LISTVIEW" then return self~en_connectListViewEvent(dlg, msg, args)
    when kind == "TREEVIEW" then return self~en_connectTreeViewEvent(dlg, msg, args)
    when kind == "TAB" then return self~en_connectTabEvent(dlg, msg, args)
    when kind == "UPDOWN" then return self~en_connectUpDownEvent(dlg, msg, args)
    when kind == "DATETIMEPICKER" then return self~en_connectDateTimePickerEvent(dlg, msg, args)
    when kind == "MONTHCALENDAR" then return self~en_connectMonthCalendarEvent(dlg, msg, args)
    otherwise do
      say "ooDialog/WASM: connectEvent" a[1] "for control" p~id "is connected but is not produced yet"
      return 0
    end
  end

/*---- WM_NOTIFY events: list-view, tree-view, tab ---------------------------------*/
::method sep unguarded             -- the separator of the values in one answer of the page
  return x2c("1F")

::method addNotify unguarded       -- a connection of a notification: (id, page event, method, keyword, willReply)
  use arg dlg, id, event, method, keyword, willReply = .false
  d = dlg~oodPeer
  d~notifyTable~append(.array~of(id, event, method~upper, keyword, willReply))
  d~cmdTable~append(.array~of(id, event, ""))      -- so the page is told when the dialog starts
  if d~live then self~web~sub(d~key, id, event)
  return 0

::method connectNotify unguarded
  use arg self_, a, map
  id = self~resolveId(self_, a[1])
  if id == -1 then return -1
  keyword = a[2]~strip~upper
  p = map~wordPos(keyword)
  if p == 0 then do                  -- the connection is accepted; the page never produces this event
    say "ooDialog/WASM: the event" keyword "of control" id "is connected but is not produced yet"
    return 0
  end
  method = self~opt(a, 3)
  if method == "" then method = "on" || keyword
  if keyword == "DEFAULTEDIT" then method = "@DEFEDIT"      -- (the label is edited and kept; nothing of the program's is called)
  willReply = .false
  if a~hasIndex(4) then willReply = (a[4] == .true)
  do event over map~word(p + 1)~makeArray("+")
    self~addNotify(self_, id, event, method, keyword, willReply)
  end
  if keyword == "GETINFOTIP" then self~ctlOpWhenLive(self_~oodPeer, 60000 + id, "tip.tree", id)   -- (the page asks the tip of the item under the pointer)
  return 0

::method en_connectListViewEvent unguarded
  use arg self_, msg, a
  map = "CLICK CLICK DBLCLK DBLCLK COLUMNCLICK COLUMNCLICK ACTIVATE ACTIVATE KEYDOWN KEYDOWN" -
        "SELECTCHANGED SEL CHANGED SEL FOCUSCHANGED FOC SELECTFOCUSCHANGED SEL+FOC CHECKBOXCHANGED CHECK" -
        "BEGINSCROLL BEGINSCROLL ENDSCROLL ENDSCROLL BEGINDRAG BEGINDRAG BEGINRDRAG BEGINRDRAG" -
        "BEGINEDIT BEGINEDIT ENDEDIT ENDEDIT DEFAULTEDIT BEGINEDIT+ENDEDIT GETINFOTIP GETINFOTIP" -
        "CHANGING CHANGING INSERTED INSERTED DELETE DELETE DELETEALL DELETEALL"     -- (v0.41.0)
  map = map "KEYDOWNEX KEYDOWNEX SELECTFOCUS SEL+FOC"
  return self~connectNotify(self_, a, map)
::method en_connectTreeViewEvent unguarded
  use arg self_, msg, a
  return self~connectNotify(self_, a, "SELCHANGED SELCHANGED EXPANDED EXPANDED EXPANDING EXPANDING GETINFOTIP GETINFOTIP" -
    "KEYDOWN KEYDOWN BEGINDRAG BEGINDRAG BEGINRDRAG BEGINRDRAG BEGINEDIT BEGINEDIT ENDEDIT ENDEDIT DEFAULTEDIT BEGINEDIT+ENDEDIT" -
    "SELCHANGING SELCHANGING DELETE DELETE KEYDOWNEX KEYDOWNEX")     -- (v0.41.0)
::method en_connectTabEvent unguarded
  use arg self_, msg, a
  return self~connectNotify(self_, a, "SELCHANGE SELCHANGE SELCHANGING SELCHANGING KEYDOWN KEYDOWN")

::method keyExArgs unguarded       -- KEYDOWNEX: upstream's getKeyEventRexxArgs, and the id seventh
  use arg parts, ctl, id
  parse value parts[2] with shift control alt .
  return .array~of(parts[1], (shift == 1), (control == 1), (alt == 1), parts[3], ctl, id)

::method notify unguarded          -- the arguments are those the DLL builds for each event
  use arg key, id, event, extra
  d = self~dialogOf(key)
  if d == .nil then return
  dlg = d~rexxSelf
  parts = extra~makeArray(self~sep)
  kind = d~kinds[id]
  hwnd = "0x"d2x(key * 65536 + id)~right(16, "0")
  if kind == "TREEVIEW" then do      -- events of a vetoed selection change, hidden (SELCHANGING with willReply)
    hide = d~store["TVHIDE" id]
    if hide \== .nil then if parts~items >= 2 then do
      at = hide~index(parts[1] parts[2] event)
      if at \== .nil then do
        hide~delete(at)
        if hide~items == 0 then d~store~remove("TVHIDE" id)
        return
      end
    end
  end
  if event == "TBCUSTOMIZE" then do       -- a double click on a CCS_ADJUSTABLE tool bar: its Customize Toolbar dialog
    self~tb_customize(dlg~newToolBar(id))
    return
  end
  do entry over d~notifyTable
    if entry[1] \== id then iterate
    if entry[2] \== event then iterate
    if entry[3] == "@SHEETTAB" then do
      self~sheetTab(dlg)
      iterate
    end
    if entry[3] == "@MANAGEDTAB" then do
      self~mtEvent(dlg, id, event)
      iterate
    end
    if event~left(3) == "NM_" & \(kind == "DATETIMEPICKER" & "SETFOCUS KILLFOCUS"~wordPos(entry[4]) > 0) then do   -- connectNotifyEvent: (id, the control's handle)
      self~invoke(dlg, entry[3], .array~of(id, hwnd))
      iterate
    end
    if kind == "UPDOWN" then do          -- the answer may be an .UpDown~deltaPosReply
      reply = self~invokeResult(dlg, entry[3], .array~of(parts[1], parts[2], id, hwnd, dlg~newUpDown(id)))
      if reply \== .nil then if reply~isA(.Directory) then if reply["DELTAPOSREPLY"] == .true then if reply["CHANGE"] then do
        new = parts[1]
        if \reply["CANCEL"] then new = parts[1] + reply["NEWDELTA"]
        self~winMsg(d, id, 1137, 0, new)       -- UDM_SETPOS32
      end
      iterate
    end
    select
      when kind == "LISTVIEW" then do
        ctl = dlg~newListView(id)
        select
          when event == "CLICK" | event == "DBLCLK" then args = .array~of(id, parts[1], parts[2], parts[3], (event == "CLICK"), ctl)
          when event == "COLUMNCLICK" | event == "ACTIVATE" | event == "KEYDOWN" then args = .array~of(id, extra, ctl)
          when event == "BEGINSCROLL" | event == "ENDSCROLL" then args = .array~of(id, parts[1], parts[2], ctl, (event == "BEGINSCROLL"))
          when event == "BEGINDRAG" | event == "BEGINRDRAG" then args = .array~of(id, parts[1], parts[2], (event == "BEGINDRAG"), ctl)
          when event == "GETINFOTIP" then do       -- (id, item, text, maxLen, listView): the answer is the tip's text
            text = self~invokeResult(dlg, entry[3], .array~of(id, parts[1], "", 1023, ctl))
            if text == .nil then text = ""
            if \text~isA(.String) then text = text~string
            self~ctlOp(d, 60000 + id, "tip.show", text~left(min(text~length, 1023)))
            iterate
          end
          when event == "BEGINEDIT" then do        -- (id, item, editControl, listView); with willReply, .false stops the edit
            if entry[3] == "@DEFEDIT" then iterate
            args = .array~of(id, parts[1], .nil, ctl)
            if entry[5] == .true then do
              if self~invokeResult(dlg, entry[3], args) \== .true then self~ctlOp(d, id, "editCancel")
              iterate
            end
          end
          when event == "ENDEDIT" then do          -- (id, item, text or .nil, listView); the text is kept on .true (willReply) or with DEFAULTEDIT
            ok = (parts[2] == 1)
            text = .nil
            if ok then text = self~opt(parts, 3)
            keep = .false
            if entry[3] == "@DEFEDIT" then keep = ok
            else if entry[5] == .true then keep = ok & (self~invokeResult(dlg, entry[3], .array~of(id, parts[1], text, ctl)) == .true)
            else self~invoke(dlg, entry[3], .array~of(id, parts[1], text, ctl))
            if keep then self~ctlOp(d, id, "lv.setCell", parts[1], 0, text)
            iterate
          end
          when event == "KEYDOWNEX" then args = self~keyExArgs(parts, ctl, id)   -- (vKey, shift, control, alt, info, listView, id)
          when "CHANGING INSERTED DELETE DELETEALL"~wordPos(event) > 0 then do    -- no tag upstream: (id, hwnd, notify code, listView)
            codes = "CHANGING 4294967196 INSERTED 4294967194 DELETE 4294967193 DELETEALL 4294967192"
            args = .array~of(id, hwnd, codes~word(codes~wordPos(event) + 1), ctl)
          end
          otherwise args = .array~of(id, parts[1], parts[2], ctl)
        end
      end
      when kind == "TREEVIEW" then do
        ctl = dlg~newTreeView(id)
        if event == "SELCHANGED" | event == "SELCHANGING" then do   -- (id, old, oldData, new, newData, action, treeView, code)
          old = self~tvHandle(parts[1])
          new = self~tvHandle(parts[2])
          code = 4294966894                   -- TVN_SELCHANGED (v0.41.0: the code, as upstream; it was the event's name)
          if event == "SELCHANGING" then code = 4294966895
          args = .array~of(id, old, self~itemData(d, id, parts[1]), new, self~itemData(d, id, parts[2]), parts[3], ctl, code)
          if event == "SELCHANGING" & entry[5] == .true then do      -- willReply: .false keeps the old selection
            if self~invokeResult(dlg, entry[3], args) \== .true & parts[1] \== 0 then do
              -- The page has already moved: its SELCHANGED for this change, and both events of the
              -- move back, are not the program's (Windows sends none of them).
              d~store["TVHIDE" id] = .array~of(parts[1] parts[2] "SELCHANGED", parts[2] parts[1] "SELCHANGING", parts[2] parts[1] "SELCHANGED")
              self~ctlOp(d, id, "tv.select", parts[1])
            end
            iterate
          end
        end
        else if event == "DELETE" then do       -- (id, item, treeView, userData); without willReply upstream's old form, the item for its pointer
          if entry[5] == .true then args = .array~of(id, self~tvHandle(extra), ctl, self~itemData(d, id, extra))
          else args = .array~of(id, self~tvHandle(extra), ctl)
        end
        else if event == "KEYDOWNEX" then args = self~keyExArgs(parts, ctl, id)     -- (vKey, shift, control, alt, info, treeView, id)
        else if event == "GETINFOTIP" then do    -- (id, item, text, maxLen, userData): the answer is the tip's text
          text = self~invokeResult(dlg, entry[3], .array~of(id, self~tvHandle(parts[1]), "", 1023, self~itemData(d, id, parts[1])))
          if text == .nil then text = ""
          if \text~isA(.String) then text = text~string
          self~ctlOp(d, 60000 + id, "tip.show", text~left(min(text~length, 1023)))
          iterate
        end
        else if event == "KEYDOWN" then args = .array~of(id, extra, ctl)         -- (id, virtual key, treeView)
        else if event == "BEGINDRAG" | event == "BEGINRDRAG" then do
          if entry[5] == .true & entry[3] \== "DEFTREEDRAGHANDLER" then do     -- (id, item, point, treeView, userData)
            parse value parts[2] with x y
            args = .array~of(id, self~tvHandle(parts[1]), self~classOf("Point")~new(x, y), ctl, self~itemData(d, id, parts[1]))
          end
          else args = .array~of(id, self~tvHandle(parts[1]), parts[2], ctl)     -- (id, item, "x y", treeView)
        end
        else if event == "BEGINEDIT" then do
          if entry[3] == "@DEFEDIT" then iterate
          if entry[5] == .true then do       -- (id, item, editControl, treeView, userData): .false stops the edit
            r = self~invokeResult(dlg, entry[3], .array~of(id, self~tvHandle(parts[1]), .nil, ctl, self~itemData(d, id, parts[1])))
            if r \== .true then self~ctlOp(d, id, "editCancel")
            iterate
          end
          args = .array~of(id, self~tvHandle(parts[1]), ctl)                    -- (id, item, treeView)
        end
        else if event == "ENDEDIT" then do   -- without willReply the text is kept, as Windows' ooDialog does
          ok = (parts[2] == 1)
          text = .nil
          if ok then text = self~opt(parts, 3)
          keep = ok
          if entry[5] == .true then do
            r = self~invokeResult(dlg, entry[3], .array~of(id, self~tvHandle(parts[1]), text, ctl, self~itemData(d, id, parts[1])))
            keep = ok & (r == .true)
          end
          else if entry[3] \== "@DEFEDIT" then do
            if ok then self~invoke(dlg, entry[3], .array~of(id, self~tvHandle(parts[1]), text))
            else self~invoke(dlg, entry[3], .array~of(id, self~tvHandle(parts[1])))
          end
          if keep then self~ctlOp(d, id, "tv.modify", parts[1], "T" || self~sep || text || self~sep)
          iterate
        end
        else args = .array~of(id, self~tvHandle(parts[1]), parts[2], "", ctl, event)
      end
      when kind == "TAB" then do
        if event == "KEYDOWN" then args = .array~of(id, extra, dlg~newTab(id))    -- TCN_KEYDOWN: (id, virtual key, tab)
        else args = .array~of(id, hwnd, dlg~newTab(id))
      end
      when kind == "UPDOWN" then args = .array~of(parts[1], parts[2], id, hwnd, dlg~newUpDown(id))
      when event == "HOTITEM" then do                 -- BCN_HOTITEMCHANGE: (id, entering, button)
        select
          when kind == "CHECK" then button = dlg~newCheckBox(id)
          when kind == "RADIO" then button = dlg~newRadioButton(id)
          otherwise button = dlg~newPushButton(id)
        end
        args = .array~of(id, (extra == 1), button)
      end
      when kind == "TOOLBAR" then do              -- processTBN's arguments
        tb = dlg~newToolBar(id)
        if event == "RELEASED" then args = .array~of(id, tb)                 -- genericReleasedCapture: (id, toolBar)
        else do                                    -- genericNmClick: (id, code, command id or 0, point, toolBar); the answer is taken
          codes = "TBCLICK 4294967294 TBRCLICK 4294967291 TBRDBLCLK 4294967290"
          item = parts[1]
          if item < 0 then item = 0
          parse value parts[2] with x y
          self~invokeResult(dlg, entry[3], .array~of(id, codes~word(codes~wordPos(event) + 1), item, self~classOf("Point")~new(x, y), tb))
          iterate
        end
      end
      when kind == "REBAR" then do
        rb = dlg~newReBar(id)
        if event == "RELEASED" then args = .array~of(id, rb)
        else do                                    -- rbnNcHitTest: (id, band index + 1, point, hit word, reBar); the answer is a hit word
          parse value parts[2] with x y           -- (here it changes nothing: the page has no frame to hit)
          self~invokeResult(dlg, entry[3], .array~of(id, parts[1], self~classOf("Point")~new(x, y), "NOWHERE", rb))
          iterate
        end
      end
      when kind == "MONTHCALENDAR" & event == "VIEWCHANGE" then args = .array~of(parts[1], parts[2], id, hwnd)   -- MCN_VIEWCHANGE: (new, old, id, hwnd)
      when event == "VKEYTOITEM" then args = .array~of(parts[2] * 65536 + parts[1], hwnd)   -- WM_VKEYTOITEM: (wParam, lParam), as upstream
      when event == "RELEASED" then args = .array~of(id, hwnd)                              -- NM_RELEASEDCAPTURE: (id, hwnd)
      when event == "SIMPLEMODECHANGE" then args = .array~of(id, 4294966416, dlg~newStatusBar(id))   -- (id, SBN_SIMPLEMODECHANGE, statusBar)
      when event~left(2) == "SB" & kind == "STATUSBAR" then do    -- NM_CLICK ...: (id, code, part, point, statusBar); .true answered: handled
        codes = "SBCLICK 4294967294 SBDBLCLK 4294967293 SBRCLICK 4294967291 SBRDBLCLK 4294967290"
        parse value parts[2] with x y
        args = .array~of(id, codes~word(codes~wordPos(event) + 1), parts[1], self~classOf("Point")~new(x, y), dlg~newStatusBar(id))
        self~invokeResult(dlg, entry[3], args)
        iterate
      end
      when kind == "TRACKBAR" then do              -- wParam: the code and the position; lParam: the track bar
        codes = "UP 0 DOWN 1 PAGEUP 2 PAGEDOWN 3 POSITION 4 DRAG 5 TOP 6 BOTTOM 7 ENDTRACK 8"
        if entry[4] \== parts[2] then iterate
        args = .array~of(parts[1] * 65536 + codes~word(codes~wordPos(parts[2]) + 1), hwnd)
      end
      when kind == "DATETIMEPICKER" then do     -- the arguments upstream's DLL gives (processDTN in oodMessaging.cpp)
        dtp = dlg~newDateTimePicker(id)
        code = self~dtpCode(event)
        select
          when event == "DATETIMECHANGE" then do  -- (dateTime, valid, id, hwnd, code, dtp); not valid: now, .false
            valid = (self~opt(parts, 2) \== 0)
            if valid then dt = self~dateTimeOf(parts[1])
            else dt = .DateTime~new
            args = .array~of(dt, valid, id, hwnd, code, dtp)
          end
          when event == "FORMATQUERY" then do     -- (field, size, id, hwnd, code, dtp): the Size is set to the widest text of the field
            do field over extra~makeArray(" ")
              size = self~classOf("Size")~new(0, 0)
              self~invokeResult(dlg, entry[3], .array~of(field, size, id, hwnd, code, dtp))
              self~ctlOp(d, id, "dtp.cbSize", field, size~width)
            end
            iterate
          end
          when event == "FORMAT" then do          -- (field, dateTime, id, hwnd, code, dtp): the answer is the field's text
            dt = self~dateTimeOf(parts[1])
            do field over self~opt(parts, 2)~makeArray(" ")
              text = self~invokeResult(dlg, entry[3], .array~of(field, dt, id, hwnd, code, dtp))
              if text == .nil then text = ""
              text = text~string
              if text~length > 63 then raise syntax 93.900 array("The text of a date and time picker's callback field must be shorter than 64 characters; found" text~length)
              self~ctlOp(d, id, "dtp.cb", field, text)
            end
            iterate
          end
          when event == "WMKEYDOWN" then do       -- (field, dateTime, vKey, id, hwnd, code, dtp): the answer is the new DateTime
            dt = self~dateTimeOf(parts[2])
            answer = self~invokeResult(dlg, entry[3], .array~of(parts[1], dt, parts[3], id, hwnd, code, dtp))
            if answer \== .nil & answer \== dt then do
              if \answer~isA(.DateTime) then raise syntax 93.900 array("The handler" entry[3] "of the date and time picker's KEYDOWN must answer a DateTime")
              self~ctlOp(d, id, "dtp.setUser", answer~isoDate~left(19))
            end
            iterate
          end
          when event == "USERSTRING" then do      -- (dateTime, userString, id, hwnd, code, dtp): the answer is a DateTime, or .nil for no date (SHOWNONE)
            answer = self~invokeResult(dlg, entry[3], .array~of(self~dateTimeOf(parts[1]), self~opt(parts, 2), id, hwnd, code, dtp))
            if answer~isA(.DateTime) then self~ctlOp(d, id, "dtp.setUser", answer~isoDate~left(19))
            else if answer == .nil then self~ctlOp(d, id, "dtp.setUser", "NONE")
            iterate
          end
          otherwise args = .array~of(id, hwnd, code, dtp)   -- CLOSEUP, DROPDOWN, SETFOCUS, KILLFOCUS
        end
      end
      when kind == "MONTHCALENDAR" then do
        if event == "GETDAYSTATE" then do         -- (start, count, id, hwnd): the method answers a day state buffer
          buffer = self~invokeResult(dlg, entry[3], .array~of(self~dateTimeOf(parts[1]), parts[2], id, hwnd))
          if buffer \== .nil then if buffer~isA(.String) then self~ctlOp(d, id, "mc.dayStateFrom", parts[1], buffer)
          iterate
        end
        args = .array~of(self~dateTimeOf(parts[1]), self~dateTimeOf(parts[2]), id, hwnd)
      end
      otherwise args = .array~of(id, extra)
    end
    self~invoke(dlg, entry[3], args)
  end

/*---- UpDown --------------------------------------------------------------------------*/
::method en_connectUpDownEvent unguarded
  use arg self_, msg, a
  return self~connectNotify(self_, a, "DELTAPOS DELTAPOS")
::method ud_setRange unguarded
  use arg self_, msg, a
  low = 0
  high = 100
  if a~hasIndex(1) then do
    first = a[1]
    if first~isA(.String) then low = first
    else do
      low = first~min
      high = first~max
    end
  end
  if a~hasIndex(2) then high = a[2]
  self~wb_sendWinIntMsg(self_, "", .array~of(1135, low, high))
  return 0
::method ud_getRange unguarded
  use arg self_
  parse value self~op(self_, "ud.range") with low high
  d = .directory~new
  d~min = low
  d~max = high
  return d
::method ud_getPosition unguarded
  use arg self_
  return self~wb_sendWinIntMsg(self_, "", .array~of(1138, 0, 0))
::method ud_getBuddy unguarded
  use arg self_
  p = self_~oodPeer
  id = self~op(self_, "ud.buddy")
  if id == "" | id == 0 then return .nil
  return p~dlg~rexxSelf~newEdit(id)
::method ud_setBuddy unguarded
  use arg self_, msg, a
  old = self~ud_getBuddy(self_)
  self~op(self_, "ud.buddy", a[1]~id)
  return old
/* Acceleration: an array of directories, each with SECONDS and INCREMENT, as upstream's.
   Windows' own default is (0, 1), (2, 5), (5, 20).  The page steps by the first increment
   on a click and by the later ones while a button is held (since v0.36.0; before,
   getAcceleration answered an empty array and setAcceleration did nothing). */
::method ud_setAcceleration unguarded
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  rows = ""
  kept = .array~new
  do entry over a[1]
    if \entry~isA(.Directory) then raise syntax 93.900 array("Each item of the acceleration array must be a Directory with SECONDS and INCREMENT")
    seconds = entry["SECONDS"]
    increment = entry["INCREMENT"]
    if \seconds~datatype("W") | \increment~datatype("W") then raise syntax 93.900 array("SECONDS and INCREMENT of an acceleration item must be whole numbers")
    rows = rows || seconds increment";"
    d = .directory~new
    d["SECONDS"] = seconds
    d["INCREMENT"] = increment
    kept~append(d)
  end
  p = self_~oodPeer
  p~dlg~store[p~id "UDACCEL"] = kept
  self~op(self_, "ud.accel", rows)
  return .true

/*---- TrackBar, DateTimePicker ---------------------------------------------------------*/
::method trckbar_getRange unguarded
  use arg self_
  d = .directory~new
  d~min = self~wb_sendWinIntMsg(self_, "", .array~of(1025, 0, 0))
  d~max = self~wb_sendWinIntMsg(self_, "", .array~of(1026, 0, 0))
  return d
::method en_connectDateTimePickerEvent unguarded
  use arg self_, msg, a
  if a~hasIndex(2) then if a[2]~string~caselessEquals("KEYDOWN") & \a~hasIndex(3) then a[3] = "onWmKeyDown"   -- (upstream's default name)
  return self~connectNotify(self_, a, "DATETIMECHANGE DATETIMECHANGE CLOSEUP CLOSEUP DROPDOWN DROPDOWN FORMAT FORMAT" -
    "FORMATQUERY FORMATQUERY KILLFOCUS NM_KILLFOCUS SETFOCUS NM_SETFOCUS USERSTRING USERSTRING KEYDOWN WMKEYDOWN")
/* The notification codes a date-time picker's handler is given, as upstream's DLL (built
   without UNICODE) gives them: unsigned 32-bit numbers. */
::method dtpCode unguarded
  use arg event
  codes = "DATETIMECHANGE -759 CLOSEUP -753 DROPDOWN -754 FORMAT -756 FORMATQUERY -755 USERSTRING -758 WMKEYDOWN -757 NM_SETFOCUS -7 NM_KILLFOCUS -8"
  p = codes~wordPos(event)
  if p == 0 then return 0
  numeric digits 12
  return 4294967296 + codes~word(p + 1)
::method dateTimeOf unguarded      -- 2026-11-14T20:36:00 as a .DateTime
  use arg iso
  parse var iso year "-" month "-" day "T" hours ":" minutes ":" seconds
  return .DateTime~new(year, month, day, hours, minutes, seconds)
/*---- Month calendar --------------------------------------------------------------------
   One month is shown and one day is selected (no MULTI selection).  A DayState is a bit
   mask of the bold days of one month; a day state buffer is the masks as words. */
::method mc_date unguarded
  use arg self_
  return self~dateTimeOf(self~op(self_, "mc.get"))
::method mc_setDate unguarded
  use arg self_, date
  self~op(self_, "mc.set", date~isoDate~left(19))
  return 0
::method mc_getMinRect unguarded   -- getMinRect(rect): right and bottom are the size the calendar needs
  use arg self_, msg, a
  parse value self~op(self_, "mc.minRect") with width height .
  if width == "" then return .false
  a[1]~left = 0
  a[1]~top = 0
  a[1]~right = width
  a[1]~bottom = height
  return .true
::method mc_sizeRectToMin unguarded
  use arg self_, msg, a
  parse value self~op(self_, "mc.minRect") with width height .
  if width == "" then return .false
  a[1]~right = a[1]~left + width
  a[1]~bottom = a[1]~top + height
  return a[1]
::method mc_setRange unguarded     -- setRange(array of two DateTime; .nil for no limit)
  use arg self_, msg, a
  range = a[1]
  low = ""
  high = ""
  if range~hasIndex(1) then if range[1] \== .nil then low = range[1]~isoDate~left(19)
  if range~hasIndex(2) then if range[2] \== .nil then high = range[2]~isoDate~left(19)
  self~op(self_, "mc.range", low, high)
  return .true
::method mc_getRange unguarded     -- getRange(array): "none", "min", "max" or "both"
  use arg self_, msg, a
  parse value self~op(self_, "mc.getRange") with low (self~sep) high
  if low \== "" then a[1][1] = self~dateTimeOf(low)
  if high \== "" then a[1][2] = self~dateTimeOf(high)
  if low \== "" & high \== "" then return "both"
  if low \== "" then return "min"
  if high \== "" then return "max"
  return "none"
::method mc_getMonthRange unguarded    -- getMonthRange(array, span): the first and last day shown; answers the months
  use arg self_, msg, a
  span = "D"
  if self~opt(a, 2)~upper~abbrev("P") then span = "P"
  sep = self~sep
  parse value self~op(self_, "mc.months", span) with first (sep) last (sep) count
  if first == "" then return 0
  a[1][1] = self~dateTimeOf(first)
  a[1][2] = self~dateTimeOf(last)
  return count
::method mc_getSelectionRange unguarded
  use arg self_, msg, a
  day = self~dateTimeOf(self~op(self_, "mc.get"))
  a[1][1] = day
  a[1][2] = day
  return .true
::method mc_setSelectionRange unguarded
  use arg self_, msg, a
  self~op(self_, "mc.set", a[1][1]~isoDate~left(19))
  return .true
::method mc_getToday unguarded
  use arg self_
  return self~dateTimeOf(self~op(self_, "mc.today"))
::method mc_setToday unguarded
  use arg self_, msg, a
  if a~hasIndex(1) then self~op(self_, "mc.today", a[1]~isoDate~left(19))
  else self~op(self_, "mc.today", .DateTime~new~isoDate~left(19))
  return 0
::method mc_setDayState unguarded  -- setDayState(array of DayState): for the months from the first one shown
  use arg self_, msg, a
  masks = ""
  do state over a[1]
    masks = masks state~value
  end
  self~op(self_, "mc.dayState", masks~strip)
  return .true
::method mc_setDayStateQuick unguarded
  use arg self_, msg, a
  masks = ""
  do i = 1 to 3
    if a~hasIndex(i) then masks = masks a[i]~value
    else masks = masks 0
  end
  self~op(self_, "mc.dayState", masks~strip)
  return .true
::method mc_getFirstDayOfWeek unguarded    -- 0 Monday ... 6 Sunday
  use arg self_
  return self~op(self_, "mc.firstDay")
::method mc_setFirstDayOfWeek unguarded
  use arg self_, msg, a
  old = self~op(self_, "mc.firstDay")
  day = a[1]
  if \day~datatype("W") then do
    names = "MONDAY TUESDAY WEDNESDAY THURSDAY FRIDAY SATURDAY SUNDAY"
    day = names~wordPos(day~upper) - 1
    if day < 0 then return old
  end
  self~op(self_, "mc.firstDay", day)
  return old
::method mc_getCalendarCount unguarded
  return 1
::method mc_getCurrentView unguarded   -- (v0.42.0: the page has the four views)
  use arg self_
  view = self~op(self_, "mc.view")
  names = "month Monthly year Annual decade Decade century Century"
  at = names~wordPos(view)
  if at == 0 | at // 2 == 0 then return "Monthly"     -- (a renderer without the views)
  return names~word(at + 1)
::method mc_setCurrentView unguarded   -- setCurrentView(Monthly | Annual | Decade | Century); MCN_VIEWCHANGE follows
  use arg self_, msg, a
  names = "MONTHLY month ANNUAL year DECADE decade CENTURY century"
  at = names~wordPos(a[1]~strip~upper)
  if at == 0 | at // 2 == 0 then raise syntax 93.915 array(1, "Monthly, Annual, Decade, Century", a[1])
  return self~op(self_, "mc.view", names~word(at + 1)) == 1
::method mc_getCalendarBorder unguarded
  return 4
::method mc_setCalendarBorder unguarded
  return 0
::method mc_getCALID unguarded
  return "GREGORIAN"
::method mc_setCALID unguarded
  return 0
::method mc_getColor unguarded
  return -1
::method mc_setColor unguarded
  return -1
::method mc_getStyle unguarded
  return ""
::method mc_addRemoveStyle unguarded
  return ""
::method mc_replaceStyle unguarded
  return ""
::method mc_hitTestInfo unguarded  -- hitTestInfo(point | x, y): a directory: hit, and date for a day
  use arg self_, msg, a
  if a[1]~isA(.String) then do
    x = a[1]
    y = a[2]
  end
  else do
    x = a[1]~x
    y = a[1]~y
  end
  answer = self~op(self_, "mc.hit", x, y)
  info = .directory~new
  what = answer~word(1)
  select
    when what == "DATE" then do
      info~hit = "CalendarDate"
      info~date = self~dateTimeOf(answer~word(2))
    end
    when what == "PREV" then info~hit = "TitleButtonPrev"
    when what == "NEXT" then info~hit = "TitleButtonNext"
    when what == "TITLE" then info~hit = "TitleBackground"
    when what == "TODAY" then info~hit = "TodayLink"
    otherwise info~hit = "NoWhere"
  end
  return info
::method ds_init unguarded         -- .DayState~new(day, day ...): those days of the month are bold
  use arg self_, msg, a
  mask = 0
  do i = 1 to a~size               -- (an empty array has no last index)
    if \a~hasIndex(i) then iterate
    day = a[i]
    if \day~datatype("W") then raise syntax 93.905 array(i, day)
    if day < 1 | day > 31 then raise syntax 93.907 array(i, 1, 31, day)
    bit = 2 ** (day - 1)
    if mask // (bit * 2) < bit then mask = mask + bit
  end
  self_~oodPeer = mask
  return 0
::method ds_value unguarded
  use arg self_
  return self_~oodPeer
::method dss_makeDayStateBuffer unguarded  -- .DayStates~makeDayStateBuffer(array of DayState)
  use arg self_, msg, a
  masks = ""
  do state over a[1]
    masks = masks state~value
  end
  return masks~strip
::method dss_quickDayStateBuffer unguarded
  use arg self_, msg, a
  masks = ""
  do i = 1 to 3
    if a~hasIndex(i) then masks = masks a[i]~value
    else masks = masks 0
  end
  return masks~strip

::method dtp_getDateTime unguarded   -- .nil when the SHOWNONE box is clear
  use arg self_
  if self~op(self_, "dtp.valid") == 0 then return .nil
  return self~dateTimeOf(self~op(self_, "dtp.get"))
::method dtp_setDateTime unguarded   -- .nil clears the SHOWNONE box
  use arg self_, msg, a
  if a[1] == .nil then self~op(self_, "dtp.none")
  else self~op(self_, "dtp.set", a[1]~isoDate~left(19))
  return 0
::method dtp_setFormat unguarded     -- a Windows format string; "" for the style's own
  use arg self_, msg, a
  return self~op(self_, "dtp.format", self~opt(a, 1)) == 1

/*---- bitmaps and images --------------------------------------------------------------------*/
::method ctlOpWhenLive unguarded   -- an operation on a control: now, or when the dialog starts
  use arg d, id, name, a = "", b = "", c = ""
  if d~live then return self~web~op(d~key, id, name, a, b, c)
  d~deferred~append(.array~of(id, name, a, b, c))
  return 1

::method imageKey                  -- a bitmap file, or a handle of loadBitmap, known to the page; "" if not there
  expose bitmaps
  use arg source
  if \var("BITMAPS") then bitmaps = .directory~new
  if \source~isA(.String) then return ""
  if source == "" | source == 0 then return ""
  if bitmaps~hasIndex(source) then return bitmaps[source]      -- a handle
  file = self~path(source)
  if self~web~hasImage(file) == 1 then return file
  if \SysIsFile(file) then return ""
  stream = .stream~new(file)
  if stream~open("READ") \== "READY:" then return ""
  bytes = stream~charIn(1, stream~chars)
  stream~close
  kind = "bmp"
  ext = filespec("EXTENSION", file)~lower
  if "png gif jpg jpeg ico cur svg"~wordPos(ext) > 0 then kind = ext
  if kind == "jpg" then kind = "jpeg"
  if kind == "ico" | kind == "cur" then kind = "x-icon"
  if kind == "svg" then kind = "svg+xml"
  self~web~image(file, "data:image/"kind";base64,"bytes~encodeBase64)
  return file

::method winex_loadBitmap          -- loadBitmap(file): a handle, 0 if the file is not there
  expose bitmaps
  use arg self_, msg, a
  key = self~imageKey(a[1])
  if key == "" then return 0
  handle = "0x"d2x(8192 + bitmaps~items)~right(16, "0")
  bitmaps[handle] = key
  return handle
::method winex_removeBitmap unguarded
  return .true

::method bitmapButton unguarded    -- installBitmapButton / changeBitmapButton
  use arg self_, id, normal, focused, selected, disabled, style
  sep = self~sep
  other = self~imageKey(focused) || sep || self~imageKey(selected) || sep || self~imageKey(disabled)
  self_~oodPeer~store["BMP" id] = self~imageKey(normal)       -- (getBitmapSize, drawBitmap)
  self~ctlOpWhenLive(self_~oodPeer, id, "bitmap", self~imageKey(normal), other, style~upper)
  return 0
::method argOr unguarded
  use arg a, i
  if a~hasIndex(i) then return a[i]
  return ""
::method dlgext_installBitmapButton unguarded   -- (id, msgToRaise, normal, focused, selected, disabled, style)
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return 1
  method = self~opt(a, 2)
  if method \== "" then self~addCommand(self_, id, 0, method)
  return self~bitmapButton(self_, id, a[3], self~argOr(a, 4), self~argOr(a, 5), self~argOr(a, 6), self~opt(a, 7))
::method dlgext_changeBitmapButton unguarded    -- (id, normal, focused, selected, disabled, style)
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return 1
  return self~bitmapButton(self_, id, a[2], self~argOr(a, 3), self~argOr(a, 4), self~argOr(a, 5), self~opt(a, 6))

::method dyndlg_createStaticImage unguarded
  use arg self_, msg, a
  id = self~addItem(self_, "IMAGE", a[1], a[2], a[3], a[4], a[5], self~opt(a, 6), "")
  if id < -1 then return id
  return 0

/* .Image: an image file; the object's state is the file's key in the page. */
::method image_getImage_cls unguarded           -- .Image~getImage(file or system image, type, size, flags)
  use arg self_, msg, a
  key = self~systemImage(a[1], self~imageType(a, 2, 0))
  if key \== "" then return self_~new(key)
  return self_~new(self~imageKey(a[1]))
::method image_init unguarded
  use arg self_, msg, a
  self_~oodPeer = a[1]
  return 0
::method image_isNull unguarded
  use arg self_
  return self_~oodPeer == ""
::method image_handle unguarded
  use arg self_
  return self_~oodPeer
::method image_release unguarded
  return 0
::method image_systemErrorCode unguarded
  return 0
::method image_colorRef_cls unguarded           -- colorRef(r, g, b)
  use arg self_, msg, a
  red = 0; green = 0; blue = 0
  if a~hasIndex(1) then red = a[1]
  if a~hasIndex(2) then green = a[2]
  if a~hasIndex(3) then blue = a[3]
  return red + green * 256 + blue * 65536
::method image_getRValue_cls unguarded
  use arg self_, msg, a
  return a[1] // 256
::method image_getGValue_cls unguarded
  use arg self_, msg, a
  return (a[1] % 256) // 256
::method image_getBValue_cls unguarded
  use arg self_, msg, a
  return (a[1] % 65536) // 256
::method setImageOf unguarded
  use arg self_, image
  key = ""
  if image \== .nil then key = image~oodPeer
  p = self_~oodPeer
  self~ctlOpWhenLive(p~dlg, p~id, "image", key)
  return .nil
::method stc_setImage unguarded
  use arg self_, msg, a
  return self~setImageOf(self_, a[1])
::method stc_setIcon unguarded
  use arg self_, msg, a
  return self~setImageOf(self_, a[1])

/*---- image lists: kept, counted, accepted by the controls; the page does not draw item icons yet --*/
::method il_create_cls unguarded   -- .ImageList~create(size, flags, count, grow)
  use arg self_, msg, a
  state = .directory~new
  state~images = .array~new
  state~size = .Size~new(16, 16)
  if a~hasIndex(1) then state~size = a[1]
  return self_~new(state)
::method il_init unguarded
  use arg self_, msg, a
  self_~oodPeer = a[1]
  return 0
/* An image list is a row of pictures of one size.  An image added to it may be one bitmap
   that holds several pictures side by side; each gets its own place.  state~images holds
   the Image object of each place and state~cells "x" its place in that image, in pixels. */
::method ilAppend unguarded        -- add one Image: the index of its first picture, -1 if it is a null image
  use arg self_, image, mask = ""
  state = self_~oodPeer
  if state~cells == .nil then do
    state~cells = .array~new
    state~masks = .array~new
    do i = 1 to state~images~items
      state~cells~append(0)
      state~masks~append("")
    end
  end
  if \image~hasMethod("oodPeer") then return -1
  key = image~oodPeer
  if key == "" then return -1
  count = 1
  size = self~imageSize(key)
  width = state~size~width
  if size \== .nil then if width > 0 then if size[1] >= 2 * width then count = size[1] % width
  first = state~images~items
  do i = 0 to count - 1
    state~images~append(image)
    state~cells~append(i * width)
    state~masks~append(mask)
  end
  self~ilChanged(self_)
  return first
::method ilJson unguarded          -- an image list for the page: rows of [image name, x, y, width, height]
  use arg list
  if list == .nil then return ""
  if \list~isA(self~classOf("ImageList")) then return ""
  state = list~oodPeer
  if state~cells == .nil then self~ilAppend(list, "")
  json = ""
  do i = 1 to state~images~items
    key = state~images[i]~oodPeer~changeStr("\", "\\")~changeStr('"', '\"')
    json = json || ',["'key'",'state~cells[i]',0,'state~size~width','state~size~height',"'state~masks[i]'"]'
  end
  return "["json~substr(2)"]"
::method ilPush unguarded          -- give a control one of its image lists to draw from
  use arg self_, list, which
  p = self_~oodPeer
  self~ctlOpWhenLive(p~dlg, p~id, "icons", self~ilJson(list), which)
  p~dlg~store[p~id "IL" which] = list          -- (the list this control draws from now)
  if list \== .nil then if list~isA(self~classOf("ImageList")) then do
    state = list~oodPeer
    if state["USERS"] == .nil then state["USERS"] = .array~new
    known = .false
    do user over state["USERS"]
      if user[1] == self_ & user[2] == which then known = .true
    end
    if \known then state["USERS"]~append(.array~of(self_, which))
  end
  return
/* An image list that changes after a control was given it (add, addMasked, remove ...): every
   control that still draws from it is given the pictures again, as on Windows, where the
   control keeps the list itself.  (Since v0.35.0; before, the control kept the old pictures.) */
::method ilChanged unguarded
  use arg list
  users = list~oodPeer["USERS"]
  if users == .nil then return
  do user over users~copy
    p = user[1]~oodPeer
    if \p~dlg~live then iterate
    if p~dlg~store[p~id "IL" user[2]] \== list then iterate
    self~ctlOp(p~dlg, p~id, "icons", self~ilJson(list), user[2])
  end
::method il_add unguarded
  use arg self_, msg, a
  return self~ilAppend(self_, a[1])
/* addMasked(image, cRef): the pixels of the colour cRef are not drawn.  The colour goes to
   the page with the picture ("r,g,b") and the page makes them transparent.  A COLORREF is
   red + 256 * green + 65536 * blue. */
::method il_addMasked unguarded
  use arg self_, msg, a
  mask = ""
  if a~hasIndex(2) then if a[2]~datatype("W") then if a[2] >= 0 then
    mask = (a[2] // 256) || "," || (a[2] % 256 // 256) || "," || (a[2] % 65536 // 256)
  return self~ilAppend(self_, a[1], mask)
::method il_addIcon unguarded
  forward message "il_add"
::method il_addImages unguarded
  use arg self_, msg, a
  do image over a[1]
    self~ilAppend(self_, image)
  end
  return self_~oodPeer~images~items - 1
::method il_getCount unguarded
  use arg self_
  return self_~oodPeer~images~items
::method il_getImageSize unguarded
  use arg self_
  return self_~oodPeer~size
::method il_handle unguarded
  use arg self_
  numeric digits 20                  -- identityHash is a 64-bit number on a 64-bit interpreter (upstream's imageButton)
  return "0x"d2x(self_~oodPeer~identityHash~abs)~right(16, "0")
::method il_isNull unguarded
  return .false
::method il_release unguarded
  return 0
::method il_remove unguarded
  use arg self_, msg, a
  images = self_~oodPeer~images
  if a[1] < 0 | a[1] >= images~items then return .false
  images~delete(a[1] + 1)
  if self_~oodPeer~cells \== .nil then do
    self_~oodPeer~cells~delete(a[1] + 1)
    self_~oodPeer~masks~delete(a[1] + 1)
  end
  self~ilChanged(self_)
  return .true
::method il_removeAll unguarded
  use arg self_
  self_~oodPeer~images~empty
  if self_~oodPeer~cells \== .nil then do
    self_~oodPeer~cells~empty
    self_~oodPeer~masks~empty
  end
  self~ilChanged(self_)
  return .true
::method il_duplicate unguarded
  use arg self_
  state = .directory~new
  state~images = self_~oodPeer~images~copy
  if self_~oodPeer~cells \== .nil then do
    state~cells = self_~oodPeer~cells~copy
    state~masks = self_~oodPeer~masks~copy
  end
  state~size = self_~oodPeer~size
  return self_~class~new(state)
::method image_fromFiles_cls unguarded
  use arg self_, msg, a
  out = .array~new
  do file over a[1]
    out~append(self_~new(self~imageKey(file)))
  end
  return out
/* The control keeps its image list and the page draws from it; the previous one is the
   answer.  type: NORMAL (the default), SMALL or STATE.  A list-view draws its rows from the
   SMALL list, or from the NORMAL one if it has no SMALL list. */
::method setImageListOf unguarded
  use arg self_, list, type = "NORMAL"
  p = self_~oodPeer
  key = p~id "imagelist"
  if type \== "NORMAL" then key = p~id "imagelist" type
  old = p~dlg~store[key]
  p~dlg~store[key] = list
  if list == .nil | list~isA(self~classOf("ImageList")) then self~ilPush(self_, list, type)
  if old == .nil then return .nil
  return old
::method ilType unguarded          -- the type argument of setImageList and getImageList
  use arg a, i
  type = self~opt(a, i)~strip~upper
  if type == "" then return "NORMAL"
  if type~datatype("W") then return "NORMAL SMALL STATE"~word(type + 1)
  if "NORMAL SMALL STATE"~wordPos(type) == 0 then raise syntax 93.914 array(i, "NORMAL, SMALL, or STATE", a[i])
  return type
::method lv_setImageList unguarded     -- setImageList(imageList, type)
  use arg self_, msg, a
  return self~setImageListOf(self_, a[1], self~ilType(a, 2))
::method tv_setImageList unguarded     -- setImageList(imageList, type)
  use arg self_, msg, a
  return self~setImageListOf(self_, a[1], self~ilType(a, 2))
::method tab_setImageList unguarded
  use arg self_, msg, a
  return self~setImageListOf(self_, a[1])
/* state / state=: CHECKED UNCHECKED INDETERMINATE (check boxes and radio buttons), PUSHED
   NOTPUSHED, FOCUS (bc_getState and bc_setState of oodControl.cpp). */
::method bc_getState unguarded
  use arg self_
  p = self_~oodPeer
  kind = p~dlg~kinds[p~id]~word(1)
  state = ""
  if kind == "CHECK" | kind == "RADIO" then do
    check = self~winMsg(p~dlg, p~id, 240)
    if check == 1 then state = "CHECKED "
    else if check == 2 then state = "INDETERMINATE "
    else state = "UNCHECKED "
  end
  bits = self~winMsg(p~dlg, p~id, 242)
  if bits~datatype("W") then do
    if bits // 8 >= 4 then state = state"PUSHED "
    if bits // 16 >= 8 then state = state"FOCUS "
  end
  return state~strip
::method bc_setState unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  kind = p~dlg~kinds[p~id]~word(1)
  boxes = (kind == "CHECK" | kind == "RADIO")
  do token over self~opt(a, 1)~upper~makeArray(" ")
    select
      when token == "CHECKED" then if boxes then self~winMsg(p~dlg, p~id, 241, 1)
      when token == "UNCHECKED" then if boxes then self~winMsg(p~dlg, p~id, 241, 0)
      when token == "INDETERMINATE" then if kind == "CHECK" then self~winMsg(p~dlg, p~id, 241, 2)
      when token == "FOCUS" then self~op(self_, "focus")
      when token == "PUSHED" then self~winMsg(p~dlg, p~id, 243, 1)
      when token == "NOTPUSHED" then self~winMsg(p~dlg, p~id, 243, 0)
      otherwise nop
    end
  end
  return 0
::method bc_setImageList unguarded     -- setImageList(imageList, margin, align)
  use arg self_, msg, a
  p = self_~oodPeer
  if a~hasIndex(2) then p~dlg~store[p~id "imagelist margin"] = a[2]
  align = self~opt(a, 3)~upper
  if align \== "" then do
    if "LEFT RIGHT TOP BOTTOM CENTER"~wordPos(align) == 0 then raise syntax 93.900 array('setImageList: the alignment "'a[3]'" is not LEFT, RIGHT, TOP, BOTTOM or CENTER')
    p~dlg~store[p~id "imagelist align"] = align
  end
  keyword = p~dlg~store[p~id "imagelist align"]       -- (the page draws the picture that fits the button's state, at this side)
  if keyword == .nil then keyword = "LEFT"
  margin = p~dlg~store[p~id "imagelist margin"]
  sides = "0 0 0 0"
  if margin \== .nil then if margin~isA(self~classOf("Rect")) then sides = margin~left margin~top margin~right margin~bottom
  self~ctlOpWhenLive(p~dlg, p~id, "ilAlign", keyword, sides)
  return self~setImageListOf(self_, a[1])
::method getImageListOf unguarded
  use arg self_, type = "NORMAL"
  p = self_~oodPeer
  key = p~id "imagelist"
  if type \== "NORMAL" then key = p~id "imagelist" type
  list = p~dlg~store[key]
  if list == .nil then return .nil
  return list
::method bc_getImageList unguarded     -- a directory: imageList, rect (the margins), alignment, alignmentKeyword; .nil if none
  use arg self_
  p = self_~oodPeer
  list = self~getImageListOf(self_)
  if list == .nil then return .nil
  info = .directory~new
  info~imageList = list
  info~rect = p~dlg~store[p~id "imagelist margin"]
  if info~rect == .nil then info~rect = self~classOf("Rect")~new
  keyword = p~dlg~store[p~id "imagelist align"]
  if keyword == .nil then keyword = "LEFT"
  info~alignmentKeyword = keyword
  info~alignment = "LEFT RIGHT TOP BOTTOM CENTER"~wordPos(keyword) - 1
  return info
::method lv_getImageList unguarded
  use arg self_, msg, a
  return self~getImageListOf(self_, self~ilType(a, 1))
::method tv_getImageList unguarded
  use arg self_, msg, a
  return self~getImageListOf(self_, self~ilType(a, 1))
::method tab_getImageList unguarded
  use arg self_
  return self~getImageListOf(self_)

/*---- tool tips: the browser's own, set as the control's title ---------------------------------------*/
::method pbdlg_createToolTip unguarded   -- createToolTip(id, style): a ToolTip object
  use arg self_, msg, a
  d = self_~oodPeer
  id = self~resolveId(self_, a[1])
  if id < 1 then return .nil
  cached = d~controls[id "TOOLTIP"]
  if cached \== .nil then return cached
  tip = self~classOf("ToolTip")~new(self_, id, .OodCtl~new(d, id, "TOOLTIP"))
  d~controls[id "TOOLTIP"] = tip
  return tip
::method pbdlg_newToolTip unguarded
  use arg self_, msg, a
  cached = self_~oodPeer~controls[self~resolveId(self_, a[1]) "TOOLTIP"]
  if cached == .nil then return .nil
  return cached
/* A ToolTip is not a control of the page.  Its tools are kept here, by the tool tip's ID,
   in the dialog's store: "TT" id -> a table of tool key -> directory (tool, id, text,
   flags, rect, userData).  A tool is a whole window (key "w" hostId) or a rectangle of a
   window (key "r" hostId "." toolId).  The page decides when a tip is due and sends
   TT events (ttEvent); see the comment "Tool tips" in oodialog-web.js. */
::method ttTools unguarded         -- the tool table of a ToolTip object
  use arg self_
  p = self_~oodPeer
  tools = p~dlg~store["TT" p~id]
  if tools == .nil then do
    tools = .table~new
    p~dlg~store["TT" p~id] = tools
    p~dlg~store["TTOBJ" p~id] = self_
  end
  return tools
::method ttHostId unguarded        -- the page's ID of a window object: 0 for a dialog
  use arg window
  peer = window~oodPeer
  if peer~isA(.OodCtl) then return peer~id
  return 0
::method ttJson unguarded          -- a text as a JSON string
  use arg text
  text = text~changeStr("\", "\\")~changeStr('"', '\"')~changeStr("0d0a"x, "\n")~changeStr("0a"x, "\n")~changeStr("0d"x, "")~changeStr("09"x, "\t")
  return '"'text'"'
::method ttAdd unguarded           -- keep a tool and tell the page
  use arg self_, key, entry
  p = self_~oodPeer
  tools = self~ttTools(self_)
  if tools~hasIndex(key) then entry~seq = tools[key]~seq
  else do
    seq = p~dlg~store["TTSEQ" p~id]
    if seq == .nil then seq = 0
    p~dlg~store["TTSEQ" p~id] = seq + 1
    entry~seq = seq + 1
  end
  tools[key] = entry
  json = '{"key":"'key'","host":'self~ttHostId(entry~tool)',"rect":'
  if entry~rect == .nil then json = json"null"
  else json = json"["entry~rect~left","entry~rect~top","entry~rect~right","entry~rect~bottom"]"
  json = json',"text":'
  if entry~text == .nil then json = json"null}"
  else json = json || self~ttJson(entry~text)"}"
  self~ctlOpWhenLive(p~dlg, p~id, "tip.add", json)
  self~ttSendEvents(self_)
  return .true
::method ttEntry unguarded
  use arg tool, id, text, flags, rect, userData
  entry = .directory~new
  entry~tool = tool
  entry~id = id                    -- .nil: the tool is the window itself
  entry~text = text                -- .nil: asked from the program each time
  entry~flags = flags
  entry~rect = rect
  entry~userData = userData
  return entry
::method ttTextArg unguarded       -- a text argument: omitted, empty or TEXTCALLBACK is "ask the program", as upstream
  use arg a, i
  if \a~hasIndex(i) then return .nil
  if a[i] == "" | a[i]~upper == "TEXTCALLBACK" then return .nil
  return a[i]
::method tt_addTool unguarded      -- addTool(window, text, flags, userData)
  use arg self_, msg, a
  tool = a[1]
  if \tool~hasMethod("oodPeer") then return .false
  userData = .nil
  if a~hasIndex(4) then userData = a[4]
  return self~ttAdd(self_, "w"self~ttHostId(tool), self~ttEntry(tool, .nil, self~ttTextArg(a, 2), self~opt(a, 3), .nil, userData))
::method tt_addToolRect unguarded  -- addToolRect(window, id, rect, text, flags, userData)
  use arg self_, msg, a
  tool = a[1]
  if \tool~hasMethod("oodPeer") then return .false
  id = self~resolveId(self_~oodPeer~dlg~rexxSelf, a[2])
  userData = .nil
  if a~hasIndex(6) then userData = a[6]
  return self~ttAdd(self_, "r"self~ttHostId(tool)"."id, self~ttEntry(tool, id, self~ttTextArg(a, 4), self~opt(a, 5), a[3], userData))
::method tt_addToolEx unguarded    -- addToolEx(toolInfo)
  use arg self_, msg, a
  info = a[1]~oodPeer
  if info~id == .nil then key = "w"self~ttHostId(info~tool)
  else key = "r"self~ttHostId(info~tool)"."info~id
  return self~ttAdd(self_, key, self~ttEntry(info~tool, info~id, info~text, info~flags, info~rect, info~userData))
::method tt_delTool unguarded      -- delTool(window, id)
  use arg self_, msg, a
  if a~hasIndex(2) then key = "r"self~ttHostId(a[1])"."self~resolveId(self_~oodPeer~dlg~rexxSelf, a[2])
  else key = "w"self~ttHostId(a[1])
  self~ttTools(self_)~remove(key)
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.del", key)
  return 0
::method tt_getToolCount unguarded
  use arg self_
  return self~ttTools(self_)~items
::method ttInfoOf unguarded        -- a tool as a ToolInfo object
  use arg entry
  return self~classOf("ToolInfo")~new(entry~tool, entry~id, entry~text, entry~flags, entry~rect, entry~userData)
::method tt_enumTools unguarded    -- enumTools(index): the tool at that index (from 1, in the order added) as a ToolInfo; .nil past the end
  use arg self_, msg, a
  index = 1
  if a~hasIndex(1) then index = a[1]
  if index < 1 then raise syntax 93.907 array(1, 1, 4294967295, index)
  found = 0
  do entry over self~ttTools(self_)~allItems
    if entry~seq > 0 then found += 1
  end
  if index > found then return .nil
  seqs = .array~new
  do entry over self~ttTools(self_)~allItems
    seqs~append(entry~seq)
  end
  wanted = seqs~sortWith(.NumericComparator~new)[index]
  do entry over self~ttTools(self_)~allItems
    if entry~seq == wanted then return self~ttInfoOf(entry)
  end
  return .nil
/* hitTestInfo(toolInfo, point | x, y): is a tool of the ToolInfo's window at that point of
   its client area?  If so the ToolInfo is filled with that tool. */
::method tt_hitTestInfo unguarded
  use arg self_, msg, a
  info = a[1]~oodPeer
  if a[2]~isA(.String) then parse value a[2] a[3] with x y .
  else do
    x = a[2]~x
    y = a[2]~y
  end
  host = self~ttHostId(info~tool)
  hit = .nil
  do entry over self~ttTools(self_)~allItems
    if self~ttHostId(entry~tool) \== host then iterate
    if entry~rect == .nil then do
      if x < 0 | y < 0 then iterate
      size = self~classOf("Size")~new
      if entry~tool~hasMethod("getRealSize") then size = entry~tool~getRealSize
      if size~width > 0 then if x >= size~width | y >= size~height then iterate
      if hit == .nil then hit = entry
    end
    else if x >= entry~rect~left & x < entry~rect~right & y >= entry~rect~top & y < entry~rect~bottom then hit = entry
  end
  if hit == .nil then return .false
  info~id = hit~id
  info~text = hit~text
  info~flags = hit~flags
  info~rect = hit~rect
  info~userData = hit~userData
  return .true
::method tt_getToolInfo unguarded  -- getToolInfo(window, id)
  use arg self_, msg, a
  if a~hasIndex(2) then key = "r"self~ttHostId(a[1])"."self~resolveId(self_~oodPeer~dlg~rexxSelf, a[2])
  else key = "w"self~ttHostId(a[1])
  entry = self~ttTools(self_)[key]
  if entry == .nil then return .nil
  return self~ttInfoOf(entry)
::method tt_updateTipText unguarded    -- updateTipText(toolInfo): the tool's text is the ToolInfo's text
  use arg self_, msg, a
  info = a[1]~oodPeer
  if info~id == .nil then key = "w"self~ttHostId(info~tool)
  else key = "r"self~ttHostId(info~tool)"."info~id
  entry = self~ttTools(self_)[key]
  if entry == .nil then return 0
  entry~text = info~text
  if entry~text == .nil then self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.text", key, self~sep)
  else self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.text", key, entry~text)
  return 0
::method tt_setToolInfo unguarded
  forward message "tt_updateTipText"
::method tt_setTitle unguarded     -- setTitle(title, icon)
  use arg self_, msg, a
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.title", self~opt(a, 1))
  self_~oodPeer~dlg~store["TTTITLE" self_~oodPeer~id] = self~opt(a, 1)
  return .true
::method tt_getTitle unguarded
  use arg self_
  title = self_~oodPeer~dlg~store["TTTITLE" self_~oodPeer~id]
  info = .directory~new
  info~icon = "NONE"
  info~title = ""
  if title \== .nil then info~title = title
  return info
::method tt_activate unguarded     -- activate(.true | .false)
  use arg self_, msg, a
  on = .true
  if a~hasIndex(1) then on = (a[1] == .true)
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.active", on)
  return 0
::method tt_setMaxTipWidth unguarded   -- setMaxTipWidth(pixels): the width before; -1 for none
  use arg self_, msg, a
  p = self_~oodPeer
  old = p~dlg~store["TTWIDTH" p~id]
  if old == .nil then old = -1
  p~dlg~store["TTWIDTH" p~id] = a[1]
  self~ctlOpWhenLive(p~dlg, p~id, "tip.maxWidth", a[1])
  return old
::method tt_getMaxTipWidth unguarded
  use arg self_
  old = self_~oodPeer~dlg~store["TTWIDTH" self_~oodPeer~id]
  if old == .nil then return -1
  return old
::method ttDelays unguarded        -- AUTOPOP INITIAL RESHOW in milliseconds
  use arg self_
  p = self_~oodPeer
  delays = p~dlg~store["TTDELAY" p~id]
  if delays == .nil then do
    delays = .directory~new
    delays~autopop = 5000
    delays~initial = 500
    delays~reshow = 100
    p~dlg~store["TTDELAY" p~id] = delays
  end
  return delays
::method tt_getDelayTime unguarded -- getDelayTime(AUTOPOP | INITIAL | RESHOW)
  use arg self_, msg, a
  which = self~opt(a, 1)~upper
  if which == "" then which = "AUTOPOP"
  time = self~ttDelays(self_)[which]
  if time == .nil then raise syntax 93.900 array('the delay "'which'" is not AUTOPOP, INITIAL or RESHOW')
  return time
::method tt_setDelayTime unguarded -- setDelayTime(which, milliseconds): AUTOMATIC sets all three from one time
  use arg self_, msg, a
  which = self~opt(a, 1)~upper
  if which == "" then which = "AUTOPOP"
  time = -1
  if a~hasIndex(2) then time = a[2]
  delays = self~ttDelays(self_)
  if which == "AUTOMATIC" then do
    if time < 0 then time = 500
    delays~initial = time
    delays~autopop = time * 10
    delays~reshow = time % 5
  end
  else do
    if \delays~hasIndex(which) then raise syntax 93.900 array('the delay "'which'" is not AUTOPOP, INITIAL, RESHOW or AUTOMATIC')
    if time < 0 then time = .directory~of(("AUTOPOP", 5000), ("INITIAL", 500), ("RESHOW", 100))[which]
    delays[which] = time
  end
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.delay", delays~initial)
  return 0
::method tt_pop unguarded          -- pop: the tip goes
  use arg self_
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "tip.pop")
  return 0
::method tt_popUp unguarded
  return 0
::method tt_update unguarded
  return 0
::method tt_hasCurrentTool unguarded
  use arg self_
  p = self_~oodPeer
  if \p~dlg~live then return .false
  return (self~ctlOp(p~dlg, p~id, "tip.shown") \== "")
::method tt_getCurrentTool unguarded   -- getCurrentToolInfo: the tool whose tip is shown; .nil if none
  use arg self_
  p = self_~oodPeer
  if \p~dlg~live then return .nil
  parse value self~ctlOp(p~dlg, p~id, "tip.shown") with key (self~sep) .
  if key == "" then return .nil
  entry = self~ttTools(self_)[key]
  if entry == .nil then return .nil
  return self~ttInfoOf(entry)
::method tt_getText unguarded      -- getText(toolInfo): the tool's text goes into the ToolInfo
  use arg self_, msg, a
  info = a[1]~oodPeer
  if info~id == .nil then key = "w"self~ttHostId(info~tool)
  else key = "r"self~ttHostId(info~tool)"."info~id
  entry = self~ttTools(self_)[key]
  if entry == .nil then return 0
  info~text = entry~text
  return 0
::method tt_trackActivate unguarded
  return 0
::method tt_trackPosition unguarded
  return 0
::method tt_setWindowTheme unguarded
  return 0
/* The tip's margins and colours: kept, and drawn by the page. */
::method ttLook unguarded
  use arg self_
  p = self_~oodPeer
  look = p~dlg~store["TTLOOK" p~id]
  if look == .nil then do
    look = .directory~new
    look~margin = self~classOf("Rect")~new(0, 0, 0, 0)
    look~back = ""                   -- "": the usual colours
    look~fore = ""
    p~dlg~store["TTLOOK" p~id] = look
  end
  return look
::method ttLookSend unguarded
  use arg self_
  p = self_~oodPeer
  look = self~ttLook(self_)
  m = look~margin
  self~ctlOpWhenLive(p~dlg, p~id, "tip.margin", m~left m~top m~right m~bottom)
  self~ctlOpWhenLive(p~dlg, p~id, "tip.colors", self~colorOf(look~back), self~colorOf(look~fore))
  return 0
::method tt_setMargin unguarded    -- setMargin(rect): the space around the text, in pixels
  use arg self_, msg, a
  m = a[1]
  look = self~ttLook(self_)
  look~margin = self~classOf("Rect")~new(m~left, m~top, m~right, m~bottom)
  return self~ttLookSend(self_)
::method tt_getMargin unguarded
  use arg self_
  m = self~ttLook(self_)~margin
  return self~classOf("Rect")~new(m~left, m~top, m~right, m~bottom)
::method tt_setTipBkColor unguarded    -- a COLORREF
  use arg self_, msg, a
  look = self~ttLook(self_)
  look~back = self~number(a[1])
  return self~ttLookSend(self_)
::method tt_setTipTextColor unguarded
  use arg self_, msg, a
  look = self~ttLook(self_)
  look~fore = self~number(a[1])
  return self~ttLookSend(self_)
::method tt_getTipBkColor unguarded    -- the colour set, else the page's usual white
  use arg self_
  v = self~ttLook(self_)~back
  if v == "" then return 16777215
  return v
::method tt_getTipTextColor unguarded  -- the colour set, else the page's usual #333333
  use arg self_
  v = self~ttLook(self_)~fore
  if v == "" then return 3355443
  return v
/* adjustRect(rect, larger): larger is from a text rectangle to the tip window's, else the
   reverse.  The tip is the text plus the page's padding (7 px at the sides, 3 px above and
   below), the margins and a 1 px border. */
::method tt_adjustRect unguarded
  use arg self_, msg, a
  r = a[1]
  m = self~ttLook(self_)~margin
  sign = -1
  if a~hasIndex(2) then if a[2] then sign = 1
  r~left -= sign * (8 + m~left)
  r~top -= sign * (4 + m~top)
  r~right += sign * (8 + m~right)
  r~bottom += sign * (4 + m~bottom)
  return .true
::method ttKeyOf unguarded         -- the key of a tool given as (window, id): the rectangle tool, else the window tool
  use arg self_, a, at
  host = self~ttHostId(a[at])
  if a~hasIndex(at + 1) then return "r"host"."a[at + 1]
  return "w"host
::method tt_getBubbleSize unguarded    -- getBubbleSize(tool, id): the .Size of the tip of that tool's text
  use arg self_, msg, a
  p = self_~oodPeer
  tools = self~ttTools(self_)
  entry = tools[self~ttKeyOf(self_, a, 1)]
  if entry == .nil then if a[1]~isA(.String) then do entry over tools~allItems     -- a tool named by its own ID
    if entry~id == a[1] then leave
    entry = .nil
  end
  if entry == .nil then return self~classOf("Size")~new(0, 0)
  text = entry~text
  if text == .nil then text = ""
  parse value self~ctlOp(p~dlg, p~id, "tip.measure", text) with width height .
  if width == "" then return self~classOf("Size")~new(0, 0)
  return self~classOf("Size")~new(width, height)
::method tt_newToolRect unguarded  -- newToolRect(rect, tool, id): the tool's rectangle in its window; 0
  use arg self_, msg, a
  p = self_~oodPeer
  key = self~ttKeyOf(self_, a, 2)
  entry = self~ttTools(self_)[key]
  if entry == .nil then return 0
  r = a[1]
  entry~rect = self~classOf("Rect")~new(r~left, r~top, r~right, r~bottom)
  self~ctlOpWhenLive(p~dlg, p~id, "tip.toolRect", key, r~left r~top r~right r~bottom)
  return 0
/* manageAtypicalTool(window, events, methods): the events of this tool go to methods of the
   dialog instead of the usual ones.  Events: RELAY NORELAY NEEDTEXT SHOW POP LINKCLICK. */
::method tt_manageAtypicalTool unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  tool = a[1]
  host = self~ttHostId(tool)
  has = .false                       -- (the events of every tool of this window are managed)
  do entry over self~ttTools(self_)~allItems
    if self~ttHostId(entry~tool) == host then has = .true
  end
  if \has then self~ttAdd(self_, "w"host, self~ttEntry(tool, .nil, .nil, "", .nil, .nil))
  managed = .directory~new
  names = .directory~new
  names~relay = "onRelay"
  names~needText = "onNeedText"
  names~show = "onShow"
  names~pop = "onPop"
  names~linkClick = "onLinkClick"
  relay = .true
  if a~hasIndex(2) then do i = 1 to a[2]~items
    event = a[2][i]~upper
    if event == "NORELAY" then do
      relay = .false
      iterate
    end
    if \names~hasIndex(event) then raise syntax 93.900 array('manageAtypicalTool: "'a[2][i]'" is not RELAY, NORELAY, NEEDTEXT, SHOW, POP or LINKCLICK')
    method = names[event]
    if a~hasIndex(3) then if a[3]~hasIndex(i) then if a[3][i] \== "" then method = a[3][i]
    managed[event] = method
  end
  if relay then if \managed~hasIndex("RELAY") then managed~relay = "onRelay"
  p~dlg~store["TTAT" p~id host] = managed
  self~ctlOpWhenLive(p~dlg, p~id, "tip.relay", host, relay)
  self~ttSendEvents(self_)
  return .true
::method ttSendEvents unguarded    -- tell the page which of SHOW and POP somebody wants
  use arg self_
  p = self_~oodPeer
  wanted = ""
  do name over p~dlg~store~allIndexes
    if \name~isA(.String) then iterate
    if name~word(2) \== p~id then iterate
    if name~word(1) == "TTEV" then wanted = wanted name~word(3)
    if name~word(1) == "TTAT" then do event over p~dlg~store[name]~allIndexes
      wanted = wanted event
    end
  end
  self~ctlOpWhenLive(p~dlg, p~id, "tip.events", wanted~strip)
::method en_connectToolTipEvent unguarded  -- connectToolTipEvent(id, event, method, willReply)
  use arg self_, msg, a
  d = self_~oodPeer
  id = self~resolveId(self_, a[1])
  if id < 1 then return .false
  event = self~opt(a, 2)~upper
  names = "LINKCLICK onLinkClick NEEDTEXT onNeedText POP onPop SHOW onShow"
  at = names~wordPos(event)
  if at == 0 then raise syntax 93.900 array('connectToolTipEvent: "'a[2]'" is not LinkClick, NeedText, Pop or Show')
  method = names~word(at + 1)
  if a~hasIndex(3) then if a[3] \== "" then method = a[3]
  d~store["TTEV" id event] = method
  tip = d~store["TTOBJ" id]
  if tip \== .nil then self~ttSendEvents(tip)
  return .true
::method ttEvent unguarded         -- an event of the page's tool tips
  use arg key, ttId, event, extra
  d = self~dialogOf(key)
  if d == .nil then return
  tip = d~store["TTOBJ" ttId]
  if tip == .nil then return
  parse var extra toolKey (self~sep) x (self~sep) y
  entry = self~ttTools(tip)[toolKey]
  if entry == .nil then return
  managed = d~store["TTAT" ttId self~ttHostId(entry~tool)]
  method = .nil
  atypical = .false
  if managed \== .nil then if managed~hasIndex(event) then do
    method = managed[event]
    atypical = .true
  end
  if method == .nil then method = d~store["TTEV" ttId event]
  toolId = entry~tool                -- (a whole window is its own ID)
  if entry~id \== .nil then toolId = entry~id
  dlg = d~rexxSelf
  select
    when event == "NEEDTEXT" then do
      if method == .nil then return
      info = .directory~new
      info~text = ""
      info~userData = entry~userData
      info~flags = entry~flags
      if atypical then self~invoke(dlg, method, .array~of(tip, entry~tool, info, entry~userData, entry~flags))
      else self~invoke(dlg, method, .array~of(toolId, tip, info))
      text = info~text
      if text == .nil then text = ""
      self~ctlOp(d, ttId, "tip.show", text)
    end
    when event == "RELAY" then do
      if method == .nil then return
      self~invoke(dlg, method, .array~of(tip, self~classOf("Point")~new(x, y), "mouseMove", entry~tool))
    end
    otherwise                         -- SHOW, POP
      if method == .nil then return
      if atypical then self~invoke(dlg, method, .array~of(tip, entry~tool, toolId))
      else self~invoke(dlg, method, .array~of(toolId, tip))
  end
/* getToolTips of a tree-view or list-view: the control's own tool tip.  For a tree-view
   the page asks the text of the item under the pointer with the GETINFOTIP notification. */
::method generic_getToolTips unguarded
  use arg self_
  p = self_~oodPeer
  d = p~dlg
  ttId = 60000 + p~id
  cached = d~controls[ttId "TOOLTIP"]
  if cached \== .nil then return cached
  tip = self~classOf("ToolTip")~new(d~rexxSelf, ttId, .OodCtl~new(d, ttId, "TOOLTIP"))
  d~controls[ttId "TOOLTIP"] = tip
  self~ttTools(tip)["tv"p~id] = self~ttEntry(self_, .nil, .nil, "", .nil, .nil)
  self~ttTools(tip)["w"p~id] = self~ttTools(tip)["tv"p~id]
  if d~kinds[p~id]~word(1) == "TREEVIEW" then self~ctlOpWhenLive(d, ttId, "tip.tree", p~id)
  return tip
::method generic_setToolTips unguarded
  return .nil

/* ToolInfo: the description of one tool.  .ToolInfo~new(window, id, text, flags, rect, userData, resource) */
::method ti_init unguarded
  use arg self_, msg, a
  info = .directory~new
  info~tool = a[1]
  info~id = .nil
  if a~hasIndex(2) then info~id = self~resolveId(self~ttDialogOf(a[1]), a[2])
  info~text = self~ttTextArg(a, 3)
  info~flags = self~opt(a, 4)
  info~rect = .nil
  if a~hasIndex(5) then info~rect = a[5]
  info~userData = .nil
  if a~hasIndex(6) then info~userData = a[6]
  info~resource = .nil
  if a~hasIndex(7) then info~resource = a[7]
  self_~oodPeer = info
  return 0
::method ttDialogOf unguarded      -- the dialog object of a window object
  use arg window
  peer = window~oodPeer
  if peer~isA(.OodCtl) then return peer~dlg~rexxSelf
  return window
::method ti_forID_cls unguarded
  use arg self_, msg, a
  if a~hasIndex(2) then return self_~new(a[1], a[2])
  return self_~new(a[1])
::method ti_forHitTest_cls unguarded
  use arg self_, msg, a
  return self_~new(a[1])
::method ti_unInit unguarded
  return 0
::method ti_hitTestHelper unguarded
  return 0
::method ti_flags unguarded
  use arg self_
  return self_~oodPeer~flags
::method ti_setFlags unguarded
  use arg self_, msg, a
  self_~oodPeer~flags = a[1]
::method ti_rect unguarded
  use arg self_
  rect = self_~oodPeer~rect
  if rect == .nil then return self~classOf("Rect")~new
  return rect
::method ti_setRect unguarded
  use arg self_, msg, a
  self_~oodPeer~rect = a[1]
::method ti_resource unguarded
  use arg self_
  return self_~oodPeer~resource
::method ti_rexxHwnd unguarded
  use arg self_
  return self_~oodPeer~tool
::method ti_rexxID unguarded       -- the tool's ID; for a whole window, the window object
  use arg self_
  if self_~oodPeer~id == .nil then return self_~oodPeer~tool
  return self_~oodPeer~id
::method ti_text unguarded
  use arg self_
  text = self_~oodPeer~text
  if text == .nil then return ""
  return text
::method ti_setText unguarded
  use arg self_, msg, a
  self_~oodPeer~text = self~ttTextArg(a, 1)
::method ti_setTextMemoryIsAllocated unguarded
  return
::method ti_userData unguarded
  use arg self_
  return self_~oodPeer~userData
::method ti_setUserData unguarded
  use arg self_, msg, a
  self_~oodPeer~userData = a[1]

/*---- fonts and colours ------------------------------------------------------------------*/
::method newFont                   -- a font "handle": the name, the point size, and B I U for the style
  expose fonts
  use arg name, size, style
  if \var("FONTS") then fonts = .directory~new
  handle = "0x"d2x(4096 + fonts~items)~right(16, "0")
  fonts[handle] = .array~of(name, size, style)
  return handle
::method fontOf
  expose fonts
  use arg handle
  if \var("FONTS") then return .nil
  return fonts[handle]
::method winex_createFontEx unguarded        -- createFontEx(name, size, directory of weight, italic, underline ...)
  use arg self_, msg, a
  size = 8
  if a~hasIndex(2) then size = a[2]
  style = ""
  if a~hasIndex(3) then if a[3]~isA(.String) then do
    words = a[3]~upper
    if words~pos("BOLD") > 0 | words~pos("THICK") > 0 then style = style"B"
    if words~pos("ITALIC") > 0 then style = style"I"
    if words~pos("UNDERLINE") > 0 then style = style"U"
    return self~newFont(a[1], size, style)
  end
  if a~hasIndex(3) then do
    d = a[3]
    if d~hasIndex("WEIGHT") then if d~weight >= 600 then style = style"B"
    if d~hasIndex("ITALIC") then if d~italic == .true then style = style"I"
    if d~hasIndex("UNDERLINE") then if d~underline == .true then style = style"U"
  end
  return self~newFont(a[1], size, style)
::method winex_createFont unguarded          -- createFont(name, size, "BOLD ITALIC UNDERLINE", width)
  use arg self_, msg, a
  name = "MS Shell Dlg"
  if a~hasIndex(1) then name = a[1]
  size = 8
  if a~hasIndex(2) then if a[2]~datatype("W") then size = a[2]
  words = self~opt(a, 3)~upper
  style = ""
  if words~pos("BOLD") > 0 | words~pos("THICK") > 0 then style = style"B"
  if words~pos("ITALIC") > 0 then style = style"I"
  if words~pos("UNDERLINE") > 0 then style = style"U"
  return self~newFont(name, size, style)
::method winex_setFont unguarded
  use arg self_, msg, a
  font = self~fontOf(a[1])
  if font == .nil then return 1
  self~op(self_, "pointFont", font[1], font[2], font[3])
  return 0
::method winex_getFont unguarded
  return "0x0000000000000FFF"
::method dlgext_setControlColor unguarded    -- setControlColor(id, background, foreground)
  use arg self_, msg, a
  background = ""
  foreground = ""
  if a~hasIndex(2) then background = self~colorOf(a[2])
  if a~hasIndex(3) then foreground = self~colorOf(a[3])
  self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), "color", background, foreground)
  return 0

/*---- the folder dialog, and what the depth probe named -------------------------------------------*/
::method sfb_getFolder unguarded   -- .SimpleFolderBrowse~getFolder(title, banner, hint, startDir, root, owner): "" if cancelled
  use arg self_, msg, a
  start = self~opt(a, 4)
  if start \== "" then start = self~path(start)
  dlg = self~classOf("OodFileDialog")~new(start, "", .false, self~opt(a, 1), "", .false, " ", .true)
  dlg~execute("SHOWTOP")
  if dlg~chosen == 0 then return ""
  return dlg~chosen

/* ---- The shell dialog classes: BrowseForFolder, OpenFileDialog, SaveFileDialog ----
   Windows shows its own shell dialogs through COM.  Here each is an OodFileDialog
   over the file system of the WASM machine.  The object's state is a directory
   kept as its oodPeer.  COM calls (initCOM, release, setClientGuid ...) answer S_OK. */
::method shellFolder unguarded     -- a Windows directory name as one of this machine, "" if there is none
  use arg name
  if name == .nil then return ""
  if name == "" then return ""
  found = self~path(name)
  if SysIsFileDirectory(found) then return found
  return ""

::method bff_init unguarded        -- .BrowseForFolder~new(title, banner, hint, startDir)
  use arg self_, msg, a
  p = .directory~new
  p~dlgTitle = "ooDialog Browse for Folder"
  p~banner = "Select the folder needed"
  p~hint = "If the needed folder does not exist it can be created"
  p~startDir = ""
  p~root = ""
  p~owner = .nil
  p~options = "RETURNONLYFSDIRS NEWDIALOGSTYLE RETURNFSANCESTORS"
  p~usePathForHint = .false
  if a~hasIndex(1) then p~dlgTitle = a[1]
  if a~hasIndex(2) then p~banner = a[2]
  if a~hasIndex(3) then p~hint = a[3]
  if a~hasIndex(4) then p~startDir = a[4]
  self_~oodPeer = p
  return 0
::method bff_get unguarded
  use arg self_, msg
  return self_~oodPeer[msg]
::method bff_set unguarded
  use arg self_, msg, a
  name = msg~strip("T", "=")
  self_~oodPeer[name] = a[1]
  return
::method bff_banner unguarded
  forward message "bff_get"
::method bff_setBanner unguarded
  forward message "bff_set"
::method bff_dlgTitle unguarded
  forward message "bff_get"
::method bff_setDlgTitle unguarded
  forward message "bff_set"
::method bff_hint unguarded
  forward message "bff_get"
::method bff_setHint unguarded
  forward message "bff_set"
::method bff_options unguarded
  forward message "bff_get"
::method bff_setOptions unguarded
  forward message "bff_set"
::method bff_Owner unguarded
  forward message "bff_get"
::method bff_setOwner unguarded
  forward message "bff_set"
::method bff_root unguarded
  forward message "bff_get"
::method bff_setRoot unguarded
  forward message "bff_set"
::method bff_startDir unguarded
  forward message "bff_get"
::method bff_setStartDir unguarded
  forward message "bff_set"
::method bff_usePathForHint unguarded
  forward message "bff_get"
::method bff_setUsePathForHint unguarded
  forward message "bff_set"
::method bff_initialThread unguarded
  return 0
::method bff_initCOM unguarded
  return .true
::method bff_releaseCOM unguarded
  return 0
::method bff_uninit unguarded
  return 0
::method bff_releaseItemIDList unguarded
  return 0
::method bff_getFolder unguarded   -- the folder chosen, .nil if cancelled
  use arg self_
  p = self_~oodPeer
  dlg = self~classOf("OodFileDialog")~new(self~shellFolder(p~startDir), "", .false, p~dlgTitle, "", .false, " ", .true)
  dlg~execute("SHOWTOP")
  if dlg~chosen == 0 then return .nil
  return dlg~chosen
::method bff_getItemIDList unguarded   -- Windows answers a pointer to an item id list; here the path stands for it
  forward message "bff_getFolder"
::method bff_getDisplayName unguarded  -- getDisplayName(pidl, sigdn): the path, or its last part for the display forms
  use arg self_, msg, a
  if a[1] == .nil then return .nil
  form = self~opt(a, 2)~upper
  if form == "NORMALDISPLAY" | form == "PARENTRELATIVE" | form == "PARENTRELATIVEEDITING" | form == "PARENTRELATIVEFORADDRESSBAR" then do
    name = filespec("NAME", a[1])
    if name \== "" then return name
  end
  return a[1]

::method cidPeer unguarded         -- the state of a CommonItemDialog, made when first needed
  use arg self_, saving
  p = self_~oodPeer
  if p~isA(.directory) then return p
  p = .directory~new
  p~saving = saving
  if saving then p~options = "OVERWRITEPROMPT NOREADONLYRETURN PATHMUSTEXIST NOCHANGEDIR"
  else p~options = "PATHMUSTEXIST FILEMUSTEXIST NOCHANGEDIR"
  p~title = ""
  p~fileName = ""
  p~folder = ""
  p~defaultFolder = ""
  p~types = .array~new
  p~typeIndex = 1
  p~defExt = ""
  p~okLabel = ""
  p~cancelLabel = ""
  p~nameLabel = ""
  p~handler = .nil
  p~filter = .nil
  p~results = .array~new
  p~released = .false
  self_~oodPeer = p
  return p
::method cid_init unguarded
  use arg self_
  self~cidPeer(self_, self_~isA(self~classOf("SaveFileDialog")))
  return 0
::method ofd_init unguarded
  use arg self_
  self~cidPeer(self_, .false)
  return 0
::method sfd_init unguarded
  use arg self_
  self~cidPeer(self_, .true)
  return 0
::method cde_init unguarded
  return 0
::method sif_init unguarded
  return 0
::method cid_options unguarded
  use arg self_
  return self_~oodPeer~options
::method cid_setOptions unguarded
  use arg self_, msg, a
  self_~oodPeer~options = a[1]~upper~space
  return
::method cidStore unguarded        -- keep one value; answers S_OK
  use arg self_, name, a
  self_~oodPeer[name] = a[1]
  return 0
::method cid_setTitle unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "TITLE", a)
::method cid_setFileName unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "FILENAME", a)
::method cid_setFileNameLabel unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "NAMELABEL", a)
::method cid_setOkButtonLabel unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "OKLABEL", a)
::method cid_setCancelButtonLabel unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "CANCELLABEL", a)
::method cid_setFolder unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "FOLDER", a)
::method cid_setDefaultFolder unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "DEFAULTFOLDER", a)
::method cid_setDefaultExtension unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "DEFEXT", a)
::method cid_setFileTypeIndex unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "TYPEINDEX", a)
::method cid_setFilter unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "FILTER", a)
::method cid_advise unguarded
  use arg self_, msg, a
  return self~cidStore(self_, "HANDLER", a)
::method cid_unadvise unguarded
  use arg self_
  self_~oodPeer~handler = .nil
  return 0
::method sfd_setSaveAsItem unguarded   -- the file offered first: its directory and its name
  use arg self_, msg, a
  given = a[1]~changeStr("\", "/")
  self_~oodPeer~fileName = filespec("NAME", given)
  where = filespec("LOCATION", given)
  if where \== "" then self_~oodPeer~folder = where
  return 0
::method cid_setFileTypes unguarded    -- an array of pairs: description, pattern
  use arg self_, msg, a
  types = a[1]
  if \types~isA(.array) then raise syntax 93.948 array(1, "Array")
  if types~items // 2 \== 0 then return 2147942487       -- E_INVALIDARG, as Windows answers
  self_~oodPeer~types = types
  return 0
::method cid_getFileTypeIndex unguarded
  use arg self_
  return self_~oodPeer~typeIndex
::method cid_setClientGuid unguarded
  return 0
::method cid_clearClientData unguarded
  return 0
::method cid_addPlace unguarded
  return 0
::method cid_close unguarded
  return 0
::method cid_initCOM unguarded
  return .true
::method cid_releaseCOM unguarded
  return 0
::method cid_uninit unguarded
  return 0
::method cid_release unguarded
  use arg self_
  self_~oodPeer~released = .true
  return 0
::method cid_isReleased unguarded
  use arg self_
  return self_~oodPeer~released
::method cid_show unguarded        -- show(owner): S_OK, or CANCELED
  use arg self_
  p = self_~oodPeer
  opts = p~options
  folders = (opts~wordPos("PICKFOLDERS") > 0)
  multi = (\p~saving & opts~wordPos("ALLOWMULTISELECT") > 0)
  filter = ""
  do i = 1 to p~types~items by 2
    filter = filter || p~types[i] || "00"x || p~types[i + 1] || "00"x
  end
  if filter == "" then filter = "All Files (*.*)" || "00"x || "*.*" || "00"x
  where = self~shellFolder(p~folder)
  if where == "" then where = self~shellFolder(p~defaultFolder)
  start = where
  if p~fileName \== "" then do
    if where == "" then start = p~fileName
    else start = where"/"p~fileName
  end
  sep = "01"x                        -- no file name holds it
  do forever
    p~owner = self_
    dlg = self~classOf("OodFileDialog")~new(start, filter, p~saving, p~title, p~defExt, multi, sep, folders, p)
    dlg~execute("SHOWTOP")
    p~results = .array~new
    if dlg~chosen == 0 then return 2147943623                 -- CANCELED
    p~typeIndex = dlg~typeIndex
    parts = dlg~chosen~makeArray(sep)
    if parts~items > 1 then do
      do i = 2 to parts~items
        p~results~append(parts[1]"/"parts[i])
      end
    end
    else p~results~append(parts[1])
    if p~handler == .nil then leave
    if p~handler~onFileOk(self_, 0) == 0 then leave           -- anything but S_OK keeps the dialog: it is shown again
    start = p~results[1]
  end
  return 0
::method cid_getResult unguarded   -- the path chosen, .nil if there is none
  use arg self_
  if self_~oodPeer~results~items == 0 then return .nil
  return self_~oodPeer~results[1]
::method ofd_getResults unguarded
  use arg self_
  if self_~oodPeer~results~items == 0 then return .nil
  return self_~oodPeer~results~copy
::method cid_getCurrentSelection unguarded
  forward message "cid_getResult"
::method cid_getFileName unguarded
  use arg self_
  if self_~oodPeer~results~items == 0 then return self_~oodPeer~fileName
  return filespec("NAME", self_~oodPeer~results[1])
::method cid_getFolder unguarded
  use arg self_
  if self_~oodPeer~results~items == 0 then return self~shellFolder(self_~oodPeer~folder)
  return filespec("LOCATION", self_~oodPeer~results[1])~strip("T", "/")


/* ---- Drawing: device contexts, pens, brushes ----
   A DC is a canvas of the page over a dialog's client area or over one control
   (oodialog-web.js, gdi).  The state of a DC is kept here; each call takes the pen,
   the brush, the font and the colours with it.  Colours are palette indexes, as
   ooDialog gives them to PALETTEINDEX(). */
::method gdiNew unguarded          -- keep a DC, pen or brush; answers its handle
  expose gdiObjs gdiCount
  use arg entry
  if \var("GDIOBJS") then do
    gdiObjs = .directory~new
    gdiCount = 0
  end
  gdiCount = gdiCount + 1
  handle = "0x"d2x(218103808 + gdiCount)~right(16, "0")        -- 0x0D000000 + n: no window of this page has such a handle
  gdiObjs[handle] = entry
  return handle
::method gdiGet unguarded
  expose gdiObjs
  use arg handle
  if \var("GDIOBJS") then return .nil
  if \handle~isA(.String) then return .nil
  return gdiObjs[handle]
::method gdiDrop unguarded
  expose gdiObjs
  use arg handle
  if var("GDIOBJS") then gdiObjs~remove(handle)
::method gdiStock unguarded        -- the pen, brush and font a new DC has: black 1 solid, white, the dialog's font
  expose stockPen stockBrush stockFont
  use arg kind
  if \var("STOCKPEN") then do
    stockPen = self~gdiNew(.array~of("PEN", 1, "SOLID", "#000000"))
    stockBrush = self~gdiNew(.array~of("BRUSH", "#ffffff"))
    stockFont = self~gdiNew(.array~of("FONT", ""))
  end
  if kind == "PEN" then return stockPen
  if kind == "BRUSH" then return stockBrush
  return stockFont
::method gdiTarget unguarded       -- the dialog state and control ID of a window handle; .nil if it is no window
  use arg hwnd
  handle = self~number(hwnd)
  owner = self~dialogOf(handle % 65536)
  if owner == .nil then return .nil
  return .array~of(owner, handle // 65536)
::method gdiTargetOf unguarded     -- the same for a dialog or control object
  use arg self_
  p = self_~oodPeer
  if p~isA(.OodCtl) then return .array~of(p~dlg, p~id)
  return .array~of(p, 0)
::method gdiNewDC unguarded
  use arg target
  if target == .nil then return 0
  dc = .directory~new
  dc~kind = "DC"
  dc~d = target[1]
  dc~id = target[2]
  dc~pen = self~gdiStock("PEN")
  dc~brush = self~gdiStock("BRUSH")
  dc~font = self~gdiStock("FONT")
  dc~textColor = "#000000"
  dc~bkMode = "O"
  dc~bkColor = "#ffffff"
  dc~align = "LEFT TOP NOUPDATECP"
  dc~arcDirection = "COUNTERCLOCKWISE"
  dc~x = 0
  dc~y = 0
  return self~gdiNew(dc)
::method gdiDC unguarded           -- the state of a DC handle, .nil if it is none
  use arg handle
  dc = self~gdiGet(handle)
  if dc == .nil then return .nil
  if \dc~isA(.directory) then return .nil
  return dc
::method gdiFontCss unguarded      -- a font handle as a CSS font
  use arg handle
  font = self~fontOf(handle)
  if font == .nil then return ""
  css = ""
  if font[3]~pos("I") > 0 then css = css "italic"
  if font[3]~pos("B") > 0 then css = css "bold"
  return (css font[2]"pt" '"'font[1]'", sans-serif')~strip
::method gdiStyle unguarded        -- what a call takes with it
  use arg dc
  sep = self~sep
  pen = self~gdiGet(dc~pen)
  if pen == .nil then pen = .array~of("PEN", 1, "SOLID", "#000000")
  brush = self~gdiGet(dc~brush)
  fill = ""
  if brush \== .nil then fill = brush[2]
  return pen[4] || sep || pen[2] || sep || pen[3] || sep || fill || sep || self~gdiFontCss(dc~font) || sep || -
         dc~textColor || sep || dc~bkMode || sep || dc~bkColor || sep || dc~align
::method gdiCall unguarded         -- one drawing call on a DC; one that answers nothing is queued
  use arg dc, verb, values
  joined = values~makeString("L", self~sep)
  style = self~gdiStyle(dc)
  if "line rect arc pixel flood fillRect text"~caselessWordPos(verb) > 0 then
    if dc~d~live then if self~gdiBatching then if (joined || style)~verify("1d1e"x, "M") == 0 then do
      if self~gdiQueue~add(dc~d~key || "1d"x || dc~id || "1d"x || verb || "1d"x || joined || "1d"x || style) >= 500 then self~gdiFlush
      return 1
    end
  return self~ctlOp(dc~d, dc~id, "gdi", verb, joined, style)
::method gdiInt unguarded
  use arg v
  if v~isA(.String) then if v~datatype("N") then return v~format(, 0) + 0
  return 0

::method dlgext_getWindowDC unguarded
  use arg self_, msg, a
  return self~gdiNewDC(self~gdiTarget(a[1]))
::method winex_getDC unguarded
  use arg self_
  return self~gdiNewDC(self~gdiTargetOf(self_))
::method dlgext_freeWindowDC unguarded
  use arg self_, msg, a
  if a~hasIndex(2) then self~gdiDrop(a[2])
  return 1
::method winex_freeDC unguarded
  use arg self_, msg, a
  self~gdiShow                        -- (the frame drawn on this DC appears now, whole)
  if a~hasIndex(1) then self~gdiDrop(a[1])
  return 1
::method winex_createPen unguarded -- createPen(width, style, colour)
  use arg self_, msg, a
  width = 1
  if a~hasIndex(1) then width = a[1]
  style = self~opt(a, 2)~upper
  if style == "INSIDEFRAME" then style = "NULL"
  if "DASH DOT DASHDOT DASHDOTDOT NULL"~wordPos(style) == 0 then style = "SOLID"
  color = 0
  if a~hasIndex(3) then color = a[3]
  return self~gdiNew(.array~of("PEN", width, style, self~colorOf(color)))
::method winex_createBrush unguarded   -- createBrush(colour, specifier): none of both is the hollow brush
  use arg self_, msg, a
  if \a~hasIndex(1) & \a~hasIndex(2) then return self~gdiNew(.array~of("BRUSH", ""))
  color = 1
  if a~hasIndex(1) then color = a[1]
  css = self~colorOf(color)
  kind = self~opt(a, 2)~upper
  if "UPDIAGONAL DOWNDIAGONAL CROSS DIAGCROSS HORIZONTAL VERTICAL"~wordPos(kind) > 0 then css = "hatch:"kind":"css
  return self~gdiNew(.array~of("BRUSH", css))                  -- a bitmap file as the specifier: the plain colour
::method dlgext_createBrush unguarded
  forward message "winex_createBrush"
::method winex_getSysBrush unguarded
  return self~gdiNew(.array~of("BRUSH", "#f0f0f0"))
::method winex_objectToDC unguarded    -- objectToDC(dc, pen | brush | font): the object it replaces
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 0
  obj = self~gdiGet(a[2])
  if obj \== .nil then if obj~isA(.array) then do
    select
      when obj[1] == "PEN" then do
        old = dc~pen
        dc~pen = a[2]
      end
      when obj[1] == "BRUSH" then do
        old = dc~brush
        dc~brush = a[2]
      end
      otherwise
        old = dc~font
        dc~font = a[2]
    end
    return old
  end
  if self~fontOf(a[2]) == .nil then return 0
  old = dc~font
  dc~font = a[2]
  return old
::method winex_drawLine unguarded      -- drawLine(dc, x, y, x2, y2): without x, y from where the last line ended
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  if a~hasIndex(2) then dc~x = a[2]
  if a~hasIndex(3) then dc~y = a[3]
  self~gdiCall(dc, "line", .array~of(dc~x, dc~y, a[4], a[5]))
  dc~x = a[4]
  dc~y = a[5]
  return 0
::method winex_rectangle unguarded     -- rectangle(dc, left, top, right, bottom, fill): with fill, filled with the brush
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  self~gdiCall(dc, "rect", .array~of(a[2], a[3], a[4], a[5], a~hasIndex(6)))
  dc~x = a[2]
  dc~y = a[3]
  return 0
::method winex_drawArcOrPie unguarded  -- drawArc / drawPie(dc, left, top, right, bottom, startX, startY, endX, endY)
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  v = .array~of(a[2], a[3], a[4], a[5], 0, 0, 0, 0, (msg == "DRAWPIE"), dc~arcDirection)
  do i = 6 to 9
    if a~hasIndex(i) then v[i - 1] = a[i]
  end
  self~gdiCall(dc, "arc", v)
  return 0
::method winex_drawAngleArc unguarded  -- drawAngleArc(dc, moveToX, moveToY, x, y, radius, startAngle, sweepAngle)
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  if a~hasIndex(2) then dc~x = a[2]
  if a~hasIndex(3) then dc~y = a[3]
  parse value self~gdiCall(dc, "angleArc", .array~of(a[4], a[5], a[6], a[7], a[8], dc~x, dc~y)) with endX endY .
  if endX \== "" then do
    dc~x = endX
    dc~y = endY
  end
  return 0
::method winex_getSetArcDirection unguarded
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return ""
  old = dc~arcDirection
  if msg == "SETARCDIRECTION" then do
    if self~opt(a, 2)~upper~abbrev("CL") then dc~arcDirection = "CLOCKWISE"
    else dc~arcDirection = "COUNTERCLOCKWISE"
  end
  return old
::method winex_drawPixel unguarded
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  self~gdiCall(dc, "pixel", .array~of(a[2], a[3], self~colorOf(a[4])))
  return 0
::method winex_getPixel unguarded      -- the colour at x, y as a COLORREF; -1 where nothing was drawn
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return -1
  answer = self~gdiCall(dc, "getPixel", .array~of(a[2], a[3]))
  if answer == "" then return -1
  return answer
::method winex_fillDrawing unguarded   -- fillDrawing(dc, x, y, colour): fill with the brush out to the border of that colour
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  self~gdiCall(dc, "flood", .array~of(a[2], a[3], self~colorOf(a[4])))
  return 0
::method winex_fillRect unguarded      -- fillRect(dc, rect, brush)
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  keep = dc~brush
  if a~hasIndex(3) then if self~gdiGet(a[3]) \== .nil then dc~brush = a[3]
  r = a[2]
  self~gdiCall(dc, "fillRect", .array~of(r~left, r~top, r~right, r~bottom))
  dc~brush = keep
  return 0
::method winex_fontColor unguarded     -- fontColor(colour, dc)
  use arg self_, msg, a
  dc = self~gdiDC(a[2])
  if dc == .nil then return 1
  color = 0
  if a~hasIndex(1) then color = a[1]
  dc~textColor = self~colorOf(color)
  return 0
::method winex_textBkMode unguarded    -- opaqueText(dc), transparentText(dc)
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  if msg == "TRANSPARENTTEXT" then dc~bkMode = "T"
  else dc~bkMode = "O"
  return 0
::method winex_setTextAlign unguarded  -- setTextAlign(dc, words): the words before
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return ""
  old = dc~align
  dc~align = self~opt(a, 2)~upper~space
  if dc~align == "" then dc~align = "LEFT TOP NOUPDATECP"
  return old
::method winex_getTextAlign unguarded
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return ""
  return dc~align
::method winex_getTextExtent unguarded -- getTextExtent(dc, text): a .Size in pixels
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return self~classOf("Size")~new(0, 0)
  parse value self~gdiCall(dc, "extent", .array~of(a[2])) with width height .
  if width == "" then return self~classOf("Size")~new(0, 0)
  return self~classOf("Size")~new(width, height)
::method winex_writeDirect unguarded   -- writeDirect(dc, x, y, text)
  use arg self_, msg, a
  dc = self~gdiDC(a[1])
  if dc == .nil then return 1
  self~gdiCall(dc, "text", .array~of(a[2], a[3], a[4]))
  return 0
/* write(x, y, text, fontName, fontSize, fontStyle, fgColor, bkColor) on a window:
   a DC for this one text. */
::method gdiWrite unguarded
  use arg target, a, at
  handle = self~gdiNewDC(target)
  if handle == 0 then return 1
  dc = self~gdiDC(handle)
  if a~hasIndex(at + 3) | a~hasIndex(at + 4) then do
    name = "MS Shell Dlg"
    if a~hasIndex(at + 3) then name = a[at + 3]
    size = 10
    if a~hasIndex(at + 4) then size = a[at + 4]
    words = self~opt(a, at + 5)~upper
    style = ""
    if words~pos("BOLD") > 0 | words~pos("THICK") > 0 then style = style"B"
    if words~pos("ITALIC") > 0 then style = style"I"
    dc~font = self~newFont(name, size, style)
  end
  words = self~opt(a, at + 5)~upper                 -- as drawFontToDC(): the DC's mode (opaque) unless the style says
  if words~pos("TRANSPARENT") > 0 then dc~bkMode = "T"
  else if words~pos("OPAQUE") > 0 then dc~bkMode = "O"
  if a~hasIndex(at + 6) then if a[at + 6] \== -1 then dc~textColor = self~colorOf(a[at + 6])
  if a~hasIndex(at + 7) then if a[at + 7] \== -1 then dc~bkColor = self~colorOf(a[at + 7])
  self~gdiCall(dc, "text", .array~of(a[at], a[at + 1], a[at + 2]))
  self~gdiDrop(handle)
  return 0
::method winex_write unguarded
  use arg self_, msg, a
  return self~gdiWrite(self~gdiTargetOf(self_), a, 1)
::method dlgext_writeToWindow unguarded
  use arg self_, msg, a
  return self~gdiWrite(self~gdiTarget(a[1]), a, 2)
::method gdiClear unguarded        -- erase what was drawn: all of it, or a rectangle (a .Rect or four numbers from index at)
  use arg target, a, at
  if target == .nil then return 1
  v = .array~of("")
  if a~hasIndex(at) then do
    if a[at]~isA(.String) then v = .array~of(a[at], a[at + 1], a[at + 2], a[at + 3])
    else v = .array~of(a[at]~left, a[at]~top, a[at]~right, a[at]~bottom)
  end
  self~ctlOp(target[1], target[2], "gdi", "clear", v~makeString("L", self~sep), "")
  return 0
::method dlgext_clearRect unguarded
  use arg self_, msg, a
  return self~gdiClear(self~gdiTarget(a[1]), a, 2)
::method dlgext_clearWindowRect unguarded
  use arg self_, msg, a
  return self~gdiClear(self~gdiTarget(a[1]), a, 99)
::method dlgext_clearControlRect unguarded
  use arg self_, msg, a
  return self~gdiClear(.array~of(self_~oodPeer, self~resolveId(self_, a[1])), a, 99)
::method dlgext_getControlRect unguarded   -- the control's rectangle on the screen (here: in the page)
  use arg self_, msg, a
  parse value self~ctlOp(self_~oodPeer, self~resolveId(self_, a[1]), "rect") with left top right bottom .
  if left == "" then return self~classOf("Rect")~new
  return self~classOf("Rect")~new(left, top, right, bottom)

/* connectDraw(id, method, willReply): the method draws the control.  Windows asks
   it to (WM_DRAWITEM) whenever the control must be painted; here it is asked when the
   dialog is shown and when the program redraws the control.
   Its arguments: id, lParam, the control object, itemID, flags, dc, rect, itemData. */
::method en_connectDraw unguarded
  use arg self_, msg, a
  id = 0
  if a~hasIndex(1) then do
    id = self~resolveId(self_, a[1])
    if id < 0 then return -1
  end
  method = "onDraw"
  if a~hasIndex(2) then if a[2] \== "" then method = a[2]
  self_~oodPeer~store["DRAW" id] = method
  return 0
::method gdiPaint unguarded        -- ask the draw method of one control, if there is one
  use arg d, id, erase = .true
  if \d~live then return
  method = d~store["DRAW" id]
  if method == .nil then method = d~store["DRAW" 0]
  if method == .nil then return
  if self~ctlOp(d, id, "exists") \== 1 then return
  self~ctlOp(d, id, "gdi", "ownerDraw", "", "")
  if erase then self~ctlOp(d, id, "gdi", "clear", "", "")
  handle = self~gdiNewDC(.array~of(d, id))
  parse value self~ctlOp(d, id, "gdi", "size", "", "") with width height .
  if width == "" then return
  dlg = d~rexxSelf
  control = dlg~newControl(id)
  if control == .nil | control == 0 then control = dlg
  self~invoke(dlg, method, .array~of(id, 0, control, 0, "", handle, self~classOf("Rect")~new(0, 0, width, height), .nil))
  self~gdiDrop(handle)
::method gdiPaintAll unguarded     -- every control that has a draw method
  use arg d
  if d~store == .nil then return
  do name over d~store~allIndexes
    if \name~isA(.String) then iterate
    if name~word(1) \== "DRAW" then iterate
    if name~word(2) == 0 then iterate
    self~gdiPaint(d, name~word(2))
  end
::method dlgext_redrawControl unguarded    -- redrawControl(id, erase)
  use arg self_, msg, a
  erase = .false
  if a~hasIndex(2) then erase = (a[2] == .true)
  self~gdiPaint(self_~oodPeer, self~resolveId(self_, a[1]), erase)
  return 0
::method dlgext_drawButton unguarded
  use arg self_, msg, a
  self~gdiPaint(self_~oodPeer, self~resolveId(self_, a[1]), .true)
  return 0
::method gdiRedraw unguarded
  use arg target, erase
  if target == .nil then return 1
  if target[2] == 0 then do
    if erase then self~ctlOp(target[1], 0, "gdi", "clear", "", "")
    self~gdiPaintAll(target[1])
  end
  else self~gdiPaint(target[1], target[2], erase)
  return 0
::method dlgext_redrawWindowRect unguarded -- redrawWindowRect(hwnd, erase)
  use arg self_, msg, a
  erase = .false
  if a~hasIndex(2) then erase = (a[2] == .true)
  if a~hasIndex(1) then return self~gdiRedraw(self~gdiTarget(a[1]), erase)
  return self~gdiRedraw(.array~of(self_~oodPeer, 0), erase)
::method dlgext_redrawRect unguarded       -- redrawRect(hwnd, left, top, right, bottom, erase)
  use arg self_, msg, a
  erase = .false
  if a~hasIndex(6) then erase = (a[6] == .true)
  if a~hasIndex(1) then return self~gdiRedraw(self~gdiTarget(a[1]), erase)
  return self~gdiRedraw(.array~of(self_~oodPeer, 0), erase)


/* ---- The Mouse class ----
   .Mouse~new(dialog | control).  Its events come from the page's pointer events
   (oodialog-web.js, mouseSub).  The method is invoked on the dialog, as ooDialog does:
     (keyState, point, mouse)          the buttons, MOUSEMOVE, MOUSEHOVER; point in the window's client area
     (keyState, point, mouse, delta)   MOUSEWHEEL; point in the page
     (mouse)                           MOUSELEAVE
   The page cannot move or confine the pointer: setCursorPos and clipCursor do nothing. */
::method mouse_init unguarded
  use arg self_, msg, a
  owner = a[1]
  if \owner~hasMethod("oodPeer") then raise syntax 93.900 array("the owner of a Mouse must be a dialog or a dialog control")
  target = self~gdiTargetOf(owner)
  p = .directory~new
  p~owner = owner
  p~d = target[1]
  p~id = target[2]
  self_~oodPeer = p
  return 0
::method mouseNames unguarded      -- the events and the methods they go to when none is named
  names = .directory~new
  events = "MOUSEMOVE MOUSEWHEEL MOUSELEAVE MOUSEHOVER LBUTTONDOWN LBUTTONUP LBUTTONDBLCLK MBUTTONDOWN MBUTTONUP" -
           "MBUTTONDBLCLK RBUTTONDOWN RBUTTONUP RBUTTONDBLCLK CAPTURECHANGED NCMOUSELEAVE NCMOUSEHOVER"
  methods = "onMouseMove onMouseWheel onMouseLeave onMouseHover onLButtonDown onLButtonUp onLButtonDblClk onMButtonDown onMButtonUp" -
            "onMButtonDblClk onRButtonDown onRButtonUp onRButtonDblClk onCaptureChanged onNcMouseLeave onNcMouseHover"
  do i = 1 to events~words
    names[events~word(i)] = methods~word(i)
  end
  return names
::method mouse_connectEvent unguarded  -- connectEvent(event, method, willReply, opts)
  use arg self_, msg, a
  p = self_~oodPeer
  event = self~opt(a, 1)~upper
  names = self~mouseNames
  if \names~hasIndex(event) then raise syntax 93.900 array("connectEvent: """a[1]""" is not a mouse event")
  method = names[event]
  if a~hasIndex(2) then if a[2] \== "" then method = a[2]
  toDialog = (self~opt(a, 4)~upper == "SENDTODLG")
  p~d~store["MOUSE" p~id event] = .array~of(method, self_, toDialog)
  if p~d~live then self~ctlOp(p~d, p~id, "mouseSub", event)
  return .true
::method mouseEvent unguarded
  use arg key, id, event, extra
  d = self~dialogOf(key)
  if d == .nil then return
  entry = d~store["MOUSE" id event]
  if entry == .nil then return
  if entry[3] then do                 -- SENDTODLG: the control hands the event to its dialog
    entry = d~store["MOUSE" 0 event]
    if entry == .nil then return
  end
  parse var extra state x y delta .
  state = state~translate(" ", ",")
  point = self~classOf("Point")~new(x, y)
  select
    when event == "MOUSELEAVE" | event == "NCMOUSELEAVE" then args = .array~of(entry[2])
    when event == "MOUSEWHEEL" then args = .array~of(state, point, entry[2], delta)
    otherwise args = .array~of(state, point, entry[2])
  end
  self~invoke(d~rexxSelf, entry[1], args)
::method mouseHandle unguarded     -- "key id" of the page as a window handle; 0 for none
  use arg answer
  parse var answer key id .
  if key == "" then return 0
  return "0x"d2x(key * 65536 + id)~right(16, "0")
::method mouse_capture unguarded   -- capture: the window that had the mouse before, 0 if none
  use arg self_
  p = self_~oodPeer
  if \p~d~live then return 0
  return self~mouseHandle(self~ctlOp(p~d, p~id, "mouse", "capture"))
::method mouse_get_release_capture unguarded
  use arg self_, msg
  p = self_~oodPeer
  if \p~d~live then return 0
  if msg == "RELEASECAPTURE" then do
    self~ctlOp(p~d, p~id, "mouse", "release")
    return 0
  end
  return self~mouseHandle(self~ctlOp(p~d, p~id, "mouse", "getCapture"))
::method mousePageState unguarded  -- x, y and the buttons now (bit 1 left, 2 right, 4 middle)
  use arg self_
  p = self_~oodPeer
  if \p~d~live then return "0 0 0"
  answer = self~ctlOp(p~d, p~id, "mouse", "state")
  if answer == "" then return "0 0 0"
  return answer
::method mouse_getCursorPos unguarded  -- a .Point in the page
  use arg self_
  parse value self~mousePageState(self_) with x y .
  return self~classOf("Point")~new(x, y)
::method mouse_isButtonDown unguarded  -- isButtonDown(LEFT | RIGHT | MIDDLE)
  use arg self_, msg, a
  parse value self~mousePageState(self_) with . . buttons
  which = self~opt(a, 1)~upper
  if which == "" then which = "LEFT"
  bit = 1
  if which~abbrev("R") then bit = 2
  if which~abbrev("M") then bit = 4
  return (buttons // (bit * 2) >= bit)
/* dragDetect(point): Windows waits until the left button is released (.false) or the
   pointer has moved a few pixels (.true).  The same here, in steps of 20 ms. */
::method mouse_dragDetect unguarded
  use arg self_
  parse value self~mousePageState(self_) with startX startY buttons
  if buttons // 2 == 0 then return .false
  do 250
    call SysSleep 0.02
    parse value self~mousePageState(self_) with x y buttons
    if buttons // 2 == 0 then return .false
    if abs(x - startX) > 4 | abs(y - startY) > 4 then return .true
  end
  return .false
::method mouseCursor unguarded     -- a cursor handle for a CSS cursor name or a cursor file's key
  expose cursors
  use arg css
  if \var("CURSORS") then cursors = .directory~new
  handle = self~gdiNew(.array~of("CURSOR", css))
  return handle
::method mouse_loadCursor_cls unguarded     -- .Mouse~loadCursor(name)
  use arg self_, msg, a
  names = "APPSTARTING ARROW CROSS HAND HELP IBEAM NO SIZEALL SIZENESW SIZENS SIZENWSE SIZEWE UPARROW WAIT"
  css = "progress default crosshair pointer help text not-allowed move nesw-resize ns-resize nwse-resize ew-resize default wait"
  at = names~wordPos(self~opt(a, 1)~upper)
  if at == 0 then return 0
  return self~mouseCursor(css~word(at))
::method mouse_loadCursorFromFile_cls unguarded
  use arg self_, msg, a
  key = self~imageKey(a[1])
  if key == "" then return 0
  return self~mouseCursor(key)
::method mouse_setCursor unguarded -- setCursor(handle), arrow, appStarting, cross, no, wait: the cursor before
  use arg self_, msg, a
  p = self_~oodPeer
  select
    when msg == "SETCURSOR" then do
      entry = self~gdiGet(a[1])
      css = "default"
      if entry \== .nil then if entry~isA(.array) then if entry[1] == "CURSOR" then css = entry[2]
    end
    when msg == "APPSTARTING" then css = "progress"
    when msg == "CROSS" then css = "crosshair"
    when msg == "NO" then css = "not-allowed"
    when msg == "WAIT" then css = "wait"
    otherwise css = "default"
  end
  if \p~d~live then return 0
  old = self~ctlOp(p~d, p~id, "mouse", "cursor", css)
  if old == "" then old = "default"
  return self~mouseCursor(old)
::method mouse_restoreCursor unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  css = "default"
  if a~hasIndex(1) then do
    entry = self~gdiGet(a[1])
    if entry \== .nil then if entry~isA(.array) then if entry[1] == "CURSOR" then css = entry[2]
  end
  if p~d~live then self~ctlOp(p~d, p~id, "mouse", "cursor", css)
  return 0
::method mouse_trackEvent unguarded    -- hover and leave are always produced once connected
  return .true
::method mouse_doubleClickTime_cls unguarded
  return 500
::method mouse_setDoubleClickTime_cls unguarded
  return .true
::method mouse_swapButton_cls unguarded
  return .false
::method mouse_setCursorPos unguarded
  return .false
::method mouse_clipCursor unguarded
  return 1
::method mouse_releaseClipCursor unguarded
  return 0
::method mouse_getClipCursor unguarded
  use arg self_, msg, a
  return 1
::method mouse_showCursor unguarded
  return 0


/* ---- ResizingAdmin (oodResizableDialog.cpp) ----
   A dialog class that inherits ResizingAdmin can be resized, and its controls follow.
   defineSizing is called at the end of the dialog's init; there the program says how
   each edge of a control is pinned.  The page does the arithmetic (raLayout). */
::method raSetup unguarded
  use arg self_
  d = self_~oodPeer
  ra = .directory~new
  ra~def = .array~of(.array~of("P", "LEFT", 0), .array~of("P", "TOP", 0), .array~of("P", "RIGHT", 0), .array~of("P", "BOTTOM", 0))
  ra~ctrls = .array~new            -- in the order the program names them: id, then the four edges
  ra~min = "initial"
  ra~max = .nil
  ra~ended = .nil
  ra~tabs = .array~new             -- pagedTab: rows of tab id and the pages' dialog IDs
  ra~defined = .false
  d~store["RA"] = ra
  self_~constDir["IDC_DEFAULT_PINTO_WINDOW"] = 0
  self_~initResizing(.nil)
  self_~defineSizing
  ra~defined = .true
::method raState unguarded
  use arg self_
  ra = self_~oodPeer~store["RA"]
  if ra == .nil then raise syntax 93.900 array("this dialog does not inherit ResizingAdmin")
  return ra
::method raEdge unguarded          -- (pinType, pinToEdge, pinToID) checked, for the side 1 left 2 top 3 right 4 bottom
  use arg self_, side, how, which, pinTo
  how = how~upper
  which = which~upper
  select
    when how == "PROPORTIONAL" then type = "P"
    when how == "STATIONARY" then type = "S"
    when how == "MYLEFT" & side == 3 then type = "ML"
    when how == "MYTOP" & side == 4 then type = "MT"
    otherwise raise syntax 93.900 array('the pin type "'how'" is not valid for this edge; use PROPORTIONAL or STATIONARY (MYLEFT for a right edge, MYTOP for a bottom edge)')
  end
  if "LEFT TOP RIGHT BOTTOM XCENTER YCENTER"~wordPos(which) == 0 then raise syntax 93.900 array('"'which'" is not an edge; use LEFT, TOP, RIGHT, BOTTOM, XCENTER or YCENTER')
  id = 0
  if pinTo \== .nil then do
    id = self~resolveId(self_, pinTo)
    if id < 0 then raise syntax 93.900 array("the pin-to ID" pinTo "cannot be resolved")
  end
  return .array~of(type, which, id)
::method raEdgeOf unguarded        -- an edge given as an array (pinType, pinToEdge [, pinToID])
  use arg self_, side, spec
  pinTo = .nil
  if spec~hasIndex(3) then pinTo = spec[3]
  return self~raEdge(self_, side, spec[1], spec[2], pinTo)
::method raControl unguarded       -- the record of a control, made with the default edges when first named
  use arg self_, rxID
  ra = self~raState(self_)
  id = self~resolveId(self_, rxID)
  if id < 1 then raise syntax 93.900 array("the control ID" rxID "cannot be resolved")
  do row over ra~ctrls
    if row[1] == id then return row
  end
  row = .array~of(id, ra~def[1], ra~def[2], ra~def[3], ra~def[4])
  ra~ctrls~append(row)
  return row
::method ra_initResizing unguarded
  return 0
::method ra_controlSide unguarded  -- controlLeft / Top / Right / Bottom(id, howPinned, whichEdge, pinToID)
  use arg self_, msg, a
  side = "CONTROLLEFT CONTROLTOP CONTROLRIGHT CONTROLBOTTOM"~wordPos(msg)
  row = self~raControl(self_, a[1])
  pinTo = .nil
  if a~hasIndex(4) then pinTo = a[4]
  row[side + 1] = self~raEdge(self_, side, a[2], a[3], pinTo)
  return 0
::method ra_controlSizing unguarded    -- controlSizing(id, left, top, right, bottom): an omitted edge keeps the default
  use arg self_, msg, a
  row = self~raControl(self_, a[1])
  do side = 1 to 4
    if a~hasIndex(side + 1) then row[side + 1] = self~raEdgeOf(self_, side, a[side + 1])
  end
  return 0
::method ra_useDefaultSizing unguarded
  use arg self_, msg, a
  self~raControl(self_, a[1])
  return 0
::method ra_defaultSide unguarded  -- defaultLeft / Top / Right / Bottom(howPinned, whichEdge, pinToID)
  use arg self_, msg, a
  side = "DEFAULTLEFT DEFAULTTOP DEFAULTRIGHT DEFAULTBOTTOM"~wordPos(msg)
  pinTo = .nil
  if a~hasIndex(3) then pinTo = a[3]
  self~raState(self_)~def[side] = self~raEdge(self_, side, a[1], a[2], pinTo)
  return 0
::method ra_defaultSizing unguarded
  use arg self_, msg, a
  ra = self~raState(self_)
  do side = 1 to 4
    if a~hasIndex(side) then ra~def[side] = self~raEdgeOf(self_, side, a[side])
  end
  return 0
::method raSizeJson unguarded      -- a size limit for the page: "initial", null or [w, h]
  use arg limit
  if limit == .nil then return "null"
  if limit == "initial" then return '"initial"'
  return "["limit~width","limit~height"]"
::method raSpec unguarded          -- the whole definition as JSON for the page
  use arg d
  ra = d~store["RA"]
  json = '{"def":'self~raEdgesJson(ra~def)',"ctrls":['
  first = .true
  do row over ra~ctrls
    if \first then json = json","
    first = .false
    json = json"["row[1]","self~raEdgesJson(.array~of(row[2], row[3], row[4], row[5]))~substr(2)
  end
  json = json'],"min":'self~raSizeJson(ra~min)',"max":'self~raSizeJson(ra~max)',"ended":'
  if ra~ended == .nil then json = json"0}"
  else json = json"1}"
  return json
::method raEdgesJson unguarded
  use arg edges
  json = "["
  do i = 1 to edges~items
    if i > 1 then json = json","
    json = json'["'edges[i][1]'","'edges[i][2]'",'edges[i][3]']'
  end
  return json"]"
::method raLimits unguarded
  use arg self_
  d = self_~oodPeer
  ra = self~raState(self_)
  if d~live then self~ctlOp(d, 0, "ra.limits", self~raSizeJson(ra~min), self~raSizeJson(ra~max))
::method ra_minSize unguarded
  use arg self_
  limit = self~raState(self_)~min
  if limit == "initial" then return .nil
  return limit
::method ra_maxSize unguarded
  use arg self_
  return self~raState(self_)~max
::method ra_setMinSize unguarded   -- a .Size in pixels
  use arg self_, msg, a
  self~raState(self_)~min = a[1]
  self~raLimits(self_)
  return 0
::method ra_setMaxSize unguarded
  use arg self_, msg, a
  self~raState(self_)~max = a[1]
  self~raLimits(self_)
  return 0
::method ra_noMinSize unguarded
  use arg self_
  self~raState(self_)~min = .nil
  self~raLimits(self_)
  return 0
::method ra_noMaxSize unguarded
  use arg self_
  self~raState(self_)~max = .nil
  self~raLimits(self_)
  return 0
::method ra_wantSizeEnded unguarded    -- wantSizeEnded(method, willReply): the method is invoked when the user stops sizing
  use arg self_, msg, a
  method = "onSizeEnded"
  if a~hasIndex(1) then if a[1] \== "" then method = a[1]
  self~raState(self_)~ended = method
  self_~oodPeer~wmTable~append(.array~of("RASIZEENDED", method))
  return .true
/* pagedTab(tabID, dlgIDs): the ControlDialogs with these dlgID values are pages of that tab
   control.  When the tab control changes size, each page takes its display area. */
::method ra_pagedTab unguarded
  use arg self_, msg, a
  ra = self~raState(self_)
  if ra~defined == .true then raise syntax 93.900 array("pagedTab can only be invoked during the defineSizing method")
  tabId = self~resolveId(self_, a[1])
  if tabId < 1 then return -1
  if \a~hasIndex(2) then raise syntax 93.903 array(2)
  if \a[2]~isA(.Array) then raise syntax 93.948 array(2, "Array")
  if ra~tabs~items >= 4 then raise syntax 93.900 array("the number of paged tabs has reached the maximum (4)")
  ids = .array~new
  do id over a[2]
    ids~append(self~resolveId(self_, id))
  end
  ra~tabs~append(.array~of(tabId, ids))
  return 0
::method raPage unguarded          -- a ControlDialog went live in its owner: is it a page of a paged tab?
  use arg self_
  d = self_~oodPeer
  if d~ownerDialog == .nil then return
  od = d~ownerDialog~oodPeer
  ra = od~store["RA"]
  if ra == .nil then return
  do row over ra~tabs
    if row[2]~hasItem(self_~dlgID) then self~ctlOp(od, row[1], "ra.page", d~key)
  end

::method winex_deleteObject unguarded
  return 0
::method winex_deleteFont unguarded
  return 0
::method e_style unguarded         -- addStyle, removeStyle, replaceStyle of an edit control: not applied yet
  return 0
::method ud_getAcceleration unguarded   -- a new array of new directories each time, as upstream's
  use arg self_
  p = self_~oodPeer
  kept = p~dlg~store[p~id "UDACCEL"]
  answer = .array~new
  if kept == .nil then pairs = .array~of("0 1", "2 5", "5 20")
  else do
    pairs = .array~new
    do d over kept
      pairs~append(d["SECONDS"] d["INCREMENT"])
    end
  end
  do pair over pairs
    d = .directory~new
    d~seconds = pair~word(1)
    d~increment = pair~word(2)
    answer~append(d)
  end
  return answer
::method cb_setFullColor unguarded
  use arg self_, msg, a
  self~op(self_, "color", self~colorOf(self~argOr(a, 1)), self~colorOf(self~argOr(a, 2)))
  return .true
::method cb_removeFullColor unguarded
  return .true
::method cb_setCue unguarded
  use arg self_, msg, a
  self~op(self_, "cue", a[1])
  return 0
::method dlgext_scrollText unguarded -- scrollText(control, text ...): the text is shown, not scrolled
  use arg self_, msg, a
  target = a[1]
  if \target~isA(.String) then target = target~hwnd
  id = self~number(target) // 65536
  if \target~left(2)~caselessEquals("0x") then id = self~resolveId(self_, target)
  self~ctlOp(self_~oodPeer, id, "setText", self~opt(a, 2))
  return 0

/*---- more small ones ------------------------------------------------------------------------------*/
::method wb_screenClient unguarded -- screen2client, client2screen: a Point or Rect converted in place
  use arg self_, msg, a
  t = self~target(self_)
  parse value self~ctlOp(t[1], 0, "origin") with left top k .
  if left == "" then return .false
  if \datatype(k, "N") then k = 1
  if k <= 0 then k = 1
  if t[2] \== 0 then do
    parse value self~op(self_, "rect") with left top .
  end
  obj = a[1]
  -- a dialog scaled down to fit the window (k < 1): its own pixels are k screen pixels (v0.38.2)
  if msg == "SCREEN2CLIENT" then do
    if obj~hasMethod("RIGHT") then do
      obj~left = ((obj~left - left) / k)~format(, 0)
      obj~right = ((obj~right - left) / k)~format(, 0)
      obj~top = ((obj~top - top) / k)~format(, 0)
      obj~bottom = ((obj~bottom - top) / k)~format(, 0)
    end
    else do
      obj~x = ((obj~x - left) / k)~format(, 0)
      obj~y = ((obj~y - top) / k)~format(, 0)
    end
    return .true
  end
  if obj~hasMethod("RIGHT") then do
    obj~left = (left + obj~left * k)~format(, 0)
    obj~right = (left + obj~right * k)~format(, 0)
    obj~top = (top + obj~top * k)~format(, 0)
    obj~bottom = (top + obj~bottom * k)~format(, 0)
  end
  else do
    obj~x = (left + obj~x * k)~format(, 0)
    obj~y = (top + obj~y * k)~format(, 0)
  end
  return .true
::method pbdlg_backgroundBitmap unguarded    -- backgroundBitmap(file, opts): the dialog's background picture
  use arg self_, msg, a
  key = self~imageKey(a[1])
  if key == "" then return 1
  self~ctlOpWhenLive(self_~oodPeer, 0, "backdrop", key, self~opt(a, 2)~upper)
  return 0
::method cb_setItemHeight unguarded
  return 0
::method cb_addDirectory unguarded
  forward message "lb_addDirectory"
::method bc_setStyle unguarded
  return ""
::method dlgext_setBitmapPosition unguarded -- setBitmapPosition(id, x, y | point): where the button's bitmap is drawn
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  if \a~hasIndex(2) then return 1
  if a[2]~isA(.String) then do
    x = a[2]
    y = 0
    if a~hasIndex(3) then y = a[3]
  end
  else do
    x = a[2]~x
    y = a[2]~y
  end
  self_~oodPeer~store["BMPPOS" id] = .array~of(x, y)
  self~ctlOpWhenLive(self_~oodPeer, id, "bitmapPos", x, y)
  return 0
::method dlgext_getBitmapPosition unguarded -- getBitmapPosition(id, point): the point is filled in
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return .false
  pos = self_~oodPeer~store["BMPPOS" id]
  if pos == .nil then pos = .array~of(0, 0)
  if a~hasIndex(2) then do
    a[2]~x = pos[1]
    a[2]~y = pos[2]
  end
  return .true
::method imageSize unguarded       -- width and height of an image known to the page, from the file's header; .nil if unknown
  use arg key
  if key == "" then return .nil
  if key~left(4) == "res:" then return self~resImageSize(key)
  if \SysIsFile(key) then return .nil
  stream = .stream~new(key)
  if stream~open("READ") \== "READY:" then return .nil
  head = stream~charIn(1, 32)
  stream~close
  if head~left(2) == "BM" then return .array~of(self~le32(head~substr(19, 4)), self~le32(head~substr(23, 4))~abs)
  if head~substr(2, 3) == "PNG" then return .array~of(head~substr(17, 4)~c2x~x2d, head~substr(21, 4)~c2x~x2d)
  if head~left(3) == "GIF" then return .array~of(self~le32(head~substr(7, 2)), self~le32(head~substr(9, 2)))
  return .nil
::method le32 unguarded            -- a little-endian number of up to four bytes (signed when four)
  use arg bytes
  v = bytes~reverse~c2x~x2d
  if bytes~length == 4 then if v > 2147483647 then v = v - 4294967296
  return v
::method dlgext_getBitmapSize unguarded     -- getBitmapSize(id), getBitmapSizeX(id), getBitmapSizeY(id)
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  size = self~imageSize(self_~oodPeer~store["BMP" id])
  if size == .nil then return -1
  if msg == "GETBITMAPSIZEX" then return size[1]
  if msg == "GETBITMAPSIZEY" then return size[2]
  return self~classOf("Size")~new(size[1], size[2])
::method dlgext_drawBitmap unguarded        -- drawBitmap(hwnd, id, x, y, xSource, ySource, width, height): onto the button
  use arg self_, msg, a
  id = self~resolveId(self_, a[2])
  if id < 1 then return -1
  d = self_~oodPeer
  key = d~store["BMP" id]
  if key == .nil then return 1
  v = .array~of(key, 0, 0, 0, 0, 0, 0)
  do i = 3 to 8
    if a~hasIndex(i) then v[i - 1] = a[i]
  end
  self~ctlOp(d, id, "gdi", "image", v~makeString("L", self~sep), "")
  return 0
::method dlgext_resizeMoveControl unguarded -- resizeControl(id, width, height | size, opts), moveControl(id, x, y | point, opts): pixels
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  if \a~hasIndex(2) then return 1
  if a[2]~isA(.String) then do
    first = a[2]
    second = 0
    if a~hasIndex(3) then second = a[3]
  end
  else if msg~left(1) == "R" then do
    first = a[2]~width
    second = a[2]~height
  end
  else do
    first = a[2]~x
    second = a[2]~y
  end
  if msg~left(1) == "R" then self~ctlOp(self_~oodPeer, id, "size", first, second)
  else self~ctlOp(self_~oodPeer, id, "move", first, second)
  return 0
::method dlgext_scrollButton unguarded      -- scrollButton(id, dx, dy, left, top, right, bottom): that part of what is drawn on the button moves
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return 1
  v = .array~of(a[2], a[3], a[4], a[5], a[6], a[7])
  self~ctlOp(self_~oodPeer, id, "gdi", "scroll", v~makeString("L", self~sep), "")
  return 0
::method winex_scroll unguarded    -- scroll(dx, dy | size): what is drawn on the window moves
  use arg self_, msg, a
  if \a~hasIndex(1) then return 1
  if a[1]~isA(.String) then do
    dx = a[1]
    dy = 0
    if a~hasIndex(2) then dy = a[2]
  end
  else do
    dx = a[1]~width
    dy = a[1]~height
  end
  target = self~gdiTargetOf(self_)
  self~ctlOp(target[1], target[2], "gdi", "scroll", dx || self~sep || dy, "")
  return 0
::method dlgutil_getGuid_cls unguarded
  hex = ""
  do 32
    hex = hex || "0123456789ABCDEF"~subChar(random(1, 16))
  end
  return hex~left(8)"-"hex~substr(9, 4)"-"hex~substr(13, 4)"-"hex~substr(17, 4)"-"hex~substr(21)
::method spi_getWorkArea_cls unguarded
  parse value self~web~screen with w h
  return .Rect~new(0, 0, w, h)
::method wb_sendWinHandleMsg unguarded
  use arg self_, msg, a
  answer = self~wb_sendWinIntMsg(self_, msg, a)
  return "0x"d2x(answer~abs)~right(16, "0")
::method notProduced unguarded     -- an event family this layer accepts and never sends
  use arg what, a
  say "ooDialog/WASM:" what "event" self~opt(a, 2) "is connected but is not produced yet"
  return 0
::method en_connectMonthCalendarEvent unguarded
  use arg self_, msg, a
  return self~connectNotify(self_, a, "GETDAYSTATE GETDAYSTATE SELCHANGE SELCHANGE SELECT SELECT RELEASED RELEASED VIEWCHANGE VIEWCHANGE")

/* connectToolBarEvent, connectReBarEvent (v0.42.0).  Upstream's keyword tables (keyword2tbn,
   keyword2rbn), its answers (.true; an unknown keyword is an error), and its dispatch
   (processTBN, processRBN): a keyword those never invoke is accepted and never sent, as on
   Windows.  Of the rest, one the page does not produce says so. */
::method barConnect unguarded
  use arg self_, a, keywords, never, map, notYet, what
  keyword = a[2]~strip~upper
  if keywords~wordPos(keyword) == 0 then raise syntax 93.915 array(2, keywords~changeStr(" ", ", "), a[2])
  if never~wordPos(keyword) > 0 then return .true
  if notYet~wordPos(keyword) > 0 then do
    say "ooDialog/WASM: the" what "event" keyword "is connected but is not produced yet"
    return .true
  end
  if self~connectNotify(self_, a, map) == -1 then return .false
  return .true
::method en_connectReBarEvent unguarded
  use arg self_, msg, a
  keywords = "NCHITTEST RELEASEDCAPTURE AUTOBREAK AUTOSIZE BEGINDRAG CHEVRONPUSHED CHILDSIZE DELETEDBAND" -
             "DELETINGBAND ENDDRAG GETOBJECT HEIGHTCHANGE LAYOUTCHANGED MINMAX SPLITTERDRAG"
  never = "AUTOSIZE BEGINDRAG CHEVRONPUSHED CHILDSIZE DELETEDBAND DELETINGBAND ENDDRAG GETOBJECT HEIGHTCHANGE LAYOUTCHANGED MINMAX SPLITTERDRAG"
  return self~barConnect(self_, a, keywords, never, "NCHITTEST NCHITTEST RELEASEDCAPTURE RELEASED", "AUTOBREAK", "re-bar")
::method en_connectToolBarEvent unguarded   -- (a button's click is also a command: connectButtonEvent)
  use arg self_, msg, a
  keywords = "CHAR CLICK DBLCLK KEYDOWN LDOWN RCLICK RDBLCLK RELEASEDCAPTURE TOOLTIPSCREATED BEGINADJUST BEGINDRAG" -
             "CUSTHELP DELETINGBUTTON DRAGOUT DRAGOVER DROPDOWN DUPACCELERATOR ENDADJUST ENDDRAG GETBUTTONINFO" -
             "GETDISPINFO GETINFOTIP GETOBJECT HOTITEMCHANGE INITCUSTOMIZE MAPACCELERATOR QUERYDELETE QUERYINSERT" -
             "RESET RESTORE SAVE TOOLBARCHANGE WRAPACCELERATOR WRAPHOTITEM"
  -- DBLCLK: processTBN has it, but the tool bar sends no NM_DBLCLK (Wine's toolbar.c; there the second
  -- click of a double click is a click).
  never = "CHAR DBLCLK KEYDOWN LDOWN TOOLTIPSCREATED BEGINDRAG DRAGOUT DRAGOVER DROPDOWN DUPACCELERATOR ENDDRAG" -
          "GETDISPINFO GETINFOTIP GETOBJECT HOTITEMCHANGE MAPACCELERATOR RESET RESTORE SAVE WRAPACCELERATOR WRAPHOTITEM"
  map = "CLICK TBCLICK RCLICK TBRCLICK RDBLCLK TBRDBLCLK RELEASEDCAPTURE RELEASED" -
        "BEGINADJUST BEGINADJUST ENDADJUST ENDADJUST CUSTHELP CUSTHELP DELETINGBUTTON DELETINGBUTTON" -
        "GETBUTTONINFO GETBUTTONINFO INITCUSTOMIZE INITCUSTOMIZE QUERYDELETE QUERYDELETE QUERYINSERT QUERYINSERT" -
        "TOOLBARCHANGE TOOLBARCHANGE"
  return self~barConnect(self_, a, keywords, never, map, "", "tool bar")
::method en_connectStatusBarEvent unguarded   -- (v0.41.0)
  use arg self_, msg, a
  return self~connectNotify(self_, a, "CLICK SBCLICK DBLCLK SBDBLCLK RCLICK SBRCLICK RDBLCLK SBRDBLCLK SIMPLEMODECHANGE SIMPLEMODECHANGE")
/* ScrollBar (oodControl.cpp, oodMessaging.cpp).  The position is the program's: it changes
   only by setPos.  An event's method gets (wParam, lParam): wParam is the code in its low
   word and the thumb's position in its high word, lParam is the scroll bar's handle.  The
   ScrollBar class's determinePosition works on that. */
::method sbCodes unguarded         -- an event keyword as its SB_ code; "" if unknown
  use arg event
  names = "UP 0 LINEUP 0 LINELEFT 0 DOWN 1 LINEDOWN 1 LINERIGHT 1 PAGEUP 2 PAGELEFT 2 PAGEDOWN 3 PAGERIGHT 3 POSITION 4 DRAG 5 TOP 6 LEFT 6 BOTTOM 7 RIGHT 7 ENDSCROLL 8"
  at = names~wordPos(event~upper)
  if at == 0 then return ""
  return names~word(at + 1)
::method sbTable unguarded
  use arg d, id
  table = d~store["SB" id]
  if table == .nil then do
    table = .table~new
    d~store["SB" id] = table
  end
  return table
::method en_connectScrollBarEvent unguarded    -- connectScrollBarEvent(id, event, method, willReply)
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  code = self~sbCodes(self~opt(a, 2))
  if code == "" then return 1
  method = "on"self~opt(a, 2)
  if a~hasIndex(3) then if a[3] \== "" then method = a[3]
  self~sbTable(self_~oodPeer, id)[code] = method
  return 0
::method sbStart unguarded         -- the range and position given with a connection
  use arg self_, id, a, at
  d = self_~oodPeer
  if a~hasIndex(at) & a~hasIndex(at + 1) then self~ctlOpWhenLive(d, id, "sb.range", a[at], a[at + 1])
  if a~hasIndex(at + 2) then self~ctlOpWhenLive(d, id, "sb.pos", a[at + 2])
::method en_connectAllSBEvents unguarded       -- connectAllSBEvents(id, method, min, max, pos, willReply)
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  table = self~sbTable(self_~oodPeer, id)
  do code = 0 to 8
    table[code] = a[2]
  end
  self~sbStart(self_, id, a, 3)
  return 0
/* connectEachSBEvent(id, methUp, methDown, methPos, min, max, pos, methPgUp, methPgDown,
   methTop, methBottom, methTrack, methEndScroll, willReply) */
::method en_connectEachSBEvent unguarded
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  table = self~sbTable(self_~oodPeer, id)
  table[0] = a[2]
  table[1] = a[3]
  places = .array~of(.array~of(4, 4), .array~of(8, 2), .array~of(9, 3), .array~of(10, 6), .array~of(11, 7), .array~of(12, 5), .array~of(13, 8))
  do place over places
    if a~hasIndex(place[1]) then if a[place[1]] \== "" then table[place[2]] = a[place[1]]
  end
  self~sbStart(self_, id, a, 5)
  return 0
::method sbEvent unguarded
  use arg key, id, code, pos
  d = self~dialogOf(key)
  if d == .nil then return
  table = d~store["SB" id]
  if table == .nil then return
  method = table[code]
  if method == .nil then return
  if \pos~datatype("W") then pos = 0
  self~invoke(d~rexxSelf, method, .array~of(pos * 65536 + code, "0x"d2x(key * 65536 + id)~right(16, "0")))
::method sb_getPosition unguarded
  use arg self_
  if \self_~oodPeer~dlg~live then return 0
  return self~op(self_, "sb.getPos")
::method sb_setPosition unguarded
  use arg self_, msg, a
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "sb.pos", a[1])
  return .true
::method sb_getRange unguarded     -- a directory with min and max
  use arg self_
  parse value self~op(self_, "sb.getRange") with low high .
  range = .directory~new
  range~min = low
  range~max = high
  return range
::method sb_setRange unguarded
  use arg self_, msg, a
  self~ctlOpWhenLive(self_~oodPeer~dlg, self_~oodPeer~id, "sb.range", a[1], a[2])
  return .true
::method dyndlg_createScrollBar unguarded  -- createScrollBar(id, x, y, cx, cy, options): VERTICAL or HORIZONTAL
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  self~addItem(self_, "SCROLLBAR", id, a[2], a[3], a[4], a[5], self~opt(a, 6), "")
  return 0
::method winex_getScrollPos unguarded  -- hScrollPos, vScrollPos: how far the window's own content is scrolled, in pixels
  use arg self_, msg
  return self~winOpOf(self_, "scrollPos", msg~left(1), "")
::method winex_setScrollPos unguarded  -- answers the position before
  use arg self_, msg, a
  return self~winOpOf(self_, "scrollPos", msg~substr(4, 1), a[1])
::method winOpOf unguarded         -- an operation on a dialog or a control object
  use arg self_, name, a = "", b = ""
  peer = self_~oodPeer
  if peer~isA(.OodCtl) then return self~ctlOp(peer~dlg, peer~id, name, a, b)
  return self~ctlOp(peer, 0, name, a, b)

/* PropertySheetDialog: pages added and removed, buttons, IDs (oodPropertySheetDialog.cpp).
   A page's ID is its dialog's handle; before the page is first shown it has none. */
::method psRenumber unguarded
  use arg sheet
  info = sheet~oodPeer~sheet
  do i = 1 to info~pages~items
    pageInfo = self~pageInfoOf(info~pages[i])
    pageInfo~sheet = sheet
    pageInfo~number = i - 1
  end
::method psPut unguarded           -- a page into the sheet before 1-based index at (0: at the end)
  use arg self_, page, at
  d = self_~oodPeer
  info = d~sheet
  if \page~isA(self~classOf("PropertySheetPage")) then raise syntax 93.948 array(1, "PropertySheetPage")
  if info~pages~hasItem(page) then return .false
  if at < 1 | at > info~pages~items then do
    info~pages~append(page)
    at = 0
  end
  else if at == 1 then info~pages~insert(page, .nil)
  else info~pages~insert(page, at - 1)
  self~psRenumber(self_)
  if d~live then do
    page~initTemplate
    if \info~wizard then self~ctlOp(d, 12320, "tab.ins", at - 1, self~pageInfoOf(page)~title)
    if at > 0 & info~current >= at then do
      info~current = info~current + 1
      self~winMsg(d, 12320, 4876, info~current - 1)
    end
  end
  return .true
::method psdlg_addPage unguarded
  use arg self_, msg, a
  return self~psPut(self_, a[1], 0)
::method psdlg_insertPage unguarded    -- insertPage(page, index): before the page at index
  use arg self_, msg, a
  if a[2] < 1 then raise syntax 93.907 array(2, 1, 4294967295, a[2])
  return self~psPut(self_, a[1], a[2])
::method psdlg_removePage unguarded    -- removePage(index): omitted: the page that is shown.  The last page stays.
  use arg self_, msg, a
  d = self_~oodPeer
  info = d~sheet
  index = info~current
  if a~hasIndex(1) then index = a[1]
  if index < 1 | index > info~pages~items | info~pages~items < 2 then return .false
  page = info~pages[index]
  wasCurrent = (info~current == index)
  pd = page~oodPeer
  if self~pageInfoOf(page)~activated then if pd~live then do
    self~web~destroy(pd~key)
    pd~live = .false
    self~deregister(pd)
    self~pageInfoOf(page)~activated = .false
  end
  info~pages~delete(index)
  self~psRenumber(self_)
  if d~live then do
    if \info~wizard then self~winMsg(d, 12320, 4872, index - 1)      -- TCM_DELETEITEM
    if wasCurrent then do
      info~current = 0
      self~sheetActivate(self_, min(index, info~pages~items), .false)
    end
    else if info~current > index then do
      info~current = info~current - 1
      self~winMsg(d, 12320, 4876, info~current - 1)
    end
  end
  return .true
::method psdlg_idToIndex unguarded     -- 0 if no page has that ID
  use arg self_, msg, a
  pages = self_~oodPeer~sheet~pages
  do i = 1 to pages~items
    if self~pageInfoOf(pages[i])~activated then if pages[i]~oodPeer~hwnd == a[1] then return i
  end
  return 0
::method psdlg_hwndToIndex unguarded
  forward message "psdlg_idToIndex"
::method psdlg_indexToID unguarded     -- 0 if there is no such page or it has not been shown yet
  use arg self_, msg, a
  pages = self_~oodPeer~sheet~pages
  if a[1] < 1 | a[1] > pages~items then return 0
  if \self~pageInfoOf(pages[a[1]])~activated then return 0
  return pages[a[1]]~oodPeer~hwnd
::method psdlg_indexToHandle unguarded -- indexToHwnd, indexToPage
  forward message "psdlg_indexToID"
::method psdlg_setCurSelByID unguarded
  use arg self_, msg, a
  index = self~psdlg_idToIndex(self_, msg, a)
  if index == 0 then return .false
  return self~sheetActivate(self_, index, .true)
::method psButtonId unguarded      -- a button keyword as the button's ID; 0 if unknown
  use arg word
  names = "APPLYNOW 12321 BACK 12323 CANCEL 2 FINISH 12325 HELP 9 NEXT 12324 OK 1"
  at = names~wordPos(word~upper)
  if at == 0 then return 0
  return names~word(at + 1)
::method psdlg_pressButton unguarded   -- pressButton(APPLYNOW | BACK | CANCEL | FINISH | HELP | NEXT | OK)
  use arg self_, msg, a
  id = self~psButtonId(a[1])
  if id == 0 then raise syntax 93.900 array('pressButton: "'a[1]'" is not APPLYNOW, BACK, CANCEL, FINISH, HELP, NEXT or OK')
  if \self_~oodPeer~live then return 0
  self~sheetButton(self_~oodPeer, id)
  return 0
::method psdlg_apply unguarded         -- as the Apply button: .true if every page accepted
  use arg self_
  d = self_~oodPeer
  if \d~live then return .false
  before = d~sheet~current
  self~sheetButton(d, 12321)
  return .true
::method psdlg_setButtonText unguarded -- setButtonText(button, text)
  use arg self_, msg, a
  id = self~psButtonId(a[1])
  if id == 0 then raise syntax 93.900 array('setButtonText: "'a[1]'" is not APPLYNOW, BACK, CANCEL, FINISH, HELP, NEXT or OK')
  self~ctlOpWhenLive(self_~oodPeer, id, "setText", a[2])
  return 0
::method psWizButtons unguarded    -- enableWizButtons / showWizButtons(opts, optsButtons): of the buttons named in optsButtons, those in opts
  use arg self_, a, op
  d = self_~oodPeer
  if \d~live then return 0
  opts = self~opt(a, 1)~upper
  buttons = self~opt(a, 2)~upper
  if buttons == "" then buttons = "BACK NEXT FINISH CANCEL"
  do word over buttons~makeArray(" ")
    id = self~psButtonId(word)
    if id == 0 then iterate
    on = (opts~wordPos(word) > 0)
    if op == "enable" then self~ctlOp(d, id, "enable", on)
    else if on then self~ctlOp(d, id, "show")
    else self~ctlOp(d, id, "hide")
  end
  return 0
::method psdlg_enableWizButtons unguarded
  use arg self_, msg, a
  return self~psWizButtons(self_, a, "enable")
::method psdlg_showWizButtons unguarded
  use arg self_, msg, a
  return self~psWizButtons(self_, a, "show")
::method psdlg_resetPageText unguarded -- setHeaderTitle, setHeaderSubTitle: a wizard's header is not drawn; the text is kept
  use arg self_, msg, a
  self_~oodPeer~store[msg a[1]] = a[2]
  return 0
::method psdlg_popup unguarded         -- the sheet runs without the caller waiting for it
  use arg self_
  self_~oodPeer~sheet["MODELESS"] = .true
  self_~start("EXECUTE")
  return .true
::method psdlg_popupAsChild unguarded  -- as popup; the sheet ends when the parent dialog ends
  use arg self_, msg, a
  if \a[1]~isA(self~classOf("PlainBaseDialog")) then raise syntax 93.948 array(1, "PlainBaseDialog")
  self_~oodPeer~ownerDialog = a[1]
  self_~oodPeer~sheet["MODELESS"] = .true
  self_~start("EXECUTE")
  return .true
::method psp_init_cls unguarded
  return 0

/* DateTimePicker: range, sizes, parts (oodViewControls.cpp). */
::method dtp_setRange unguarded    -- setRange(array): index 1 the earliest, index 2 the latest DateTime; one may be missing
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  if \a[1]~hasIndex(1) & \a[1]~hasIndex(2) then raise syntax 93.900 array("The date times array must have an item at index 1 or index 2")
  parse value self~op(self_, "dtp.getRange") with low (self~sep) high
  if a[1]~hasIndex(1) then low = a[1][1]~isoDate~left(10)
  if a[1]~hasIndex(2) then high = a[1][2]~isoDate~left(10)
  return self~op(self_, "dtp.range", low, high) == 1
::method dtp_getRange unguarded    -- getRange(array): none, min, max or both; the array takes the DateTime objects, 0 for no limit
  use arg self_, msg, a
  parse value self~op(self_, "dtp.getRange") with low (self~sep) high
  a[1][1] = 0
  a[1][2] = 0
  if low \== "" then a[1][1] = .DateTime~fromIsoDate(low"T00:00:00.000000")
  if high \== "" then a[1][2] = .DateTime~fromIsoDate(high"T23:59:59.000000")
  if low \== "" & high \== "" then return "both"
  if low \== "" then return "min"
  if high \== "" then return "max"
  return "none"
::method dtp_getIdealSize unguarded    -- the Size object takes the size the control needs
  use arg self_, msg, a
  parse value self~op(self_, "idealSize") with w h .
  if w == "" then return .false
  a[1]~width = w
  a[1]~height = h
  return .true
::method dtp_getInfo unguarded     -- (the control's parts are the page's: only the whole and the button are given)
  use arg self_
  info = .directory~new
  size = self_~getRealSize
  info~checkRect = self~classOf("Rect")~new
  info~checkState = ""
  info~buttonRect = self~classOf("Rect")~new(size~width - 20, 0, size~width, size~height)
  info~buttonState = ""
  info~dropDown = .nil
  info~edit = .nil
  info~upDown = .nil
  return info
::method dtp_getMonthCal unguarded -- (the drop-down calendar is the page's own, not a control: .nil)
  return .nil
::method dtp_closeMonthCal unguarded
  use arg self_
  self~op(self_, "dtp.close")
  return 0
::method dtp_getMonthCalStyle unguarded
  use arg self_
  style = self_~oodPeer~dlg~store[self_~oodPeer~id "mcstyle"]
  if style == .nil then return ""
  return style
::method dtp_setMonthCalStyle unguarded    -- answers the style before
  use arg self_, msg, a
  old = self~dtp_getMonthCalStyle(self_)
  self_~oodPeer~dlg~store[self_~oodPeer~id "mcstyle"] = a[1]~upper
  return old
::method dtp_getMonthCalColor unguarded    -- (kept and answered; the browser's calendar is not coloured) -1 if none was set
  use arg self_, msg, a
  color = self_~oodPeer~dlg~store[self_~oodPeer~id "mccolor" a[1]~upper]
  if color == .nil then return -1
  return color
::method dtp_setMonthCalColor unguarded
  use arg self_, msg, a
  old = self~dtp_getMonthCalColor(self_, msg, a)
  self_~oodPeer~dlg~store[self_~oodPeer~id "mccolor" a[1]~upper] = a[2]
  return old


/*---- small ones ----------------------------------------------------------------------------*/
::method lb_addDirectory unguarded -- the names matching a file pattern, added to the list
  use arg self_, msg, a
  call SysFileTree self~path(a[1]), "found.", "FO"
  last = 0
  do i = 1 to found.0
    last = self~op(self_, "add", filespec("NAME", found.i)) + 1
  end
  return last
::method cb_getItemHeight unguarded
  return 16
::method tv_setItemHeight unguarded
  return 16
::method bc_getIdealSize unguarded
  use arg self_
  d = self~dlgOf(self_)
  parse value self~web~measure(self~op(self_, "getText"), d~fontName, d~fontSize) with . . width height .
  list = self~getImageListOf(self_)      -- (a button with an image list needs room for the picture and its margins)
  if list \== .nil then if list~isA(self~classOf("ImageList")) then do
    p = self_~oodPeer
    iw = list~oodPeer~size~width
    ih = list~oodPeer~size~height
    margin = p~dlg~store[p~id "imagelist margin"]
    if margin \== .nil then if margin~isA(self~classOf("Rect")) then do
      iw = iw + margin~left + margin~right
      ih = ih + margin~top + margin~bottom
    end
    align = p~dlg~store[p~id "imagelist align"]
    if align == .nil then align = "LEFT"
    select
      when align == "LEFT" | align == "RIGHT" then do
        width = width + iw + 4
        height = max(height, ih)
      end
      when align == "TOP" | align == "BOTTOM" then do
        width = max(width, iw)
        height = height + ih + 4
      end
      otherwise do
        width = max(width, iw)
        height = max(height, ih)
      end
    end
  end
  return .Size~new(width + 16, height + 8)

/*---- user data of list-view and tree-view items ------------------------------------*/
::method itemData unguarded
  use arg d, id, uid
  value = d~store[id uid]
  if value == .nil then return .nil
  return value
::method setItemDataOf unguarded
  use arg d, id, uid, value
  if uid == 0 | uid == "" then return .false
  if value == .nil then d~store~remove(id uid)
  else d~store[id uid] = value
  return .true

/*---- ListView -------------------------------------------------------------------------*/
::method lvIndex unguarded         -- an optional item index: the last item if omitted
  use arg self_, a, i
  if a~hasIndex(i) then return a[i]
  return self~wb_sendWinIntMsg(self_, "", .array~of(4100, 0, 0)) - 1

::method lv_insertColumnPx unguarded
  use arg self_, msg, a
  at = -1
  if a~hasIndex(1) then at = a[1]
  fmt = self~opt(a, 4)~strip~upper
  align = "left"
  if fmt~pos("CENTER") > 0 then align = "center"
  if fmt~pos("RIGHT") > 0 then align = "right"
  return self~op(self_, "lv.insCol", at, a[2] || self~sep || a[3] || self~sep || align)
::method lv_deleteColumn unguarded
  use arg self_, msg, a
  return self~op(self_, "lv.delCol", a[1]) == 1
::method lv_getColumnCount unguarded
  use arg self_
  return self~op(self_, "lv.colCount")
::method lv_getColumnText unguarded
  use arg self_, msg, a
  sep = self~sep
  parse value self~op(self_, "lv.colInfo", a[1]) with text (sep) .
  return text
::method lv_getColumnInfo unguarded
  use arg self_, msg, a
  info = self~op(self_, "lv.colInfo", a[1])
  if info == "" then return .false
  sep = self~sep
  parse var info text (sep) width (sep) align
  d = a[2]
  d~text = text
  d~width = width
  d~column = a[1]
  d~fmt = align~upper
  d~alignment = align~upper
  return .true
::method lv_setColumnWidthPx unguarded
  use arg self_, msg, a
  width = -1
  if a~hasIndex(2) then if a[2]~datatype("W") then width = a[2]
  return self~op(self_, "lv.setColWidth", a[1], width) == 1

::method lv_addRow unguarded       -- addRow(index, imageIndex, text, subitem texts ...)
  use arg self_, msg, a
  at = -1
  if a~hasIndex(1) then at = a[1]
  texts = self~opt(a, 3)
  do i = 4 to a~size
    texts = texts || self~sep || self~opt(a, i)
  end
  row = self~op(self_, "lv.insRow", at, texts)
  if a~hasIndex(2) then self~lvIcon(self_, row, a[2])
  return row
::method lvIcon unguarded          -- the place of a row's picture in the image list
  use arg self_, row, index
  if row == "" | row < 0 then return
  if \index~datatype("W") then return
  self~op(self_, "lv.icon", row, index)
  return
::method lv_add unguarded          -- add(text, imageIndex): a new item; add(,, text): the next subitem of the last item
  use arg self_, msg, a
  first = a~first
  if first == .nil then return -1
  if first == 1 then do
    row = self~op(self_, "lv.insRow", -1, a[1])
    if a~hasIndex(2) then self~lvIcon(self_, row, a[2])
    return row
  end
  last = self~wb_sendWinIntMsg(self_, "", .array~of(4100, 0, 0)) - 1
  if last < 0 then return -1
  self~op(self_, "lv.setCell", last, first - 1, a[first])
  return last
::method lv_insert unguarded       -- insert(itemIndex, subitemIndex, text, imageIndex)
  use arg self_, msg, a
  sub = 0
  if a~hasIndex(2) then sub = a[2]
  if sub == 0 then do
    at = -1
    if a~hasIndex(1) then at = a[1]
    row = self~op(self_, "lv.insRow", at, a[3])
    if a~hasIndex(4) then self~lvIcon(self_, row, a[4])
    return row
  end
  item = self~lvIndex(self_, a, 1)
  if self~op(self_, "lv.setCell", item, sub, a[3]) == 1 then return item
  return -1
::method lv_modify unguarded
  use arg self_, msg, a
  if a~hasIndex(1) then item = a[1]
  else item = self~op(self_, "lv.next", -1, "SELECTED")
  sub = 0
  if a~hasIndex(2) then sub = a[2]
  if self~op(self_, "lv.setCell", item, sub, a[3]) == 1 then return 0
  return -1
::method lv_setItemText unguarded
  use arg self_, msg, a
  sub = 0
  if a~hasIndex(2) then sub = a[2]
  if self~op(self_, "lv.setCell", a[1], sub, a[3]) == 1 then return 0
  return -1
::method lv_arrange unguarded     -- arrange, alignLeft, alignTop, snapToGrid: the icons of the page's list-view flow by themselves
  return 0
::method lv_getItemInfo unguarded  -- getItemInfo(index, directory, subItem): the text, image and state of an item go into the directory
  use arg self_, msg, a
  index = a[1]
  info = a[2]
  if \info~isA(.directory) then raise syntax 93.948 array(2, "Directory")
  sub = 0
  if a~hasIndex(3) then sub = a[3]
  if index < 0 | self~op(self_, "lv.uid", index) == 0 then return .false
  info~text = self~op(self_, "lv.cell", index, sub)
  info~image = -1
  if sub == 0 then do
    state = ""
    words = self~op(self_, "lv.itemState", index)~upper
    if words~wordPos("FOCUSED") > 0 then state = state "Focused"
    if words~wordPos("SELECTED") > 0 then state = state "Selected"
    info~state = state~strip
  end
  return .true
::method lv_itemText unguarded
  use arg self_, msg, a
  sub = 0
  if a~hasIndex(2) then sub = a[2]
  return self~op(self_, "lv.cell", a[1], sub)
::method lv_delete unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  self~setItemDataOf(p~dlg, p~id, self~op(self_, "lv.uid", a[1]), .nil)
  if self~op(self_, "lv.del", a[1]) == 1 then return 0
  return 1
::method lv_deleteAll unguarded
  use arg self_
  self~op(self_, "lv.clear")
  return 0
::method lv_getNextItem unguarded  -- next, previous, nextSelected, previousSelected ...
  use arg self_, msg, a
  start = -1
  if a~hasIndex(1) then start = a[1]
  flags = "ANY"
  if msg~pos("SELECTED") > 0 then flags = "SELECTED"
  if msg~left(8) == "PREVIOUS" then do
    flags = flags "PREV"
    if \a~hasIndex(1) then start = self~wb_sendWinIntMsg(self_, "", .array~of(4100, 0, 0))
  end
  return self~op(self_, "lv.next", start, flags)
::method lv_getNextItemWithState unguarded   -- selected, focused, dropHighlighted
  use arg self_, msg
  if msg == "DROPHIGHLIGHTED" then return -1
  return self~op(self_, "lv.next", -1, msg)
::method lv_setSpecificState unguarded       -- select, deselect, focus
  use arg self_, msg, a
  if self~op(self_, "lv.state", a[1], msg) == 1 then return 0
  return -1
::method lv_deselectAll unguarded
  use arg self_
  self~op(self_, "lv.deselAll")
  return 0
::method lv_itemState unguarded
  use arg self_, msg, a
  return self~op(self_, "lv.itemState", a[1])
::method lv_checkUncheck unguarded
  use arg self_, msg, a
  self~op(self_, "lv.check", a[1], (msg == "CHECK"))
  return 0
::method lv_isChecked unguarded
  use arg self_, msg, a
  return self~op(self_, "lv.isChecked", a[1]) == 1
::method lv_getCheck unguarded
  use arg self_, msg, a
  if self~op(self_, "lv.ex", "GET")~wordPos("CHECKBOXES") == 0 then return -1
  return self~op(self_, "lv.isChecked", a[1])
::method lv_hasCheckBoxes unguarded
  use arg self_
  return self~op(self_, "lv.ex", "GET")~wordPos("CHECKBOXES") > 0
::method lv_addClearExtendStyle unguarded    -- addExtendedStyle, removeExtendedStyle
  use arg self_, msg, a
  how = "ADD"
  if msg~left(6) == "REMOVE" then how = "REMOVE"
  self~op(self_, "lv.ex", how, a[1]~upper)
  return 0
::method lv_replaceExtendStyle unguarded
  use arg self_, msg, a
  self~op(self_, "lv.ex", "REMOVE", a[1]~upper)
  self~op(self_, "lv.ex", "ADD", a[2]~upper)
  return 0
::method lv_getExtendedStyle unguarded
  use arg self_
  return self~op(self_, "lv.ex", "GET")
::method lv_find unguarded         -- find, findPartial
  use arg self_, msg, a
  start = -1
  if a~hasIndex(2) then start = a[2]
  flags = ""
  if a~hasIndex(3) then if a[3] == .true then flags = "W"
  if msg == "FINDPARTIAL" then flags = flags"P"
  return self~op(self_, "lv.find", a[1], start, flags)
::method lv_setView unguarded
  use arg self_, msg, a
  self~op(self_, "lv.view", a[1]~strip~upper)
  return 0
::method lv_getView unguarded
  use arg self_
  return self~op(self_, "lv.view", "")
::method lv_getItemData unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  return self~itemData(p~dlg, p~id, self~op(self_, "lv.uid", a[1]))
::method lv_setItemData unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  return self~setItemDataOf(p~dlg, p~id, self~op(self_, "lv.uid", a[1]), a[2])
::method lv_removeItemData unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  uid = self~op(self_, "lv.uid", a[1])
  old = self~itemData(p~dlg, p~id, uid)
  self~setItemDataOf(p~dlg, p~id, uid, .nil)
  return old

/* LvItem, LvSubItem, LvFullRow: descriptions of a list-view item, a subitem and a whole row
   (oodListView.cpp).  Each object's peer is a directory.  What the page's list-view does not
   keep for a row (image indexes, indent, group, columns) is kept in the dialog's store under
   (id "lvx" uid).  The image indexes are kept and answered; the page draws no item images. */
::method lvMaskOf unguarded        -- the mask an item has from what was given
  use arg info
  mask = ""
  if info~text \== .nil then mask = mask "TEXT"
  if info~imageIndex \== .nil then mask = mask "IMAGE"
  if info~hasIndex("ITEMDATA") then if info~itemData \== .nil then mask = mask "PARAM"
  if info~hasIndex("ITEMSTATE") then if info~itemState \== "" then mask = mask "STATE"
  if info~hasIndex("INDENT") then if info~indent \== .nil then mask = mask "INDENT"
  if info~hasIndex("GROUPID") then if info~groupID \== .nil then mask = mask "GROUPID"
  if info~hasIndex("COLUMNS") then if info~columns \== .nil then mask = mask "COLUMNS"
  return mask~strip
::method lvi_init unguarded        -- LvItem~new(index, text, imageIndex, itemData, mask, itemState, itemStateMask, indent, groupID, columns)
  use arg self_, msg, a
  info = .directory~new
  info["INDEX"] = 0
  if a~hasIndex(1) then info["INDEX"] = a[1]
  info~text = .nil
  if a~hasIndex(2) then info~text = a[2]
  info~imageIndex = .nil
  if a~hasIndex(3) then info~imageIndex = a[3]
  info~itemData = .nil
  if a~hasIndex(4) then info~itemData = a[4]
  info~itemState = self~opt(a, 6)
  info~itemStateMask = self~opt(a, 7)
  if info~itemState \== "" & info~itemStateMask == "" then info~itemStateMask = info~itemState
  info~indent = .nil
  if a~hasIndex(8) then info~indent = a[8]
  info~groupID = .nil
  if a~hasIndex(9) then info~groupID = a[9]
  info~columns = .nil
  if a~hasIndex(10) then info~columns = a[10]
  info~columnFormats = .nil
  info~overlayImageIndex = 0
  info~stateImageIndex = 0
  info~mask = self~opt(a, 5)
  info~maskGiven = (info~mask \== "")
  self_~oodPeer = info
  return 0
::method lvi_init_cls unguarded
  return 0
::method lvi_unInit unguarded
  return 0
::method lviGet unguarded
  use arg self_, name, default
  value = self_~oodPeer[name]
  if value == .nil then return default
  return value
::method lvi_index unguarded
  use arg self_
  return self_~oodPeer["INDEX"]
::method lvi_setIndex unguarded
  use arg self_, msg, a
  self_~oodPeer["INDEX"] = a[1]
::method lvi_text unguarded
  use arg self_
  return self~lviGet(self_, "TEXT", "")
::method lvi_setText unguarded
  use arg self_, msg, a
  self_~oodPeer~text = a[1]
::method lvi_imageIndex unguarded
  use arg self_
  return self~lviGet(self_, "IMAGEINDEX", -1)
::method lvi_setImageIndex unguarded
  use arg self_, msg, a
  self_~oodPeer~imageIndex = a[1]
::method lvi_itemData unguarded
  use arg self_
  return self_~oodPeer~itemData
::method lvi_setItemData unguarded
  use arg self_, msg, a
  self_~oodPeer~itemData = a[1]
::method lvi_itemState unguarded
  use arg self_
  return self_~oodPeer~itemState
::method lvi_setItemState unguarded
  use arg self_, msg, a
  self_~oodPeer~itemState = a[1]
  if self_~oodPeer~itemStateMask == "" then self_~oodPeer~itemStateMask = a[1]
::method lvi_itemStateMask unguarded
  use arg self_
  return self_~oodPeer~itemStateMask
::method lvi_setItemStateMask unguarded
  use arg self_, msg, a
  self_~oodPeer~itemStateMask = a[1]
::method lvi_indent unguarded
  use arg self_
  return self~lviGet(self_, "INDENT", 0)
::method lvi_setIndent unguarded
  use arg self_, msg, a
  self_~oodPeer~indent = a[1]
::method lvi_groupID unguarded
  use arg self_
  return self~lviGet(self_, "GROUPID", -2)
::method lvi_setGroupID unguarded
  use arg self_, msg, a
  self_~oodPeer~groupID = a[1]
::method lvi_columns unguarded
  use arg self_
  return self_~oodPeer~columns
::method lvi_setColumns unguarded
  use arg self_, msg, a
  self_~oodPeer~columns = a[1]
::method lvi_columnFormats unguarded
  use arg self_
  return self_~oodPeer~columnFormats
::method lvi_setColumnFormats unguarded
  use arg self_, msg, a
  self_~oodPeer~columnFormats = a[1]
::method lvi_overLayImageIndex unguarded
  use arg self_
  return self_~oodPeer~overlayImageIndex
::method lvi_setOverlayImageIndex unguarded
  use arg self_, msg, a
  self_~oodPeer~overlayImageIndex = a[1]
::method lvi_stateImageIndex unguarded
  use arg self_
  return self_~oodPeer~stateImageIndex
::method lvi_setStateImageIndex unguarded
  use arg self_, msg, a
  self_~oodPeer~stateImageIndex = a[1]
::method lvi_mask unguarded        -- the mask given, or the one that follows from what is set
  use arg self_
  info = self_~oodPeer
  if info~maskGiven then return info~mask
  return self~lvMaskOf(info)
::method lvi_setMask unguarded
  use arg self_, msg, a
  self_~oodPeer~mask = a[1]
  self_~oodPeer~maskGiven = .true
::method lvsi_init unguarded       -- LvSubItem~new(item, subItem, text, imageIndex, mask)
  use arg self_, msg, a
  info = .directory~new
  info~item = a[1]
  info~subItem = a[2]
  if info~subItem < 1 then raise syntax 93.907 array(2, 1, 4294967295, info~subItem)
  info~text = .nil
  if a~hasIndex(3) then info~text = a[3]
  info~imageIndex = .nil
  if a~hasIndex(4) then info~imageIndex = a[4]
  info~mask = self~opt(a, 5)
  info~maskGiven = (info~mask \== "")
  self_~oodPeer = info
  return 0
::method lvsi_init_cls unguarded
  return 0
::method lvsi_unInit unguarded
  return 0
::method lvsi_item unguarded
  use arg self_
  return self_~oodPeer~item
::method lvsi_setItem unguarded
  use arg self_, msg, a
  self_~oodPeer~item = a[1]
::method lvsi_subItem unguarded
  use arg self_
  return self_~oodPeer~subItem
::method lvsi_setSubItem unguarded
  use arg self_, msg, a
  self_~oodPeer~subItem = a[1]
::method lvsi_text unguarded
  use arg self_
  return self~lviGet(self_, "TEXT", "")
::method lvsi_setText unguarded
  use arg self_, msg, a
  self_~oodPeer~text = a[1]
::method lvsi_imageIndex unguarded
  use arg self_
  return self~lviGet(self_, "IMAGEINDEX", -1)
::method lvsi_setImageIndex unguarded
  use arg self_, msg, a
  self_~oodPeer~imageIndex = a[1]
::method lvsi_mask unguarded
  use arg self_
  info = self_~oodPeer
  if info~maskGiven then return info~mask
  return self~lvMaskOf(info)
::method lvsi_setMask unguarded
  use arg self_, msg, a
  self_~oodPeer~mask = a[1]
  self_~oodPeer~maskGiven = .true
/* LvFullRow~new(lvItem, lvSubItem ..., useForSorting): the last argument may be a logical. */
::method lvfr_init unguarded
  use arg self_, msg, a
  if \a~hasIndex(1) then raise syntax 93.903 array(1)
  if \a[1]~isA(self~classOf("LvItem")) then raise syntax 93.948 array(1, "LvItem")
  row = .directory~new
  row~item = a[1]
  row~subs = .array~new
  row~forSorting = .false
  row~userData = .nil
  do i = 2 to a~size
    if \a~hasIndex(i) then raise syntax 93.903 array(i)
    if a[i]~isA(self~classOf("LvSubItem")) then do
      a[i]~oodPeer~item = row~item~oodPeer["INDEX"]
      row~subs~append(a[i])
    end
    else if i == a~size & (a[i] == .true | a[i] == .false) then row~forSorting = a[i]
    else raise syntax 93.948 array(i, "LvSubItem")
  end
  self_~oodPeer = row
  return 0
::method lvfr_init_cls unguarded
  return 0
::method lvfr_unInit unguarded
  return 0
::method lvfr_fromArray_cls unguarded  -- fromArray(data, itemIndex, strIfNil, useForSorting)
  use arg self_, msg, a
  data = a[1]
  if \data~isA(.Array) then raise syntax 93.948 array(1, "Array")
  if data~items == 0 then return .nil
  index = 0
  if a~hasIndex(2) then index = a[2]
  nullStr = self~opt(a, 3)
  args = .array~new
  do i = 1 to data~size
    if \data~hasIndex(i) then raise syntax 93.900 array("The data array can not be sparse; index" i "is missing")
    text = data[i]
    if text == .nil then text = nullStr
    else text = text~string
    if i == 1 then args~append(self~classOf("LvItem")~new(index, text))
    else args~append(self~classOf("LvSubItem")~new(index, i - 1, text))
  end
  if a~hasIndex(4) then args~append(a[4] == .true)
  return self_~sendWith("NEW", args)
::method lvfr_item unguarded
  use arg self_
  return self_~oodPeer~item
::method lvfr_subitems unguarded
  use arg self_
  return self_~oodPeer~subs~items
::method lvfr_subitem unguarded    -- subitem(index): index 1 is the first subitem
  use arg self_, msg, a
  subs = self_~oodPeer~subs
  if a[1] < 1 | a[1] > subs~items then return .nil
  return subs[a[1]]
::method lvfr_addSubitem unguarded -- the new subitem is the last; answers its index
  use arg self_, msg, a
  if \a[1]~isA(self~classOf("LvSubItem")) then raise syntax 93.948 array(1, "LvSubItem")
  row = self_~oodPeer
  row~subs~append(a[1])
  a[1]~oodPeer~subItem = row~subs~items
  a[1]~oodPeer~item = row~item~oodPeer["INDEX"]
  return row~subs~items
::method lvfr_insertSubitem unguarded  -- insertSubitem(subitem, colIndex): the later subitems move up one
  use arg self_, msg, a
  if \a[1]~isA(self~classOf("LvSubItem")) then raise syntax 93.948 array(1, "LvSubItem")
  row = self_~oodPeer
  at = a[2]
  if at < 1 | at > row~subs~items + 1 then return .false
  if at == 1 then row~subs~insert(a[1], .nil)       -- (.nil: before the first)
  else row~subs~insert(a[1], at - 1)
  do i = 1 to row~subs~items
    row~subs[i]~oodPeer~subItem = i
  end
  a[1]~oodPeer~item = row~item~oodPeer["INDEX"]
  return .true
::method lvfr_removeSubitem unguarded  -- answers the removed subitem; .nil if there is none
  use arg self_, msg, a
  row = self_~oodPeer
  if a[1] < 1 | a[1] > row~subs~items then return .nil
  removed = row~subs~delete(a[1])
  do i = 1 to row~subs~items
    row~subs[i]~oodPeer~subItem = i
  end
  return removed
::method lvfr_userData unguarded
  use arg self_
  return self_~oodPeer~userData
::method lvfr_setUserData unguarded
  use arg self_, msg, a
  self_~oodPeer~userData = a[1]
::method lvExtra unguarded         -- what the page does not keep for a row
  use arg self_, uid
  p = self_~oodPeer
  extra = p~dlg~store[p~id "lvx" uid]
  if extra == .nil then do
    extra = .directory~new
    extra~images = .table~new      -- column -> image index
    p~dlg~store[p~id "lvx" uid] = extra
  end
  return extra
::method lvPutItem unguarded       -- what an LvItem says, onto the row at index
  use arg self_, index, item, withText, uid = ""
  info = item~oodPeer
  mask = self~lvi_mask(item)~upper
  if uid == "" then uid = self~op(self_, "lv.uid", index)
  if uid == 0 then return .false
  if withText & info~text \== .nil & mask~wordPos("TEXT") > 0 then self~op(self_, "lv.setCell", index, 0, info~text)
  extra = self~lvExtra(self_, uid)
  if info~imageIndex \== .nil & mask~wordPos("IMAGE") > 0 then extra~images[0] = info~imageIndex
  if info~stateImageIndex~datatype("W") then if info~stateImageIndex > 0 then self~op(self_, "lv.simg", index, info~stateImageIndex)
  if info~indent \== .nil then extra~indent = info~indent
  if info~groupID \== .nil then extra~groupID = info~groupID
  if info~columns \== .nil then extra~columns = info~columns
  if info~itemData \== .nil & mask~wordPos("PARAM") > 0 then self~setItemDataOf(self_~oodPeer~dlg, self_~oodPeer~id, uid, info~itemData)
  if mask~wordPos("STATE") > 0 then do word over info~itemStateMask~upper~makeArray(" ")
    on = info~itemState~upper~wordPos(word) > 0
    select
      when word == "SELECTED" then if on then self~op(self_, "lv.state", index, "SELECT"); else self~op(self_, "lv.state", index, "DESELECT")
      when word == "FOCUSED" then if on then self~op(self_, "lv.state", index, "FOCUS")
      otherwise nop
    end
  end
  return .true
::method lvPutRow unguarded        -- a new row from a full row, at index (-1: the end); answers its index
  use arg self_, row, at
  r = row~oodPeer
  texts = self~lvi_text(r~item)
  do sub over r~subs
    texts = texts || self~sep || self~lvsi_text(sub)
  end
  parse value self~op(self_, "lv.insRow", at, texts, "U") with index uid .
  if index == "" | index < 0 then return -1
  r~item~oodPeer["INDEX"] = index
  self~lvPutItem(self_, index, r~item, .false, uid)
  extra = self~lvExtra(self_, uid)
  do sub over r~subs
    sub~oodPeer~item = index
    if sub~oodPeer~imageIndex \== .nil then extra~images[sub~oodPeer~subItem] = sub~oodPeer~imageIndex
  end
  if r~forSorting then self~setItemDataOf(self_~oodPeer~dlg, self_~oodPeer~id, uid, row)
  return index
::method lvRowArg unguarded
  use arg a
  if \a~hasIndex(1) then raise syntax 93.903 array(1)
  if \a[1]~isA(self~classOf("LvFullRow")) then raise syntax 93.948 array(1, "LvFullRow")
  return a[1]
::method lv_addFullRow unguarded   -- the row becomes the last row
  use arg self_, msg, a
  return self~lvPutRow(self_, self~lvRowArg(a), -1)
::method lv_prependFullRow unguarded
  use arg self_, msg, a
  return self~lvPutRow(self_, self~lvRowArg(a), 0)
::method lv_insertFullRow unguarded    -- at the index the row's item has
  use arg self_, msg, a
  row = self~lvRowArg(a)
  return self~lvPutRow(self_, row, row~oodPeer~item~oodPeer["INDEX"])
::method lv_addRowFromArray unguarded  -- addRowFromArray(data, itemIndex, strIfNil): at itemIndex, or at the end
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  at = -1
  if a~hasIndex(2) then at = a[2]
  nullStr = self~opt(a, 3)
  texts = ""
  do i = 1 to a[1]~size
    if \a[1]~hasIndex(i) then raise syntax 93.900 array("The data array can not be sparse; index" i "is missing")
    text = a[1][i]
    if text == .nil then text = nullStr
    if i > 1 then texts = texts || self~sep
    texts = texts || text~string
  end
  return self~op(self_, "lv.insRow", at, texts)
::method lv_getItem unguarded      -- getItem(lvItem): the LvItem takes what the row at its index has
  use arg self_, msg, a
  if \a[1]~isA(self~classOf("LvItem")) then raise syntax 93.948 array(1, "LvItem")
  info = a[1]~oodPeer
  uid = self~op(self_, "lv.uid", info["INDEX"])
  if uid == 0 then return .false
  extra = self~lvExtra(self_, uid)
  info~text = self~op(self_, "lv.cell", info["INDEX"], 0)
  info~imageIndex = extra~images[0]
  info~itemData = self~itemData(self_~oodPeer~dlg, self_~oodPeer~id, uid)
  state = ""
  words = self~op(self_, "lv.itemState", info["INDEX"])~upper
  if words~wordPos("FOCUSED") > 0 then state = state "FOCUSED"
  if words~wordPos("SELECTED") > 0 then state = state "SELECTED"
  info~itemState = state~strip
  info~itemStateMask = "FOCUSED SELECTED"
  info~indent = extra~indent
  info~groupID = extra~groupID
  info~columns = extra~columns
  return .true
::method lv_getSubitem unguarded   -- getSubitem(lvSubItem), or getSubitem(itemIndex, subitemIndex) which answers a new LvSubItem
  use arg self_, msg, a
  if a[1]~isA(self~classOf("LvSubItem")) then sub = a[1]
  else do
    if \a~hasIndex(2) then raise syntax 93.903 array(2)
    sub = self~classOf("LvSubItem")~new(a[1], a[2])
  end
  info = sub~oodPeer
  uid = self~op(self_, "lv.uid", info~item)
  if uid == 0 | info~subItem >= self~op(self_, "lv.colCount") then do
    if a[1]~isA(self~classOf("LvSubItem")) then return .false
    return .nil
  end
  info~text = self~op(self_, "lv.cell", info~item, info~subItem)
  info~imageIndex = self~lvExtra(self_, uid)~images[info~subItem]
  if a[1]~isA(self~classOf("LvSubItem")) then return .true
  return sub
::method lv_getFullRow unguarded   -- getFullRow(index, useForSorting): .nil if there is no such row
  use arg self_, msg, a
  index = a[1]
  if self~op(self_, "lv.uid", index) == 0 then return .nil
  item = self~classOf("LvItem")~new(index)
  self~lv_getItem(self_, "GETITEM", .array~of(item))
  args = .array~of(item)
  do c = 1 to self~op(self_, "lv.colCount") - 1
    args~append(self~lv_getSubitem(self_, "GETSUBITEM", .array~of(index, c)))
  end
  if a~hasIndex(2) then args~append(a[2] == .true)
  return self~classOf("LvFullRow")~sendWith("NEW", args)
::method lv_modifyItem unguarded
  use arg self_, msg, a
  if \a[1]~isA(self~classOf("LvItem")) then raise syntax 93.948 array(1, "LvItem")
  return self~lvPutItem(self_, a[1]~oodPeer["INDEX"], a[1], .true)
::method lv_modifySubitem unguarded
  use arg self_, msg, a
  if \a[1]~isA(self~classOf("LvSubItem")) then raise syntax 93.948 array(1, "LvSubItem")
  info = a[1]~oodPeer
  uid = self~op(self_, "lv.uid", info~item)
  if uid == 0 then return .false
  if info~text \== .nil then self~op(self_, "lv.setCell", info~item, info~subItem, info~text)
  if info~imageIndex \== .nil then self~lvExtra(self_, uid)~images[info~subItem] = info~imageIndex
  return .true
::method lv_modifyFullRow unguarded    -- the row at the index of the full row's item takes all the full row says
  use arg self_, msg, a
  row = self~lvRowArg(a)~oodPeer
  if \self~lvPutItem(self_, row~item~oodPeer["INDEX"], row~item, .true) then return .false
  do sub over row~subs
    sub~oodPeer~item = row~item~oodPeer["INDEX"]
    self~lv_modifySubitem(self_, "MODIFYSUBITEM", .array~of(sub))
  end
  return .true
::method lv_setFullRowText unguarded   -- only the texts
  use arg self_, msg, a
  row = self~lvRowArg(a)~oodPeer
  index = row~item~oodPeer["INDEX"]
  if self~op(self_, "lv.uid", index) == 0 then return .false
  if row~item~oodPeer~text \== .nil then self~op(self_, "lv.setCell", index, 0, row~item~oodPeer~text)
  do sub over row~subs
    if sub~oodPeer~text \== .nil then self~op(self_, "lv.setCell", index, sub~oodPeer~subItem, sub~oodPeer~text)
  end
  return .true
::method lv_fixFullRowColumns unguarded    -- (the rows are read from the page when they are wanted: nothing to fix)
  return .true
/* sortItems(method, param).  "InternalListViewSort": by the texts of param~column, with
   param~ascending and param~caseless.  Any other name is a method of the dialog: it gets
   the item data of two rows and param, and answers -1, 0 or 1. */
::method lv_sortItems unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  method = a[1]
  param = .nil
  if a~hasIndex(2) then param = a[2]
  uids = self~op(self_, "lv.uids")~makeArray(" ")
  if uids~items < 2 then return .true
  if method~upper == "INTERNALLISTVIEWSORT" then do
    column = 0
    ascending = .true
    caseless = .true
    if param \== .nil then do
      if param~hasIndex("COLUMN") then column = param~column
      if param~hasIndex("ASCENDING") then ascending = (param~ascending == .true)
      if param~hasIndex("CASELESS") then caseless = (param~caseless == .true)
    end
    keys = .array~new
    do i = 1 to uids~items
      key = self~op(self_, "lv.cell", i - 1, column)
      if caseless then key = key~upper
      keys~append(.array~of(key, uids[i]))
    end
    sorted = keys~sortWith(.OodPairOrder~new(ascending))
  end
  else do
    dlg = p~dlg~rexxSelf
    if \dlg~hasMethod(method) then raise syntax 93.900 array('sortItems: the dialog has no method "'method'"')
    keys = .array~new
    do uid over uids
      keys~append(.array~of(self~itemData(p~dlg, p~id, uid), uid))
    end
    sorted = keys~stableSortWith(.OodCallOrder~new(dlg, method, param))
  end
  order = ""
  do pair over sorted
    order = order pair[2]
  end
  self~op(self_, "lv.order", order~strip)
  return .true
::method lv_setItemState unguarded -- setItemState(index, keywords): SELECTED FOCUSED and their NOT forms
  use arg self_, msg, a
  if self~op(self_, "lv.uid", a[1]) == 0 then return .false
  do word over a[2]~upper~makeArray(" ")
    select
      when word == "SELECTED" then self~op(self_, "lv.state", a[1], "SELECT")
      when word == "NOTSELECTED" then self~op(self_, "lv.state", a[1], "DESELECT")
      when word == "FOCUSED" then self~op(self_, "lv.state", a[1], "FOCUS")
      otherwise nop
    end
  end
  return .true

/*---- TreeView -------------------------------------------------------------------------*/
::method tvHandle unguarded        -- an item of the page as the handle Rexx sees; 0 is no item
  use arg h
  if h == 0 | h == "" then return 0
  return "0x"d2x(h)~right(16, "0")
::method tvItem unguarded          -- a handle argument as the page's item; ROOT and omitted are 0
  use arg a, i
  if \a~hasIndex(i) then return 0
  v = a[i]~strip~upper
  if v == "ROOT" | v == "TVI_ROOT" then return 0
  return self~number(v)

::method tv_insert unguarded       -- insert(parent, after, label, image, selectedImage, opts, children, userData)
  use arg self_, msg, a
  parent = self~tvItem(a, 1)
  after = "LAST"
  if a~hasIndex(2) then do
    after = a[2]~strip~upper
    if after~left(4) == "TVI_" then after = after~substr(5)
    if "FIRST LAST SORT ROOT"~wordPos(after) == 0 then after = self~number(after)
    if after == "ROOT" then after = "LAST"
  end
  h = self~op(self_, "tv.ins", parent, after, self~opt(a, 3) || self~sep || self~opt(a, 6)~upper)
  if h == "" | h == 0 then return 0
  p = self_~oodPeer
  if a~hasIndex(8) then self~setItemDataOf(p~dlg, p~id, h, a[8])
  image = -1                         -- (image indexes are kept and answered; the page draws no item images)
  if a~hasIndex(4) then image = a[4]
  selected = image
  if a~hasIndex(5) then selected = a[5]
  if image \== -1 | selected \== -1 then do
    p~dlg~store[p~id "tvimg" h] = .array~of(image, selected)
    if image~datatype("W") & selected~datatype("W") then self~op(self_, "tv.icon", h, image selected)
  end
  return self~tvHandle(h)
::method tv_delete unguarded
  use arg self_, msg, a
  if self~op(self_, "tv.del", self~tvItem(a, 1)) == 1 then return 0
  return 1
::method tv_deleteAll unguarded
  use arg self_
  self~op(self_, "tv.clear")
  return 0
::method tv_expand unguarded       -- expand, collapse, collapseAndReset, toggle
  use arg self_, msg, a
  how = "EXPAND"
  if msg~left(8) == "COLLAPSE" then how = "COLLAPSE"
  if msg == "TOGGLE" then how = "TOGGLE"
  if self~op(self_, "tv.expand", self~tvItem(a, 1), how) == 1 then return 0
  return 1
::method tv_find unguarded
  use arg self_, msg, a
  abbrev = 0
  if a~hasIndex(3) then if a[3] == .true then abbrev = 1
  return self~tvHandle(self~op(self_, "tv.find", a[1], self~tvItem(a, 2), abbrev))
::method tv_getNextItem unguarded  -- child, next, nextVisible, parent, previous, previousVisible
  use arg self_, msg, a
  return self~tvHandle(self~op(self_, "tv.rel", self~tvItem(a, 1), msg))
::method tv_getSpecificItem unguarded        -- root, selected, firstVisible, dropHighlighted
  use arg self_, msg
  return self~tvHandle(self~op(self_, "tv.special", msg))
::method tv_itemText unguarded
  use arg self_, msg, a
  return self~op(self_, "tv.text", self~tvItem(a, 1))
::method tv_itemInfo unguarded
  use arg self_, msg, a
  info = self~op(self_, "tv.info", self~tvItem(a, 1))
  if info == "" then return -1
  sep = self~sep
  parse var info text (sep) children (sep) state
  p = self_~oodPeer
  h = self~tvItem(a, 1)
  images = p~dlg~store[p~id "tvimg" h]
  if images == .nil then images = .array~of(-1, -1)
  d = .stem~new("InternalTVItemInfo")      -- a stem, as upstream answers: info.!Text, info.!State ...
  d["!TEXT"] = text
  d["!CHILDREN"] = (children > 0)
  d["!IMAGE"] = images[1]
  d["!SELECTEDIMAGE"] = images[2]
  d["!STATE"] = state
  d["!ITEMDATA"] = self~itemData(p~dlg, p~id, h)
  return d
::method tv_modify unguarded       -- modify(item, label, image, selectedImage, opts, children, userData)
  use arg self_, msg, a
  if a~hasIndex(1) then h = self~tvItem(a, 1)
  else h = self~op(self_, "tv.special", "SELECTED")
  flag = ""
  if a~hasIndex(2) then flag = flag"T"
  if a~hasIndex(5) then flag = flag"O"
  change = flag || self~sep || self~opt(a, 2) || self~sep || self~opt(a, 5)~upper
  if a~hasIndex(3) | a~hasIndex(4) then do       -- the image indexes
    p = self_~oodPeer
    images = p~dlg~store[p~id "tvimg" h]
    if images == .nil then images = .array~of(-1, -1)
    if a~hasIndex(3) then images[1] = a[3]
    if a~hasIndex(4) then images[2] = a[4]
    p~dlg~store[p~id "tvimg" h] = images
  end
  if a~hasIndex(7) then self~setItemDataOf(self_~oodPeer~dlg, self_~oodPeer~id, h, a[7])
  if self~op(self_, "tv.modify", h, change) == 1 then return 0
  return -1
::method tv_selectItem unguarded   -- select, makeFirstVisible, dropHighlight
  use arg self_, msg, a
  select
    when msg == "DROPHIGHLIGHT" then answer = self~op(self_, "tv.drop", self~tvItem(a, 1))
    when msg == "MAKEFIRSTVISIBLE" then answer = self~op(self_, "tv.top", self~tvItem(a, 1))
    otherwise answer = self~op(self_, "tv.select", self~tvItem(a, 1))
  end
  if answer == 1 then return 0
  return 1
::method tv_getItemData unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  return self~itemData(p~dlg, p~id, self~tvItem(a, 1))
::method tv_setItemData unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  value = .nil
  if a~hasIndex(2) then value = a[2]
  old = self~itemData(p~dlg, p~id, self~tvItem(a, 1))
  self~setItemDataOf(p~dlg, p~id, self~tvItem(a, 1), value)
  return old

/*---- Tab ---------------------------------------------------------------------------------*/
::method tab_insert unguarded      -- insert(index, label, imageIndex, userData)
  use arg self_, msg, a
  at = -1
  if a~hasIndex(1) then at = a[1]
  index = self~op(self_, "tab.ins", at, self~opt(a, 2))
  if a~hasIndex(3) then if a[3]~datatype("W") then self~op(self_, "tab.icon", index, a[3])
  return index
::method tab_addSequence unguarded
  use arg self_, msg, a
  last = -1
  do tabText over a
    last = self~op(self_, "tab.ins", -1, tabText)
  end
  return last
::method tab_addFullSeq unguarded  -- label, imageIndex, userData triples
  use arg self_, msg, a
  last = -1
  do i = 1 to a~size by 3
    last = self~op(self_, "tab.ins", -1, self~opt(a, i))
    if a~hasIndex(i + 1) then if a[i + 1]~datatype("W") then self~op(self_, "tab.icon", last, a[i + 1])
  end
  return last
::method tab_itemInfo unguarded
  use arg self_, msg, a
  count = self~wb_sendWinIntMsg(self_, "", .array~of(4868, 0, 0))
  if a[1] < 0 | a[1] >= count then return -1
  d = .directory~new
  d~text = self~op(self_, "tab.text", a[1])
  d~image = -1
  d~userData = .nil
  return d
::method tab_modify unguarded
  use arg self_, msg, a
  if a~hasIndex(2) then if self~op(self_, "tab.setText", a[1], a[2]) \== 1 then return 1
  return 0
::method tab_select unguarded
  use arg self_, msg, a
  return self~op(self_, "tab.selectText", a[1])
::method tab_selected unguarded
  use arg self_
  current = self~wb_sendWinIntMsg(self_, "", .array~of(4875, 0, 0))
  if current < 0 then return ""
  return self~op(self_, "tab.text", current)
::method tab_calcRect unguarded    -- calcDisplayRect(rect) / calcWindowRect(rect), as TCM_ADJUSTRECT
  use arg self_, msg, a
  /* calcDisplayRect: the rect is the tab control's rectangle in any coordinates (programs give
     windowRect); it becomes the area for the pages in the same coordinates.  calcWindowRect is
     the reverse.  The page answers the display area in the dialog's client pixels. */
  parse value self~op(self_, "tab.rect") with left top right bottom
  if left == "" then return .false
  parse value self~op(self_, "tab.outer") with tabLeft tabTop tabRight tabBottom
  if tabLeft == "" then return .false
  sign = 1
  if msg == "CALCWINDOWRECT" then sign = -1
  r = a[1]
  r~left += sign * (left - tabLeft)
  r~top += sign * (top - tabTop)
  r~right -= sign * (tabRight - right)
  r~bottom -= sign * (tabBottom - bottom)
  return .true
::method tab_setItemSize unguarded
  return .Size~new
::method tab_setPadding unguarded
  return 0

/*---- WindowBase: dialogs and controls -----------------------------------------*/
::method wb_init_windowBase unguarded
  return 0
::method wb_getInitCode unguarded
  use arg self_
  p = self_~oodPeer
  if p~isA(.OodDlg) then return p~initCode
  return 0
::method wb_setInitCode unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  if p~isA(.OodDlg) then p~initCode = a[1]
  return
::method wb_getHwnd unguarded
  use arg self_
  p = self_~oodPeer
  if p~isA(.OodDlg) then if \p~live then return 0
  return p~hwnd
::method dlgOf unguarded
  use arg obj
  p = obj~oodPeer
  if p~isA(.OodDlg) then return p
  return p~dlg
::method wb_getSizeX unguarded
  use arg self_
  return self~dlgOf(self_)~sizeX
::method wb_setSizeX unguarded
  use arg self_, msg, a
  self~dlgOf(self_)~sizeX = a[1]
  return
::method wb_getSizeY unguarded
  use arg self_
  return self~dlgOf(self_)~sizeY
::method wb_setSizeY unguarded
  use arg self_, msg, a
  self~dlgOf(self_)~sizeY = a[1]
  return
::method wb_getFactorX unguarded
  use arg self_
  return self~dlgOf(self_)~factorX
::method wb_setFactorX unguarded
  use arg self_, msg, a
  self~dlgOf(self_)~factorX = a[1]
  return
::method wb_getFactorY unguarded
  use arg self_
  return self~dlgOf(self_)~factorY
::method wb_setFactorY unguarded
  use arg self_, msg, a
  self~dlgOf(self_)~factorY = a[1]
  return
::method wb_getPixelCX unguarded
  use arg self_
  return self~dlgOf(self_)~pixelCX
::method wb_getPixelCY unguarded
  use arg self_
  return self~dlgOf(self_)~pixelCY

::method wb_getText unguarded      -- getText, title
  use arg self_
  return self~op(self_, "getText")
::method wb_setText unguarded      -- setText, setTitle, title=
  use arg self_, msg, a
  if self~op(self_, "setText", a[1]) == 1 then return 0
  return 1
::method wb_enable unguarded       -- enable, disable
  use arg self_, msg
  self~op(self_, "enable", (msg == "ENABLE"))
  return 0
::method wb_isEnabled unguarded
  use arg self_
  return self~op(self_, "isEnabled") == 1
::method wb_show unguarded         -- show, hide
  use arg self_, msg
  if msg == "HIDE" then self~op(self_, "hide")
  else self~op(self_, "show")
  return 0
::method wb_showFast unguarded
  use arg self_, msg
  if msg == "HIDEFAST" then self~op(self_, "hide")
  else self~op(self_, "show")
  return 0
::method wb_isVisible unguarded
  use arg self_
  return self~op(self_, "isVisible") == 1
::method wb_display unguarded
  use arg self_, msg, a
  how = self~opt(a, 1)~upper
  if how~pos("HIDE") > 0 then self~op(self_, "hide")
  else self~op(self_, "show")
  return 0
::method wb_redraw unguarded
  return 0
::method wb_redrawClient unguarded
  return 0
::method wb_updateWindow unguarded
  return 0
::method wb_clear unguarded
  return 0
::method wb_foreGroundWindow unguarded
  return 0

::method wb_windowRect unguarded    -- of this window, or of the window whose handle is given
  use arg self_, msg, a
  if a~hasIndex(1) then do
    handle = self~number(a[1])
    owner = self~dialogOf(handle % 65536)
    if owner == .nil then return .Rect~new
    answer = self~ctlOp(owner, handle // 65536, "rect")
  end
  else answer = self~op(self_, "rect")
  parse var answer left top right bottom
  if left == "" then return .Rect~new
  return .Rect~new(left, top, right, bottom)
::method lv_hitTestInfo unguarded  -- hitTestInfo(point | x, y [, info]): the index of the item there, -1 for none
  use arg self_, msg, a
  if \a~hasIndex(1) then return -1
  at = 2
  if a[1]~isA(.String) then do
    x = a[1]
    y = 0
    if a~hasIndex(2) then y = a[2]
    at = 3
  end
  else do
    x = a[1]~x
    y = a[1]~y
  end
  parse value self~op(self_, "lv.hit", x, y) with row col .
  if row == "" then row = -1
  if a~hasIndex(at) then if a[at]~isA(.directory) then do
    info = a[at]
    info~info = "OnLabel OnItem"
    if row < 0 then info~info = "NoWhere"
    info~infoEx = ""
    info~subItem = col
    info~group = -1
  end
  return row
::method wb_mapWindowPoints unguarded   -- mapWindowPoints(hwndTo, point | rect): from this window's client area to that one's (0: the page)
  use arg self_, msg, a
  parse value self~op(self_, "rect") with fromLeft fromTop .
  if fromLeft == "" then return .false
  toLeft = 0
  toTop = 0
  handle = 0
  if a~hasIndex(1) then if a[1] \== .nil then handle = self~number(a[1])
  if handle \== 0 then do
    owner = self~dialogOf(handle % 65536)
    if owner == .nil then return .false
    parse value self~ctlOp(owner, handle // 65536, "rect") with toLeft toTop .
    if toLeft == "" then return .false
  end
  dx = fromLeft - toLeft
  dy = fromTop - toTop
  what = a[2]
  if what~isA(.Rect) then do
    what~left = what~left + dx
    what~right = what~right + dx
    what~top = what~top + dy
    what~bottom = what~bottom + dy
  end
  else do
    what~x = what~x + dx
    what~y = what~y + dy
  end
  return .true
::method wb_clientRect unguarded    -- of this window, or of the window whose handle is given
  use arg self_, msg, a
  if a~hasIndex(1) then do
    handle = self~number(a[1])
    owner = self~dialogOf(handle % 65536)
    if owner == .nil then return .Rect~new
    answer = self~ctlOp(owner, handle // 65536, "clientRect")
  end
  else answer = self~op(self_, "clientRect")
  parse var answer left top right bottom
  if left == "" then return .Rect~new
  return .Rect~new(left, top, right, bottom)
::method wb_getSizePos unguarded   -- getRealPos, getRealSize
  use arg self_, msg
  parse value self~op(self_, "rect") with left top right bottom
  if left == "" then do
    if msg == "GETREALPOS" then return .Point~new
    return .Size~new
  end
  if msg == "GETREALPOS" then return .Point~new(left, top)
  return .Size~new(right - left, bottom - top)
::method wb_resizeMove unguarded   -- moveTo(point | x, y), resizeTo(size | w, h)
  use arg self_, msg, a
  first = a[1]
  if first~isA(.String) then do
    v1 = first
    v2 = a[2]
  end
  else if msg == "MOVETO" then do
    v1 = first~x
    v2 = first~y
  end
  else do
    v1 = first~width
    v2 = first~height
  end
  if msg == "MOVETO" then self~op(self_, "move", v1, v2)
  else self~op(self_, "size", v1, v2)
  return 0
::method wb_setRect unguarded      -- setRect(point, size, opts) and its variations
  use arg self_, msg, a
  opts = ""
  nums = .array~new
  do i = 1 to a~items
    v = a[i]
    select
      when v~isA(.String) then do
        if v~datatype("N") then nums~append(v)
        else opts = v~upper
      end
      when v~hasMethod("WIDTH") then do
        nums~append(v~width)
        nums~append(v~height)
      end
      when v~hasMethod("RIGHT") then do
        nums~append(v~left); nums~append(v~top)
        nums~append(v~right - v~left); nums~append(v~bottom - v~top)
      end
      otherwise do
        nums~append(v~x)
        nums~append(v~y)
      end
    end
  end
  if nums~items < 4 then return .false
  if opts~pos("NOMOVE") == 0 then self~op(self_, "move", nums[1], nums[2])
  if opts~pos("NOSIZE") == 0 then self~op(self_, "size", nums[3], nums[4])
  return .true

/* Win32 messages: a control's go to the page; a dialog's few are done here. */
::method wb_sendWinIntMsg unguarded
  use arg self_, msg, a
  if msg == "SENDWININTMSGH" then do        -- sendWinIntMsgH answers a handle, as upstream (v0.40.1)
    answer = self~wb_sendWinIntMsg(self_, "SENDWININTMSG", a)
    return "0x"d2x(answer~abs)~right(16, "0")
  end
  t = self~target(self_)
  if a~hasIndex(4) then if a[4] \== "" & a[4] \== 0 then do  -- a window's handle: the message goes to it (setControlFont)
    w = self~windowOfHandle(a[4])
    if w \== .nil then t = w
  end
  code = self~number(a[1])
  wParam = 0
  lParam = 0
  if a~hasIndex(2) then wParam = self~number(a[2])
  if a~hasIndex(3) then lParam = self~number(a[3])
  if code == 48 then do                         -- WM_SETFONT: wParam a font handle, to a dialog or a control (v0.40.1)
    answer = self~userMessage(t[1], t[2], code, wParam, lParam)
    if answer \== .nil then return answer
    font = .nil
    if a~hasIndex(2) then font = self~fontOf(a[2])
    if font == .nil then font = self~fontOf("0x"d2x(wParam)~right(16, "0"))
    if font \== .nil & t[1]~live then self~web~op(t[1]~key, t[2], "pointFont", font[1], font[2], font[3])
    return 0
  end
  if t[2] == 0 then do
    answer = self~userMessage(t[1], 0, code, wParam, lParam)
    if answer \== .nil then return answer
    select
      when code == 40 then self~ctlOp(t[1], 0, "tab", (wParam == 0))        -- WM_NEXTDLGCTL
      when code == 1025 then self~ctlOp(t[1], 0, "default", wParam)         -- DM_SETDEFID
      when code == 1129 | code == 1130 then do                              -- PSM_RESTARTWINDOWS, PSM_REBOOTSYSTEM (v0.40.1)
        sheet = t[1]~sheet
        if sheet \== .nil then do               -- execute answers ID_PSRESTARTWINDOWS 2 or ID_PSREBOOTSYSTEM 3
          need = code - 1127
          if sheet~restart == .nil then sheet~restart = 0
          sheet~restart = max(sheet~restart, need)
        end
      end
      when code == 1160 then return 0           -- PSM_RECALCPAGESIZES: 0, as Windows answers it whatever its documentation says (JM, CI on 10.0.26100)
      when code == 1026 then self~ctlOp(t[1], 0, "reposition")             -- DM_REPOSITION: back onto the page
      otherwise nop                             -- DM_REPOSITION and the rest: answered 0
    end
    return 0
  end
  return self~winMsg(t[1], t[2], code, wParam, lParam)
::method wb_sendWinUintMsg unguarded
  forward message "wb_sendWinIntMsg"
::method wb_sendMessage unguarded
  forward message "wb_sendWinIntMsg"
::method wb_getWindowLong_pvt unguarded
  use arg self_, msg, a
  t = self~target(self_)
  if a[1] == -12 then return t[2]
  return 0
::method wb_setWindowLong_pvt unguarded
  return 0

/*---- controls ------------------------------------------------------------------*/
/* In-place editing: an edit or combo box made the child of a list-view.
   setParent(control): this control is shown on that one and placed in its client area.
   isGrandChild(method, wantTab): RETURN, ESCAPE, (TAB) and losing the focus go to the
   dialog's method (id, "enter" | "escape" | "tab" | "killfocus", control). */
::method dlgctrl_setParent unguarded
  use arg self_, msg, a
  parent = a[1]
  if \parent~hasMethod("oodPeer") then return .false
  if \parent~oodPeer~isA(.OodCtl) then return .false
  return (self~op(self_, "setParent", parent~oodPeer~id) == 1)
::method e_isGrandchild unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  method = "onEditGrandChildEvent"
  if self_~isA(self~classOf("ComboBox")) then method = "onComboBoxGrandChildEvent"   -- (the edit of a combo box reports as an edit)
  if a~hasIndex(1) then if a[1] \== "" then method = a[1]
  wantTab = .false
  if a~hasIndex(2) then wantTab = (a[2] == .true)
  p~dlg~store["GC" p~id] = .array~of(method, self_)
  return (self~op(self_, "grandChild", wantTab) == 1)
::method cb_getEditControl unguarded   -- the edit part of a combo box as an Edit object; .nil for a drop-down list
  use arg self_
  p = self_~oodPeer
  if \p~dlg~live then return .nil
  if self~op(self_, "isDropList") == 1 then return .nil
  cached = p~dlg~controls[p~id "COMBOEDIT"]
  if cached \== .nil then return cached
  edit = self~classOf("Edit")~new(p~dlg~rexxSelf, p~id, .OodCtl~new(p~dlg, p~id, "EDIT"))
  p~dlg~controls[p~id "COMBOEDIT"] = edit
  return edit
::method cb_setMinVisible unguarded    -- the rows of the dropped list: the browser decides; the number is kept
  use arg self_, msg, a
  self_~oodPeer~dlg~store["CBMINVISIBLE" self_~oodPeer~id] = a[1]
  return .true
::method cb_getMinVisible unguarded
  use arg self_
  count = self_~oodPeer~dlg~store["CBMINVISIBLE" self_~oodPeer~id]
  if count == .nil then return 30
  return count
::method cb_isGrandchild unguarded
  forward message "e_isGrandchild"
::method grandChildEvent unguarded
  use arg key, id, what
  d = self~dialogOf(key)
  if d == .nil then return
  entry = d~store["GC" id]
  if entry == .nil then return
  self~invoke(d~rexxSelf, entry[1], .array~of(id, what, entry[2]))
::method tv_getItemRect unguarded      -- getItemRect(item, rect, textOnly): the item's row in the tree-view's client area
  use arg self_, msg, a
  textOnly = 0
  if a~hasIndex(3) then textOnly = (a[3] == .true)
  parse value self~op(self_, "tv.rect", self~tvItem(a, 1), textOnly) with left top right bottom .
  if left == "" then return .false       -- (the item is not shown)
  a[2]~left = left
  a[2]~top = top
  a[2]~right = right
  a[2]~bottom = bottom
  return .true
::method tv_hitTestInfo unguarded      -- hitTestInfo(point | x, y): a directory with HITEM and LOCATION
  use arg self_, msg, a
  if a[1]~isA(.String) then parse value a[1] a[2] with x y .
  else do
    x = a[1]~x
    y = a[1]~y
  end
  parse value self~op(self_, "tv.hit", x, y) with h location
  info = .directory~new
  info~hItem = self~tvHandle(h)
  info~location = location~strip
  return info
::method lv_getItemRect unguarded      -- getItemRect(index, part): a .Rect in the list-view's client area
  use arg self_, msg, a
  parse value self~op(self_, "lv.rect", a[1], "") with left top right bottom .
  if left == "" then return .nil
  return self~classOf("Rect")~new(left, top, right, bottom)
::method lv_getSubitemRect unguarded   -- getSubitemRect(index, subIndex, part)
  use arg self_, msg, a
  parse value self~op(self_, "lv.rect", a[1], a[2]) with left top right bottom .
  if left == "" then return .nil
  return self~classOf("Rect")~new(left, top, right, bottom)
/* setTabulators(stops...) of a list box, setListTabulators(id, stops...) of a dialog:
   the tab stops in dialog units; one stop is repeated.  0 on success. */
::method generic_setListTabulators unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  first = 1
  if p~isA(.OodCtl) then do
    d = p~dlg
    id = p~id
  end
  else do
    d = p
    if \a~hasIndex(1) then return -1
    id = self~resolveId(self_, a[1])
    if id < 1 then return -1
    first = 2
  end
  if \d~live then return -1
  stops = ""
  do i = first to a~size
    if \a~hasIndex(i) then iterate
    if \a[i]~datatype("N") then iterate
    stops = stops (a[i] * d~factorX)~format(, 0)
  end
  if stops~words == 1 then do      -- one stop: every multiple of it
    one = stops~strip
    stops = ""
    do k = 1 to 12
      stops = stops (one * k)
    end
  end
  self~ctlOp(d, id, "tabStops", stops~strip)
  return 0
::method dlgctrl_assignFocus unguarded
  use arg self_
  self~op(self_, "focus")
  return 0
::method dlgctrl_tabGroup unguarded
  return 0
::method dlgctrl_setColor unguarded
  use arg self_, msg, a
  self~op(self_, "color", self~colorOf(a[1]), self~colorOf(self~opt(a, 2)))
  return 0
::method colorOf unguarded         -- a palette index or COLORREF as a CSS colour
  use arg v
  if v == "" then return ""
  if \v~datatype("W") then return ""
  palette = "#000000 #800000 #008000 #808000 #000080 #800080 #008080 #c0c0c0 #c0dcc0 #a6caf0 #fffbf0 #a0a0a4 #808080 #ff0000 #00ff00 #ffff00 #0000ff #ff00ff #00ffff #ffffff"
  if v >= 0 then if v < 20 then return palette~word(v + 1)
  red = v // 256
  green = (v % 256) // 256
  blue = (v % 65536) // 256
  return "rgb(" || red || "," || green || "," || blue || ")"

::method rb_checkInGroup_cls unguarded  -- .RadioButton~checkInGroup(dlg, idFirst, idLast, idCheck): CheckRadioButton()
  use arg self_, msg, a
  dlg = a[1]
  d = dlg~oodPeer
  first = self~resolveId(dlg, a[2])
  last = self~resolveId(dlg, a[3])
  check = -1
  if a~hasIndex(4) then check = self~resolveId(dlg, a[4])
  if first < 0 | last < first then return 1
  do id = first to last
    self~winMsg(d, id, 241, (id == check))        -- BM_SETCHECK
  end
  return 0
::method rb_check unguarded
  use arg self_
  self~wb_sendWinIntMsg(self_, "", .array~of(241, 1, 0))
  return 0
::method rb_uncheck unguarded
  use arg self_
  self~wb_sendWinIntMsg(self_, "", .array~of(241, 0, 0))
  return 0
::method rb_checked unguarded
  use arg self_
  return self~wb_sendWinIntMsg(self_, "", .array~of(240, 0, 0)) == 1
::method rb_getCheckState unguarded
  use arg self_
  state = self~wb_sendWinIntMsg(self_, "", .array~of(240, 0, 0))
  if state == 1 then return "CHECKED"
  if state == 2 then return "INDETERMINATE"
  return "UNCHECKED"
::method rb_isChecked unguarded
  forward message "rb_getCheckState"
::method rb_indeterminate unguarded
  use arg self_
  self~wb_sendWinIntMsg(self_, "", .array~of(241, 2, 0))
  return 0
::method ckbx_isIndeterminate unguarded
  use arg self_
  return self~wb_sendWinIntMsg(self_, "", .array~of(240, 0, 0)) == 2
::method ckbx_setIndeterminate unguarded
  use arg self_
  self~wb_sendWinIntMsg(self_, "", .array~of(241, 2, 0))
  return 0

::method e_isSingleLine unguarded
  use arg self_
  p = self_~oodPeer
  return self~kindOpts(p~dlg, p~id)~pos("MULTILINE") == 0
::method e_selection unguarded
  use arg self_
  parse value self~op(self_, "sel") with first last
  d = .directory~new
  d~startChar = first
  d~endChar = last
  return d
::method e_replaceSelText unguarded
  use arg self_, msg, a
  self~op(self_, "replaceSel", a[1])
  return 0
::method e_getLine unguarded
  use arg self_, msg, a
  return self~op(self_, "line", a[1])
::method e_setCue unguarded
  use arg self_, msg, a
  self~op(self_, "cue", a[1])
  return 0

::method lb_add unguarded          -- positions are one-based in Rexx
  use arg self_, msg, a
  return self~op(self_, "add", a[1]) + 1
::method lb_insert unguarded
  use arg self_, msg, a
  at = -1
  if a~hasIndex(1) then at = a[1] - 1
  return self~op(self_, "insert", at, a[2]) + 1
::method lb_getText unguarded
  use arg self_, msg, a
  return self~op(self_, "itemText", a[1] - 1)
::method lb_find unguarded
  use arg self_, msg, a
  start = -1
  if a~hasIndex(2) then start = a[2] - 1
  exact = 0
  if a~hasIndex(3) then if a[3]~left(1)~upper == "E" | a[3] == 1 then exact = 1
  return self~op(self_, "find", a[1], start, exact) + 1
::method lb_select unguarded
  use arg self_, msg, a
  return self~op(self_, "selectText", a[1]) + 1
::method lb_selectedIndex unguarded
  use arg self_
  return self~wb_sendWinIntMsg(self_, "", .array~of(392, 0, 0)) + 1
::method lb_selectIndex unguarded
  use arg self_, msg, a
  at = 0
  if a~hasIndex(1) then at = a[1]
  p = self_~oodPeer
  if self~listMulti(p~dlg, p~id) then do
    if at == 0 then self~winMsg(p~dlg, p~id, 389, 0, -1)
    else self~winMsg(p~dlg, p~id, 389, 1, at - 1)
    return at
  end
  return self~winMsg(p~dlg, p~id, 390, at - 1) + 1
::method lb_deselectIndex unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  at = 0
  if a~hasIndex(1) then at = a[1]
  self~winMsg(p~dlg, p~id, 389, 0, at - 1)
  return 0
::method lb_isSingleSelection unguarded
  use arg self_
  p = self_~oodPeer
  return \self~listMulti(p~dlg, p~id)

::method cb_add unguarded
  forward message "lb_add"
::method cb_insert unguarded
  forward message "lb_insert"
::method cb_getText unguarded
  forward message "lb_getText"
::method cb_find unguarded
  forward message "lb_find"
::method cb_select unguarded
  forward message "lb_select"
::method cb_isDropDown unguarded   -- isDropDown, isDropDownList, isSimple
  use arg self_, msg
  p = self_~oodPeer
  opts = self~kindOpts(p~dlg, p~id)
  isList = (opts~pos("LIST") > 0)
  isSimple = (opts~pos("SIMPLE") > 0)
  if msg == "ISDROPDOWNLIST" then return isList
  if msg == "ISSIMPLE" then return isSimple
  if isList then return .false
  return \isSimple

::method pbc_setFullRange unguarded
  use arg self_, msg, a
  low = 0
  high = 100
  if a~hasIndex(1) then do
    first = a[1]
    if first~isA(.String) then low = first
    else do
      low = first~min
      high = first~max
    end
  end
  if a~hasIndex(2) then high = a[2]
  self~wb_sendWinIntMsg(self_, "", .array~of(1030, low, high))
  return 0
::method pbc_getFullRange unguarded
  use arg self_
  d = .directory~new
  d~min = self~wb_sendWinIntMsg(self_, "", .array~of(1031, 1, 0))
  d~max = self~wb_sendWinIntMsg(self_, "", .array~of(1031, 0, 0))
  return d
::method pbc_setMarquee unguarded
  return .true

/*---- the system menu: its close item ------------------------------------------------*/
::method sysMenu_init unguarded
  use arg self_, msg, a
  self_~oodPeer = a[1]             -- the dialog whose system menu this is
  return 0
::method menu_disable unguarded
  use arg self_, msg, a
  target = self_~oodPeer
  if target~isA(.OodMenu) then return self~menuFlag(self_, a, "GRAYED", "")
  if a[1] == 61536 then self~op(target, "closeBox", 0)
  return .true
::method menu_enable unguarded
  use arg self_, msg, a
  target = self_~oodPeer
  if target~isA(.OodMenu) then return self~menuFlag(self_, a, "", "GRAYED DISABLED")
  if a[1] == 61536 then self~op(target, "closeBox", 1)
  return .true

/*---- menus ---------------------------------------------------------------------------*/
::method newMenu unguarded         -- the state of a menu object
  use arg self_, isBar, rxID
  m = .OodMenu~new(self_, isBar)
  if rxID \== .nil then do
    id = self~resolveId(.nil, rxID)
    if id \== -1 then m~wID = id
  end
  self_~oodPeer = m
  return m

::method userMenu_init unguarded   -- UserMenuBar~new(id, helpID, count, autoConnect, methodName)
  use arg self_, msg, a
  rxID = .nil
  if a~hasIndex(1) then rxID = a[1]
  m = self~newMenu(self_, .true, rxID)
  if a~hasIndex(4) then m~autoConnect = (a[4] == .true)
  m~autoMethod = self~opt(a, 5)
  return
::method userMenu_complete unguarded
  return .true
::method scriptMenu_init unguarded -- ScriptMenuBar~new(rcFile, id, helpID, count, connect, attachTo)
  use arg self_, msg, a
  rxID = .nil
  if a~hasIndex(2) then rxID = a[2]
  m = self~newMenu(self_, .true, rxID)
  connect = .false
  if a~hasIndex(5) then connect = (a[5] == .true)
  menuName = ""
  if m~wID == -1 then if a~hasIndex(2) then menuName = a[2]
  self_~load(a[1], m~wID, connect, 100, \a~hasIndex(2), menuName)
  if a~hasIndex(6) then self~menuBar_attachTo(self_, "", .array~of(a[6]))
  return
::method popMenu_init unguarded
  use arg self_, msg, a
  rxID = .nil
  if a~hasIndex(1) then rxID = a[1]
  self~newMenu(self_, .false, rxID)
  return
::method binMenu_init unguarded    -- BinaryMenuBar~new(src, id, helpID, attachTo, autoConnect, methodName)
  use arg self_, msg, a
  -- src .nil, or left out: an empty menu bar that the program fills, as upstream; no reader is needed
  -- (upstream's BinaryMenuBar and employe9menuDyn samples)
  empty = \a~hasIndex(1)
  if \empty then empty = (a[1] == .nil)
  src = ""
  if \empty then do
    provider = self~needProvider("a BinaryMenuBar")
    src = a[1]
    if \src~isA(.String) then src = src~library   -- a ResDialog: the menu is in its module
  end
  rxID = .nil
  if a~hasIndex(2) then rxID = a[2]
  m = self~newMenu(self_, .true, rxID)
  owner = .nil
  if a~hasIndex(1) then if \a[1]~isA(.String) then owner = a[1]
  if m~wID == -1 then if rxID \== .nil then m~wID = self~resolveId(owner, rxID)
  records = .array~new
  if \empty then records = provider~menuTemplate(self~path(src), m~wID)
  if records == .nil then return       -- (no such menu in the module: as before)
  path = .array~of(m)                  -- the menu being filled at each depth
  do r over records
    popup = .nil
    item = self~menuItem(r~id, r~text, r~flags, .nil)
    path[r~depth + 1]~items~append(item)
    path[r~depth + 2] = .nil
    item~popup = .OodMenu~new(.nil, .false)
    item~popup~owner = path[r~depth + 1]
    path[r~depth + 2] = item~popup
  end
  self~menuPrune(m)
  if a~hasIndex(5) then m~autoConnect = (a[5] == .true)
  m~autoMethod = self~opt(a, 6)
  if a~hasIndex(4) then self~menuBar_attachTo(self_, "", .array~of(a[4]))
  return
::method menuPrune unguarded       -- an item whose popup stayed empty is a command item
  use arg m
  do item over m~items
    if item~popup \== .nil then do
      if item~popup~items~items == 0 then item~popup = .nil
      else self~menuPrune(item~popup)
    end
  end
::method menu_menuInit_pvt unguarded
  return 0

/* The menu template: items arrive in order, END closes a level. */
::method templateAdd unguarded
  use arg m, item, opts
  frame = m~stack~peek
  if frame == .nil then return .false
  frame[1]~items~append(item)
  ends = (opts~wordPos("END") > 0)
  if item~popup \== .nil then m~stack~push(.array~of(item~popup, ends))
  else if ends then do
    do while m~stack~items > 0
      closed = m~stack~pull
      if \closed[2] then leave
    end
  end
  return .true
::method menuItem unguarded
  use arg rxID, text, opts, popup
  item = .directory~new
  id = self~resolveId(.nil, rxID)
  item~id = id
  item~text = text
  item~flags = opts~upper
  item~popup = popup
  return item
::method menuTemplate_addPopup unguarded
  use arg self_, msg, a
  m = self_~oodPeer
  sub = .OodMenu~new(.nil, .false)
  return self~templateAdd(m, self~menuItem(a[1], a[2], self~opt(a, 3), sub), self~opt(a, 3)~upper)
::method menuTemplate_addItem unguarded
  use arg self_, msg, a
  m = self_~oodPeer
  item = self~menuItem(a[1], a[2], self~opt(a, 3), .nil)
  if a~hasIndex(4) then if a[4] \== "" then m~pending~append(.array~of(item~id, a[4]))
  return self~templateAdd(m, item, self~opt(a, 3)~upper)
::method menuTemplate_addSeparator unguarded
  use arg self_, msg, a
  m = self_~oodPeer
  rxID = 0
  if a~hasIndex(1) then rxID = a[1]
  return self~templateAdd(m, self~menuItem(rxID, "", "SEPARATOR" self~opt(a, 2), .nil), self~opt(a, 2)~upper)
::method menuTemplate_isComplete unguarded
  use arg self_
  return self_~oodPeer~stack~items == 0

/* Find an item: (menu, position) or .nil.  By ID the popups are searched too. */
::method menuFind unguarded
  use arg m, rxID, byPosition
  if byPosition then do
    if \rxID~datatype("W") then return .nil
    if rxID < 1 | rxID > m~items~items then return .nil
    return .array~of(m, rxID)
  end
  id = self~resolveId(.nil, rxID)
  do i = 1 to m~items~items
    item = m~items[i]
    if item~id == id then if item~flags~wordPos("SEPARATOR") == 0 | id \== 0 then return .array~of(m, i)
    if item~popup \== .nil then do
      found = self~menuFind(item~popup, rxID, .false)
      if found \== .nil then return found
    end
  end
  return .nil
::method menuItemOf unguarded
  use arg self_, a, idArg, posArg
  byPosition = .false
  if a~hasIndex(posArg) then byPosition = (a[posArg] == .true)
  found = self~menuFind(self_~oodPeer, a[idArg], byPosition)
  if found == .nil then return .nil
  return found[1]~items[found[2]]
::method menuInsert unguarded
  use arg self_, before, item, byPosition
  m = self_~oodPeer
  found = self~menuFind(m, before, byPosition)
  if found == .nil then m~items~append(item)
  else if found[2] == 1 then found[1]~items~insert(item, .nil)
  else found[1]~items~insert(item, found[2] - 1)
  self~menuSync(m)
  return .true
::method menu_insertItem unguarded -- insertItem(before, id, text, stateOpts, typeOpts, byPosition, connect, methodName)
  use arg self_, msg, a
  m = self_~oodPeer
  item = self~menuItem(a[2], a[3], self~opt(a, 4) self~opt(a, 5), .nil)
  byPosition = .false
  if a~hasIndex(6) then byPosition = (a[6] == .true)
  if a~hasIndex(7) then if a[7] == .true then do
    method = self~opt(a, 8)
    if method == "" then method = self~menu_itemTextToMethodName(self_, "", .array~of(a[3]))
    self~menuConnect(m, item~id, method, .nil)
  end
  return self~menuInsert(self_, a[1], item, byPosition)
::method menu_insertPopup unguarded -- insertPopup(before, id, popup, text, stateOpts, typeOpts, byPosition)
  use arg self_, msg, a
  sub = a[3]~oodPeer
  sub~owner = self_~oodPeer
  byPosition = .false
  if a~hasIndex(7) then byPosition = (a[7] == .true)
  return self~menuInsert(self_, a[1], self~menuItem(a[2], a[4], self~opt(a, 5) self~opt(a, 6), sub), byPosition)
::method menu_insertSeparator unguarded
  use arg self_, msg, a
  byPosition = .false
  if a~hasIndex(3) then byPosition = (a[3] == .true)
  return self~menuInsert(self_, a[1], self~menuItem(a[2], "", "SEPARATOR", .nil), byPosition)
::method menuRemove unguarded
  use arg self_, a
  byPosition = .false
  if a~hasIndex(2) then byPosition = (a[2] == .true)
  found = self~menuFind(self_~oodPeer, a[1], byPosition)
  if found == .nil then return .false
  found[1]~items~delete(found[2])
  self~menuSync(self_~oodPeer)
  return .true
::method menu_removeItem unguarded
  use arg self_, msg, a
  return self~menuRemove(self_, a)
::method menu_removeSeparator unguarded
  use arg self_, msg, a
  return self~menuRemove(self_, a)
::method menu_deletePopup unguarded
  use arg self_, msg, a
  return self~menuRemove(self_, a)
::method menu_removePopup unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return 0
  popup = item~popup
  self~menuRemove(self_, a)
  if popup == .nil then return 0
  if popup~rexxSelf == .nil then return 0
  return popup~rexxSelf

::method menuFlag unguarded        -- set or clear a flag of one item or of several
  use arg self_, a, add, remove
  m = self_~oodPeer
  byPosition = .false
  if a~hasIndex(2) then byPosition = (a[2] == .true)
  ids = a[1]
  if ids~isA(.String) then ids = ids~makeArray(" ")
  ok = .true
  do rxID over ids
    found = self~menuFind(m, rxID, byPosition)
    if found == .nil then do
      ok = .false
      iterate
    end
    item = found[1]~items[found[2]]
    flags = item~flags
    do word over remove~makeArray(" ")
      p = flags~wordPos(word)
      if p > 0 then flags = flags~delWord(p, 1)
    end
    if add \== "" then if flags~wordPos(add) == 0 then flags = flags add
    item~flags = flags
  end
  self~menuSync(m)
  return ok
::method menu_check unguarded
  use arg self_, msg, a
  return self~menuFlag(self_, a, "CHECKED", "UNCHECKED")
::method menu_unCheck unguarded
  use arg self_, msg, a
  return self~menuFlag(self_, a, "", "CHECKED")
::method menu_hilite unguarded
  return .true
::method menu_unHilite unguarded
  return .true
::method menu_checkRadio unguarded -- checkRadio(start, end, check, byPosition)
  use arg self_, msg, a
  m = self_~oodPeer
  byPosition = .false
  if a~hasIndex(4) then byPosition = (a[4] == .true)
  first = self~menuFind(m, a[1], byPosition)
  last = self~menuFind(m, a[2], byPosition)
  pick = self~menuFind(m, a[3], byPosition)
  if first == .nil | last == .nil | pick == .nil then return .false
  do i = first[2] to last[2]
    item = first[1]~items[i]
    flags = item~flags
    p = flags~wordPos("CHECKED")
    if p > 0 then flags = flags~delWord(p, 1)
    if flags~wordPos("RADIO") == 0 then flags = flags "RADIO"
    if i == pick[2] then flags = flags "CHECKED"
    item~flags = flags
  end
  self~menuSync(m)
  return .true

::method menuHas unguarded
  use arg self_, a, word
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return .false
  return item~flags~wordPos(word) > 0
::method menu_isChecked unguarded
  use arg self_, msg, a
  return self~menuHas(self_, a, "CHECKED")
::method menu_isSeparator unguarded
  use arg self_, msg, a
  return self~menuHas(self_, a, "SEPARATOR")
::method menu_isDisabled unguarded
  use arg self_, msg, a
  if self~menuHas(self_, a, "DISABLED") then return .true
  return self~menuHas(self_, a, "GRAYED")
::method menu_isEnabled unguarded
  use arg self_, msg, a
  if self~menuItemOf(self_, a, 1, 2) == .nil then return .false
  return \self~menu_isDisabled(self_, msg, a)
::method menu_isPopup unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return .false
  return item~popup \== .nil
::method menu_isCommandItem unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return .false
  if item~popup \== .nil then return .false
  return item~flags~wordPos("SEPARATOR") == 0
::method menu_isValidItemID unguarded
  use arg self_, msg, a
  return self~menuItemOf(self_, a, 1, 2) \== .nil
::method menu_getItemState unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return ""
  state = "ENABLED"
  if item~flags~wordPos("GRAYED") > 0 | item~flags~wordPos("DISABLED") > 0 then state = "DISABLED GRAYED"
  if item~flags~wordPos("CHECKED") > 0 then state = state "CHECKED"
  else state = state "UNCHECKED"
  if item~flags~wordPos("DEFAULT") > 0 then state = state "DEFAULT"
  return state
::method menu_getItemType unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return ""
  if item~flags~wordPos("SEPARATOR") > 0 then return "SEPARATOR"
  if item~flags~wordPos("RADIO") > 0 then return "STRING RADIO"
  return "STRING"
::method menu_getText unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return ""
  return item~text
::method menu_setText unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 3)
  if item == .nil then return .false
  item~text = a[2]
  self~menuSync(self_~oodPeer)
  return .true
::method menu_setID unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 3)
  if item == .nil then return .false
  item~id = self~resolveId(.nil, a[2])
  self~menuSync(self_~oodPeer)
  return .true
::method menu_getCount unguarded
  use arg self_
  return self_~oodPeer~items~items
::method menu_getID unguarded
  use arg self_, msg, a
  item = self_~oodPeer~items[a[1]]
  if item == .nil then return -1
  if item~popup \== .nil then return -1
  return item~id
::method menu_getPopup unguarded
  use arg self_, msg, a
  item = self~menuItemOf(self_, a, 1, 2)
  if item == .nil then return 0
  if item~popup == .nil then return 0
  if item~popup~rexxSelf == .nil then do   -- a popup of a template: its PopupMenu object is made when asked for
    popup = self~classOf("PopupMenu")~new
    item~popup~rexxSelf = popup
    item~popup~owner = self_~oodPeer
    popup~oodPeer = item~popup
  end
  return item~popup~rexxSelf
::method menu_wID unguarded
  use arg self_
  return self_~oodPeer~wID
::method menu_getHMenu unguarded
  use arg self_
  return "0x"d2x(self_~oodPeer~identityHash~abs)~right(16, "0")
::method menu_getMenuHandle unguarded
  forward message "menu_getHMenu"
::method menu_isValidMenu unguarded
  return .true
::method menu_isValidMenuHandle unguarded
  return .true
::method menu_releaseMenuHandle unguarded
  return .true
::method menu_destroy unguarded
  use arg self_
  m = self_~oodPeer
  if m~dlg \== .nil then self~menuBar_detach(self_)
  return .true
::method menu_uninit unguarded
  return 0
::method menu_getHelpID unguarded
  return 0
::method menu_setHelpID unguarded
  return .true
::method menu_getMaxHeight unguarded
  return 0
::method menu_setMaxHeight unguarded
  return .true
::method menu_getAutoConnectStatus unguarded
  use arg self_
  d = .directory~new
  d~autoConnect = self_~oodPeer~autoConnect
  d~methodName = self_~oodPeer~autoMethod
  return d
::method menu_setAutoConnection unguarded
  use arg self_, msg, a
  self_~oodPeer~autoConnect = (a[1] == .true)
  self_~oodPeer~autoMethod = self~opt(a, 2)
  return 0
::method menu_itemTextToMethodName unguarded
  use arg self_, msg, a
  parse value a[1] with text (x2c("09")) .
  text = text~changeStr("&", "")~changeStr("...", "")
  name = ""
  do i = 1 to text~length
    ch = text~subChar(i)
    if ch~datatype("A") then name = name || ch
  end
  return name

/* Connections: to the dialog at once if there is one, else when the menu is attached. */
::method menuRoot unguarded
  use arg m
  do while m~owner \== .nil
    m = m~owner
  end
  return m
::method menuConnect unguarded
  use arg m, id, method, dlg
  if id < 1 then return .false
  root = self~menuRoot(m)
  if dlg == .nil then dlg = root~dlg
  if dlg == .nil then root~pending~append(.array~of(id, method))
  else self~addCommand(dlg, id, 0, method)
  return .true
::method menuDlgArg unguarded
  use arg a, i
  if a~hasIndex(i) then return a[i]
  return .nil
::method menu_connectCommandEvent unguarded   -- connectCommandEvent(id, methodName, dlg)
  use arg self_, msg, a
  return self~menuConnect(self_~oodPeer, self~resolveId(.nil, a[1]), a[2], self~menuDlgArg(a, 3))
::method menu_connectCommandEvent_cls unguarded
  use arg self_, msg, a
  return self~addCommand(a[3], self~resolveId(a[3], a[1]), 0, a[2])
::method menuConnectAll unguarded
  use arg m, top, method, dlg
  do item over m~items
    if item~popup \== .nil then self~menuConnectAll(item~popup, top, method, dlg)
    else if item~flags~wordPos("SEPARATOR") == 0 then do
      name = method
      if name == "" then name = self~menu_itemTextToMethodName(.nil, "", .array~of(item~text))
      if name \== "" then self~menuConnect(top, item~id, name, dlg)
    end
  end
  return .true
::method menu_connectAllCommandEvents unguarded   -- connectAllCommandEvents(methodName, dlg)
  use arg self_, msg, a
  m = self_~oodPeer
  return self~menuConnectAll(m, m, self~opt(a, 1), self~menuDlgArg(a, 2))
::method menu_connectSomeCommandEvents unguarded  -- connectSomeCommandEvents(ids, methodName, byPosition, dlg)
  use arg self_, msg, a
  m = self_~oodPeer
  byPosition = .false
  if a~hasIndex(3) then byPosition = (a[3] == .true)
  ids = a[1]
  if ids~isA(.String) then ids = ids~makeArray(" ")
  do rxID over ids
    found = self~menuFind(m, rxID, byPosition)
    if found == .nil then return .false
    item = found[1]~items[found[2]]
    name = self~opt(a, 2)
    if name == "" then name = self~menu_itemTextToMethodName(.nil, "", .array~of(item~text))
    self~menuConnect(m, item~id, name, self~menuDlgArg(a, 4))
  end
  return .true

/* The menu as the page wants it: one record per item, depth first. */
::method menuRecords unguarded
  use arg m, depth, out
  sep = self~sep
  do item over m~items
    out~append(depth || sep || item~id || sep || item~text || sep || item~flags)
    if item~popup \== .nil then self~menuRecords(item~popup, depth + 1, out)
  end
  return out
::method menuSync unguarded        -- show the menu bar's present state in the page
  use arg m
  root = self~menuRoot(m)
  if \root~isBar then return
  if root~dlg == .nil then return
  d = root~dlg~oodPeer
  if \d~live then return
  records = self~menuRecords(root, 0, .array~new)
  self~web~setMenu(d~key, records~makeString("L", x2c("1E")))
  return

::method menuBar_attachTo unguarded
  use arg self_, msg, a
  m = self_~oodPeer
  dlg = a[1]
  m~dlg = dlg
  dlg~oodPeer~menu = m
  dlg~menuBar = self_
  do entry over m~pending
    self~addCommand(dlg, entry[1], 0, entry[2])
  end
  m~pending~empty
  if m~autoConnect then self~menuConnectAll(m, m, m~autoMethod, dlg)
  self~menuSync(m)
  return .true
::method menuBar_detach unguarded
  use arg self_
  m = self_~oodPeer
  if m~dlg == .nil then return .false
  d = m~dlg~oodPeer
  if d~live then self~web~setMenu(d~key, "")
  d~menu = .nil
  m~dlg~menuBar = .nil
  m~dlg = .nil
  return .true
::method menuBar_isAttached unguarded
  use arg self_
  return self_~oodPeer~dlg \== .nil
::method menuBar_redraw unguarded
  use arg self_
  self~menuSync(self_~oodPeer)
  return .true
::method menuBar_replace unguarded
  use arg self_, msg, a
  m = self_~oodPeer
  dlg = m~dlg
  if dlg == .nil then return .nil
  self~menuBar_detach(self_)
  self~menuBar_attachTo(a[1], "", .array~of(dlg))
  return self_

/* Popup (context) menus. */
::method popMenu_assignTo unguarded
  use arg self_, msg, a
  m = self_~oodPeer
  m~dlg = a[1]
  do entry over m~pending
    self~addCommand(a[1], entry[1], 0, entry[2])
  end
  m~pending~empty
  if a~hasIndex(2) then if a[2] == .true then self~menuConnectAll(m, m, self~opt(a, 3), a[1])
  return .true
::method popMenu_isAssigned unguarded
  use arg self_
  return self_~oodPeer~dlg \== .nil
::method popMenu_track unguarded   -- track(location, dlg, ...): the ID chosen, 0 for none
  expose msgResults
  use arg self_, msg, a
  m = self_~oodPeer
  token = self~newToken
  records = self~menuRecords(m, 0, .array~new)
  where = a[1]
  self~web~popupMenu(token, where~x, where~y, records~makeString("L", x2c("1E")))
  do while \msgResults~hasIndex(token)
    event = .js~nextEvent(0.2)
    if event \== .nil then do
      event~dispatch
      self~gdiShow                    -- (v0.39.0: what an event drew while the menu or box is open appears)
    end
  end
  return msgResults~remove(token)
::method popMenu_show unguarded    -- show(location, dlg, ...): the choice arrives as the dialog's command event
  use arg self_, msg, a
  m = self_~oodPeer
  dlg = m~dlg
  if a~hasIndex(2) then dlg = a[2]
  id = self~popMenu_track(self_, msg, a)
  if id > 0 then if dlg \== .nil then self~command(dlg~oodPeer~key, id, 0)
  return .true
::method popMenu_connectContextMenu unguarded -- connectContextMenu(methodName, hwnd, dlg)
  use arg self_, msg, a
  dlg = self_~oodPeer~dlg
  if a~hasIndex(3) then dlg = a[3]
  if dlg == .nil then return .false
  return self~connectContext(dlg, a[1])
::method popMenu_connectContextMenu_cls unguarded
  use arg self_, msg, a
  return self~connectContext(a[1], a[2])
::method connectContext unguarded
  use arg dlg, method
  d = dlg~oodPeer
  d~contextMethod = method~upper
  d~cmdTable~append(.array~of(0, "CTX", ""))
  if d~live then self~web~sub(d~key, 0, "CTX")
  return .true

/*---- files: upstream's Rexx and the samples write Windows paths -----------------*/
::method path unguarded            -- "rc\CALC.RC" names rc/calc.rc: separators, and case as Windows ignores it
  use arg name
  file = name~changeStr("\", "/")
  if SysIsFile(file) then return file
  if SysIsFileDirectory(file) then return file
  parts = file~makeArray("/")
  found = ""
  if file~left(1) == "/" then found = "/"
  else found = "./"
  do part over parts
    if part == "" then iterate
    candidate = found || part
    if SysIsFile(candidate) | SysIsFileDirectory(candidate) then do
      found = candidate"/"
      iterate
    end
    match = ""
    call SysFileTree found"*", "entries.", "BO"
    do i = 1 to entries.0
      entryName = filespec("NAME", entries.i)
      if entryName~caselessEquals(part) then do
        match = entryName
        leave
      end
    end
    if match == "" then return file
    found = found || match"/"
  end
  return found~strip("T", "/")
::method stream unguarded
  use arg name
  return .stream~new(self~path(name))
::method isFile unguarded
  use arg name
  return SysIsFile(self~path(name))
::method searchPath unguarded      -- SysSearchPath("PATH", file): here the file itself, if it is there
  use arg , name
  file = self~path(name)
  if SysIsFile(file) then return file
  return ""
::method locate unguarded          -- locate(): the directory of the calling program, with its separator
  use arg program
  if program == "" then return ""
  return filespec("LOCATION", program)

/*---- routines -------------------------------------------------------------------*/
::method newToken
  expose nextToken
  nextToken = nextToken + 1
  return nextToken

::method messageDialog_rtn unguarded
  expose msgResults
  use arg , , a
  token = self~newToken
  title = "ooDialog Application Message"
  if a~hasIndex(3) then title = a[3]
  buttons = "OK"
  if a~hasIndex(4) then buttons = a[4]~space(0)~upper
  icon = ""
  if a~hasIndex(5) then icon = a[5]~strip~upper
  self~web~msgBox(token, a[1], title, buttons, icon)
  do while \msgResults~hasIndex(token)
    event = .js~nextEvent(0.2)
    if event \== .nil then do
      event~dispatch
      self~gdiShow                    -- (v0.39.0: what an event drew while the menu or box is open appears)
    end
  end
  return msgResults~remove(token)

::method fileNameDlg_rtn unguarded -- FileNameDialog(preselected, hwnd, filter, loadOrSave, title, defExt, multi, sepChar)
  use arg , , a
  saving = .false
  if a~hasIndex(4) then if a[4] \== "" then do
    first = a[4]~left(1)~upper
    saving = (first == "S" | first == "0")
  end
  multi = .false
  if \saving then if a~hasIndex(7) then if a[7] \== "" then do
    first = a[7]~left(1)~upper
    multi = (first == "M" | first == "1")
  end
  sepChar = " "
  if a~hasIndex(8) then if a[8] \== "" then sepChar = a[8]~left(1)
  dlg = self~classOf("OodFileDialog")~new(self~opt(a, 1), self~opt(a, 3), saving, self~opt(a, 5), self~opt(a, 6), multi, sepChar)
  dlg~execute("SHOWTOP")
  return dlg~chosen

/* msSleep(ms).  ooDialog runs an event method on a thread of its own, so a method that
   draws in a loop and sleeps between the steps leaves the dialog alive: its Interrupt
   button still works.  Here the event methods run on the thread that takes the page's
   events, so the sleep takes them meanwhile: the other events are handled inside it.
   (Only there: see onPumpThread.) */
::method msSleep_rtn unguarded
  use arg , , a
  numeric digits 20
  ms = a[1]
  if \ms~datatype("N") then return 0
  -- An event method that is still looping after the last dialog has gone (the
  -- user closed it meanwhile) has nothing to wait for: on Windows it would run on
  -- its own thread beside the program's end; here the program ends only when it returns.
  self~gdiShow                        -- (what was drawn before a sleep is seen during it)
  if self~handlerOutlivedDialogs then return 0
  -- Only the thread that takes the page's events may take them here.  A thread the
  -- program started itself (an animation) just sleeps: were it to run an event method
  -- inside its own sleep, a method that waits for that thread to stop would wait for ever.
  if \self~onPumpThread then do
    call SysSleep ms / 1000
    return 0
  end
  until = time("F") + ms * 1000
  do forever
    left = (until - time("F")) / 1000000
    if left <= 0 then leave
    event = .js~nextEvent(min(left, 0.05))
    if event \== .nil then do
      event~dispatch
      self~gdiShow
    end
  end
  return 0

/* Play, playSoundFile, playSoundFileInLoop and stopSoundFile (v0.44.0; until then they answered 0, success,
   and played nothing).  0 is success and 1 is failure, as in oodRoutines.cpp.  One sound at a time, as
   sndPlaySound has it: a new one ends the one before.  A wait for the end of the sound takes the page's events
   meanwhile, as msSleep does.  A renderer without sound answers 1. */
::method play_rtn unguarded
  use arg , name, a
  if \self~hasSound then return 1
  if name == "STOPSOUNDFILE" | \a~hasIndex(1) then do
    self~web~soundStop("play")
    return 0
  end
  file = self~soundFile(a[1])
  if file == "" then return 1
  modifier = ""
  if a~hasIndex(2) then modifier = a[2]~string~upper
  again = (name == "PLAYSOUNDFILEINLOOP" | (name == "PLAY" & modifier == "LOOP"))
  stream = .stream~new(file)
  if stream~open("READ") \== "READY:" then return 1
  bytes = stream~charIn(1, stream~chars)
  stream~close
  self~web~soundStop("play")
  ms = self~web~soundLoad("play", "data:audio/wav;base64,"bytes~encodeBase64)
  if \ms~datatype("W") then return 1
  if ms <= 0 then return 1
  if self~web~soundPlay("play", 1, 0, again) \== 1 then return 1
  if \again, modifier~left(1) \== "Y" then self~msSleep_rtn(.nil, name, .array~of(ms))
  return 0

::method hasSound unguarded        -- can the renderer play?  (asked once)
  expose hasSound
  if var("HASSOUND") then return hasSound
  hasSound = .false
  signal on syntax name noSound
  if self~webRaw~typeof("soundPlay") == "function" then hasSound = .true
noSound:
  return hasSound

::method soundFile                 -- the file, sought in the current directory and then in SOUNDPATH; "" if not there
  use arg name
  file = self~path(name)
  if SysIsFile(file) then return file
  if "/\"~pos(name~left(1)) > 0 | name~substr(2, 1) == ":" then return ""
  do dir over value("SOUNDPATH", , "ENVIRONMENT")~makeArray(";")
    if dir == "" then iterate
    file = self~path(dir"/"name)
    if SysIsFile(file) then return file
  end
  return ""

/*============================================================================*/
/* The page-side runtime (src/oodialog-web.js), embedded by the build.         */
/*============================================================================*/
/*==== v0.24.0: natives scattered over the classes ======================================*/
::method trckbar_getSelRange unguarded     -- a directory: start, end
  use arg self_
  d = .directory~new
  d["START"] = self~wb_sendWinIntMsg(self_, "", .array~of(1041, 0, 0))
  d["END"] = self~wb_sendWinIntMsg(self_, "", .array~of(1042, 0, 0))
  return d
::method tab_getItemRect unguarded     -- getItemRect(index, rect): the tab's rectangle in the control's client area
  use arg self_, msg, a
  parse value self~op(self_, "tab.itemRect", a[1]) with left top right bottom .
  if left == "" then return .false
  r = a[2]
  r~left = left; r~top = top; r~right = right; r~bottom = bottom
  return .true
::method pointArgs unguarded       -- (point | x, y) from an argument array: x, y, and the place of the next argument
  use arg a
  if \a~hasIndex(1) then return .array~of(0, 0, 1)
  if a[1]~isA(.String) then do
    y = 0
    if a~hasIndex(2) then y = a[2]
    return .array~of(a[1], y, 3)
  end
  return .array~of(a[1]~x, a[1]~y, 2)
/* hitTestInfo(point | x, y [, info]): the 1-based index of the item nearest the point, as
   Windows answers; info~inClientArea, info~itemIndex.  0 for an empty list. */
::method lb_hitTestInfo unguarded
  use arg self_, msg, a
  at = self~pointArgs(a)
  parse value self~op(self_, "optAt", at[1], at[2]) with index inside .
  if index == "" then index = -1
  if inside == "" then inside = 0
  if a~hasIndex(at[3]) then do
    info = a[at[3]]
    info~inClientArea = (inside == 1)
    info~itemIndex = index + 1
  end
  return index + 1
::method lv_getItemPos unguarded       -- getItemPos(index): the .Point of the item's upper left corner; 0 if no such item
  use arg self_, msg, a
  parse value self~op(self_, "lv.rect", a[1], "") with left top .
  if left == "" then return 0
  return self~classOf("Point")~new(left, top)
/* setItemPos, findNearestXY: Windows does these in the icon views only, where the user places
   the items.  The page lays every view out in rows, so they answer as Windows does for a
   report view: not moved, no item. */
::method lv_setItemPos unguarded
  return .false
::method lv_findNearestXY unguarded
  return -1
::method lv_modifyColumnPx unguarded   -- modifyColumnPx(index, label, width, align): 0, 1 if no such column
  use arg self_, msg, a
  sep = self~sep
  label = ""
  given = 0
  if a~hasIndex(2) then do
    label = a[2]
    given = 1
  end
  width = ""
  if a~hasIndex(3) then width = a[3]
  fmt = self~opt(a, 4)~strip~upper
  align = ""
  if fmt~pos("LEFT") > 0 then align = "left"
  if fmt~pos("CENTER") > 0 then align = "center"
  if fmt~pos("RIGHT") > 0 then align = "right"
  if self~op(self_, "lv.setCol", a[1], label || sep || width || sep || align || sep || given) == 1 then return 0
  return 1
::method keyNames unguarded        -- the names of the 256 virtual keys, from upstream's oodKeyNames.hpp
  expose keyNames
  if var("KEYNAMES") then return keyNames
  keyNames = ",LBUTTON,RBUTTON,CANCEL,MBUTTON,XBUTTON1,XBUTTON2,,BACK,TAB,,,CLEAR,RETURN,,,SHIFT,CONTROL,MENU,PAUSE,CAPITAL,KANA,,JUNJA,FINAL,HANJA,,ESCAPE,CONVERT,NONCONVERT,ACCEPT,MODECHANGE,SPACE,PRIOR,NEXT,END,HOME,LEFT,UP,RIGHT,DOWN,SELECT,PRINT,EXECUTE,SNAPSHOT,INSERT,DELETE,HELP,0,1,2,3,4,5,6,7,8,9,,,,,,,,A,B,C,D,E,F,G,H,I,J,K,L,M,N,O,P,Q,R,S,T,U,V,W,X,Y,Z,LWIN,RWIN,APPS,,SLEEP,NUMPAD0,NUMPAD1,NUMPAD2,NUMPAD3,NUMPAD4,NUMPAD5,NUMPAD6,NUMPAD7,NUMPAD8,NUMPAD9,MULTIPLY,ADD,SEPARATOR,SUBTRACT,DECIMAL,DIVIDE,F1,F2,F3,F4,F5,F6,F7,F8,F9,F10,F11,F12,F13,F14,F15,F16,F17,F18,F19,F20,F21,F22,F23,F24,,,,,,,,,NUMLOCK,SCROLL,OEM_NEC_EQUAL,OEM_FJ_MASSHOU,OEM_FJ_TOUROKU,OEM_FJ_LOYA,OEM_FJ_ROYA,,,,,,,,,,LSHIFT,RSHIFT,LCONTROL,RCONTROL,LMENU,RMENU,BROWSER_BACK,BROWSER_FORWARD,BROWSER_REFRESH,BROWSER_STOP,BROWSER_SEARCH,BROWSER_FAVORITES,BROWSER_HOME,VOLUME_MUTE,VOLUME_DOWN,VOLUME_UP,MEDIA_NEXT_TRACK,MEDIA_PREV_TRACK,MEDIA_STOP,MEDIA_PLAY_PAUSE,LAUNCH_MAIL,LAUNCH_MEDIA_SELECT,LAUNCH_APP1,LAUNCH_APP2,,,OEM_1,OEM_PLUS,OEM_COMMA,OEM_MINUS,OEM_PERIOD,OEM_2,OEM_3,,,,,,,,,,,,,,,,,,,,,,,,,,,OEM_4,OEM_5,OEM_6,OEM_7,OEM_8,,OEM_AX,OEM_102,ICO_HELP,ICO_00,PROCESSKEY,ICO_CLEAR,PACKET,,OEM_RESET,OEM_JUMP,OEM_PA1,OEM_PA2,OEM_PA3,OEM_WSCTRL,OEM_CUSEL,OEM_ATTN,OEM_FINISH,OEM_COPY,OEM_AUTO,OEM_ENLW,OEM_BACKTAB,ATTN,CRSEL,EXSEL,EREOF,PLAY,ZOOM,NONAME,PA1,OEM_CLEAR,"~makeArray(",")
  return keyNames
::method vk_key2name unguarded     -- key2name(code): "RETURN" for 13; "" for a code with no name
  use arg self_, msg, a
  code = self~number(a[1])
  names = self~keyNames
  if code < 0 | code > 255 then raise syntax 93.907 array(1, 0, 255, a[1])
  if code + 1 > names~items then return ""
  return names[code + 1]
::method kb_getAsyncKeyState_cls unguarded     -- .Keyboard~getAsyncKeyState(key): is the key down in the page now
  use arg self_, msg, a
  return self~web~keyDown(self~number(a[1])) == 1
/* childWindowFromPoint(point, flags): the handle of the child at a point of this window's
   client area; the dialog's own handle where there is no child; 0 outside the dialog. */
::method wb_childWindowFromPoint unguarded
  use arg self_, msg, a
  t = self~target(self_)
  if \t[1]~live then return 0
  answer = self~web~op(t[1]~key, 0, "childAt", a[1]~x, a[1]~y)
  if answer == "" then return 0
  return "0x"d2x(t[1]~key * 65536 + answer)~right(16, "0")
::method wb_sendWinHandle2Msg unguarded        -- as sendWinIntMsg, the answer a handle
  forward message "wb_sendWinHandleMsg"
::method gb_setStyle unguarded     -- GroupBox~style=: the title LEFT, CENTER or RIGHT; 0
  use arg self_, msg, a
  opts = self~opt(a, 1)~upper
  align = "LEFT"
  if opts~wordPos("RIGHT") > 0 then align = "RIGHT"
  if opts~wordPos("CENTER") > 0 then align = "CENTER"
  p = self_~oodPeer
  self~ctlOpWhenLive(p~dlg, p~id, "gbAlign", align)
  return 0
/* The state image of a tree-view item: its place in the state image list.  The number is
   kept and answered; the page does not draw state images. */
::method tv_setStateImage unguarded
  use arg self_, msg, a
  p = self_~oodPeer
  h = self~tvItem(a, 1)
  if self~op(self_, "tv.info", h) == "" then return .false
  p~dlg~store[p~id "tvstate" h] = a[2]
  if a[2]~datatype("W") then self~op(self_, "tv.state", h, a[2])      -- (the page draws picture a[2] of the STATE image list)
  return .true
::method tv_getStateImage unguarded    -- -1 if there is no such item
  use arg self_, msg, a
  p = self_~oodPeer
  h = self~tvItem(a, 1)
  if self~op(self_, "tv.info", h) == "" then return -1
  kept = p~dlg~store[p~id "tvstate" h]
  if kept == .nil then return 0
  return kept
/* A button's or static control's own image: the one set is the one answered. */
::method bc_setImage unguarded     -- setImage(image): the image before, .nil if none
  use arg self_, msg, a
  p = self_~oodPeer
  old = p~dlg~store[p~id "image"]
  p~dlg~store[p~id "image"] = a[1]
  self~setImageOf(self_, a[1])
  return old
::method bc_getImage unguarded
  use arg self_
  p = self_~oodPeer
  return p~dlg~store[p~id "image"]
::method stc_getImage unguarded
  use arg self_
  p = self_~oodPeer
  return p~dlg~store[p~id "image"]
::method stc_getIcon unguarded
  use arg self_
  p = self_~oodPeer
  return p~dlg~store[p~id "image"]
::method il_getIcon unguarded      -- getIcon(index): the image at that 0-based place; .nil if none
  use arg self_, msg, a
  images = self_~oodPeer~images
  if a[1] < 0 | a[1] >= images~items then return .nil
  return images[a[1] + 1]
::method sysMenu_revert unguarded  -- the system menu back to its first state: there is one state here
  return .true
::method dlgext_setForgroundWindow unguarded   -- setForegroundWindow(handle): the handle of the dialog in front before, 0 if none
  use arg self_, msg, a
  before = self~web~topDialog
  w = self~windowOfHandle(a[1])
  if w \== .nil then self~ctlOp(w[1], 0, "top")
  if before == "" then return 0
  return "0x"d2x(before * 65536)~right(16, "0")
::method dlgext_setWindowRect unguarded        -- setWindowRect(handle, x, y, width, height [, opts]) in pixels: 0, 1 on error
  use arg self_, msg, a
  w = self~windowOfHandle(a[1])
  if w == .nil then return 1
  opts = self~opt(a, 6)~upper
  do i = 2 to 5
    if \a~hasIndex(i) then return 1
  end
  if opts~pos("NOMOVE") == 0 then self~ctlOp(w[1], w[2], "move", a[2], a[3])
  if opts~pos("NOSIZE") == 0 then self~ctlOp(w[1], w[2], "size", a[4], a[5])
  return 0
/* getComboBoxInfo: the parts of a combo box.  The page's combo box is one element, so the
   parts that are windows on Windows (the edit, the list) are answered as the combo box. */
::method cb_getComboBoxInfo unguarded
  use arg self_
  p = self_~oodPeer
  d = .directory~new
  parse value self~op(self_, "rect") with left top right bottom .
  if left == "" then return .nil
  width = right - left
  height = bottom - top
  d~textObj = self_
  d~listBoxObj = self_
  d~buttonRect = self~classOf("Rect")~new(width - 18, 0, width, height)
  d~textRect = self~classOf("Rect")~new(0, 0, width - 18, height)
  d~buttonState = "notpressed"
  return d
::method pd_setInterruptible unguarded -- ProgressDialog: the dialog always takes the user's Cancel here
  return 0

/*==== v0.25.0: user messages, generic notifications, and others ========================*/
/* addUserMsg(methodName, wm, wmFilter, wp, wpFilter, lp, lpFilter, willReply)
   The page does not speak Windows messages, so a connection is served in three cases:
   - WM_COMMAND (0x0111): every command event of the page is matched against it;
   - WM_SIZE (5) and WM_MOVE (3): as connectResize and connectMove;
   - any message the program itself sends to the dialog (sendMessage and its family).
   Any other message from Windows itself is never produced here. */
::method userFilter unguarded      -- an optional filter argument: a number, all bits by default
  use arg a, i
  numeric digits 40
  if a~hasIndex(i) then return self~number(a[i])
  return 4294967295
::method bitAnd32 unguarded        -- the low 32 bits of two whole numbers, anded
  use arg x, y
  numeric digits 40
  x = x // 4294967296
  y = y // 4294967296
  if x < 0 then x = x + 4294967296
  if y < 0 then y = y + 4294967296
  return x2d(c2x(bitand(x2c(d2x(x, 8)), x2c(d2x(y, 8)))))
::method addUserEntry unguarded
  use arg dlg, id, a
  numeric digits 40
  if a[1] == "" then raise syntax 93.900 array("the method name can not be the empty string")
  d = dlg~oodPeer
  wm = self~number(a[2])
  wp = 0
  lp = 0
  if a~hasIndex(4) then wp = self~number(a[4])
  if a~hasIndex(6) then lp = self~number(a[6])
  if wm == 0 & wp == 0 & lp == 0 then raise syntax 93.900 array("the message, wParam and lParam can not all be 0")
  entry = .directory~new
  entry~id = id
  entry~method = a[1]~upper
  entry~wm = wm
  entry~wmFilter = self~userFilter(a, 3)
  entry~wp = wp
  entry~wpFilter = self~userFilter(a, 5)
  entry~lp = lp
  entry~lpFilter = self~userFilter(a, 7)
  if \a~hasIndex(6) then entry~lpFilter = 0
  if \a~hasIndex(4) then entry~wpFilter = 0
  table = d~store["USERMSGS"]
  if table == .nil then do
    table = .array~new
    d~store["USERMSGS"] = table
  end
  table~append(entry)
  return entry
::method en_addUserMessage unguarded   -- 0 on success
  use arg self_, msg, a
  entry = self~addUserEntry(self_, 0, a)
  d = self_~oodPeer
  select
    when self~bitAnd32(entry~wm, entry~wmFilter) == self~bitAnd32(273, entry~wmFilter) then do    -- WM_COMMAND
      id = "*"
      code = "*"
      if self~bitAnd32(entry~wpFilter, 65535) == 65535 then id = entry~wp // 65536
      if entry~wpFilter % 65536 == 65535 then code = entry~wp % 65536
      d~cmdTable~append(.array~of(id, code, ""))
      if d~live then self~web~sub(d~key, id, code)
    end
    when entry~wm == 5 then do
      entry~wm = -1                    -- served by the page's own event
      self~en_connectWmEvent(self_, "CONNECTRESIZE", .array~of(a[1]))
    end
    when entry~wm == 3 then do
      entry~wm = -1
      self~en_connectWmEvent(self_, "CONNECTMOVE", .array~of(a[1]))
    end
    otherwise nop                      -- reached when the program sends the message itself
  end
  return 0
::method dlgctrl_addUserSubclass unguarded     -- a control's own messages: those the program sends to it, given to a method of the dialog; true
  use arg self_, msg, a
  p = self_~oodPeer
  entry = self~addUserEntry(p~dlg~rexxSelf, p~id, a)
  entry~target = self_
  return .true
/* A message for the dialog (id 0) or a control: the answer of the connected method, 0 if it
   gives none; .nil if no connection matches. */
::method userMessage unguarded
  use arg d, id, wm, wp, lp
  numeric digits 40
  table = d~store["USERMSGS"]
  if table == .nil then return .nil
  do entry over table
    if entry~id \== id then iterate
    if entry~wm < 0 then iterate
    if self~bitAnd32(wm, entry~wmFilter) \== self~bitAnd32(entry~wm, entry~wmFilter) then iterate
    if self~bitAnd32(wp, entry~wpFilter) \== self~bitAnd32(entry~wp, entry~wpFilter) then iterate
    if self~bitAnd32(lp, entry~lpFilter) \== self~bitAnd32(entry~lp, entry~lpFilter) then iterate
    receiver = d~rexxSelf              -- (a control's subclass method is a method of its dialog, as upstream)
    args = .array~of(wp, lp)
    if wm == 273 then args = .array~of(wp, "0x"d2x(lp)~right(16, "0"))
    answer = self~invokeResult(receiver, entry~method, args)
    if answer == .nil then return 0
    return answer
  end
  return .nil
/* connectNotifyEvent(id, event, methodName, willReply): the notifications every control has.
   The method gets (id, the control's handle).  0; -1 for a bad ID. */
::method en_connectNotifyEvent unguarded
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id == -1 then return -1
  keyword = a[2]~strip~upper
  map = "CLICK NM_CLICK onClick DBLCLK NM_DBLCLK onDblClk ENTER NM_RETURN onEnter RCLICK NM_RCLICK onRClick" -
        "GOTFOCUS NM_SETFOCUS onGotFocus LOSTFOCUS NM_KILLFOCUS onLostFocus" -
        "RDBLCLK - onRDblClk OUTOFMEMORY - onOutOfMEMORY"
  p = map~wordPos(keyword)
  if p == 0 | p // 3 \== 1 then raise syntax 93.914 array(2, "CLICK, DBLCLK, ENTER, GOTFOCUS, LOSTFOCUS, OUTOFMEMORY, RCLICK, or RDBLCLK", a[2])
  method = self~opt(a, 3)
  if method == "" then method = map~word(p + 2)
  if map~word(p + 1) == "-" then do    -- a browser has no right double click, and no such memory report
    say "ooDialog/WASM: the event" keyword "of control" id "is connected but is not produced"
    return 0
  end
  return self~addNotify(self_, id, map~word(p + 1), method, keyword)
/* Menu~connectMenuEvent(methodName, keyword, filter, dlg): CONTEXTMENU is produced;
   INITMENU and INITMENUPOPUP are accepted and not produced. */
::method menu_connectMenuEvent unguarded
  use arg self_, msg, a
  dlg = self~menuDlgArg(a, 4)
  if dlg == .nil then dlg = self_~oodPeer~dlg
  if dlg == .nil then return .false
  keyword = a[2]~strip~upper
  if keyword == "CONTEXTMENU" then return self~connectContext(dlg, a[1])
  if keyword \== "INITMENU" & keyword \== "INITMENUPOPUP" then raise syntax 93.914 array(2, "INITMENU, INITMENUPOPUP, or CONTEXTMENU", a[2])
  say "ooDialog/WASM: the menu event" keyword "is connected but is not produced"
  return .true
/* .UpDown~deltaPosReply(change, cancel, newDelta): the answer of a DELTAPOS event method. */
::method ud_deltaPosReply_cls unguarded
  use arg self_, msg, a
  reply = .directory~new
  reply["DELTAPOSREPLY"] = .true
  reply["CHANGE"] = .false
  reply["CANCEL"] = .false
  reply["NEWDELTA"] = 1
  if a~hasIndex(1) then if a[1] then do
    reply["CHANGE"] = .true
    if a~hasIndex(2) then if a[2] then reply["CANCEL"] = .true
    if a~hasIndex(3) then reply["NEWDELTA"] = a[3]
  end
  return reply
/* createPushButtonStem(x, y, cx, cy, stem., row, leftTop): a row or column of buttons from
   stem.0 and stem.i.ID, stem.i.TEXT, stem.i.METHOD, stem.i.OPTS.  0; -2 if there is no
   template.  A given width and height are used; upstream's DLL replaces them by 50 and 14. */
::method stemValue unguarded       -- stem.i.NAME, "" if not set
  use arg stem., i, name
  tail = i"."name
  if \stem.~hasIndex(tail) then return ""
  return stem.[tail]
::method dyndlg_createPushButtonStem unguarded
  use arg self_, msg, a
  d = self_~oodPeer
  if \d~templateActive then return -2
  stem. = a[5]
  if \stem.~isA(.Stem) then raise syntax 93.948 array(5, "Stem")
  if \stem.~hasIndex(0) then raise syntax 93.900 array("the stem argument must have a whole number at index 0")
  count = stem.[0]
  if \count~datatype("W") then raise syntax 93.900 array("the stem argument must have a whole number at index 0")
  buttons = .array~new
  widest = 0
  tallest = 0
  do i = 1 to count
    if \stem.~hasIndex(i".ID") then raise syntax 93.900 array("the stem argument has no index" i".ID")
    b = .directory~new
    b~id = self~stemValue(stem., i, "ID")
    b~text = self~stemValue(stem., i, "TEXT")
    b~method = self~stemValue(stem., i, "METHOD")
    b~opts = self~stemValue(stem., i, "OPTS")
    extent = self~textExtent(d, b~text)
    widest = max(widest, extent[1])
    tallest = max(tallest, extent[2])
    buttons~append(b)
  end
  cx = 50
  cy = 14
  given = .false
  if a~hasIndex(3) & a~hasIndex(4) then if a[3] > 0 & a[4] > 0 then given = .true
  if given then do
    cx = a[3]
    cy = a[4]
  end
  else do
    cx = max(cx, widest + 6)
    cy = max(cy, tallest + 6)
  end
  row = .false
  if a~hasIndex(6) then row = a[6]
  corner = self~opt(a, 7)~upper
  right = (corner~pos("LEFT") == 0)
  bottom = (corner~pos("TOP") == 0)
  x = -1
  y = -1
  if a~hasIndex(1) then x = a[1]
  if a~hasIndex(2) then y = a[2]
  if x < 0 | y < 0 then do
    if row then do
      if y < 0 then do
        if bottom then y = d~sizeY - 7 - cy
        else y = 7
      end
      if right then x = d~sizeX - 7 - count * cx - (count - 1) * 4
      else x = 7
    end
    else do
      if bottom then y = d~sizeY - 7 - count * cy - (count - 1) * 4
      else y = 7
      if x < 0 then do
        if right then x = d~sizeX - 7 - cx
        else x = 7
      end
    end
  end
  do b over buttons
    id = self~addItem(self_, "BUTTON", b~id, x, y, cx, cy, b~opts, b~text)
    if row then x = x + cx + 4
    else y = y + cy + 4
    if id < 1 then iterate
    if id == 2 | id == 9 | b~method == "" then iterate
    self~addCommand(self_, id, 0, b~method)
  end
  return 0
/* CreateWindows: a tool bar, status bar or re-bar made in a dialog that is already shown.
   createToolBarWindow(id, style): the control object; .nil if it can not be made. */
::method cw_initCreateWindows unguarded
  return .true
::method cwCreate unguarded
  use arg self_, kind, a
  d = self_~oodPeer
  if \d~live then return .nil
  id = self~addItem(self_, kind, a[1], 0, 0, 0, 0, self~opt(a, 2), "")
  if id < 1 then return .nil
  return self_~send("NEW" || kind, id)
::method cw_createToolBarWindow unguarded
  use arg self_, msg, a
  return self~cwCreate(self_, "TOOLBAR", a)
::method cw_createStatusBarWindow unguarded
  use arg self_, msg, a
  return self~cwCreate(self_, "STATUSBAR", a)
::method cw_createReBarWindow unguarded
  use arg self_, msg, a
  return self~cwCreate(self_, "REBAR", a)
/* .Window~new(handle): an object for any live dialog or control, by its handle. */
::method window_init unguarded
  use arg self_, msg, a
  w = self~windowOfHandle(a[1])
  known = .false
  if w \== .nil then do
    if w[2] == 0 then known = .true
    else known = (self~ctlOp(w[1], w[2], "rect") \== "")
  end
  if \known then raise syntax 93.900 array("argument 1 must be the handle of a live dialog or control; found" a[1])
  if w[2] == 0 then self_~oodPeer = w[1]
  else self_~oodPeer = .OodCtl~new(w[1], w[2], w[1]~kinds[w[2]])
  return 0
::method window_unInit unguarded
  return 0
::method winex_initWindowExtensions unguarded
  return .true
::method rcCtrlDlg_startTemplate unguarded     -- (cx, cy, title, fontName, fontSize, expected) for a managed control dialog: 0
  use arg self_, msg, a
  d = self_~oodPeer
  d~sizeX = a[1]
  d~sizeY = a[2]
  if a[4] \== "" then d~fontName = a[4]
  if a[5]~datatype("W") then if a[5] > 0 then d~fontSize = a[5]
  return 0
/* The public routines. */
::method locate_rtn unguarded      -- locate(): tools/oodgen.rex makes the routine, which passes the calling program to locate
  use arg self_, msg, a
  return self~locate(self~opt(a, 1))
::method simpleFolderBrowse_rtn unguarded      -- as .SimpleFolderBrowse~getFolder
  use arg self_, msg, a
  return self~classOf("SimpleFolderBrowse")~sendWith("GETFOLDER", a)
::method findWindow_rtn unguarded  -- findWindow(caption): the handle of the live dialog with that title; 0 if none
  expose dialogs
  use arg self_, msg, a
  do key over dialogs~allIndexes~sort
    d = dialogs[key]
    if \d~live then iterate
    if self~ctlOp(d, 0, "getText")~caselessEquals(a[1]) then return "0x"d2x(key * 65536)~right(16, "0")
  end
  return 0
/* .Image~toID(symbol): the number of an IDI_, IDC_, OBM_, OCR_, OIC_, IMAGE_ or LR_ symbol
   (the table of upstream's oodResources.cpp). */
::method image_toID_cls unguarded
  use arg self_, msg, a
  table = "IDI_APPLICATION 32512 IDI_HAND 32513 IDI_QUESTION 32514 IDI_EXCLAMATION 32515 IDI_ASTERISK 32516 IDI_WINLOGO 32517 IMAGE_BITMAP 0 IMAGE_ICON 1 IMAGE_CURSOR 2 IMAGE_ENHMETAFILE 3 OCR_NORMAL 32512 OCR_IBEAM 32513 OCR_WAIT 32514 OCR_CROSS 32515 OCR_UP 32516 OCR_SIZENWSE 32642 OCR_SIZENESW 32643 OCR_SIZEWE 32644 OCR_SIZENS 32645 OCR_SIZEALL 32646 OCR_NO 32648 OCR_HAND 32649 OCR_APPSTARTING 32650 OBM_CLOSE 32754 OBM_UPARROW 32753 OBM_DNARROW 32752 OBM_RGARROW 32751 OBM_LFARROW 32750 OBM_REDUCE 32749 OBM_ZOOM 32748 OBM_RESTORE 32747 OBM_REDUCED 32746 OBM_ZOOMD 32745 OBM_RESTORED 32744 OBM_UPARROWD 32743 OBM_DNARROWD 32742 OBM_RGARROWD 32741 OBM_LFARROWD 32740 OBM_MNARROW 32739 OBM_COMBO 32738 OBM_UPARROWI 32737 OBM_DNARROWI 32736 OBM_RGARROWI 32735 OBM_LFARROWI 32734 OBM_SIZE 32766 OBM_BTSIZE 32761 OBM_CHECK 32760 OBM_CHECKBOXES 32759 OBM_BTNCORNERS 32758 LR_DEFAULTCOLOR 0 LR_MONOCHROME 1 LR_COLOR 2 LR_COPYRETURNORG 4 LR_COPYDELETEORG 8 LR_LOADFROMFILE 16 LR_LOADTRANSPARENT 32 LR_DEFAULTSIZE 64 LR_VGACOLOR 128 LR_LOADMAP3DCOLORS 4096 LR_CREATEDIBSECTION 8192 LR_COPYFROMRESOURCE 16384 LR_SHARED 32768 ILC_MASK 1 ILC_COLOR 0 ILC_COLORDDB 254 ILC_COLOR4 4 ILC_COLOR8 8 ILC_COLOR16 16 ILC_COLOR24 24 ILC_COLOR32 32 ILC_PALETTE 2048 ILC_MIRROR 8192 ILC_PERITEMMIRROR 32768 BUTTON_IMAGELIST_ALIGN_LEFT 0 BUTTON_IMAGELIST_ALIGN_RIGHT 1 BUTTON_IMAGELIST_ALIGN_TOP 2 BUTTON_IMAGELIST_ALIGN_BOTTOM 3 BUTTON_IMAGELIST_ALIGN_CENTER 4 LVSIL_NORMAL 0 LVSIL_SMALL 1 LVSIL_STATE 2 TVSIL_NORMAL 0 TVSIL_STATE 2"
  p = table~caselessWordPos(a[1])
  if p == 0 | p // 2 == 0 then raise syntax 93.914 array(1, "the Image class symbol IDs", a[1])
  return table~word(p + 1)
/* .Image~userIcon(dlg, id, size, flags): the icon the dialog added with addIconResource. */
::method image_userIcon_cls unguarded
  use arg self_, msg, a
  id = self~resolveId(a[1], a[2])
  file = a[1]~oodPeer~store["ICON" id]
  if file == .nil then return self_~new("")
  return self_~new(self~imageKey(file))
/* .Image~fromIDs(ids, type, size, flags): the images of the system.  KDE Breeze icons stand
   for those of Windows (src/kde-icons.map); a null image for an ID with none. */
::method image_fromIDs_cls unguarded
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  images = .array~new
  type = self~imageType(a, 2, 1)
  do id over a[1]
    key = self~systemImage(id, type)
    if key == "" then key = self~imageKey(id)
    images~append(self_~new(key))
  end
  return images

/*==== v0.27.0: the tab owner dialog (TabOwnerDialog, ManagedTab, ControlDlgInfo) ========*/
/* A tab owner dialog has tab controls whose pages are control dialogs.  The owner makes
   each page the first time its tab is chosen, puts it over the tab's display area, and
   shows one page of each tab at a time.  (Upstream: oodPropertySheetDialog.cpp; the classes
   are not documented upstream.) */
::method cdiSize unguarded         -- the size argument of a ControlDlgInfo: (cx, cy), 200 x 150 if omitted
  use arg size
  if size == .nil then return .array~of(200, 150)
  if \size~isA(self~classOf("Size")) then raise syntax 93.948 array(4, "Size")
  return .array~of(size~width, size~height)
::method cdi_init unguarded        -- .ControlDlgInfo~new(owner, managed, title, size, tabIcon, resources)
  use arg self_, msg, a
  info = .directory~new
  info~owner = .nil
  info~managed = .false
  info~title = .nil
  if a~hasIndex(1) then do
    if \a[1]~isA(self~classOf("PlainBaseDialog")) then raise syntax 93.948 array(1, "PlainBaseDialog")
    info~owner = a[1]
  end
  if a~hasIndex(2) then info~managed = (a[2] == .true)
  if a~hasIndex(3) then info~title = a[3]
  size = .nil
  if a~hasIndex(4) then size = a[4]
  info~size = self~cdiSize(size)
  self_~oodPeer = info
  return 0
::method cdi_set_managed unguarded
  use arg self_, msg, a
  self_~oodPeer~managed = (a[1] == .true)
  return
::method cdi_set_title unguarded
  use arg self_, msg, a
  self_~oodPeer~title = a[1]
  return
::method cdi_set_size unguarded
  use arg self_, msg, a
  size = .nil
  if a~hasIndex(1) then size = a[1]
  self_~oodPeer~size = self~cdiSize(size)
  return
::method cdiApply unguarded        -- a control dialog made with a ControlDlgInfo takes its values (cd_controlDlgInit)
  use arg dlg, cdi
  info = cdi~oodPeer
  c = self~ctlInfoOf(dlg)
  c~managed = info~managed
  if info~title \== .nil then c~pageTitle = info~title
  c~size = info~size
  if info~owner \== .nil then dlg~oodPeer~ownerDialog = info~owner
  return
/* .ManagedTab~new(tabID, pages, opts, startPage, wantNotifications)
   opts: SELCHANGE SELCHANGING SETACTIVE KILLACTIVE, the notices the owner wants. */
::method mt_init unguarded
  use arg self_, msg, a
  mt = .directory~new
  mt~tabID = self~resolveId(.nil, a[1])
  if mt~tabID < 1 then raise syntax 93.900 array("argument 1 must be a numeric ID or a symbolic ID of the global .constDir; found" a[1])
  mt~pages = .array~new
  if a~hasIndex(2) then do
    if \a[2]~isA(.Array) then raise syntax 93.948 array(2, "Array")
    do i = 1 to a[2]~size
      page = a[2][i]
      if page == .nil then raise syntax 93.900 array("argument 2 must be a non-sparse array; index" i "is missing")
      if \page~isA(self~classOf("ControlDialog")) then raise syntax 93.900 array("index" i "of the array, argument 2, must be a ControlDialog; found" page)
      c = self~ctlInfoOf(page)
      c~managed = .true
      c~pageNumber = i
      mt~pages~append(page)
    end
  end
  opts = self~opt(a, 3)~upper
  mt~selChange = (opts~pos("SELCHANGE") > 0)
  mt~selChanging = (opts~pos("SELCHANGING") > 0)
  mt~setActive = (opts~pos("SETACTIVE") > 0)
  mt~killActive = (opts~pos("KILLACTIVE") > 0)
  mt~startPage = 1
  if a~hasIndex(4) then do
    if \a[4]~datatype("W") | a[4] < 1 | a[4] > mt~pages~items then raise syntax 93.907 array(4, 1, mt~pages~items, a[4])
    mt~startPage = a[4]
  end
  mt~showing = 0
  mt~owner = .nil
  mt~rexxSelf = self_
  self_~oodPeer = mt
  return 0
::method todiAdd unguarded
  use arg info, tabs
  if tabs~isA(.Array) then list = tabs
  else list = .array~of(tabs)
  do tab over list
    if \tab~isA(self~classOf("ManagedTab")) then raise syntax 93.900 array("argument 1 must be a ManagedTab or an array of ManagedTab objects; found" tab)
    info~tabs~append(tab)
  end
  return .true
::method todi_init unguarded       -- .TabOwnerDlgInfo~new(managedTab | array of them)
  use arg self_, msg, a
  info = .directory~new
  info~tabs = .array~new
  self_~oodPeer = info
  if a~hasIndex(1) then self~todiAdd(info, a[1])
  return 0
::method todi_add unguarded
  use arg self_, msg, a
  return self~todiAdd(self_~oodPeer, a[1])
::method tod_tabOwnerDlgInit unguarded     -- the dialog takes its managed tabs from its TabOwnerDlgInfo; 0
  use arg self_
  d = self_~oodPeer
  tabs = .array~new
  info = d~store["ownerData"]
  if info \== .nil then if info~isA(self~classOf("TabOwnerDlgInfo")) then do tab over info~oodPeer~tabs
    mt = tab~oodPeer
    mt~owner = self_
    do page over mt~pages
      page~oodPeer~ownerDialog = self_
    end
    tabs~append(mt)
  end
  d~store["TOD"] = tabs
  return 0
::method tod_getTabPage unguarded  -- getTabPage(tabID, pageIndex): the page dialog
  use arg self_, msg, a
  id = self~resolveId(.nil, a[1])
  do mt over self~todTabs(self_)
    if mt~tabID \== id then iterate
    if \a[2]~datatype("W") | a[2] < 1 | a[2] > mt~pages~items then leave
    return mt~pages[a[2]]
  end
  raise syntax 93.900 array("there is no page" a[2] "for the tab control with ID" a[1])
::method todTabs unguarded
  use arg dlg
  tabs = dlg~oodPeer~store["TOD"]
  if tabs == .nil then return .array~new
  return tabs
/* The owner has just been made (WM_INITDIALOG): label the tabs, make each start page. */
::method todStart unguarded
  use arg dlg
  d = dlg~oodPeer
  do mt over self~todTabs(dlg)
    tab = dlg~newTab(mt~tabID)
    if tab == 0 | tab == .nil then iterate
    mt~rexxTab = tab
    do page over mt~pages
      tab~insert( , self~ctlInfoOf(page)~pageTitle)
    end
    self~addNotify(dlg, mt~tabID, "SELCHANGE", "@MANAGEDTAB", "")
    self~addNotify(dlg, mt~tabID, "SELCHANGING", "@MANAGEDTAB", "")
    if mt~pages~items == 0 then iterate
    self~mtMakePage(dlg, mt, mt~startPage, .true)
    mt~showing = mt~startPage
    if mt~startPage > 1 then self~winMsg(d, mt~tabID, 4876, mt~startPage - 1, 0)      -- TCM_SETCURSEL: no notice
  end
  return
/* Make a page dialog inside the owner, over the tab's display area. */
::method mtMakePage unguarded
  use arg dlg, mt, index, show
  page = mt~pages[index]
  d = dlg~oodPeer
  pd = page~oodPeer
  c = self~ctlInfoOf(page)
  if c~wasActivated then return .true
  size = c~size
  if size == .nil then size = .array~of(200, 150)
  pd~ownerDialog = dlg
  if \pd~templateActive then do          -- the template: as upstream's initUserTemplate, initRcTemplate, initResTemplate
    select
      when page~isA(self~classOf("RcControlDialog")) then do
        if page~loadFrameRCCD(200) \== 0 then return .false
        page~loadItemsRCCD(c~extraOptions)
      end
      when page~isA(self~classOf("UserControlDialog")) then self~dyndlg_create(page, "CREATE", .array~of(0, 0, size[1], size[2], "", ""))
      otherwise if \self~resTemplate(page, page~library, page~resourceID) then return .false
    end
  end
  if \pd~templateActive then return .false
  parse value self~ctlOp(d, mt~tabID, "tab.rect") with left top right bottom .
  if left == "" then return .false
  pd~embed = .array~of(d~key, left, top)
  if \self~dyndlg_startParentDialog(page, "", .array~new) then return .false
  c~wasActivated = .true
  self~ctlOp(pd, 0, "size", right - left, bottom - top)
  self~raPage(page)
  self~web~show(pd~key, "NORMAL")
  if \show then self~ctlOp(pd, 0, "hide")
  page~initDialog
  c~initializing = .false
  page~execute
  return .true
/* A tab's selection is about to change, or has changed (doTCNSelChange). */
::method mtEvent unguarded
  use arg dlg, id, event
  do mt over self~todTabs(dlg)
    if mt~tabID \== id then iterate
    tab = mt~rexxTab
    if event == "SELCHANGING" then do
      if mt~showing < 1 then return
      if mt~killActive then self~invokeResult(dlg, "TABOWNERKILLACTIVE", .array~of(mt~pages[mt~showing], tab))
      else self~invokeResult(mt~pages[mt~showing], "TABPAGEKILLACTIVE", .array~of(dlg, tab))
      if mt~selChanging then self~invoke(dlg, "TABOWNERSELCHANGING", .array~of(mt~pages[mt~showing], mt~showing))
      return
    end
    do tries = 1 to mt~pages~items + 1   -- a page may send the selection on to another page
      current = self~winMsg(dlg~oodPeer, id, 4875, 0, 0) + 1
      if current < 1 | current > mt~pages~items then return
      page = mt~pages[current]
      if \self~mtMakePage(dlg, mt, current, .false) then return
      if mt~setActive then answer = self~invokeResult(dlg, "TABOWNERSETACTIVE", .array~of(page, tab))
      else answer = self~invokeResult(page, "TABPAGESETACTIVE", .array~of(dlg, tab))
      if answer == .nil then answer = 0
      if \answer~datatype("W") | answer < 0 | answer > mt~pages~items then do
        say "ooDialog/WASM: the answer of the set active method must be 0 to" mt~pages~items"; found" answer
        return
      end
      if answer == 0 | answer == current then do
        if mt~showing > 0 & mt~showing \== current then self~ctlOp(mt~pages[mt~showing]~oodPeer, 0, "hide")
        self~ctlOp(page~oodPeer, 0, "show")
        mt~showing = current
        if mt~selChange then self~invoke(dlg, "TABOWNERSELCHANGE", .array~of(page, current))
        return
      end
      self~winMsg(dlg~oodPeer, id, 4876, answer - 1, 0)
    end
    return
  end
  return
/* Ok and Cancel of a tab owner: every page ends first, as in a property sheet. */
::method todEnd unguarded
  use arg dlg, isOk
  do mt over self~todTabs(dlg)
    do page over mt~pages
      page~endExecution(isOk)
    end
  end
  if isOk then dlg~initCode = 1
  else dlg~initCode = 2
  dlg~ensureFinished(.false)
  return .true
::method tod_tabOwnerOk unguarded
  use arg self_
  return self~todEnd(self_, .true)
::method tod_tabOwnerCancel unguarded
  use arg self_
  return self~todEnd(self_, .false)

/*==== v0.29.0 ===========================================================================*/
/* MonthCalendar~getGridInfo(info): a part of the calendar.  The directory names the part:
   PART (CONTROL NEXT PREV FOOTER CALENDAR HEADER BODY ROW CELL), WHAT (words of DATE RECT
   NAME), INDEX (the calendar, 1), ROW and COL (1-based) for a row or a cell.  It is filled
   with STARTDATE and ENDDATE, RECT, NAME, and SELECTED for a cell.  True; false if there is
   no such part.  The page shows one calendar, so INDEX above 1 answers false.
   Upstream's DLL reads WHAT wrongly (RECT gives the name and NAME the rectangle, and only
   one of the three is answered); here each word asked for is answered. */
::method mc_getGridInfo unguarded
  use arg self_, msg, a
  info = a[1]
  if \info~isA(.Directory) then raise syntax 93.948 array(1, "Directory")
  if info["PART"] == .nil then raise syntax 93.900 array("the directory, argument 1, must have the index PART")
  if info["WHAT"] == .nil then raise syntax 93.900 array("the directory, argument 1, must have the index WHAT")
  part = info["PART"]~strip~upper
  if "CONTROL NEXT PREV FOOTER CALENDAR HEADER BODY ROW CELL"~wordPos(part) == 0 then raise syntax 93.900 array("the index PART of the directory, argument 1, must be one of CONTROL, NEXT, PREV, FOOTER, CALENDAR, HEADER, BODY, ROW, or CELL; found" info["PART"])
  what = info["WHAT"]~upper
  if what~pos("DATE") == 0 & what~pos("RECT") == 0 & what~pos("NAME") == 0 then raise syntax 93.900 array("the index WHAT of the directory, argument 1, must have at least one of DATE, RECT, or NAME; found" info["WHAT"])
  if info["INDEX"] == .nil then info["INDEX"] = 1
  if \info["INDEX"]~datatype("W") then raise syntax 93.900 array("the index INDEX of the directory, argument 1, must be a whole number; found" info["INDEX"])
  row = 1
  col = 1
  if part == "ROW" | part == "CELL" then do
    row = info["ROW"]
    if row == .nil then raise syntax 93.900 array("the directory, argument 1, must have the index ROW")
    if \row~datatype("W") then raise syntax 93.900 array("the index ROW of the directory, argument 1, must be a whole number; found" row)
  end
  if part == "CELL" then do
    col = info["COL"]
    if col == .nil then raise syntax 93.900 array("the directory, argument 1, must have the index COL")
    if \col~datatype("W") then raise syntax 93.900 array("the index COL of the directory, argument 1, must be a whole number; found" col)
  end
  if info["INDEX"] \== 1 then return .false
  answer = self~op(self_, "mc.grid", part, (row - 1) (col - 1))
  if answer == "" then return .false
  parse var answer rect (self~sep) from (self~sep) to (self~sep) name (self~sep) selected
  if part == "CELL" then info["SELECTED"] = (selected == 1)
  if what~pos("DATE") > 0 then if from \== "" then do
    info["STARTDATE"] = .DateTime~fromIsoDate(from".000000")
    info["ENDDATE"] = .DateTime~fromIsoDate(to".000000")
  end
  if what~pos("RECT") > 0 then do
    parse var rect left top right bottom .
    info["RECT"] = self~classOf("Rect")~new(left, top, right, bottom)
  end
  if what~pos("NAME") > 0 then if "CALENDAR CELL HEADER"~wordPos(part) > 0 then info["NAME"] = name
  return .true
/* dimBitmap(id, hBmp, width, height, stepX, stepY, steps): Windows paints the bitmap onto
   the button in steps, as a grid of growing squares.  Here it is painted once, whole: the
   end of that effect.  0; -1 if the ID is not a button. */
::method dlgext_dimBitmap unguarded
  expose bitmaps
  use arg self_, msg, a
  id = self~resolveId(self_, a[1])
  if id < 1 then return -1
  d = self_~oodPeer
  if d~kinds[id] \== "BUTTON" then return -1
  key = bitmaps[a[2]]
  if key == .nil then return -1
  self~ctlOp(d, id, "gdi", "image", .array~of(key, 0, 0, 0, 0, a[3], a[4])~makeString("L", self~sep), "")
  return 0

/*==== v0.28.0: CommonDialogCustomizations: the program's own controls in a file dialog ===*/
/* The controls are kept as entries of the dialog's state and drawn by OodFileDialog
   (oodExtras.cls) below the file list.  An entry: kind (CHECK COMBO EDIT MENU BUTTON RADIO
   SEP TEXT GROUP OPENDROP), id, text, checked, state, items, selected, group, prominent.
   Answers are HRESULT numbers as on Windows: 0 is S_OK. */
::method cdcList unguarded
  use arg self_
  p = self_~oodPeer
  if p["CUSTOM"] == .nil then p["CUSTOM"] = .array~new
  return p["CUSTOM"]
::method cdcFind unguarded         -- the entry with an ID given as a number or a global symbol; .nil
  use arg self_, rxID
  id = self~resolveId(.nil, rxID)
  do entry over self~cdcList(self_)
    if entry~id == id then return entry
  end
  return .nil
::method cdcItem unguarded         -- an item of a container entry; .nil
  use arg entry, rxID
  id = self~resolveId(.nil, rxID)
  do item over entry~list
    if item~id == id then return item
  end
  return .nil
::method cdcLive unguarded         -- the file dialog while it is shown; .nil
  use arg self_
  return self_~oodPeer["LIVE"]
::method cdcSync unguarded         -- take what the user did in the shown dialog into the entries
  use arg self_
  live = self~cdcLive(self_)
  if live \== .nil then live~customSync
  return
::method cdcPush unguarded         -- show an entry's new state in the shown dialog
  use arg self_, entry
  live = self~cdcLive(self_)
  if live \== .nil then live~customApply(entry)
  return 0
::method cdcAdd unguarded
  use arg self_, kind, rxID, text
  if self~cdcLive(self_) \== .nil then return 2147549183     -- E_UNEXPECTED: the dialog is shown
  id = self~resolveId(.nil, rxID)
  if id < 1 then return 1                                    -- ERROR_INVALID_FUNCTION, as upstream
  if self~cdcFind(self_, id) \== .nil then return 2147942487 -- E_INVALIDARG: the ID is in use
  entry = .directory~new
  entry~kind = kind
  entry~id = id
  entry~text = text
  entry~checked = .false
  entry~state = "ENABLEDVISIBLE"
  entry~list = .array~new
  entry~selected = 0
  entry~group = self_~oodPeer["GROUP"]
  entry~prominent = .false
  self~cdcList(self_)~append(entry)
  return 0
::method cid_initCustomizations unguarded
  return 0
::method cid_addCheckButton unguarded      -- addCheckButton(id, label, checked)
  use arg self_, msg, a
  rc = self~cdcAdd(self_, "CHECK", a[1], a[2])
  if rc == 0 then if a~hasIndex(3) then self~cdcFind(self_, a[1])~checked = (a[3] == .true)
  return rc
::method cid_addComboBox unguarded
  use arg self_, msg, a
  return self~cdcAdd(self_, "COMBO", a[1], "")
::method cid_addEditBox unguarded          -- addEditBox(id, text)
  use arg self_, msg, a
  return self~cdcAdd(self_, "EDIT", a[1], self~opt(a, 2))
::method cid_addMenu unguarded
  use arg self_, msg, a
  return self~cdcAdd(self_, "MENU", a[1], a[2])
::method cid_addPushButton unguarded
  use arg self_, msg, a
  return self~cdcAdd(self_, "BUTTON", a[1], a[2])
::method cid_addRadioButtonList unguarded
  use arg self_, msg, a
  return self~cdcAdd(self_, "RADIO", a[1], "")
::method cid_addSeparator unguarded
  use arg self_, msg, a
  return self~cdcAdd(self_, "SEP", a[1], "")
::method cid_addText unguarded
  use arg self_, msg, a
  return self~cdcAdd(self_, "TEXT", a[1], a[2])
::method cid_enableOpenDropDown unguarded  -- the Open or Save button gets a list of its own; items by addControlItem
  use arg self_, msg, a
  do entry over self~cdcList(self_)
    if entry~kind == "OPENDROP" then return 2147549183
  end
  return self~cdcAdd(self_, "OPENDROP", a[1], "")
::method cid_startVisualGroup unguarded    -- startVisualGroup(id, label): the controls added until endVisualGroup stand under the label
  use arg self_, msg, a
  if self_~oodPeer["GROUP"] \== .nil then return 2147549183
  rc = self~cdcAdd(self_, "GROUP", a[1], a[2])
  if rc == 0 then self_~oodPeer["GROUP"] = self~resolveId(.nil, a[1])
  return rc
::method cid_endVisualGroup unguarded
  use arg self_
  self_~oodPeer["GROUP"] = .nil
  return 0
::method cid_addControlItem unguarded      -- addControlItem(containerID, label, itemID)
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if "COMBO RADIO MENU OPENDROP"~wordPos(entry~kind) == 0 then return 2147942487
  id = self~resolveId(.nil, a[3])
  if id < 1 then return 1
  if self~cdcItem(entry, id) \== .nil then return 2147942487
  if entry~kind == "RADIO" then if self~cdcLive(self_) \== .nil then return 2147549183   -- the buttons are made with the dialog
  item = .directory~new
  item~id = id
  item~text = a[2]
  item~state = "ENABLEDVISIBLE"
  entry~list~append(item)
  return self~cdcPush(self_, entry)
::method cid_removeControlItem unguarded   -- not for a radio button list, as on Windows (E_NOTIMPL)
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if entry~kind == "RADIO" then return 2147500033
  item = self~cdcItem(entry, a[2])
  if item == .nil then return 2147942487
  self~cdcSync(self_)
  entry~list~removeItem(item)
  if entry~selected == item~id then entry~selected = 0
  return self~cdcPush(self_, entry)
::method cid_removeAllControlItems unguarded   -- Windows does not implement it: E_NOTIMPL
  return 2147500033
::method cdcState unguarded        -- a state keyword, checked: INACTIVE ENABLED VISIBLE ENABLEDVISIBLE
  use arg word, position
  word = word~strip~upper
  if "INACTIVE ENABLED VISIBLE ENABLEDVISIBLE"~wordPos(word) == 0 then raise syntax 93.914 array(position, "INACTIVE, ENABLED, VISIBLE, or ENABLEDVISIBLE", word)
  return word
::method cid_getControlState unguarded
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  return entry~state
::method cid_setControlState unguarded     -- setControlState(id, state)
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  entry~state = self~cdcState(a[2], 2)
  return self~cdcPush(self_, entry)
::method cid_getControlItemState unguarded
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  item = self~cdcItem(entry, a[2])
  if item == .nil then return 2147942487
  return item~state
::method cid_setControlItemState unguarded -- setControlItemState(containerID, itemID, state)
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  item = self~cdcItem(entry, a[2])
  if item == .nil then return 2147942487
  item~state = self~cdcState(a[3], 3)
  return self~cdcPush(self_, entry)
::method cid_setControlItemText unguarded
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  item = self~cdcItem(entry, a[2])
  if item == .nil then return 2147942487
  self~cdcSync(self_)
  item~text = a[3]
  return self~cdcPush(self_, entry)
::method cid_setControlLabel unguarded     -- the text of a check button, push button, text, menu or group
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  entry~text = a[2]
  return self~cdcPush(self_, entry)
::method cid_getCheckButtonState unguarded -- isChecked(id)
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if entry~kind \== "CHECK" then return 2147942487
  self~cdcSync(self_)
  return entry~checked
::method cid_setCheckButtonState unguarded -- setCheckButtonState(id, checked), check(id), uncheck(id)
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if entry~kind \== "CHECK" then return 2147942487
  checked = .true
  if a~hasIndex(2) then checked = (a[2] == .true)
  if msg == "CHECK" then checked = .true
  if msg == "UNCHECK" then checked = .false
  entry~checked = checked
  return self~cdcPush(self_, entry)
::method cid_getEditBoxText unguarded
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if entry~kind \== "EDIT" then return 2147942487
  self~cdcSync(self_)
  return entry~text
::method cid_setEditBoxText unguarded
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if entry~kind \== "EDIT" then return 2147942487
  entry~text = a[2]
  return self~cdcPush(self_, entry)
::method cid_getSelectedControlItem unguarded  -- the ID of the item chosen in a container; E_FAIL (2147500037) if none is
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  self~cdcSync(self_)
  if entry~selected == 0 then return 2147500037
  return entry~selected
::method cid_setSelectedControlItem unguarded  -- for a combo box or a radio button list
  use arg self_, msg, a
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if entry~kind \== "COMBO" & entry~kind \== "RADIO" then return 2147942487
  item = self~cdcItem(entry, a[2])
  if item == .nil then return 2147942487
  entry~selected = item~id
  return self~cdcPush(self_, entry)
::method cid_makeProminent unguarded       -- Windows puts the control beside the Open button; here it is drawn first
  use arg self_, msg, a
  if self~cdcLive(self_) \== .nil then return 2147549183
  entry = self~cdcFind(self_, a[1])
  if entry == .nil then return 2147942487
  if "CHECK BUTTON COMBO MENU TEXT"~wordPos(entry~kind) == 0 then return 2147942487
  entry~prominent = .true
  return 0

/*==== v0.31.0: ResourceImage, pictures from a binary resource file ======================*/
/* The reader that is plugged in (.oodn~resourceProvider, see "ResDialog and BinaryMenuBar")
 * answers a third message for this:
 *   resourceData(library, type, id)  ->  .nil, or the bytes of that resource as in the file
 * type is the number of the resource type: 1 cursor, 2 bitmap, 3 icon, 12 cursor group,
 * 14 icon group.  id is numeric.  This layer makes a .bmp, .ico or .cur file of the bytes,
 * which the page shows.  A ResourceImage of a dialog that is not a ResDialog stands for
 * ooDialog.dll: its four icons (IDs 11 to 14) are the KDE application icon. */
::method ri_init unguarded
  expose riCount
  use arg self_, msg, a
  if \var("RICOUNT") then riCount = 0
  riCount = riCount + 1
  p = .directory~new
  p["LIB"] = ""; p["VALID"] = .true; p["ERR"] = 0
  p["HANDLE"] = "0x"d2x(268435456 + riCount * 65536)~right(16, "0")
  self_~oodPeer = p
  src = a[1]
  if a~hasIndex(2) then do                 -- (the old form: file name, dialog)
    if \a[2]~isA(self~classOf("PlainBaseDialog")) then raise syntax 93.948 array(2, "PlainBaseDialog")
    if src~string~caselessEquals("oodialog.dll") then return 0
    if \a[2]~isA(self~classOf("ResDialog")) then raise syntax 93.948 array(2, "ResDialog")
    src = a[2]
  end
  if src~isA(self~classOf("ResDialog")) then p["LIB"] = self~path(src~library)
  else if src~isA(self~classOf("PlainBaseDialog")) then nop
  else do
    file = self~path(src~string)
    if SysIsFile(file) then p["LIB"] = file
    else do
      p["VALID"] = .false
      p["ERR"] = 126                       -- (ERROR_MOD_NOT_FOUND)
    end
  end
  return 0
::method riPeer unguarded          -- the state of a ResourceImage; an error if it is null
  use arg self_
  p = self_~oodPeer
  if \p["VALID"] then raise syntax 98.900 array("The ResourceImage object is null: it was released, or its file was not found")
  return p
::method ri_isNull unguarded
  use arg self_
  return \self_~oodPeer["VALID"]
::method ri_systemErrorCode unguarded
  use arg self_
  return self_~oodPeer["ERR"]
::method ri_handle unguarded
  use arg self_
  return self~riPeer(self_)["HANDLE"]
::method ri_release unguarded
  use arg self_
  p = self_~oodPeer
  p["VALID"] = .false
  p["ERR"] = 0
  return 0
::method ri_getImage unguarded     -- getImage(id, type, size, flags): an Image, a null Image if the resource is not there
  use arg self_, msg, a
  p = self~riPeer(self_)
  p["ERR"] = 0
  key = self~riImage(p, self~resolveId(.nil, a[1]), self~imageType(a, 2, 0), self~riWidth(a))
  if key == "" then p["ERR"] = 1814      -- (ERROR_RESOURCE_NAME_NOT_FOUND)
  return self~classOf("Image")~new(key)
::method ri_getImages unguarded    -- getImages(ids, type, size, flags): an array of Images
  use arg self_, msg, a
  if \a[1]~isA(.Array) then raise syntax 93.948 array(1, "Array")
  p = self~riPeer(self_)
  p["ERR"] = 0
  type = self~imageType(a, 2, 0)
  width = self~riWidth(a)
  images = .array~new
  do id over a[1]
    key = self~riImage(p, self~resolveId(.nil, id), type, width)
    if key == "" then p["ERR"] = 1814
    images~append(self~classOf("Image")~new(key))
  end
  return images
::method riWidth unguarded         -- the width of the size argument (argument 3); 0 if omitted
  use arg a
  if \a~hasIndex(3) then return 0
  if a[3]~isA(self~classOf("Size")) then return a[3]~width
  return 0
::method riImage unguarded         -- the page's name of one picture of a resource file; "" if it is not there
  expose resImages resSizes
  use arg p, id, type, width
  if \var("RESIMAGES") then do
    resImages = .directory~new
    resSizes = .directory~new
  end
  if \id~datatype("W") then return ""
  if id < 1 then return ""
  lib = p["LIB"]
  if lib == "" then do                     -- ooDialog.dll
    if type == 1 & id >= 11 & id <= 14 then return self~systemImage(32512, 1)
    return ""
  end
  key = "res:"lib":"type":"id":"width
  if resImages~hasIndex(key) then return resImages[key]
  provider = self~needProvider("an image from a resource file")
  if \provider~hasMethod("resourceData") then
    raise syntax 98.900 array("ooDialog/WASM: the reader of binary Windows resources does not answer resourceData(library, type, id) (see oodWeb.cls)")
  made = .nil
  kind = "x-icon"
  if type == 0 then do
    kind = "bmp"
    dib = provider~resourceData(lib, 2, id)
    if dib \== .nil then made = self~bmpOfDib(dib)
  end
  else if type == 1 | type == 2 then made = self~icoOfGroup(provider, lib, id, type, width)
  if made == .nil then do
    resImages[key] = ""
    return ""
  end
  self~web~image(key, "data:image/"kind";base64,"made[1]~encodeBase64)
  resSizes[key] = .array~of(made[2], made[3])
  resImages[key] = key
  return key
::method resImageSize unguarded    -- width and height of a picture made by riImage; .nil if the name is not one
  expose resSizes
  use arg key
  if \var("RESSIZES") then return .nil
  return resSizes[key]
::method u16le unguarded
  use arg n
  return x2c(d2x(n, 4))~reverse
::method u32le unguarded
  use arg n
  return x2c(d2x(n, 8))~reverse
/* A bitmap resource is a .bmp file without its first 14 bytes.  Those say where the pixels
   begin: after the header and the colour table. */
::method bmpOfDib unguarded        -- (file bytes, width, height), .nil if the header is not one this knows
  use arg dib
  if dib~length < 12 then return .nil
  size = self~le32(dib~substr(1, 4))
  if size == 12 then do                    -- (the OS/2 header)
    width = self~le32(dib~substr(5, 2))
    height = self~le32(dib~substr(7, 2))
    bits = self~le32(dib~substr(11, 2))
    table = 0
    if bits <= 8 then table = 2 ** bits * 3
  end
  else do
    if size < 40 | dib~length < size then return .nil
    width = self~le32(dib~substr(5, 4))
    height = self~le32(dib~substr(9, 4))~abs
    bits = self~le32(dib~substr(15, 2))
    compression = self~le32(dib~substr(17, 4))
    colors = self~le32(dib~substr(33, 4))
    if colors == 0 & bits <= 8 then colors = 2 ** bits
    table = colors * 4
    if size == 40 & compression == 3 then table = table + 12      -- (three colour masks)
    if size == 40 & compression == 6 then table = table + 16      -- (four colour masks)
  end
  file = "BM" || self~u32le(14 + dib~length) || self~u32le(0) || self~u32le(14 + size + table) || dib
  return .array~of(file, width, height)
/* An icon or cursor is a group resource, which lists the pictures of several sizes, and one
   resource a picture.  The picture whose width is nearest the width asked for is taken (32
   if none is asked for), and of those the one with most colours.  A .ico or .cur file with
   that one picture is made. */
::method icoOfGroup unguarded      -- (file bytes, width, height), .nil if the resource is not there
  use arg provider, lib, id, type, width
  isIcon = (type == 1)
  if isIcon then group = provider~resourceData(lib, 14, id)
  else group = provider~resourceData(lib, 12, id)
  if group == .nil then return .nil
  if group~length < 6 then return .nil
  count = self~le32(group~substr(5, 2))
  if width < 1 then width = 32
  best = .nil
  bestScore = 0
  do i = 0 to count - 1
    entry = group~substr(7 + i * 14, 14)
    if entry~length < 14 then leave
    if isIcon then do
      w = entry~substr(1, 1)~c2d
      h = entry~substr(2, 1)~c2d
      if w == 0 then w = 256
      if h == 0 then h = 256
    end
    else do
      w = self~le32(entry~substr(1, 2))
      h = self~le32(entry~substr(3, 2)) % 2      -- (the cursor's height counts the mask too)
    end
    bits = self~le32(entry~substr(7, 2))
    score = bits - (w - width)~abs * 100
    if best == .nil | score > bestScore then do
      best = .array~of(entry, w, h)
      bestScore = score
    end
  end
  if best == .nil then return .nil
  entry = best[1]
  if isIcon then data = provider~resourceData(lib, 3, self~le32(entry~substr(13, 2)))
  else data = provider~resourceData(lib, 1, self~le32(entry~substr(13, 2)))
  if data == .nil then return .nil
  w = best[2]; h = best[3]
  wByte = x2c(d2x(w // 256, 2)); hByte = x2c(d2x(h // 256, 2))
  if isIcon then
    dirEntry = wByte || hByte || entry~substr(3, 1) || "00"x || entry~substr(5, 4)
  else do
    if data~length < 4 then return .nil
    dirEntry = wByte || hByte || "0000"x || data~substr(1, 4)      -- (the hot spot is the picture's first four bytes)
    data = data~substr(5)
  end
  file = "0000"x || self~u16le(type) || self~u16le(1) || dirEntry || self~u32le(data~length) || self~u32le(22) || data
  return .array~of(file, w, h)

/*==== The images of the system: KDE Breeze icons stand for those of Windows ============*/
/* The KDE icons are not part of this file: they are under the GNU LGPL, this file is under
   the CPL.  They are in oodKdeIcons.txt, which tools/oodbuild.rex makes from src/kde and
   which is kept beside this file.  Each line: type id symbol name base64(SVG).  Without
   the file there are no system images, and nothing else changes.
   The table: a directory "type id" and SYMBOL -> the page's image name "kde:<file>".
   Type 1 icon (IDI_, OIC_), 0 bitmap (OBM_).  Each icon is given to the page the first
   time the table is asked for. */
::method kdeTable unguarded
  expose kdeTable
  if var("KDETABLE") then return kdeTable
  kdeTable = .directory~new
  sent = .set~new
  do row over self~kdeRows
    if row~left(1) == "#" then iterate
    parse var row type id symbol name data
    if name == "" then iterate
    key = "kde:"name
    if \sent~hasIndex(key) then do
      self~web~image(key, "data:image/svg+xml;base64,"data)
      sent~put(key)
    end
    kdeTable[type id] = key
    kdeTable[symbol] = key
    if symbol~left(4) == "IDI_" then kdeTable["OIC_"symbol~substr(5)] = key
  end
  kdeTable["OIC_SAMPLE"] = kdeTable["IDI_APPLICATION"]
  kdeTable["OIC_ERROR"] = kdeTable["IDI_HAND"]
  kdeTable["OIC_QUES"] = kdeTable["IDI_QUESTION"]
  kdeTable["OIC_WARNING"] = kdeTable["IDI_EXCLAMATION"]
  kdeTable["OIC_BANG"] = kdeTable["IDI_EXCLAMATION"]
  kdeTable["OIC_INFORMATION"] = kdeTable["IDI_ASTERISK"]
  kdeTable["OIC_NOTE"] = kdeTable["IDI_ASTERISK"]
  return kdeTable
::method imageType unguarded       -- the type argument of the Image class: a number or a keyword; the default if omitted
  use arg a, i, default
  if \a~hasIndex(i) then return default
  v = a[i]
  if \v~isA(.String) then return default
  if v~datatype("W") then return v
  v = v~upper
  if v~pos("ICON") > 0 then return 1
  if v~pos("CURSOR") > 0 then return 2
  if v~pos("BITMAP") > 0 then return 0
  return default
::method kdeRows unguarded         -- the lines of oodKdeIcons.txt, which is beside this file; none if it is not there
  file = filespec("LOCATION", .context~package~name)"oodKdeIcons.txt"
  if \SysIsFile(file) then file = "oodKdeIcons.txt"
  if \SysIsFile(file) then return .array~new
  stream = .stream~new(file)
  if stream~open("READ") \== "READY:" then return .array~new
  rows = stream~arrayIn
  stream~close
  return rows
::method systemImage unguarded     -- a system image by number or symbol and type: the page's image name; "" if there is none
  use arg id, type
  if \id~isA(.String) then return ""
  table = self~kdeTable
  key = table[id~upper]
  if key \== .nil then return key
  if \id~datatype("W") then return ""
  key = table[type id]
  if key == .nil then return ""
  return key

::resource oodjs
/* oodialog-web.js -- the page side of ooDialog for ooRexx/WASM.
 * Architecture: Tom Dyer.  Code: Claude (Fable 5.2).
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
 * This program and the accompanying materials are made available under the terms of the
 * Common Public License v1.0, which accompanies this distribution (file LICENSE), the
 * licence of ooDialog itself. A copy is also at https://www.oorexx.org/license.html
 *
 * Runs in the page's realm (window.__ood).  It stands where user32/comctl32
 * stand for the Windows DLL: it owns the dialogs and controls (DOM elements),
 * answers a subset of the Win32 control messages (msg), and posts WM_COMMAND
 * style events to Rexx through one queued handler.
 */
(function (W) {
  'use strict';
  if (W.__ood) return;
  const D = W.document;
  const ood = W.__ood = { version: '0.1.0', dialogs: new Map(), handler: null, z: 5000, scale: 1.25, log: [], clip: '' };
  // WM_COPY and WM_CUT: the page keeps the text for WM_PASTE (a page cannot read the system clipboard
  // without the user's leave and a promise); the system clipboard is also offered the text where allowed.
  /* ood.clipboard(op, text) (v0.43.0): the call winsystm.cls's WindowsClipboard makes on a renderer
     (the ooDialog Qt6 chat's contract): get answers the text ('' for none), set and empty '0', has
     '1' or '0'.  The page's clipboard is ood.clip, the one WM_COPY, WM_CUT and WM_PASTE use.  It is
     kept in step with the system's as far as a page may: what is set is offered to the system
     clipboard, and what the user copies, cuts or pastes in the page is taken into it.  Text another
     program put on the system clipboard is seen only when the user pastes it into the page. */
  ood.clipboard = (op, text) => {
    const offer = () => { try { if (navigator.clipboard) navigator.clipboard.writeText(ood.clip).catch(() => {}); } catch (e) { /* not allowed here */ } };
    switch (String(op)) {
      case 'get': return ood.clip;
      case 'set': ood.clip = text === undefined || text === null ? '' : String(text); offer(); return '0';
      case 'empty': ood.clip = ''; offer(); return '0';
      case 'has': return ood.clip === '' ? '0' : '1';
    }
    return '';
  };
  D.addEventListener('copy', () => { const s = String(W.getSelection ? W.getSelection() : ''), a = D.activeElement;
    const t = a && typeof a.selectionStart === 'number' && a.selectionEnd > a.selectionStart ? a.value.slice(a.selectionStart, a.selectionEnd) : s; if (t) ood.clip = t; }, true);
  D.addEventListener('cut', () => { const a = D.activeElement; if (a && typeof a.selectionStart === 'number' && a.selectionEnd > a.selectionStart) ood.clip = a.value.slice(a.selectionStart, a.selectionEnd); }, true);
  D.addEventListener('paste', (e) => { const t = e.clipboardData && e.clipboardData.getData('text/plain'); if (t) ood.clip = t; }, true);
  function clipPut(m) {
    ood.clip = m.value.slice(m.selectionStart, m.selectionEnd);
    try { if (navigator.clipboard) navigator.clipboard.writeText(ood.clip).catch(() => {}); } catch (e) { /* not allowed here */ }
  }

  const CSS = `
.ood-back{position:fixed;inset:0;background:rgba(0,0,0,.18)}
.ood-dlg{position:fixed;background:#f0f0f0;color:#000;border:1px solid #6b6b6b;box-shadow:0 6px 24px rgba(0,0,0,.35);
  font-family:"Segoe UI",Tahoma,"DejaVu Sans",Arial,sans-serif;line-height:normal;user-select:none;-webkit-user-select:none}
.ood-dlg *{box-sizing:border-box;font:inherit}
.ood-dlg.ood-child{position:absolute;border:0;box-shadow:none;background:transparent}
.ood-title{display:flex;align-items:center;height:1.9em;background:#fff;border-bottom:1px solid #d0d0d0;cursor:move;padding-left:.5em;touch-action:none}
.ood-dlg.ood-inactive .ood-title{color:#777}
.ood-title span{flex:1;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
.ood-x{width:2.6em;height:100%;border:0;background:transparent;cursor:pointer;font-size:1em}
.ood-x:hover{background:#e81123;color:#fff}
.ood-client{position:relative;overflow:hidden}
.ood-grip{position:absolute;right:0;bottom:0;width:14px;height:14px;z-index:5;cursor:nwse-resize;touch-action:none;user-select:none;-webkit-user-select:none;
  background:linear-gradient(135deg,transparent 0 46%,#8a8a8a 46% 54%,transparent 54% 64%,#8a8a8a 64% 72%,transparent 72% 82%,#8a8a8a 82% 90%,transparent 90%)}
@media (pointer:coarse){.ood-grip{width:28px;height:28px}}   /* a finger: at 14 px, scaled into a phone's window, the touch goes to the control beside it */
.ood-c{position:absolute;margin:0}
.ood-c[hidden]{display:none}
button.ood-c{padding:0;border:1px solid #adadad;background:#e1e1e1;border-radius:0;cursor:default;white-space:nowrap;overflow:hidden;color:#000}
button.ood-c:hover{border-color:#0078d7;background:#e5f1fb}
button.ood-c.ood-def{border:2px solid #0078d7}
button.ood-c:disabled{color:#838383;border-color:#bfbfbf;background:#ccc}
.ood-static{overflow:hidden;white-space:pre-wrap}
.ood-static.ood-oneline{white-space:pre}
.ood-edit{border:1px solid #7a7a7a;background:#fff;color:#000;padding:0 2px;user-select:text;-webkit-user-select:text;border-radius:0;outline:none;resize:none}
.ood-edit:focus{border-color:#0078d7}
.ood-edit:disabled,.ood-edit[readonly]{background:#f0f0f0}
.ood-check{display:flex;align-items:center;gap:.3em;white-space:nowrap;overflow:hidden}
.ood-check input{margin:0}
fieldset.ood-c{border:1px solid #d5d5d5;padding:0;pointer-events:none;min-width:0}
fieldset.ood-c legend{padding:0 .2em;margin-left:.5em;line-height:1}
select.ood-c{border:1px solid #7a7a7a;background:#fff;color:#000;border-radius:0;padding:0}
.ood-progress{border:1px solid #bcbcbc;background:#e6e6e6;overflow:hidden}
.ood-progress div{height:100%;width:0;background:#06b025}
.ood-frame{pointer-events:none}
.ood-todo{border:1px dashed #a33;color:#a33;font-size:.85em;overflow:hidden;padding:2px}
.ood-u{text-decoration:underline}
.ood-deliver{position:fixed;inset:4vh 4vw;display:flex;flex-direction:column;background:#fff;border:1px solid #555;box-shadow:0 6px 24px rgba(0,0,0,.4);font:13px 'Segoe UI',Tahoma,sans-serif;color:#222}
.ood-deliverbar{display:flex;flex-wrap:wrap;gap:.6em;align-items:center;padding:.5em .7em;background:#1f3f66;color:#fff}
.ood-deliverbar span{flex:1 1 12em;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.ood-deliveract{color:#1f3f66;background:#fff;border-radius:3px;padding:.25em .8em;text-decoration:none}
.ood-deliverview{flex:1;border:0;width:100%;background:#888}
.ood-rb{position:absolute;display:flex;flex-wrap:wrap;box-sizing:border-box;background:#f0f0f0;border-bottom:1px solid #d0d0d0;font:12px 'Segoe UI',Tahoma,sans-serif;color:#222}
.ood-rbband{display:flex;align-items:center;gap:4px;box-sizing:border-box;min-height:26px;padding:2px 4px;border-right:1px solid #d0d0d0;min-width:0}
.ood-rbbreak{flex-basis:100%;height:0}
.ood-rbgrip{width:3px;align-self:stretch;margin:2px 1px;border-left:1px dotted #888;border-right:1px dotted #888}
.ood-rbtext{white-space:nowrap}
.ood-rb .ood-tb{border-bottom:0;background:transparent;padding:0}
.ood-tb{position:absolute;display:flex;flex-wrap:wrap;align-items:center;gap:2px;box-sizing:border-box;padding:2px 3px;background:#f0f0f0;border-bottom:1px solid #d0d0d0}
.ood-tbbtn{font:12px 'Segoe UI',Tahoma,sans-serif;padding:2px 8px;border:1px solid transparent;border-radius:2px;background:transparent;color:#222}
.ood-tbbtn:hover:not(:disabled){border-color:#7a9ac0;background:#e5f1fb}
.ood-tbbtn:disabled{color:#999}
.ood-tbsep{width:1px;align-self:stretch;margin:2px 3px;background:#bbb}
.ood-stb{position:absolute;display:flex;box-sizing:border-box;background:#f0f0f0;border-top:1px solid #d0d0d0;font:12px 'Segoe UI',Tahoma,sans-serif;color:#222}
.ood-stbpart{box-sizing:border-box;padding:3px 6px;border-right:1px solid #c8c8c8;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ood-stbpart:last-child{border-right:0}
.ood-sbar{margin:0;accent-color:#888}
.ood-pushed{border-style:inset;background:#cce4f7}
.ood-tip{position:fixed;z-index:100000;background:#fff;color:#333;border:1px solid #767676;border-radius:3px;padding:3px 7px;font:12px 'Segoe UI',Tahoma,sans-serif;box-shadow:2px 2px 4px rgba(0,0,0,.25);pointer-events:none}
.ood-tip b{display:block;margin-bottom:2px}
.ood-mc{background:#fff;border:1px solid #7a7a7a;box-sizing:border-box;padding:4px 6px;cursor:default;outline:none;user-select:none;overflow:hidden}
.ood-mc-head{display:flex;align-items:center;justify-content:space-between;padding:2px 0 4px}
.ood-mc-head button{border:0;background:none;font:inherit;font-size:15px;line-height:1;padding:0 6px;cursor:pointer}
.ood-mc-head button:hover{color:#0078d7}
.ood-mc-grid{display:grid;grid-template-columns:repeat(7,minmax(22px,1fr));text-align:center}
.ood-mc-wd{color:#555;border-bottom:1px solid #d0d0d0;padding:1px 0;margin-bottom:2px}
.ood-mc-day{padding:1px 2px;border:1px solid transparent}
.ood-mc-cells{display:grid;grid-template-columns:repeat(4,1fr);text-align:center;gap:2px}
.ood-mc-cell{padding:6px 2px;border:1px solid transparent;cursor:default}.ood-mc-cell:hover{background:#e5f1fb}
.ood-mc-title.ood-mc-up:hover{color:#0066cc;cursor:pointer}
.ood-mc-day:hover{background:#e5f1fb}
.ood-mc-other{color:#9a9a9a}
.ood-mc-off{color:#c8c8c8;text-decoration:line-through}
.ood-mc-off:hover{background:none}
.ood-mc-bold{font-weight:bold}
.ood-mc-today{border-color:#0078d7}
.ood-mc-sel{background:#0078d7;color:#fff}
.ood-mc-sel:hover{background:#0078d7}
.ood-mc-foot{padding-top:4px;white-space:nowrap}
.ood-mc-foot:hover{color:#0078d7}
.ood-lv,.ood-tv{border:1px solid #7a7a7a;background:#fff;overflow:auto;outline:none;cursor:default}
.ood-lv table{border-collapse:collapse;table-layout:fixed}
.ood-lv th{position:sticky;top:0;background:#fff;border-right:1px solid #e5e5e5;border-bottom:1px solid #e5e5e5;font-weight:normal;padding:2px 6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ood-lv th:hover{background:#d9ebf9}
.ood-lv td{padding:1px 6px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ood-lv table.ood-grid td{border:1px solid #f0f0f0}
.ood-lv tr.ood-sel td,.ood-tv .ood-tvrow.ood-sel{background:#cce8ff}
.ood-lv:focus tr.ood-sel td,.ood-tv:focus .ood-tvrow.ood-sel{background:#0078d7;color:#fff}
.ood-lvchk{margin:0 .4em 0 0;vertical-align:middle}
.ood-dtp{display:flex;align-items:center;box-sizing:border-box;border:1px solid #7a7a7a;background:#fff;padding:0 0 0 3px;white-space:pre;overflow:visible;cursor:default}
.ood-dtp:focus{outline:1px dotted #000;outline-offset:-3px}
.ood-dtp-view{flex:1;overflow:hidden}
.ood-dtp-view.ood-dtp-off{color:#888}
.ood-dtp-f.ood-sel{background:#0060c0;color:#fff}
.ood-dtp-check{margin:0 3px 0 0}
.ood-dtp-btn{align-self:stretch;display:flex;align-items:center;justify-content:center;width:16px;border-left:1px solid #ccc;font-size:10px}
.ood-dtp-spin{flex-direction:column}
.ood-dtp-spin>span{flex:1;display:flex;align-items:center;line-height:1}
.ood-dtp-parse{flex:1;font:inherit;border:0;padding:0;outline:none;min-width:0}
.ood-dtp-pop{position:absolute;z-index:20;background:#fff;border:1px solid #7a7a7a;box-shadow:2px 2px 4px rgba(0,0,0,.3);padding:3px;font-size:12px;white-space:normal}
.ood-dtp-pophead{display:flex;justify-content:space-between;align-items:center;padding:2px 4px;font-weight:bold}
.ood-dtp-prev,.ood-dtp-next{cursor:pointer;padding:0 4px}
.ood-dtp-grid{display:grid;grid-template-columns:repeat(7,24px);text-align:center}
.ood-dtp-grid>span{padding:2px 0;cursor:pointer}
.ood-dtp-wd{color:#555;cursor:default!important}
.ood-dtp-other{color:#aaa}
.ood-dtp-grid>span.ood-sel{background:#0060c0;color:#fff}
.ood-imgbtn{display:inline-flex;align-items:center;justify-content:center;gap:4px}
.ood-tvrow.ood-drop{background:#cce4ff;outline:1px dotted #0060c0}
.ood-lv table[data-view="ICON"],.ood-lv table[data-view="SMALLICON"],.ood-lv table[data-view="LIST"]{display:block;table-layout:auto}
.ood-lv table[data-view="ICON"] tbody,.ood-lv table[data-view="SMALLICON"] tbody{display:flex;flex-wrap:wrap;align-content:flex-start}
.ood-lv table[data-view="LIST"] tbody{display:flex;flex-direction:column;flex-wrap:wrap;align-content:flex-start}
.ood-lv table[data-view="ICON"] tr,.ood-lv table[data-view="SMALLICON"] tr,.ood-lv table[data-view="LIST"] tr{display:block}
.ood-lv table[data-view="ICON"] tr{width:76px;margin:4px 2px}
.ood-lv table[data-view="ICON"] td,.ood-lv table[data-view="SMALLICON"] td,.ood-lv table[data-view="LIST"] td{display:block}
.ood-lv table[data-view="ICON"] td{text-align:center;white-space:normal;overflow-wrap:anywhere;padding:1px 2px}
.ood-lv table[data-view="SMALLICON"] tr{margin-right:12px}
.ood-tvrow{white-space:nowrap;padding:1px 4px}
.ood-tvtw{display:inline-block;width:1.1em;text-align:center;color:#555}
.ood-menubar{display:flex;background:#fff;border-bottom:1px solid #e5e5e5;padding:0 2px}
.ood-menubar button{border:0;background:transparent;padding:.15em .6em;cursor:default;color:#000}
.ood-menubar button:hover,.ood-menubar button.ood-mopen{background:#cce8ff}
.ood-menubar button:disabled{color:#999}
.ood-menu{position:fixed;background:#f2f2f2;border:1px solid #ccc;box-shadow:2px 2px 6px rgba(0,0,0,.3);padding:2px;font:13px "Segoe UI",Tahoma,"DejaVu Sans",Arial,sans-serif;color:#000;min-width:8em;user-select:none}
.ood-menu hr{border:0;border-top:1px solid #d7d7d7;margin:3px 0}
.ood-mi{display:flex;padding:.2em .4em;white-space:nowrap;cursor:default}
.ood-mi:hover{background:#91c9f7}
.ood-mi.ood-off{color:#999}
.ood-mi.ood-off:hover{background:transparent}
.ood-mark{width:1.3em;text-align:center}
.ood-mtext{flex:1}
.ood-macc{margin-left:2em;color:#555}
.ood-image{overflow:hidden}
.ood-image.ood-imgcenter{display:flex;align-items:center;justify-content:center}
.ood-image img{display:block;image-rendering:auto}
button.ood-c.ood-bmp:hover{background-color:transparent}
.ood-track{margin:0;padding:0;width:100%;height:100%;display:block;box-sizing:border-box}
.ood-trackmarks,.ood-trackmarks>div{position:absolute;pointer-events:none}.ood-trackmarks{inset:0}.ood-tic{background:#666}.ood-trksel{background:Highlight;opacity:.6}
option.ood-caret{outline:1px dotted currentColor;outline-offset:-1px}
.ood-ud{display:flex;flex-direction:column}
.ood-ud button{flex:1;min-height:0;padding:0;border:1px solid #adadad;background:#e1e1e1;font-size:.6em;line-height:1;color:#000;cursor:default}
.ood-ud button:hover{background:#e5f1fb;border-color:#0078d7}
.ood-tab{pointer-events:none}
.ood-tabstrip{display:flex;pointer-events:auto;height:1.75em;align-items:flex-end;padding-left:2px}
.ood-tabbtn{flex:none;white-space:nowrap;border:1px solid #d9d9d9;border-bottom:0;background:#f0f0f0;padding:0 .7em;height:1.5em;margin-right:-1px;cursor:default;color:#000}
.ood-tabbtn.ood-cur{background:#fff;height:1.75em;position:relative;top:1px}
.ood-tabpage{position:absolute;left:0;right:0;top:1.75em;bottom:0;border:1px solid #d9d9d9;background:#fff}
`;

  function boot() {
    if (ood.booted) return;
    const st = D.createElement('style');
    st.textContent = CSS;
    D.head.appendChild(st);
    ood.booted = true;
  }

  function fire(key, kind, id, code, extra) {
    if (ood.handler) ood.handler(String(key), kind, String(id), String(code), extra == null ? '' : String(extra));
  }
  const has = (opts, word) => opts.indexOf(word) >= 0;       // as StrStrI in the DLL
  function label(el, text) {                                  // & marks the accelerator
    el.textContent = '';
    const p = text.search(/&[^&]/);
    if (p < 0) { el.textContent = text.replace(/&&/g, '&'); return; }
    el.append(text.slice(0, p).replace(/&&/g, '&'));
    const u = D.createElement('span'); u.className = 'ood-u'; u.textContent = text[p + 1];
    el.append(u, text.slice(p + 2).replace(/&&/g, '&'));
  }
  const plain = (text) => text.replace(/&(.)/g, '$1');

  /* ---- dialogs ---------------------------------------------------------- */
  ood.create = function (spec, ctrls) {
    boot();
    const key = Number(spec.key);
    const opts = String(spec.opts || '').toUpperCase();
    const dlg = { key, opts, ctrls: new Map(), all: [], subs: new Set(), group: 0, defId: 1, modal: !spec.modeless, prevFocus: D.activeElement };
    const px = Math.round(Number(spec.fontSize || 8) * 96 / 72 * ood.scale * 100) / 100;
    const el = dlg.el = D.createElement('div');
    el.className = 'ood-dlg'; el.tabIndex = -1; el.style.outline = 'none';
    el.style.fontSize = px + 'px';
    if (spec.fontName && !/^MS Shell Dlg|^MS Sans Serif|^System$/i.test(spec.fontName))
      el.style.fontFamily = '"' + spec.fontName + '",' + '"Segoe UI",Tahoma,sans-serif';
    el.style.visibility = 'hidden';
    const host = spec.parent != null && spec.parent !== '' ? ood.dialogs.get(Number(spec.parent)) : null;
    dlg.child = !!host;
    if (host) { dlg.modal = false; el.classList.add('ood-child'); }
    const title = dlg.titleEl = D.createElement('div'); title.className = 'ood-title';
    const cap = dlg.capEl = D.createElement('span'); cap.textContent = spec.title || '';
    title.appendChild(cap);
    if (!has(opts, 'NOMENU')) {
      const x = D.createElement('button'); x.className = 'ood-x'; x.textContent = '✕'; x.tabIndex = -1;
      x.addEventListener('click', () => fire(key, 'CMD', 2, 0));
      title.appendChild(x);
    }
    const client = dlg.client = D.createElement('div'); client.className = 'ood-client';
    if (host) el.append(client); else el.append(title, client);
    if (dlg.modal) { dlg.back = D.createElement('div'); dlg.back.className = 'ood-back'; dlg.back.style.zIndex = ++ood.z; D.body.appendChild(dlg.back); dlg.back.hidden = true; }
    if (host) host.client.appendChild(el); else { el.style.zIndex = ++ood.z; D.body.appendChild(el); }

    // dialog base units, as Windows computes them from the dialog font
    const s = D.createElement('span');
    s.style.cssText = 'position:absolute;visibility:hidden;white-space:nowrap';
    s.textContent = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
    client.appendChild(s);
    const seen = s.getBoundingClientRect(), hk = host ? shrink(host.el) : 1;   // a dialog made inside a scaled one must not take the scale
    const r = { width: seen.width / hk, height: seen.height / hk };
    client.removeChild(s);
    dlg.fx = Math.floor((r.width / 26 + 1) / 2) / 4;
    dlg.fy = Math.round(r.height) / 8;
    dlg.cx = Number(spec.cx); dlg.cy = Number(spec.cy);
    client.style.width = Math.round(dlg.cx * dlg.fx) + 'px';
    client.style.height = Math.round(dlg.cy * dlg.fy) + 'px';
    const rect = el.getBoundingClientRect();
    let left = Math.round(Number(spec.x) * dlg.fx), top = Math.round(Number(spec.y) * dlg.fy);
    if (has(opts, 'CENTER')) { left = Math.max(0, (W.innerWidth - rect.width) / 2); top = Math.max(0, (W.innerHeight - rect.height) / 2); }
    if (host) { left = Number(spec.px || 0); top = Number(spec.py || 0); }
    el.style.left = Math.round(left) + 'px'; el.style.top = Math.round(top) + 'px';
    ood.dialogs.set(key, dlg);
    for (const c of ctrls || []) addControl(dlg, c);
    if (!host) wireDialog(dlg);
    if (!host && has(opts, 'THICKFRAME')) {                  // a sizing border: the client area can be dragged larger or smaller
      sizeGrip(dlg); client.style.minWidth = '60px'; client.style.minHeight = '30px';
    }
    if (!host && W.ResizeObserver) {
      let first = true, timer = null;
      new W.ResizeObserver(() => {
        if (first) { first = false; return; }
        if (!ood.dialogs.has(key)) return;
        if (dlg.subs.has('0.RESIZING') && (ood.btn || Date.now() - (ood.btnUpAt || 0) < 400) && !(el.offsetWidth === dlg.sizingW && el.offsetHeight === dlg.sizingH))   // (the last size of a drag is seen just after the button goes up; a size the program itself gave is not asked again)
            // the user drags the corner: the program may change the rectangle
          { dlg.sizingWant = null; fire(key, 'WM', 0, 'RESIZING', [el.offsetLeft, el.offsetTop, el.offsetLeft + el.offsetWidth, el.offsetTop + el.offsetHeight].join(' ') + SEP + 'BOTTOMRIGHT'); }
        if (dlg.ra) raLayout(dlg);                             // ResizingAdmin: the controls follow the dialog
        if (dlg.subs.has('0.RESIZE')) fire(key, 'WM', 0, 'RESIZE', client.clientWidth + SEP + client.clientHeight);
        if (dlg.subs.has('0.POSCHANGED')) fire(key, 'WM', 0, 'POSCHANGED', '');
        clearTimeout(timer);
        timer = setTimeout(() => {
          if (!ood.dialogs.has(key)) return;
          if (dlg.subs.has('0.SIZEMOVEENDED')) fire(key, 'WM', 0, 'SIZEMOVEENDED', '');
          if (dlg.ra && dlg.ra.ended) fire(key, 'WM', 0, 'RASIZEENDED', '');
        }, 250);
      }).observe(client);
    }
    return dlg.fx + ' ' + dlg.fy + ' ' + Math.round(rect.width) + ' ' + Math.round(rect.height);
  };

  /* ---- ResizingAdmin (oodResizableDialog.cpp) ----
     Each edge of each control is pinned to an edge of the dialog or of another control:
       [pinType, pinToEdge, pinToID]   pinType S stationary, P proportional, ML my left, MT my top
     ra = { def: [left, top, right, bottom], ctrls: [[id, left, top, right, bottom], ...], min, max, ended }
     The controls named by the program come first, in its order; then the others as created. */
  function raRect(el) { return { left: el.offsetLeft, top: el.offsetTop, right: el.offsetLeft + el.offsetWidth, bottom: el.offsetTop + el.offsetHeight }; }
  function raInit(dlg, spec) {
    const ra = JSON.parse(spec), cl = dlg.client;
    ra.orig = { left: 0, top: 0, right: cl.clientWidth, bottom: cl.clientHeight };
    ra.items = [];
    const seen = new Set();
    const add = (id, edges) => { const c = dlg.ctrls.get(id); if (!c || seen.has(id)) return; seen.add(id);
      ra.items.push({ id, c, edges, orig: raRect(c.el), cur: raRect(c.el) }); };
    for (const row of ra.ctrls) add(row[0], row.slice(1));
    for (const [id, c] of dlg.ctrls) if (!c.parentCtl) add(id, ra.def);
    dlg.ra = ra;
    sizeGrip(dlg);
    raLimits(dlg, ra.min, ra.max);
    return '1';
  }
  /* The sizing corner of a dialog with a sizing border (v0.43.0).  The page's own, on pointer events:
     the browser's own corner (CSS resize) does not answer a touch, is missing on phones' browsers,
     and did not answer the mouse in WebKit's test build.  It sets the client area's width and
     height, as the browser's corner did, so min and max sizes and the resize notices work as before. */
  function sizeGrip(dlg) {
    if (dlg.grip) return;
    const cl = dlg.client, g = dlg.grip = D.createElement('div'); g.className = 'ood-grip';
    let s = null;
    g.addEventListener('pointerdown', (e) => {
      if (e.button !== 0) return;
      const cs = W.getComputedStyle(cl); s = { x: e.clientX, y: e.clientY, w: parseFloat(cs.width), h: parseFloat(cs.height) };
      try { g.setPointerCapture(e.pointerId); } catch (x) { /* (a pointer that is already gone) */ }
    });
    g.addEventListener('pointermove', (e) => {
      if (!s) return;
      const k = shrink(cl);                                    // (a dialog scaled into a phone's window: the corner stays under the pointer)
      cl.style.width = Math.max(0, s.w + (e.clientX - s.x) / k) + 'px'; cl.style.height = Math.max(0, s.h + (e.clientY - s.y) / k) + 'px';
    });
    const end = (e) => { if (!s) return; s = null; try { g.releasePointerCapture(e.pointerId); } catch (x) { /* (released already) */ } };
    g.addEventListener('pointerup', end); g.addEventListener('pointercancel', end);
    cl.appendChild(g);
  }
  function raLimits(dlg, min, max) {                           // "initial": the size the dialog has now; null: none
    const ra = dlg.ra, cl = dlg.client; ra.min = min; ra.max = max;
    const m = min === 'initial' ? [ra.orig.right, ra.orig.bottom] : min;
    cl.style.minWidth = m ? m[0] + 'px' : '60px'; cl.style.minHeight = m ? m[1] + 'px' : '30px';
    cl.style.maxWidth = max ? max[0] + 'px' : ''; cl.style.maxHeight = max ? max[1] + 'px' : '';
  }
  function raLayout(dlg) {
    const ra = dlg.ra, cl = dlg.client;
    const cur = { left: 0, top: 0, right: cl.clientWidth, bottom: cl.clientHeight };
    const rects = (id) => { if (id) { const it = ra.items.find((x) => x.id === id); if (it) return [it.orig, it.cur]; } return [ra.orig, cur]; };
    const coord = (edge, r) => ({ LEFT: r.left, TOP: r.top, RIGHT: r.right, BOTTOM: r.bottom, XCENTER: (r.left + r.right) / 2, YCENTER: (r.top + r.bottom) / 2 }[edge]);
    const span = (side, r) => (side === 'left' || side === 'right' ? r.right - r.left : r.bottom - r.top);
    const edge = (it, side, e) => {
      const [pi, pc] = rects(e[2]);
      if (e[0] === 'S') return it.orig[side] - coord(e[1], pi) + coord(e[1], pc);
      if (e[0] === 'ML') return it.cur.left + (it.orig.right - it.orig.left);
      if (e[0] === 'MT') return it.cur.top + (it.orig.bottom - it.orig.top);
      const was = span(side, pi) || 1;                         // proportional: the same edge of the window pinned to
      return pc[side] + (it.orig[side] - pi[side]) * (span(side, pc) / was);
    };
    for (const it of ra.items) {
      it.cur = { left: 0, top: 0, right: 0, bottom: 0 };
      it.cur.left = Math.trunc(edge(it, 'left', it.edges[0])); it.cur.top = Math.trunc(edge(it, 'top', it.edges[1]));
      it.cur.right = Math.trunc(edge(it, 'right', it.edges[2])); it.cur.bottom = Math.trunc(edge(it, 'bottom', it.edges[3]));
      const s = it.c.el.style;
      s.left = it.cur.left + 'px'; s.top = it.cur.top + 'px';
      s.width = Math.max(0, it.cur.right - it.cur.left) + 'px'; s.height = Math.max(0, it.cur.bottom - it.cur.top) + 'px';
    }
    raPages(dlg);
  }
  /* pagedTab: op(key, tabId, 'ra.page', childKey) names an embedded dialog as a page of that tab
     control.  After each layout every page takes the tab's display area (handleChildDialogs of
     oodResizableDialog.cpp); a page that has its own ResizingAdmin definition is laid out too. */
  function raPages(dlg) {
    for (const c of dlg.ctrls.values()) {
      if (!c.raPages || !c.page) continue;
      const o = dlg.client.getBoundingClientRect(), r = c.page.getBoundingClientRect();
      const l = Math.round(r.left - o.left + 2), t = Math.round(r.top - o.top + 2), w = Math.round(r.width - 4), h = Math.round(r.height - 4);
      for (const k of c.raPages) {
        const page = ood.dialogs.get(k); if (!page) continue;
        page.el.style.left = l + 'px'; page.el.style.top = t + 'px';
        page.client.style.width = Math.max(0, w) + 'px'; page.client.style.height = Math.max(0, h) + 'px';
        if (page.ra) raLayout(page);
      }
    }
  }

  /* ---- The dialog's HELP, ACTIVATE and RESIZING (v0.35.0) ----
     ACTIVATE: one top-level dialog is the active one.  A click in another dialog, or the
     focus going to it, makes that one active: the old one is sent ACTIVATE (INACTIVE SEP key
     of the other SEP id of its focused control), then the new one (CLICKACTIVE or ACTIVE,
     SEP key of the old one or 0, SEP focused id).  When the active dialog is destroyed the
     dialog in front becomes active.
     HELP: F1 in a dialog that asked for it (sub 0.HELP): HELP (id of the focused control,
     0 for none, SEP x SEP y of the pointer in the page).  Without the sub, F1 is the Help
     button (command 9), as before.
     RESIZING: while the user drags the sizing corner, RESIZING (l t r b of the whole dialog
     in the page, SEP BOTTOMRIGHT) before RESIZE.  The program may answer op sizing(l t r b):
     the dialog takes that rectangle. */
  ood.activeKey = 0; ood.mx = 0; ood.my = 0; ood.btn = 0;
  D.addEventListener('pointermove', (e) => { ood.mx = Math.round(e.clientX); ood.my = Math.round(e.clientY); ood.btn = e.buttons; }, true);
  D.addEventListener('pointerdown', (e) => { ood.btn = e.buttons || 1; }, true);
  D.addEventListener('pointerup', (e) => { ood.btn = e.buttons; ood.btnUpAt = Date.now();
    setTimeout(() => {                                        // the browser's sizing corner sets its own size again on every pointer event: the rectangle the program gave last holds when the drag ends
      for (const d2 of ood.dialogs.values()) if (d2.sizingWant && (d2.el.offsetWidth !== d2.sizingW || d2.el.offsetHeight !== d2.sizingH)) ood.op(d2.key, 0, 'sizing', d2.sizingWant);
      for (const d2 of ood.dialogs.values()) d2.sizingWant = null;
    }, 60);
  }, true);
  const focusIdOf = (dlg) => { const f = dlg.all.find((x) => x.id > 0 && x.el && x.el.contains(D.activeElement)); return f ? f.id : 0; };
  function activate(dlg, how) {
    if (dlg.el.parentNode !== D.body || ood.activeKey === dlg.key || !ood.dialogs.has(dlg.key)) return;
    const prev = ood.dialogs.get(ood.activeKey), prevKey = prev ? prev.key : 0;
    ood.activeKey = dlg.key;
    if (prev && prev.subs.has('0.ACTIVATE')) fire(prev.key, 'WM', 0, 'ACTIVATE', 'INACTIVE' + SEP + dlg.key + SEP + focusIdOf(prev));
    if (dlg.subs.has('0.ACTIVATE')) fire(dlg.key, 'WM', 0, 'ACTIVATE', how + SEP + prevKey + SEP + focusIdOf(dlg));
  }
  function wireDialog(dlg) {
    const el = dlg.el;
    let drag = null;
    el.addEventListener('pointerdown', () => activate(dlg, 'CLICKACTIVE'), true);
    el.addEventListener('focusin', () => activate(dlg, 'ACTIVE'));
    dlg.titleEl.addEventListener('pointerdown', (e) => {
      if (e.target.closest('.ood-x')) return;
      drag = { x: e.clientX - el.offsetLeft, y: e.clientY - el.offsetTop };
      dlg.titleEl.setPointerCapture(e.pointerId);
    });
    dlg.titleEl.addEventListener('pointermove', (e) => {
      if (!drag) return;
      el.style.left = (e.clientX - drag.x) + 'px'; el.style.top = Math.max(0, e.clientY - drag.y) + 'px';
      if (dlg.subs.has('0.MOVE')) fire(dlg.key, 'WM', 0, 'MOVE', el.offsetLeft + SEP + el.offsetTop);
      if (dlg.subs.has('0.POSCHANGED')) fire(dlg.key, 'WM', 0, 'POSCHANGED', '');
    });
    dlg.titleEl.addEventListener('pointerup', () => { if (drag && dlg.subs.has('0.SIZEMOVEENDED')) fire(dlg.key, 'WM', 0, 'SIZEMOVEENDED', ''); drag = null; });
    el.addEventListener('pointerdown', () => { if (el.style.zIndex != ood.z && !dlg.modal) el.style.zIndex = ++ood.z; }, true);
    el.addEventListener('contextmenu', (e) => {
      if (!dlg.subs.has('0.CTX')) return;
      e.preventDefault();
      const c = dlg.all.find((x) => x.el.contains(e.target));
      fire(dlg.key, 'CTX', c && c.id > 0 ? c.id : 0, Math.round(e.clientX), Math.round(e.clientY));
    });
    el.addEventListener('keydown', (e) => {
      if (dlg.subs.has('0.KEY')) { const fc = dlg.all.find((x) => x.id > 0 && x.el.contains(D.activeElement));   // extra: the control that has the focus
        fire(dlg.key, 'KEY', e.keyCode, (e.shiftKey ? 'S' : '') + (e.ctrlKey ? 'C' : '') + (e.altKey ? 'A' : ''), fc ? fc.id : 0); }
    }, true);
    el.addEventListener('keydown', (e) => {
      if (e.key === 'Escape') { e.preventDefault(); if (!dlg.noClose) fire(dlg.key, 'CMD', 2, 0); return; }
      if (e.key === 'F1') { e.preventDefault();
        if (dlg.subs.has('0.HELP')) fire(dlg.key, 'WM', 0, 'HELP', focusIdOf(dlg) + SEP + ood.mx + SEP + ood.my); else fire(dlg.key, 'CMD', 9, 0);
        return; }
      if (e.key === 'Enter') {
        const t = e.target;
        if (t.tagName === 'TEXTAREA' && !t.dataset.noreturn) return;
        if (t.tagName === 'BUTTON') return;                 // the button's own click
        e.preventDefault();
        const def = dlg.ctrls.get(dlg.defId);
        if (def && def.kind === 'BUTTON') { if (!def.main.disabled) def.main.click(); }
        else fire(dlg.key, 'CMD', 1, 0);
      }
    });
  }

  /* A dialog must be within reach: the page has no desktop to move a window on.  One larger
     than the window is scaled down to it and centred.  One that fits, but whose place puts
     part of it outside the window (a resource script's x and y are for a large screen), is
     moved in, by as little as is needed.  Done when a dialog is first shown and when the
     window changes size (a phone is turned). */
  /* shrink(el): the factor by which the element is drawn smaller than its own pixels, because
     fit() scaled its top-level dialog into a small window: 1 when not scaled.  A rectangle
     measured on the screen is divided by it to give the dialog's own pixels. */
  function shrink(el) { const w = el.offsetWidth; if (!w) return 1; const k = el.getBoundingClientRect().width / w; return k > 0 ? k : 1; }
  function fit(dlg) {
    const el = dlg.el, w = el.offsetWidth, h = el.offsetHeight;
    const k = Math.min(1, (W.innerWidth - 8) / w, (W.innerHeight - 8) / h);
    if (k < 1) {
      el.style.transformOrigin = '0 0'; el.style.transform = 'scale(' + k + ')';
      el.style.left = Math.max(0, Math.round((W.innerWidth - w * k) / 2)) + 'px';
      el.style.top = Math.max(0, Math.round((W.innerHeight - h * k) / 2)) + 'px';
      return;
    }
    if (el.style.transform) el.style.transform = '';
    const left = el.offsetLeft, top = el.offsetTop;
    const inLeft = Math.max(0, Math.min(left, W.innerWidth - w - 4)), inTop = Math.max(0, Math.min(top, W.innerHeight - h - 4));
    if (inLeft !== left) el.style.left = inLeft + 'px';
    if (inTop !== top) el.style.top = inTop + 'px';
  }
  W.addEventListener('resize', () => { for (const d of ood.dialogs.values()) if (d.shown && !d.child && d.el.style.visibility !== 'hidden') fit(d); });
  ood.show = function (key, how) {
    const dlg = ood.dialogs.get(Number(key)); if (!dlg) return '0';
    how = String(how || '').toUpperCase();
    const hide = has(how, 'HIDE');
    if (!hide && !dlg.shown && !dlg.child) fit(dlg);
    dlg.el.style.visibility = hide ? 'hidden' : 'visible';
    if (dlg.back) dlg.back.hidden = hide;
    if (!hide && !dlg.shown) {
      dlg.shown = true;
      const first = dlg.all.find((c) => c.main && c.main.tabIndex >= 0 && !c.main.disabled && c.focusable);
      if (first) first.main.focus(); else dlg.el.focus();
    }
    return '1';
  };

  ood.destroy = function (key) {
    const dlg = ood.dialogs.get(Number(key)); if (!dlg) return '0';
    if (tipBox.dlg === dlg) tipHide(true);
    dlg.el.remove(); if (dlg.back) dlg.back.remove();
    ood.dialogs.delete(Number(key));
    if (ood.activeKey === dlg.key) ood.activeKey = 0;
    if (dlg.prevFocus && dlg.prevFocus.isConnected) dlg.prevFocus.focus();   // as Windows activates the owner again
    if (!ood.activeKey) { const t = ood.dialogs.get(Number(ood.topDialog())); if (t) activate(t, 'ACTIVE'); }
    return '1';
  };

  ood.sub = function (key, id, code) {
    const dlg = ood.dialogs.get(Number(key)); if (dlg) dlg.subs.add(id + '.' + code);
    return '1';
  };
  function cmd(dlg, c, code, always) {
    if (always || dlg.subs.has(c.id + '.' + code) || dlg.subs.has(c.id + '.*') || dlg.subs.has('*.' + code) || dlg.subs.has('*.*'))
      fire(dlg.key, 'CMD', c.id, code);
  }

  /* ---- controls --------------------------------------------------------- */
  function place(dlg, el, c) {
    el.classList.add('ood-c');
    el.style.left = Math.round(c.x * dlg.fx) + 'px'; el.style.top = Math.round(c.y * dlg.fy) + 'px';
    el.style.width = Math.round(c.cx * dlg.fx) + 'px'; el.style.height = Math.round(c.cy * dlg.fy) + 'px';
  }

  /* Where Windows puts a tool bar or a rebar (v0.42.0): at the top of the dialog; at the bottom with
     CCS_BOTTOM; in its own rectangle with CCS_NOPARENTALIGN or CCS_NORESIZE. */
  function barDock(o) {
    if (has(o, 'CCS_NOPARENTALIGN') || has(o, 'CCS_NORESIZE')) return false;
    return has(o, 'CCS_BOTTOM') ? 'bottom' : 'top';
  }
  function addControl(dlg, spec) {
    const o = String(spec.opts || '').toUpperCase();
    const c = { id: Number(spec.id), kind: spec.kind, opts: o, x: +spec.x, y: +spec.y, cx: +spec.cx, cy: +spec.cy, focusable: true };
    const text = spec.text == null ? '' : String(spec.text);
    if (has(o, 'GROUP')) dlg.group++;
    let el, main;
    switch (spec.kind) {
      case 'BUTTON':
        el = main = D.createElement('button'); main.type = 'button'; label(main, text);
        if (has(o, 'DEFAULT')) { main.classList.add('ood-def'); dlg.defId = c.id; }
        main.addEventListener('click', () => cmd(dlg, c, 0, true));
        main.addEventListener('dblclick', () => cmd(dlg, c, 5));
        main.addEventListener('focus', () => { paintButton(c); cmd(dlg, c, 6); });
        main.addEventListener('blur', () => { c.down = false; paintButton(c); cmd(dlg, c, 7); });
        main.addEventListener('pointerdown', () => { c.down = true; paintButton(c); });
        main.addEventListener('pointerup', () => { c.down = false; paintButton(c); });
        main.addEventListener('pointerleave', () => { if (c.down) { c.down = false; paintButton(c); } });
        main.addEventListener('pointerenter', () => note(dlg, c, 'HOTITEM', '1'));    // BCN_HOTITEMCHANGE: entering
        main.addEventListener('pointerleave', () => note(dlg, c, 'HOTITEM', '0'));    // and leaving
        break;
      case 'CHECK': case 'RADIO': {
        el = D.createElement('label'); el.className = 'ood-check';
        el.addEventListener('pointerenter', () => note(dlg, c, 'HOTITEM', '1'));      // BCN_HOTITEMCHANGE
        el.addEventListener('pointerleave', () => note(dlg, c, 'HOTITEM', '0'));
        main = D.createElement('input'); main.type = spec.kind === 'RADIO' ? 'radio' : 'checkbox';
        if (spec.kind === 'RADIO') main.name = 'oodg' + dlg.key + '_' + dlg.group;
        c.tri = has(o, '3STATE');
        const sp = D.createElement('span'); label(sp, text); c.textEl = sp;
        if (has(o, 'LTEXT')) el.append(sp, main); else el.append(main, sp);
        main.addEventListener('click', () => {
          if (c.tri) {                                      // unchecked -> checked -> indeterminate
            c.state = ((c.state || 0) + 1) % 3;
            main.checked = c.state === 1; main.indeterminate = c.state === 2;
          }
          cmd(dlg, c, 0, true);
        });
        break; }
      case 'GROUP': {
        el = main = D.createElement('fieldset'); const lg = D.createElement('legend'); label(lg, text);
        if (text !== '') el.appendChild(lg); c.textEl = lg; c.focusable = false;
        break; }
      case 'STATIC':
        el = main = D.createElement('div'); el.className = 'ood-static'; label(el, text); c.focusable = false;
        if (c.cy <= 12) el.classList.add('ood-oneline');
        if (has(o, 'CENTER')) el.style.textAlign = 'center'; else if (has(o, 'RIGHT')) el.style.textAlign = 'right';
        if (has(o, 'BORDER')) el.style.border = '1px solid #7a7a7a';
        if (has(o, 'NOTIFY')) { el.addEventListener('click', () => cmd(dlg, c, 0, true)); el.addEventListener('dblclick', () => cmd(dlg, c, 1, true)); }
        break;
      case 'IMAGE':                                         // createStaticImage: a bitmap or icon
        el = main = D.createElement('div'); el.className = 'ood-image'; c.focusable = false;
        c.img = D.createElement('img'); c.img.alt = ''; c.img.hidden = true; el.appendChild(c.img);
        if (has(o, 'CENTERIMAGE')) el.classList.add('ood-imgcenter');
        if (has(o, 'SUNKEN') || has(o, 'BORDER')) el.style.border = '1px solid #a0a0a0';
        break;
      case 'FRAME': {                                       // createBlackRect, createGrayFrame ...
        el = main = D.createElement('div'); el.className = 'ood-frame'; c.focusable = false;
        const col = has(o, 'WHITE') ? '#fff' : has(o, 'GRAY') ? '#a0a0a0' : has(o, 'ETCHED') ? '#d5d5d5' : '#000';
        if (has(o, 'RECT')) el.style.background = col; else el.style.border = '1px solid ' + col;
        break; }
      case 'EDIT':
        if (has(o, 'MULTILINE')) {
          el = main = D.createElement('textarea'); main.wrap = has(o, 'HSCROLL') || has(o, 'AUTOSCROLLH') ? 'off' : 'soft';
          if (has(o, 'NOWANTRETURN')) main.dataset.noreturn = '1';
        } else {
          el = main = D.createElement('input'); main.type = has(o, 'PASSWORD') ? 'password' : 'text';
          if (has(o, 'NUMBER')) main.inputMode = 'numeric';
        }
        el.className = 'ood-edit'; main.value = text; main.spellcheck = false; main.autocomplete = 'off';
        if (has(o, 'READONLY')) main.readOnly = true;
        if (has(o, 'CENTER')) main.style.textAlign = 'center'; else if (has(o, 'RIGHT')) main.style.textAlign = 'right';
        if (has(o, 'NOBORDER')) main.style.border = '0';
        main.addEventListener('beforeinput', (e) => {      // EM_UNDO's one level: the text before this run of typing
          const run = e.inputType === 'insertText' || e.inputType === 'deleteContentBackward';
          if (!run || !c.typing) c.undo = main.value;
          c.typing = run;
        });
        main.addEventListener('input', () => {
          if (has(o, 'NUMBER')) main.value = main.value.replace(/\D/g, '');
          if (has(o, 'UPPER')) main.value = main.value.toUpperCase();
          if (has(o, 'LOWER')) main.value = main.value.toLowerCase();
          c.modified = true; cmd(dlg, c, 0x400); cmd(dlg, c, 0x300);
        });
        main.addEventListener('focus', () => cmd(dlg, c, 0x100));
        main.addEventListener('blur', () => { c.typing = false; cmd(dlg, c, 0x200); });
        break;
      case 'LIST':
        el = main = D.createElement('select'); main.size = 2; main.multiple = has(o, 'MULTI') || has(o, 'EXTSEL');
        if (has(o, 'MULTI') && !has(o, 'EXTSEL')) { c.main = main; listToggles(dlg, c); }
        c.sort = has(o, 'SORT');
        main.addEventListener('change', () => cmd(dlg, c, 1));
        main.addEventListener('dblclick', () => cmd(dlg, c, 2));
        main.addEventListener('focus', () => cmd(dlg, c, 4));
        main.addEventListener('blur', () => cmd(dlg, c, 5));
        if (has(o, 'KEYINPUT')) main.addEventListener('keydown', (e) =>    // WM_VKEYTOITEM: the key and the caret's index
          note(dlg, c, 'VKEYTOITEM', e.keyCode + SEP + Math.max(0, main.selectedIndex)));
        break;
      case 'COMBO':                                         // LIST -> drop-down list; else editable
        c.sort = has(o, 'SORT');
        if (has(o, 'LIST') && !has(o, 'SIMPLE')) {
          el = main = D.createElement('select'); c.droplist = true;
          main.addEventListener('change', () => { cmd(dlg, c, 9); cmd(dlg, c, 1); });
        } else {
          el = D.createElement('div'); main = D.createElement('input'); main.className = 'ood-edit';
          main.style.cssText = 'width:100%;height:100%'; main.autocomplete = 'off';
          const dl = D.createElement('datalist'); dl.id = 'oodl' + dlg.key + '_' + c.id; main.setAttribute('list', dl.id);
          el.append(main, dl); c.items = dl;
          main.addEventListener('input', () => { cmd(dlg, c, 6); cmd(dlg, c, 5); });
          main.addEventListener('change', () => { cmd(dlg, c, 9); cmd(dlg, c, 1); });
        }
        main.addEventListener('focus', () => cmd(dlg, c, 3));
        main.addEventListener('blur', () => cmd(dlg, c, 4));
        break;
      case 'PROGRESS':
        el = main = D.createElement('div'); el.className = 'ood-progress'; c.bar = D.createElement('div'); el.appendChild(c.bar);
        c.min = 0; c.max = 100; c.pos = 0; c.step = 10; c.focusable = false; c.vertical = has(o, 'VERTICAL');
        if (c.vertical) { el.style.position = 'absolute'; c.bar.style.cssText = 'position:absolute;left:0;bottom:0;width:100%;height:0'; }
        break;
      case 'LISTVIEW':
        el = main = D.createElement('div'); el.className = 'ood-lv'; el.tabIndex = 0;
        c.cols = []; c.rows = []; c.uid = 0; c.focusIdx = -1; c.ex = new Set(); c.single = has(o, 'SINGLESEL'); c.editLabels = has(o, 'EDIT');
        c.view = has(o, 'REPORT') ? 'REPORT' : has(o, 'SMALLICON') ? 'SMALLICON' : has(o, 'LIST') ? 'LIST' : 'ICON';
        c.table = D.createElement('table'); c.thead = D.createElement('thead'); c.tbody = D.createElement('tbody');
        c.table.append(c.thead, c.tbody); el.appendChild(c.table); c.el = el; lvWire(dlg, c);
        break;
      case 'TREEVIEW':
        el = main = D.createElement('div'); el.className = 'ood-tv'; el.tabIndex = 0;
        c.nodes = new Map(); c.roots = []; c.nextH = 0; c.selH = 0; c.dropH = 0; c.editLabels = has(o, 'EDIT');
        c.body = D.createElement('div'); el.appendChild(c.body); c.el = el; tvWire(dlg, c);
        break;
      case 'TAB':
        el = main = D.createElement('div'); el.className = 'ood-tab'; c.tabs = []; c.cur = -1;
        c.strip = D.createElement('div'); c.strip.className = 'ood-tabstrip'; c.page = D.createElement('div'); c.page.className = 'ood-tabpage';
        el.append(c.strip, c.page); tabWire(dlg, c);
        c.strip.addEventListener('keydown', (e) => note(dlg, c, 'KEYDOWN', e.keyCode));   // TCN_KEYDOWN
        c.noFocus = has(o, 'FOCUSNEVER');                    // TCS_FOCUSNEVER (v0.45.0): neither a click nor Tab gives it the focus
        if (c.noFocus) c.strip.addEventListener('mousedown', (e) => e.preventDefault());
        break;
      case 'SCROLLBAR': {                                    // a scroll bar of its own
        /* The thumb's place is the program's: it changes only by the op sb.pos.  What the user
           does is sent as ('SB', id, code, position): codes as Windows' SB_ values, 0 line up,
           1 line down, 2 page up, 3 page down, 4 thumb released at position, 5 thumb dragged
           to position, 6 top, 7 bottom, 8 end.  After the event the thumb is put back to the
           program's position; the program moves it with sb.pos if it wants it moved. */
        el = main = D.createElement('input'); main.type = 'range'; main.className = 'ood-sbar'; main.min = 0; main.max = 100; main.value = 0;
        c.pos = 0; let dragging = false, key = '';
        if (has(o, 'VERTICAL')) { main.style.writingMode = 'vertical-lr'; }
        const send = (code, pos) => fire(dlg.key, 'SB', c.id, code, pos);
        main.addEventListener('pointerdown', () => { dragging = true; c.dragging = true; });   // (while the thumb is dragged it follows the pointer, whatever the program sets)
        /* Keys (v0.43.0): answered here, not by the browser's range, whose keys differ between engines
           (on a vertical range Chromium's Arrow Down goes up the scale and Firefox's down it).  As
           Windows' scroll bar: left and up are SB_LINEUP, right and down SB_LINEDOWN, Page Up and
           Page Down the pages, Home SB_TOP, End SB_BOTTOM; then SB_ENDSCROLL.  A key at the end of
           the range sends its code all the same (v0.43.1): the program owns the position, and Wine's
           scroll bar (dlls/win32u/scroll.c, handle_kbd_event) sends without looking at it.  Until
           v0.43.0 such a key sent nothing.  (Wine sends no SB_ENDSCROLL after a key; this page and
           the Qt6 renderer both do, and Windows itself has not been checked.) */
        main.addEventListener('keydown', (e) => {
          const lo = Number(main.min), hi = Number(main.max);
          const k = { ArrowLeft: [0, -1], ArrowUp: [0, -1], ArrowRight: [1, 1], ArrowDown: [1, 1], PageUp: [2, -1], PageDown: [3, 1], Home: [6, -1], End: [7, 1] }[e.key];
          if (!k || e.ctrlKey || e.altKey || e.metaKey) { key = e.key; return; }
          e.preventDefault();
          send(k[0], 0); send(8, 0);
        });
        main.addEventListener('input', () => {
          const v = Number(main.value), lo = Number(main.min), hi = Number(main.max);
          if (dragging) { send(5, v); return; }
          const code = key === 'Home' ? 6 : key === 'End' ? 7 : key === 'PageUp' ? 2 : key === 'PageDown' ? 3 : v < c.pos ? (c.pos - v > 1 && v !== lo ? 2 : 0) : (v - c.pos > 1 && v !== hi ? 3 : 1);
          key = ''; main.value = c.pos; send(code, 0); send(8, 0);
        });
        main.addEventListener('change', () => { if (!dragging) return; dragging = false; c.dragging = false; const v = Number(main.value); main.value = c.pos; send(4, v); send(8, 0); });
        main.addEventListener('pointerup', () => { if (dragging && Number(main.value) === c.pos) { dragging = false; c.dragging = false; } });   // (a click that moved nothing)
        break; }
      case 'TRACKBAR':
        el = D.createElement('div'); el.className = 'ood-trackbox';
        main = D.createElement('input'); main.type = 'range'; main.min = 0; main.max = 100; main.value = 0; main.className = 'ood-track';
        c.page = 20; c.line = 1; c.marks = D.createElement('div'); c.marks.className = 'ood-trackmarks'; el.append(main, c.marks);
        if (has(o, 'VERTICAL')) main.style.writingMode = 'vertical-lr';              // the low end is at the top, as Windows' (v0.45.0; it was at the bottom)
        c.style = { auto: word(o, 'AUTOTICKS'), none: word(o, 'NOTICKS'), sel: word(o, 'ENABLESELRANGE'), vert: has(o, 'VERTICAL'),
                    first: word(o, 'BOTH') || word(o, 'TOP') || word(o, 'LEFT'), second: word(o, 'BOTH') || !(word(o, 'TOP') || word(o, 'LEFT')) };
        c.freq = 1; c.main = main; tbTics(c); tbDraw(c);
        /* Keys move the thumb as Windows' track bar does, not as the browser's range: left and up
           go down by the line size (TB_LINEUP), right and down up by it (TB_LINEDOWN), Page Up down
           by the page size (TB_PAGEUP), Page Down up by it, Home to the low end (TB_TOP), End to
           the high (TB_BOTTOM); letting the key go sends TB_ENDTRACK. */
        main.addEventListener('keydown', (e) => {
          const lo = Number(main.min), hi = Number(main.max), v = Number(main.value);
          const move = { ArrowLeft: ['UP', v - c.line], ArrowUp: ['UP', v - c.line], ArrowRight: ['DOWN', v + c.line], ArrowDown: ['DOWN', v + c.line],
                         PageUp: ['PAGEUP', v - tbPage(c)], PageDown: ['PAGEDOWN', v + tbPage(c)], Home: ['TOP', lo], End: ['BOTTOM', hi] }[e.key];
          if (!move) return;
          e.preventDefault();
          main.value = String(Math.max(lo, Math.min(hi, move[1])));
          c.kbdMoved = true;
          note(dlg, c, 'TRACK', main.value + SEP + move[0]);
        });
        main.addEventListener('keyup', () => { if (c.kbdMoved) { c.kbdMoved = false; note(dlg, c, 'TRACK', main.value + SEP + 'ENDTRACK'); } });
        main.addEventListener('input', () => note(dlg, c, 'TRACK', main.value + SEP + 'DRAG'));
        main.addEventListener('change', () => note(dlg, c, 'TRACK', main.value + SEP + 'ENDTRACK'));
        break;
      case 'MONTHCALENDAR':
        el = main = D.createElement('div'); el.className = 'ood-mc'; el.tabIndex = 0; c.main = main; c.el = el;
        c.mc = { sel: mcDay(new Date()), today: mcDay(new Date()), min: null, max: null, bold: new Map(), firstDay: 0,
                 noToday: has(o, 'NOTODAY'), weekNumbers: has(o, 'WEEKNUMBERS'), dayState: has(o, 'DAYSTATE') };
        c.mc.view = new Date(c.mc.sel.getFullYear(), c.mc.sel.getMonth(), 1);
        mcRender(dlg, c);
        el.addEventListener('pointerup', () => note(dlg, c, 'RELEASED', ''));         // NM_RELEASEDCAPTURE: the button let go
        break;
      case 'DATETIMEPICKER':
        el = main = D.createElement('div'); el.className = 'ood-dtp'; el.tabIndex = 0; c.main = main; c.el = el;
        dtpMake(dlg, c, o);
        break;
      case 'UPDOWN': {
        el = main = D.createElement('div'); el.className = 'ood-ud'; c.focusable = false;
        c.min = 0; c.max = 100; c.pos = 0; c.buddy = 0;
        const up = D.createElement('button'), dn = D.createElement('button');
        up.type = dn.type = 'button'; up.tabIndex = dn.tabIndex = -1; up.textContent = '\u25B4'; dn.textContent = '\u25BE';
        el.append(up, dn);
        if (has(o, 'AUTOBUDDY') && dlg.all.length) c.buddy = dlg.all[dlg.all.length - 1].id;
        c.setInt = has(o, 'BUDDYINT'); c.wrap = has(o, 'WRAP');
        const step = (d) => {
          let np = c.pos + d;
          if (np > c.max) np = c.wrap ? c.min : c.max; if (np < c.min) np = c.wrap ? c.max : c.min;
          note(dlg, c, 'DELTAPOS', c.pos + SEP + (np - c.pos));
          udSet(dlg, c, np);
        };
        /* Acceleration (UDM_SETACCEL): rows [seconds, increment].  A click steps by the first row's
           increment.  While a button is held, after half a second the position steps ten times
           a second by the increment of the last row whose seconds have passed. */
        c.accel = [[0, 1], [2, 5], [5, 20]];
        const inc = (t) => { let v = 1; for (const [sec, n] of c.accel) if (t >= sec) v = n; return v; };
        for (const [b, d] of [[up, 1], [dn, -1]]) {
          let timer = 0, held = false, t0 = 0;
          const stop = () => { clearTimeout(timer); clearInterval(timer); timer = 0; };
          b.addEventListener('click', () => { if (held) { held = false; return; } step(d * inc(0)); });
          b.addEventListener('pointerdown', () => { stop(); held = false; t0 = Date.now();
            timer = setTimeout(() => { timer = setInterval(() => { if (!ood.dialogs.has(dlg.key)) return stop(); held = true; step(d * inc((Date.now() - t0) / 1000)); }, 100); }, 500); });
          b.addEventListener('pointerup', stop); b.addEventListener('pointerleave', stop);
        }
        break; }
      case 'REBAR':                                         // bands along the top of the dialog; each holds another control
        el = main = D.createElement('div'); el.className = 'ood-rb'; c.focusable = false; c.docked = barDock(o);
        c.bands = [];
        { /* v0.42.0: NM_NCHITTEST at most every 50 ms while the pointer moves over the rebar: the band index + 1
             (0 off the bands) and the point in the rebar (client coordinates: what Wine's rebar.c notes native
             comctl32 sends).  NM_RELEASEDCAPTURE when a band's gripper, pressed, is let go. */
          let last = 0;
          el.addEventListener('pointermove', (e) => {
            if (!dlg.subs.has(c.id + '.NCHITTEST') || e.timeStamp - last < 50) return; last = e.timeStamp;
            const r = el.getBoundingClientRect(), b = e.target.closest && e.target.closest('.ood-rbband');
            note(dlg, c, 'NCHITTEST', (b && el.contains(b) ? Number(b.dataset.band) + 1 : 0) + SEP + Math.round(e.clientX - r.left) + ' ' + Math.round(e.clientY - r.top));
          });
          el.addEventListener('pointerdown', (e) => {
            if (e.button !== 0 || !(e.target.closest && e.target.closest('.ood-rbgrip'))) return;
            W.addEventListener('pointerup', () => note(dlg, c, 'RELEASED', ''), { once: true, capture: true });
          });
        }
        break;
      case 'TOOLBAR':                                       // a row of buttons along the top of the dialog
        el = main = D.createElement('div'); el.className = 'ood-tb'; el.setAttribute('role', 'toolbar'); c.focusable = false; c.docked = barDock(o);
        c.btns = [];
        /* v0.42.0: the tool bar's mouse notices, in the order Wine's comctl32 sends them (toolbar.c): on the left
           button's release over a pressed button, NM_RELEASEDCAPTURE, then the button's command, then NM_CLICK;
           NM_CLICK also off the buttons.  The right button: NM_RDBLCLK on its second press, NM_RCLICK on each
           release.  No NM_DBLCLK: the second click of a double click is a click.  The item is the button's
           command id (-1 off the buttons); the point is on the "screen" (the page), as Wine's.  A double click
           off the buttons of a CCS_ADJUSTABLE tool bar opens the Customize Toolbar dialog. */
        {
          const at = (e) => { const b = e.target.closest && e.target.closest('.ood-tbbtn'); return (b && el.contains(b) ? b.dataset.cmd : -1) + SEP + Math.round(e.clientX) + ' ' + Math.round(e.clientY); };
          el.addEventListener('pointerdown', (e) => {
            if (e.button !== 0 || !(e.target.closest && e.target.closest('.ood-tbbtn'))) return;
            W.addEventListener('pointerup', () => note(dlg, c, 'RELEASED', ''), { once: true, capture: true });
          });
          el.addEventListener('click', (e) => note(dlg, c, 'TBCLICK', at(e)));
          el.addEventListener('mousedown', (e) => { if (e.button === 2 && e.detail === 2) note(dlg, c, 'TBRDBLCLK', at(e)); });
          el.addEventListener('mouseup', (e) => { if (e.button === 2) note(dlg, c, 'TBRCLICK', at(e)); });
          el.addEventListener('dblclick', (e) => {
            if (has(c.opts, 'CCS_ADJUSTABLE') && !(e.target.closest && e.target.closest('.ood-tbbtn'))) fire(dlg.key, 'NOTIFY', c.id, 'TBCUSTOMIZE', '');
          });
        }
        el.addEventListener('contextmenu', (e) => e.preventDefault());
        break;
      case 'STATUSBAR':                                     // a bar along the bottom of the dialog, in parts
        el = main = D.createElement('div'); el.className = 'ood-stb'; c.focusable = false; c.docked = true;
        c.parts = [{ edge: -1, text: '', tip: '' }]; c.simple = false; c.simpleText = '';
        stbRender(c);
        {                                                   // NM_CLICK, NM_DBLCLK, NM_RCLICK, NM_RDBLCLK: the part (from 1) and the point
          const at = (e) => {
            const r = el.getBoundingClientRect(), x = Math.round(e.clientX - r.left), y = Math.round(e.clientY - r.top);
            let part = 1;
            if (!c.simple) { const kids = [...el.children]; const k = kids.findIndex((n) => { const q = n.getBoundingClientRect(); return e.clientX >= q.left && e.clientX < q.right; }); part = k < 0 ? 0 : k + 1; }
            return part + SEP + x + ' ' + y;
          };
          el.addEventListener('mousedown', (e) => {
            if (e.button === 0) note(dlg, c, e.detail === 2 ? 'SBDBLCLK' : 'SBCLICK', at(e));
            else if (e.button === 2) note(dlg, c, e.detail === 2 ? 'SBRDBLCLK' : 'SBRCLICK', at(e));
          });
        }
        break;
      default:                                              // a control kind not ported yet
        el = main = D.createElement('div'); el.className = 'ood-todo'; el.textContent = spec.kind + ' ' + c.id; c.focusable = false;
    }
    c.el = el; c.main = main;
    /* The notifications every control has (connectNotifyEvent): sent only when connected. */
    el.addEventListener('click', () => note(dlg, c, 'NM_CLICK', ''));
    el.addEventListener('dblclick', () => note(dlg, c, 'NM_DBLCLK', ''));
    el.addEventListener('contextmenu', () => note(dlg, c, 'NM_RCLICK', ''));
    el.addEventListener('focusin', (e) => { if (!el.contains(e.relatedTarget)) note(dlg, c, 'NM_SETFOCUS', ''); });
    el.addEventListener('focusout', (e) => { if (!el.contains(e.relatedTarget)) note(dlg, c, 'NM_KILLFOCUS', ''); });
    el.addEventListener('keydown', (e) => { if (e.key === 'Enter') note(dlg, c, 'NM_RETURN', ''); });
    place(dlg, el, c);
    if (c.docked === 'top') { el.style.left = '0'; el.style.right = '0'; el.style.top = '0'; el.style.width = ''; el.style.height = ''; el.style.minHeight = '24px'; }   // Windows puts a tool bar at the top
    else if (c.docked === 'bottom') { el.style.left = '0'; el.style.right = '0'; el.style.bottom = '0'; el.style.top = ''; el.style.width = ''; el.style.height = ''; el.style.minHeight = '24px'; }   // CCS_BOTTOM
    else if (c.docked) { el.style.left = '0'; el.style.right = '0'; el.style.bottom = '0'; el.style.top = ''; el.style.width = ''; if (!c.h) el.style.height = '22px'; }   // Windows puts a status bar at the bottom, whatever rectangle is given
    if (c.kind === 'COMBO' && c.droplist) el.style.height = Math.round(12 * dlg.fy) + 'px';   // cy is the dropped height
    if (c.kind === 'COMBO' && !c.droplist) el.style.height = Math.round(12 * dlg.fy) + 'px';
    if (c.kind === 'UPDOWN' && c.buddy && (has(o, 'RIGHT') || has(o, 'LEFT'))) {   // sits inside its buddy's edge
      const b = dlg.ctrls.get(c.buddy);
      if (b) {
        const w = Math.round(9 * dlg.fx), bl = parseInt(b.el.style.left), bw = parseInt(b.el.style.width);
        el.style.left = (has(o, 'RIGHT') ? bl + bw - w - 1 : bl + 1) + 'px'; el.style.top = (parseInt(b.el.style.top) + 1) + 'px';
        el.style.width = w + 'px'; el.style.height = (parseInt(b.el.style.height) - 2) + 'px';
      }
    }
    if (has(o, 'HIDDEN')) el.hidden = true;
    if (has(o, 'DISABLED')) main.disabled = true;
    if (has(o, 'NOTAB')) main.tabIndex = -1;
    dlg.client.appendChild(el);
    dlg.all.push(c);
    if (c.id > 0 && !dlg.ctrls.has(c.id)) dlg.ctrls.set(c.id, c);
    return c;
  }
  ood.addControl = function (key, spec) {
    const dlg = ood.dialogs.get(Number(key)); if (!dlg) return '0';
    addControl(dlg, spec); return '1';
  };

  /* ---- list-view, tree-view, tab ----------------------------------------- */
  const SEP = '\x1f';
  /* KEYDOWNEX: the key and what upstream's getKeyEventRexxArgs reads with GetAsyncKeyState:
     "vKey SEP shift control alt SEP info", info as "numOn capsOff lShift scrollOff". */
  const sides = { Shift: 'l', Control: 'l', Alt: 'l' };
  W.addEventListener('keydown', (e) => { if (sides[e.key]) sides[e.key] = e.location === 2 ? 'r' : 'l'; }, true);
  function keyEx(e) {
    const st = (k) => (e.getModifierState && e.getModifierState(k)) ? 'On' : 'Off';
    let info = 'num' + st('NumLock') + ' caps' + st('CapsLock');
    if (e.shiftKey) info += ' ' + sides.Shift + 'Shift';
    if (e.ctrlKey) info += ' ' + sides.Control + 'Control';
    if (e.altKey) info += ' ' + sides.Alt + 'Alt';
    info += ' scroll' + st('ScrollLock');
    return e.keyCode + SEP + (e.shiftKey ? 1 : 0) + ' ' + (e.ctrlKey ? 1 : 0) + ' ' + (e.altKey ? 1 : 0) + SEP + info;
  }
  function tbPage(c) { return c.pageSet ? c.page : Math.max(1, Math.round((Number(c.main.max) - Number(c.main.min)) / 5)); }
  function note(dlg, c, ev, extra) {                           // a WM_NOTIFY to Rexx, if connected
    if (dlg.subs.has(c.id + '.' + ev)) fire(dlg.key, 'NOTIFY', c.id, ev, extra);
  }
  /* ---- Custom draw ----
     op(key, id, 'cd.on') : the program wants to colour the rows of this list-view or tree-view.
     After each time the control is drawn, and after it is scrolled, the page sends
     ('CD', id, 'ROWS', what is in view): for a list-view "first last" (row indexes), for a
     tree-view the items in view as "item:level item:level ...".  The program answers with
     op(key, id, 'cd.paint', JSON): for a list-view rows of [uid, [[column or -1 for the whole
     row, text colour, background, font], ...]]; for a tree-view rows of [item, text colour,
     background, font].  '' leaves a value as it is drawn.  A row keeps its paint until the
     next answer for it.  The page sends no second question for a control before the first is
     answered: the program answers every question, with '[]' if it has nothing to say. */
  function cdApply(el, fg, bg, font) { el.style.color = fg || ''; el.style.background = bg || ''; el.style.font = font || ''; }
  function cdPaintLv(c) {
    c.rows.forEach((row, i) => {
      const tr = c.tbody.children[i]; if (!tr || !row.cd) return;
      for (const [col, fg, bg, font] of row.cd) {
        if (col < 0) [...tr.children].forEach((td) => cdApply(td, fg, bg, font));
        else if (tr.children[col]) cdApply(tr.children[col], fg, bg, font);
      }
    });
  }
  function cdPaintTv(c) {
    c.body.querySelectorAll('.ood-tvrow').forEach((row) => { const nd = c.nodes.get(Number(row.dataset.h)); if (nd && nd.cd) cdApply(row.lastElementChild, nd.cd[0], nd.cd[1], nd.cd[2]); });
  }
  function cdAsk(c) {                                          // one question at a time: the next waits for the answer
    if (!c.cdDlg || c.cdTimer) return;
    if (c.cdBusy) { c.cdAgain = true; return; }
    c.cdTimer = setTimeout(() => {
      c.cdTimer = 0;
      const dlg = c.cdDlg; if (!ood.dialogs.has(dlg.key)) return;
      const box = c.el.getBoundingClientRect(), seen = (e) => { const r = e.getBoundingClientRect(); return r.bottom > box.top && r.top < box.bottom; };
      if (c.kind === 'LISTVIEW') {
        const trs = [...c.tbody.children]; let first = trs.findIndex(seen), last = first;
        if (first < 0) return;
        while (last + 1 < trs.length && seen(trs[last + 1])) last++;
        c.cdBusy = true; fire(dlg.key, 'CD', c.id, 'ROWS', first + ' ' + last);
      } else {
        const rows = [...c.body.querySelectorAll('.ood-tvrow')].filter(seen); if (!rows.length) return;
        const level = (h) => { let n = 0, nd = c.nodes.get(h); while (nd && nd.parent) { n++; nd = c.nodes.get(nd.parent); } return n; };
        c.cdBusy = true; fire(dlg.key, 'CD', c.id, 'ROWS', rows.map((r) => r.dataset.h + ':' + level(Number(r.dataset.h))).join(' '));
      }
    }, 30);
  }
  function cdOp(dlg, c, name, a) {
    if (name === 'on') { if (!c.cdDlg) { c.cdDlg = dlg; c.el.addEventListener('scroll', () => cdAsk(c)); } cdAsk(c); return '1'; }
    if (name === 'paint') {                                    // the answer; an empty one ('[]') says "as drawn"
      const rows = JSON.parse(String(a));
      c.cdBusy = false; if (c.cdAgain) { c.cdAgain = false; cdAsk(c); }
      if (c.kind === 'LISTVIEW') { const by = new Map(c.rows.map((r) => [r.uid, r])); for (const [uid, paint] of rows) { const r = by.get(uid); if (r) r.cd = paint; } cdPaintLv(c); }
      else { for (const [h, fg, bg, font] of rows) { const nd = c.nodes.get(h); if (nd) nd.cd = [fg, bg, font]; } cdPaintTv(c); }
      return '1';
    }
    return '';
  }
  /* Drawing a control again is put off to the end of the current call.  A long list that is
     being filled row by row would be drawn, laid out and painted once for each row.  So a
     control of more than 100 rows is drawn when no change has come for 50 ms, and at the
     latest 300 ms after the first change.  An operation that reads the drawing
     (flushRender) draws first. */
  function later(c, fn) {
    const run = () => { if (!c.dirty) return; c.dirty = false; clearTimeout(c.drawTimer); c.drawTimer = 0; fn(c); c.draws = (c.draws || 0) + 1; };
    if (c.rows && c.rows.length > 100) {
      const now = performance.now();
      if (!c.dirty) { c.dirty = true; c.dirtySince = now; }
      c.drawNow = run;
      clearTimeout(c.drawTimer);
      c.drawTimer = setTimeout(run, now - c.dirtySince > 300 ? 0 : 50);
      return;
    }
    if (c.dirty) return; c.dirty = true;
    c.drawNow = run;
    queueMicrotask(run);
  }
  function flushRender(c) { if (c.dirty && c.drawTimer) { clearTimeout(c.drawTimer); c.drawNow(); } }

  function lvRender(c) {
    const report = c.view === 'REPORT';
    c.thead.textContent = ''; c.tbody.textContent = '';
    c.table.classList.toggle('ood-grid', c.ex.has('GRIDLINES'));
    c.table.dataset.view = c.view;                              // ICON SMALLICON LIST REPORT: the style sheet lays the rows out
    c.tbody.style.height = c.view === 'LIST' ? Math.max(20, c.el.clientHeight - 4) + 'px' : '';   // LIST fills a column, then the next
    const large = c.view === 'ICON', stateList = c.icons && c.icons.STATE;
    if (report) {
      const tr = D.createElement('tr');
      c.cols.forEach((col) => {
        const th = D.createElement('th'); th.textContent = col.text; th.style.width = col.w < 0 ? 'auto' : col.w + 'px';
        th.style.minWidth = th.style.maxWidth = th.style.width; th.style.textAlign = col.fmt; tr.appendChild(th);
      });
      c.thead.appendChild(tr);
    }
    c.rows.forEach((row, i) => {
      const tr = D.createElement('tr');
      if (row.sel) tr.classList.add('ood-sel');
      if (i === c.focusIdx) tr.classList.add('ood-foc');
      const n = report ? Math.max(1, c.cols.length) : 1;
      for (let k = 0; k < n; k++) {
        const td = D.createElement('td');
        if (k === 0 && c.ex.has('CHECKBOXES')) {               // a STATE image list gives the pictures of the check box: 0 not checked, 1 checked
          const pic = stateList ? iconEl(c, row.chk ? 1 : 0, 'STATE') : null;
          if (pic) { pic.classList.add('ood-lvchk'); pic.dataset.state = row.chk ? '2' : '1'; td.appendChild(pic); }
          else { const cb = D.createElement('input'); cb.type = 'checkbox'; cb.checked = !!row.chk; cb.tabIndex = -1; cb.className = 'ood-lvchk'; td.appendChild(cb); }
        }
        else if (k === 0 && stateList && row.simg > 0) {         // a state image index n shows picture n - 1 of the STATE list
          const pic = iconEl(c, row.simg - 1, 'STATE'); if (pic) { pic.dataset.state = String(row.simg); td.appendChild(pic); }
        }
        if (k === 0) {
          const ic = iconEl(c, row.icon, large ? 'NORMAL' : 'SMALL');
          if (ic) { if (large) { ic.style.display = 'block'; ic.style.margin = '0 auto 2px'; } td.appendChild(ic); }
        }
        td.append(row.cells[k] == null ? '' : row.cells[k]);
        if (report && c.cols[k]) td.style.textAlign = c.cols[k].fmt;
        tr.appendChild(td);
      }
      c.tbody.appendChild(tr);
    });
    if (c.cdDlg) { cdPaintLv(c); cdAsk(c); }
  }
  const LV_DATA_OPS = new Set(['lv.insRow', 'lv.setCell', 'lv.cell', 'lv.uid', 'lv.uids', 'lv.row', 'lv.count', 'lv.colCount', 'lv.find', 'lv.itemState', 'lv.state', 'lv.check', 'lv.isChecked', 'lv.order', 'lv.simg']);   // these do not read the drawing
  function lvSel(dlg, c, i, on) {
    const row = c.rows[i]; if (!row || !!row.sel === on) return;
    note(dlg, c, 'CHANGING', String(i));                    // LVN_ITEMCHANGING, before the change
    row.sel = on; later(c, lvRender);
    note(dlg, c, 'SEL', i + SEP + (on ? 'SELECTED' : 'UNSELECTED'));
  }
  function lvFocus(dlg, c, i) {
    if (c.focusIdx === i) return;
    const old = c.focusIdx; c.focusIdx = i; later(c, lvRender);
    if (old >= 0 && old < c.rows.length) note(dlg, c, 'FOC', old + SEP + 'UNFOCUSED');
    if (i >= 0) note(dlg, c, 'FOC', i + SEP + 'FOCUSED');
  }
  function lvPick(dlg, c, i, e) {                              // a click or key chooses row i
    const ctrl = e && (e.ctrlKey || e.metaKey), shift = e && e.shiftKey;
    if (i < 0) { c.rows.forEach((r, k) => lvSel(dlg, c, k, false)); return; }
    if (c.single || (!ctrl && !shift)) {
      c.rows.forEach((r, k) => { if (k !== i) lvSel(dlg, c, k, false); });
      lvSel(dlg, c, i, true); c.anchor = i;
    } else if (ctrl) { lvSel(dlg, c, i, !c.rows[i].sel); c.anchor = i; }
    else {
      const a = c.anchor == null ? i : c.anchor, lo = Math.min(a, i), hi = Math.max(a, i);
      c.rows.forEach((r, k) => lvSel(dlg, c, k, k >= lo && k <= hi));
    }
    lvFocus(dlg, c, i);
  }
  const keysOf = (e) => [e.shiftKey ? 'SHIFT' : '', e.ctrlKey ? 'CONTROL' : '', e.altKey ? 'ALT' : ''].filter(Boolean).join(' ') || 'NONE';
  /* ---- Label editing, for a list-view or tree-view with the EDIT style (LVS_EDITLABELS,
     TVS_EDITLABELS) ----
     F2, a click on the label of the item that was already selected, or the edit message
     (LVM_EDITLABEL, TVM_EDITLABEL) starts it.  The page sends BEGINEDIT (item) and puts an
     input over the label.  The program may answer op editCancel (its BEGINEDIT handler said
     no): the input goes, and no ENDEDIT is sent.  Enter, or the input losing the focus, ends
     it: ENDEDIT (item SEP 1 SEP text).  Escape: ENDEDIT (item SEP 0 SEP '').  The page does not
     change the label: the program sets it when it accepts the text.  item: a list-view's row
     index, a tree-view's item. */
  function labelEdit(dlg, c, item) {
    labelEditEnd(dlg, c, true);
    let host, text;
    if (c.kind === 'LISTVIEW') { const tr = c.tbody.children[item]; if (!tr || !c.rows[item]) return false; host = tr.cells[0]; const v = c.rows[item].cells[0]; text = v == null ? '' : String(v); }
    else { const nd = c.nodes.get(item), row = [...c.body.children].find((r) => Number(r.dataset.h) === item); if (!nd || !row) return false; host = row.lastElementChild; text = nd.text; }
    if (!host) return false;
    host.scrollIntoView({ block: 'nearest' });
    const k = shrink(c.el), o = c.el.getBoundingClientRect(), r = host.getBoundingClientRect();
    const ic = host.querySelector && host.querySelector('.ood-icon'), left = ic ? ic.getBoundingClientRect().right : r.left;
    const input = D.createElement('input'); input.className = 'ood-labeledit'; input.value = text;
    input.style.cssText = 'position:absolute;z-index:5;font:inherit;box-sizing:border-box;padding:0 2px;border:1px solid #000;background:#fff';
    input.style.left = ((left - o.left) / k + c.el.scrollLeft) + 'px'; input.style.top = ((r.top - o.top) / k + c.el.scrollTop) + 'px';
    input.style.width = Math.max(60, (r.right - left) / k) + 'px'; input.style.height = Math.max(18, r.height / k) + 'px';
    if (getComputedStyle(c.el).position === 'static') c.el.style.position = 'relative';
    c.editing = { item, input, done: false };
    input.addEventListener('keydown', (e) => {
      e.stopPropagation();
      if (e.key === 'Enter') { e.preventDefault(); labelEditEnd(dlg, c, true); }
      else if (e.key === 'Escape') { e.preventDefault(); labelEditEnd(dlg, c, false); }
    });
    input.addEventListener('blur', () => labelEditEnd(dlg, c, true));
    for (const ev of ['click', 'dblclick', 'pointerdown']) input.addEventListener(ev, (e) => e.stopPropagation());
    c.el.appendChild(input);
    note(dlg, c, 'BEGINEDIT', String(item));
    if (c.editing && c.editing.input === input) { input.focus(); input.select(); }
    return true;
  }
  function labelEditEnd(dlg, c, ok, silent) {
    const ed = c.editing; if (!ed || ed.done) return;
    ed.done = true; c.editing = null;
    const text = ed.input.value;
    if (ood.dialogs.has(dlg.key) && ed.input.contains(D.activeElement)) c.el.focus({ preventScroll: true });   // (focus first: removing the focused field would send KILLFOCUS)
    ed.input.remove();
    if (!silent) note(dlg, c, 'ENDEDIT', ed.item + SEP + (ok ? '1' : '0') + SEP + (ok ? text : ''));
  }
  /* A drag that starts on an item: once the pointer has moved 4 pixels with a button down
     (as Windows' SM_CXDRAG), BEGINDRAG (left button) or BEGINRDRAG (right button) is sent,
     with the item and the point where the button went down: "item SEP x y", in the control's
     client area. */
  function dragWatch(dlg, c, itemAt) {
    let start = null;
    c.el.addEventListener('pointerdown', (e) => {
      if (c.editing) return;
      const it = itemAt(e); start = it == null ? null : { it, x: e.clientX, y: e.clientY, b: e.button, sent: false };
    });
    c.el.addEventListener('pointermove', (e) => {
      if (!start || start.sent || !e.buttons) return;
      if (Math.abs(e.clientX - start.x) < 4 && Math.abs(e.clientY - start.y) < 4) return;
      start.sent = true;
      const r = c.el.getBoundingClientRect(), k = shrink(c.el);
      note(dlg, c, start.b === 2 ? 'BEGINRDRAG' : 'BEGINDRAG', start.it + SEP + Math.round((start.x - r.left) / k) + ' ' + Math.round((start.y - r.top) / k));
    });
    const stop = () => { start = null; };
    c.el.addEventListener('pointerup', stop); c.el.addEventListener('pointercancel', stop);
  }
  function lvWire(dlg, c) {
    let scrolling = 0, lastX = 0, lastY = 0, editTimer = 0;
    dragWatch(dlg, c, (e) => { const tr = e.target.closest('tbody tr'); return tr ? tr.sectionRowIndex : null; });                   // LVN_BEGINSCROLL when the view starts to move, LVN_ENDSCROLL when it rests
    c.el.addEventListener('scroll', () => {
      const dx = c.el.scrollLeft - lastX, dy = c.el.scrollTop - lastY; lastX = c.el.scrollLeft; lastY = c.el.scrollTop;
      if (!scrolling) note(dlg, c, 'BEGINSCROLL', dx + SEP + dy);
      clearTimeout(scrolling);
      scrolling = setTimeout(() => { scrolling = 0; note(dlg, c, 'ENDSCROLL', dx + SEP + dy); }, 150);
    }, true);
    const hit = (e) => {
      const tr = e.target.closest('tbody tr'), td = e.target.closest('td');
      return tr ? [tr.sectionRowIndex, td ? td.cellIndex : 0] : [-1, -1];
    };
    c.el.addEventListener('click', (e) => {
      const th = e.target.closest('th');
      if (th) { note(dlg, c, 'COLUMNCLICK', th.cellIndex); return; }
      const [i, sub] = hit(e);
      if (e.target.classList.contains('ood-lvchk')) {
        const on = e.target.tagName === 'INPUT' ? e.target.checked : !c.rows[i].chk;   // (a picture of a STATE image list is not an input)
        c.rows[i].chk = on; note(dlg, c, 'CHECK', i + SEP + (on ? 'CHECKED' : 'UNCHECKED'));
        if (e.target.tagName !== 'INPUT') later(c, lvRender); else if (c.cdDlg) cdAsk(c);
        return;   // (Windows draws the item again)
      }
      const was = i >= 0 && c.rows[i] && c.rows[i].sel && c.focusIdx === i;
      lvPick(dlg, c, i, e);
      note(dlg, c, 'CLICK', i + SEP + sub + SEP + keysOf(e));
      clearTimeout(editTimer); editTimer = 0;
      if (c.editLabels && was && sub === 0 && !e.shiftKey && !e.ctrlKey)   // a click on the label of the item that was selected: edit it, unless a double click follows
        editTimer = setTimeout(() => { editTimer = 0; if (ood.dialogs.has(dlg.key)) labelEdit(dlg, c, i); }, 500);
    });
    c.el.addEventListener('dblclick', (e) => {
      clearTimeout(editTimer); editTimer = 0;
      const [i, sub] = hit(e); if (e.target.closest('th')) return;
      note(dlg, c, 'DBLCLK', i + SEP + sub + SEP + keysOf(e));
      if (i >= 0) note(dlg, c, 'ACTIVATE', i);
    });
    c.el.addEventListener('keydown', (e) => {
      const n = c.rows.length; let i = c.focusIdx;
      if (e.key === 'ArrowDown' && n) { e.preventDefault(); lvPick(dlg, c, Math.min(n - 1, i + 1), e); }
      else if (e.key === 'ArrowUp' && n) { e.preventDefault(); lvPick(dlg, c, Math.max(0, i - 1), e); }
      else if (e.key === 'Enter' && i >= 0) { e.stopPropagation(); note(dlg, c, 'ACTIVATE', i); }
      else if (e.key === 'F2' && c.editLabels && i >= 0) { e.preventDefault(); labelEdit(dlg, c, i); }
      note(dlg, c, 'KEYDOWN', e.keyCode);
      note(dlg, c, 'KEYDOWNEX', keyEx(e));
    });
  }
  function lvNext(c, start, flags) {
    const back = has(flags, 'PREV'), n = c.rows.length;
    for (let i = start + (back ? -1 : 1); i >= 0 && i < n; i += back ? -1 : 1) {
      if (has(flags, 'SELECTED') && !c.rows[i].sel) continue;
      if (has(flags, 'FOCUSED') && i !== c.focusIdx) continue;
      return i;
    }
    return -1;
  }

  /* A push button with an image list (Button~setImageList): the pictures are, in order, for
     the button normal, hot (the pointer over it), pushed, disabled, the default button, and
     stylus hot.  A list of one picture serves every state.  c.ilAlign is LEFT RIGHT TOP
     BOTTOM or CENTER, c.ilMargin "l t r b" in pixels around the picture. */
  function btnIcon(c) {
    const b = c.main, list = c.icons && c.icons.NORMAL; if (!b) return;
    if (!c.btnWired) { c.btnWired = true; c.btnHot = false; c.btnDown = false;
      b.addEventListener('pointerenter', () => { c.btnHot = true; btnIcon(c); }); b.addEventListener('pointerleave', () => { c.btnHot = false; c.btnDown = false; btnIcon(c); });
      b.addEventListener('pointerdown', () => { c.btnDown = true; btnIcon(c); }); b.addEventListener('pointerup', () => { c.btnDown = false; btnIcon(c); });
      b.addEventListener('focus', () => btnIcon(c)); b.addEventListener('blur', () => btnIcon(c)); }
    const old = b.querySelector(':scope > .ood-icon'); if (old) old.remove();
    b.classList.remove('ood-imgbtn'); b.style.flexDirection = '';
    if (!list || !list.length) return;
    let i = b.disabled ? 3 : c.btnDown ? 2 : c.btnHot ? 1 : (b.classList.contains('ood-def') || D.activeElement === b) ? 4 : 0;
    if (i >= list.length) i = 0;
    const ic = iconEl(c, i, 'NORMAL'); if (!ic) return;
    ic.dataset.state = String(i); ic.style.flex = 'none';
    const m = String(c.ilMargin || '0 0 0 0').split(' ').map(Number); ic.style.margin = [m[1], m[2], m[3], m[0]].map((v) => (v || 0) + 'px').join(' ');
    const al = c.ilAlign || 'LEFT';
    b.classList.add('ood-imgbtn'); b.style.flexDirection = { LEFT: 'row', RIGHT: 'row-reverse', TOP: 'column', BOTTOM: 'column-reverse', CENTER: 'column' }[al] || 'row';
    b.prepend(ic);
  }
  /* maskUrl(name, url, rgb): the image with every pixel of the colour rgb ("r,g,b") made
     transparent, as ImageList~addMasked asks.  The browser decodes the image, so the result
     comes later: until then the answer has no url, and the elements marked data-mask=key are
     given the new image when it is made.  One result is kept for an image and a colour. */
  const maskedImages = new Map();
  function maskUrl(name, url, rgb) {
    const key = name + '|' + rgb, had = maskedImages.get(key);
    if (had && had.src === url) return { key, url: had.out };
    const entry = { src: url, out: null }; maskedImages.set(key, entry);
    const im = new Image();
    im.onload = () => {
      if (maskedImages.get(key) !== entry) return;
      try {
        const cv = D.createElement('canvas'); cv.width = im.naturalWidth; cv.height = im.naturalHeight;
        const g = cv.getContext('2d'); g.drawImage(im, 0, 0);
        const px = g.getImageData(0, 0, cv.width, cv.height), d = px.data, want = rgb.split(',').map(Number);
        for (let i = 0; i < d.length; i += 4) if (d[i] === want[0] && d[i + 1] === want[1] && d[i + 2] === want[2]) d[i + 3] = 0;
        g.putImageData(px, 0, 0); entry.out = cv.toDataURL('image/png');
      } catch (x) { entry.out = url; }
      for (const e of D.querySelectorAll('[data-mask]')) if (e.dataset.mask === key) { e.style.backgroundImage = 'url("' + entry.out + '")'; delete e.dataset.mask; }
    };
    im.onerror = () => { entry.out = url; };
    im.src = url;
    return { key, url: null };
  }
  /* iconEl(c, index, which): the image at a place of one of the control's image lists, as an
     element; null if there is none.  A list is rows of [image name, x, y, width, height]: the
     image and the part of it to show (an image list is often one bitmap of many pictures). */
  function iconEl(c, index, which) {
    const lists = c.icons; if (!lists || index == null || index < 0) return null;
    const list = lists[which] || (which === 'STATE' ? null : lists.SMALL || lists.NORMAL), cell = list && list[index]; if (!cell) return null;
    let url = ood.images.get(cell[0]); if (!url) return null;
    const e = D.createElement('span'); e.className = 'ood-icon'; e.dataset.icon = String(index);
    if (cell[5]) { const m = maskUrl(cell[0], url, cell[5]); if (m.url) url = m.url; else e.dataset.mask = m.key; }
    e.style.cssText = 'display:inline-block;flex:none;vertical-align:middle;margin-right:4px;background-repeat:no-repeat';
    e.style.width = cell[3] + 'px'; e.style.height = cell[4] + 'px';
    e.style.backgroundImage = 'url("' + url + '")'; e.style.backgroundPosition = (-cell[1]) + 'px ' + (-cell[2]) + 'px';
    return e;
  }
  function tvRender(c) {
    c.body.textContent = '';
    const walk = (list, depth) => list.forEach((h) => {
      const nd = c.nodes.get(h), row = D.createElement('div'); row.className = 'ood-tvrow'; row.dataset.h = h;
      row.style.paddingLeft = c.indent != null ? (depth * c.indent + 3) + 'px' : (depth * 1.3 + 0.2) + 'em';   // TVM_SETINDENT
      if (h === c.selH) row.classList.add('ood-sel');
      if (h === c.dropH) row.classList.add('ood-drop');                // TVM_SELECTITEM TVGN_DROPHILITE
      const tw = D.createElement('span'); tw.className = 'ood-tvtw';
      tw.textContent = nd.kids.length ? (nd.open ? '▾' : '▸') : '';
      const tx = D.createElement('span'); tx.textContent = nd.text; if (nd.bold) tx.style.fontWeight = 'bold';
      const ic = iconEl(c, h === c.selH && nd.simg >= 0 ? nd.simg : nd.img, 'NORMAL');
      const st = nd.state > 0 ? iconEl(c, nd.state, 'STATE') : null;     // a tree-view's state image index n shows picture n of the STATE list
      if (st) st.dataset.state = String(nd.state);
      row.append(tw); if (st) row.append(st); if (ic) row.append(ic); row.append(tx); c.body.appendChild(row);
      if (nd.open) walk(nd.kids, depth + 1);
    });
    walk(c.roots, 0);
    if (c.cdDlg) { cdPaintTv(c); cdAsk(c); }
  }
  function tvSelect(dlg, c, h, action) {
    if (c.selH === h) return;
    const old = c.selH;
    note(dlg, c, 'SELCHANGING', old + SEP + h + SEP + action);   // TVN_SELCHANGING, before the change
    c.selH = h; later(c, tvRender);
    note(dlg, c, 'SELCHANGED', old + SEP + h + SEP + action);
  }
  function tvOpen(dlg, c, h, how) {
    const nd = c.nodes.get(h); if (!nd) return false;
    const open = how === 'TOGGLE' ? !nd.open : how === 'EXPAND';
    if (nd.open === open) return true;
    note(dlg, c, 'EXPANDING', h + SEP + (open ? 'EXPANDED' : 'COLLAPSED'));
    nd.open = open; later(c, tvRender);
    note(dlg, c, 'EXPANDED', h + SEP + (open ? 'EXPANDED' : 'COLLAPSED'));
    return true;
  }
  function tvFirstVisible(c) {                                // the first item whose row is in view
    const top = c.el.getBoundingClientRect().top;
    for (const r of c.body.children) if (r.getBoundingClientRect().bottom > top + 1) return Number(r.dataset.h);
    return c.roots[0] || 0;
  }
  function tvVisible(c) { const out = []; const walk = (l) => l.forEach((h) => { out.push(h); const nd = c.nodes.get(h); if (nd.open) walk(nd.kids); }); walk(c.roots); return out; }
  function tvDrop(c, h, dlg) {                                  // with dlg: TVN_DELETEITEM for the item and each below it, as Windows
    const nd = c.nodes.get(h); if (!nd) return;
    nd.kids.slice().forEach((k) => tvDrop(c, k, dlg));
    if (dlg) note(dlg, c, 'DELETE', String(h));
    c.nodes.delete(h); if (c.selH === h) c.selH = 0;
  }
  function tvWire(dlg, c) {
    let editTimer = 0;
    dragWatch(dlg, c, (e) => { const row = e.target.closest('.ood-tvrow'); return row && !e.target.classList.contains('ood-tvtw') ? Number(row.dataset.h) : null; });
    c.el.addEventListener('click', (e) => {
      const row = e.target.closest('.ood-tvrow'); if (!row) return;
      const h = Number(row.dataset.h), onTwist = e.target.classList.contains('ood-tvtw'), was = h === c.selH;
      if (onTwist) tvOpen(dlg, c, h, 'TOGGLE'); else tvSelect(dlg, c, h, 'MOUSE');
      clearTimeout(editTimer); editTimer = 0;
      if (c.editLabels && was && !onTwist && e.target === row.lastElementChild)   // a click on the label of the selected item
        editTimer = setTimeout(() => { editTimer = 0; if (ood.dialogs.has(dlg.key)) labelEdit(dlg, c, h); }, 500);
    });
    c.el.addEventListener('dblclick', (e) => {
      clearTimeout(editTimer); editTimer = 0;
      const row = e.target.closest('.ood-tvrow'); if (row && !e.target.classList.contains('ood-tvtw')) tvOpen(dlg, c, Number(row.dataset.h), 'TOGGLE');
    });
    c.el.addEventListener('keydown', (e) => {
      note(dlg, c, 'KEYDOWN', e.keyCode);
      note(dlg, c, 'KEYDOWNEX', keyEx(e));
      if (e.key === 'F2' && c.editLabels && c.selH) { e.preventDefault(); labelEdit(dlg, c, c.selH); return; }
      const vis = tvVisible(c), i = vis.indexOf(c.selH), nd = c.nodes.get(c.selH);
      if (e.key === 'ArrowDown' && i < vis.length - 1) { e.preventDefault(); tvSelect(dlg, c, vis[i + 1], 'KEYBOARD'); }
      else if (e.key === 'ArrowUp' && i > 0) { e.preventDefault(); tvSelect(dlg, c, vis[i - 1], 'KEYBOARD'); }
      else if (e.key === 'ArrowRight' && nd) { e.preventDefault(); tvOpen(dlg, c, c.selH, 'EXPAND'); }
      else if (e.key === 'ArrowLeft' && nd) { e.preventDefault(); tvOpen(dlg, c, c.selH, 'COLLAPSE'); }
    });
  }

  const two = (n) => String(n).padStart(2, '0');
  /* ---- Month calendar: one month, Sunday first unless set otherwise ---- */
  const mcDay = (d) => new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const mcIso = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0') + 'T00:00:00';
  const mcFirstShown = (c) => { const f = new Date(c.mc.view); f.setDate(1 - ((f.getDay() - c.mc.firstDay + 7) % 7)); return f; };
  function mcInRange(c, d) { return (!c.mc.min || d >= c.mc.min) && (!c.mc.max || d <= c.mc.max); }
  /* Views (v0.42.0), as Windows' calendar from Vista: the month; the year (its months); the decade
     (its years, with one either side); the century (its decades, with one either side).  The title
     goes up a view, a cell down one; MCN_VIEWCHANGE goes to Rexx at each change. */
  const MC_VIEWS = ['month', 'year', 'decade', 'century'];
  function mcSetView(dlg, c, view) {
    const m = c.mc, old = m.mode || 'month';
    if (view === old || !MC_VIEWS.includes(view)) return;
    m.mode = view; mcRender(dlg, c);
    note(dlg, c, 'VIEWCHANGE', view + SEP + old);
  }
  function mcRenderCells(dlg, c, head, title) {
    const m = c.mc, el = c.el, y = m.view.getFullYear(), mode = m.mode;
    const step = { year: 12, decade: 120, century: 1200 }[mode];
    const nav = (text, by, cls) => { const b = D.createElement('button'); b.type = 'button'; b.className = cls; b.textContent = text; b.tabIndex = -1;
      b.addEventListener('click', (e) => { e.stopPropagation(); m.view = new Date(m.view.getFullYear(), m.view.getMonth() + by * step, 1); mcRender(dlg, c); }); return b; };
    const grid = D.createElement('div'); grid.className = 'ood-mc-cells';
    const cell = (text, other, down) => { const s = D.createElement('span'); s.className = 'ood-mc-cell'; s.textContent = text; if (other) s.classList.add('ood-mc-other');
      s.addEventListener('click', (e) => { e.stopPropagation(); down(); }); grid.appendChild(s); return s; };
    if (mode === 'year') {
      title.textContent = String(y);
      for (let k = 0; k < 12; k++) { const s = cell(new Date(y, k, 1).toLocaleString('en-US', { month: 'short' }), false, () => { m.view = new Date(y, k, 1); mcSetView(dlg, c, 'month'); });
        if (k === m.sel.getMonth() && y === m.sel.getFullYear()) s.classList.add('ood-mc-sel'); }
    } else if (mode === 'decade') {
      const d0 = Math.floor(y / 10) * 10; title.textContent = d0 + '-' + (d0 + 9);
      for (let k = -1; k < 11; k++) { const yy = d0 + k; const s = cell(String(yy), k < 0 || k > 9, () => { m.view = new Date(yy, m.view.getMonth(), 1); mcSetView(dlg, c, 'year'); });
        if (yy === m.sel.getFullYear()) s.classList.add('ood-mc-sel'); }
    } else {
      const c0 = Math.floor(y / 100) * 100; title.textContent = c0 + '-' + (c0 + 99);
      for (let k = -1; k < 11; k++) { const dd = c0 + k * 10; cell(dd + '-' + (dd + 9), k < 0 || k > 9, () => { m.view = new Date(dd + (y % 10), m.view.getMonth(), 1); mcSetView(dlg, c, 'decade'); }); }
    }
    head.append(nav('‹', -1, 'ood-mc-prev'), title, nav('›', 1, 'ood-mc-next'));
    el.append(head, grid);
  }
  function mcRender(dlg, c) {
    const m = c.mc, el = c.el; el.textContent = '';
    const head = D.createElement('div'); head.className = 'ood-mc-head';
    const title = D.createElement('span'); title.className = 'ood-mc-title';
    if ((m.mode || 'month') !== 'century') {
      title.classList.add('ood-mc-up');
      title.addEventListener('click', (e) => { e.stopPropagation(); mcSetView(dlg, c, MC_VIEWS[MC_VIEWS.indexOf(m.mode || 'month') + 1]); });
    }
    if (m.mode && m.mode !== 'month') { mcRenderCells(dlg, c, head, title); return; }
    const nav = (text, by, cls) => { const b = D.createElement('button'); b.type = 'button'; b.className = cls; b.textContent = text; b.tabIndex = -1;
      b.addEventListener('click', (e) => { e.stopPropagation(); mcGo(dlg, c, by * (c.mc.delta || 1)); }); return b; };   // MCM_SETMONTHDELTA's rate
    title.textContent = m.view.toLocaleString('en-US', { month: 'long' }) + ' ' + m.view.getFullYear();
    head.append(nav('‹', -1, 'ood-mc-prev'), title, nav('›', 1, 'ood-mc-next'));
    const grid = D.createElement('div'); grid.className = 'ood-mc-grid';
    for (let k = 0; k < 7; k++) { const w = D.createElement('span'); w.className = 'ood-mc-wd'; w.textContent = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'][(k + m.firstDay) % 7]; grid.appendChild(w); }
    const first = mcFirstShown(c);
    for (let k = 0; k < 42; k++) {
      const d = new Date(first.getFullYear(), first.getMonth(), first.getDate() + k);
      const cell = D.createElement('span'); cell.className = 'ood-mc-day'; cell.textContent = d.getDate(); cell.dataset.date = mcIso(d).slice(0, 10);
      if (d.getMonth() !== m.view.getMonth()) cell.classList.add('ood-mc-other');
      if (+d === +m.sel) cell.classList.add('ood-mc-sel');
      if (+d === +m.today) cell.classList.add('ood-mc-today');
      const bold = m.bold.get(d.getFullYear() + '-' + d.getMonth()); if (bold && (bold >>> (d.getDate() - 1)) & 1) cell.classList.add('ood-mc-bold');
      if (!mcInRange(c, d)) cell.classList.add('ood-mc-off');
      else cell.addEventListener('click', () => mcPick(dlg, c, d, true));
      grid.appendChild(cell);
    }
    el.append(head, grid);
    if (!m.noToday) { const t = D.createElement('div'); t.className = 'ood-mc-foot'; t.textContent = 'Today: ' + m.today.toLocaleDateString('en-US');
      t.addEventListener('click', () => mcPick(dlg, c, m.today, true)); el.appendChild(t); }
  }
  function mcShow(dlg, c, d, ask) {                           // bring the month of d into view; the program is asked for its bold days
    const m = c.mc, moved = d.getFullYear() !== m.view.getFullYear() || d.getMonth() !== m.view.getMonth();
    if (moved) m.view = new Date(d.getFullYear(), d.getMonth(), 1);
    mcRender(dlg, c);
    if (moved && ask && m.dayState) { const f = mcFirstShown(c); note(dlg, c, 'GETDAYSTATE', mcIso(new Date(f.getFullYear(), f.getMonth(), 1)) + SEP + 3); }
  }
  function mcGo(dlg, c, by) {
    const m = c.mc, to = new Date(m.view.getFullYear(), m.view.getMonth() + by, 1), end = new Date(to.getFullYear(), to.getMonth() + 1, 0);
    if ((m.min && end < m.min) || (m.max && to > m.max)) return;
    mcShow(dlg, c, to, true);
  }
  function mcPick(dlg, c, d, byUser) {
    if (!mcInRange(c, d)) return;
    c.mc.sel = mcDay(d); mcShow(dlg, c, c.mc.sel, byUser);
    if (byUser) { const e = mcIso(c.mc.sel) + SEP + mcIso(c.mc.sel); note(dlg, c, 'SELCHANGE', e); note(dlg, c, 'SELECT', e); }
  }
  function mcOp(dlg, c, name, a, b) {
    const m = c.mc, date = (v) => (v === '' || v === undefined ? null : mcDay(new Date(String(v))));
    switch (name) {
      case 'get': return mcIso(m.sel);
      case 'set': { const d = date(a); if (!d || isNaN(d)) return '0'; m.sel = d; mcShow(dlg, c, d, false); return '1'; }
      case 'view': if (a !== '' && a !== undefined) { if (!MC_VIEWS.includes(String(a))) return '0'; mcSetView(dlg, c, String(a)); return '1'; }   // MCM_SETCURRENTVIEW
        return m.mode || 'month';                                                                        // MCM_GETCURRENTVIEW
      case 'today': { if (a !== '' && a !== undefined) { m.today = date(a); mcRender(dlg, c); } return mcIso(m.today); }
      case 'range': m.min = date(a); m.max = date(b);
        if (m.min && m.sel < m.min) m.sel = m.min; if (m.max && m.sel > m.max) m.sel = m.max;
        mcShow(dlg, c, m.sel, false); return '1';
      case 'getRange': return (m.min ? mcIso(m.min) : '') + SEP + (m.max ? mcIso(m.max) : '');
      case 'months': {                                         // what is shown: P with the days of the months before and after, else the whole month
        if (a !== 'P') return mcIso(m.view) + SEP + mcIso(new Date(m.view.getFullYear(), m.view.getMonth() + 1, 0)) + SEP + 1;
        const f = mcFirstShown(c), l = new Date(f.getFullYear(), f.getMonth(), f.getDate() + 41);
        return mcIso(f) + SEP + mcIso(l) + SEP + ((l.getFullYear() - f.getFullYear()) * 12 + l.getMonth() - f.getMonth() + 1); }
      case 'dayState': {                                       // the bold days of the months from the first one shown: one bit mask a month
        const f = mcFirstShown(c);
        String(a).split(' ').filter(Boolean).forEach((v, k) => { const d = new Date(f.getFullYear(), f.getMonth() + k, 1); m.bold.set(d.getFullYear() + '-' + d.getMonth(), Number(v) >>> 0); });
        mcRender(dlg, c); return '1'; }
      case 'dayStateFrom': {                                   // the same, from a month named by the program
        const f = date(a);
        String(b).split(' ').filter(Boolean).forEach((v, k) => { const d = new Date(f.getFullYear(), f.getMonth() + k, 1); m.bold.set(d.getFullYear() + '-' + d.getMonth(), Number(v) >>> 0); });
        mcRender(dlg, c); return '1'; }
      case 'firstDay': { if (a !== '' && a !== undefined) { m.firstDay = (Number(a) + 1) % 7; mcRender(dlg, c); } return String((m.firstDay + 6) % 7); }   // Windows: 0 is Monday
      case 'minRect': {                                        // the size the calendar needs, whatever size it has now
        const w = c.el.style.width, h = c.el.style.height; c.el.style.width = 'max-content'; c.el.style.height = 'max-content';
        const r = Math.ceil(c.el.offsetWidth) + ' ' + Math.ceil(c.el.offsetHeight); c.el.style.width = w; c.el.style.height = h; return r; }
      case 'todayWidth': { const t = c.el.querySelector('.ood-mc-foot'); if (!t) return '0';
        const g = D.createElement('canvas').getContext('2d'); g.font = getComputedStyle(t).font; return String(Math.ceil(g.measureText(t.textContent).width) + 12); }
      case 'grid': {                                           // a part of the calendar: rect SEP first date SEP last date SEP name SEP selected; '' if there is no such part
        const o = c.el.getBoundingClientRect(), cells = [...c.el.querySelectorAll('.ood-mc-day')], q = String(b).split(' ').map(Number);
        const iso = (e) => e.dataset.date + 'T00:00:00', title = () => c.el.querySelector('.ood-mc-title').textContent;
        const monthEnd = new Date(m.view.getFullYear(), m.view.getMonth() + 1, 0);
        const box = (list) => { const r = list.map((e) => e.getBoundingClientRect());
          return [Math.min(...r.map((x) => x.left)) - o.left, Math.min(...r.map((x) => x.top)) - o.top, Math.max(...r.map((x) => x.right)) - o.left, Math.max(...r.map((x) => x.bottom)) - o.top].map(Math.round).join(' '); };
        const one = (sel) => { const e = c.el.querySelector(sel); return e ? [e] : null; };
        let list = null, from = '', to = '', name = '', sel = 0;
        switch (a) {
          case 'CONTROL': list = [c.el]; from = iso(cells[0]); to = iso(cells[41]); break;
          case 'NEXT': list = one('.ood-mc-next'); break;
          case 'PREV': list = one('.ood-mc-prev'); break;
          case 'FOOTER': list = one('.ood-mc-foot'); break;
          case 'CALENDAR': list = [c.el]; from = mcIso(m.view); to = mcIso(monthEnd); name = title(); break;
          case 'HEADER': list = one('.ood-mc-head'); from = mcIso(m.view); to = mcIso(monthEnd); name = title(); break;
          case 'BODY': list = cells; from = iso(cells[0]); to = iso(cells[41]); break;
          case 'ROW': if (q[0] >= 0 && q[0] < 6) { list = cells.slice(q[0] * 7, q[0] * 7 + 7); from = iso(list[0]); to = iso(list[6]); } break;
          case 'CELL': if (q[0] >= 0 && q[0] < 6 && q[1] >= 0 && q[1] < 7) { const e = cells[q[0] * 7 + q[1]]; list = [e]; from = to = iso(e); name = e.textContent; sel = e.classList.contains('ood-mc-sel') ? 1 : 0; } break;
        }
        if (!list) return '';
        return [box(list), from, to, name, sel].join(SEP); }
      case 'hit': {                                            // what is at a point of the client area: "DATE iso" | "TITLE" | "PREV" | "NEXT" | "TODAY" | "NOWHERE"
        const o = c.el.getBoundingClientRect(), t = D.elementFromPoint(o.left + Number(a), o.top + Number(b));
        if (!t || !c.el.contains(t)) return 'NOWHERE';
        if (t.dataset.date) return 'DATE ' + t.dataset.date + 'T00:00:00';
        if (t.classList.contains('ood-mc-prev')) return 'PREV'; if (t.classList.contains('ood-mc-next')) return 'NEXT';
        if (t.classList.contains('ood-mc-foot')) return 'TODAY'; if (t.closest('.ood-mc-head')) return 'TITLE';
        return 'NOWHERE'; }
    }
    return '';
  }

  /* ---- Date-time picker, drawn by the page (since v0.34.0; before, the browser's own date input) ----
     The text is a Windows date-time format string: d dd ddd dddd, M MM MMM MMMM, y yy yyy
     yyyy, h hh H HH, m mm, s ss, t tt; X, XX, XXX ... are callback fields, whose text the
     program gives; 'text' is shown as it is ('' is a quote); every other character too.
     Without a format the style decides, as Windows in English (United States): SHORT and
     CENTURY M/d/yyyy, LONG dddd, MMMM d, yyyy, TIME h:mm:ss tt.
     Keys: Left and Right go from field to field; Up and Down change the field (it wraps, as
     Windows: December + 1 is January of the same year); digits type a number; A and P set
     the half of the day; F4 or Alt+Down opens the calendar; F2 with the CANPARSE style edits
     the text, which goes to the program (USERSTRING); Space with SHOWNONE ticks the box.
     In a callback field every key but Left, Right and Tab goes to the program (WMKEYDOWN).
     Events: DATETIMECHANGE (iso SEP 1, or iso SEP 0 when SHOWNONE's box is clear) when the
     user changes the date; DROPDOWN and CLOSEUP; FORMATQUERY (the callback fields, joined by
     spaces) once for a format; FORMAT (iso SEP fields) whenever the date or format changes;
     WMKEYDOWN (field SEP iso SEP key code); USERSTRING (iso SEP text).  The program answers
     FORMATQUERY with op dtp.cbSize(field, width), FORMAT with op dtp.cb(field, text), and
     WMKEYDOWN and USERSTRING with op dtp.setUser(iso, or NONE). */
  const DTP_STD = { SHORT: 'M/d/yyyy', LONG: 'dddd, MMMM d, yyyy', TIME: 'h:mm:ss tt' };
  const DAY_NAMES = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
  const MONTH_NAMES = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  const daysIn = (d) => new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
  const dtpIso = (d) => d.getFullYear() + '-' + two(d.getMonth() + 1) + '-' + two(d.getDate()) + 'T' + two(d.getHours()) + ':' + two(d.getMinutes()) + ':' + two(d.getSeconds());
  function dtpTokens(f) {
    const out = []; let i = 0;
    while (i < f.length) {
      const ch = f[i];
      if (ch === "'") {
        let j = i + 1, t = '';
        while (j < f.length) { if (f[j] === "'") { if (f[j + 1] === "'") { t += "'"; j += 2; continue; } j++; break; } t += f[j++]; }
        out.push({ lit: j === i + 2 && t === '' ? "'" : t }); i = j; continue;
      }
      if ('dMyhHmstXg'.includes(ch)) { let j = i; while (f[j] === ch) j++; out.push({ f: f.slice(i, j) }); i = j; continue; }
      out.push({ lit: ch }); i++;
    }
    return out;
  }
  function dtpText(c, f, d) {
    const k = f[0], n = f.length, two2 = (v) => (n === 1 ? String(v) : two(v));
    switch (k) {
      case 'd': return n <= 2 ? two2(d.getDate()) : n === 3 ? DAY_NAMES[d.getDay()].slice(0, 3) : DAY_NAMES[d.getDay()];
      case 'M': return n <= 2 ? two2(d.getMonth() + 1) : n === 3 ? MONTH_NAMES[d.getMonth()].slice(0, 3) : MONTH_NAMES[d.getMonth()];
      case 'y': { const y = d.getFullYear(); return n === 1 ? String(y % 10) : n === 2 ? two(y % 100) : String(y); }
      case 'h': return two2(d.getHours() % 12 || 12);
      case 'H': return two2(d.getHours());
      case 'm': return two2(d.getMinutes());
      case 's': return two2(d.getSeconds());
      case 't': return (d.getHours() < 12 ? 'AM' : 'PM').slice(0, n === 1 ? 1 : 2);
      case 'X': return c.cb.has(f) ? c.cb.get(f) : '';
    }
    return '';                                                 // g, gg: the era, not shown
  }
  function dtpMake(dlg, c, o) {
    const el = c.el;
    c.std = has(o, 'LONG') ? 'LONG' : has(o, 'SHORT') ? 'SHORT' : has(o, 'CENTURY') ? 'SHORT' : has(o, 'TIME') ? 'TIME' : 'SHORT';
    c.canParse = has(o, 'CANPARSE'); c.showNone = has(o, 'SHOWNONE'); c.upDown = has(o, 'UPDOWN'); c.right = has(o, 'RIGHT');
    c.date = new Date(); c.date.setMilliseconds(0); c.valid = true; c.cb = new Map(); c.cbSize = new Map(); c.dmin = ''; c.dmax = '';
    if (c.showNone) { const box = D.createElement('input'); box.type = 'checkbox'; box.checked = true; box.tabIndex = -1; box.className = 'ood-dtp-check'; c.box = box; el.appendChild(box);
      box.addEventListener('change', () => { c.valid = box.checked; dtpRender(c); note(dlg, c, 'DATETIMECHANGE', dtpIso(c.date) + SEP + (c.valid ? '1' : '0')); }); }
    c.view = D.createElement('span'); c.view.className = 'ood-dtp-view'; el.appendChild(c.view);
    const btn = D.createElement('span'); btn.className = 'ood-dtp-btn'; el.appendChild(btn);
    if (c.upDown || c.std === 'TIME') {
      btn.classList.add('ood-dtp-spin');
      for (const [t, d] of [['\u25B4', 1], ['\u25BE', -1]]) { const b = D.createElement('span'); b.textContent = t; b.addEventListener('pointerdown', (e) => { e.preventDefault(); el.focus(); dtpKey(dlg, c, d > 0 ? 'ArrowUp' : 'ArrowDown', d > 0 ? 38 : 40, e); }); btn.appendChild(b); }
    }
    else { btn.textContent = '\u25BE'; btn.addEventListener('pointerdown', (e) => { e.preventDefault(); el.focus(); dtpDrop(dlg, c, !c.pop); }); }
    c.view.addEventListener('pointerdown', (e) => { const f = e.target.closest('[data-i]'); if (f) c.fieldIdx = Number(f.dataset.i); c.typed = null; setTimeout(() => dtpRender(c)); });
    el.addEventListener('keydown', (e) => { if (!c.edit) dtpKey(dlg, c, e.key, e.keyCode, e); });
    el.addEventListener('focusin', () => dtpRender(c)); el.addEventListener('focusout', () => { c.typed = null; setTimeout(() => dtpRender(c)); });
    dtpFormat(dlg, c, '');
  }
  function dtpFormat(dlg, c, fmt) {                           // a new format: '' for the style's own
    c.fmt = fmt; c.toks = dtpTokens(fmt || DTP_STD[c.std]); c.cb = new Map(); c.cbSize = new Map(); c.asked = ''; c.queried = false;
    c.fields = c.toks.map((t, i) => (t.f && t.f[0] !== 'g' ? i : -1)).filter((i) => i >= 0);
    c.fieldIdx = c.fields.length ? c.fields[0] : -1;
    dtpRender(c); dtpAsk(dlg, c);
  }
  function dtpAsk(dlg, c) {                                    // ask the program for the text of the callback fields, once for a date and a format
    const fs = [...new Set(c.toks.filter((t) => t.f && t.f[0] === 'X').map((t) => t.f))]; if (!fs.length) return;
    if (!c.queried) { c.queried = true; note(dlg, c, 'FORMATQUERY', fs.join(' ')); }
    const key = dtpIso(c.date) + '|' + c.fmt; if (c.asked === key) return; c.asked = key;
    note(dlg, c, 'FORMAT', dtpIso(c.date) + SEP + fs.join(' '));
  }
  function dtpRender(c) {
    const v = c.view, focused = c.el.contains(D.activeElement) && !c.edit; v.textContent = '';
    c.toks.forEach((t, i) => {
      const sp = D.createElement('span');
      if (t.lit != null) sp.textContent = t.lit;
      else {
        sp.textContent = dtpText(c, t.f, c.date); sp.dataset.i = String(i); sp.className = 'ood-dtp-f';
        if (t.f[0] === 'X') { sp.dataset.cb = t.f; const w = c.cbSize.get(t.f); if (w) { sp.style.display = 'inline-block'; sp.style.minWidth = w + 'px'; } }
        if (focused && i === c.fieldIdx) sp.classList.add('ood-sel');
      }
      v.appendChild(sp);
    });
    v.classList.toggle('ood-dtp-off', c.showNone && !c.valid);
    c.el.dataset.value = dtpIso(c.date); c.el.dataset.min = c.dmin; c.el.dataset.max = c.dmax;
  }
  function dtpClamp(c, d) {
    if (c.dmin && d < new Date(c.dmin + 'T00:00:00')) return new Date(c.dmin + 'T00:00:00');
    if (c.dmax && d > new Date(c.dmax + 'T23:59:59')) return new Date(c.dmax + 'T23:59:59');
    return d;
  }
  function dtpUser(dlg, c, d) {                                // the user (or the program's answer to the user) changes the date
    d = dtpClamp(c, d); const changed = d.getTime() !== c.date.getTime() || (c.showNone && !c.valid);
    c.date = d; if (c.showNone) { c.valid = true; c.box.checked = true; }
    dtpRender(c);
    if (changed) note(dlg, c, 'DATETIMECHANGE', dtpIso(d) + SEP + '1');
    dtpAsk(dlg, c);
  }
  function dtpStep(c, f, d, delta) {                           // the date with one field changed by delta; a field wraps inside itself
    const n = new Date(d), k = f[0], wrap = (v, lo, hi) => ((v - lo + delta) % (hi - lo + 1) + (hi - lo + 1)) % (hi - lo + 1) + lo;
    if (k === 'd' && f.length >= 3) n.setDate(n.getDate() + delta);
    else if (k === 'd') n.setDate(wrap(n.getDate(), 1, daysIn(n)));
    else if (k === 'M') { const day = n.getDate(); n.setDate(1); n.setMonth(wrap(n.getMonth(), 0, 11)); n.setDate(Math.min(day, daysIn(n))); }
    else if (k === 'y') { const day = n.getDate(); n.setDate(1); n.setFullYear(Math.max(1601, Math.min(9999, n.getFullYear() + delta))); n.setDate(Math.min(day, daysIn(n))); }
    else if (k === 'h' || k === 'H') n.setHours(wrap(n.getHours(), 0, 23));
    else if (k === 'm') n.setMinutes(wrap(n.getMinutes(), 0, 59));
    else if (k === 's') n.setSeconds(wrap(n.getSeconds(), 0, 59));
    else if (k === 't') n.setHours((n.getHours() + 12) % 24);
    return n;
  }
  function dtpDigit(c, f, d, digit) {                          // the date after a digit typed in a field; null to wait for more digits
    const k = f[0]; if (!'dMyhHms'.includes(k) || (k === 'd' && f.length > 2)) return null;
    const max = { d: daysIn(d), M: 12, y: 9999, h: 12, H: 23, m: 59, s: 59 }[k], width = k === 'y' ? 4 : 2;
    let t = c.typed && c.typed.i === c.fieldIdx ? c.typed.t + digit : digit;
    if (t.length > width || Number(t) > max) t = digit;
    c.typed = { i: c.fieldIdx, t };
    const v = Number(t);
    if (k === 'y') { if (t.length < 4) return null; const n = new Date(d), day = n.getDate(); n.setDate(1); n.setFullYear(Math.max(1601, v)); n.setDate(Math.min(day, daysIn(n))); return n; }
    if (v === 0 && 'dMh'.includes(k)) return null;
    const n = new Date(d);
    if (k === 'd') n.setDate(v);
    else if (k === 'M') { const day = n.getDate(); n.setDate(1); n.setMonth(v - 1); n.setDate(Math.min(day, daysIn(n))); }
    else if (k === 'h') n.setHours((v % 12) + (n.getHours() >= 12 ? 12 : 0));
    else if (k === 'H') n.setHours(v); else if (k === 'm') n.setMinutes(v); else if (k === 's') n.setSeconds(v);
    return n;
  }
  function dtpKey(dlg, c, key, code, e) {
    const t = c.toks[c.fieldIdx], f = t && t.f, stop = () => { e.preventDefault(); e.stopPropagation(); };
    if (key === 'ArrowLeft' || key === 'ArrowRight') {
      const at = c.fields.indexOf(c.fieldIdx), next = c.fields[at + (key === 'ArrowLeft' ? -1 : 1)];
      if (next != null) c.fieldIdx = next; c.typed = null; dtpRender(c); stop(); return;
    }
    if (key === 'Tab') return;
    if (key === 'F4' || (key === 'ArrowDown' && e.altKey)) { if (!c.upDown && c.std !== 'TIME') dtpDrop(dlg, c, !c.pop); stop(); return; }
    if (key === 'Escape' && c.pop) { dtpDrop(dlg, c, false); stop(); return; }
    if (key === 'F2' && c.canParse) { dtpParse(dlg, c); stop(); return; }
    if (key === ' ' && c.showNone) { c.box.checked = !c.box.checked; c.box.dispatchEvent(new Event('change')); stop(); return; }
    if (!f) return;
    if (f[0] === 'X') { stop(); note(dlg, c, 'WMKEYDOWN', f + SEP + dtpIso(c.date) + SEP + code); return; }
    if (key === 'ArrowUp' || key === 'ArrowDown') { c.typed = null; dtpUser(dlg, c, dtpStep(c, f, c.date, key === 'ArrowUp' ? 1 : -1)); stop(); return; }
    if (/^[0-9]$/.test(key)) { const n = dtpDigit(c, f, c.date, key); if (n) dtpUser(dlg, c, n); else dtpRender(c); stop(); return; }
    if (f[0] === 't' && /^[ap]$/i.test(key)) { const pm = /p/i.test(key), n = new Date(c.date); if ((n.getHours() >= 12) !== pm) n.setHours((n.getHours() + 12) % 24); dtpUser(dlg, c, n); stop(); }
  }
  function dtpParse(dlg, c) {                                  // CANPARSE: the user types a text, the program makes a date of it (USERSTRING)
    const input = D.createElement('input'); input.className = 'ood-dtp-parse'; input.value = c.view.textContent; c.edit = input;
    const end = (send) => { if (c.edit !== input) return; c.edit = null; const t = input.value; c.el.focus({ preventScroll: true }); input.remove(); c.view.style.visibility = '';   // (focus first: removing the focused field would send KILLFOCUS)
      if (send) note(dlg, c, 'USERSTRING', dtpIso(c.date) + SEP + t); };
    input.addEventListener('keydown', (e) => { e.stopPropagation(); if (e.key === 'Enter') { e.preventDefault(); end(true); } else if (e.key === 'Escape') { e.preventDefault(); end(false); } });
    input.addEventListener('blur', () => end(true));
    c.view.style.visibility = 'hidden'; c.el.insertBefore(input, c.view.nextSibling); input.focus(); input.select();
  }
  function dtpDrop(dlg, c, open) {                             // the calendar under the control
    if (open === !!c.pop) return;
    if (!open) { const p = c.pop; c.pop = null; p.remove(); D.removeEventListener('pointerdown', c.away, true); note(dlg, c, 'CLOSEUP', ''); return; }
    note(dlg, c, 'DROPDOWN', '');
    const p = D.createElement('div'); p.className = 'ood-dtp-pop'; c.pop = p; c.popMonth = new Date(c.date.getFullYear(), c.date.getMonth(), 1);
    const host = c.el.offsetParent || c.el.parentElement;
    p.style.top = (c.el.offsetTop + c.el.offsetHeight) + 'px'; p.style.left = c.el.offsetLeft + 'px';
    host.appendChild(p); if (c.right) p.style.left = (c.el.offsetLeft + c.el.offsetWidth - p.offsetWidth) + 'px';
    dtpPop(dlg, c);
    c.away = (e) => { if (c.pop && !c.pop.contains(e.target) && !c.el.contains(e.target)) dtpDrop(dlg, c, false); };
    D.addEventListener('pointerdown', c.away, true);
  }
  function dtpPop(dlg, c) {
    const p = c.pop, m = c.popMonth; p.textContent = '';
    const head = D.createElement('div'); head.className = 'ood-dtp-pophead';
    const prev = D.createElement('span'), title = D.createElement('span'), next = D.createElement('span');
    prev.textContent = '\u25C2'; next.textContent = '\u25B8'; title.textContent = MONTH_NAMES[m.getMonth()] + ' ' + m.getFullYear();
    prev.className = 'ood-dtp-prev'; next.className = 'ood-dtp-next';
    for (const [b, d] of [[prev, -1], [next, 1]]) b.addEventListener('pointerdown', (e) => { e.preventDefault(); c.popMonth = new Date(m.getFullYear(), m.getMonth() + d, 1); dtpPop(dlg, c); });
    head.append(prev, title, next); p.appendChild(head);
    const grid = D.createElement('div'); grid.className = 'ood-dtp-grid';
    for (const n of DAY_NAMES) { const h = D.createElement('span'); h.className = 'ood-dtp-wd'; h.textContent = n.slice(0, 2); grid.appendChild(h); }
    const first = new Date(m); first.setDate(1 - m.getDay());
    for (let i = 0; i < 42; i++) {
      const d = new Date(first); d.setDate(first.getDate() + i);
      const b = D.createElement('span'); b.textContent = String(d.getDate()); b.dataset.date = d.getFullYear() + '-' + two(d.getMonth() + 1) + '-' + two(d.getDate());
      if (d.getMonth() !== m.getMonth()) b.classList.add('ood-dtp-other');
      if (d.toDateString() === c.date.toDateString()) b.classList.add('ood-sel');
      b.addEventListener('pointerdown', (e) => { e.preventDefault(); const n = new Date(c.date); n.setFullYear(d.getFullYear(), d.getMonth(), d.getDate()); dtpDrop(dlg, c, false); dtpUser(dlg, c, n); });
      grid.appendChild(b);
    }
    p.appendChild(grid);
  }
  function udSet(dlg, c, pos) {
    c.pos = Math.max(c.min, Math.min(c.max, pos));
    const b = dlg.ctrls.get(c.buddy);
    if (b && c.setInt && b.kind === 'EDIT') { b.main.value = String(c.pos); cmd(dlg, b, 0x400); cmd(dlg, b, 0x300); }
  }
  function tabRender(c) {
    c.strip.textContent = '';
    c.tabs.forEach((t, i) => {
      const b = D.createElement('button'); b.type = 'button'; b.className = 'ood-tabbtn'; b.tabIndex = i === c.cur && !c.noFocus ? 0 : -1;
      if (c.minTab != null) b.style.minWidth = c.minTab + 'px';
      label(b, t.text); { const ic = iconEl(c, t.img, 'NORMAL'); if (ic) b.prepend(ic); }
      if (i === c.cur) b.classList.add('ood-cur'); c.strip.appendChild(b);
    });
  }
  /* The tick marks and the selection range of a track bar (v0.45.0).  Windows always marks the two ends, and NOTICKS none.
     AUTOTICKS adds one for every step of the frequency, which is 1 until set.  Without it the program sets them.  They are
     below or right; TOP and LEFT put them on the other side, BOTH on both.  Only ENABLESELRANGE draws the range. */
  const word = (o, w) => String(o).toUpperCase().split(/\s+/).includes(w);
  function tbTics(c) {                                         // the marks between the ends
    if (!c.style.auto) return;
    const lo = Number(c.main.min), hi = Number(c.main.max); c.tics = [];
    if (c.freq > 0) for (let v = lo + c.freq; v < hi && c.tics.length < 65536; v += c.freq) c.tics.push(v);
  }
  function tbDraw(c) {
    const s = c.style, lo = Number(c.main.min), hi = Number(c.main.max), box = c.marks; box.textContent = '';
    const at = (v) => 'calc(8px + (100% - 16px) * ' + (hi > lo ? (v - lo) / (hi - lo) : 0) + ')';
    const put = (cls, css) => { const d = D.createElement('div'); d.className = cls; d.style.cssText = css; box.appendChild(d); };
    if (!s.none) {
      const long = Math.max(1, (s.vert ? c.cy : c.cx) * 2), all = [lo, ...(c.tics || []), hi], every = Math.max(1, Math.ceil(all.length / (long / 2)));   // (marks nearer than two pixels would only make a bar)
      all.forEach((v, i) => {
        if (i % every && i !== all.length - 1) return;
        const n = i === 0 || i === all.length - 1 ? 4 : 3;
        if (s.first) put('ood-tic', s.vert ? 'left:0;height:1px;width:' + n + 'px;top:' + at(v) : 'top:0;width:1px;height:' + n + 'px;left:' + at(v));
        if (s.second) put('ood-tic', s.vert ? 'right:0;height:1px;width:' + n + 'px;top:' + at(v) : 'bottom:0;width:1px;height:' + n + 'px;left:' + at(v));
      });
    }
    const a = Math.max(lo, c.selStart || 0), b = Math.min(hi, c.selEnd || 0);
    if (s.sel && b > a) put('ood-trksel', s.vert ? 'left:calc(50% - 2px);width:4px;top:' + at(a) + ';height:calc((100% - 16px) * ' + (b - a) / (hi - lo) + ')'
      : 'top:calc(50% - 2px);height:4px;left:' + at(a) + ';width:calc((100% - 16px) * ' + (b - a) / (hi - lo) + ')');
  }
  function tabWire(dlg, c) {
    c.strip.addEventListener('click', (e) => {
      const b = e.target.closest('.ood-tabbtn'); if (!b) return;
      const i = Array.prototype.indexOf.call(c.strip.children, b); if (i === c.cur) return;
      note(dlg, c, 'SELCHANGING', ''); c.cur = i; tabRender(c); note(dlg, c, 'SELCHANGE', '');
    });
  }

  /* MULTI without EXTSEL (LBS_MULTIPLESEL, v0.45.0): a click or the space bar turns one item on or off and leaves the
     others; the arrows move the caret only.  The browser's own list works as EXTSEL: a click selects that item alone,
     Ctrl and Shift add to it. */
  function listToggles(dlg, c) {
    const m = c.main; c.caret = 0;
    const show = () => { for (const x of m.options) x.classList.toggle('ood-caret', x === m.options[c.caret] && D.activeElement === m); };
    const flip = (i) => { const x = m.options[i]; if (!x) return; c.caret = i; x.selected = !x.selected; show(); cmd(dlg, c, 1); };
    m.addEventListener('mousedown', (e) => {
      if (e.button !== 0 || !(e.target instanceof HTMLOptionElement)) return;
      e.preventDefault(); if (m.disabled) return;
      const top = m.scrollTop; m.focus(); flip(e.target.index); m.scrollTop = top;
    });
    m.addEventListener('keydown', (e) => {
      const last = m.options.length - 1; if (last < 0) return;
      const top = (i) => m.options[i].getBoundingClientRect().top, high = last > 0 ? top(1) - top(0) : 0;   // (WebKit gives an item no height)
      const page = Math.max(1, Math.floor(m.clientHeight / (high > 0 ? high : 16)) - 1);
      const to = { ArrowUp: c.caret - 1, ArrowLeft: c.caret - 1, ArrowDown: c.caret + 1, ArrowRight: c.caret + 1, PageUp: c.caret - page, PageDown: c.caret + page, Home: 0, End: last }[e.key];
      if (e.key === ' ') { e.preventDefault(); flip(c.caret); return; }
      if (to === undefined) return;
      e.preventDefault(); c.caret = Math.max(0, Math.min(last, to)); show(); m.options[c.caret].scrollIntoView({ block: 'nearest' });
    });
    m.addEventListener('focus', show); m.addEventListener('blur', show);
  }

  /* list helpers: positions are zero-based here, as in the Win32 messages */
  const optsOf = (c) => (c.items ? c.items : c.main).children;
  /* LB_SETTABSTOPS: an option cannot show a tab, so what it shows (its label) is the
     text with each tab filled out to the next stop; its text stays as the program gave it. */
  function listTabbed(c, text) {
    if (!c.tabStops || text.indexOf('\t') < 0) return null;
    const g = (listTabbed.g = listTabbed.g || D.createElement('canvas').getContext('2d'));
    g.font = getComputedStyle(c.main).font;
    const pad = '\u00a0', padW = g.measureText(pad).width || 3;
    let out = '';
    text.split('\t').forEach((part, k, all) => {
      out += part;
      if (k === all.length - 1) return;
      const last = c.tabStops[c.tabStops.length - 1] || 32, step = c.tabStops.length > 1 ? last - c.tabStops[c.tabStops.length - 2] : last;
      let stop = c.tabStops.find((t) => t > g.measureText(out).width);
      if (stop === undefined) { stop = last; while (stop <= g.measureText(out).width) stop += Math.max(8, step); }
      out += pad.repeat(Math.max(1, Math.round((stop - g.measureText(out).width) / padW)));
    });
    return out;
  }
  function listInsert(c, at, text) {
    const op = D.createElement('option'); op.textContent = text; if (c.items) op.value = text;
    const shown = listTabbed(c, text); if (shown !== null) op.label = shown;
    const kids = optsOf(c), box = c.items || c.main;
    if (c.sort && at < 0) {
      at = 0; while (at < kids.length && kids[at].textContent.localeCompare(text, undefined, { sensitivity: 'base' }) <= 0) at++;
    }
    if (at < 0 || at >= kids.length) { box.appendChild(op); at = kids.length - 1; } else box.insertBefore(op, kids[at]);
    if (c.droplist && kids.length === 1) c.main.selectedIndex = -1;
    return at;
  }
  function listFind(c, text, start, exact) {
    const kids = optsOf(c), n = kids.length, t = text.toLowerCase();
    for (let k = 0; k < n; k++) {
      const i = (start + 1 + k) % n, v = kids[i].textContent.toLowerCase();
      if (exact ? v === t : v.startsWith(t)) return i;
    }
    return -1;
  }
  function curSel(c) {
    if (c.kind === 'COMBO' && !c.droplist) {
      const kids = optsOf(c);
      for (let i = 0; i < kids.length; i++) if (kids[i].textContent === c.main.value) return i;
      return -1;
    }
    return c.main.selectedIndex;
  }
  function setProgress(c) {
    const span = c.max - c.min; c.pos = Math.max(c.min, Math.min(c.max, c.pos));
    const pct = (span > 0 ? (c.pos - c.min) * 100 / span : 0) + '%';
    if (c.vertical) c.bar.style.height = pct; else c.bar.style.width = pct;
  }

  /* ---- Win32 messages (the subset upstream's Rexx code sends) ------------ */
  ood.msg = function (key, id, msg, w, l) {
    const dlg = ood.dialogs.get(Number(key)); if (!dlg) return '0';
    const c = dlg.ctrls.get(Number(id)); if (!c) return '0';
    msg = Number(msg); w = Number(w); l = Number(l);
    const m = c.main;
    switch (msg) {                                   // the common controls' own messages, any control
      case 0x2005: { const old = c.ansi ? '0' : '1'; c.ansi = w === 0; return old; }   // CCM_SETUNICODEFORMAT: the format before
      case 0x2006: return c.ansi ? '0' : '1';                                          // CCM_GETUNICODEFORMAT
      case 0x2007: { const old = c.ccVersion || 6; c.ccVersion = w; return String(old); } // CCM_SETVERSION: the version before
      case 0x2008: return String(c.ccVersion || 6);                                    // CCM_GETVERSION: 6, comctl32 version 6
    }
    switch (c.kind) {
      case 'MONTHCALENDAR':
        switch (msg) {
          case 0x1015: return mcOp(dlg, c, 'todayWidth');                     // MCM_GETMAXTODAYWIDTH
          case 0x1003: return '1';                                            // MCM_GETMAXSELCOUNT: one day
          case 0x1013: return String(c.mc.delta || 1);                           // MCM_GETMONTHDELTA: the scroll rate, the months shown (1) until set
          case 0x1014: { const old = c.mc.delta || 1; c.mc.delta = w > 0 ? w : 0; return String(old); }   // MCM_SETMONTHDELTA (upstream's setMonthDelta from r14160)
          case 0x1004: return w === 1 ? '1' : '0';                            // MCM_SETMAXSELCOUNT: one day is the only count shown
        }
        return '0';
      case 'BUTTON': case 'CHECK': case 'RADIO':
        switch (msg) {
          case 0xF5: m.click(); return '0';                                   // BM_CLICK
          case 0xF0: return String(c.tri ? (c.state || 0) : (m.checked ? 1 : 0)); // BM_GETCHECK
          case 0xF1: if (c.tri) c.state = w; m.checked = w === 1; m.indeterminate = w === 2; return '0'; // BM_SETCHECK
          case 0xF2: return String((m.checked ? 1 : 0) | (c.pushed ? 4 : 0) | (D.activeElement === m ? 8 : 0)); // BM_GETSTATE
          case 0xF3: c.pushed = (w !== 0); m.classList.toggle('ood-pushed', c.pushed); return '0';   // BM_SETSTATE: drawn pushed or not
        }
        break;
      case 'EDIT':
        switch (msg) {
          case 0xB1: m.setSelectionRange(w, l < 0 ? m.value.length : l); return '1';   // EM_SETSEL
          case 0xB8: return c.modified ? '1' : '0';                                    // EM_GETMODIFY
          case 0xB9: c.modified = w !== 0; return '0';                                 // EM_SETMODIFY
          case 0xBA: return String(m.value.split('\n').length);                        // EM_GETLINECOUNT
          case 0xC5: if (w > 0) m.maxLength = w; else m.removeAttribute('maxlength'); return '0'; // EM_LIMITTEXT
          case 0xC6: return c.undo == null ? '0' : '1';                                 // EM_CANUNDO
          case 0xCC: if (m.tagName === 'INPUT') m.type = w === 0 ? 'text' : 'password'; return '0'; // EM_SETPASSWORDCHAR
          case 0xD2: return m.type === 'password' ? '42' : '0';                        // EM_GETPASSWORDCHAR
          case 0xCF: m.readOnly = w !== 0; return '1';                                 // EM_SETREADONLY
          case 0xB5: {                                                                 // EM_SCROLL: line up, line down, page up, page down
            const lh = parseFloat(getComputedStyle(m).lineHeight) || 16, before = m.scrollTop;
            m.scrollTop += [-lh, lh, -m.clientHeight, m.clientHeight][Number(w)] || 0;
            return String(65536 + Math.round((m.scrollTop - before) / lh)); }
          case 0xB7: m.scrollTop = m.scrollHeight; return '0';                         // EM_SCROLLCARET
          case 0x303: m.setRangeText(''); return '0';                                  // WM_CLEAR
          case 0x301: clipPut(m); return '0';                                          // WM_COPY
          case 0x300: clipPut(m); m.setRangeText(''); c.modified = true; return '0';    // WM_CUT
          case 0x302: m.setRangeText(ood.clip, m.selectionStart, m.selectionEnd, 'end'); c.modified = true; return '0'; // WM_PASTE: what the page last copied or cut
          case 0xCE: { if (m.tagName !== 'TEXTAREA') return '0';                       // EM_GETFIRSTVISIBLELINE
            const lh = parseFloat(getComputedStyle(m).lineHeight) || 16; return String(Math.floor(m.scrollTop / lh)); }
          case 0xB6: { if (m.tagName !== 'TEXTAREA') return '0';                       // EM_LINESCROLL: w characters across, l lines down
            const cs = getComputedStyle(m), lh = parseFloat(cs.lineHeight) || 16, cw = (parseFloat(cs.fontSize) || 13) * 0.55;
            m.scrollLeft += (w << 0) * cw; m.scrollTop += (l << 0) * lh; return '1'; }
          case 0xD3: {                                                                 // EM_SETMARGINS: w EC_LEFTMARGIN 1, EC_RIGHTMARGIN 2, EC_USEFONTINFO 0xFFFF
            if (w === 0xFFFF || (w === 0 && l === 0xFFFF)) { m.style.paddingLeft = m.style.paddingRight = ''; return '0'; }
            if (w & 1) m.style.paddingLeft = (l & 0xFFFF) + 'px';
            if (w & 2) m.style.paddingRight = (l >>> 16) + 'px';
            return '0'; }
          case 0xD4: { const cs = getComputedStyle(m);                                 // EM_GETMARGINS: left in the low word, right in the high
            return String(((Math.round(parseFloat(cs.paddingRight)) || 0) * 65536) + (Math.round(parseFloat(cs.paddingLeft)) || 0)); }
          case 0xC7: { if (c.undo == null) return '0';                                      // EM_UNDO: back to the text before the last change, as Windows' one level
            const now = m.value; m.value = c.undo; c.undo = now; c.modified = true; return '1'; }
        }
        break;
      case 'LIST':
        switch (msg) {
          case 0x182: if (w < 0 || w >= m.options.length) return '-1'; m.remove(w); return String(m.options.length); // LB_DELETESTRING
          case 0x184: m.textContent = ''; return '0';                                  // LB_RESETCONTENT
          case 0x185: if (l < 0) { for (const op of m.options) op.selected = w !== 0; } else if (m.options[l]) m.options[l].selected = w !== 0; return '0'; // LB_SETSEL
          case 0x186: m.selectedIndex = w; return String(m.selectedIndex);             // LB_SETCURSEL
          case 0x187: return m.options[w] && m.options[w].selected ? '1' : '0';        // LB_GETSEL
          case 0x188: return String(m.selectedIndex);                                  // LB_GETCURSEL
          case 0x18B: return String(m.options.length);                                 // LB_GETCOUNT
          case 0x190: return String(m.selectedOptions.length);                         // LB_GETSELCOUNT
          case 0x18E: return '0';                                                      // LB_GETTOPINDEX
          case 0x194: case 0x193: return '0';                                          // LB_SETHORIZONTALEXTENT, LB_GETHORIZONTALEXTENT
          case 0x195: c.colW = w; return '0';                                          // LB_SETCOLUMNWIDTH: kept; the list shows one column
          case 0x19B: {                                                                // LB_SELITEMRANGE: w select or not, l first (low word) to last (high)
            if (!m.multiple) return '-1';
            const a = l & 0xFFFF, b = l >>> 16;
            for (let i = Math.min(a, b); i <= Math.max(a, b) && i < m.options.length; i++) m.options[i].selected = w !== 0;
            return '0'; }
          case 0x197: if (m.options[w]) m.options[w].scrollIntoView({ block: 'nearest' }); return '0'; // LB_SETTOPINDEX
          case 0x1A0: c.itemH = Math.max(1, Number(l) | 0); m.style.lineHeight = c.itemH + 'px'; return '0'; // LB_SETITEMHEIGHT (v0.35.1)
          case 0x1A1: {                                                                // LB_GETITEMHEIGHT: the height of a row, in pixels (v0.35.1;
            if (c.itemH) return String(c.itemH);                                       //  upstream's customizeToolBar divides by it)
            const o = m.options[0], h = o ? Math.round(o.getBoundingClientRect().height) : 0;
            return String(h > 0 ? h : Math.round((parseFloat(getComputedStyle(m).fontSize) || 12) * 1.25)); }
        }
        break;
      case 'COMBO': {
        const kids = optsOf(c);
        switch (msg) {
          case 0x144: if (w < 0 || w >= kids.length) return '-1'; kids[w].remove(); return String(kids.length); // CB_DELETESTRING
          case 0x146: return String(kids.length);                                      // CB_GETCOUNT
          case 0x15B: return String(Math.max(0, c.items ? Math.floor(c.items.scrollTop / 16) : 0)); // CB_GETTOPINDEX
          case 0x15D: return String(c.hext || 0);                                      // CB_GETHORIZONTALEXTENT
          case 0x15E: c.hext = w; if (c.items) c.items.style.minWidth = w + 'px'; return '0'; // CB_SETHORIZONTALEXTENT
          case 0x147: return String(curSel(c));                                        // CB_GETCURSEL
          case 0x14B: (c.items || m).textContent = ''; if (!c.droplist) m.value = ''; return '0'; // CB_RESETCONTENT
          case 0x14E:                                                                  // CB_SETCURSEL
            if (c.droplist) { m.selectedIndex = w; return String(m.selectedIndex); }
            if (w >= 0 && w < kids.length) { m.value = kids[w].textContent; return String(w); }
            m.value = ''; return '-1';
          case 0x14F: if (w && m.showPicker) { try { m.showPicker(); } catch (e) { } } return '1'; // CB_SHOWDROPDOWN
          case 0x157: return '0';                                                      // CB_GETDROPPEDSTATE
          case 0x142: if (!c.droplist) m.setSelectionRange(l & 0xFFFF, (l >>> 16) === 0xFFFF ? m.value.length : l >>> 16); return '1'; // CB_SETEDITSEL
        }
        break; }
      case 'PROGRESS':
        switch (msg) {
          case 0x401: c.min = l & 0xFFFF; c.max = l >>> 16; setProgress(c); return '0';  // PBM_SETRANGE
          case 0x406: c.min = w; c.max = l; setProgress(c); return '0';                  // PBM_SETRANGE32
          case 0x407: return String(w ? c.min : c.max);                                  // PBM_GETRANGE
          case 0x402: { const old = c.pos; c.pos = w; setProgress(c); return String(old); } // PBM_SETPOS
          case 0x403: { const old = c.pos; c.pos += w; setProgress(c); return String(old); } // PBM_DELTAPOS
          case 0x404: { const old = c.step; c.step = w; return String(old); }            // PBM_SETSTEP
          case 0x405: { const old = c.pos; c.pos += c.step; if (c.pos > c.max) c.pos = c.min + (c.pos - c.max); setProgress(c); return String(old); } // PBM_STEPIT
          case 0x408: return String(c.pos);                                              // PBM_GETPOS
          case 0x409: c.bar.style.background = bgr(w === 0xFF000000 ? 0x25B006 : l); return '0'; // PBM_SETBARCOLOR
          case 0x2001: c.el.style.background = bgr(l); return '0';                        // PBM_SETBKCOLOR
        }
        break;
    }
    if (c.kind === 'DATETIMEPICKER') switch (msg) {
      case 0x1009: c.mcFont = w; return '0';                                           // DTM_SETMCFONT: kept for DTM_GETMCFONT
      case 0x100A: return String(c.mcFont || 0);                                       // DTM_GETMCFONT
    }
    if (c.kind === 'LISTVIEW') switch (msg) {
      case 0x1004: return String(c.rows.length);                                       // LVM_GETITEMCOUNT
      case 0x1032: return String(c.rows.filter((r) => r.sel).length);                  // LVM_GETSELECTEDCOUNT
      case 0x101D: return String(c.cols[w] ? Math.max(0, c.cols[w].w) : 0);            // LVM_GETCOLUMNWIDTH
      case 0x1013: { const tr = c.tbody.children[w]; if (tr) tr.scrollIntoView({ block: 'nearest' }); return '1'; } // LVM_ENSUREVISIBLE
      case 0x102F: case 0x1027: case 0x102A: case 0x1015: return '0';
      case 0x1047: { const old = c.hover == null ? -1 : c.hover; c.hover = l; return String(old); } // LVM_SETHOVERTIME: kept; -1 is the system's
      case 0x1048: return String(c.hover == null ? -1 : c.hover);                      // LVM_GETHOVERTIME
      case 0x1014: c.el.scrollLeft += (w << 0); c.el.scrollTop += (l << 0); return '1';   // LVM_SCROLL: w across, l down, in pixels
      case 0x1028: {                                                                   // LVM_GETCOUNTPERPAGE: rows that fit, in the report and list views
        const tr = c.tbody.children[0], rh = tr ? tr.getBoundingClientRect().height : 0;
        if (!rh) return String(c.rows.length);
        const head = c.view === 'REPORT' && c.thead ? c.thead.getBoundingClientRect().height : 0;
        return String(Math.max(1, Math.floor((c.el.clientHeight - head) / rh))); }
      case 0x1033: {                                                                   // LVM_GETITEMSPACING: w true for the small icon view; cx low word, cy high
        const big = w === 0, cx = big ? 75 : 16 + 64, cy = big ? 70 : 20;
        return String(cy * 65536 + cx); }
      case 0x1017: case 0x1076:                                                         // LVM_EDITLABEL: row w; -1 ends the edit
        if (w === -1 || w === 0xFFFFFFFF) { labelEditEnd(dlg, c, true); return '0'; }
        return labelEdit(dlg, c, w) ? '1' : '0';
    }
    if (c.kind === 'TREEVIEW') switch (msg) {
      case 0x1105: return String(c.nodes.size);                                        // TVM_GETCOUNT
      case 0x1106: return String(c.indent || 19);                                      // TVM_GETINDENT: pixels a level (19, as Windows)
      case 0x1107: c.indent = Math.max(0, w); tvRender(c); return '0';                 // TVM_SETINDENT
      case 0x1110: {                                                                   // TVM_GETVISIBLECOUNT: the rows that fit
        const row = c.body.firstChild, rh = row ? row.getBoundingClientRect().height : 0;
        return String(rh ? Math.floor(c.body.clientHeight / rh) : 0); }
      case 0x1113: {                                                                   // TVM_SORTCHILDREN: l the item (root if none), w recurse
        const by = (x, y) => c.nodes.get(x).text.localeCompare(c.nodes.get(y).text);
        const sort = (list) => { list.sort(by); if (w) list.forEach((h) => sort(c.nodes.get(h).kids)); };
        const nd = c.nodes.get(l);                                                     // (TVI_ROOT, 0xFFFF0000, or no item: the top level)
        sort(nd ? nd.kids : c.roots); tvRender(c); return '1'; }
      case 0x1114: return '1';                                                         // TVM_ENSUREVISIBLE
      case 0x110E: case 0x1141: return labelEdit(dlg, c, l) ? '1' : '0';               // TVM_EDITLABEL: item l
      case 0x1116: { const was = !!c.editing; labelEditEnd(dlg, c, !w); return was ? '1' : '0'; }   // TVM_ENDEDITLABELNOW: w true cancels
    }
    if (c.kind === 'TRACKBAR') switch (msg) {
      case 0x400: return String(m.value);                                              // TBM_GETPOS
      case 0x401: return String(m.min);                                                // TBM_GETRANGEMIN
      case 0x402: return String(m.max);                                                // TBM_GETRANGEMAX
      case 0x405: m.value = l; return '0';                                             // TBM_SETPOS
      case 0x406: m.min = l & 0xFFFF; m.max = l >>> 16; tbTics(c); tbDraw(c); return '0';   // TBM_SETRANGE
      case 0x407: m.min = l; tbTics(c); tbDraw(c); return '0';                         // TBM_SETRANGEMIN
      case 0x408: m.max = l; tbTics(c); tbDraw(c); return '0';                         // TBM_SETRANGEMAX
      case 0x415: { const old = tbPage(c); c.page = l; c.pageSet = true; return String(old); }   // TBM_SETPAGESIZE
      case 0x416: return String(tbPage(c));                                            // TBM_GETPAGESIZE: a fifth of the range until set, as Windows
      case 0x417: { const old = c.line; c.line = l; m.step = l; return String(old); }  // TBM_SETLINESIZE
      case 0x418: return String(c.line);
      case 0x40A: c.selStart = l & 0xFFFF; c.selEnd = l >>> 16; tbDraw(c); return '0'; // TBM_SETSEL
      case 0x40B: c.selStart = l; tbDraw(c); return '0';                               // TBM_SETSELSTART
      case 0x40C: c.selEnd = l; tbDraw(c); return '0';                                 // TBM_SETSELEND
      case 0x411: return String(c.selStart || 0);                                      // TBM_GETSELSTART
      case 0x412: return String(c.selEnd || 0);                                        // TBM_GETSELEND
      case 0x413: c.selStart = 0; c.selEnd = 0; tbDraw(c); return '0';                 // TBM_CLEARSEL
      case 0x403: { const t = (c.tics || []).slice().sort((a, b) => a - b); return String(w >= 0 && w < t.length ? t[w] : -1); } // TBM_GETTIC: the tic w between the ends
      case 0x404: if (l < Number(m.min) || l > Number(m.max)) return '0'; (c.tics = c.tics || []).push(l); tbDraw(c); return '1'; // TBM_SETTIC
      case 0x409: c.tics = []; tbDraw(c); return '0';                                  // TBM_CLEARTICS
      case 0x414: c.freq = w; tbTics(c); tbDraw(c); return '0';                        // TBM_SETTICFREQ: of use only with AUTOTICKS
      case 0x410: return String(c.style.none ? 0 : 2 + (c.tics || []).length);         // TBM_GETNUMTICS
    }
    if (c.kind === 'UPDOWN') switch (msg) {
      case 0x471: { const old = c.pos; udSet(dlg, c, l); return String(old); }         // UDM_SETPOS32
      case 0x472: return String(c.pos);                                                // UDM_GETPOS32
      case 0x46F: c.min = Math.min(w, l); c.max = Math.max(w, l); udSet(dlg, c, c.pos); return '0'; // UDM_SETRANGE32
      case 0x46E: return '10';                                                         // UDM_GETBASE
      case 0x46D: return '10';                                                         // UDM_SETBASE
    }
    if (c.kind === 'TAB') switch (msg) {
      case 0x1304: return String(c.tabs.length);                                       // TCM_GETITEMCOUNT
      case 0x130B: return String(c.cur);                                               // TCM_GETCURSEL
      case 0x130C: { const old = c.cur; if (w >= 0 && w < c.tabs.length) { c.cur = w; tabRender(c); } return String(old); } // TCM_SETCURSEL
      case 0x1308: if (w < 0 || w >= c.tabs.length) return '0'; c.tabs.splice(w, 1); if (c.cur >= c.tabs.length) c.cur = c.tabs.length - 1; tabRender(c); return '1'; // TCM_DELETEITEM
      case 0x1309: c.tabs = []; c.cur = -1; tabRender(c); return '1';                  // TCM_DELETEALLITEMS
      case 0x132F: return String(c.cur);                                               // TCM_GETCURFOCUS
      case 0x1330: if (w >= 0 && w < c.tabs.length && w !== c.cur) { note(dlg, c, 'SELCHANGING', ''); c.cur = w; tabRender(c); note(dlg, c, 'SELCHANGE', ''); } return '0'; // TCM_SETCURFOCUS: with the two notices, as Windows
      case 0x132C: return '1';                                                         // TCM_GETROWCOUNT
      case 0x1331: { const old = c.minTab == null ? -1 : c.minTab; c.minTab = l < 0 ? null : l; tabRender(c); return String(old); }   // TCM_SETMINTABWIDTH: the width before
    }
    ood.log.push('msg ' + c.kind + ' 0x' + msg.toString(16));
    return '0';
  };
  const bgr = (v) => 'rgb(' + (v & 255) + ',' + ((v >> 8) & 255) + ',' + ((v >> 16) & 255) + ')';

  /* ---- operations that carry text, and window operations ---------------- */
  /* ---- Drawing (GDI) ----
     A device context is a canvas laid over the dialog's client area or over one control.
     It takes no pointer events, so the control under it still works.  Rexx keeps the state
     of a DC (pen, brush, font, colours); every call brings what it needs:
       style = stroke, width, dash, fill, font, textColour, bkMode (O|T), bkColour, align words */
  function gdiCanvas(dlg, c, el) {
    const id = c ? c.id : 0;
    dlg.gdi = dlg.gdi || new Map();
    let cv = dlg.gdi.get(id);
    let left = 0, top = 0, w = dlg.client.clientWidth, h = dlg.client.clientHeight;
    if (c) {
      left = 0; top = 0;
      for (let n = el; n && n !== dlg.client; n = n.offsetParent) { left += n.offsetLeft; top += n.offsetTop; }
      w = el.offsetWidth; h = el.offsetHeight;
    }
    if (!cv) {
      cv = D.createElement('canvas'); cv.className = 'ood-gdi';
      cv.style.cssText = 'position:absolute;pointer-events:none;z-index:5';
      dlg.client.appendChild(cv); dlg.gdi.set(id, cv);
    }
    if (cv.width !== w || cv.height !== h) { cv.width = Math.max(1, w); cv.height = Math.max(1, h); }
    cv.style.left = left + 'px'; cv.style.top = top + 'px';
    return cv;
  }
  /* Drawing is double buffered (v0.39.0).  Every call draws on the canvas's back buffer, an
     off-screen copy; the canvas on the page shows it only when the program says a paint is
     done (gdiShow: at freeDC, after each event, at a sleep) or, if a paint goes on longer than
     SHOW_AFTER ms, then, so a long paint is still seen to progress.  Before, each batch of
     calls was shown as it came, so an erase could be seen before what was drawn over it.
     Reads (getPixel, flood, scroll) read the back buffer: what was drawn, shown or not. */
  const SHOW_AFTER = 250;
  const gdiPending = new Set();
  let gdiTimer = null;
  function gdiBack(cv) {
    let b = cv.back;
    if (!b) { b = cv.back = D.createElement('canvas'); b.width = cv.width; b.height = cv.height; }
    else if (b.width !== cv.width || b.height !== cv.height) { b.width = cv.width; b.height = cv.height; }   // (resized: both are cleared, as the canvas was)
    return b;
  }
  function gdiShowOne(cv) {
    if (!cv.back) return;
    const f = cv.getContext('2d');
    f.clearRect(0, 0, cv.width, cv.height); f.drawImage(cv.back, 0, 0);
  }
  function gdiShowAll() {
    if (gdiTimer !== null) { clearTimeout(gdiTimer); gdiTimer = null; }
    let n = 0;
    for (const cv of gdiPending) { if (cv.isConnected) { gdiShowOne(cv); n++; } }
    gdiPending.clear();
    return n;
  }
  function gdiDrawn(cv) {                                      // the back buffer has changed: shown at the next gdiShow
    gdiPending.add(cv);
    if (gdiTimer === null) gdiTimer = setTimeout(() => { gdiTimer = null; gdiShowAll(); }, SHOW_AFTER);
  }
  function gdiHatch(kind, color) {
    const t = D.createElement('canvas'); t.width = 8; t.height = 8;
    const g = t.getContext('2d'); g.strokeStyle = color; g.lineWidth = 1; g.beginPath();
    const line = (x1, y1, x2, y2) => { g.moveTo(x1, y1); g.lineTo(x2, y2); };
    if (kind === 'HORIZONTAL' || kind === 'CROSS') line(0, 4.5, 8, 4.5);
    if (kind === 'VERTICAL' || kind === 'CROSS') line(4.5, 0, 4.5, 8);
    if (kind === 'UPDIAGONAL' || kind === 'DIAGCROSS') line(0, 8, 8, 0);
    if (kind === 'DOWNDIAGONAL' || kind === 'DIAGCROSS') line(0, 0, 8, 8);
    g.stroke();
    return t;
  }
  /* A font's ascent and descent from the alphabetic baseline (v0.43.0).  Measured from that baseline
     whatever the context's is: from the top baseline WebKit answers an ascent of 0, which the old
     "|| 10" took for no answer and doubled the height of a line of text. */
  function gdiFontBox(g) {
    const was = g.textBaseline; g.textBaseline = 'alphabetic';
    const m = g.measureText('Mg'); g.textBaseline = was;
    const a = m.fontBoundingBoxAscent, d = m.fontBoundingBoxDescent;
    return typeof a === 'number' && typeof d === 'number' && a + d > 0 ? { a, d } : { a: 10, d: 3 };
  }
  function gdiRgb(css) {                                       // a CSS colour as [r, g, b]
    const t = D.createElement('canvas'); t.width = t.height = 1;
    const g = t.getContext('2d'); g.fillStyle = css; g.fillRect(0, 0, 1, 1);
    return g.getImageData(0, 0, 1, 1).data;
  }
  function gdi(dlg, c, el, verb, v, st) {
    const front = gdiCanvas(dlg, c, el), cv = gdiBack(front), g = cv.getContext('2d', { willReadFrequently: true });
    if (verb !== 'extent' && verb !== 'size' && verb !== 'getPixel') gdiDrawn(front);
    const n = (i) => Number(v[i]) || 0;
    const [stroke, width, dash, fill, font, textColor, bkMode, bkColor, align] = st;
    const lw = Math.max(1, Number(width) || 1);
    const pen = () => {
      g.strokeStyle = stroke || '#000'; g.lineWidth = lw; g.lineCap = 'round'; g.lineJoin = 'round';
      const u = lw; g.setLineDash({ DASH: [6 * u, 3 * u], DOT: [u, 2 * u], DASHDOT: [6 * u, 3 * u, u, 3 * u], DASHDOTDOT: [6 * u, 3 * u, u, 3 * u, u, 3 * u] }[dash] || []);
    };
    const brush = () => {
      if (!fill) return false;
      if (fill.startsWith('hatch:')) { const [, kind, color] = fill.split(':'); g.fillStyle = g.createPattern(gdiHatch(kind, color), 'repeat'); }
      else g.fillStyle = fill;
      return true;
    };
    const o = (lw % 2) ? 0.5 : 0;                              // odd widths on the pixel grid
    switch (verb) {
      case 'line': if (dash === 'NULL') return '1'; pen(); g.beginPath(); g.moveTo(n(0) + o, n(1) + o); g.lineTo(n(2) + o, n(3) + o); g.stroke(); return '1';
      case 'rect': {
        const x = Math.min(n(0), n(2)), y = Math.min(n(1), n(3)), w = Math.abs(n(2) - n(0)), h = Math.abs(n(3) - n(1));
        if (v[4] === '1' && brush()) g.fillRect(x, y, w, h);
        if (dash !== 'NULL') { pen(); g.strokeRect(x + o, y + o, w, h); }
        return '1'; }
      case 'arc': {                                            // Arc() and Pie(): counter-clockwise from the start radial to the end radial
        const cx = (n(0) + n(2)) / 2, cy = (n(1) + n(3)) / 2, rx = Math.abs(n(2) - n(0)) / 2, ry = Math.abs(n(3) - n(1)) / 2;
        if (rx <= 0 || ry <= 0) return '0';
        const whole = (n(4) === n(6) && n(5) === n(7));
        const ang = (x, y) => Math.atan2((y - cy) / ry, (x - cx) / rx);
        const a1 = whole ? 0 : ang(n(4), n(5)), a2 = whole ? 2 * Math.PI : ang(n(6), n(7));
        const ccw = !whole && v[9] !== 'CLOCKWISE';
        g.beginPath();
        if (v[8] === '1' && !whole) g.moveTo(cx, cy);
        g.ellipse(cx, cy, rx, ry, 0, a1, a2, ccw);
        if (v[8] === '1') { g.closePath(); if (brush()) g.fill(); }
        if (dash !== 'NULL') { pen(); g.stroke(); }
        return '1'; }
      case 'angleArc': {                                       // x, y, radius, start and sweep in degrees, counter-clockwise; fromX fromY
        const a1 = -n(3) * Math.PI / 180, a2 = -(n(3) + n(4)) * Math.PI / 180;
        pen(); g.beginPath();
        if (v[5] !== '') g.moveTo(n(5), n(6));
        g.arc(n(0), n(1), Math.max(0, n(2)), a1, a2, n(4) > 0); g.stroke();
        return Math.round(n(0) + n(2) * Math.cos(a2)) + ' ' + Math.round(n(1) + n(2) * Math.sin(a2)); }
      case 'pixel': g.fillStyle = v[2]; g.fillRect(n(0), n(1), 1, 1); return '1';
      case 'getPixel': { if (n(0) < 0 || n(1) < 0 || n(0) >= cv.width || n(1) >= cv.height) return '-1';
        const d = g.getImageData(n(0), n(1), 1, 1).data; return d[3] === 0 ? '-1' : String(d[0] + d[1] * 256 + d[2] * 65536); }
      case 'fillRect': if (brush()) g.fillRect(Math.min(n(0), n(2)), Math.min(n(1), n(3)), Math.abs(n(2) - n(0)), Math.abs(n(3) - n(1))); return '1';
      case 'clear': if (v[0] === '') g.clearRect(0, 0, cv.width, cv.height); else g.clearRect(Math.min(n(0), n(2)), Math.min(n(1), n(3)), Math.abs(n(2) - n(0)), Math.abs(n(3) - n(1))); return '1';
      case 'extent': { g.font = font || getComputedStyle(dlg.client).font; const m = g.measureText(v[0]), fb = gdiFontBox(g);
        return Math.ceil(m.width) + ' ' + Math.ceil(fb.a + fb.d); }
      case 'text': {
        g.font = font || getComputedStyle(dlg.client).font;
        const words = ' ' + (align || '') + ' ';
        g.textAlign = words.includes(' CENTER ') ? 'center' : words.includes(' RIGHT ') ? 'right' : 'left';
        const base = words.includes(' BASELINE ') ? 'alphabetic' : words.includes(' BOTTOM ') ? 'bottom' : 'top';
        const lines = String(v[2]).split('\n');
        const fb = gdiFontBox(g), lh = Math.ceil(fb.a + fb.d);
        /* The top and bottom baselines (v0.43.0): Chromium and Firefox take them from the em square, WebKit
           from the font's ascent and descent, which puts its text up to 2 px lower or higher.  Where the
           engine's is the font's (the measure from that baseline is 0), the text is drawn from the
           alphabetic baseline at the em square's place. */
        g.textBaseline = base; let dy = 0;
        if (base !== 'alphabetic') {
          const mb = g.measureText('Mg'), px = Number((/([\d.]+)px/.exec(g.font) || [])[1]) || fb.a + fb.d;
          if (base === 'top' && mb.fontBoundingBoxAscent === 0) { g.textBaseline = 'alphabetic'; dy = px * fb.a / (fb.a + fb.d); }
          if (base === 'bottom' && mb.fontBoundingBoxDescent === 0) { g.textBaseline = 'alphabetic'; dy = -px * fb.d / (fb.a + fb.d); }
        }
        lines.forEach((t, i) => {
          const y = n(1) + i * lh;
          if (bkMode === 'O') {
            const w = g.measureText(t).width;
            const x0 = g.textAlign === 'center' ? n(0) - w / 2 : g.textAlign === 'right' ? n(0) - w : n(0);
            const y0 = base === 'alphabetic' ? y - fb.a : base === 'bottom' ? y - lh : y;
            g.fillStyle = bkColor || '#fff'; g.fillRect(x0, y0, w, lh);
          }
          g.fillStyle = textColor || '#000'; g.fillText(t, n(0), y + dy);
        });
        return '1'; }
      case 'flood': {                                          // FloodFill(): from x, y out to the border colour
        const x0 = Math.round(n(0)), y0 = Math.round(n(1)), W = cv.width, H = cv.height;
        if (x0 < 0 || y0 < 0 || x0 >= W || y0 >= H || !fill) return '0';
        const img = g.getImageData(0, 0, W, H), px = img.data;
        const bc = gdiRgb(v[2]), fc = gdiRgb(fill.startsWith('hatch:') ? fill.split(':')[2] : fill);
        const near = (i, col) => px[i + 3] > 40 && Math.abs(px[i] - col[0]) + Math.abs(px[i + 1] - col[1]) + Math.abs(px[i + 2] - col[2]) < 150;
        const seen = new Uint8Array(W * H), stack = [x0 + y0 * W];
        while (stack.length) {
          const p = stack.pop();
          if (seen[p]) continue;
          seen[p] = 1;
          const i = p * 4;
          if (near(i, bc)) continue;                           // the border stops the fill
          px[i] = fc[0]; px[i + 1] = fc[1]; px[i + 2] = fc[2]; px[i + 3] = 255;
          const x = p % W;
          if (x > 0) stack.push(p - 1);
          if (x < W - 1) stack.push(p + 1);
          if (p >= W) stack.push(p - W);
          if (p < W * (H - 1)) stack.push(p + W);
        }
        g.putImageData(img, 0, 0);
        return '1'; }
      case 'ownerDraw': if (c) (c.textEl || c.main || el).style.color = 'transparent'; return '1';   // the program draws it: no text of its own
      case 'image': {                                          // BitBlt(): key, x, y, xSource, ySource, width, height (0: all of it)
        const url = ood.images.get(v[0]); if (!url) return '0';
        ood.imgEls = ood.imgEls || new Map();
        let img = ood.imgEls.get(v[0]);
        if (!img) { img = new Image(); img.src = url; ood.imgEls.set(v[0], img); }
        const put = () => {
          const w = n(5) || img.naturalWidth, h = n(6) || img.naturalHeight;
          const sw = Math.min(w, img.naturalWidth - n(3)), sh = Math.min(h, img.naturalHeight - n(4));
          if (sw > 0 && sh > 0) g.drawImage(img, n(3), n(4), sw, sh, n(1), n(2), sw, sh);
          gdiDrawn(front);
        };
        if (img.complete && img.naturalWidth) put(); else img.addEventListener('load', put, { once: true });   // not decoded yet: drawn when it is
        return '1'; }
      case 'scroll': {                                         // ScrollWindow(): what is drawn moves by dx, dy
        const dx = Math.round(n(0)), dy = Math.round(n(1));    // then left, top, right, bottom of the part that moves (all of it without)
        const l = v[2] === undefined || v[2] === '' ? 0 : Math.max(0, n(2)), t = v[2] === undefined || v[2] === '' ? 0 : Math.max(0, n(3));
        const r = v[2] === undefined || v[2] === '' ? cv.width : Math.min(cv.width, n(4)), b2 = v[2] === undefined || v[2] === '' ? cv.height : Math.min(cv.height, n(5));
        const w = r - l, h = b2 - t;
        if (w <= 0 || h <= 0) return '1';
        const img = g.getImageData(l, t, w, h);
        g.clearRect(l, t, w, h);
        const ax = Math.abs(dx), ay = Math.abs(dy);
        if (ax < w && ay < h) g.putImageData(img, l + dx, t + dy, dx < 0 ? ax : 0, dy < 0 ? ay : 0, w - ax, h - ay);   // what leaves the part is cut off
        return '1'; }
      case 'size': return cv.width + ' ' + cv.height;
    }
    return '';
  }

  /* ---- Tool tips ----
     A ToolTip is not a control of the page: it is a set of tools kept by its dialog under the
     tool tip's ID, and one floating box.  A tool is a control, a rectangle of a window, or a
     whole window; its text is fixed, or asked from the program each time (text null).
       op(key, ttId, 'tip.add', JSON {key, host, rect|null, text|null})
     The page decides when a tip is due (the pointer rests on a tool).  Then:
       fixed text:  the box is shown, and ('TT', ttId, 'SHOW', toolKey) is sent
       asked text:  ('TT', ttId, 'NEEDTEXT', toolKey) is sent; the program answers tip.show
     ('TT', ttId, 'POP', toolKey) is sent when the box goes.  For a tool the program manages
     itself, ('TT', ttId, 'RELAY', toolKey + SEP + x + SEP + y) is sent for each pointer move over a
     window named by op(key, ttId, 'tip.relay', hostId, '1').  tip.pop ends the tip; if the
     pointer is still on the tool, the tip is due again after the delay.
     A tree-view asks for the text of the item under the pointer with its GETINFOTIP notification. */
  const tipBox = { el: null, dlg: null, tt: null, tool: null, shown: false, x: 0, y: 0 };
  function tipEl() {
    if (!tipBox.el) { tipBox.el = D.createElement('div'); tipBox.el.className = 'ood-tip'; tipBox.el.hidden = true; D.body.appendChild(tipBox.el); }
    return tipBox.el;
  }
  function tipSet(dlg, ttId) {
    dlg.tips = dlg.tips || new Map();
    if (!dlg.tips.has(ttId)) dlg.tips.set(ttId, { id: ttId, tools: [], delay: 500, maxWidth: 0, title: '', active: true, events: '', hosts: new Set(), relayHosts: new Set(), rearm: null, rearmHost: -1 });
    return dlg.tips.get(ttId);
  }
  function tipHide(silent) {
    if (tipBox.shown) {
      tipBox.shown = false; tipEl().hidden = true;
      if (!silent && tipBox.tt && tipBox.tt.events.includes('POP') && ood.dialogs.has(tipBox.dlg.key)) fire(tipBox.dlg.key, 'TT', tipBox.tt.id, 'POP', tipBox.tool ? tipBox.tool.key : '');
    }
    tipBox.tool = null;
  }
  function tipDisplay(dlg, tt, tool, text) {
    if (text === '' || !tt.active) return;
    const el = tipEl(); el.textContent = '';
    if (tt.title) { const b = D.createElement('b'); b.textContent = tt.title; el.appendChild(b); }
    const body = D.createElement('div'); body.textContent = text; el.appendChild(body);
    el.style.background = tt.bk || ''; el.style.color = tt.fg || '';
    el.style.padding = tt.margin ? tt.margin.map((v, k) => (v + (k % 2 ? 3 : 7)) + 'px').join(' ') : '';   // margin "t r b l" on top of the usual padding
    el.style.maxWidth = tt.maxWidth > 0 ? tt.maxWidth + 'px' : '';
    el.style.whiteSpace = tt.maxWidth > 0 || text.includes('\n') ? 'pre-wrap' : 'nowrap';
    el.hidden = false;
    el.style.left = Math.min(tipBox.x + 12, W.innerWidth - el.offsetWidth - 4) + 'px';
    el.style.top = Math.min(tipBox.y + 20, W.innerHeight - el.offsetHeight - 4) + 'px';
    tipBox.shown = true; tipBox.dlg = dlg; tipBox.tt = tt; tipBox.tool = tool;
    if (tt.events.includes('SHOW')) fire(dlg.key, 'TT', tt.id, 'SHOW', tool ? tool.key : '');
  }
  function tipDue(dlg, tt, tool) {
    tipBox.dlg = dlg; tipBox.tt = tt; tipBox.tool = tool;
    if (tool.text !== null) tipDisplay(dlg, tt, tool, tool.text);
    else fire(dlg.key, 'TT', tt.id, 'NEEDTEXT', tool.key);
  }
  function tipHost(dlg, tt, hostId) {                         // watch one window (a control, or 0 the dialog) for this tool tip
    if (tt.hosts.has(hostId)) return;
    tt.hosts.add(hostId);
    const hc = hostId ? dlg.ctrls.get(hostId) : null, host = hc ? hc.el : dlg.client;
    if (!host) return;
    let current = null, timer = 0;                             // (each window has its own timer: a tip of another window is not this one's to end)
    const arm = (tool) => { clearTimeout(timer); timer = setTimeout(() => { timer = 0; if (ood.dialogs.has(dlg.key) && current === tool) tipDue(dlg, tt, tool); }, tt.delay); };
    const leave = () => { clearTimeout(timer); timer = 0; if (current && tipBox.tool === current) tipHide(); current = null; if (tt.rearm && tt.rearmHost === hostId) tt.rearm = null; };
    host.addEventListener('pointermove', (e) => {
      const r = host.getBoundingClientRect(), x = e.clientX - r.left - host.clientLeft, y = e.clientY - r.top - host.clientTop;
      if (!hostId && e.target !== host && e.target.closest('.ood-c')) { leave(); return; }   // over a control: not the dialog's own area
      tipBox.x = e.clientX; tipBox.y = e.clientY;
      const tool = tt.tools.find((t) => t.host === hostId && (!t.rect || (x >= t.rect[0] && x < t.rect[2] && y >= t.rect[1] && y < t.rect[3]))) || null;
      if (tool && (tool.relay || tt.relayHosts.has(hostId))) fire(dlg.key, 'TT', tt.id, 'RELAY', tool.key + SEP + Math.round(x) + SEP + Math.round(y));
      if (tool === current) return;
      leave(); current = tool;
      if (tool && tt.active) { arm(tool); tt.rearm = () => { if (current === tool && tt.active) arm(tool); }; tt.rearmHost = hostId; }   // (pop, with the pointer still on the tool: the tip comes again)
    });
    host.addEventListener('pointerleave', leave);
    host.addEventListener('pointerdown', () => { clearTimeout(timer); timer = 0; if (current && tipBox.tool === current) tipHide(); });
  }
  function tipTree(dlg, c) {                                   // a tree-view's or list-view's own tips: the text of an item is asked with GETINFOTIP
    if (c.infoTips) return;
    c.infoTips = true;
    const tt = tipSet(dlg, 60000 + c.id);
    let current = '', timer = 0;
    const tool = { key: (c.kind === 'LISTVIEW' ? 'lv' : 'tv') + c.id, host: c.id, rect: null, text: null };
    const leave = () => { clearTimeout(timer); timer = 0; if (tipBox.tool === tool) tipHide(); current = ''; };
    c.el.addEventListener('pointermove', (e) => {
      let h = '';
      if (c.kind === 'LISTVIEW') { const tr = e.target.closest ? e.target.closest('tbody tr') : null; h = tr ? String(tr.sectionRowIndex) : ''; }   // a row index
      else { const row = e.target.closest ? e.target.closest('.ood-tvrow') : null; h = row ? row.dataset.h : ''; }
      tipBox.x = e.clientX; tipBox.y = e.clientY;
      if (h === current) return;
      leave(); current = h;
      if (!h || !dlg.subs.has(c.id + '.GETINFOTIP')) return;
      timer = setTimeout(() => { timer = 0; if (!ood.dialogs.has(dlg.key) || current !== h) return;
        tipBox.dlg = dlg; tipBox.tt = tt; tipBox.tool = tool;
        note(dlg, c, 'GETINFOTIP', h); }, tt.delay);
    });
    c.el.addEventListener('pointerleave', leave);
    c.el.addEventListener('pointerdown', leave);
  }
  function tipOp(dlg, ttId, name, a, b) {
    const tt = tipSet(dlg, ttId);
    switch (name) {
      case 'add': { const t = JSON.parse(String(a)); tt.tools = tt.tools.filter((x) => x.key !== t.key); tt.tools.push(t); tipHost(dlg, tt, t.host);
        const hc = t.host ? dlg.ctrls.get(t.host) : null; if (hc) hc.el.removeAttribute('title'); return '1'; }
      case 'del': tt.tools = tt.tools.filter((x) => x.key !== String(a)); return '1';
      case 'text': { const t = tt.tools.find((x) => x.key === String(a)); if (!t) return '0'; t.text = b === SEP ? null : String(b); return '1'; }
      case 'relay': if (b === '1') tt.relayHosts.add(Number(a)); else tt.relayHosts.delete(Number(a)); return '1';   // the pointer's moves over this window go to the program
      case 'count': return String(tt.tools.length);
      case 'delay': tt.delay = Math.max(0, Number(a) || 0); return '1';
      case 'maxWidth': { const old = tt.maxWidth; tt.maxWidth = Number(a) || 0; return String(old || -1); }
      case 'title': tt.title = String(a); return '1';
      case 'active': tt.active = (a === '1'); if (!tt.active && tipBox.tt === tt) tipHide(); return '1';
      case 'events': tt.events = String(a); return '1';
      case 'show': if (tipBox.tt === tt && tipBox.tool) tipDisplay(dlg, tt, tipBox.tool, String(a)); return '1';   // the answer to NEEDTEXT or GETINFOTIP
      case 'pos': { const el = tipEl(); el.style.left = Number(a) + 'px'; el.style.top = Number(b) + 'px'; return '1'; }
      case 'pop': if (tipBox.tt === tt) tipHide(); if (tt.rearm) tt.rearm(); return '1';
      case 'shown': return tipBox.shown && tipBox.tt === tt ? (tipBox.tool ? tipBox.tool.key : '') + SEP + tipEl().textContent : '';
      case 'tree': { const c = dlg.ctrls.get(Number(a)); if (!c) return '0'; tipTree(dlg, c); return '1'; }
      case 'colors': tt.bk = String(a); tt.fg = String(b); return '1';                // CSS colours, '' for the usual ones
      case 'margin': { const v = String(a).split(' ').map(Number); tt.margin = v.some((x) => x) ? [v[1], v[2], v[3], v[0]] : null; return '1'; }   // "left top right bottom" in pixels
      case 'toolRect': { const t = tt.tools.find((x) => x.key === String(a)); if (!t) return '0'; t.rect = String(b).split(' ').map(Number); return '1'; }
      case 'measure': {                                        // the size the tip of this text takes: "w h"
        const el = D.createElement('div'); el.className = 'ood-tip'; el.style.visibility = 'hidden'; el.style.left = '0'; el.style.top = '0';
        el.style.padding = tt.margin ? tt.margin.map((v, k) => (v + (k % 2 ? 3 : 7)) + 'px').join(' ') : '';
        if (tt.title) { const t2 = D.createElement('b'); t2.textContent = tt.title; el.appendChild(t2); }
        const body = D.createElement('div'); body.textContent = String(a); el.appendChild(body);
        el.style.maxWidth = tt.maxWidth > 0 ? tt.maxWidth + 'px' : ''; el.style.whiteSpace = tt.maxWidth > 0 || String(a).includes('\n') ? 'pre-wrap' : 'nowrap';
        D.body.appendChild(el); const w = el.offsetWidth, h = el.offsetHeight; el.remove(); return w + ' ' + h; }
    }
    return '';
  }

  /* ---- The mouse ----
     mouseSub connects one Windows mouse event of a dialog (id 0) or a control.  The event
     goes to Rexx as ('MOUSE', id, NAME, "state x y delta"): state is the words of
     getMouseArgs() joined with commas, x and y are in the window's client area (in the
     page for MOUSEWHEEL, as Windows gives the screen), delta is the wheel's +-120. */
  const mouse = { x: 0, y: 0, buttons: 0, capture: null, cursor: '' };
  D.addEventListener('pointermove', (e) => { mouse.x = Math.round(e.clientX); mouse.y = Math.round(e.clientY); mouse.buttons = e.buttons; }, true);
  D.addEventListener('pointerdown', (e) => { mouse.buttons = e.buttons; }, true);
  D.addEventListener('pointerup', (e) => { mouse.buttons = e.buttons; }, true);
  function mouseState(e) {
    const w = [];
    if (e.ctrlKey) w.push('Control');
    if (e.buttons & 1) w.push('lButton');
    if (e.buttons & 4) w.push('mButton');
    if (e.buttons & 2) w.push('rButton');
    if (e.shiftKey) w.push('Shift');
    return w.length ? w.join(',') : 'None';
  }
  function mouseFire(dlg, id, host, name, e, delta) {
    const r = host.getBoundingClientRect();
    const sx = host.offsetWidth ? r.width / host.offsetWidth : 1, sy = host.offsetHeight ? r.height / host.offsetHeight : 1;   // a dialog scaled to fit
    const x = name === 'MOUSEWHEEL' ? Math.round(e.clientX) : Math.round((e.clientX - r.left) / (sx || 1));
    const y = name === 'MOUSEWHEEL' ? Math.round(e.clientY) : Math.round((e.clientY - r.top) / (sy || 1));
    fire(dlg.key, 'MOUSE', id, name, mouseState(e) + ' ' + x + ' ' + y + ' ' + (delta || 0));
  }
  function mouseSub(dlg, c, el, name) {
    const id = c ? c.id : 0, host = c ? el : dlg.client;
    dlg.mouseSubs = dlg.mouseSubs || new Set();
    const tag = id + '.' + name;
    if (dlg.mouseSubs.has(tag)) return '1';
    dlg.mouseSubs.add(tag);
    const mine = (e) => !mouse.capture || mouse.capture.host === host;     // a captured mouse belongs to the capturing window
    const button = { L: 0, M: 1, R: 2 }[name[0]];
    const on = (type, f) => host.addEventListener(type, (e) => { if (mine(e)) f(e); });
    if (name === 'MOUSEMOVE') {
      /* Moves are thinned to one in 30 ms.
         - A move whose buttons differ from the last one sent is never dropped (v0.43.0): a pointer that
           hovers to a place, presses and moves on within 30 ms had its first move with the button down
           dropped, and a fast drag was seen as a click.
         - A move that is held back is not lost (v0.43.1): it is sent when its 30 ms are up, or at once
           before the next button event, unless a newer move replaced it.  So the program always hears
           of the place the pointer stopped at, and hears of it before the button's release.  Until then
           the last move of a quick drag could be dropped, and a program that places things in its
           MOUSEMOVE handler left them short of the release (found by the designer chat on WebKit). */
      const mv = { last: 0, buttons: -1, held: null, timer: 0 };
      const sendMove = (e) => { mv.last = performance.now(); mv.buttons = e.buttons; mouseFire(dlg, id, host, name, e); };
      const flush = () => { const e = mv.held; if (!e) return; mv.held = null; clearTimeout(mv.timer); if (host.isConnected) sendMove(e); };
      on('pointermove', (e) => {
        const wait = 30 - (performance.now() - mv.last);
        if (wait > 0 && e.buttons === mv.buttons) {
          if (!mv.held) mv.timer = setTimeout(flush, wait);
          mv.held = e; return;
        }
        mv.held = null; clearTimeout(mv.timer); sendMove(e);
      });
      host.addEventListener('pointerdown', flush, true); host.addEventListener('pointerup', flush, true);
      (dlg.mouseFlush = dlg.mouseFlush || []).push(flush);
    }
    else if (name === 'MOUSEWHEEL') host.addEventListener('wheel', (e) => { e.preventDefault(); e.stopPropagation(); mouseFire(dlg, id, host, name, e, e.deltaY < 0 ? 120 : -120); }, { passive: false });   // the program scrolls, not the browser
    else if (name === 'MOUSELEAVE') on('pointerleave', (e) => mouseFire(dlg, id, host, name, e));
    else if (name === 'MOUSEHOVER') { let t = 0; on('pointerenter', (e) => { clearTimeout(t); t = setTimeout(() => mouseFire(dlg, id, host, name, e), 400); }); host.addEventListener('pointerleave', () => clearTimeout(t)); }
    else if (/BUTTONDOWN$/.test(name)) on('pointerdown', (e) => { if (e.button === button) mouseFire(dlg, id, host, name, e); });
    else if (/BUTTONUP$/.test(name)) on('pointerup', (e) => { if (e.button === button) mouseFire(dlg, id, host, name, e); });
    else if (/BUTTONDBLCLK$/.test(name)) on(button === 0 ? 'dblclick' : 'auxclick', (e) => { if (e.button === button && (button === 0 || e.detail === 2)) mouseFire(dlg, id, host, name, e); });
    else return '0';
    return '1';
  }
  // While a window has captured the mouse, moves and button releases anywhere on the page are its own.
  for (const [type, names] of [['pointermove', ['MOUSEMOVE']], ['pointerup', ['LBUTTONUP', 'MBUTTONUP', 'RBUTTONUP']]]) {
    D.addEventListener(type, (e) => {
      const cap = mouse.capture;
      if (!cap || cap.host.contains(e.target)) return;
      const name = type === 'pointermove' ? names[0] : names[e.button] || names[0];
      for (const f of cap.dlg.mouseFlush || []) f();     // a move held back inside the window comes first
      if (cap.dlg.mouseSubs && cap.dlg.mouseSubs.has(cap.id + '.' + name)) mouseFire(cap.dlg, cap.id, cap.host, name, e);
    }, true);
  }
  function mouseOp(dlg, c, el, verb, a) {
    const host = c ? el : dlg.client, id = c ? c.id : 0;
    switch (verb) {
      case 'capture': { const old = mouse.capture; mouse.capture = { dlg, id, host }; return old ? old.dlg.key + ' ' + old.id : ''; }
      case 'release': { const old = mouse.capture; mouse.capture = null; return old ? old.dlg.key + ' ' + old.id : ''; }
      case 'getCapture': return mouse.capture ? mouse.capture.dlg.key + ' ' + mouse.capture.id : '';
      case 'state': return mouse.x + ' ' + mouse.y + ' ' + mouse.buttons;
      case 'cursor': {                                         // a CSS cursor name, or the key of a cursor file known to the page
        const old = mouse.cursor; mouse.cursor = String(a);
        const url = ood.images.get(String(a));
        D.body.style.cursor = url ? 'url("' + url + '"), auto' : String(a);
        for (const d of ood.dialogs.values()) d.el.style.cursor = D.body.style.cursor;
        return old; }
    }
    return '';
  }

  /* ---- Files dropped from the desktop (v0.38.0; an addition: upstream has no file drop) ----
     A dialog connected with connectDropFiles has '0.DROPFILES' among its subs.  Files held over
     the page go to the innermost such dialog under the pointer; over any other part of the page
     they are refused, so the browser does not open them in place of the page.  On a drop the
     files' bytes are read and kept as drop n; the dialog gets ('DROP', id, n, "x y count"),
     x y in its client area, id the innermost control under the point (0: none).  The native
     layer then takes each file with dropName, dropSize and dropFile (base64, a piece at a
     time) and ends with dropFree. */
  ood.drops = new Map(); let dropSeq = 0;
  function dropTarget(e) {
    let best = null;
    for (const d of ood.dialogs.values())
      if (d.subs.has('0.DROPFILES') && d.el.contains(e.target) && (!best || best.el.contains(d.el))) best = d;
    return best;
  }
  const hasFiles = (e) => e.dataTransfer && Array.from(e.dataTransfer.types || []).includes('Files');
  D.addEventListener('dragover', (e) => {
    if (!hasFiles(e)) return;
    e.preventDefault();
    e.dataTransfer.dropEffect = dropTarget(e) ? 'copy' : 'none';
  });
  D.addEventListener('drop', (e) => {
    if (!hasFiles(e)) return;
    e.preventDefault();
    const dlg = dropTarget(e); if (!dlg) return;
    const r = dlg.client.getBoundingClientRect();
    const sx = dlg.client.offsetWidth ? r.width / dlg.client.offsetWidth : 1, sy = dlg.client.offsetHeight ? r.height / dlg.client.offsetHeight : 1;
    const x = Math.round((e.clientX - r.left) / (sx || 1)), y = Math.round((e.clientY - r.top) / (sy || 1));
    let id = 0, deepest = null;
    for (const c of dlg.ctrls.values())
      if (c.el && c.el.contains(e.target) && (!deepest || deepest.contains(c.el))) { deepest = c.el; id = c.id; }
    const files = Array.from(e.dataTransfer.files);
    Promise.all(files.map((f) => f.arrayBuffer().then((b) => ({ name: f.name, bytes: new Uint8Array(b) }), () => null)))   // (a folder cannot be read: it is left out)
      .then((got) => {
        got = got.filter((f) => f); if (!got.length) return;
        const n = ++dropSeq; ood.drops.set(n, got);
        fire(dlg.key, 'DROP', id, n, x + ' ' + y + ' ' + got.length);
      });
  });
  ood.dropName = (n, i) => { const f = (ood.drops.get(Number(n)) || [])[Number(i)]; return f ? f.name : ''; };
  ood.dropSize = (n, i) => { const f = (ood.drops.get(Number(n)) || [])[Number(i)]; return f ? String(f.bytes.length) : '0'; };
  ood.dropFile = (n, i, at, len) => {
    const f = (ood.drops.get(Number(n)) || [])[Number(i)]; if (!f) return '';
    const part = f.bytes.subarray(Number(at), Number(at) + Number(len));
    let bin = ''; for (let k = 0; k < part.length; k += 32768) bin += String.fromCharCode.apply(null, part.subarray(k, k + 32768));
    return btoa(bin);
  };
  ood.dropFree = (n) => { ood.drops.delete(Number(n)); return '1'; };

  /* gdiBatch(calls): drawing calls queued by the native layer, in order.  Calls are
     separated by \x1e; the fields of one call (key, id, verb, values, style) by \x1d.  Each is
     done as op(key, id, 'gdi', verb, values, style); a call to a dialog that has gone is
     skipped. */
  ood.typeof = function (name) { return typeof ood[String(name)]; };   // (lets the native layer ask what this renderer has)
  ood.gdiShow = function () { return String(gdiShowAll()); };   // (v0.39.0) what was drawn appears, every canvas in one step
  ood.gdiBatch = function (batch) {
    let n = 0;
    for (const call of String(batch).split('\x1e')) {
      const f = call.split('\x1d'); if (f.length < 5) continue;
      if (!ood.dialogs.has(Number(f[0]))) continue;
      ood.op(Number(f[0]), Number(f[1]), 'gdi', f[2], f[3], f[4]); n++;
    }
    return String(n);
  };
  ood.op = function (key, id, name, a, b, c2) {
    const dlg = ood.dialogs.get(Number(key)); if (!dlg) return '';
    id = Number(id);
    if (name.startsWith('tip.')) return tipOp(dlg, id, name.slice(4), a, b);   // (a tool tip's ID is not a control's)
    const c = id === 0 ? null : dlg.ctrls.get(id);
    if (id !== 0 && !c) return name === 'exists' ? '0' : '';
    const el = c ? c.el : dlg.el, m = c ? c.main : dlg.el;
    switch (name) {
      case 'exists': return '1';
      case 'kind': return c.kind;
      case 'getText':
        if (!c) return dlg.capEl.textContent;
        if (c.kind === 'EDIT' || (c.kind === 'COMBO' && !c.droplist)) return m.value;
        if (c.kind === 'COMBO') return m.selectedIndex >= 0 ? m.options[m.selectedIndex].textContent : '';
        if (c.kind === 'LIST') return m.selectedIndex >= 0 ? m.options[m.selectedIndex].textContent : '';
        if (c.parts) return c.parts[0].text;
        return c.rawText != null ? c.rawText : (c.textEl || m).textContent;
      case 'setText':
        a = String(a);
        if (!c) { dlg.capEl.textContent = a; return '1'; }
        if (c.parts) { c.parts[0].text = a; stbRender(c); return '1'; }      // (WM_SETTEXT of a status bar: its first part)
        if (c.kind === 'EDIT') { m.value = a; if (m.tagName === 'TEXTAREA') { try { m.setSelectionRange(0, 0); } catch (e) { } m.scrollTop = 0; } cmd(dlg, c, 0x400); cmd(dlg, c, 0x300); return '1'; }   // (WM_SETTEXT leaves the caret at the start)   // as WM_SETTEXT: EN_UPDATE, EN_CHANGE
        if (c.kind === 'COMBO' && !c.droplist) { m.value = a; return '1'; }
        if (c.kind === 'GROUP' && !c.textEl.parentNode && a !== '') el.appendChild(c.textEl);
        c.rawText = a; label(c.textEl || m, a); if (c.kind === 'BUTTON' && c.icons) btnIcon(c); return '1';   // (the label was written anew: the button's picture goes back in)
      case 'show': el.hidden = false; if (!c) el.style.visibility = 'visible'; return '1';
      case 'hide': if (c) el.hidden = true; else el.style.visibility = 'hidden'; return '1';
      case 'isVisible': return c ? (el.hidden ? '0' : '1') : (el.style.visibility === 'hidden' ? '0' : '1');
      case 'enable': if (c) { m.disabled = (a === '0'); paintButton(c); if (c.kind === 'BUTTON' && c.icons) btnIcon(c); } else el.inert = (a === '0'); return '1';
      case 'isEnabled': return c ? (m.disabled ? '0' : '1') : (el.inert ? '0' : '1');
      case 'focus': m.focus(); return '1';
      case 'focusId': { const f = dlg.all.find((x) => x.main === D.activeElement); return f ? String(f.id) : '0'; }
      case 'tab': {
        const f = dlg.all.filter((x) => x.focusable && !x.main.disabled && !x.el.hidden && x.main.tabIndex >= 0);
        const i = f.findIndex((x) => x.main === D.activeElement);
        if (f.length) f[(i + (a === '1' ? 1 : f.length - 1)) % f.length].main.focus();
        return '1'; }
      case 'rect': { const r = el.getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom].map(Math.round).join(' '); }
      case 'gdi': return gdi(dlg, c, el, a, String(b).split(SEP), String(c2).split(SEP));
      case 'clientRect': { const e = c ? el : dlg.client, r = e.getBoundingClientRect(), k = shrink(e); return '0 0 ' + Math.round(r.width / k) + ' ' + Math.round(r.height / k); }   // the control's own pixels, also when fit() scaled its dialog
      case 'origin': { const r = dlg.client.getBoundingClientRect(); return Math.round(r.left) + ' ' + Math.round(r.top) + ' ' + shrink(dlg.client).toFixed(6); }   // and the scale, for screen2client
      case 'reposition': {                                     // DM_REPOSITION: a dialog partly off the page comes back on it
        if (c || dlg.child) return '0';
        const r = el.getBoundingClientRect(), vw = W.innerWidth, vh = W.innerHeight;
        const dx = r.right > vw ? vw - r.right : 0, dy = r.bottom > vh ? vh - r.bottom : 0;
        const nx = Math.max(0, el.offsetLeft + dx - Math.min(0, r.left + dx)), ny = Math.max(0, el.offsetTop + dy - Math.min(0, r.top + dy));
        el.style.left = nx + 'px'; el.style.top = ny + 'px'; return '0'; }
      case 'move': {
        let x = Number(a), y = Number(b);
        if (c && c.parentCtl) { x += c.parentCtl.el.offsetLeft + c.parentCtl.el.clientLeft; y += c.parentCtl.el.offsetTop + c.parentCtl.el.clientTop; }   // a child of another control: in that one's client area
        el.style.left = x + 'px'; el.style.top = y + 'px'; return '1'; }
      case 'tabStops': {                                       // the stops in pixels; the options already there are shown anew
        if (!c) return '0';
        c.tabStops = String(a).split(' ').filter(Boolean).map(Number).sort((x, y) => x - y);
        for (const op of optsOf(c)) { const shown = listTabbed(c, op.textContent); if (shown !== null) op.label = shown; else op.removeAttribute('label'); }
        return '1'; }
      case 'setParent': {                                      // SetParent(): the control is shown on, and placed in, another control
        const p = dlg.ctrls.get(Number(a)); if (!c || !p) return "0";
        c.parentCtl = p; el.style.zIndex = 6; return '1'; }
      case 'grandChild': {                                     // isGrandChild(): RETURN, ESCAPE, TAB and losing the focus go to the dialog
        if (!c || c.gc) return '1';
        c.gc = true; c.gcTab = (a === '1');
        const m2 = c.main || el;
        m2.addEventListener('keydown', (e) => {
          const key = { Enter: 'enter', Escape: 'escape', Tab: 'tab' }[e.key];
          if (!key) return;
          e.preventDefault(); e.stopPropagation();             // not the dialog's default button, not its cancel
          if (key !== 'tab' || c.gcTab) fire(dlg.key, 'GC', c.id, key);
        });
        m2.addEventListener('blur', () => { if (!el.hidden) fire(dlg.key, 'GC', c.id, 'killfocus'); });
        return '1'; }
      case 'size':
        if (c) { el.style.width = Number(a) + 'px'; if (c.kind !== 'COMBO' || c.simple) el.style.height = Number(b) + 'px'; }   // (a drop-down combo's height is that of its list)
        else { dlg.client.style.width = Number(a) + 'px'; dlg.client.style.height = Math.max(0, Number(b) - dlg.titleEl.offsetHeight) + 'px'; if (dlg.child && dlg.ra) raLayout(dlg); }   // (an embedded dialog has no observer: lay it out now)
        return '1';
      case 'sizing': {                                         // the answer to RESIZING: the dialog's rectangle "l t r b"
        if (c) return '0'; const q = String(a).split(' ').map(Number);
        el.style.left = q[0] + 'px'; el.style.top = q[1] + 'px';
        /* The client area is given the difference between the size asked for and the dialog's size now,
           and the dialog is measured again (v0.43.1): one step is not enough when the corner has been
           dragged in under the width the title bar needs, because the dialog is then wider than its
           client area plus its frame.  Until v0.43.1 one step was made, and the dialog could end
           narrower than the program asked (seen as 14 pixels on WebKit, about one run in ten). */
        for (let pass = 0; pass < 3; pass++) {
          const dw = (q[2] - q[0]) - el.offsetWidth, dh = (q[3] - q[1]) - el.offsetHeight;
          if (!dw && !dh) break;
          const cs = getComputedStyle(dlg.client);
          dlg.client.style.width = (parseFloat(cs.width) + dw) + 'px'; dlg.client.style.height = (parseFloat(cs.height) + dh) + 'px';
        }
        dlg.sizingW = el.offsetWidth; dlg.sizingH = el.offsetHeight; dlg.sizingWant = String(a);
        return '1'; }
      case 'closeBox': { const x = dlg.titleEl.querySelector('.ood-x'); if (x) { x.disabled = (a === '0'); x.style.opacity = a === '0' ? '.35' : ''; } dlg.noClose = (a === '0'); return '1'; }
      case 'top': el.style.zIndex = ++ood.z; return '1';
      case 'icons': {                                          // one of the control's image lists: a = JSON rows of [image, x, y, w, h] or '', b = NORMAL SMALL STATE
        if (!c) return '0';
        if (!c.icons) c.icons = {};
        c.icons[String(b || 'NORMAL')] = a === '' || a == null ? null : JSON.parse(String(a));
        if (c.kind === 'LISTVIEW') later(c, lvRender); else if (c.kind === 'TREEVIEW') later(c, tvRender); else if (c.kind === 'TAB') tabRender(c); else if (c.kind === 'TOOLBAR') tbRender(dlg, c); else if (c.kind === 'BUTTON') btnIcon(c);
        return '1'; }
      case 'gbAlign': if (!c || !c.textEl) return '0'; c.textEl.style.marginLeft = a === 'LEFT' ? '' : 'auto'; c.textEl.style.marginRight = a === 'RIGHT' ? '' : (a === 'CENTER' ? 'auto' : ''); return '1';   // a group box's title: LEFT CENTER RIGHT
      case 'default': {                                     // DM_SETDEFID
        const old = dlg.ctrls.get(dlg.defId); if (old && old.kind === 'BUTTON') old.main.classList.remove('ood-def');
        dlg.defId = Number(a); const nw = dlg.ctrls.get(dlg.defId); if (nw && nw.kind === 'BUTTON') nw.main.classList.add('ood-def');
        return '1'; }
      case 'color': { const t = c ? m : dlg.client; if (a !== '') t.style.background = a; if (b !== '') t.style.color = b; return '1'; }   // (a dialog's colour is its client area's)
      case 'font': if (a !== '') m.style.fontFamily = a; if (b !== '') m.style.fontSize = b; if (c2) m.style.fontWeight = c2; return '1';
      case 'textSize': {
        const s = D.createElement('span'); s.style.cssText = 'position:absolute;visibility:hidden;white-space:pre'; s.textContent = String(a);
        dlg.client.appendChild(s); const r = s.getBoundingClientRect(); s.remove();
        return Math.ceil(r.width) + ' ' + Math.ceil(r.height); }
      // edit
      case 'sel': return (m.selectionStart + 1) + ' ' + (m.selectionEnd + 1);
      case 'replaceSel': m.setRangeText(String(a), m.selectionStart, m.selectionEnd, 'end'); c.modified = true; return '1';
      case 'line': { const ls = m.value.split('\n'); return ls[Number(a) - 1] == null ? '' : ls[Number(a) - 1]; }
      case 'cue': m.placeholder = String(a); return '1';
      case 'getCue': return m.placeholder || '';
      case 'sb.range': m.min = Number(a); m.max = Number(b); c.pos = Math.min(Number(b), Math.max(Number(a), c.pos)); m.value = c.pos; return '1';
      case 'sb.getRange': return m.min + ' ' + m.max;
      case 'sb.pos': c.pos = Math.min(Number(m.max), Math.max(Number(m.min), Number(a))); if (!c.dragging) m.value = c.pos; return '1';
      case 'sb.getPos': return String(c.pos);
      case 'scrollPos': { const t = c ? (c.kind === 'EDIT' ? m : c.el) : dlg.client; if (b !== '') { const old = a === 'H' ? t.scrollLeft : t.scrollTop; if (a === 'H') t.scrollLeft = Number(b); else t.scrollTop = Number(b); return String(Math.round(old)); } return String(Math.round(a === 'H' ? t.scrollLeft : t.scrollTop)); }
      case 'dtp.range': c.dmin = String(a); c.dmax = String(b); c.date = dtpClamp(c, c.date); dtpRender(c); dtpAsk(dlg, c); return '1';
      case 'dtp.getRange': return c.dmin + SEP + c.dmax;
      case 'dtp.format': dtpFormat(dlg, c, String(a)); return '1';
      case 'dtp.cb': c.cb.set(String(a), String(b)); dtpRender(c); return '1';                // the text of a callback field (FORMAT)
      case 'dtp.cbSize': c.cbSize.set(String(a), Number(b)); dtpRender(c); return '1';        // the width of a callback field (FORMATQUERY)
      case 'dtp.setUser': if (String(a) === 'NONE') { if (c.showNone) { c.valid = false; c.box.checked = false; dtpRender(c); note(dlg, c, 'DATETIMECHANGE', dtpIso(c.date) + SEP + '0'); } return '1'; }
        dtpUser(dlg, c, new Date(String(a))); return '1';                                   // the program's answer to WMKEYDOWN or USERSTRING
      case 'dtp.valid': return c.showNone && !c.valid ? '0' : '1';
      case 'dtp.none': if (c.showNone) { c.valid = false; c.box.checked = false; dtpRender(c); } return '1';
      case 'dtp.close': if (c.pop) dtpDrop(dlg, c, false); return '1';
      case 'idealSize': { const t = c ? c.el : dlg.el; const w = t.style.width, h = t.style.height; t.style.width = 'max-content'; t.style.height = 'auto'; const r = t.getBoundingClientRect(); t.style.width = w; t.style.height = h; return Math.ceil(r.width) + ' ' + Math.ceil(r.height); }
      case 'optAt': { const o = optsOf(c), box = (c.kind === 'LIST' ? m : c.el).getBoundingClientRect(), y = box.top + Number(b); const x = box.left + Number(a), inside = (x >= box.left && x < box.right && y >= box.top && y < box.bottom) ? 1 : 0; let best = -1, far = Infinity;   // the nearest item, and is the point in the control: "index inside"
        for (let k = 0; k < o.length; k++) { const r = o[k].getBoundingClientRect(); if (!r.height) continue; const dist = y < r.top ? r.top - y : (y >= r.bottom ? y - r.bottom + 1 : 0); if (dist < far) { far = dist; best = k; } } return best + ' ' + inside; }
      case 'childAt': { const o = dlg.client.getBoundingClientRect(), x = o.left + Number(a), y = o.top + Number(b); if (x < o.left || x >= o.right || y < o.top || y >= o.bottom) return ''; const k = [...dlg.all].reverse().find((q) => { if (q.id <= 0 || q.el.hidden || q.el.style.visibility === 'hidden') return false; const r = q.el.getBoundingClientRect(); return x >= r.left && x < r.right && y >= r.top && y < r.bottom; }); return k ? String(k.id) : '0'; }
      case 'tabStop': { const t = c ? c.main : null; if (!t) return '0'; t.tabIndex = a === '1' ? 0 : -1; return '1'; }
      case 'optUid': { const o = optsOf(c)[Number(a)]; if (!o) return '0'; if (!o.dataset.uid) o.dataset.uid = String(c.optUid = (c.optUid || 0) + 1); return o.dataset.uid; }   // an item of a combo or list box, however it moves
      case 'lineOf': { const at = a === '' || Number(a) < 0 ? m.selectionStart : Number(a); return String(m.value.slice(0, at).split('\n').length - 1); }           // EM_LINEFROMCHAR
      case 'lineStart': { const ls = m.value.split('\n'); let n = a === '' || Number(a) < 0 ? m.value.slice(0, m.selectionStart).split('\n').length - 1 : Number(a);
        if (n >= ls.length) return '-1'; let at = 0; for (let k = 0; k < n; k++) at += ls[k].length + 1; return String(at); }                                       // EM_LINEINDEX
      case 'lineLen': { const ls = m.value.split('\n'); const n = a === '' || Number(a) < 0 ? m.value.slice(0, m.selectionStart).split('\n').length - 1 : Number(a); return ls[n] == null ? '0' : String(ls[n].length); }
      case 'tabSize': m.style.tabSize = String(Math.max(1, Number(a))); return '1';
      case 'pad': { const t = c ? c.el : dlg.client; if (a !== '') t.style.padding = String(a).split(' ').map((x) => x + 'px').join(' '); const g = getComputedStyle(t); return [g.paddingLeft, g.paddingTop, g.paddingRight, g.paddingBottom].map((x) => Math.round(parseFloat(x))).join(' '); }
      case 'rowHeight': { const r = c.el.querySelector('.ood-tvrow, tr, option'); return String(r ? Math.round(r.getBoundingClientRect().height) : 16); }
      case 'backdrop': { const url = ood.images.get(String(a)); if (!url) return '0'; const t = c ? c.el : dlg.client;
        t.style.backgroundImage = 'url("' + url + '")'; const tile = has(String(b), 'TILE');
        t.style.backgroundRepeat = tile ? 'repeat' : 'no-repeat'; t.style.backgroundSize = tile ? '' : '100% 100%';
        if (!tile) { const pic = new Image();                  // as Windows: the picture fills the client area, and is never smaller than itself
          pic.onload = () => { if (t.style.backgroundImage.includes(url) && t.style.backgroundRepeat === 'no-repeat') t.style.backgroundSize = 'max(100%, ' + pic.naturalWidth + 'px) max(100%, ' + pic.naturalHeight + 'px)'; };
          pic.src = url; }
        return '1'; }   // a tool tip: the browser's own
      // list box and combo box; positions zero-based
      case 'add': return String(listInsert(c, -1, String(a)));
      case 'insert': return String(listInsert(c, Number(a), String(b)));
      case 'itemText': { const k = optsOf(c)[Number(a)]; return k ? k.textContent : ''; }
      case 'find': return String(listFind(c, String(a), Number(b), c2 === '1'));
      case 'selItems': return Array.from(m.options).map((op, i) => op.selected ? i + 1 : 0).filter(Boolean).join(' ');
      case 'selectText': {
        const i = listFind(c, String(a), -1, false);
        if (c.kind === 'LIST' || c.droplist) m.selectedIndex = i; else m.value = i >= 0 ? optsOf(c)[i].textContent : String(a);
        return String(i); }
    }
    if (c && name === 'bitmap') {                             // installBitmapButton: normal, focused|selected|disabled, style
      const [f, sel, dis] = String(b).split(SEP), st = String(c2);
      c.bmp = { n: String(a), f: f || '', s: sel || '', d: dis || '', stretch: has(st, 'STRETCH'), frame: has(st, 'FRAME') };
      if (c.kind === 'BUTTON') { c.main.textContent = ''; paintButton(c); }
      return '1';
    }
    if (c && name === 'isDropList') return c.droplist ? '1' : '0';
    if (name === 'ra.init') return raInit(dlg, String(a));
    if (name === 'ra.page') { if (!c) return '0'; (c.raPages = c.raPages || []).push(Number(a)); return '1'; }
    if (name === 'ra.limits') { if (!dlg.ra) return '0'; raLimits(dlg, JSON.parse(String(a)), JSON.parse(String(b))); return '1'; }
    if (name === 'mouseSub') return mouseSub(dlg, c, el, String(a));
    if (name === 'dropFiles') { if (Number(a)) dlg.subs.add('0.DROPFILES'); else dlg.subs.delete('0.DROPFILES'); return '1'; }
    if (name === 'mouse') return mouseOp(dlg, c, el, String(a), b);
    if (name === 'editCancel') { if (c.editing) labelEditEnd(dlg, c, false, true); return '1'; }   // the BEGINEDIT handler said no: the input goes, no ENDEDIT
    if (c && name === 'bitmapPos') { c.bmpPos = [Number(a) || 0, Number(b) || 0]; paintButton(c); return '1'; }
    if (c && name === 'image') {                              // a static's image
      const url = ood.images.get(String(a));
      if (c.img) { c.img.src = url || ''; c.img.hidden = !url; if (b === 'STRETCH') c.img.style.cssText = 'width:100%;height:100%'; }
      return url ? '1' : '0';
    }
    if (c && c.mc && name.startsWith('mc.')) return mcOp(dlg, c, name.slice(3), a, b);
    if (c && name === 'dtp.get') return dtpIso(c.date);
    if (c && name === 'dtp.set') { c.date = dtpClamp(c, new Date(String(a))); if (c.showNone) { c.valid = true; c.box.checked = true; } c.asked = ''; dtpRender(c); dtpAsk(dlg, c); return '1'; }   // the program sets it: no DATETIMECHANGE; the callback fields are asked again, as Windows repaints
    if (c && name === 'pointFont') { m.style.fontFamily = '"' + a + '","Segoe UI",Tahoma,sans-serif'; m.style.fontSize = Math.round(Number(b) * 96 / 72 * ood.scale * 100) / 100 + 'px'; const st = String(c2); m.style.fontWeight = st.includes('B') ? 'bold' : 'normal'; m.style.fontStyle = st.includes('I') ? 'italic' : 'normal'; m.style.textDecoration = st.includes('U') ? 'underline' : 'none'; return '1'; }
    if (c && name === 'ud.range') return c.min + ' ' + c.max;
    if (c && name === 'ilAlign') { c.ilAlign = String(a); c.ilMargin = String(b); if (c.kind === 'BUTTON') btnIcon(c); return '1'; }
    if (c && name === 'ud.accel') { const rows = String(a).split(';').filter(Boolean).map((r) => r.split(' ').map(Number)); if (rows.length) c.accel = rows; return '1'; }
    if (c && name === 'ud.buddy') { const old = c.buddy; if (a !== '') c.buddy = Number(a); return String(old); }
    if (c && name.startsWith('lv.')) { if (!LV_DATA_OPS.has(name)) flushRender(c); return lvOp(dlg, c, name.slice(3), a, b, c2); }
    if (c && c.parts && name.startsWith('sb.')) return stbOp(dlg, c, name.slice(3), a, b);
    if (c && c.btns && name.startsWith('tb.')) return tbOp(dlg, c, name.slice(3), a, b, c2);
    if (c && c.bands && name.startsWith('rb.')) return rbOp(dlg, c, name.slice(3), a, b);
    if (c && name.startsWith('cd.')) return cdOp(dlg, c, name.slice(3), a);
    if (c && name.startsWith('tv.')) return tvOp(dlg, c, name.slice(3), a, b, c2);
    if (c && name.startsWith('tab.')) return tabOp(dlg, c, name.slice(4), a, b, c2);
    ood.log.push('op ' + name);
    return '';
  };

  /* ---- Re-bar ----
     A band: {id, text, style (a set of the Windows keywords: BREAK HIDDEN HIDETITLE NOGRIPPER
     FIXEDSIZE ...), child (the ID of a control of the same dialog, or 0), cx (width in pixels,
     0: share what is left), fg, bg}.  The child control's element is put inside its band and
     gives up its own place; when its band is deleted it goes back to the dialog, hidden.
     A band with BREAK starts a new row.  Indexes are from 0 here. */
  function rbRender(dlg, c) {
    for (const band of c.bands) { const k = band.child ? dlg.ctrls.get(band.child) : null; if (k && k.el.parentNode && k.el.parentNode !== dlg.client && !c.el.contains(k.el)) continue; }
    c.el.textContent = '';
    c.bands.forEach((band, i) => {
      if (band.style.has('BREAK') && i > 0) { const br = D.createElement('div'); br.className = 'ood-rbbreak'; c.el.appendChild(br); }
      const e = D.createElement('div'); e.className = 'ood-rbband'; e.dataset.band = String(i);
      if (band.style.has('HIDDEN')) e.hidden = true;
      e.style.flex = band.cx > 0 ? '0 0 ' + band.cx + 'px' : '1 1 0';
      if (band.bg) e.style.background = band.bg; if (band.fg) e.style.color = band.fg;
      if (!band.style.has('NOGRIPPER')) { const g = D.createElement('span'); g.className = 'ood-rbgrip'; e.appendChild(g); }
      if (band.text && !band.style.has('HIDETITLE')) { const t = D.createElement('span'); t.className = 'ood-rbtext'; t.textContent = band.text; e.appendChild(t); }
      const k = band.child ? dlg.ctrls.get(band.child) : null;
      if (k) { const ke = k.el; ke.style.position = 'static'; ke.style.left = ''; ke.style.top = ''; ke.style.right = ''; ke.style.bottom = ''; ke.style.flex = '1 1 auto'; ke.style.width = 'auto'; ke.style.visibility = ''; ke.hidden = false; e.appendChild(ke); }
      c.el.appendChild(e);
    });
  }
  function rbRelease(dlg, band) {                              // a child whose band is gone: back to the dialog, hidden
    const k = band.child ? dlg.ctrls.get(band.child) : null; if (!k) return;
    k.el.style.position = ''; k.el.style.flex = ''; k.el.hidden = true; dlg.client.appendChild(k.el);
  }
  function rbOp(dlg, c, name, a, b) {
    const i = Number(a), band = c.bands[i];
    const make = (j) => ({ id: Number(j.id) || 0, text: String(j.text || ''), style: new Set(String(j.style || '').toUpperCase().split(' ').filter(Boolean)), child: Number(j.child) || 0, cx: Number(j.cx) || 0, fg: j.fg || '', bg: j.bg || '' });
    const show = (x) => JSON.stringify({ id: x.id, text: x.text, style: [...x.style].join(' '), child: x.child, cx: x.cx, fg: x.fg, bg: x.bg });
    switch (name) {
      case 'insert': { const n = make(JSON.parse(String(b))); if (i < 0 || i >= c.bands.length) c.bands.push(n); else c.bands.splice(i, 0, n); rbRender(dlg, c); return '1'; }
      case 'del': if (!band) return '0'; c.bands.splice(i, 1); rbRelease(dlg, band); rbRender(dlg, c); return '1';
      case 'count': return String(c.bands.length);
      case 'get': return band ? show(band) : '';
      case 'set': { if (!band) return '0'; const j = JSON.parse(String(b)), n = make(Object.assign(JSON.parse(show(band)), j));
        if (n.child !== band.child) rbRelease(dlg, band); c.bands[i] = n; rbRender(dlg, c); return '1'; }
      case 'indexOf': return String(c.bands.findIndex((x) => x.id === Number(a)));
      case 'move': { const to = Number(b); if (!band || to < 0 || to >= c.bands.length) return '0'; c.bands.splice(i, 1); c.bands.splice(to, 0, band); rbRender(dlg, c); return '1'; }
      case 'show': if (!band) return '0'; if (b === '1') band.style.delete('HIDDEN'); else band.style.add('HIDDEN'); rbRender(dlg, c); return '1';
      case 'rect': { const e = c.el.querySelector('[data-band="' + i + '"]'); if (!e || e.hidden) return ''; const o = c.el.getBoundingClientRect(), r = e.getBoundingClientRect();
        return [r.left - o.left, r.top - o.top, r.right - o.left, r.bottom - o.top].map(Math.round).join(' '); }
      case 'height': return String(Math.round(c.el.getBoundingClientRect().height));
      case 'rows': { const tops = new Set([...c.el.querySelectorAll('.ood-rbband')].filter((e) => !e.hidden).map((e) => Math.round(e.getBoundingClientRect().top))); return String(tops.size); }
      case 'hit': { const o = c.el.getBoundingClientRect(), x = o.left + Number(a), y = o.top + Number(b);     // by the bands' rectangles: the dialog may not be shown yet
        const inside = (e) => { const r = e.getBoundingClientRect(); return x >= r.left && x < r.right && y >= r.top && y < r.bottom; };
        const e = [...c.el.querySelectorAll('.ood-rbband')].find((q) => !q.hidden && inside(q));
        if (!e) return '-1 NOWHERE';
        const g = e.querySelector('.ood-rbgrip'), t = e.querySelector('.ood-rbtext');
        return e.dataset.band + ' ' + (g && inside(g) ? 'GRABBER' : t && inside(t) ? 'CAPTION' : 'CLIENT'); }
      case 'colors': if (a !== '') c.el.style.background = String(a); if (b !== '') c.el.style.color = String(b); return '1';
    }
    return '';
  }

  /* ---- Tool bar ----
     A button: {cmd, text, style, state, image}.  style and state are sets of the Windows
     keywords (style: BUTTON SEP CHECK GROUP CHECKGROUP DROPDOWN ...; state: ENABLED CHECKED
     PRESSED HIDDEN INDETERMINATE MARKED ...).  A click on an enabled button sends
     ('CMD', cmd, 0), as a push button does.  A CHECK button turns CHECKED on and off; a
     CHECKGROUP button is checked and the others of its run of CHECKGROUP buttons are not.
     Indexes are from 0 here.  Images are not drawn: a button shows its text. */
  function tbRender(dlg, c) {
    c.el.textContent = '';
    c.btns.forEach((b, i) => {
      if (b.state.has('HIDDEN')) return;
      if (b.style.has('SEP')) { const sp = D.createElement('span'); sp.className = 'ood-tbsep'; c.el.appendChild(sp); return; }
      const e = D.createElement('button'); e.type = 'button'; e.className = 'ood-tbbtn'; e.dataset.cmd = String(b.cmd); e.textContent = b.text;
      e.disabled = !b.state.has('ENABLED');
      const setIc = (which) => {                              // the picture for the button's state: a list that was not given falls back to the normal one
        const ic = iconEl(c, b.image, which), old = e.querySelector('.ood-icon'); if (!ic) return;
        ic.dataset.list = c.icons && c.icons[which] ? which : 'NORMAL';
        if (b.text) ic.style.display = 'block', ic.style.margin = '0 auto 2px'; else ic.style.marginRight = '0';
        if (old) old.replaceWith(ic); else e.prepend(ic);
      };
      setIc(e.disabled ? 'DISABLED' : 'NORMAL');
      if (!e.disabled && c.icons && (c.icons.HOT || c.icons.PRESSED)) {
        e.addEventListener('pointerenter', () => setIc('HOT')); e.addEventListener('pointerleave', () => setIc('NORMAL'));
        e.addEventListener('pointerdown', () => setIc('PRESSED')); e.addEventListener('pointerup', () => setIc('HOT'));
      }
      if (b.state.has('CHECKED') || b.state.has('PRESSED')) e.classList.add('ood-pushed');
      if (b.state.has('INDETERMINATE')) e.style.opacity = '.6';
      if (b.style.has('CHECK') || b.style.has('CHECKGROUP')) e.setAttribute('aria-pressed', b.state.has('CHECKED') ? 'true' : 'false');
      e.addEventListener('click', () => {
        if (b.style.has('CHECKGROUP')) {
          let lo = i, hi = i;
          while (lo > 0 && c.btns[lo - 1].style.has('CHECKGROUP')) lo--;
          while (hi < c.btns.length - 1 && c.btns[hi + 1].style.has('CHECKGROUP')) hi++;
          for (let k = lo; k <= hi; k++) c.btns[k].state.delete('CHECKED');
          b.state.add('CHECKED'); tbRender(dlg, c);
        } else if (b.style.has('CHECK')) { if (b.state.has('CHECKED')) b.state.delete('CHECKED'); else b.state.add('CHECKED'); tbRender(dlg, c); }
        fire(dlg.key, 'CMD', b.cmd, 0);
      });
      c.el.appendChild(e);
    });
  }
  function tbOp(dlg, c, name, a, b, c2) {
    const words = (t) => new Set(String(t).toUpperCase().split(' ').filter(Boolean));
    const byCmd = (cmd) => c.btns.find((x) => x.cmd === Number(cmd) && !x.style.has('SEP'));
    const show = (x) => [x.cmd, x.text, [...x.style].join(' '), [...x.state].join(' '), x.image].join(SEP);
    switch (name) {
      case 'insert': { const parts = String(b).split(SEP), at = Number(a);            // insert(index or -1, cmd SEP text SEP style SEP state SEP image)
        const btn = { cmd: Number(parts[0]), text: parts[1] || '', style: words(parts[2] || 'BUTTON'), state: words(parts[3] || ''), image: Number(parts[4] || -1) };
        if (at < 0 || at >= c.btns.length) c.btns.push(btn); else c.btns.splice(at, 0, btn);
        tbRender(dlg, c); return '1'; }
      case 'delete': { const i = Number(a); if (!(i >= 0 && i < c.btns.length)) return '0'; c.btns.splice(i, 1); tbRender(dlg, c); return '1'; }   // TB_DELETEBUTTON
      case 'count': return String(c.btns.length);
      case 'indexOf': return String(c.btns.findIndex((x) => x.cmd === Number(a) && !x.style.has('SEP')));
      case 'get': return c.btns[Number(a)] ? show(c.btns[Number(a)]) : '';
      case 'byCmd': { const x = byCmd(a); return x ? show(x) : ''; }
      case 'setText': { const x = byCmd(a); if (!x) return '0'; x.text = String(b); tbRender(dlg, c); return '1'; }
      case 'setImage': { const x = byCmd(a); if (!x) return '0'; x.image = Number(b); tbRender(dlg, c); return '1'; }
      case 'setState': { const x = byCmd(a); if (!x) return '0'; if (c2 === '1') x.state.add(String(b)); else x.state.delete(String(b)); tbRender(dlg, c); return '1'; }
      case 'has': { const x = byCmd(a); return x && x.state.has(String(b)) ? '1' : '0'; }
      case 'height': return String(Math.round(c.el.getBoundingClientRect().height));
    }
    return '';
  }

  /* ---- Status bar ----
     Parts are numbered from 0 here.  A part's edge is its right edge in pixels of the bar; -1 is
     "to the end of the bar".  In simple mode the bar shows one text and hides its parts. */
  function stbRender(c) {
    const el = c.el || c.main; if (!el) return;
    el.textContent = '';
    if (c.simple) { const p = D.createElement('div'); p.className = 'ood-stbpart'; p.style.flex = '1'; p.textContent = c.simpleText; el.appendChild(p); return; }
    let left = 0;
    c.parts.forEach((part, i) => {
      const p = D.createElement('div'); p.className = 'ood-stbpart'; p.dataset.part = String(i); p.textContent = part.text; if (part.tip) p.title = part.tip;
      if (part.icon && ood.images.get(part.icon)) { const im = D.createElement('img'); im.className = 'ood-icon'; im.src = ood.images.get(part.icon); im.alt = ''; im.style.cssText = 'width:16px;height:16px;vertical-align:middle;margin-right:4px'; p.prepend(im); }
      if (part.edge < 0) p.style.flex = '1'; else { p.style.width = Math.max(0, part.edge - left) + 'px'; left = part.edge; }
      el.appendChild(p);
    });
  }
  function stbOp(dlg, c, name, a, b) {
    const i = Number(a), part = c.parts[i];
    switch (name) {
      case 'setParts': { const edges = String(a).split(' ').map(Number); if (!edges.length || edges.some((e) => !Number.isInteger(e))) return '0';
        c.parts = edges.map((e, k) => ({ edge: e, text: c.parts[k] ? c.parts[k].text : '', tip: c.parts[k] ? c.parts[k].tip : '', icon: c.parts[k] ? c.parts[k].icon : '' })); stbRender(c); return '1'; }
      case 'parts': return c.parts.map((p) => p.edge).join(' ');
      case 'icon': if (!part) return '0'; part.icon = String(b); stbRender(c); return '1';   // the name of a part's image, '' for none
      case 'setText': if (i === 255 || c.simple && a === '') { c.simpleText = String(b); stbRender(c); return '1'; } if (!part) return '0'; part.text = String(b); stbRender(c); return '1';
      case 'text': if (i === 255) return c.simpleText; return part ? part.text : '';
      case 'has': return part || i === 255 ? '1' : '0';                // (part 256 of Windows, here 255, is the simple mode's text)
      case 'setTip': if (!part) return '0'; part.tip = String(b); stbRender(c); return '1';
      case 'tip': return part ? part.tip : '';
      case 'simple': { const was = c.simple; c.simple = (a === '1'); stbRender(c); if (was !== c.simple) note(dlg, c, 'SIMPLEMODECHANGE', ''); return '1'; }   // SBN_SIMPLEMODECHANGE
      case 'isSimple': return c.simple ? '1' : '0';
      case 'rect': { const p = c.el.querySelector('[data-part="' + i + '"]'); if (!p) return ''; const o = c.el.getBoundingClientRect(), r = p.getBoundingClientRect();
        return [r.left - o.left, r.top - o.top, r.right - o.left, r.bottom - o.top].map(Math.round).join(' '); }
      case 'minHeight': c.el.style.minHeight = Number(a) + 'px'; return '1';
      case 'bk': { const old = c.el.style.background || ''; c.el.style.background = String(a); return old; }
    }
    return '';
  }
  function lvOp(dlg, c, name, a, b, c2) {
    const i = Number(a);
    switch (name) {
      case 'insCol': {
        const [text, w, fmt] = String(b).split(SEP); const at = i < 0 || i > c.cols.length ? c.cols.length : i;
        c.cols.splice(at, 0, { text, w: Number(w), fmt: fmt || 'left' });
        c.rows.forEach((r) => { if (r.cells.length > at) r.cells.splice(at, 0, ''); });
        later(c, lvRender); return String(at); }
      case 'delCol': if (!c.cols[i]) return '0'; c.cols.splice(i, 1); c.rows.forEach((r) => r.cells.splice(i, 1)); later(c, lvRender); return '1';
      case 'hit': {                                            // the row and column at a point of the client area: "row col", row -1 for none
        const o = c.el.getBoundingClientRect(), x = o.left + Number(a), y = o.top + Number(b);
        const trs = [...c.el.querySelectorAll('tbody tr')];
        for (let r = 0; r < trs.length; r++) {
          const q = trs[r].getBoundingClientRect();
          if (y < q.top || y >= q.bottom || x < q.left || x >= q.right) continue;
          const tds = [...trs[r].children]; let col = 0;
          tds.forEach((td, k) => { const t = td.getBoundingClientRect(); if (x >= t.left && x < t.right) col = k; });
          return r + ' ' + col;
        }
        return '-1 0'; }
      case 'rect': {                                           // the row's rectangle, or with a column that cell's, in the client area: "l t r b"
        const tr = c.el.querySelectorAll('tbody tr')[i]; if (!tr) return '';
        const cell = (b === '' || b === undefined || Number(b) < 0) ? tr : tr.children[Number(b)]; if (!cell) return '';
        const o = c.el.getBoundingClientRect(), q = cell.getBoundingClientRect();
        const l = Math.round(q.left - o.left - c.el.clientLeft), t = Math.round(q.top - o.top - c.el.clientTop);
        return l + ' ' + t + ' ' + (l + Math.round(q.width)) + ' ' + (t + Math.round(q.height)); }
      case 'colCount': return String(c.cols.length);
      case 'colInfo': return c.cols[i] ? c.cols[i].text + SEP + c.cols[i].w + SEP + c.cols[i].fmt : '';
      case 'setColWidth': if (!c.cols[i]) return '0'; c.cols[i].w = Number(b); later(c, lvRender); return '1';
      case 'setCol': { if (!c.cols[i]) return '0'; const q = String(b).split(SEP);    // text SEP width SEP align, each '' to leave it
        if (q[0] !== '' || q[3] === '1') c.cols[i].text = q[0]; if (q[1] !== '') c.cols[i].w = Number(q[1]); if (q[2]) c.cols[i].fmt = q[2]; later(c, lvRender); return '1'; }
      case 'insRow': {
        const at = i < 0 || i > c.rows.length ? c.rows.length : i;
        c.rows.splice(at, 0, { cells: String(b).split(SEP), sel: false, chk: false, uid: ++c.uid });
        if (c.focusIdx >= at) c.focusIdx++;
        note(dlg, c, 'INSERTED', String(at));                 // LVN_INSERTITEM
        later(c, lvRender); return c2 === 'U' ? at + ' ' + c.uid : String(at); }       // (with 'U': the index and the new row's uid)
      case 'setCell': if (!c.rows[i]) return '0'; c.rows[i].cells[Number(b)] = String(c2); later(c, lvRender); return '1';
      case 'cell': return c.rows[i] && c.rows[i].cells[Number(b)] != null ? c.rows[i].cells[Number(b)] : '';
      case 'icon': if (!c.rows[i]) return '0'; c.rows[i].icon = Number(b); later(c, lvRender); return '1';   // the place of the item's picture in the image list, -1 for none
      case 'getIcon': return c.rows[i] && c.rows[i].icon != null ? String(c.rows[i].icon) : '-1';
      case 'simg': if (!c.rows[i]) return '0'; if (b === '' || b == null) return String(c.rows[i].simg || 0); c.rows[i].simg = Number(b); later(c, lvRender); return '1';   // the item's state image index, 0 for none; b '' asks
      case 'del': if (!c.rows[i]) return '0'; note(dlg, c, 'DELETE', String(i)); c.rows.splice(i, 1); if (c.focusIdx === i) c.focusIdx = -1; else if (c.focusIdx > i) c.focusIdx--; later(c, lvRender); return '1';   // LVN_DELETEITEM
      case 'clear': note(dlg, c, 'DELETEALL', ''); c.rows = []; c.focusIdx = -1; later(c, lvRender); return '1';   // LVN_DELETEALLITEMS
      case 'next': return String(lvNext(c, i, String(b)));
      case 'state':
        if (!c.rows[i]) return '0';
        if (b === 'SELECT') { if (c.single) c.rows.forEach((r, k) => { if (k !== i) lvSel(dlg, c, k, false); }); lvSel(dlg, c, i, true); }
        else if (b === 'DESELECT') lvSel(dlg, c, i, false); else lvFocus(dlg, c, i);
        return '1';
      case 'itemState': return c.rows[i] ? [(c.rows[i].sel ? 'SELECTED' : ''), (i === c.focusIdx ? 'FOCUSED' : '')].filter(Boolean).join(' ') : '';
      case 'deselAll': c.rows.forEach((r, k) => lvSel(dlg, c, k, false)); return '1';
      case 'check':
        c.rows.forEach((r, k) => { if ((i < 0 || k === i) && !!r.chk !== (b === '1')) { r.chk = b === '1'; note(dlg, c, 'CHECK', k + SEP + (r.chk ? 'CHECKED' : 'UNCHECKED')); } });
        later(c, lvRender); return '1';
      case 'isChecked': return c.rows[i] && c.rows[i].chk ? '1' : '0';
      case 'ex':
        if (a === 'GET') return Array.from(c.ex).join(' ');
        String(b).split(/\s+/).filter(Boolean).forEach((w) => { if (a === 'ADD') c.ex.add(w); else c.ex.delete(w); });
        later(c, lvRender); return '1';
      case 'find': {
        const t = String(a).toLowerCase(), n = c.rows.length, start = Number(b), partial = has(String(c2), 'P'), wrap = has(String(c2), 'W');
        for (let k = 1; k <= n; k++) {
          let j = start + k; if (j >= n) { if (!wrap) break; j -= n; }
          const v = String(c.rows[j].cells[0] || '').toLowerCase();
          if (partial ? v.startsWith(t) : v === t) return String(j);
        }
        return '-1'; }
      case 'view': if (a === '') return c.view; c.view = String(a); later(c, lvRender); return '1';
      case 'uid': return c.rows[i] ? String(c.rows[i].uid) : '0';
      case 'order': {                                          // the rows in a new order: the uids, in the order wanted
        const by = new Map(c.rows.map((r) => [r.uid, r])), focus = c.rows[c.focusIdx], out = [];
        for (const u of String(a).split(' ')) { const r = by.get(Number(u)); if (r) { out.push(r); by.delete(Number(u)); } }
        for (const r of by.values()) out.push(r);
        c.rows = out; c.focusIdx = focus ? out.indexOf(focus) : -1; lvRender(c); return '1'; }
      case 'uids': return c.rows.map((r) => r.uid).join(' ');
      case 'row': return c.rows[i] ? c.rows[i].cells.join(SEP) : '';
      case 'sort': { const col = i, dir = b === 'D' ? -1 : 1; c.rows.sort((x, y) => dir * String(x.cells[col] || '').localeCompare(String(y.cells[col] || ''), undefined, { numeric: true })); c.focusIdx = -1; later(c, lvRender); return '1'; }
    }
    return '';
  }
  function tvOp(dlg, c, name, a, b, c2) {
    const h = Number(a), nd = c.nodes.get(h);
    const sibs = (x) => (x.parent ? c.nodes.get(x.parent).kids : c.roots);
    switch (name) {
      case 'state': if (!nd) return '0'; nd.state = Number(b); later(c, tvRender); return '1';   // the item's state image index, 0 for none
      case 'icon': { if (!nd) return '0'; const q = String(b).split(' ').map(Number); nd.img = q[0]; nd.simg = q.length > 1 ? q[1] : q[0]; later(c, tvRender); return '1'; }   // the item's picture, and its picture when selected
      case 'hit': {                                            // what is at a point of the client area: "handle LOCATION"
        const o = c.el.getBoundingClientRect(), t = D.elementFromPoint(o.left + c.el.clientLeft + Number(a), o.top + c.el.clientTop + Number(b));
        const row = t && c.el.contains(t) ? t.closest('.ood-tvrow') : null;
        if (!row) return '0 NOWHERE';
        const where = t.classList.contains('ood-tvtw') ? 'ONBUTTON' : t === row ? (o.left + Number(a) < row.firstElementChild.getBoundingClientRect().left ? 'ONINDENT' : 'ONRIGHT') : 'ONITEM ONLABEL';
        return row.dataset.h + ' ' + where; }
      case 'rect': {                                           // the row of an item, or only its text, in the client area: "l t r b"
        const row = c.el.querySelector('.ood-tvrow[data-h="' + h + '"]'); if (!row) return '';
        const part = b === '1' ? row.lastElementChild : row;
        const o = c.el.getBoundingClientRect(), q = part.getBoundingClientRect();
        const l = Math.round(q.left - o.left - c.el.clientLeft), t = Math.round(q.top - o.top - c.el.clientTop);
        return l + ' ' + t + ' ' + (l + Math.round(q.width)) + ' ' + (t + Math.round(q.height)); }
      case 'ins': {
        const [text, opts] = String(c2).split(SEP); const parent = c.nodes.get(h);
        const id = ++c.nextH, list = parent ? parent.kids : c.roots;
        c.nodes.set(id, { h: id, text, parent: parent ? h : 0, kids: [], open: has(opts || '', 'EXPANDED'), bold: has(opts || '', 'BOLD') });
        if (b === 'FIRST') list.unshift(id);
        else if (b === 'SORT') { let k = 0; while (k < list.length && c.nodes.get(list[k]).text.localeCompare(text) <= 0) k++; list.splice(k, 0, id); }
        else if (b === 'LAST' || b === '') list.push(id);
        else { const k = list.indexOf(Number(b)); if (k < 0) list.push(id); else list.splice(k + 1, 0, id); }
        later(c, tvRender); return String(id); }
      case 'del': if (!nd) return '0'; { const l = sibs(nd); l.splice(l.indexOf(h), 1); tvDrop(c, h, dlg); later(c, tvRender); return '1'; }
      case 'clear': c.roots.slice().forEach((r) => tvDrop(c, r, dlg)); c.nodes.clear(); c.roots = []; c.selH = 0; later(c, tvRender); return '1';
      case 'expand': return tvOpen(dlg, c, h, String(b)) ? '1' : '0';
      case 'find': {
        const t = String(a).toLowerCase(); let go = Number(b) === 0;
        const all = []; const walk = (l) => l.forEach((x) => { all.push(x); walk(c.nodes.get(x).kids); }); walk(c.roots);
        for (const x of all) {
          if (!go) { if (x === Number(b)) go = true; continue; }
          const v = c.nodes.get(x).text.toLowerCase(); if (c2 === '1' ? v.startsWith(t) : v === t) return String(x);
        }
        return '0'; }
      case 'rel': {
        if (!nd) return '0';
        if (b === 'CHILD') return String(nd.kids[0] || 0);
        if (b === 'PARENT') return String(nd.parent);
        const l = b.endsWith('VISIBLE') ? tvVisible(c) : sibs(nd), k = l.indexOf(h);
        if (k < 0) return '0';
        return String((b.startsWith('NEXT') ? l[k + 1] : l[k - 1]) || 0); }
      case 'kids': return (nd ? nd.kids : c.roots).join(' ');                 // the children of an item; of item 0: the root items
      case 'order': { const list = nd ? nd.kids : c.roots, want = String(b).split(' ').map(Number).filter((x) => list.includes(x));
        const rest = list.filter((x) => !want.includes(x)); list.length = 0; list.push(...want, ...rest); later(c, tvRender); return '1'; }
      case 'special': return String(a === 'ROOT' ? (c.roots[0] || 0) : a === 'SELECTED' ? c.selH : a === 'FIRSTVISIBLE' ? tvFirstVisible(c) : a === 'DROPHIGHLIGHTED' ? c.dropH : 0);
      case 'drop': if (h !== 0 && !nd) return '0'; if (c.dropH !== h) { c.dropH = h; later(c, tvRender); } return '1';   // the item drawn as a drop target, 0 for none
      case 'top': { if (!nd) return '0'; let p = nd.parent; while (p) { c.nodes.get(p).open = true; p = c.nodes.get(p).parent; } tvRender(c);   // makeFirstVisible
        const row = [...c.body.children].find((r) => Number(r.dataset.h) === h); if (row) c.el.scrollTop = row.offsetTop - c.body.offsetTop; return '1'; }
      case 'info': return nd ? nd.text + SEP + nd.kids.length + SEP + [(nd.open ? 'EXPANDED' : ''), (nd.bold ? 'BOLD' : ''), (h === c.selH ? 'SELECTED' : ''), (h === c.dropH ? 'INDROP' : '')].filter(Boolean).join(' ') : '';
      case 'text': return nd ? nd.text : '';
      case 'modify': {
        if (!nd) return '0'; const [flag, text, opts] = String(b).split(SEP);
        if (has(flag, 'T')) nd.text = text;
        if (has(flag, 'O')) { nd.bold = has(opts, 'NOTBOLD') ? false : has(opts, 'BOLD') ? true : nd.bold; if (has(opts, 'EXPANDED')) nd.open = !has(opts, 'NOTEXPANDED'); }
        later(c, tvRender); return '1'; }
      case 'select': if (h !== 0 && !nd) return '0'; { let p = nd && nd.parent; while (p) { c.nodes.get(p).open = true; p = c.nodes.get(p).parent; } tvSelect(dlg, c, h, 'UNKNOWN'); later(c, tvRender); return '1'; }
    }
    return '';
  }
  function tabOp(dlg, c, name, a, b) {
    const i = Number(a);
    switch (name) {
      case 'icon': if (!c.tabs[i]) return '0'; c.tabs[i].img = Number(b); tabRender(c); return '1';
      case 'ins': { const at = i < 0 || i > c.tabs.length ? c.tabs.length : i; c.tabs.splice(at, 0, { text: String(b) }); if (c.cur < 0) c.cur = 0; else if (at <= c.cur) c.cur++; tabRender(c); return String(at); }
      case 'text': return c.tabs[i] ? c.tabs[i].text : '';
      case 'setText': if (!c.tabs[i]) return '0'; c.tabs[i].text = String(b); tabRender(c); return '1';
      case 'selectText': { const t = String(a).toLowerCase(), k = c.tabs.findIndex((x) => plain(x.text).toLowerCase() === t || x.text.toLowerCase() === t); if (k >= 0) { c.cur = k; tabRender(c); } return String(k); }
      case 'outer': { const o = dlg.client.getBoundingClientRect(), r = c.el.getBoundingClientRect(), k = shrink(c.el); return [(r.left - o.left) / k, (r.top - o.top) / k, (r.right - o.left) / k, (r.bottom - o.top) / k].map(Math.round).join(' '); }   // the whole control, in the dialog's client area
      case 'itemRect': { const e = c.strip.children[i]; if (!e) return ''; const o = c.el.getBoundingClientRect(), r = e.getBoundingClientRect(), k = shrink(c.el); return [(r.left - o.left) / k, (r.top - o.top) / k, (r.right - o.left) / k, (r.bottom - o.top) / k].map(Math.round).join(' '); }   // one tab, in the control's client area
      case 'rect': { const o = dlg.client.getBoundingClientRect(), r = c.page.getBoundingClientRect(), k = shrink(c.el); return [(r.left - o.left) / k + 2, (r.top - o.top) / k + 2, (r.right - o.left) / k - 2, (r.bottom - o.top) / k - 2].map(Math.round).join(' '); }
    }
    return '';
  }

  /* ---- message box ------------------------------------------------------ */
  /* ---- Handing a file to the user (the standby printer) ----
     ood.deliver(name, mime, hex, title): the bytes of a file of the program's file system, as
     hex.  The page has no printer and no desktop, so it shows the file in a panel with four
     actions, each started by the user's own click (a browser refuses them otherwise):
     Print (the browser's print of the shown file), Open (a new tab), Save (a download), Close.
     ood.delivered lists what was handed over: {name, mime, size, title, magic}. */
  ood.windowAt = function (x, y) {                            // the window at a point of the screen: "key id", or ''
    const t = D.elementFromPoint(Number(x), Number(y)); if (!t) return '';
    for (const d2 of [...ood.dialogs.values()].reverse()) { if (!d2.el.contains(t)) continue; const k = d2.all.find((q) => q.id > 0 && q.el.contains(t)); return d2.key + ' ' + (k ? k.id : 0); }
    return '';
  };
  ood.keysDown = new Set();                                    // the virtual keys held down now, for Keyboard~getAsyncKeyState
  W.addEventListener('keydown', (e) => { ood.keysDown.add(e.keyCode); if (e.shiftKey) ood.keysDown.add(16); if (e.ctrlKey) ood.keysDown.add(17); if (e.altKey) ood.keysDown.add(18); }, true);
  W.addEventListener('keyup', (e) => { ood.keysDown.delete(e.keyCode); if (!e.shiftKey) ood.keysDown.delete(16); if (!e.ctrlKey) ood.keysDown.delete(17); if (!e.altKey) ood.keysDown.delete(18); }, true);
  W.addEventListener('blur', () => ood.keysDown.clear());
  ood.keyDown = function (vk) { return ood.keysDown.has(Number(vk)) ? '1' : '0'; };
  ood.topDialog = function () {                               // the key of the top-level dialog in front, '' for none
    let best = null, z = -1; for (const d2 of ood.dialogs.values()) { const v = Number(d2.el.style.zIndex) || 0; if (d2.el.parentNode === D.body && v >= z) { z = v; best = d2; } }
    return best ? String(best.key) : ''; };
  /* cleanup(): take away everything this runtime put on the page: dialogs, backdrops, menus,
     tool tips, message boxes, panels.  A host page calls it when a run has ended or was
     stopped; a program that ends in the usual way has closed its dialogs itself, but its
     tool tips and a stopped program's dialogs stay otherwise. */
  ood.cleanup = function () {
    D.querySelectorAll('body > [class^="ood-"], body > [class*=" ood-"]').forEach((el) => el.remove());
    ood.dialogs.clear(); ood.keysDown.clear();
    return '1';
  };
  ood.delivered = [];
  ood.deliver = function (name, mime, hex, title) {
    boot();
    hex = String(hex);
    const bytes = new Uint8Array(hex.length >> 1);
    for (let i = 0; i < bytes.length; i++) bytes[i] = parseInt(hex.substr(i * 2, 2), 16);
    const url = URL.createObjectURL(new Blob([bytes], { type: String(mime) }));
    ood.delivered.push({ name: String(name), mime: String(mime), size: bytes.length, title: String(title || name), magic: String.fromCharCode(...bytes.slice(0, 5)), url });
    D.querySelectorAll('.ood-deliver').forEach((x) => x.remove());
    const el = D.createElement('div'); el.className = 'ood-deliver'; el.style.zIndex = ++ood.z + 100000;
    const bar = D.createElement('div'); bar.className = 'ood-deliverbar';
    const cap = D.createElement('span'); cap.textContent = String(title || name) + '  (' + name + ', ' + bytes.length + ' bytes)'; bar.appendChild(cap);
    const view = D.createElement('iframe'); view.className = 'ood-deliverview'; view.title = String(title || name); view.src = url;
    const act = (label, make) => { const a = D.createElement('a'); a.textContent = label; a.href = url; a.className = 'ood-deliveract'; make(a); bar.appendChild(a); return a; };
    act('Print', (a) => { a.addEventListener('click', (e) => { e.preventDefault(); try { view.contentWindow.focus(); view.contentWindow.print(); } catch (err) { W.open(url, '_blank'); } }); });
    act('Open', (a) => { a.target = '_blank'; a.rel = 'noopener'; });
    act('Save', (a) => { a.download = String(name); });
    act('Close', (a) => { a.addEventListener('click', (e) => { e.preventDefault(); el.remove(); }); });
    el.appendChild(bar); el.appendChild(view); D.body.appendChild(el);
    return String(bytes.length);
  };

  ood.msgBox = function (token, text, title, buttons, icon) {
    boot();
    const key = -Number(token);
    const names = { OK: ['OK:1'], OKCANCEL: ['OK:1', 'Cancel:2'], YESNO: ['Yes:6', 'No:7'], YESNOCANCEL: ['Yes:6', 'No:7', 'Cancel:2'],
      RETRYCANCEL: ['Retry:4', 'Cancel:2'], ABORTRETRYIGNORE: ['Abort:3', 'Retry:4', 'Ignore:5'], CANCELTRYCONTINUE: ['Cancel:2', 'Try Again:10', 'Continue:11'] };
    const set = names[String(buttons || 'OK').toUpperCase()] || names.OK;
    const back = D.createElement('div'); back.className = 'ood-back'; back.style.zIndex = ++ood.z;
    const el = D.createElement('div'); el.className = 'ood-dlg ood-msgbox'; el.style.zIndex = ++ood.z;
    el.style.fontSize = Math.round(9 * 96 / 72 * ood.scale) + 'px';
    const t = D.createElement('div'); t.className = 'ood-title'; const cap = D.createElement('span'); cap.textContent = title || ''; t.appendChild(cap);
    const body = D.createElement('div'); body.style.cssText = 'padding:1.4em 1.6em;background:#fff;white-space:pre-wrap;display:flex;gap:1em;align-items:flex-start;max-width:34em;user-select:text';
    const glyph = { ERROR: '⛔', HAND: '⛔', STOP: '⛔', WARNING: '⚠️', EXCLAMATION: '⚠️', QUESTION: '❓', INFORMATION: 'ℹ️', ASTERISK: 'ℹ️' }[String(icon || '').toUpperCase()];
    const kde = { '⛔': 'dialog-error', '⚠️': 'dialog-warning', '❓': 'dialog-question', 'ℹ️': 'dialog-information' }[glyph];
    const kdeUrl = kde ? ood.images.get('kde:' + kde + '.svg') : null;       // the KDE Breeze icon, given by the native layer
    if (kdeUrl) { const g = D.createElement('img'); g.className = 'ood-msgicon'; g.src = kdeUrl; g.alt = kde.slice(7); g.style.cssText = 'width:2.6em;height:2.6em;flex:none'; body.appendChild(g); }
    else if (glyph) { const g = D.createElement('div'); g.textContent = glyph; g.style.fontSize = '2em'; g.style.lineHeight = '1'; body.appendChild(g); }
    const msg = D.createElement('div'); msg.className = 'ood-msgtext'; msg.textContent = text; body.appendChild(msg);
    const row = D.createElement('div'); row.style.cssText = 'padding:.8em 1em;display:flex;gap:.6em;justify-content:flex-end';
    const prevFocus = D.activeElement;
    const done = (v) => { el.remove(); back.remove(); if (prevFocus && prevFocus.isConnected) prevFocus.focus(); fire(key, 'MSGBOX', token, v); };
    set.forEach((s, i) => {
      const [name, v] = s.split(':'); const b = D.createElement('button'); b.className = 'ood-c'; b.textContent = name;
      b.style.cssText = 'position:static;min-width:6em;height:1.9em;padding:0 .8em'; if (i === 0) b.classList.add('ood-def');
      b.dataset.value = v; b.addEventListener('click', () => done(v)); row.appendChild(b);
    });
    el.addEventListener('keydown', (e) => { if (e.key === 'Escape') done(set.some((s) => s.endsWith(':2')) ? '2' : set[0].split(':')[1]); });
    el.append(t, body, row); D.body.append(back, el);
    el.style.left = Math.max(0, (W.innerWidth - el.offsetWidth) / 2) + 'px'; el.style.top = Math.max(0, (W.innerHeight - el.offsetHeight) / 3) + 'px';
    row.firstChild.focus();
    return '1';
  };

  /* The size of a text in dialog units of a font (no dialog needed), and in pixels. */
  ood.measure = function (text, fontName, fontSize) {
    boot();
    const box = D.createElement('div'); box.className = 'ood-dlg';
    box.style.cssText = 'visibility:hidden;left:0;top:0;border:0';
    box.style.fontSize = Math.round(Number(fontSize || 8) * 96 / 72 * ood.scale * 100) / 100 + 'px';
    if (fontName && !/^MS Shell Dlg|^MS Sans Serif|^System$/i.test(fontName)) box.style.fontFamily = '"' + fontName + '","Segoe UI",Tahoma,sans-serif';
    const base = D.createElement('span'); base.style.whiteSpace = 'nowrap';
    base.textContent = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
    const t = D.createElement('span'); t.style.cssText = 'white-space:pre;display:inline-block'; t.textContent = String(text);
    box.append(base, D.createElement('br'), t); D.body.appendChild(box);
    const b = base.getBoundingClientRect(), r = t.getBoundingClientRect();
    box.remove();
    const fx = Math.floor((b.width / 26 + 1) / 2) / 4, fy = Math.round(b.height) / 8;
    return Math.ceil(r.width / fx) + ' ' + Math.ceil(r.height / fy) + ' ' + Math.ceil(r.width) + ' ' + Math.ceil(r.height) + ' ' + fx + ' ' + fy;
  };

  /* ---- menus ------------------------------------------------------------- */
  function menuTree(data) {                                   // records "depth id text flags", depth first
    const root = { kids: [] }, path = [root];
    String(data).split('\x1e').filter(Boolean).forEach((rec) => {
      const [depth, id, text, flags] = rec.split(SEP), it = { id: Number(id), text, flags: ' ' + (flags || '') + ' ', kids: [] };
      path.length = Number(depth) + 1; path[path.length - 1].kids.push(it); path.push(it);
    });
    return root.kids;
  }
  function closeMenus() { D.querySelectorAll('.ood-menu').forEach((m) => m.remove()); D.querySelectorAll('.ood-mopen').forEach((b) => b.classList.remove('ood-mopen')); if (ood.menuDone) { const f = ood.menuDone; ood.menuDone = null; f(0); } }
  function openMenu(items, x, y, pick, level) {
    D.querySelectorAll('.ood-menu').forEach((m) => { if (Number(m.dataset.level) >= level) m.remove(); });
    const box = D.createElement('div'); box.className = 'ood-menu'; box.dataset.level = level; box.style.zIndex = ++ood.z;
    items.forEach((it) => {
      if (it.flags.includes(' SEPARATOR ')) { box.appendChild(D.createElement('hr')); return; }
      const row = D.createElement('div'); row.className = 'ood-mi'; row.dataset.id = it.id;
      const off = it.flags.includes(' GRAYED ') || it.flags.includes(' DISABLED ');
      if (off) row.classList.add('ood-off');
      const [name, key] = it.text.split('\t');
      const mark = D.createElement('span'); mark.className = 'ood-mark'; mark.textContent = it.flags.includes(' CHECKED ') ? (it.flags.includes(' RADIO ') ? '\u2022' : '\u2713') : '';
      const tx = D.createElement('span'); tx.className = 'ood-mtext'; label(tx, name);
      const acc = D.createElement('span'); acc.className = 'ood-macc'; acc.textContent = it.kids.length ? '\u25B8' : (key || '');
      row.append(mark, tx, acc); box.appendChild(row);
      row.addEventListener('click', (e) => {
        e.stopPropagation(); if (off) return;
        if (it.kids.length) { const r = row.getBoundingClientRect(); openMenu(it.kids, r.right - 2, r.top, pick, level + 1); }
        else { ood.menuDone = null; closeMenus(); pick(it.id); }
      });
    });
    D.body.appendChild(box);
    box.style.left = Math.max(0, Math.min(x, W.innerWidth - box.offsetWidth)) + 'px';
    box.style.top = Math.max(0, Math.min(y, W.innerHeight - box.offsetHeight)) + 'px';
  }
  D.addEventListener('pointerdown', (e) => { if (!e.target.closest('.ood-menu') && !e.target.closest('.ood-menubar')) closeMenus(); }, true);
  D.addEventListener('keydown', (e) => { if (e.key === 'Escape' && D.querySelector('.ood-menu')) { e.stopPropagation(); closeMenus(); } }, true);

  ood.setMenu = function (key, data) {
    const dlg = ood.dialogs.get(Number(key)); if (!dlg) return '0';
    if (dlg.menuEl) { dlg.menuEl.remove(); dlg.menuEl = null; }
    const tops = menuTree(data); if (!tops.length) return '1';
    const bar = dlg.menuEl = D.createElement('div'); bar.className = 'ood-menubar';
    tops.forEach((it) => {
      const b = D.createElement('button'); b.type = 'button'; b.tabIndex = -1; label(b, it.text); b.dataset.id = it.id;
      if (it.flags.includes(' GRAYED ') || it.flags.includes(' DISABLED ')) b.disabled = true;
      b.addEventListener('click', () => {
        if (!it.kids.length) { closeMenus(); fire(dlg.key, 'CMD', it.id, 0); return; }
        const was = b.classList.contains('ood-mopen'); closeMenus(); if (was) return;
        b.classList.add('ood-mopen'); const r = b.getBoundingClientRect();
        openMenu(it.kids, r.left, r.bottom, (id) => fire(dlg.key, 'CMD', id, 0), 0);
      });
      bar.appendChild(b);
    });
    dlg.el.insertBefore(bar, dlg.client);
    return '1';
  };
  ood.popupMenu = function (token, x, y, data) {
    boot(); closeMenus();
    const done = (id) => fire(-Number(token), 'MSGBOX', token, id);
    ood.menuDone = done;
    openMenu(menuTree(data), Number(x), Number(y), (id) => done(id), 0);
    return '1';
  };

  /* ---- images: Rexx sends each file once, as a data URL ------------------- */
  ood.images = new Map();
  ood.image = function (name, url) { ood.images.set(String(name), String(url)); return '1'; };
  ood.hasImage = (name) => (ood.images.has(String(name)) ? '1' : '0');

  /* ---- sound (v0.44.0): for Play() in the layer, and for games (asked for by lane game-mobile) -----
     soundLoad(name, url)    a WAV file as a data URL (PCM of 8, 16, 24 or 32 bits, or float); answers its length
                             in milliseconds, or '0' if it is no such file
     soundPlay(name, volume, pan, loop)   volume 0 to 1, pan -1 (left) to 1, loop 0 or 1; answers '1', or '0' if
                             the name is not loaded or the browser does not allow sound yet: it does so only after
                             a click or a key.  The same name may sound several times at once.
     soundStop(name)         ends every sound of that name; '' ends them all
     soundCount(name)        how many of that name are sounding */
  const sounds = new Map(); const sounding = new Set(); let audio = null;
  function wavBuffer(url) {
    const raw = atob(url.slice(url.indexOf(',') + 1)); const n = raw.length; const u = new Uint8Array(n);
    for (let i = 0; i < n; i++) u[i] = raw.charCodeAt(i);
    const v = new DataView(u.buffer); const tag = (p) => raw.substr(p, 4);
    if (n < 12 || tag(0) !== 'RIFF' || tag(8) !== 'WAVE') return null;
    let f = null; let data = -1; let size = 0;
    for (let p = 12; p + 8 <= n;) {
      const len = v.getUint32(p + 4, true); const at = p + 8;
      if (tag(p) === 'fmt ' && at + 16 <= n) {
        let kind = v.getUint16(at, true); if (kind === 0xFFFE && len >= 26 && at + 26 <= n) kind = v.getUint16(at + 24, true);
        f = { kind, ch: v.getUint16(at + 2, true), rate: v.getUint32(at + 4, true), bits: v.getUint16(at + 14, true) };
      }
      if (tag(p) === 'data') { data = at; size = Math.min(len, n - at); break; }
      p = at + len + (len % 2);
    }
    if (!f || data < 0 || f.ch < 1 || f.ch > 32 || f.rate < 3000 || f.rate > 384000) return null;
    const step = f.bits / 8;
    if (!(f.kind === 1 && [1, 2, 3, 4].includes(step)) && !(f.kind === 3 && [4, 8].includes(step))) return null;
    const frames = Math.floor(size / (step * f.ch)); if (frames < 1) return null;
    const get = f.kind === 3 ? (step === 4 ? (p) => v.getFloat32(p, true) : (p) => v.getFloat64(p, true))
      : step === 1 ? (p) => (u[p] - 128) / 128 : step === 2 ? (p) => v.getInt16(p, true) / 32768
        : step === 3 ? (p) => ((u[p] | u[p + 1] << 8 | u[p + 2] << 16) << 8 >> 8) / 8388608 : (p) => v.getInt32(p, true) / 2147483648;
    const buffer = new AudioBuffer({ length: frames, numberOfChannels: f.ch, sampleRate: f.rate });
    for (let c = 0; c < f.ch; c++) { const out = buffer.getChannelData(c); for (let i = 0, p = data + c * step; i < frames; i++, p += step * f.ch) out[i] = get(p); }
    return buffer;
  }
  ood.soundLoad = function (name, url) {
    let b = null; try { b = wavBuffer(String(url)); } catch (e) { b = null; }
    if (!b) { sounds.delete(String(name)); return '0'; }
    sounds.set(String(name), b); return String(Math.max(1, Math.round(b.duration * 1000)));
  };
  ood.soundPlay = function (name, volume, pan, loop) {
    const b = sounds.get(String(name)); if (!b) return '0';
    try {
      if (!audio) audio = new AudioContext();
      const touched = window.navigator.userActivation ? window.navigator.userActivation.hasBeenActive : true;
      if (audio.state !== 'running') { if (!touched) return '0'; audio.resume().catch(() => {}); }
      const num = (x, lo, hi, d) => { const k = x === undefined || x === '' ? d : Number(x); return Number.isFinite(k) ? Math.min(hi, Math.max(lo, k)) : d; };
      const src = audio.createBufferSource(); src.buffer = b; src.loop = String(loop) === '1';
      const gain = audio.createGain(); gain.gain.value = num(volume, 0, 1, 1);
      const where = num(pan, -1, 1, 0);                  // (v0.45.0: a panner in the middle plays a one-channel sound at 0.7 of its level)
      if (where === 0) src.connect(gain).connect(audio.destination);
      else { const side = audio.createStereoPanner(); side.pan.value = where; src.connect(gain).connect(side).connect(audio.destination); }
      const one = { name: String(name), src }; sounding.add(one); src.onended = () => sounding.delete(one);
      src.start(); return '1';
    } catch (e) { return '0'; }
  };
  ood.soundStop = function (name) {
    for (const s of [...sounding]) if (String(name) === '' || s.name === String(name)) { sounding.delete(s); try { s.src.stop(); } catch (e) { /* already ended */ } }
    return '1';
  };
  ood.soundCount = (name) => String([...sounding].filter((s) => s.name === String(name)).length);

  function paintButton(c) {                                   // the bitmap for the button's present state
    const b = c.bmp; if (!b) return;
    const m = c.main;
    const key = m.disabled && b.d ? b.d : c.down && b.s ? b.s : D.activeElement === m && b.f ? b.f : b.n;
    const url = ood.images.get(key);
    m.style.backgroundImage = url ? 'url("' + url + '")' : 'none';
    m.style.backgroundRepeat = 'no-repeat';
    m.style.backgroundSize = b.stretch ? '100% 100%' : 'auto';
    m.style.backgroundPosition = b.stretch ? '0 0' : c.bmpPos ? c.bmpPos[0] + 'px ' + c.bmpPos[1] + 'px' : 'center';   // setBitmapPosition: from the top left
    if (!b.frame) { m.style.border = '0'; m.style.backgroundColor = 'transparent'; }
    if (url) m.classList.add('ood-bmp');
  }

  ood.screen = () => W.innerWidth + ' ' + W.innerHeight;
  ood.setHandler = function (fn) { ood.handler = fn; return '1'; };
})(window);
::END

/* Orders for the sorts of a list-view's rows.  A pair is (key, uid). */
/* The queue of drawing calls (see gdiCall).  Its methods are guarded: two threads may
   draw at once, and a flush takes the calls in the order they were made. */
::class OodGdiQueue
::method init
  expose calls
  calls = .array~new
::method add                           -- the number of calls queued
  expose calls
  use arg call
  calls~append(call)
  return calls~items
::method items
  expose calls
  return calls~items
::method flush                         -- every queued call to web~gdiBatch, n at a time
  expose calls
  use arg web, n
  do while calls~items > 0
    if calls~items <= n then do
      batch = calls~makeString("L", "1e"x)
      calls = .array~new
    end
    else do
      batch = calls~section(1, n)~makeString("L", "1e"x)
      calls = calls~section(n + 1)
    end
    web~gdiBatch(batch)
  end

::class OodPairOrder
::method init
  expose ascending
  use arg ascending
::method compare
  expose ascending
  use arg left, right
  order = left[1]~compareTo(right[1])
  if left[1]~datatype("N") & right[1]~datatype("N") then order = sign(left[1] - right[1])
  if ascending then return order
  return -order
::class OodCallOrder
::method init
  expose dlg method param
  use arg dlg, method, param
::method compare
  expose dlg method param
  use arg left, right
  if param == .nil then answer = dlg~send(method, left[1], right[1])
  else answer = dlg~send(method, left[1], right[1], param)
  if \answer~datatype("W") then return 0
  return answer

/* From winrexxutil.cls (ooDialog Qt6 renderer, Claude (Opus 5.5) for Tom Dyer; CPL 1.0): RexxUtil
   functions that only ooRexx for Windows has.  Added here by tools/oodbuild.rex, unchanged. */
::routine SysIni public
  use arg file = "WIN.INI", app = "", key = "", value = .nil
  if file == "" then file = "WIN.INI"
  if app~caselessEquals("ALL:") | key~caselessEquals("ALL:") then
    raise syntax 98.900 array("SysIni ALL: is not provided off Windows (it fills the caller's stem)")
  lines = iniRead(file)
  first = 0; last = 0                                -- the section's header line and its last line
  do i = 1 to lines~items
    t = lines[i]~strip
    if t~left(1) == "[" then do
      if first > 0 then leave
      if t~substr(2)~left(t~length - 2)~strip~caselessEquals(app) & t~right(1) == "]" then first = i
    end
    if first > 0 & t \== "" then last = i
  end
  if key~caselessEquals("DELETE:") then do           -- the whole section
    if first = 0 then return ""
    do last - first + 1; lines~delete(first); end
    return iniWrite(file, lines)
  end
  at = 0
  do i = first + 1 to last while first > 0
    t = lines[i]
    if t~strip~left(1) == ";" then iterate
    if t~pos("=") > 0 then if t~left(t~pos("=") - 1)~strip~caselessEquals(key) then do; at = i; leave; end
  end
  if value == .nil then do                           -- read
    if at = 0 then return "ERROR:"
    t = lines[at]
    return t~substr(t~pos("=") + 1)~strip
  end
  if value~caselessEquals("DELETE:") then do
    if at > 0 then lines~delete(at)
    return iniWrite(file, lines)
  end
  if at > 0 then lines[at] = key"="value
  else if first > 0 then lines~insert(key"="value, last)
  else do
    if lines~items > 0 then if lines[lines~last]~strip \== "" then lines~append("")
    lines~append("["app"]")
    lines~append(key"="value)
  end
  return iniWrite(file, lines)

::routine iniRead
  use arg file
  lines = .array~new
  if \sysFileExists(file) then return lines
  s = .stream~new(file)
  do line over s~arrayIn
    lines~append(line~strip("T", "0d"x))
  end
  s~close
  return lines

::routine iniWrite
  use arg file, lines
  s = .stream~new(file)
  if s~open("write replace") \== "READY:" then return "ERROR:"
  started = .false
  do line over lines
    if \started & line~strip == "" then iterate        -- no blank lines before the first section
    started = .true
    s~lineOut(line)
  end
  s~close
  return ""
