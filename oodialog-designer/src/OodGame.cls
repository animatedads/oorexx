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

/* OodGame.cls -- the bridge between a game core and a dialog the ooDialog
   Designer makes: a renderer that draws a game's command list on a drawing
   area, and keys read each tick.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   The game core is ChatGPT's oorexx_game_core (lane oorexx-game-development,
   v0.1-dev3).  Its contract, as REQ-00009847 gives it:
     PlatformView~commands and PlatformFrame~commands answer an Array of
     Arrays (appearance, screenX, screenY, width, height), in pixels from the
     top left, positive Y down; appearance is ground, brick, reward, spent or
     player; coordinates may be fractional and are rounded here.
     PlatformInput takes press, release and clear of LEFT, RIGHT and JUMP.
   Nothing here requires the core: the renderer reads arrays and the keys
   call press and release on whatever input object they are given.

   In a designer program (the Platformer example):
     INIT:   keys = .OodGameKeys~new(input); painter = .OodGameRenderer~new
     TICK:   keys~poll; frame~advance(3); self~stage_redraw
     DRAW:   painter~draw(dc, area, frame~commands)                         */

/* Draws a command list on a drawing area's DC: each command a rectangle
   filled with its appearance's colour.  Colours are ooDialog colours
   (palette indexes 0-19 or COLORREF numbers); a brush per colour is made
   once, on the first draw that needs it. */
::class OodGameRenderer public
::constant module_version "0.1.1"
::constant module_lastChanged "2026-12-10"
::attribute colours                   -- .Directory: appearance (upper case) -> ooDialog colour
::attribute unknownColour             -- an appearance with no colour is drawn so
::method init
  expose colours unknownColour brushes drawn
  colours = .directory~new
  colours["GROUND"] = 2                 -- dark green
  colours["BRICK"] = 1                  -- dark red
  colours["REWARD"] = 15                -- yellow
  colours["SPENT"] = 12                 -- grey
  colours["PLAYER"] = 16                -- blue
  unknownColour = 17                    -- magenta: an appearance nobody gave a colour
  brushes = .directory~new
  drawn = 0
-- how many rectangles the last draw drew (the tests read it)
::method drawn
  expose drawn
  return drawn
-- the command's rectangle, rounded: (left, top, right, bottom)
::method rectOf
  use strict arg command
  left = command[2]~format(, 0)
  top = command[3]~format(, 0)
  return .array~of(left, top, left + command[4]~format(, 0), top + command[5]~format(, 0))
::method colourOf
  expose colours unknownColour
  use strict arg appearance
  c = colours[appearance~upper]
  if c == .nil then return unknownColour
  return c
-- background: an ooDialog colour (19 white), or .nil.  Given, the area's
-- pixels no command covers are filled with it, after the commands: each
-- pixel is painted once a frame, never white first and then its colour, so
-- a drawing area with erase off does not flicker (v0.1.1).  The commands
-- come first, so a moving player is drawn at its new place before its old
-- place is filled: on screen it is always somewhere.
::method draw
  expose brushes drawn filled
  use strict arg dc, area, commands, background = .nil
  drawn = 0
  filled = 0
  old = .nil
  rects = .array~new
  do command over commands
    colour = self~colourOf(command[1])
    was = area~objectToDC(dc, self~brush(area, colour))
    if old == .nil then old = was
    r = self~rectOf(command)
    area~rectangle(dc, r[1], r[2], r[3], r[4], "FILL")      -- FILL: with the brush
    rects~append(r)
    drawn += 1
  end
  if old \== .nil then area~objectToDC(dc, old)            -- the DC's own brush back
  if background == .nil then return
  cr = area~clientRect
  rectClass = cr~class                  -- ooDialog's .Rect, from the area: this file does not require ooDialog.cls
  brush = self~brush(area, background)
  do g over self~gaps(rects, cr~right - cr~left, cr~bottom - cr~top)
    area~fillRect(dc, rectClass~new(g[1], g[2], g[3], g[4]), brush)
    filled += 1
  end
-- how many background rectangles the last draw filled (the tests read it)
::method filled
  expose filled
  if \var("FILLED") then return 0
  return filled
::method brush private
  expose brushes
  use strict arg area, colour
  if \brushes~hasIndex(colour) then brushes[colour] = area~createBrush(colour)
  return brushes[colour]
-- The parts of a width x height area that none of the rectangles
-- (left, top, right, bottom; right and bottom not included) covers, as
-- rectangles that do not overlap: the area cut into horizontal bands at every
-- rectangle's top and bottom, each band's uncovered runs a rectangle.
::method gaps
  use strict arg rects, width, height
  ys = .set~of(0, height)
  clipped = .array~new
  do r over rects
    l = max(r[1], 0); t = max(r[2], 0); rr = min(r[3], width); b = min(r[4], height)
    if rr <= l | b <= t then iterate             -- outside the area
    clipped~append(.array~of(l, t, rr, b))
    ys~put(t); ys~put(b)
  end
  edges = ys~allItems~sortWith(.NumericComparator~new)
  out = .array~new
  do i = 1 to edges~items - 1
    y0 = edges[i]; y1 = edges[i + 1]
    runs = .array~new                            -- what covers this band, by left edge
    do r over clipped
      if r[2] < y1 & r[4] > y0 then runs~append(.array~of(r[1], r[3]))
    end
    runs = runs~sortWith(.RunComparator~new)
    x = 0
    do run over runs
      if run[1] > x then out~append(.array~of(x, y0, run[1], y1))
      x = max(x, run[2])
    end
    if x < width then out~append(.array~of(x, y0, width, y1))
  end
  return out

-- orders [left, right] runs by left
::class RunComparator
::method compare
  use strict arg a, b
  return sign(a[1] - b[1])


/* The keys a game reads, polled each tick: .Keyboard~getAsyncKeyState says
   whether a key is down now (upstream ooDialog; ooDialog/WASM keeps the keys
   held in the page), so a held key is held, with no wait for the keyboard's
   repeat and no key-up event needed.  Each semantic key has virtual key
   codes; it is pressed when any of them is down, released when none is. */
::class OodGameKeys public
::constant module_version "0.1.0"
::constant module_lastChanged "2026-12-10"
::attribute codes                     -- .Directory: semantic key -> blank-separated virtual key codes
::attribute keyboard                  -- what answers getAsyncKeyState: ooDialog's .Keyboard
-- keyboard: the program passes .Keyboard, from its own ::requires "ooDialog.cls";
-- this file does not require ooDialog.cls, so its own .Keyboard is found only
-- when something put one in .local or .environment (v0.30)
::method init
  expose input codes was keyboard
  use strict arg input, keyboard = (.Keyboard)
  codes = .directory~new
  codes["LEFT"] = "37 65"               -- left arrow, A
  codes["RIGHT"] = "39 68"              -- right arrow, D
  codes["JUMP"] = "38 32 87"            -- up arrow, space, W
  was = .directory~new
-- is any of the key's codes down?  (a separate method, so a test can stand in for the keyboard)
::method isDown
  expose keyboard
  use strict arg codeList
  do code over codeList~makeArray(" ")
    if keyboard~getAsyncKeyState(code) then return .true
  end
  return .false
::method poll
  expose input codes was
  do key over codes~allIndexes
    down = self~isDown(codes[key])
    if down == (was[key] == .true) then iterate          -- no change
    if down then input~press(key)
    else input~release(key)
    was[key] = down
  end
-- the dialog lost the keyboard: forget what was held
::method clear
  expose input was
  was~empty
  input~clear


/* Load the game core into the caller's package, from whichever library folder
   the designer's Libraries panel installed it to: lib/alchemy/ from the
   Alchemy estate, lib/local/... from files handed in.  The program names no
   folder, so it runs either way.  Answers the path of Input.cls, "" when no
   library folder has it.
     where = oodGameLoad(.context~package, folderOfTheProgram)               */
::routine oodGameLoad public
  use strict arg pkg, programDir
  if programDir == "" then programDir = directory()   -- a program with no file yet runs where it is (v0.83: "/lib" was searched)
  programDir = programDir~strip("T", "/")~strip("T", "\")
  call SysFileTree programDir"/lib/Input.cls", "found.", "FOS"
  do i = 1 to found.0
    path = found.i~changeStr("\", "/")
    -- the core's Input.cls, not another library's file of the same name
    s = .stream~new(path)
    text = s~charIn(1, s~chars)
    s~close
    if text~pos("::class PlatformInput") = 0 then iterate
    pkg~loadPackage(path)
    return path
  end
  return ""
