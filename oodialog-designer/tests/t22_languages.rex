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

/* t22_languages.rex -- the language registry (OodLanguages): file types to
   languages, and an editor made one by its routine, loaded on first use.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t22_languages.rex        (REXX_PATH: src and tests)           */
checks = 0
fails = 0
L = .OodLanguages
call check "the languages registered from the start", L~names~makeString("L", " ") == "c cobol css java javascript jcl json markdown python rexx sql xml"
call check "file types: rexx", L~forFile("calc.rex") == "rexx" & L~forFile("C:\x\OodStudio.CLS") == "rexx"
call check "file types: json and xml (Muse's)", L~forFile("data/people.json") == "json" & L~forFile("plugin.xml") == "xml" & L~forFile("pic.svg") == "xml"
call check "file types: markdown (Muse's)", L~forFile("README.md") == "markdown"
ed = .FakeEditor~new
call check "an editor made a Markdown one", L~use(ed, "markdown")~name == "markdown" & ed~broker~first~id == "markdown"
call check "no type, or an unknown one: plain", L~forFile("README") == "plain" & L~forFile("notes.txt") == "plain"
ed = .FakeEditor~new
call check "an editor made a JSON one", L~use(ed, "json")~name == "json" & ed~lang~name == "json" & ed~broker~first~id == "json"
ed = .FakeEditor~new
call check "an editor made an XML one", L~use(ed, "XML")~name == "xml" & ed~lang~name == "xml" & ed~broker~first~id == "xml"
ed = .FakeEditor~new
call check "plain: the plain language, nothing answered", L~use(ed, "plain") == .nil & ed~lang~name == "plain"
L~register("broken", "NoSuchFile.cls", "oodUseBroken", "brk")
ed = .FakeEditor~new
call check "a language that cannot be loaded: the editor is plain", L~forFile("a.brk") == "broken" & L~use(ed, "broken") == .nil & ed~lang~name == "plain"
L~register("json5", "OodEditJson.cls", "oodUseJson", "json")
call check "a later register takes the type", L~forFile("a.json") == "json5"
L~register("json", "OodEditJson.cls", "oodUseJson", "json")

say "t22_languages:" checks - fails "of" checks "checks passed"
return fails <> 0

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::class FakeBroker
::attribute first
::method addFirst
  expose first
  use strict arg provider
  first = provider
::class FakeEditor
::attribute lang
::attribute broker
::attribute hovers
::method init
  self~broker = .FakeBroker~new
  self~hovers = .array~new
::method addDropHandler

::requires "OodLanguages.cls"
