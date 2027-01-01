/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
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
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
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

/* OodPhoneModel.cls -- an emulated phone: its screen, its views, what a finger
   does, without a window (OodAndroidPhone.cls draws it).  Two ways to it:
   - OodAndroidWire.cls: the two routines under the .Android class of the
     oorexx_android app (AndroidBatch, AndroidEvent), so that its android.cls
     runs here as it is;
   - OodAndroidPreview.cls: .Android itself with the messages it had at
     0.1-dev14, for when that package is not there.
   What it leaves out: a canvas's savePicture and pixel, pictures in image
   views (a box with the file's name), scrolling.  Density is 1: a pixel is a dp.
   For tests without a window: .OodPhone~headless = an object.
   Design: docs/ANDROID.md.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2). */

::class OodPhone public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-31"
::attribute headless class                -- .nil: a window
::attribute views class get
::attribute width class get               -- the screen, in dp
::attribute height class get
::attribute keyboardUp class get
::attribute titleText class get
::attribute toastText class
::attribute rootBack class get
::attribute backWanted class              -- the program wants the Back key (v0.100)
::attribute stopped class get
::attribute focused class                 -- the view that has the keys, or .nil
::attribute screen class                  -- the surface that shows it, or .nil
::attribute said class get                -- what was shown in boxes and toasts (tests read it)
::attribute wire class                    -- .nil: a view's event goes to its handler; a queue: it waits there as a record of the wire (OodAndroidWire.cls)
::attribute menuItems class               -- the program's own entries in the app's menu
::attribute closed class                  -- the window was closed by the person
::method init class
  expose views width height keyboardUp titleText toastText rootBack stopped focused screen headless handlers clip said
  views = .array~new; width = 360; height = 640; keyboardUp = .false; titleText = "ooRexx"; toastText = ""
  rootBack = "#FAFAFA"; stopped = .false; focused = .nil; screen = .nil; headless = .nil; handlers = .directory~new; clip = ""
  said = .array~new
  self~wire = .nil; self~menuItems = .array~new; self~closed = .false; self~backWanted = .false
::method reset class                      -- as a phone that has just been taken up (a new run)
  expose headless
  h = headless
  self~init
  headless = h
::method phone class                      -- a routine of the window's file (it needs ooDialog; this file does not, so that tests run without)
  use strict arg name
  return .context~package~loadPackage("OodAndroidPhone.cls")~findPublicRoutine(name)
/* ---- the device ---- */
::method info class
  d = .directory~new
  d["sdk"] = 0; d["release"] = "emulated"; d["model"] = "Emulated phone"; d["manufacturer"] = "ooDialog Designer"; d["abi"] = "none"
  d["locale"] = "en-GB"; d["density"] = 1; d["widthPx"] = self~width; d["heightPx"] = self~height; d["timezone"] = "UTC"
  d["filesDir"] = "."; d["cacheDir"] = "."
  return d
::method value class
  use strict arg name
  v = self~info[name]
  if v == .nil then return ""
  return v
::method locale class;   return "en-GB"
::method model class;    return "Emulated phone"
::method sdk class;      return 0
::method density class;  return 1
::method widthPx class;  return self~width
::method heightPx class; return self~height
::method dp class;       use strict arg units;  return format(units, , 0)
::method toDp class;     use strict arg pixels; return format(pixels, , 0)
::method toast class
  expose toastText said
  use strict arg text
  toastText = text; said~append("toast:" text)
  self~flush
::method title class
  expose titleText
  use strict arg titleText
  self~flush
::method clipboard class
  expose clip
  return clip
::method "clipboard=" class
  expose clip
  use strict arg clip
::method measure class
  use strict arg text, size = 14
  return .array~of(format(text~length * size * 0.55, , 0), format(size * 1.35, , 0))
::method showKeyboard class
  use arg view = .nil
  if view \== .nil then self~focused = view
  self~keyboard(.true)
::method hideKeyboard class
  self~keyboard(.false)
::method messageBox class
  expose said headless
  use strict arg text, title = "", first = "OK", second = "", third = ""
  said~append("box:" text)
  if headless \== .nil then do
    if headless~hasMethod("BOXANSWER") then return headless~boxAnswer(text)
    return 1
  end
  return self~phone("oodPhoneAsk")~call(title, text, .array~of(first, second, third))
::method pickFile class
  expose headless
  use strict arg mime = "*/*"
  if headless \== .nil then return ""
  return self~phone("oodPhonePick")~call
::method rootSize class                   -- what is left of the screen: less its bars, less the keyboard
  expose width height keyboardUp
  h = height - self~barsHeight
  if keyboardUp then h = h - self~keyboardHeight
  return .array~of(width, max(40, h))
::method barsHeight class                 -- the status bar and the app's own bar with its tabs
  return 24 + 48
::method keyboardHeight class
  expose width height
  if width > height then return height % 2
  return 260
::method rootColor class
  expose rootBack
  use strict arg rootBack
::method onRoot class
  expose handlers
  use strict arg name, target, message
  handlers[name~lower] = .array~of(target, message)
  if name~lower == "back" then self~backWanted = .true
::method rootHandler class
  expose handlers
  use strict arg name
  return handlers[name~lower]
/* ---- views ---- */
::method view class
  expose views
  use strict arg kind, parent = .nil
  known = "label button edit memo check radio list combo progress slider image panel scroll canvas table"
  if known~wordPos(kind~lower) = 0 then raise syntax 98.900 array("Android: view.new: no kind of view is called" kind)
  v = .OodPhoneView~new(views~items + 1, kind~lower, parent)
  views~append(v)
  return v
::method clear class
  expose views handlers focused
  views = .array~new; handlers = .directory~new; focused = .nil
  self~flush
::method forget class
  expose views
  use strict arg v
  i = views~index(v)
  if i \== .nil then views~delete(i)
  do w over views~makeArray                -- (v0.100) a panel goes with what stands on it
    if w~parent == v then self~forget(w)
  end
  if self~focused == v then self~focused = .nil
::method flush class                      -- shown as it is now
  expose screen
  if screen \== .nil then screen~redraw
  return self
::method waiting class
  return 0
::method post class
  raise syntax 98.900 array("Android: the emulated phone has no wire: use the views' own messages")
::method ask class
  raise syntax 98.900 array("Android: the emulated phone has no wire: use the views' own messages")
::method nextEvent class
  raise syntax 98.900 array("Android: the emulated phone gives events in ~pump only")
::method pump class
  expose stopped headless
  stopped = .false
  if headless \== .nil then do; headless~pumped; return; end
  self~phone("oodPhoneShow")~call
  stopped = .true
::method stop class
  expose stopped
  stopped = .true
/* ---- what a finger does (the window's surface, and tests) ---- */
::method fire class                       -- an event of a view (.nil: the screen's) to its handler; .true if there was one
  expose said
  use strict arg view, name, extra = ""
  if self~wire \== .nil then do           -- on the wire: a record for the program's loop, if it asked for this event
    id = 0
    if view \== .nil then do
      if \view~wants~hasItem(name) then return .false
      id = view~id
    end
    self~wire~queue(id || "1F"x || name || "1F"x || extra)
    return .true
  end
  if view == .nil then h = self~rootHandler(name)
  else h = view~handlerFor(name)
  if h == .nil then return .false
  signal on syntax name failed
  h[1]~sendWith(h[2], .array~of(view, extra))
  return .true
failed:
  c = condition("O")
  t = c~message; if t == .nil then t = c~errorText
  self~toastText = "Error" c~rc":" t
  said~append("error:" t)
  say "Android (emulated):" name "of" h[2]": error" c~code":" t
  return .true
::method tap class
  use strict arg v
  if \v~isEnabled | \v~isVisible then return
  select case v~kind
    when "check" then do; v~setChecked(\v~isChecked); self~fire(v, "change", v~isChecked); end
    when "radio" then do
      if \v~isChecked then do
        do o over self~views; if o~kind == "radio" & o~parent == v~parent then o~setChecked(.false); end
        v~setChecked(.true)
        self~fire(v, "change", 1)
      end
    end
    when "edit", "memo" then do; self~focused = v; self~keyboard(.true); end
    otherwise nop
  end
  self~fire(v, "click")
  self~flush
::method type class                       -- into the view that has the keys ("08"x takes one off)
  use strict arg text, v = (self~focused)
  if v == .nil then return
  t = v~text
  do i = 1 to text~length
    c = text~substr(i, 1)
    if c == "08"x then t = t~left(max(0, t~length - 1))
    else if c == "0a"x & v~kind == "edit" then nop
    else t = t || c
  end
  v~setText(t)
  self~fire(v, "change", t)
  self~flush
::method choose class                     -- an item of a list or a combo
  use strict arg v, n
  if n < 1 | n > v~rowCount then return
  v~setSelected(n)
  self~fire(v, "select", n)
  self~flush
::method slide class
  use strict arg v, value
  v~setValue(max(0, min(v~maxValue, value)))
  self~fire(v, "change", v~value)
  self~flush
::method touch class                      -- "down x y", "move x y", "up x y": pixels in the view
  use strict arg v, what
  self~fire(v, "touch", what)
::method menuChosen class                 -- an entry of the program's menu, by number
  use strict arg n
  if n < 1 | n > self~menuItems~items then return
  self~fire(.nil, "menu", n self~menuItems[n])
  self~flush
::method turn class                       -- the phone turned, or another size: the screen is told
  expose width height
  use strict arg w = (height), h = (width)
  width = w; height = h
  self~resized
::method keyboard class
  expose keyboardUp
  use strict arg up
  if up == keyboardUp then return
  keyboardUp = up
  self~resized
::method resized class private
  z = self~rootSize
  self~fire(.nil, "resize", z[1] z[2])
  self~flush

::class OodPhoneView public
::attribute id get
::attribute kind get
::attribute parent get
::attribute rect get                      -- .array~of(x, y, w, h) in its parent, pixels
::attribute itemList get
::attribute hintText get
::attribute imagePath get
::attribute fontSize get
::attribute bold get
::attribute mono get
::attribute fore get
::attribute back get
::attribute commands get                  -- a canvas's, as given
::attribute maxValue get
::attribute wants get                     -- the events the program asked for (on the wire)
::attribute across                        -- where its text stands: left, center, right
::attribute rowSize                       -- the text size of a list's or table's rows; 0: Android's own
::attribute titles get                    -- a table's columns: titles and widths
::attribute widths get
::attribute rowList get                   -- a table's rows: arrays of cells
::method module_version;     return "0.1.0"
::method module_lastChanged; return "2026-12-31"
::method init
  expose id kind parent rect txt on items sel val maxValue hintText imagePath enabledNow visibleNow fontSize bold mono fore back handlers commands itemList wants titles widths rowList
  wants = .set~new; titles = .array~new; widths = .array~new; rowList = .array~new
  use strict arg id, kind, parent = .nil
  rect = .array~of(0, 0, 0, 0); txt = ""; on = .false; itemList = .array~new; sel = 0; val = 0; maxValue = 100
  hintText = ""; imagePath = ""; enabledNow = .true; visibleNow = .true; fontSize = 14; bold = .false; mono = .false
  fore = ""; back = ""; handlers = .directory~new; commands = .array~new
  self~across = "left"; self~rowSize = 0
  if kind == "button" then self~across = "center"
::method place
  expose rect
  use strict arg left, top, width, height
  rect = .array~of(left, top, width, height)
  return self
::method placePx
  forward message "PLACE"
::method origin                           -- its top left on the screen's root
  expose rect parent
  if parent == .nil then return .array~of(rect[1], rect[2])
  o = parent~origin
  return .array~of(o[1] + rect[1], o[2] + rect[2])
::method "text="
  expose txt
  use strict arg t
  txt = t~string
::method setText;  expose txt; use strict arg txt
::method text;     expose txt; return txt
::method checked;  expose on;  return on
::method isChecked; expose on; return on
::method "checked="
  expose on
  use strict arg flag
  on = (flag == 1)
::method setChecked; expose on; use strict arg on
::method "items="
  expose itemList sel
  use strict arg given
  itemList = .array~new
  do i over given; itemList~append(i~string); end
  if sel > itemList~items then sel = 0
  if self~kind == "combo" & sel = 0 & itemList~items > 0 then sel = 1   -- (a combo takes its first item, without an event: oorexx_android 0.1-dev14)
::method selected;   expose sel; return sel
::method "selected="
  expose sel
  use strict arg sel
::method setSelected; expose sel; use strict arg sel
::method value;      expose val; return val
::method "value="
  expose val
  use strict arg val
::method setValue;   expose val; use strict arg val
::method "max="
  expose maxValue
  use strict arg maxValue
::method "hint="
  expose hintText
  use strict arg hintText
::method "image="
  expose imagePath
  use strict arg imagePath
::method focus
  .OodPhone~focused = self
::method draw
  expose commands
  do c over arg(1, "A"); commands~append(c); end
  if commands~items > 4000 then commands = commands~section(commands~items - 3000)   -- (a picture is kept on a phone; here its last strokes)
  return self
::method savePicture
  raise syntax 98.900 array("Android: canvas.save: the emulated phone keeps no picture")
::method pixel
  return "#00000000"
::method size
  expose rect
  return .array~of(rect[3], rect[4])
::method columns                          -- a table's: titles, and widths in dp (120 where none is given)
  expose titles widths
  use strict arg titles, given = (.array~new)
  widths = .array~new
  do i = 1 to titles~items
    w = given[i]; if w == .nil then w = 120
    widths~append(w)
  end
  return self
::method "rows="
  expose rowList sel
  use strict arg rowList
  if sel > rowList~items then sel = 0
::method rowCount                         -- of a list or a table
  expose rowList itemList kind
  if kind == "table" then return rowList~items
  return itemList~items
::method rowHeight                        -- in dp
  expose kind
  if self~rowSize > 0 then return format(self~rowSize * 1.9, , 0)
  if kind == "table" then return 40
  return 48
::method gravity
  use strict arg across, down = "middle"
  self~across = across~lower
  return self
::method itemFont
  use strict arg size
  self~rowSize = size
  return self
::method compact
  return self
::method lines
  return self
::method toBack
  return self
::method toFront
  return self
::method wireId                           -- (the wire's own number for it)
  expose id
  use strict arg id
::method "enabled="
  expose enabledNow
  use strict arg flag
  enabledNow = (flag == 1)
::method isEnabled; expose enabledNow; return enabledNow
::method "visible="
  expose visibleNow
  use strict arg flag
  visibleNow = (flag == 1)
::method isVisible
  expose visibleNow parent
  if \visibleNow then return .false
  if parent \== .nil then return parent~isVisible
  return .true
::method font
  expose fontSize bold mono
  use strict arg fontSize, bold = .false, mono = .false
  return self
::method color
  expose fore back
  use strict arg f, b = ""
  if f \== "" then fore = f
  if b \== "" then back = b
  return self
::method on
  expose handlers
  use strict arg name, target, message
  handlers[name~lower] = .array~of(target, message)
  return self
::method handlerFor
  expose handlers
  use strict arg name
  return handlers[name~lower]
::method click
  .OodPhone~tap(self)
::method remove
  .OodPhone~forget(self)
