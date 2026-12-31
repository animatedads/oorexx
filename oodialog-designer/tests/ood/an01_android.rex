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

/* an01_android.rex -- a screen for Android in the studio: made new, a button
   dropped on it, run on the emulated phone (a name typed, greeted, the phone
   turned, its keyboard, closed), made an application.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).                        */
.OodUi~use("")
call value "OOD_PHONE_SCALE", "0.6", "ENVIRONMENT"   -- (the phone the same size on every screen)
nl = "0a"x
d = .OodDesign~new("Greeter"); d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568); d~setProp("form", "title", "Greeter")
n = d~addControl("STATIC", 16, 16); d~setProp(n, "text", "Your name")
e = d~addControl("EDIT", 16, 48); d~setGeometry(e, 16, 48, 328, 48); d~setProp(e, "anchor", "LEFT TOP RIGHT"); d~setProp(e, "tip", "name")
b = d~addControl("PUSHBUTTON", 16, 108); d~setProp(b, "text", "Greet")
c = d~addControl("PUSHBUTTON", 224, 108); d~setProp(c, "text", "Close"); d~setProp(c, "anchor", "TOP RIGHT")
k = d~addControl("CHECKBOX", 16, 168); d~setProp(k, "text", "Loud")
l = d~addControl("LISTBOX", 16, 216); d~setGeometry(l, 16, 216, 328, 150); d~setProp(l, "items", "Hello|Good day|G'day"); d~setProp(l, "anchor", "LEFT TOP RIGHT")
o = d~addControl("STATIC", 16, 516); d~setGeometry(o, 16, 516, 328, 40); d~setProp(o, "anchor", "LEFT RIGHT BOTTOM"); d~setProp(o, "text", "")
d~setEventCode(b, "CLICKED", "expose word" || nl || "if \var('WORD') then word = 'Hello'" || nl || "t = word',' self~txt1~text'!'" || nl || "if self~chk1~checked then t = t~upper" || nl || "self~lbl2~text = t" || nl || "say t '('.Android~rootSize[1]')'")
d~setEventCode(l, "SELCHANGE", "expose word" || nl || "use arg view, n" || nl || "word = .array~of('Hello', 'Good day', 'G''day')[n]")
d~setEventCode(c, "CLICKED", "self~close")
p = .OodProject~new("Phone"); f = p~addForm(d)
why = p~save("an01_phone.oodproj")
if why \== "" then say "not saved:" why
studio = .OodStudio~new("an01_phone.oodproj")
studio~execute("SHOWTOP")
g = studio~project~formNamed("Greeter")~design
say "target:" g~getProp("form", "target") "views:" g~controls~items
s = studio~project~forms; say "forms:" s~items "second:" s[s~items]~design~getProp("form", "target") s[s~items]~design~getProp("form", "w")
say "an01 ended"
return 0
::requires "OodStudio.cls"
