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
/* rn01_rename.rex -- (v0.102) a method renamed with its uses: in the editor's
   window over two files, one place taken by the person, taken back and done
   again; then a form's own method in the studio.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
nl = "0a"x
call SysMkDir "rn01"
call put "rn01/shop.cls", "::class Shop public|::method add|  return self~total(1)|::method total|  use arg n|  return n"
call put "rn01/till.rex", "s = .Shop~new; b = .Bill~new|say s~total(3)|say b~total|::requires 'shop.cls'|::class Bill|::method total|  return 0"
call oodEditFiles .array~of("rn01/till.rex", "rn01/shop.cls"), "rn01/kept"
do f over .array~of("rn01/shop.cls", "rn01/till.rex"); say oodReadFile(f)~makeArray(nl)~makeString("L", "|"); end
d = .OodDesign~new("Calc"); b = d~addControl("PUSHBUTTON", 20, 20); d~setProp(b, "text", "Seven")
d~setMethod("digit", "use arg n" || nl || "return n")
d~setEventCode(b, "CLICKED", "x = self~digit(7)")
p = .OodProject~new("Calc"); p~addForm(d)
why = p~save("rn01/calc.oodproj")
studio = .OodStudio~new("rn01/calc.oodproj")
studio~execute("SHOWTOP")
say studio~design~methodNames studio~design~getEventCode(b, "CLICKED")
say "rn01 ended"
return 0
::routine put
  use strict arg name, text
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text~changeStr("|", "0a"x) || "0a"x); s~close
::requires "OodStudio.cls"
