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
/* dc02_take.rex -- (v0.103) differences between the form in the studio and the one in a
   file taken over: one, taken back, all of them; a control to the file; both saved.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
d = .OodDesign~new("Order"); d~setProp("form", "title", "Order"); d~setProp("form", "w", 160); d~setProp("form", "h", 100)
b = d~addControl("PUSHBUTTON", 100, 80); d~setProp(b, "text", "Send"); d~setEventCode(b, "CLICKED", "say 'sent'")
t = d~addControl("EDIT", 10, 20)
p = .OodProject~new("Order"); p~addForm(d)
why = p~save("dc02.oodproj")
if why \== "" then say "not saved:" why
d~setGeometry(t, 10, 10, 120, 12); l = d~addControl("LISTBOX", 10, 30)
d~setProp(b, "text", "Send it"); d~setEventCode(b, "CLICKED", "say 'sent twice'")
s = .stream~new("dc02.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .FileStudio~new("dc02.oodproj")
studio~execute("SHOWTOP")
x = studio~design; f = .OodDesign~fromSource(oodReadFile("dc02.rex"))
say "studio:" x~controlNames x~getProp("btn1", "text") x~getEventCode("btn1", "CLICKED") x~control("txt1")~y
say "file:" f~controlNames f~getProp("btn1", "text") f~getEventCode("btn1", "CLICKED") f~control("txt1")~y
say "dc02 ended"
return 0
::requires "OodStudio.cls"
::class FileStudio subclass OodStudio
::method onCompareForm unguarded          -- (no file dialog in a test)
  return self~compareFormWith("dc02.rex")
::requires "OodDesignCompareDlg.cls"
