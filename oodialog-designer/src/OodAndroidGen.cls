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
::constant module_version "0.1.0"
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
  return d
::method sizes class                      -- what a new view is given, in dp: Android's own least sizes for a finger
  d = .directory~new
  d["PUSHBUTTON"] = "120 48"; d["STATIC"] = "200 24"; d["EDIT"] = "240 48"; d["CHECKBOX"] = "200 40"; d["RADIOBUTTON"] = "200 40"
  d["LISTBOX"] = "328 192"; d["COMBOBOX"] = "240 48"; d["PROGRESSBAR"] = "328 16"; d["TRACKBAR"] = "328 40"; d["DRAWAREA"] = "328 200"; d["GROUPBOX"] = "328 120"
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
  out~append("screen = ."nm"~new")
  out~append(".Android~pump                      -- until .Android~stop (self~close in a method)")
  out~append(".Android~clear")
  out~append("return 0")
  out~append("")
  out~append("::requires ""android.cls""")
  do r over d~requires; out~append("::requires" q(r)); end
  out~append("")
  out~append("::class" nm)
  views = .array~new
  do c over d~controls
    if kinds~hasIndex(c~type) then views~append(c)
    else out~append("-- NOT ON ANDROID:" c~name "("c~kind~label~lower"): left out of this program")
  end
  do c over views; out~append("::attribute" c~name); end
  out~append("")
  out~append("::method init")
  out~append("  self~build")
  out~append("  self~layout")
  out~append("  .Android~onRoot(""resize"", self, ""oodResized"")")
  if d~getEventCode("form", "INIT") \== "" then out~append("  self~"d~methodName("form", "INIT"))
  out~append("  .Android~flush")
  out~append("")
  out~append("::method close                     -- the screen goes, the program ends")
  out~append("  .Android~stop")
  out~append("")
  out~append("::method build")
  out~append("  .Android~title("q(d~getProp("form", "title"))")")
  do c over views
    n = "self~"c~name; kind = kinds[c~type]~word(1)
    opts = " "c~prop("opts")~upper" "
    if c~type == "EDIT" & opts~pos(" MULTILINE ") > 0 then kind = "memo"
    out~append("  "n "= .Android~view("q(kind)")")
    select case c~type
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
      when "GROUPBOX" then out~append("  "n"~color("""", ""#EEEEEE"")")
      otherwise nop
    end
    if c~type == "STATIC" then do
      if opts~pos(" CENTER ") > 0 | opts~pos(" RIGHT ") > 0 then nop   -- (a label has no alignment yet in android.cls)
    end
    if (c~type == "CHECKBOX" | c~type == "RADIOBUTTON") & c~prop("checked") == 1 then out~append("  "n"~checked = .true")
    if opts~pos(" DISABLED ") > 0 | opts~pos(" READONLY ") > 0 then out~append("  "n"~enabled = .false")
    if opts~pos(" HIDDEN ") > 0 then out~append("  "n"~visible = .false")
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
  do c over views
    a = " "c~prop("anchor")~upper" "
    if a~strip == "" then a = " LEFT TOP "
    l = a~pos(" LEFT ") > 0; rt = a~pos(" RIGHT ") > 0; t = a~pos(" TOP ") > 0; b = a~pos(" BOTTOM ") > 0
    x = c~x; w = c~w; y = c~y; h = c~h
    select
      when l & rt then w = "max(8," w "+ dw)"
      when rt then x = x "+ dw"
      when \l then x = x "+ dw % 2"        -- neither: it keeps to the middle
      otherwise nop
    end
    select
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
  do name over d~methodNames~makeArray(" ")
    out~append("::method" name "unguarded")
    code = d~getMethod(name)
    if filter \== .nil then code = filter~filter(name, code, "caller")
    call body out, code
  end
  do c over .array~of("form")~~appendAll(self~namesOf(views))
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
::method rxaFiles
  expose d
  nm = d~getProp("form", "name")
  m = .array~of("Rxa-Version: 1", "Name:" nm, "Main:" nm".rex", "Version: 1", "Description:" d~getProp("form", "title"), -
                "Author: made with the ooDialog Designer" d~module_version)
  return .array~of(.array~of("RXA-INF/MANIFEST", m~makeString("L", "0a"x) || "0a"x), .array~of(nm".rex", self~generate))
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
