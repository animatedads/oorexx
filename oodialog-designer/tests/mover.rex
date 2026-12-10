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

/* mover.rex -- the Mover example: a red box the arrow keys move, drawn each
   tick on a drawing area (v0.29: the DRAWAREA kind and the form's KEYDOWN
   event, the pieces a game made with the designer needs).
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx mover.rex [out.rex]                                          */
parse arg outFile
d = .moverDesign~build
if outFile \= "" then do
  st = .stream~new(outFile~strip)
  st~open("write replace")
  st~charOut(d~generate)
  st~close
  say "mover: wrote" outFile~strip
end
return d

::requires "OodDesigner.cls"

::class moverDesign public
::method build class
  nl = "0a"x
  d = .OodDesign~new("Mover")
  d~setProp("form", "title", "Mover: a drawing area, a timer and the keys")
  d~setProp("form", "w", 200)
  d~setProp("form", "h", 120)
  n = d~addControl("DRAWAREA", 8, 8)
  d~setProp(n, "name", "field")
  d~setGeometry("field", 8, 8, 184, 80)
  n = d~addControl("STATIC", 8, 94)
  d~setProp(n, "name", "lblHelp")
  d~setGeometry("lblHelp", 8, 94, 184, 10)
  d~setProp("lblHelp", "text", "The left and right arrows move the box.")
  n = d~addControl("TIMER", 0, 0)
  d~setProp(n, "name", "tick")
  d~setProp("tick", "interval", "0.05")
  -- x: where the box is, kept by the dialog object (expose)
  d~setEventCode("form", "INIT", "expose x" || nl || "x = 10")
  d~setEventCode("form", "KEYDOWN", "expose x" || nl || -
    "use arg key, shift, control, alt, info" || nl || -
    "if key = 39 then x = min(x + 5, 150)      -- right arrow" || nl || -
    "if key = 37 then x = max(x - 5, 0)        -- left arrow")
  d~setEventCode("field", "DRAW", "expose x" || nl || -
    "use arg dc, area" || nl || -
    "brush = area~createBrush(13)              -- red" || nl || -
    "area~objectToDC(dc, brush)" || nl || -
    "area~rectangle(dc, x, 20, x + 20, 40, ""FILL"")   -- FILL: with the brush")
  d~setEventCode("tick", "TICK", "self~field_redraw")
  return d
