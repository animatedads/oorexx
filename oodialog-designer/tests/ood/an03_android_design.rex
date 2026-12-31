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
/* an03_android_design.rex -- (v0.98) a screen on the design canvas is drawn
   as the phone draws it: only the shown tab's page, the rows of a list view.
   A touch on the strip turns the page; a control chosen turns to its page.
   Architecture: Tom Dyer.  Code: Claude (Sonnet 5.6).                       */
.OodUi~use("")
d = .OodDesign~new("Shop"); d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568); d~setProp("form", "title", "Shop")
t = d~addControl("TAB", 0, 0); d~setGeometry(t, 0, 0, 360, 500); d~setProp(t, "tabs", "Stock|Extras|Order")
lv = d~addControl("LISTVIEW", 16, 60); d~setProp(lv, "page", t":1"); d~setProp(lv, "columns", "Item:180|Price:90"); d~setProp(lv, "rows", "Apple;0.40|Saw;12.00")
b = d~addControl("PUSHBUTTON", 16, 300); d~setProp(b, "page", t":1"); d~setProp(b, "text", "Buy")
cb = d~addControl("CHECKBOX", 16, 60); d~setProp(cb, "page", t":2"); d~setProp(cb, "text", "Gift wrap"); d~setProp(cb, "checked", 1)
sl = d~addControl("TRACKBAR", 16, 120); d~setProp(sl, "page", t":2"); d~setProp(sl, "pos", 40)
ed = d~addControl("EDIT", 16, 180); d~setProp(ed, "page", t":2"); d~setProp(ed, "tip", "Your name")
st = d~addControl("STATIC", 16, 60); d~setProp(st, "page", t":3"); d~setProp(st, "text", "Wanted on")
dt = d~addControl("DATETIME", 16, 100); d~setProp(dt, "page", t":3")
o = d~addControl("STATIC", 16, 520); d~setGeometry(o, 16, 520, 328, 24); d~setProp(o, "text", "Below the pages")
x = '~rows = .array~of(.array~of("Apple", "0.40"), .array~of("Saw", "12.00"))'
say "rows in the program:" (.OodAndroidGen~new(d)~generate~makeString~pos(x) > 0)
p = .OodProject~new("Shop"); f = p~addForm(d)
why = p~save("an03_shop.oodproj")
if why \== "" then say "not saved:" why
studio = .LookStudio~new("an03_shop.oodproj")
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
say "an03 ended"
return 0
::requires "OodStudio.cls"
::class LookStudio subclass OodStudio
::attribute seen
::method init
  self~seen = .array~new
  forward class (super)
::method canvasSelected unguarded
  forward class (super) continue
  m = self~canvas~model
  on = .array~new
  do it over m~items
    if m~visible(it) then on~append(it~id)
  end
  s = ""
  do it over self~canvas~selection; s = s it~id; end
  self~seen~append("chosen:" s~strip "| shown:" on~makeString("line", " "))
  return 0
