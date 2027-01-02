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

/* ew05_charsets.rex -- (v0.110) a Windows-1252 text and an EBCDIC member in the editor: shown, changed,
   saved in their own character sets, and in another one.  Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("")
call SysMkDir "ew05"
call put "ew05/a.txt", "Gr"~c2x || "F6DF" || "e f"~c2x || "FC" || "r 5 "~c2x || "80" || "0D0A"
call put "ew05/b.jcl", "6161D1D6C2F140D1D6C2" || "40"~copies(70) || "616140C5E7C5C340D7C7D47EC9C5C6C2D9F1F4" || "40"~copies(61)
call oodEditFiles .array~of("ew05/b.jcl", "ew05/a.txt"), "ew05/kept"
say oodReadFile("ew05/a.txt")~c2x
b = oodReadFile("ew05/b.jcl"); say b~length b~left(12)~c2x b~substr(81, 21)~c2x
say "ew05 ended"
return 0
::routine put
  use strict arg f, hex
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(hex~x2c); s~close
::requires "OodEditWindow.cls"
