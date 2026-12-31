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

/* nw03_moves.rex -- (v0.97) the narrow layout's Design: a placed button is
   moved and sized with the row under the form, then deleted.  What each
   touch changed is said.
   Architecture: Tom Dyer.  Code: Claude (Sonnet 5.6).                       */
.OodUi~use("")
studio = .MoveStudio~new
studio~startSize = .array~of(480, 800)
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
say "nw03 ended"
return 0
::requires "OodStudio.cls"
::class MoveStudio subclass OodStudio
::attribute seen
::method init
  self~seen = .array~new
  forward class (super)
::method narrowMove unguarded
  use strict arg n
  d = self~design
  before = .nil
  if d~controls~items = 1 then before = self~boxOf(d~controls[1])
  grid = max(1, self~canvas~grid)
  forward class (super) continue
  if d~controls~items = 0 then self~seen~append("touch" n": no control left")
  else do
    after = self~boxOf(d~controls[1])
    said = ""
    do i = 1 to 4
      said = said (after[i] - before[i]) / grid
    end
    self~seen~append("touch" n": x y w h changed by" said~strip "grid steps")
  end
  return 0
::method boxOf
  use strict arg c
  return .array~of(c~x, c~y, c~w, c~h)
