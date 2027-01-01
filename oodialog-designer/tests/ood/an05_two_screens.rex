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
/* an05_two_screens.rex -- (v0.100) a project of two Android screens, run from
   the studio on the emulated phone: the first opens the second, which is not
   saved in its newest form; the phone's Back key; the application's files.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
call value "OOD_PHONE_SCALE", "0.6", "ENVIRONMENT"
nl = "0a"x
.local~an05 = ""
a = .OodDesign~new("First"); a~setProp("form", "target", "android"); a~setProp("form", "w", 360); a~setProp("form", "h", 568); a~setProp("form", "title", "First")
go = a~addControl("PUSHBUTTON", 16, 16); a~setGeometry(go, 16, 16, 328, 60); a~setProp(go, "text", "Open")
an = a~addControl("STATIC", 16, 100); a~setProp(an, "text", "-")
a~setEventCode(go, "CLICKED", ".Second~new" || nl || ".local~an05 = .local~an05 'open'")
a~setMethod("returned", "use arg screen" || nl || "self~"an"~text = 'back from' screen~class~id" || nl || ".local~an05 = .local~an05 'returned'")
b = .OodDesign~new("Second"); b~setProp("form", "target", "android"); b~setProp("form", "w", 360); b~setProp("form", "h", 568); b~setProp("form", "title", "Second"); b~setProp("form", "back", "#E0F2F1")
lb = b~addControl("STATIC", 16, 16); b~setProp(lb, "text", "The second screen")
cl = b~addControl("PUSHBUTTON", 16, 80); b~setGeometry(cl, 16, 80, 328, 60); b~setProp(cl, "text", "Done")
b~setEventCode(cl, "CLICKED", ".local~an05 = .local~an05 'done'" || nl || "self~close")
p = .OodProject~new("Two"); fa = p~addForm(a); fb = p~addForm(b)
why = p~save("an05_two.oodproj")
if why \== "" then say "not saved:" why
studio = .OodStudio~new("an05_two.oodproj")
studio~execute("SHOWTOP")
say "seen:" .local~an05~space
sep = .File~separator
say "application:" SysIsFile("First.rxa.d" || sep || "First.rex") SysIsFile("First.rxa.d" || sep || "Second.rex")
say "an05 ended"
return 0
::requires "OodStudio.cls"
