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
/* cm02_merge.rex -- the merge's window: the conflict decided, a line typed
   into the result, saved.  Architecture: Tom Dyer.
   Code: Claude (Opus 5.6).                                                  */
.OodUi~use("")
nl = "0a"x
b = "say 'start'" || nl || "x = 1" || nl || "y = 2" || nl || "say x" || nl || "say 'end'" || nl
m = "say 'begin'" || nl || "x = 1" || nl || "y = 2" || nl || "say x + y" || nl || "say 'end'" || nl
t = "say 'start'" || nl || "x = 1" || nl || "y = 2" || nl || "say x y" || nl || "say 'end'" || nl || "return 0" || nl
into = .OodCompareSide~new("job.rex", "", .Keeper~new)
.OodMergeDlg~new(.OodCompareSide~new("base/job.rex", b), .OodCompareSide~new("mine/job.rex", m), .OodCompareSide~new("theirs/job.rex", t), into)~execute("SHOWTOP")
say "cm02 ended"
return 0
::requires "OodCompareDlg.cls"
::class Keeper
::method keepCompared
  use arg side, text
  say "kept" side~name
  do l over text~makeArray("0a"x); say "|" || l; end
  return ""
