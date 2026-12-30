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

/* st30_find.rex -- finding in the studio: a name's definition in the other
   form, back again, where it is used, replaced in the whole project and
   taken back, the next result, a file edited.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */
.OodUi~use("")
nl = "0a"x
a = .OodDesign~new("Till")
b = a~addControl("PUSHBUTTON", 100, 80)
a~setEventCode(b, "CLICKED", "bill = .Bill~new" || nl || "bill~addUp(5) -- addUp" || nl || "say 'addUp is done'")
c = .OodDesign~new("Bill")
c~setMethod("addUp", "use arg n" || nl || "return n + 1")
p = .OodProject~new("Shop")
f = p~addForm(a); f = p~addForm(c)
d = p~addDoc("Notes"); d~setText("The method addUp adds up.")
why = p~save("st30_shop.oodproj")
if why \== "" then say "not saved:" why
s = .stream~new("st30_text.txt"); s~open("WRITE REPLACE"); s~charOut("alpha" || nl || "beta" || nl); s~close
studio = .TestStudio~new("st30_shop.oodproj")
studio~execute("SHOWTOP")
say "Till: [" || a2(studio, "Till")~getEventCode("btn1", "CLICKED")~changeStr(nl, "|") || "]"
say "Bill:" a2(studio, "Bill")~methodNames
say "Notes: [" || studio~project~docNamed("Notes")~text || "]"
say "the file: [" || oodReadFile("st30_text.txt")~changeStr(nl, "|") || "]"
say "st30 ended"
return 0
::routine a2
  use arg studio, name
  return studio~project~formNamed(name)~design
::requires "OodStudio.cls"
::requires "OodFindFiles.cls"
::class TestStudio subclass OodStudio
::method editFile unguarded                -- (the file dialog is the platform's own)
  .OodFileEditDlg~new("st30_text.txt", 2, 1, 4)~execute("SHOWTOP")
  return 0
