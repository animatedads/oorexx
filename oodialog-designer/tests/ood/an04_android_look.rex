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
/* an04_android_look.rex -- (v0.99) letters and colours of a screen's views: on
   the design canvas, in the property grid (a colour's name typed), and in the
   program on the emulated phone.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
call value "OOD_PHONE_SCALE", "0.6", "ENVIRONMENT"
d = .OodDesign~new("Look"); d~setProp("form", "target", "android"); d~setProp("form", "w", 360); d~setProp("form", "h", 568); d~setProp("form", "title", "Look"); d~setProp("form", "back", "#FFF8E1")
st = d~addControl("STATIC", 16, 16); d~setGeometry(st, 16, 16, 328, 40); d~setProp(st, "text", "Big and red"); d~setProp(st, "fontsize", 26); d~setProp(st, "bold", 1); d~setProp(st, "colour", "#B00020")
bt = d~addControl("PUSHBUTTON", 16, 70); d~setProp(bt, "text", "Blue"); d~setProp(bt, "back", "#1565C0")
b2 = d~addControl("PUSHBUTTON", 160, 70); d~setProp(b2, "text", "Dark"); d~setProp(b2, "back", "#FFD54F"); d~setProp(b2, "colour", "#000000")
gb = d~addControl("GROUPBOX", 16, 130); d~setProp(gb, "back", "#C8E6C9")
cb = d~addControl("CHECKBOX", 32, 150); d~setProp(cb, "text", "Green letters"); d~setProp(cb, "colour", "#1B5E20"); d~setProp(cb, "bold", 1)
ls = d~addControl("LISTBOX", 16, 270); d~setProp(ls, "items", "One|Two|Three"); d~setProp(ls, "fontsize", 11)
ed = d~addControl("EDIT", 16, 480); d~setProp(ed, "text", "Typed"); d~setProp(ed, "fontsize", 20)
p = .OodProject~new("Look"); f = p~addForm(d)
why = p~save("an04_look.oodproj")
if why \== "" then say "not saved:" why
studio = .OodStudio~new("an04_look.oodproj")
studio~execute("SHOWTOP")
say "the box's background, typed as teal:" studio~design~getProp(gb, "back")
say "an04 ended"
return 0
::requires "OodStudio.cls"
