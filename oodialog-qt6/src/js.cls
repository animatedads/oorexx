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
/* js.cls for ooDialog on Qt6 (Linux).
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-14.
 *
 * oodWeb.cls (Claude (Fable 5.2)) is written for ooRexx/WASM, where js.cls
 * is Josep Maria Blasco's bridge to the browser.  oodWeb.cls uses exactly
 * four things from it:
 *     .js~page["__ood"]               the renderer object
 *     .js~undefined                   "not loaded yet"
 *     .js~handler(target, message)    where the renderer's events go
 *     .js~nextEvent(seconds)          wait for one event; ~dispatch delivers it
 * This file supplies those four on Qt6, so oodWeb.cls and the generated
 * upstream ooDialog.cls run on Linux byte for byte as they run in the
 * browser.  The renderer is the native library oodqt (native/oodqt.cpp).
 * It is not a JavaScript bridge and offers nothing else of the real js.cls.
 */

::class "JS" public
::method page class
  expose page
  if \var("PAGE") then do
    page = .directory~new
    page["__ood"] = .OodQtRenderer~new
  end
  return page

::method undefined class
  expose undefined
  if \var("UNDEFINED") then undefined = .object~new
  return undefined

::method handler class
  use strict arg target, message
  return .OodQtHandler~new(target, message)

/* resourceProvider: the reader of binary Windows resources (.dll, .exe, .res) this renderer offers, or .nil.
 * It is alchemy's oorexx_win_resources (WinResources.cls), found on REXX_PATH; one reader serves every dialog.
 * The host's oodWeb.cls (src/host/oodWeb.cls, v0.19.0) gives it to .oodn before the program starts; a
 * patched oodWeb.cls (proposals/) would ask for it when a reader is needed and none was set. */
::method resourceProvider class
  expose provider
  if var("PROVIDER") then return provider
  provider = .nil
  file = SysSearchPath("REXX_PATH", "WinResources.cls")
  if file \== "" then do
    provider = .context~package~loadPackage(file)~findClass("WinResourceProvider")~new
  end
  return provider

/* Run Qt for up to SECONDS; .nil, or the next event. */
::method nextEvent class
  use arg seconds = 0
  record = oodqt_next(trunc(seconds * 1000))
  if record == "" then return .nil
  return .OodQtEvent~new(self~page["__ood"]~handler, record)


::class OodQtHandler public
::attribute target get
::attribute message get
::method init
  expose target message
  use strict arg target, message


::class OodQtEvent public
::method init
  expose handler fields
  use strict arg handler, record
  -- key, kind, id, code, then the extra, which keeps its own separators (a NOTIFY's parts)
  fs = "1F"x
  parse var record key (fs) kind (fs) id (fs) code (fs) extra
  fields = .array~of(key, kind, id, code, extra)
::method dispatch
  expose handler fields
  if handler == .nil then return
  handler~target~sendWith(handler~message, fields~section(1, 5))


/* The renderer: the messages of oodialog-web.js's __ood (15, then windowAt and deliver), answered by oodqt. */
::class OodQtRenderer public
::attribute handler get
::constant FS "1F"x
::constant RS "1E"x

::method setHandler
  expose handler
  use strict arg handler
  return "1"

::method create
  use strict arg spec, ctrls
  out = .array~of(self~record(spec))
  do c over ctrls
    out~append(self~record(c))
  end
  return oodqt_call("create", out~makeString("L", self~RS))

::method addControl
  use strict arg key, c
  return oodqt_call("addControl", key || self~FS || self~RS || self~record(c))

::method show;       return self~send("show", arg(1, "A"))
::method destroy;    return self~send("destroy", arg(1, "A"))
::method sub;        return self~send("sub", arg(1, "A"))
::method msg;        return self~send("msg", arg(1, "A"))
::method op;         return self~send("op", arg(1, "A"))
::method msgBox;     return self~send("msgBox", arg(1, "A"))
::method measure;    return self~send("measure", arg(1, "A"))
::method setMenu;    return self~send("setMenu", arg(1, "A"))
::method popupMenu;  return self~send("popupMenu", arg(1, "A"))
::method image;      return self~send("image", arg(1, "A"))
::method hasImage;   return self~send("hasImage", arg(1, "A"))
::method screen;     return oodqt_call("screen", "")
::method windowAt;   return self~send("windowAt", arg(1, "A"))     -- v0.21.0: the window at a point of the screen, "key id"
::method deliver;    return self~send("deliver", arg(1, "A"))      -- v0.20.0: a file handed to the user (name, mime, hex, title)
::method clipboard;  return self~send("clipboard", arg(1, "A"))    -- v0.30.0: the system clipboard (get, set TEXT, empty, has), for winsystm.cls
::method imagePPM                                                 -- v0.38.0: a picture's bytes (JPEG, PNG, GIF, BMP and what else Qt reads here) as a binary PPM,
  use strict arg bytes, maxWidth = 0, maxHeight = 0               -- "P6 w h 255", a newline, w*h*3 bytes R G B from the top: on white, turned by its EXIF orientation,
  in = SysTempFileName(self~tempDir"/oodqt-img-?????.in")          -- sRGB, made smaller (never larger) to fit maxWidth x maxHeight (0: no limit).  A failure answers a
  out = in~left(in~length - 3)"ppm"                               -- line "error: ...", so the answer starts with "P6" only when it is a picture.  (The ooPaint chat's call.)
  s = .stream~new(in)
  if s~open("write replace") \== "READY:" then return "error: cannot write a temporary file in" self~tempDir
  s~charOut(bytes); s~close
  answer = oodqt_call("imagePPM", in || self~FS || out || self~FS || maxWidth || self~FS || maxHeight)
  if answer == "" then do
    s = .stream~new(out)
    answer = "error: no picture was written"
    if s~open("read") == "READY:" then do
      answer = s~charIn(1, s~chars)
      s~close
    end
  end
  call SysFileDelete in
  call SysFileDelete out
  return answer
::method tempDir private
  dir = value("TMPDIR", , "ENVIRONMENT")
  if dir == "" then dir = "/tmp"
  return dir~strip("T", "/")
::method keyDown;    return self~send("keyDown", arg(1, "A"))      -- v0.24.0: is this virtual key held down now, 1 or 0
::method topDialog;  return self~send("topDialog", arg(1, "A"))    -- v0.24.0: the key of the top-level dialog in front, "" for none
::method typeof                                                   -- what this renderer has: oodWeb asks before it uses a call that came later
  use strict arg name                                             -- (gdiBatch: oodialog-wasm v0.37.0; gdiShow and the drop calls: v0.38.0, v0.39.0)
  if "gdiBatch gdiShow dropPath dropName dropSize dropFile dropFree clipboard imagePPM"~caselessWordPos(name) > 0 then return "function"
  if "soundLoad soundPlay soundStop soundCount"~caselessWordPos(name) > 0, oodqt_call("soundHere", "") == 1 then return "function"   -- v0.46.0: only where a sound could be heard
  return "undefined"
::method soundLoad;  return self~send("soundLoad", arg(1, "A"))    -- v0.46.0 (the page's v0.44.0): name, a WAV's data URL or file; its length in ms, or 0
::method soundPlay;  return self~send("soundPlay", arg(1, "A"))    -- name, volume 0 to 1, pan -1 to 1, loop 0 or 1; 1, or 0 if it cannot sound
::method soundStop;  return self~send("soundStop", arg(1, "A"))    -- name, "" for all
::method soundCount; return self~send("soundCount", arg(1, "A"))   -- how many of that name are sounding
::method gdiShow;    return oodqt_call("gdiShow", "")             -- v0.24.0 (the page's v0.39.0): what was drawn appears, every layer in one step
::method dropPath;   return self~send("dropPath", arg(1, "A"))    -- v0.24.0 (the page's v0.38.0): drop n's file i, its own name on disk
::method dropName;   return self~send("dropName", arg(1, "A"))
::method dropSize;   return self~send("dropSize", arg(1, "A"))
::method dropFile;   return self~send("dropFile", arg(1, "A"))    -- (n, i, at, len): base64
::method dropFree;   return self~send("dropFree", arg(1, "A"))
::method gdiBatch                                                 -- v0.37.0: drawing calls in one, apart by 1E, fields by 1D; sent raw, not through send,
  use strict arg batch                                            -- since a call's values keep the page's separator 1F, which send would make 1D
  return oodqt_call("gdiBatch", batch)

::method send private
  use strict arg name, args
  parts = .array~new
  do i = 1 to args~last
    -- an argument may hold the page's own separator (text SEP opts, a row's cells): 1D stands for it on the wire
    if args~hasIndex(i) then parts~append(args[i]~string~changeStr(self~FS, "1D"x))
    else parts~append("")
  end
  return oodqt_call(name, parts~makeString("L", self~FS))

/* a StringTable or Directory as "name=value" fields */
::method record private
  use strict arg table
  out = .array~new
  do name over table~allIndexes
    value = table[name]
    if value == .nil then value = ""
    out~append(name"="value~string)
  end
  return out~makeString("L", self~FS)

-- SysIni and winsystm.cls: from ooDialog/WASM v0.43.1 the layer carries the only copies (v0.35.0): SysIni inside its
-- oodWeb.cls, winsystm.cls in its dist/.  This renderer wrote them (v0.30.0 to v0.32.1) and sends changes to the
-- WASM chat as diffs.  winsystm.cls's WindowsClipboard calls this renderer's clipboard below.
::routine oodqt_call public external "LIBRARY oodqt oodqt_call"
::routine oodqt_next public external "LIBRARY oodqt oodqt_next"
