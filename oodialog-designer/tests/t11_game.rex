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

/* t11_game.rex -- OodGame.cls: the renderer and the keys a game made with
   the designer uses (v0.29).  The renderer and the keys are checked against
   stand-ins for the drawing area and the keyboard; then, when the game core
   (oorexx_game_core, ChatGPT's) is on REXX_PATH, against its real
   PlatformFrame and PlatformInput.  Without the core those checks are
   skipped, and say so.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx t11_game.rex          (REXX_PATH: src, and the core's folder) */
checks = 0
fails = 0

-- 1. the renderer, on a stand-in area that records what it is asked to do
area = .StandInArea~new
r = .OodGameRenderer~new
cmds = .array~of(.array~of("ground", 0, 100, 200, 20), .array~of("player", 10.4, 83.6, 16, 16), .array~of("rock", 1, 2, 3, 4))
r~draw("DC1", area, cmds)
call check "a rectangle a command", r~drawn = 3 & area~rects~items = 3
call check "  filled: rectangle's sixth argument is FILL", area~rects[1][6] == "FILL" & area~rects[2][6] == "FILL"
call check "  rounded: 10.4, 83.6 + 16 -> 10 84 26 100", area~rects[2]~section(2, 4)~makeString("L", " ") == "10 84 26 100"
call check "  a brush a colour, made once", area~brushes~items = 3
r~draw("DC1", area, cmds)
call check "  drawn again: no new brushes", area~brushes~items = 3
call check "  the DC's own brush back at the end", area~selected~lastItem == "OLD"
call check "  an unknown appearance has a colour of its own", area~brushes~hasItem(r~unknownColour) & r~colourOf("rock") \= r~colourOf("player")
r~draw("DC1", area, .array~new)
call check "  nothing to draw: no brush, nothing selected", r~drawn = 0

-- 1b. the background (v0.1.1): the area cut into the parts no command covers
g = r~gaps(.array~new, 10, 10)
call check "background: nothing drawn, one gap, the whole area", g~items = 1 & g[1]~makeString("L", " ") == "0 0 10 10"
g = r~gaps(.array~of(.array~of(2, 2, 5, 5)), 10, 10)
call check "  one rectangle in the middle: four gaps round it", g~items = 4 & area(g) + 9 = 100
g = r~gaps(.array~of(.array~of(-5, -5, 3, 3), .array~of(20, 20, 30, 30)), 10, 10)
call check "  one off the edge (clipped), one outside (left out): 91 pixels", area(g) = 91
-- every pixel painted once: by a gap, or by a rectangle (rectangles may
-- overlap each other, gaps never overlap anything)
call random , , 7
ok = .true
do trial = 1 to 20 while ok
  rs = .array~new
  do random(0, 6)
    x = random(-5, 40); y = random(-5, 30)
    rs~append(.array~of(x, y, x + random(1, 15), y + random(1, 12)))
  end
  g = r~gaps(rs, 40, 30)
  do y = 0 to 29 while ok
    do x = 0 to 39 while ok
      inG = 0
      do q over g
        if x >= q[1] & x < q[3] & y >= q[2] & y < q[4] then inG += 1
      end
      inR = 0
      do q over rs
        if x >= q[1] & x < q[3] & y >= q[2] & y < q[4] then inR = 1
      end
      ok = (inG + inR = 1)
    end
  end
end
call check "  20 random scenes, 40 x 30: every pixel painted exactly once", ok
stage = .StandInStage~new
r~draw("DC3", stage, .array~of(.array~of("player", 2, 2, 3, 3)), 19)
call check "  draw with a background: the commands, then the gaps filled white", r~drawn = 1 & r~filled = 4 & stage~fills~items = 4 & stage~brushes~lastItem = 19
call check "  the gaps as the area's own rectangle class", stage~fills[1]~isA(.StandInRect) & stage~fills[1]~right = 366
r~draw("DC4", stage, .array~of(.array~of("player", 2, 2, 3, 3)))
call check "  without a background: nothing filled", r~filled = 0

-- 2. the keys, with a stand-in keyboard and a stand-in input
input = .StandInInput~new
keys = .KeysAt~new(input)
keys~down = "39"
keys~poll
call check "right arrow down: RIGHT pressed", input~log == "press RIGHT"
keys~poll
call check "  held: pressed once, not again", input~log == "press RIGHT"
keys~down = "68 32"
keys~poll
call check "  D keeps RIGHT; space presses JUMP", input~log == "press RIGHT|press JUMP"
keys~down = ""
keys~poll
call check "  all up: both released", input~log~pos("release RIGHT") > 0 & input~log~pos("release JUMP") > 0
keys~clear
call check "  clear clears the input", input~log~right(5) == "clear"

-- 3. with the real core, when it is here
signal on syntax name noCore
.context~package~loadPackage("Input.cls")
signal off syntax
coreIn = .context~package~findClass("PlatformInput")
call check "the game core is here:" coreIn~module_version, coreIn \== .nil
map = .context~package~findClass("PlatformMap")~new
tile = .context~package~findClass("PlatformTile")
pos = .context~package~findClass("GamePosition")
bnd = .context~package~findClass("GameBounds")
map~add(tile~new(bnd~new(pos~new(0, 100), 1000, 20), "ground"))
p = pos~new(0, 84)
a = .context~package~findClass("GameActor")~new("player", p)
b = bnd~new(p, 16, 16)
v = .context~package~findClass("GameVelocity")~new
body = .context~package~findClass("PlatformBody")~new(a, b, v, map)
gin = coreIn~new
a~add(.context~package~findClass("PlatformController")~new(gin, v, body))
a~add(body)
scene = .context~package~findClass("GameScene")~new
scene~add(a)
clock = .context~package~findClass("GameClock")~new(1/60)
cam = .context~package~findClass("PlatformCamera")~new(128, 1000)
frame = .context~package~findClass("PlatformFrame")~new(clock, scene, map, cam, b, .context~package~findClass("PlatformView")~new)
frame~advance(1)
gk = .KeysAt~new(gin)
gk~down = "39"
gk~poll
frame~advance(3)
call check "  right arrow held: the player moves right (x" p~x")", p~x > 0
gk~down = ""
gk~poll
x = p~x
frame~advance(3)
call check "  released: it stops", p~x = x
gk~down = "38"
gk~poll
frame~advance(3)
call check "  up arrow: it jumps (y" p~y")", p~y < 84
cmds = frame~commands
area = .StandInArea~new
r~draw("DC2", area, cmds)
call check "  its commands drawn, the player last", r~drawn = cmds~items & cmds~lastItem[1] == "player"

-- 4. the Platformer example's own event code, run headless: its INIT, TICK and
--    DRAW, in a package of their own named as the program would be, with the
--    core in that folder's lib/local/ as Libraries... installs it, a stand-in
--    keyboard (.Keyboard in .local) and stand-ins for the drawing area and label
.context~package~loadPackage("platformer.rex")
design = .context~package~findClass("platformerDesign")~build
coreDir = filespec("LOCATION", coreIn~package~name)
base = value("TMPDIR", , "ENVIRONMENT")
if base == "" then base = value("TEMP", , "ENVIRONMENT")
if base == "" then base = "/tmp"
dir = SysTempFileName(base"/t11pf_?????")
call SysMkDir dir
call SysMkDir dir"/lib"
call SysMkDir dir"/lib/local"
do f over .array~of("GameCore.cls", "Platform.cls", "Input.cls")
  call copyFile coreDir || f, dir"/lib/local/"f
end
nl = "0a"x
src = .array~new
src~append('::requires "OodGame.cls"')
src~append('::class StandInPlatformer public')
src~append('::attribute stage')
src~append('::attribute lblScore')
src~append('::method init')
src~append('  expose stage lblScore')
src~append('  stage = .local["T11_STAGE"]')
src~append('  lblScore = .local["T11_SCORE"]')
src~append('::method stage_redraw')
src~append('  self~on_stage_draw("DC", self~stage)')
do ev over .array~of("form INIT", "tick TICK", "stage DRAW")
  parse var ev ctl event
  src~append('::method on_'ctl'_'event~lower)
  do line over design~getEventCode(ctl, event)~makeArray(nl)
    src~append("  "line)
  end
end
src~append('::routine errorDialog public')
src~append('  .local["T11_ERROR"] = arg(1)')
.local["T11_STAGE"] = .StandInStage~new
.local["T11_SCORE"] = .StandInLabel~new
.local["T11_DOWN"] = ""
.local["KEYBOARD"] = .StandInKeyboard
pkg = .Package~new(dir"/Platformer.rex", src)
game = pkg~findClass("StandInPlatformer")~new
game~on_form_init
call check "the Platformer's INIT found the core in lib/local/ and built the level", .local["T11_ERROR"] == .nil
stage = .local["T11_STAGE"]
-- the level as a player would take it: run right, jump onto the bricks,
-- stop over them, then jump up into the coin.  One step = one 0.05 s timer tick
do t = 1 to 76
  select
    when t <= 15 then .local["T11_DOWN"] = "39"          -- right arrow
    when t <= 31 then .local["T11_DOWN"] = "39 38"       -- right and up: jump onto the bricks
    when t <= 45 then .local["T11_DOWN"] = "38"          -- right let go: land on them
    when t = 46 then .local["T11_DOWN"] = ""
    otherwise .local["T11_DOWN"] = "38"                  -- up again: into the coin
  end
  game~on_tick_tick
  if t = 1 then do
    first = stage~rects~items
    px = stage~rects~lastItem[2]
  end
  if t = 15 then moved = stage~rects~lastItem[2] > px
end
call check "  each tick drew the level, the player last (" || first "rectangles)", first > 3 & stage~brushes~hasItem(16)
call check "  the right arrow moved the player", moved == .true
call check "  the coin was had: the label says so", .local["T11_SCORE"]~text == "Coins: 1"
call check "  a spent coin is drawn grey", stage~brushes~hasItem(12)
-- and with no core where the program is: INIT says so and the timer does nothing
pkg2 = .Package~new(dir"/none/Platformer.rex", src)
.local["T11_STAGE"] = .StandInStage~new
game2 = pkg2~findClass("StandInPlatformer")~new
game2~on_form_init
call check "with no core: INIT tells the user to install it", .local["T11_ERROR"]~pos("Libraries") > 0
game2~on_tick_tick
call check "  and the timer draws nothing", .local["T11_STAGE"]~rects~items = 0
do f over .array~of("GameCore.cls", "Platform.cls", "Input.cls")
  call SysFileDelete dir"/lib/local/"f
end
call SysRmDir dir"/lib/local"
call SysRmDir dir"/lib"
call SysRmDir dir
signal done
noCore:
say "  SKIP the checks with the game core: Input.cls is not on REXX_PATH (oorexx_game_core, lane oorexx-game-development)"
done:
say "t11_game:" checks - fails "of" checks "checks passed"
return fails <> 0

area: procedure                        -- the pixels of a list of rectangles
  use arg list
  n = 0
  do q over list
    n += (q[3] - q[1]) * (q[4] - q[2])
  end
  return n

copyFile: procedure
  use arg from, to
  i = .stream~new(from)
  text = i~charIn(1, i~chars)
  i~close
  o = .stream~new(to)
  o~open("write replace")
  o~charOut(text)
  o~close
  return

check:
  use arg label, ok
  checks += 1
  if ok then say "  ok  " label
  else do
    say "  FAIL" label
    fails += 1
  end
  return

::requires "OodGame.cls"

-- a drawing area as the renderer sees it: what it is asked, kept
::class StandInArea
::attribute rects
::attribute brushes
::attribute selected
::method init
  expose rects brushes selected
  rects = .array~new
  brushes = .array~new
  selected = .array~new
::method createBrush
  expose brushes
  use arg colour
  brushes~append(colour)
  return "BRUSH" colour
::method objectToDC
  expose selected
  use arg dc, obj
  selected~append(obj)
  if selected~items = 1 then return "OLD"
  return selected[selected~items - 1]
::method rectangle
  expose rects
  rects~append(arg(1, "A"))

-- an input as the keys see it: press, release and clear, kept in order
::class StandInInput
::attribute log
::method init
  expose log
  log = ""
::method add private
  expose log
  use arg what
  if log == "" then log = what
  else log = log"|"what
::method press
  use arg key
  self~add("press" key)
::method release
  use arg key
  self~add("release" key)
::method clear
  self~add("clear")

-- the keys, with the keyboard a list of the codes held down
::class KeysAt subclass OodGameKeys
::attribute down
::method init
  expose down
  down = ""
  forward class (super)
::method isDown
  expose down
  use arg codeList
  do code over codeList~makeArray(" ")
    if wordpos(code, down) > 0 then return .true
  end
  return .false

-- the drawing area the Platformer's DRAW draws on, with a size: 366 x 182 pixels
::class StandInStage subclass StandInArea
::method clientRect
  return .StandInRect~new
::method getDC
  return "DC"
::method freeDC
  return 0
::method fillRect
  expose fills
  use arg dc, rect, brush
  if \var("FILLS") then fills = .array~new
  fills~append(rect)
::method fills
  expose fills
  if \var("FILLS") then fills = .array~new
  return fills
-- ooDialog's .Rect as the renderer sees it: new(left, top, right, bottom)
::class StandInRect
::attribute left
::attribute top
::attribute right
::attribute bottom
::method init
  expose left top right bottom
  use arg left = 0, top = 0, right = 366, bottom = 182

-- the Platformer's score label
::class StandInLabel
::attribute text
::method init
  expose text
  text = "Coins: 0"
::method setText
  expose text
  use arg text

-- .Keyboard as OodGameKeys asks it: a key is down when it is in .local["T11_DOWN"]
::class StandInKeyboard
::method getAsyncKeyState class
  use arg code
  return wordpos(code, .local["T11_DOWN"]) > 0
