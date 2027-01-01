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

/* OodStudioBridge.cls -- the design (OodDesign) as the native designer's
   canvas and property grid see it, and their changes back as the design's
   own calls.  No dialog: tested by t18_studio.rex.

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::requires "OodDesigner.cls"
::requires "OodUi.cls"
::requires "OodPropertyGrid.cls"
::requires "OodFormCanvas.cls"

::class OodStudioBridge public
::method module_version class
  return "0.2.0"
::method module_lastChanged class
  return "2026-12-12"
::method module_version
  return "0.2.0"
::method module_lastChanged
  return "2026-12-12"
::attribute design
::attribute lang                            -- the language the form is shown in ("" its base; v0.55)
::method init
  use strict arg design
  self~design = design
::method boolKeys class                   -- properties that are 0 or 1
  return "checked groupstart resizable erase enabled grayed bold"
::method label                            -- a property's label: the designer's own text, or the key
  use strict arg key
  return self~class~labelOf(key)
::method labelOf class
  use strict arg key
  t = .OodUi~text("prop."key)
  if t == "<prop."key">" then return key
  return t
::method kindLabel
  use strict arg type
  t = .OodUi~text("kind."type)
  if t~left(1) == "<" then return .OodCatalog~kind(type)~label
  return t
::method paletteKinds                     -- .array of types, the palette's order
  out = .array~new
  do t over .OodCatalog~order
    if .OodCatalog~kind(t)~palette then out~append(t)   -- (a component's object is not: v0.57)
  end
  return out
::method canvasModel                      -- a new OodCanvasModel of the design's visual controls
  d = self~design
  m = .OodCanvasModel~new(d~getProp("form", "w"), d~getProp("form", "h"), d~getProp("form", "title"))
  m~screen = d~getProp("form", "target") == "android"
  m~back = d~getProp("form", "back")
  do c over d~controls
    if c~kind~nonvisual then iterate
    m~add(self~itemFor(c))
  end
  self~chrome(m)
  return m
::method chrome                           -- the menu bar, the tray and the code marks (v0.52: the page's)
  use strict arg m
  d = self~design
  bar = .array~new; tray = .array~new; marks = .directory~new
  do c over d~controls
    n = 0
    do ev over d~eventNames(c~name)~makeArray(" ")
      if ev \== "" then if d~getEventCode(c~name, ev) \== "" then n += 1
    end
    if n > 0 then marks[c~name~upper] = n
    if \c~kind~nonvisual then iterate
    if c~type == "TIMER" then tray~append(.array~of(c~name, .OodUi~text("studio.tray.timer", c~name, c~prop("interval"))))
    else do
      p = c~prop("popup")~changeStr("&", "")
      t = c~prop("text")~changeStr("&", "")
      if t == "-" then t = "----"
      tray~append(.array~of(c~name, .OodUi~text("studio.tray.menu", c~name, p, t)))
      if c~type == "MENUITEM" then if \bar~hasItem(c~prop("popup")) then bar~append(c~prop("popup"))
    end
  end
  m~menuBar = bar; m~tray = tray; m~marks = marks
  self~applyLanguage(m)
::method applyLanguage                    -- the form's texts in the language shown (v0.55: the page's language view)
  use strict arg m
  l = self~lang
  if l == .nil | l == "" | l == "LANG" then return
  signal on syntax name none
  text = self~design~textsIn(l)
  signal off syntax
  do line over text~makeArray("0a"x)
    parse var line key "09"x val
    if key == "" then iterate
    owner = key~left(key~lastPos(".") - 1); prop = key~substr(key~lastPos(".") + 1)
    if owner~caselessEquals("form") then do; if prop == "title" then m~title = val; iterate; end
    it = m~item(owner)
    if it \== .nil & prop == "text" then it~text = val~changeStr("&", "")
    if prop == "popup" then do i = 1 to m~menuBar~items
      c = self~design~control(owner)
      if c \== .nil then if m~menuBar[i] == c~prop("popup") then m~menuBar[i] = val
    end
  end
none:
  return
::method itemFor
  use strict arg c
  it = .OodCanvasItem~new(c~name, c~type, c~x, c~y, c~w, c~h, self~shownText(c))
  it~data = c~name
  self~screenFacts(it, c)
  return it
::method screenFacts private               -- (v0.98) what a screen's view is drawn from: its page and its properties
  use strict arg it, c
  it~page = ""; it~more = .nil
  if self~design~getProp("form", "target") \== "android" then return
  more = .directory~new
  do key over "opts tip checked items nodes columns rows max pos tabs page fontsize bold colour back"~makeArray(" ")
    if self~design~propNames(c~name)~wordPos(key) > 0 then more[key] = c~prop(key)
  end
  it~more = more
  if more["page"] \== .nil then it~page = more["page"]
::method shownText private
  use strict arg c
  if c~kind~props~wordPos("text") > 0 then return c~prop("text")~changeStr("&", "")
  return ""
::method syncModel                        -- the canvas model brought in line with the design (places, texts, added, gone)
  use strict arg m
  d = self~design
  m~formW = d~getProp("form", "w"); m~formH = d~getProp("form", "h"); m~title = d~getProp("form", "title")
  m~screen = d~getProp("form", "target") == "android"
  m~back = d~getProp("form", "back")
  keep = .set~new
  do c over d~controls
    if c~kind~nonvisual then iterate
    keep~put(c~name~upper)
    it = m~item(c~name)
    if it == .nil then do; m~add(self~itemFor(c)); iterate; end
    it~kind = c~type; it~x = c~x; it~y = c~y; it~w = c~w; it~h = c~h; it~text = self~shownText(c)
    self~screenFacts(it, c)
  end
  gone = .array~new
  do it over m~items
    if \keep~hasIndex(it~id~upper) then gone~append(it)
  end
  do it over gone; m~remove(it); end
  self~chrome(m)
  return m
::method properties                       -- an OodPropertySet for a control's name, or "form"
  use strict arg name
  d = self~design
  ps = .OodPropertySet~new
  isForm = name~caselessEquals("form")
  do key over d~propNames(name)~makeArray(" ")
    v = d~getProp(name, key)
    kind = "TEXT"; choices = .nil
    select
      when wordPos(key, "x y w h") > 0 then kind = "NUMBER"
      when wordPos(key, .OodStudioBridge~boolKeys) > 0 then do
        kind = "BOOL"
        v = (v == 1)
      end
      when key == "colour" | key == "back" then kind = "COLOUR"   -- (v0.99)
      when key == "role" then do
        kind = "CHOICE"
        choices = .array~of("=(none)", "OK=" || .OodUi~text("prop.role.ok"), "CANCEL=" || .OodUi~text("prop.role.cancel"))
      end
      otherwise nop
    end
    cat = .OodUi~text("prop.form")
    if \isForm then select
      when wordPos(key, "name") > 0 then cat = "1"
      when wordPos(key, "x y w h") > 0 then cat = "2"
      otherwise cat = "3"
    end
    p = ps~add(.OodProperty~new(key, self~label(key), kind, v, "", choices))
    p~data = name
    if kind == "NUMBER" then p~min = 0
    if key == "opts" & \isForm then p~help = .OodCatalog~kind(d~getProp(name, "type"))~opts
    if key == "anchor" then p~help = "LEFT TOP RIGHT BOTTOM"
  end
  if \isForm then do                      -- its kind, shown, not edited
    t = ps~add(.OodProperty~new("type", .OodUi~text("studio.kind"), "TEXT", self~kindLabel(d~getProp(name, "type"))))
    t~readOnly = .true; t~data = name
  end
  return ps
-- What the agent box tells an agent about the code it is asked about: the
-- page's assistContext (site/designer.js), from the design.  target: the
-- studio's codeTarget, .array("EVENT", control, event) or .array("METHOD", name)
::method agentContext
  use strict arg target
  d = self~design
  out = .array~new
  f = d~getProp("form", "name")
  title = d~getProp("form", "title")
  line = "An ooDialog UserDialog" f
  if title \== "" then line = line || ', titled "' || title || '"'
  out~append(line || ".")
  out~append("Its controls, each a method of self (self~name):")
  do n over d~controlNames~makeArray(" ")
    if n == "" then iterate
    c = d~control(n)
    line = "  " n "(" || c~type || ")"
    if c~prop("text") \== "" then line = line '"' || c~prop("text") || '"'
    out~append(line)
  end
  vars = ""
  do v over d~varNames~makeArray("0a"x)
    if v \== "" then vars = vars v~left(v~pos("09"x) - 1)
  end
  if vars \== "" then out~append("Its object variables:" vars~strip)
  if d~methodNames \== "" then out~append("Its other methods:" d~methodNames)
  if target \== .nil then do
    if target[1] == "EVENT" then out~append("The code is the method" d~methodName(target[2], target[3]) || ", run on" target[3] "of" target[2] || ".")
    else out~append("The code is the method" target[2] || ".")
  end
  return out~makeString("L", "0a"x)

-- Class.method of the code the editor holds, as the generated program has
-- it ("" for none): what Cornerman Code-Assist is asked about
::method agentMember
  use strict arg target
  if target == .nil then return ""
  d = self~design
  if target[1] == "EVENT" then m = d~methodName(target[2], target[3])
  else m = target[2]
  return d~getProp("form", "name") || "." || m

::method apply                            -- a property set in the design: "" or why it was refused
  use strict arg name, key, value
  if value == .true then value = 1
  else if value == .false then value = 0
  signal on syntax name refused
  if wordPos(key, "x y w h") > 0 & \name~caselessEquals("form") then do   -- (a control's geometry; the form's size is a property, v0.67)
    c = self~design~control(name)
    r = .array~of(c~x, c~y, c~w, c~h)
    r[wordPos(key, "x y w h")] = value
    self~design~setGeometry(name, r[1], r[2], r[3], r[4])
  end
  else self~design~setProp(name, key, value)
  return ""
refused:
  m = condition("O")~message
  if m == .nil then m = condition("O")~errortext
  return m

-- a line diff (the Repository dialog's Changes, v0.55): .array of .array(" "|"-"|"+", line), by the longest common subsequence
::routine oodLineDiff public
  use strict arg a, b
  n = a~items; m = b~items
  L = .array~new((n + 1) * (m + 1))
  do i = n to 0 by -1
    do j = m to 0 by -1
      k = i * (m + 1) + j + 1
      if i = n | j = m then L[k] = 0
      else if a[i + 1] == b[j + 1] then L[k] = L[(i + 1) * (m + 1) + j + 2] + 1
      else L[k] = max(L[(i + 1) * (m + 1) + j + 1], L[i * (m + 1) + j + 2])
    end
  end
  out = .array~new
  i = 0; j = 0
  do while i < n & j < m
    if a[i + 1] == b[j + 1] then do; out~append(.array~of(" ", a[i + 1])); i += 1; j += 1; end
    else if L[(i + 1) * (m + 1) + j + 1] >= L[i * (m + 1) + j + 2] then do; out~append(.array~of("-", a[i + 1])); i += 1; end
    else do; out~append(.array~of("+", b[j + 1])); j += 1; end
  end
  do while i < n; out~append(.array~of("-", a[i + 1])); i += 1; end
  do while j < m; out~append(.array~of("+", b[j + 1])); j += 1; end
  return out
