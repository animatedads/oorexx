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

/* OodAndroidGen.cls -- a design written as a program for Android: native
   views made with the .Android class of the oorexx_android app (android.cls).
   A form whose target is android is a screen: its units are dp, its controls
   are views, and each view keeps its distance to the screen's edges it is
   anchored to, so the screen is laid out again when the phone is turned or
   the keyboard comes.
     text = .OodAndroidGen~new(design)~generate
     .OodAndroidGen~kinds      -- which controls a screen can have
   Design: docs/ANDROID.md.  Architecture: Tom Dyer.  Code: Claude (Fable 5.2). */

::class OodAndroidGen public
::constant module_version "0.2.0"
::constant module_lastChanged "2026-12-31"
/* a control's type: the view's kind, then for each event of the design the
   view's event */
::method kinds class
  d = .directory~new
  d["PUSHBUTTON"] = "button CLICKED=click"
  d["STATIC"] = "label"
  d["EDIT"] = "edit CHANGE=change UPDATE=change"
  d["CHECKBOX"] = "check CLICKED=change"
  d["RADIOBUTTON"] = "radio CLICKED=change"
  d["LISTBOX"] = "list SELCHANGE=select"
  d["COMBOBOX"] = "combo SELCHANGE=select"
  d["PROGRESSBAR"] = "progress"
  d["TRACKBAR"] = "slider DRAG=change ENDTRACK=change"
  d["DRAWAREA"] = "canvas DRAW=touch"
  d["GROUPBOX"] = "panel"
  d["LISTVIEW"] = "table SELECTCHANGED=select"     -- (v0.95) these four need android.cls 0.1-dev21 or later
  d["TAB"] = "tabs SELCHANGE=select"               -- .AndroidTabs: a strip of buttons and a panel for each
  d["TREEVIEW"] = "tree SELCHANGED=select"         -- .AndroidTree, on a list
  d["DATETIME"] = "date DATETIMECHANGE=change"     -- a button with the date on it; a touch opens Android's date picker
  d["MENUITEM"] = "menu CLICKED=menu"              -- an entry of the app's menu (the three dots)
  return d
::method sizes class                      -- what a new view is given, in dp: Android's own least sizes for a finger
  d = .directory~new
  d["PUSHBUTTON"] = "120 48"; d["STATIC"] = "200 24"; d["EDIT"] = "240 48"; d["CHECKBOX"] = "200 40"; d["RADIOBUTTON"] = "200 40"
  d["LISTBOX"] = "328 192"; d["COMBOBOX"] = "240 48"; d["PROGRESSBAR"] = "328 16"; d["TRACKBAR"] = "328 40"; d["DRAWAREA"] = "328 200"; d["GROUPBOX"] = "328 120"
  d["LISTVIEW"] = "328 200"; d["TAB"] = "328 300"; d["TREEVIEW"] = "328 200"; d["DATETIME"] = "160 48"
  return d
::method init
  expose d
  use strict arg d
::method problems                         -- what of the design a screen cannot have: an array of sentences
  expose d
  out = .array~new
  k = .OodAndroidGen~kinds
  do c over d~controls
    if \k~hasIndex(c~type) then out~append(c~name": Android has no" c~kind~label~lower "here; take it off the screen")
  end
  return out
::method needsNew                         -- does the screen use what android.cls has had since 0.1-dev21 only?
  expose d
  do c over d~controls
    if "LISTVIEW TAB TREEVIEW DATETIME MENUITEM"~wordPos(c~type) > 0 then return .true
    if c~type == "STATIC" then if self~across(c) \== "" then return .true
  end
  return .false
::method across private                   -- a label's text: "" (left), center or right
  use strict arg c
  opts = " "c~prop("opts")~upper" "
  if opts~pos(" CENTER ") > 0 then return "center"
  if opts~pos(" RIGHT ") > 0 then return "right"
  return ""
::method tabOf private                    -- the tab strip a view is on a page of, and the page: .nil for none
  expose d
  use strict arg c
  parse value c~prop("page") with tn ":" n
  if tn == "" | \n~dataType("W") then return .nil
  do o over d~controls
    if o~type == "TAB" & o~name~caselessEquals(tn) then do
      if n < 1 | n > o~prop("tabs")~makeArray("|")~items then return .nil
      return .array~of(o, n)
    end
  end
  return .nil
::method groupOf private                  -- (v0.98) the group box a view lies wholly inside, the smallest; .nil for none
  expose d
  use strict arg c
  if c~type == "TAB" then return .nil
  best = .nil; before = .false
  do o over d~controls
    if o == c then do; before = .true; iterate; end
    if o~type \== "GROUPBOX" | \o~prop("page")~caselessEquals(c~prop("page")) then iterate
    if c~x < o~x | c~y < o~y | c~x + c~w > o~x + o~w | c~y + c~h > o~y + o~h then iterate
    if c~type == "GROUPBOX" then do       -- of two boxes the bigger holds; of two alike the one made later is held
      if o~w * o~h < c~w * c~h then iterate
      if o~w * o~h = c~w * c~h & before then iterate
    end
    if best == .nil then best = o
    else if o~w * o~h <= best~w * best~h then best = o
  end
  return best
::method stretches private                -- does a view grow with the screen, along LEFT RIGHT or TOP BOTTOM?
  use strict arg c, one, other
  do 8
    a = " "c~prop("anchor")~upper" "
    if a~strip == "" then a = " LEFT TOP "
    if a~pos(" "one" ") = 0 | a~pos(" "other" ") = 0 then return .false
    holder = self~groupOf(c)
    if holder == .nil then do
      on = self~tabOf(c)
      if on == .nil then return .true
      holder = on[1]
    end
    c = holder
  end
  return .true
::method generate
  expose d
  use strict arg filter = .nil
  kinds = .OodAndroidGen~kinds
  nm = d~getProp("form", "name"); fw = d~getProp("form", "w"); fh = d~getProp("form", "h")
  out = .array~new
  out~append("/*" nm".rex -- a screen for Android, made with the ooDialog Designer" d~module_version)
  out~append("   It runs in the oorexx_android app (its views are native: the .Android class),")
  out~append("   and in the designer's emulated phone.  Design: the ::RESOURCE oodDesign at the")
  out~append("   end.  The designer writes this whole file; what you type is the body of each")
  out~append("   event method.  Architecture: Tom Dyer; generator: Claude (Fable 5.2). */")
  out~append("parse source . oodHow .")
  out~append("if oodHow == ""REQUIRES"" then return 0    -- another screen's program has this one: its class only")
  out~append(".local~remove(""OOD.SCREENS"")")
  out~append(".Android~clear")
  out~append("screen = ."nm"~new")
  out~append(".Android~pump                      -- until .Android~stop (self~close in a method)")
  out~append(".Android~clear")
  out~append("return 0")
  out~append("")
  out~append("::requires ""android.cls""")
  do r over d~requires; out~append("::requires" q(r)); end
  out~append("")
  out~append("::class" nm "public")
  views = .array~new; menu = .array~new
  do c over d~controls
    if c~type == "MENUITEM" then do; if c~prop("text") \== "-" then menu~append(c); end
    else if kinds~hasIndex(c~type) then views~append(c)
    else out~append("-- NOT ON ANDROID:" c~name "("c~kind~label~lower"): left out of this program")
  end
  out~append("::attribute oodWasLeft             -- it has shown before")
  out~append("::attribute oodRoot                -- the panel its views stand on: hidden while another screen shows")
  do c over views; out~append("::attribute" c~name); end
  out~append("")
  out~append("::method init")
  out~append("  self~oodRoot = .Android~view(""panel""); self~oodWasLeft = .false")
  out~append("  self~build")
  out~append("  screens = .local[""OOD.SCREENS""]        -- the screens open, the one that shows last")
  out~append("  if screens == .nil then do; screens = .array~new; .local[""OOD.SCREENS""] = screens; end")
  out~append("  if screens~items > 0 then screens[screens~items]~oodRoot~visible = .false")
  out~append("  screens~append(self)")
  out~append("  self~oodShow")
  if d~getEventCode("form", "INIT") \== "" then out~append("  self~"d~methodName("form", "INIT"))
  out~append("  .Android~flush")
  out~append("")
  out~append("::method close                     -- the screen goes: the one before it shows again; after the first, the program ends")
  out~append("  screens = .local[""OOD.SCREENS""]; at = screens~index(self)")
  out~append("  if at == .nil then return")
  out~append("  if screens~items = 1 then do; .Android~stop; return; end")
  out~append("  shown = (at = screens~items)")
  out~append("  screens~delete(at)")
  out~append("  self~oodRoot~remove")
  out~append("  if shown then do")
  out~append("    before = screens[screens~items]")
  out~append("    before~oodShow")
  out~append("    if before~hasMethod(""RETURNED"") then before~returned(self)   -- a method of your own, if you want to know")
  out~append("  end")
  out~append("  .Android~flush")
  out~append("")
  out~append("::method oodShow                   -- this screen's title, menu and events, and its views")
  out~append("  .Android~title("q(d~getProp("form", "title"))")")
  items = ""
  do c over menu; items = items", "q(c~prop("text")~changeStr("&", "")); end
  if items \== "" then do
    out~append("  .Android~menu(.array~of("items~substr(3)"))")
    out~append("  .Android~onRoot(""menu"", self, ""oodMenu"")")
  end
  out~append("  first = (.local[""OOD.SCREENS""][1] == self)")
  if items == "" then out~append("  if \first | self~oodWasLeft then .Android~menu(.array~new)")
  out~append("  if \first then .Android~onRoot(""back"", self, ""oodBack"")")
  out~append("  else if self~oodWasLeft then .Android~post(""device.back"", 0)   -- the Back key is Android's again")
  out~append("  self~oodWasLeft = .true")
  out~append("  .Android~onRoot(""resize"", self, ""oodResized"")")
  out~append("  self~layout")
  out~append("  self~oodRoot~visible = .true")
  out~append("")
  out~append("::method oodBack unguarded         -- the Back key, on a screen opened from another")
  out~append("  self~close")
  out~append("")
  out~append("::method build")
  if d~getProp("form", "back") \== "" then out~append("  self~oodRoot~color("""", "q(d~getProp("form", "back"))")")   -- (v0.99)
  order = .array~new                       -- the tab strips first: their pages are the parents of other views
  do c over views; if c~type == "TAB" then order~append(c); end
  boxes = .array~new                       -- then the group boxes, the biggest first: each holds what lies inside it
  do c over views
    if c~type \== "GROUPBOX" then iterate
    i = 1
    do while i <= boxes~items
      if boxes[i]~w * boxes[i]~h < c~w * c~h then leave
      i += 1
    end
    if i > boxes~items then boxes~append(c)
    else boxes~insert(c, boxes~previous(i))
  end
  do c over boxes; order~append(c); end
  do c over views; if c~type \== "TAB" & c~type \== "GROUPBOX" then order~append(c); end
  do c over order
    n = "self~"c~name; kind = kinds[c~type]~word(1)
    opts = " "c~prop("opts")~upper" "
    if c~type == "EDIT" & opts~pos(" MULTILINE ") > 0 then kind = "memo"
    parent = ", self~oodRoot"
    on = self~tabOf(c)
    if on \== .nil then parent = ", self~"on[1]~name"~panel("on[2]")"
    holder = self~groupOf(c)
    if holder \== .nil then parent = ", self~"holder~name
    select case c~type
      when "TAB" then do
        out~append("  "n "= .AndroidTabs~new(self~oodRoot)")
        do t over c~prop("tabs")~makeArray("|"); out~append("  "n"~add("q(t)")"); end
      end
      when "TREEVIEW" then do
        out~append("  "n "= .AndroidTree~new("parent~substr(3)")")
        out~append("  at = .array~new")
        do t over c~prop("nodes")~makeArray("|")
          depth = t~verify(".") - 1; if depth < 0 then depth = t~length
          text = t~substr(depth + 1)
          if depth = 0 then out~append("  at[1] =" n"~add("q(text)")")
          else out~append("  at["depth + 1"] =" n"~add("q(text)", at["depth"])")
        end
      end
      when "DATETIME" then do
        out~append("  "n "= .Android~view(""button"""parent")")
        out~append("  "n"~text = date(""S"")~left(4)""-""date(""S"")~substr(5, 2)""-""date(""S"")~right(2)")
        out~append("  "n"~on(""click"", self, ""oodPickDate"")")
      end
      otherwise out~append("  "n "= .Android~view("q(kind) || parent")")
    end
    select case c~type
      when "LISTVIEW" then do
        titles = ""; widths = ""
        do col over c~prop("columns")~makeArray("|")
          parse var col title ":" width
          if \width~dataType("W") then width = 120
          titles = titles", "q(title); widths = widths"," width
        end
        if titles \== "" then out~append("  "n"~columns(.array~of("titles~substr(3)"), .array~of("widths~substr(2)~strip"))")
        if c~prop("rows") \== "" then do  -- (v0.98) the rows it starts with: a|b, a row's cells with ;
          rows = ""
          do row over c~prop("rows")~makeArray("|")
            cells = ""
            do cell over row~makeArray(";"); cells = cells", "q(cell); end
            rows = rows", .array~of("cells~substr(3)")"
          end
          out~append("  "n"~rows = .array~of("rows~substr(3)")")
        end
      end
      when "PUSHBUTTON", "STATIC", "CHECKBOX", "RADIOBUTTON" then out~append("  "n"~text =" q(c~prop("text")))
      when "EDIT" then do
        if c~prop("text") \== "" then out~append("  "n"~text =" q(c~prop("text")))
        if c~prop("tip") \== "" then out~append("  "n"~hint =" q(c~prop("tip")))
      end
      when "LISTBOX", "COMBOBOX" then do
        if c~prop("items") \== "" then do
          items = ""
          do i over c~prop("items")~makeArray("|"); items = items", "q(i); end
          out~append("  "n"~items = .array~of("items~substr(3)")")
        end
      end
      when "PROGRESSBAR", "TRACKBAR" then do
        max = c~prop("max"); if \max~dataType("W") then max = 100
        pos = c~prop("pos"); if \pos~dataType("W") then pos = 0
        out~append("  "n"~max =" max)
        out~append("  "n"~value =" pos)
      end
      when "GROUPBOX" then if c~prop("back") == "" then out~append("  "n"~color("""", ""#EEEEEE"")")
      otherwise nop
    end
    size = c~prop("fontsize")                -- (v0.99) how it looks
    if d~lookProps(c) == "fontsize" then do
      if size \== "" then out~append("  "n"~itemFont("size")")
    end
    else if size \== "" | c~prop("bold") == 1 then do
      if size == "" then size = 14
      if c~prop("bold") == 1 then size = size", .true"
      out~append("  "n"~font("size")")
    end
    if c~prop("colour") \== "" | c~prop("back") \== "" then out~append("  "n"~color("q(c~prop("colour"))"," q(c~prop("back"))")")
    if c~type == "STATIC" then if self~across(c) \== "" then out~append("  "n"~gravity("q(self~across(c))")")
    if (c~type == "CHECKBOX" | c~type == "RADIOBUTTON") & c~prop("checked") == 1 then out~append("  "n"~checked = .true")
    simple = "TAB TREEVIEW"~wordPos(c~type) = 0   -- (those two are made of views: no enabled, no visible of their own)
    if simple & (opts~pos(" DISABLED ") > 0 | opts~pos(" READONLY ") > 0) then out~append("  "n"~enabled = .false")
    if simple & opts~pos(" HIDDEN ") > 0 then out~append("  "n"~visible = .false")
    if c~type == "DATETIME" then iterate   -- (its event is sent by oodPickDate)
    seen = .set~new
    do pair over kinds[c~type]~subWord(2)~makeArray(" ")
      parse var pair ev "=" av
      if d~getEventCode(c~name, ev) == "" then iterate
      if seen~hasItem(av) then do; out~append("  -- ("ev": the view has one" av "event; it is" c~name"'s first handler that gets it)"); iterate; end
      seen~put(av)
      out~append("  "n"~on("q(av)", self," q(d~methodName(c~name, ev))")")
    end
  end
  out~append("")
  out~append("::method layout                    -- every view by the edges it is anchored to; the design is" fw "x" fh "dp")
  out~append("  size = .Android~rootSize")
  out~append("  dw = .Android~toDp(size[1]) -" fw)
  out~append("  dh = .Android~toDp(size[2]) -" fh)
  out~append("  self~oodRoot~place(0, 0," fw "+ dw," fh "+ dh)")
  do c over order
    a = " "c~prop("anchor")~upper" "
    if a~strip == "" then a = " LEFT TOP "
    l = a~pos(" LEFT ") > 0; rt = a~pos(" RIGHT ") > 0; t = a~pos(" TOP ") > 0; b = a~pos(" BOTTOM ") > 0
    x = c~x; w = c~w; y = c~y; h = c~h
    dwName = "dw"; dhName = "dh"
    holder = self~groupOf(c)
    on = self~tabOf(c)
    if holder \== .nil then do             -- in a group box: its place is in the box, which grows as it is anchored
      x = x - holder~x; y = y - holder~y
    end
    else if on \== .nil then do            -- on a page: its place is in the page, under the strip of 44 dp
      holder = on[1]
      x = x - holder~x; y = max(0, y - holder~y - 44)
    end
    if holder \== .nil then do
      if \self~stretches(holder, "LEFT", "RIGHT") then dwName = 0
      if \self~stretches(holder, "TOP", "BOTTOM") then dhName = 0
    end
    select
      when dwName == 0 then nop
      when l & rt then w = "max(8," w "+ dw)"
      when rt then x = x "+ dw"
      when \l then x = x "+ dw % 2"        -- neither: it keeps to the middle
      otherwise nop
    end
    select
      when dhName == 0 then nop
      when t & b then h = "max(8," h "+ dh)"
      when b then y = y "+ dh"
      when \t then y = y "+ dh % 2"
      otherwise nop
    end
    out~append("  self~"c~name"~place(" || x || "," y"," w"," h")")
  end
  out~append("")
  out~append("::method oodResized unguarded      -- the phone was turned, or the keyboard came or went")
  out~append("  self~layout")
  out~append("  .Android~flush")
  out~append("")
  if menu~items > 0 then do
    out~append("::method oodMenu unguarded         -- an entry of the app's menu was chosen: its number, then its text")
    out~append("  use arg , extra")
    out~append("  parse var extra number .")
    coded = .array~new                     -- (v0.100: a SELECT with no WHEN is an error)
    do i = 1 to menu~items
      if d~getEventCode(menu[i]~name, "CLICKED") \== "" then coded~append("    when" i "then self~"d~methodName(menu[i]~name, "CLICKED"))
    end
    if coded~items > 0 then do
      out~append("  select case number")
      do l over coded; out~append(l); end
      out~append("    otherwise nop")
      out~append("  end")
    end
    out~append("  .Android~flush")
    out~append("")
  end
  dates = .false
  do c over views; if c~type == "DATETIME" then dates = .true; end
  if dates then do
    out~append("::method oodPickDate unguarded     -- a date's button was touched: Android's date picker, from the date on it")
    out~append("  use arg view")
    out~append("  chosen = .Android~pickDate(view~text)")
    out~append("  if chosen == """" then return")
    out~append("  view~text = chosen")
    out~append("  .Android~flush")
    do c over views
      if c~type == "DATETIME" then if d~getEventCode(c~name, "DATETIMECHANGE") \== "" then -
        out~append("  if view == self~"c~name "then self~"d~methodName(c~name, "DATETIMECHANGE")"(view, chosen)")
    end
    out~append("")
  end
  do name over d~methodNames~makeArray(" ")
    out~append("::method" name "unguarded")
    code = d~getMethod(name)
    if filter \== .nil then code = filter~filter(name, code, "caller")
    call body out, code
  end
  do c over .array~of("form")~~appendAll(self~namesOf(views))~~appendAll(self~namesOf(menu))
    do ev over d~eventNames(c)~makeArray(" ")
      code = d~getEventCode(c, ev)
      if code == "" then iterate
      m = d~methodName(c, ev)
      if c == "form" & ev \== "INIT" then do; out~append("-- (the form's" ev "is an ooDialog event: not on Android)"); end
      out~append("::method" m "unguarded         -- use arg view, extra")
      if filter \== .nil then code = filter~filter(m, code, "caller")
      call body out, code
    end
  end
  if filter \== .nil then do l over filter~extraLines; out~append(l); end
  out~append("::resource oodDesign")
  do l over d~resourceLines; out~append(l); end
  out~append("::END")
  return out~makeString("L", "0a"x) || "0a"x
/* An application for the phone in one folder: RXA-INF/MANIFEST and the
   program (the .rxa format of oorexx_android, RXA.md).  Answers the folder's
   files as .array~of(.array~of(name, text), ...); zip makes the .rxa of them. */
::method rxaFiles                         -- others: the designs of the screens it opens (v0.100)
  expose d
  use strict arg others = (.array~new)
  nm = d~getProp("form", "name")
  m = .array~of("Rxa-Version: 1", "Name:" nm, "Main:" nm".rex", "Version: 1", "Description:" d~getProp("form", "title"), -
                "Author: made with the ooDialog Designer" d~module_version)
  out = .array~of(.array~of("RXA-INF/MANIFEST", m~makeString("L", "0a"x) || "0a"x), .array~of(nm".rex", self~generate))
  do o over others; out~append(.array~of(o~getProp("form", "name")".rex", o~generate)); end
  return out
::method namesOf private
  use strict arg controls
  out = .array~new
  do c over controls; out~append(c~name); end
  return out
::routine body
  use strict arg out, code
  do l over code~makeArray("0a"x)
    if l == "" then out~append("")
    else out~append("  "l)
  end
  out~append("")
::routine q                               -- a Rexx string
  use strict arg t
  return '"' || t~changeStr('"', '""') || '"'
