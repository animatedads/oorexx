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

/* t39_surface.rex -- one event, one paint (v0.70): while an event of a
   surface is handled (.OodSurfaceLink~hold ... unhold), a redraw is noted
   and the surface painted once when the outermost event ends; outside an
   event a redraw paints at once; a surface whose paint fails does not stop
   the others; the focus paints a control only when it changed and the
   control shows it.  No dialog: a stand-in for the owner-drawn button.
   Architecture: Tom Dyer.  Code: Claude (Fable 5.2).                        */
checks = 0; fails = 0
a = .Counted~new; la = .OodSurfaceLink~new(.FakeSurface~new, a); a~link = la
b = .Counted~new; lb = .OodSurfaceLink~new(.FakeSurface~new, b); b~link = lb
bad = .Failing~new; lbad = .OodSurfaceLink~new(.FakeSurface~new, bad); bad~link = lbad

a~redraw
call check "outside an event: painted at once", a~paints == 1
.OodSurfaceLink~hold
a~redraw; a~redraw; b~redraw; a~redraw
call check "in an event: noted, not painted", a~paints == 1 & b~paints == 0
.OodSurfaceLink~hold                       -- (an event inside an event: the studio answering a control)
a~redraw
.OodSurfaceLink~unhold
call check "  the inner event ends: still held", a~paints == 1
.OodSurfaceLink~unhold
call check "the outermost event ends: each surface once", a~paints == 2 & b~paints == 1
a~redraw
call check "  and at once again after it", a~paints == 3
.OodSurfaceLink~unhold                     -- (one unhold too many does no harm)
a~redraw
call check "  an unhold too many: still at once", a~paints == 4
.OodSurfaceLink~hold
bad~redraw; b~redraw
.OodSurfaceLink~unhold
call check "a surface whose paint fails does not stop the others", b~paints == 2
.OodSurfaceLink~hold
a~redraw
.OodSurfaceLink~unhold
call check "  nor the next event", a~paints == 5

-- the focus
n = a~paints
a~setFocused(.true)
call check "the focus came: painted (the control shows it)", a~paints == n + 1 & a~focused
a~setFocused(.true)
call check "  the same again: not painted", a~paints == n + 1
a~setFocused(.false)
call check "  it went: painted", a~paints == n + 2
q = .Quiet~new; lq = .OodSurfaceLink~new(.FakeSurface~new, q); q~link = lq
q~setFocused(.true); q~setFocused(.false)
call check "a control that does not show the focus: not painted for it, but it knows", q~paints == 0 & \q~focused
call check "  the form canvas and the split bar say they do not", \.OodFormCanvas~new(.OodCanvasModel~new(200, 100, "T"))~showsFocus

-- (v0.72) text sizes kept between paints: measured once a font and a text
fs = .FakeSurface~new
g = .OodGfx~new(fs, 7, .OodGfxCache~new(fs))
z1 = g~textSize("Push button")
z2 = g~textSize("Push button")
call check "a text measured once, its size kept", fs~measured == 1 & z1[1] == z2[1] & z1[1] == 66
call check "  another text, or another font: measured", g~textSize("OK")[1] == 12 & g~textSize("Push button", "BOLD")[1] == 66 & fs~measured == 3
g2 = .OodGfx~new(fs, 8, g~cache)
call check "  the next paint (its own DC, the same cache): nothing measured", g2~textSize("Push button")[1] == 66 & g2~fitText("Push button", 200) == "Push button" & fs~measured == 3
g~cache~defineFont("NORMAL", "Arial", 10)
call check "  a font changed: measured again", g~textSize("Push button")[1] == 66 & fs~measured == 4
-- (v0.78) a release away from the last move told: a move there first
rec = .FakeMouse~new
lk = .OodSurfaceLink~new(.FakeSurface~new, rec)
lk~pointerDown(10, 10, ""); lk~pointerMove(20, 10, "", .true); lk~pointerUp(60, 40, "")
call check "a drag whose last moves were left out: the release's place is a move first", rec~said == "D10,10 M20,10,1 M60,40,1 U60,40"
rec~said = ""; lk~pointerDown(5, 5, ""); lk~pointerUp(5, 5, "")
call check "  a click: no move made up", rec~said == "D5,5 U5,5"
rec~said = ""; lk~pointerDown(5, 5, ""); lk~pointerMove(9, 9, "", .true); lk~pointerUp(9, 9, "")
call check "  a drag told to its end: no move twice", rec~said == "D5,5 M9,9,1 U9,9"
rec~said = ""; lk~pointerUp(50, 50, "")
call check "  a release with no press here (a drag from elsewhere): no move", rec~said == "U50,50"
say "t39_surface:" checks - fails "of" checks "checks passed"
if fails > 0 then return 1
return 0
check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do; say "  FAIL" label; fails += 1; end
  return

::class FakeMouse                          -- writes down what the mouse told it
::attribute said
::method init; self~said = ""
::method mouseDown; use arg x, y; self~said = (self~said "D" || x || "," || y)~strip
::method mouseMove; use arg x, y, k, d; self~said = (self~said "M" || x || "," || y || "," || d)~strip
::method mouseUp; use arg x, y; self~said = (self~said "U" || x || "," || y)~strip
::class FakeSurface                        -- what OodSurfaceLink asks of the owner-drawn button
::attribute measured
::method init; self~measured = 0
::method getTextExtent                     -- 6 pixels a character
  use arg dc, s
  self~measured = self~measured + 1
  return .FakeSize~new(6 * s~length, 13)
::method fontToDC; return 0
::method createFontEx; return 1
::method getDC; return 7
::method freeDC; return 0
::method clientRect; return .FakeRect~new
::class FakeSize
::attribute width
::attribute height
::method init; use arg w, h; self~width = w; self~height = h
::class FakeRect
::method left; return 0
::method top; return 0
::method right; return 100
::method bottom; return 50
::class Counted subclass OodSurfaceControl
::attribute paints
::method init
  self~init:super
  self~paints = 0
::method redraw; if self~link \== .nil then self~link~redraw
::method paint
  self~paints = self~paints + 1
::class Failing subclass Counted
::method paint
  raise syntax 93.900 array("this paint fails")
::class Quiet subclass Counted
::method showsFocus; return .false

::requires "OodSurface.cls"
::requires "OodFormCanvas.cls"
