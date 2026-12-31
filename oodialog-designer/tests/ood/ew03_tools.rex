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

/* ew03_tools.rex -- the editor's window: a folder, a macro kept and played, the
   letters' size, the margin, a search over open texts, a definition in another
   file, a language chosen, Escape; what is kept for the next time.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
nl = "0a"x
call SysMkDir "ew03"
call put "ew03/main.rex", "call greet 'Tom'" || nl || "call greet 'Ann'" || nl || "::requires 'lib.cls'"
call put "ew03/lib.cls", "::routine greet public" || nl || "  use arg who" || nl || "  say 'Hello' who"
call put "ew03/notes.txt", "a" || nl || "b" || nl || "c"
do 2
  call oodEditFiles .array~new, "ew03/kept"
end
call show "ew03/main.rex"; call show "ew03/notes.txt"
t = oodReadFile("ew03/kept/session.txt")
say "session:" t~contains("open ") t~contains("option size 12") t~contains("option margin 80")
say "macros:" oodReadFile("ew03/kept/macros.txt")~changeStr(nl, "|")
say "ew03 ended"
return 0
::routine put
  use arg f, text
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(text); s~close
::routine show
  use arg f
  say f":" oodReadFile(f)~changeStr("0a"x, "|")
::requires "OodEditWindow.cls"
