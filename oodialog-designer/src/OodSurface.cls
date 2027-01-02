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

/* OodSurface.cls -- what the designer's owner-drawn controls have in common.

   A control here (a splitter bar, the property grid, the form canvas) is a
   plain ooRexx object drawn on an owner-drawn push button and fed the mouse
   through the Mouse class and the keys through a 1x1 edit (a key proxy), as
   OodRichEdit and OodFlowChart are: only upstream ooDialog calls, so it runs
   on Windows, ooDialog/WASM and the Linux Qt6 renderer.

   OodSurfaceControl  the base class: what a control answers to (paint,
                      mouse, keys, focus); all no-ops here
   OodGfx             drawing for one paint: fill, frame, line, text, ellipse,
                      with pens, brushes and fonts kept in an OodGfxCache
   OodSurfaceLink     a control's way back to its dialog: redraw, size,
                      capture, cursor, focus
   (the dialog's side, OodSurfaceHost, is in OodSurfaceDlg.cls: it needs
   ooDialog.cls, and these classes are tested without a dialog)

   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */

::class OodSurfaceControl public
::attribute link                          -- an OodSurfaceLink, set by attachSurface
::attribute focused
::method init unguarded
  expose focused link
  focused = .false; link = .nil
::method attach unguarded                           -- the host attached the control
  use strict arg link
  self~link = link
::method redraw unguarded
  if self~link \== .nil then self~link~redraw
::method paint unguarded                            -- (gfx, width, height): the whole control
::method mouseDown unguarded                        -- (x, y, keys): keys holds SHIFT, CONTROL
::method mouseMove unguarded                        -- (x, y, keys, buttonDown)
::method mouseUp unguarded                          -- (x, y, keys)
::method doubleClick unguarded                      -- (x, y, keys): (v0.110) a press like any other, unless the control has a use for it
  forward message "MOUSEDOWN"
::method rightClick unguarded                       -- (x, y, keys)
::method wheel unguarded                            -- (delta, keys): +120 a notch away from the user
::method key unguarded                              -- (code, shift, control, alt): .true if it was used
  return .false
::method typed unguarded                            -- (text): characters typed into the key proxy
::method setFocused unguarded                       -- (v0.70) painted again only when the focus changed and the control shows it
  use strict arg f
  was = self~focused
  self~focused = f
  if was \== f then if self~showsFocus then self~redraw
::method showsFocus unguarded                       -- does its drawing differ with the keyboard focus? (a control that says no is not painted for it)
  return .true
::method takeEscape unguarded                       -- Escape: .true if the control had something for it to close
  return .false

/* Pens, brushes and fonts made once for a control, kept between paints. */
::class OodGfxCache public
::attribute surface
::attribute pens
::attribute brushes
::attribute fonts
::attribute fontSpecs                     -- key -> .array(name, size, bold)
::attribute extents                       -- (v0.72) "FONT|text" -> .array(width, height): text sizes kept between paints
::method init unguarded
  use strict arg surface
  self~surface = surface
  self~pens = .directory~new; self~brushes = .directory~new; self~fonts = .directory~new
  self~fontSpecs = .directory~new; self~extents = .directory~new
  self~defineFont("NORMAL", "MS Shell Dlg", 8)
  self~defineFont("BOLD", "MS Shell Dlg", 8, .true)
::method defineFont unguarded                       -- a font key: made the first time it is used
  use strict arg key, name, size, bold = .false
  self~fontSpecs[key~upper] = .array~of(name, size, bold)
  self~fonts~remove(key~upper)
  self~extents = .directory~new             -- (a font changed: its sizes measured again)
/* (v0.72) Text sizes kept.  Measuring text asks the renderer, and on the page
   (ooDialog/WASM 0.37, batched drawing) any call that answers sends the
   drawing queued so far: a paint that measured as it went reached the screen
   in pieces, its erase first.  A font's sizes do not change, so they are kept
   here, and a paint after the first measures nothing and is drawn whole. */
::method extent unguarded                           -- a text's size in a font, measured once
  use strict arg key, s
  k = key~upper"|"s
  z = self~extents[k]
  if z \== .nil then return z
  if self~extents~items >= 4000 then self~extents = .directory~new   -- (bounded: texts typed one by one)
  return .nil
::method keepExtent unguarded
  use strict arg key, s, z
  self~extents[key~upper"|"s] = z
::method pen unguarded
  use strict arg colour, width = 1
  k = colour"."width
  if \self~pens~hasIndex(k) then self~pens[k] = self~surface~createPen(width, "SOLID", colour)
  return self~pens[k]
::method brush unguarded
  use strict arg colour
  if \self~brushes~hasIndex(colour) then self~brushes[colour] = self~surface~createBrush(colour)
  return self~brushes[colour]
::method font unguarded
  use strict arg key = "NORMAL"
  key = key~upper
  if \self~fontSpecs~hasIndex(key) then key = "NORMAL"
  if \self~fonts~hasIndex(key) then do
    s = self~fontSpecs[key]
    if s[3] then do
      b = .directory~new; b~weight = 700
      self~fonts[key] = self~surface~createFontEx(s[1], s[2], b)
    end
    else self~fonts[key] = self~surface~createFontEx(s[1], s[2])
  end
  return self~fonts[key]

/* Drawing for one paint, on the DC of the paint.  Colours are COLORREFs
   (OodGfx~rgb(r, g, b)); sizes in pixels. */
::class OodGfx public
::attribute surface get
::attribute dc get
::attribute cache get
::method rgb class unguarded
  use strict arg r, g, b
  return r + 256 * g + 65536 * b
::method init unguarded
  expose surface dc cache textSet
  use strict arg surface, dc, cache
  textSet = .false
::method fill unguarded
  expose surface dc cache
  use strict arg x, y, w, h, colour
  if w <= 0 | h <= 0 then return
  RC = surface~clientRect~class
  surface~fillRect(dc, RC~new(trunc(x), trunc(y), trunc(x + w), trunc(y + h)), cache~brush(colour))
::method line unguarded
  expose surface dc cache
  use strict arg x1, y1, x2, y2, colour, width = 1
  old = surface~objectToDC(dc, cache~pen(colour, width))
  surface~drawLine(dc, trunc(x1), trunc(y1), trunc(x2), trunc(y2))
  if old \== .nil then surface~objectToDC(dc, old)
::method frame unguarded                            -- a rectangle's edge, inside (x, y, w, h)
  use strict arg x, y, w, h, colour, width = 1
  if w <= 0 | h <= 0 then return
  self~fill(x, y, w, width, colour)
  self~fill(x, y + h - width, w, width, colour)
  self~fill(x, y, width, h, colour)
  self~fill(x + w - width, y, width, h, colour)
::method box unguarded                              -- filled, with an edge
  use strict arg x, y, w, h, fillColour, edgeColour = .nil
  self~fill(x, y, w, h, fillColour)
  if edgeColour \== .nil then self~frame(x, y, w, h, edgeColour)
::method ellipse unguarded                          -- filled, with an edge (drawPie whole, as OodFlowView)
  expose surface dc cache
  use strict arg x, y, w, h, fillColour, edgeColour
  op = surface~objectToDC(dc, cache~pen(edgeColour))
  ob = surface~objectToDC(dc, cache~brush(fillColour))
  x1 = trunc(x); y1 = trunc(y); x2 = trunc(x + w); y2 = trunc(y + h)
  surface~drawPie(dc, x1, y1, x2, y2, x1, y1, x1, y1)
  if op \== .nil then surface~objectToDC(dc, op)
  if ob \== .nil then surface~objectToDC(dc, ob)
::method text unguarded                             -- top left at (x, y), no background
  expose surface dc cache textSet
  use strict arg x, y, s, colour = 0, fontKey = "NORMAL"
  if s == "" then return
  if \textSet then do; surface~transparentText(dc); textSet = .true; end
  old = surface~fontToDC(dc, cache~font(fontKey))
  surface~fontColor(colour, dc)
  surface~writeDirect(dc, trunc(x), trunc(y), s)
  surface~fontToDC(dc, old)
::method textSize unguarded                         -- .array(width, height) of s in the font
  expose surface dc cache
  use strict arg s, fontKey = "NORMAL"
  if s == "" then s = " "
  kept = cache~extent(fontKey, s)
  if kept \== .nil then return kept
  old = surface~fontToDC(dc, cache~font(fontKey))
  z = surface~getTextExtent(dc, s)
  surface~fontToDC(dc, old)
  r = .array~of(z~width, z~height)
  cache~keepExtent(fontKey, s, r)
  return r
::method fitText unguarded                          -- s cut to width w, with "..." when cut
  use strict arg s, w, fontKey = "NORMAL"
  if self~textSize(s, fontKey)[1] <= w then return s
  do n = s~length - 1 to 0 by -1
    nx = s~substr(n + 1, 1)~c2d
    if nx >= 128 & nx < 192 then iterate  -- (not in the middle of a UTF-8 character)
    t = s~left(n)"..."
    if self~textSize(t, fontKey)[1] <= w then return t
  end
  return ""
::method textIn unguarded                           -- s in the box (x, y, w, h): align LEFT, CENTRE or RIGHT, centred up and down
  use strict arg s, x, y, w, h, colour = 0, align = "LEFT", fontKey = "NORMAL"
  t = self~fitText(s, w, fontKey)
  if t == "" then return
  z = self~textSize(t, fontKey)
  tx = x
  if align~upper~left(1) == "C" then tx = x + (w - z[1]) / 2
  if align~upper~left(1) == "R" then tx = x + w - z[1]
  self~text(tx, y + (h - z[2]) / 2, t, colour, fontKey)

/* A control's way back to its dialog (made by OodSurfaceHost). */
::class OodSurfaceLink public
::attribute surface get                   -- the owner-drawn button
::attribute cache get
::attribute mouse
::attribute proxy                         -- the key proxy edit, or .nil
::attribute control
::method init unguarded
  expose surface cache proxy mouse hidden
  use strict arg surface, control
  hidden = .false
  cache = .OodGfxCache~new(surface)
  proxy = .nil; mouse = .nil
  self~control = control
::method size unguarded                             -- .array(width, height) in pixels
  expose surface
  r = surface~clientRect
  return .array~of(r~right - r~left, r~bottom - r~top)
::method redraw unguarded                           -- painted now; while an event is being handled (held), once when it ends (v0.70)
  if self~class~deferred(self) then return
  self~redrawNow
::attribute hidden unguarded              -- (v0.105) its control is hidden: nothing is painted (it would show on what is there instead)
::method redrawNow unguarded
  expose surface cache hidden
  if hidden then return
  dc = surface~getDC
  if dc == 0 | dc == .nil then return
  self~paintInto(dc)
  surface~freeDC(dc)
/* (v0.78) The mouse, given to the control.  A release carries its own place,
   and a host may leave out moves (the page sends one in 30 ms), the last one
   too: a quick drag then ended short of where the button was let go.  So a
   release away from the last place the control was told of is a move first. */
::method pointerDown unguarded
  expose lastX lastY pressed
  use strict arg x, y, keys
  lastX = x; lastY = y; pressed = .true
  self~control~mouseDown(x, y, keys)
::method pointerMove unguarded
  expose lastX lastY
  use strict arg x, y, keys, down
  lastX = x; lastY = y
  self~control~mouseMove(x, y, keys, down)
::method pointerUp unguarded
  expose lastX lastY pressed
  use strict arg x, y, keys
  if \var("PRESSED") then pressed = .false
  was = pressed; pressed = .false
  if was then if x \= lastX | y \= lastY then self~control~mouseMove(x, y, keys, .true)
  self~control~mouseUp(x, y, keys)
/* (v0.70) One event, one paint.  A click made a surface paint itself three or
   four times over (the focus, the selection, the studio's answer), each a
   full erase and redraw; on the page, where every drawing call is a message
   to the browser, that showed as flicker.  While an event of a surface is
   handled (hold ... unhold, OodSurfaceDlg), a redraw is only noted; when the
   outermost event ends, each surface noted is painted once. */
::method hold class
  expose held dirty
  if \var("HELD") then do; held = 0; dirty = .array~new; end
  held += 1
::method deferred class                    -- noted for later (.true), or to be painted now
  expose held dirty
  use strict arg link
  if \var("HELD") then return .false
  if held <= 0 then return .false
  if \dirty~hasItem(link) then dirty~append(link)
  return .true
::method unhold class
  expose held dirty
  if \var("HELD") then return
  held = max(0, held - 1)
  if held > 0 then return
  todo = dirty
  dirty = .array~new
  do link over todo; call oodSurfacePaint link; end
::method paintInto unguarded
  expose surface cache hidden
  use strict arg dc
  if hidden then return
  z = self~size
  self~control~paint(.OodGfx~new(surface, dc, cache), z[1], z[2])
::method capture unguarded
  expose mouse
  if mouse \== .nil then mouse~capture
::method release unguarded
  expose mouse
  if mouse \== .nil then mouse~releaseCapture
::method setCursor unguarded                        -- ARROW, SIZEWE, SIZENS, SIZEALL, SIZENWSE, SIZENESW, CROSS, HAND
  expose mouse cursors
  use strict arg name
  if mouse == .nil then return
  if \var("CURSORS") then cursors = .directory~new
  signal on syntax name noCursor
  if \cursors~hasIndex(name) then cursors[name] = .Mouse~loadCursor(name)
  mouse~setCursor(cursors[name])
noCursor:
  return
::method focus unguarded                            -- the keys to this control
  expose proxy
  if proxy \== .nil then proxy~assignFocus

::routine oodSurfacePaint                  -- one surface painted; one that fails does not stop the others
  use strict arg link
  signal on syntax name skip
  link~redrawNow
skip:
  return
