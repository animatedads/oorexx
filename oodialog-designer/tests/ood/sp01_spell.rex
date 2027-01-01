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
/* sp01_spell.rex -- (v0.104) the spelling of a program's comments and strings: a word
   changed everywhere, one that stays, one of the person's own; with a dictionary made here.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6).                         */
.OodUi~use("")
call SysMkDir "sp01"; call SysMkDir "sp01/kept"; call SysMkDir "sp01/kept/dictionaries"
call put "sp01/kept/dictionaries/tiny.aff", "SET UTF-8|TRY esianrtolcdugmfphbyvkwjqxz|REP 1|REP ei ie|SFX S Y 1|SFX S 0 s ."
call put "sp01/kept/dictionaries/tiny.dic", "9|receive/S|receipt/S|the/|and|order/S|print|all|of|them"
call put "sp01/kept/words.txt", "#dictionary tiny"
call put "sp01/till.rex", "-- recieve the ordrs|say 'all of teh ordrs'   -- print reciept|ordrs = 1|say 'Paisley and Foo'"
call oodEditFiles .array~of("sp01/till.rex"), "sp01/kept"
say oodReadFile("sp01/till.rex")~makeArray("0a"x)~makeString("L", "|")
say oodReadFile("sp01/kept/words.txt")~makeArray("0a"x)~makeString("L", "|")
say "sp01 ended"
return 0
::routine put
  use strict arg name, text
  s = .stream~new(name); s~open("WRITE REPLACE"); s~charout(text~changeStr("|", "0a"x) || "0a"x); s~close
::requires "OodStudio.cls"
