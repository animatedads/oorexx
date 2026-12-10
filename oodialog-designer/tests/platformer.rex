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

/* platformer.rex -- the Platformer example: ChatGPT's game core
   (oorexx_game_core: GameCore.cls, Platform.cls, Input.cls) on a drawing
   area.  A 20 Hz timer polls the keys (OodGameKeys), advances the core's
   fixed 60 Hz simulation three ticks, and redraws; DRAW paints the core's
   draw commands (OodGameRenderer).  The program names no library folder:
   oodGameLoad finds the core wherever the Libraries panel installed it.
   Architecture: Tom Dyer.  Game core: ChatGPT.  Code: Claude (Opus 5.5).

   usage: rexx platformer.rex [out.rex]                                      */
parse arg outFile
d = .platformerDesign~build
if outFile \= "" then do
  st = .stream~new(outFile~strip)
  st~open("write replace")
  st~charOut(d~generate)
  st~close
  say "platformer: wrote" outFile~strip
end
return d

::requires "OodDesigner.cls"

::class platformerDesign public
::method build class
  nl = "0a"x
  d = .OodDesign~new("Platformer")
  d~addRequire("OodGame.cls")
  d~setProp("form", "title", "Platformer: the game core on a drawing area")
  d~setProp("form", "w", 260)
  d~setProp("form", "h", 150)
  n = d~addControl("DRAWAREA", 8, 8)
  d~setProp(n, "name", "stage")
  d~setGeometry("stage", 8, 8, 244, 112)
  d~setProp("stage", "erase", 0)          -- DRAW paints every pixel: no white flash between frames
  n = d~addControl("STATIC", 8, 126)
  d~setProp(n, "name", "lblHelp")
  d~setGeometry("lblHelp", 8, 126, 196, 18)
  d~setProp("lblHelp", "text", "Arrows or A/D move; Up, W or space jumps. Climb the bricks for the coin.")
  n = d~addControl("STATIC", 208, 126)
  d~setProp(n, "name", "lblScore")
  d~setGeometry("lblScore", 208, 126, 44, 10)
  d~setProp("lblScore", "text", "Coins: 0")
  n = d~addControl("TIMER", 0, 0)
  d~setProp(n, "name", "tick")
  d~setProp("tick", "interval", "0.05")
  init = .array~new
  init~append("expose frame keys painter reward coins")
  init~append("coins = 0")
  init~append("-- the core, from whichever library folder Libraries... installed it to")
  init~append("where = oodGameLoad(.context~package, filespec(""LOCATION"", .context~package~name))")
  init~append("if where == """" then do")
  init~append("  call errorDialog ""This example needs ChatGPT's game core (oorexx_game_core):"" -")
  init~append("    ""open Libraries..., install Input.cls (it brings Platform.cls and GameCore.cls), then Run again.""")
  init~append("  return")
  init~append("end")
  init~append("r = self~stage~clientRect                  -- pixels: the core draws in pixels")
  init~append("w = r~right - r~left")
  init~append("h = r~bottom - r~top")
  init~append("world = 3 * w                              -- the level is three screens wide")
  init~append("groundY = h - 20")
  init~append("map = .PlatformMap~new")
  init~append("do x = 0 to world - 32 by 32")
  init~append("  map~add(.PlatformTile~new(.GameBounds~new(.GamePosition~new(x, groundY), 32, 20), ""ground""))")
  init~append("end")
  init~append("do x = 160 to 256 by 32                    -- bricks to climb: their top is 56 px up")
  init~append("  map~add(.PlatformTile~new(.GameBounds~new(.GamePosition~new(x, groundY - 56), 32, 16)))")
  init~append("end")
  init~append("reward = .RewardTile~new(.GameBounds~new(.GamePosition~new(216, groundY - 126), 16, 16))")
  init~append("map~add(reward)                            -- butt it from below, from the bricks")
  init~append("pos = .GamePosition~new(40, groundY - 24)")
  init~append("body = .GameBounds~new(pos, 16, 24)")
  init~append("velocity = .GameVelocity~new(0, 0)")
  init~append("player = .GameActor~new(""player"", pos)")
  init~append("input = .PlatformInput~new")
  init~append("platformBody = .PlatformBody~new(player, body, velocity, map)")
  init~append("player~add(.PlatformController~new(input, velocity, platformBody))   -- the controller before the body")
  init~append("player~add(platformBody)")
  init~append("scene = .GameScene~new")
  init~append("scene~add(player)")
  init~append("camera = .PlatformCamera~new(w, world)")
  init~append("frame = .PlatformFrame~new(.GameClock~new(1/60), scene, map, camera, body, .PlatformView~new)")
  init~append("keys = .OodGameKeys~new(input, .Keyboard)        -- ooDialog's keyboard, from this program's ::requires")
  init~append("painter = .OodGameRenderer~new")
  d~setEventCode("form", "INIT", init~makeString("L", nl))
  tick = .array~new
  tick~append("expose keys frame reward coins")
  tick~append("if \var(""FRAME"") then return                -- no core: nothing to run")
  tick~append("keys~poll")
  tick~append("frame~advance(3)                           -- 3 ticks of 1/60 s: one 0.05 s timer tick")
  tick~append("if coins = 0 & reward~appearance == ""spent"" then do")
  tick~append("  coins = 1")
  tick~append("  self~lblScore~setText(""Coins: 1"")")
  tick~append("end")
  tick~append("self~stage_redraw")
  d~setEventCode("tick", "TICK", tick~makeString("L", nl))
  draw = .array~new
  draw~append("expose painter frame")
  draw~append("use arg dc, area")
  draw~append("-- the commands, then white wherever none of them is: each pixel painted once")
  draw~append("if var(""FRAME"") then painter~draw(dc, area, frame~commands, 19)")
  d~setEventCode("stage", "DRAW", draw~makeString("L", nl))
  return d
