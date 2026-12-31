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
/* nw01_narrow.rex -- (v0.96) the studio in a window 400 pixels wide, as a
   phone held upright gives it: one pane at a time, chosen by a row of
   buttons.  A button is added and placed, its text changed, its event
   written, the program run; then the window is made wide and has every pane
   again.  The panes' places are said at each step.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).                        */
.OodUi~use("")
.local~nw01 = "no"
studio = .NarrowStudio~new
studio~startSize = .array~of(480, 800)
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
say "the code typed in the plain field ran:" .local~nw01
say "kept in the design:" studio~design~getEventCode("btn1", "CLICKED")
say "nw01 ended"
return 0
::requires "OodStudio.cls"
::class NarrowStudio subclass OodStudio
::attribute seen
::method init
  self~seen = .array~new
  forward class (super)
::method narrowLoad unguarded              -- (Editor shows the open code) once: a line typed into the plain field, as a phone's keyboard would
  expose typedOnce
  forward class (super) continue
  if var("TYPEDONCE") | self~narrowView \== "CODE" | self~narrowTargets~items = 0 then return   -- (the load after Editor is placed and its list filled)
  typedOnce = .true
  t = self~codeTarget
  self~seen~append("Editor opened:" t~makeString("L", " ") "; in the list:" self~newComboBox(self~IDNTARGET)~selected "; choices:" (self~narrowTargets~items > 3))
  self~newEdit(self~IDNPLAIN)~setText(".local~nw01 = 'yes'")
::method narrowPlace unguarded             -- (each time the panes are placed) which panes have room
  forward class (super) continue
  shown = ""
  do p over self~splitter~root~panes
    if p~rect[3] > 40 & p~rect[4] > 40 then shown = shown p~name
  end
  r = self~clientRect
  if shown~words > 1 then shown = "several panes"   -- (all panes in a narrow window: which of them still fit differs by renderer)
  line = (r~right - r~left < 640)~word(1) self~narrow self~narrowView":" shown~strip
  if self~seen~items = 0 then self~seen~append(line)
  else if self~seen[self~seen~items] \== line then self~seen~append(line)
