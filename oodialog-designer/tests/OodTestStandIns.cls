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

/* OodTestStandIns.cls -- stand-ins for the editor's tests: the surface an
   ooDialog control would be (drawing calls recorded), and the input proxy an
   edit control would be.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5). */

-- the surface as the view sees it: a 400 x 160 pixel control whose font
-- measures 8 x 14; what was written, the lines drawn and their pens, kept
::class StandInSurface public
::attribute texts
::attribute lines
::attribute pensUsed
::method init
  expose texts lines pensUsed pen
  texts = .bag~new; lines = .array~new; pensUsed = .bag~new; pen = 0
::method clientRect
  return .StandInRect2~new(0, 0, 400, 160)
::method createFontEx
  return "FONT"arg(1)
::method fontToDC
  return "OLDFONT"
::method getDC
  return "DC"
::method freeDC
  return 0
::method getTextExtent
  use arg dc, text
  return .StandInSize~new(8 * text~length, 14)
::method transparentText
  return 0
::method fontColor
  return 0
::method writeDirect
  expose texts
  use arg dc, x, y, text
  do w over text~makeArray(" ")
    texts~put(w)
  end
::method fillRect
  return 0
::method createBrush
  return "BRUSH"arg(1)
::method createPen
  use arg width, style, colour
  return "PEN" colour
::method objectToDC
  expose pen
  use arg dc, obj
  if obj~word(1) == "PEN" then pen = obj~word(2)
  return 0
::method drawLine
  expose lines pensUsed pen
  use arg dc, x1, y1, x2, y2
  lines~append(.array~of(x1, y1, x2, y2))
  pensUsed~put(pen // 256)             -- the red part of the colour
::class StandInRect2 public
::attribute left
::attribute top
::attribute right
::attribute bottom
::method init
  expose left top right bottom
  use arg left, top, right, bottom
::class StandInSize public
::attribute width
::attribute height
::method init
  expose width height
  use arg width, height

-- the proxy: an edit control that holds text, all selected or not
::class StandInProxy public
::attribute text
::attribute allSelected
::method init
  expose text allSelected
  text = ""; allSelected = .false
::method setText
  expose text allSelected
  use arg text
  allSelected = .false
::method selectAll
  expose allSelected
  allSelected = .true
::method caretToEnd
  expose allSelected
  allSelected = .false
::method getText
  expose text
  return text
::method focus
  return 0
::method type                          -- what the platform does: typing replaces what is selected
  expose text allSelected
  use arg new
  if allSelected then text = new
  else text = text || new
  allSelected = .false
::method backspace                     -- the platform's Backspace: the selection, or the last character
  expose text allSelected
  if allSelected then text = ""
  else text = text~left(max(0, text~length - 1))
  allSelected = .false

