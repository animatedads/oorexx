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
/* an02_android_views.rex -- (v0.95) a screen with what oorexx_android has had
   since 0.1-dev21: a tab strip with a list view, a tree and a date on its
   pages, and the app's menu.  Run from the studio on the emulated phone, which
   stands under the app's own android.cls (OodAndroidWire.cls); a finger goes
   through it.  What the screen's events saw is said at the end.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).                        */
.OodUi~use("")
call value "OOD_PHONE_SCALE", "0.6", "ENVIRONMENT"   -- (the phone the same size on every screen)
nl = "0a"x
.local~an02 = ""
d = .OodDesign~new("Shop"); d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568); d~setProp("form", "title", "Shop")
t = d~addControl("TAB", 0, 0); d~setGeometry(t, 0, 0, 360, 500); d~setProp(t, "tabs", "Stock|Groups|Order"); d~setProp(t, "anchor", "LEFT RIGHT TOP BOTTOM")
lv = d~addControl("LISTVIEW", 16, 60); d~setProp(lv, "page", t":1"); d~setProp(lv, "columns", "Item:180|Price:90"); d~setProp(lv, "anchor", "LEFT RIGHT TOP BOTTOM")
tv = d~addControl("TREEVIEW", 16, 60); d~setProp(tv, "page", t":2"); d~setProp(tv, "nodes", "Fruit|.Apple|.Pear|Tools|.Saw")
st = d~addControl("STATIC", 16, 60); d~setProp(st, "page", t":3"); d~setProp(st, "text", "Wanted on"); d~setProp(st, "opts", "RIGHT")
dt = d~addControl("DATETIME", 16, 100); d~setProp(dt, "page", t":3")
o = d~addControl("STATIC", 16, 520); d~setGeometry(o, 16, 520, 328, 24); d~setProp(o, "anchor", "LEFT RIGHT BOTTOM"); d~setProp(o, "text", "-")
m1 = d~addControl("MENUITEM", 0, 0); d~setProp(m1, "text", "&About")
m2 = d~addControl("MENUITEM", 0, 0); d~setProp(m2, "text", "Close")
d~setEventCode("form", "INIT", 'self~'lv'~rows = .array~of(.array~of("Apple", "0.40"), .array~of("Saw", "12.00"), .array~of("Pear", "0.55"))')
d~setEventCode(lv, "SELECTCHANGED", 'use arg view, row' || nl || 'self~'o'~text = "row" row' || nl || '.local~an02 = .local~an02 "row" row')
d~setEventCode(tv, "SELCHANGED", 'use arg tree, node' || nl || 'self~'o'~text = node~text' || nl || '.local~an02 = .local~an02 "node" node~text')
d~setEventCode(t, "SELCHANGE", 'use arg tabs, n' || nl || '.local~an02 = .local~an02 "tab" n')
d~setEventCode(dt, "DATETIMECHANGE", 'use arg view, chosen' || nl || 'self~'o'~text = "on" chosen' || nl || '.local~an02 = .local~an02 "date" (chosen == view~text) chosen~length')
d~setEventCode(m1, "CLICKED", '.local~an02 = .local~an02 "about"' || nl || '.Android~messageBox("A shop.", "About")' || nl || '.local~an02 = .local~an02 "answered"')
d~setEventCode(m2, "CLICKED", 'self~close')
say "problems:" .OodAndroidGen~new(d)~problems~items "needs the new android.cls:" .OodAndroidGen~new(d)~needsNew
p = .OodProject~new("Shop"); f = p~addForm(d)
why = p~save("an02_shop.oodproj")
if why \== "" then say "not saved:" why
studio = .OodStudio~new("an02_shop.oodproj")
studio~execute("SHOWTOP")
say "seen:" .local~an02~space
sep = .File~separator                     -- Tools, Make an Android application: its files (and the .rxa, where there is a zip)
m = "Shop.rxa.d" || sep || "RXA-INF" || sep || "MANIFEST"
say "application: manifest" SysIsFile(m) "program" SysIsFile("Shop.rxa.d" || sep || "Shop.rex")
if SysIsFile(m) then say "  " || .stream~new(m)~~open("READ")~linein~strip
say "an02 ended"
return 0
::requires "OodStudio.cls"
