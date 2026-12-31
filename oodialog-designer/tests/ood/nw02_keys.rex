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

/* nw02_keys.rex -- (v0.97) the narrow layout's Editor: the keys a phone's
   keyboard hides put their text into the field, Undo takes the last edit
   back, Save writes the program.  The design's code is said each time the
   view is left and at the end.
   Architecture: Tom Dyer.  Code: Claude (Sonnet 5.6).                       */
.OodUi~use("")
studio = .KeyStudio~new
studio~startSize = .array~of(480, 800)
file = value("TMPDIR", , "ENVIRONMENT"); if file == "" then file = "/tmp"
file = file"/nw02_saved.rex"
call sysFileDelete file
studio~path = file
kept = .stream~new(studio~recoveryFile)     -- (work kept from before, and no design file: the start must not fail)
kept~open("WRITE REPLACE"); kept~lineOut("-- kept"); kept~close
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
saved = .stream~new(file)~arrayIn~makeString
found = 0
do l over saved~makeArray
  if l~strip == "--" then found = 1
end
say "the saved program holds the last edit:" found
say "nw02 ended"
return 0
::requires "OodStudio.cls"
::class KeyStudio subclass OodStudio
::attribute seen
::method init
  self~seen = .array~new
  forward class (super)
::method narrowShow unguarded
  use strict arg view
  forward class (super) continue
  if view \== "CODE" & self~keptCode \== "?" then self~seen~append("left Editor for" view": code is [" || self~keptCode || "]")
::method keptCode
  t = self~codeTarget
  if \t~isA(.Array) then return "?"
  return self~design~getEventCode(t[2], t[3])
::method onUndo unguarded
  forward class (super) continue
  self~seen~append("after Undo: code is [" || self~keptCode || "]")
  return 0
::method onSave unguarded
  forward class (super) continue
  self~seen~append("after Save: code is [" || self~keptCode || "]; unsaved changes:" self~dirty)
  return 0
