/*----------------------------------------------------------------------------*/
/* OodGameView.cls -- draws a game's drawing commands in an ooDialog control. */
/*                                                                            */
/* The game core (oorexx_game_core: CrateCrasher~commands, PlatformFrame~     */
/* commands, LayeredView~commands) gives a frame as an Array of Arrays        */
/*   [appearance, x, y, width, height]                                        */
/* in the game's own pixels, from the top left, Y down.  This class draws     */
/* such a frame into one control of a dialog (a static frame or rectangle),  */
/* filled rectangles only, scaled so the game's field fills the control.     */
/*                                                                            */
/* It uses only ooDialog's own drawing methods (getDC, createBrush, fillRect, */
/* freeDC), so it runs on Windows ooDialog and on ooDialog/WASM alike.        */
/*                                                                            */
/*   view = .OodGameView~new(dialog, controlID, fieldW, fieldH)               */
/*   view~setAppearance("ball", 0)      -- an appearance and a colour index   */
/*   view~render(engine~commands)       -- once per frame                     */
/*   view~unknown                       -- appearances met with no colour    */
/*                                                                            */
/* Colours are ooDialog palette indexes 0 to 19 (13 red, 19 white ...).       */
/* An appearance with no colour is drawn in index 11 (grey) and named in      */
/* view~unknown, so a new appearance is seen, not silently lost.              */
/*                                                                            */
/* Coordinates are rounded to whole pixels (the core may give fractions).    */
/* The field is scaled by the same factor on both axes, the largest that     */
/* fits, and drawn from the top left.                                         */
/*                                                                            */
/* Call render from the thread that steps the game, so a frame is never      */
/* drawn half way through a step.                                             */
/*                                                                            */
/* This file is licensed under the Common Public License v1.0.               */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-10.            */
/*----------------------------------------------------------------------------*/

::class OodGameView public

::method module_version class
  return "0.1.0"

::attribute unknown get                -- a Set of the appearances drawn with no colour given

::method init
  expose dlg id fieldW fieldH colours brushes unknown
  use strict arg dlg, id, fieldW, fieldH
  if \fieldW~datatype("N") | \fieldH~datatype("N") then raise syntax 93.900 array("OodGameView: the field width and height must be numbers")
  if fieldW <= 0 | fieldH <= 0 then raise syntax 93.900 array("OodGameView: the field width and height must be above 0")
  colours = .directory~new
  brushes = .directory~new
  unknown = .set~new
  /* The appearances of oorexx_game_core 0.1-dev5, as a starting palette. */
  self~setAppearance("background", 19)      -- white
  self~setAppearance("normal", 13)          -- Crate Crasher: red crate
  self~setAppearance("steel", 12)           -- dark grey
  self~setAppearance("steel-cracked", 11)   -- grey
  self~setAppearance("paddle", 4)           -- navy
  self~setAppearance("ball", 0)             -- black
  self~setAppearance("bonus", 15)           -- yellow
  self~setAppearance("ground", 2)           -- platformer: dark green
  self~setAppearance("brick", 1)            -- dark red
  self~setAppearance("reward", 15)          -- yellow
  self~setAppearance("spent", 7)            -- light grey
  self~setAppearance("player", 16)          -- blue

::method setAppearance                 -- the colour index of one appearance
  expose colours
  use strict arg name, colour
  if \colour~datatype("W") then raise syntax 93.900 array("OodGameView: the colour of" name "must be a palette index, 0 to 19")
  if colour < 0 | colour > 19 then raise syntax 93.900 array("OodGameView: the colour of" name "must be a palette index, 0 to 19")
  colours[name~string~lower] = colour
  return .true

::method colourOf                      -- the colour index of an appearance; .nil if none was given
  expose colours
  use strict arg name
  return colours[name~string~lower]

::method scale                         -- the factor from the game's pixels to the control's
  expose dlg id fieldW fieldH
  r = dlg~newStatic(id)~clientRect
  if r == .nil then return 1
  sx = (r~right - r~left) / fieldW
  sy = (r~bottom - r~top) / fieldH
  if sx < sy then return sx
  return sy

::method render                        -- draw one frame; the number of rectangles drawn
  expose dlg id brushes unknown
  use strict arg commands
  if \commands~isA(.Array) then raise syntax 93.900 array("OodGameView: render needs the Array of drawing commands")
  ctl = dlg~newStatic(id)
  if ctl == .nil then return 0          -- (the dialog is closing)
  k = self~scale
  dc = ctl~getDC
  if dc == 0 | dc == .nil then return 0
  drawn = 0
  do cmd over commands
    if \cmd~isA(.Array) then iterate
    if cmd~items < 5 then iterate
    name = cmd[1]~string~lower
    colour = self~colourOf(name)
    if colour == .nil then do
      unknown~put(name)
      colour = 11
    end
    brush = brushes[colour]
    if brush == .nil then do
      brush = ctl~createBrush(colour)
      brushes[colour] = brush
    end
    left = (cmd[2] * k)~format(, 0)
    top = (cmd[3] * k)~format(, 0)
    right = ((cmd[2] + cmd[4]) * k)~format(, 0)
    bottom = ((cmd[3] + cmd[5]) * k)~format(, 0)
    if right <= left | bottom <= top then iterate
    ctl~fillRect(dc, .Rect~new(left, top, right, bottom), brush)
    drawn += 1
  end
  ctl~freeDC(dc)
  return drawn

::requires "ooDialog.cls"
