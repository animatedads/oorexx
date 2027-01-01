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

/* OodAndroidWire.cls -- the wire under the .Android class of the oorexx_android
   app, on the emulated phone.  That class (its android.cls) sends every
   operation through two routines of the app, AndroidBatch and AndroidEvent.
   Here are two routines of the same names that keep the views in
   OodPhoneModel.cls and show them in OodAndroidPhone.cls's window.  So their
   android.cls runs on a computer and in the browser as it is, with all it
   has: the studio gives a program their file with its last lines (the two
   external routines) left out and this file required instead.

   The wire (their words): records apart by 1E, fields by 1F, the operation's
   name first; one answer a record comes back, 1E between; an answer that
   starts with 01 is an error.  An event is "id 1F name 1F extra".
   An operation not known here answers "" and is named once on the error
   stream: their package moves fast, and a program should not stop for a
   refinement of looks.

   Without a window (.OodPhone~headless = an object): when no event waits,
   the object is sent idle; it does the next thing a finger would and answers
   .true, or .false when it has no more to do.
   Design: docs/ANDROID.md.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2). */

::routine AndroidBatch public
  use strict arg batch
  return .OodPhoneWire~batch(batch)
::routine AndroidEvent public
  use strict arg ms = 0
  return .OodPhoneWire~event(ms)
::routine oodAndroidFor public            -- their android.cls's text, made to stand on this file
  use strict arg text
  text = text~changeStr("0d0a"x, "0a"x)
  at = text~pos("::routine AndroidBatch public external")
  if at = 0 then raise syntax 93.900 array("this android.cls does not take AndroidBatch from the app: it cannot be put on the emulated phone")
  out = .array~new
  do l over text~makeArray("0a"x)
    if l~pos("::routine Android") = 1 & l~pos(" external ") > 0 then iterate
    out~append(l)
  end
  out~append('::requires "OodAndroidWire.cls"')
  return out~makeString("L", "0a"x) || "0a"x
::routine oodAndroidClsFile public        -- where oorexx_android's android.cls is: beside this file, in ANDROID_CLS, or in the newest package of the estate; "" none
  here = filespec("location", .context~package~name)
  f = value("ANDROID_CLS", , "ENVIRONMENT")
  if f \== "" then if SysIsFile(f) then return f
  if SysIsFile(here"android.cls") then return here"android.cls"
  estate = value("ESTATE_PACKAGES", , "ENVIRONMENT")
  if estate == "" then return ""
  call SysFileTree estate || .File~separator || "oorexx_android_v*", "p.", "DO"
  best = ""; bestN = -1
  do i = 1 to p.0
    parse value p.i~substr(p.i~lastPos("-dev") + 4) with n "-" .
    if \n~dataType("W") then iterate
    if n > bestN then if SysIsFile(p.i"/assets/rexx/android.cls") then do; best = p.i"/assets/rexx/android.cls"; bestN = n; end
  end
  return best

::class OodPhoneWire public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-31"
::attribute views class get               -- the wire's number -> the view
::method init class
  expose views unknown window
  views = .directory~new; unknown = .set~new; window = .nil
::method begin class                      -- the phone on the wire, as taken up new
  expose views unknown window
  self~close
  h = .OodPhone~headless
  .OodPhone~reset
  .OodPhone~headless = h
  .OodPhone~wire = .queue~new
  views = .directory~new; unknown = .set~new
::method close class                      -- its window away (the program has ended)
  expose window
  if window \== .nil then .OodPhone~phone("oodPhoneEnd")~call
  window = .nil
::method show class private               -- the window, once there is something to show
  expose window
  if window \== .nil | .OodPhone~headless \== .nil then return
  window = .OodPhone~phone("oodPhoneStart")~call
  do 100 while .OodPhone~screen == .nil; call SysSleep 0.02; end   -- (up before the program goes on: its first paint is seen)
::method batch class
  use strict arg batch
  if .OodPhone~wire == .nil then self~begin
  answers = .array~new
  do record over self~split(batch, "1E"x)
    answers~append(self~answer(self~split(record, "1F"x)))
  end
  self~show
  .OodPhone~flush
  return answers~makeString("L", "1E"x)
::method split class private              -- (makeArray would lose an empty last field)
  use strict arg text, mark
  out = .array~new; from = 1
  do forever
    at = text~pos(mark, from)
    if at = 0 then do; out~append(text~substr(from)); return out; end
    out~append(text~substr(from, at - from)); from = at + 1
  end
::method answer class private
  use strict arg f
  signal on syntax name failed
  return self~op(f)
failed:
  c = condition("O"); t = c~message
  if c~additional \== .nil then if c~additional~items > 0 then t = c~additional[1]
  return "01"x || t
::method v class private                  -- the view of a record
  expose views
  use strict arg f
  x = views[f[2]]
  if x == .nil then raise syntax 93.900 array("there is no view" f[2])
  return x
::method at class private                 -- a field, "" when it is not there
  use strict arg f, n
  if n > f~items then return ""
  return f[n]~changeStr("1D"x, "1F"x)
::method op class private
  expose views unknown
  use strict arg f
  P = .OodPhone; name = f[1]
  select case name
    when "" then return ""
    when "view.new" then do
      parent = .nil
      if self~at(f, 4) \== "" & self~at(f, 4) \== 0 then parent = views[f[4]]
      x = P~view(f[3], parent); x~wireId(f[2])
      views[f[2]] = x
    end
    when "view.place" then self~v(f)~place(f[3], f[4], f[5], f[6])
    when "view.text" then self~v(f)~setText(self~at(f, 3))
    when "view.check" then self~v(f)~setChecked(self~at(f, 3) == 1)
    when "view.items" then self~v(f)~items = f~section(3)
    when "view.select" then self~v(f)~setSelected(self~number(self~at(f, 3)))
    when "view.columns" then do
      t = .array~new; w = .array~new
      do c over f~section(3); parse var c title "09"x width; t~append(title); w~append(self~number(width, 120)); end
      self~v(f)~columns(t, w)
    end
    when "view.rows" then do
      rows = .array~new
      do r over f~section(3); rows~append(self~split(r, "09"x)); end
      self~v(f)~rows = rows
    end
    when "view.value" then do
      x = self~v(f)
      if self~at(f, 4) \== "" then x~max = self~number(f[4], 100)
      x~setValue(self~number(self~at(f, 3)))
    end
    when "view.hint" then self~v(f)~hint = self~at(f, 3)
    when "view.image" then self~v(f)~image = self~at(f, 3)
    when "view.focus" then self~v(f)~focus
    when "view.gravity" then self~v(f)~gravity(self~at(f, 3))
    when "view.itemfont" then self~v(f)~itemFont(self~number(self~at(f, 3), 14))
    when "view.compact", "view.lines", "view.order" then nop
    when "view.enable" then self~v(f)~enabled = (self~at(f, 3) == 1)
    when "view.show" then self~v(f)~visible = (self~at(f, 3) == 1)
    when "view.font" then self~v(f)~font(self~number(self~at(f, 3), 14), self~at(f, 4) == 1, self~at(f, 5) == 1)
    when "view.color" then self~v(f)~color(self~at(f, 3), self~at(f, 4))
    when "view.on" then self~v(f)~wants~put(self~at(f, 3))
    when "view.click" then P~tap(self~v(f))
    when "view.remove" then do; x = views[f[2]]; if x \== .nil then do; P~forget(x); views~remove(f[2]); end; end
    when "view.get" then do
      x = self~v(f)
      select case self~at(f, 3)
        when "text" then return x~text
        when "checked" then return x~isChecked + 0
        when "selected" then return x~selected
        when "value" then return x~value
        when "size" then return x~rect[3] x~rect[4]
        when "pixel" then return "#00000000"
        otherwise raise syntax 93.900 array("view.get does not know" self~at(f, 3))
      end
    end
    when "view.popup" then do             -- a menu at a view: the answer is the root's event "popup"
      items = f~section(4)
      if P~headless \== .nil then n = self~asked("POPUPANSWER", items, 0)
      else n = P~phone("oodPhoneChoose")~call(P~titleText, items)
      P~wire~queue("0" || "1F"x || "popup" || "1F"x || f[3] n)
    end
    when "canvas.draw" then self~v(f)~sendWith("draw", f~section(3))
    when "canvas.save" then raise syntax 93.900 array("the emulated phone keeps no picture of a canvas")
    when "root.clear" then do; P~clear; P~menuItems = .array~new; views~empty; end
    when "root.size" then do; z = P~rootSize; return z[1] z[2]; end
    when "root.color" then P~rootColor(self~at(f, 2))
    when "device.back" then P~backWanted = (self~at(f, 2) == 1)   -- (v0.100) the Back key is the program's
    when "device.info" then do
      out = .array~new; d = P~info
      do k over d~allIndexes~sort; out~append(self~infoName(k)"="d[k]); end
      return out~makeString("L", "0a"x)
    end
    when "device.toast" then P~toast(self~at(f, 2))
    when "device.title" then P~title(self~at(f, 2))
    when "device.keyboard" then do
      if self~at(f, 2) == "show" then do
        if self~at(f, 3) \== "" & self~at(f, 3) \== 0 then P~focused = views[f[3]]
        P~keyboard(.true)
      end
      else P~keyboard(.false)
    end
    when "device.menu" then P~menuItems = f~section(2)
    when "device.dialog" then do          -- a box: the answer is the root's event "dialog"
      n = P~messageBox(self~at(f, 4), self~at(f, 3), self~at(f, 5), self~at(f, 6), self~at(f, 7))
      P~wire~queue("0" || "1F"x || "dialog" || "1F"x || f[2] n)
    end
    when "device.pick" then P~wire~queue("0" || "1F"x || "picked" || "1F"x || f[2] P~pickFile(self~at(f, 3)))
    when "device.date" then do
      d = self~at(f, 3); if d == "" then d = date("S")~left(4)"-"date("S")~substr(5, 2)"-"date("S")~right(2)
      if P~headless \== .nil then got = self~asked("DATEANSWER", d, d)
      else got = P~phone("oodPhoneLine")~call("yyyy-mm-dd", d)
      if got == .nil then got = ""
      P~wire~queue("0" || "1F"x || "date" || "1F"x || f[2] got)
    end
    when "clipboard.get" then return P~clipboard
    when "clipboard.set" then P~clipboard = self~at(f, 2)
    when "text.measure" then do; z = P~measure(self~at(f, 3), self~number(self~at(f, 2), 14)); return z[1] z[2]; end
    when "image.has" then return 0
    when "image.put" then return "0 0 0"
    otherwise do
      if \unknown~hasItem(name) then do
        unknown~put(name)
        .error~say("Android (emulated): the operation" name "is not known here; it does nothing.")
      end
    end
  end
  return ""
::method infoName class private           -- (a directory's indexes are in capitals; the app's names are not)
  use strict arg k
  names = "sdk release model manufacturer abi locale density widthPx heightPx timezone filesDir cacheDir"
  i = names~caselessWordPos(k)
  if i > 0 then return names~word(i)
  return k~lower
::method number class private
  use strict arg text, default = 0
  if text~dataType("N") then return text~format(, 0)
  return default
::method asked class private              -- (tests) what the headless object answers, if it has that method
  use strict arg method, given, default
  h = .OodPhone~headless
  if h~hasMethod(method) then return h~send(method, given)
  return default
/* an event for the program: waits up to ms milliseconds; "" when none came */
::method event class
  expose window
  use strict arg ms
  P = .OodPhone
  if P~wire == .nil then self~begin
  q = P~wire
  if q~items > 0 then return q~pull
  if P~headless \== .nil then do
    if ms = 0 then return ""               -- (a look only: the script's next step is for a wait)
    if P~headless~idle == .false then if q~items = 0 then raise syntax 93.900 array("the emulated phone's script has no more to do, and the program still waits")
    if q~items > 0 then return q~pull
    return ""
  end
  self~show
  from = time("F")
  do forever
    if q~items > 0 then return q~pull
    if P~closed then do; window = .nil; raise halt; end   -- the person closed the phone: the program ends
    if (time("F") - from) / 1000 >= ms then return ""
    call SysSleep 0.02
  end

::requires "OodPhoneModel.cls"
