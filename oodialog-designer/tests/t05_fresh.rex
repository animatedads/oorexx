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

/* t05_fresh.rex -- the designer's model used with nothing set up first, as a
   program outside the page uses it: a refusal still comes as the designer's
   message, in the language of the environment (LC_ALL, LC_MESSAGES, LANG).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   usage: rexx t05_fresh.rex            (OodDesigner.cls on REXX_PATH)      */
fails = 0
checks = 0
call value "LC_ALL", "", "ENVIRONMENT"
call value "LC_MESSAGES", "", "ENVIRONMENT"
call value "LANG", "de_DE.UTF-8", "ENVIRONMENT"
d = .OodDesign~new("T")
signal on syntax name refused
d~setProp("form", "name", "1abc")
say "  FAIL not refused"
fails = 1
signal done
refused:
m = condition("O")~at("ADDITIONAL")[1]
checks = checks + 1
if m == "Der Name 1abc muss mit einem Buchstaben oder _ beginnen" then say "  ok   first refusal, no setup, LANG=de_DE.UTF-8:" m
else do
  say "  FAIL first refusal, no setup:" m
  fails = fails + 1
end
done:
say "t05_fresh:" checks - fails "of" checks "checks passed"
return fails
::requires "OodDesigner.cls"
