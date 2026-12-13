/*----------------------------------------------------------------------------*/
/* CrateCrasherGame.rex -- Crate Crasher in a plain ooDialog dialog.          */
/*                                                                            */
/* The game is CrateCrasher.cls of oorexx_game_core (0.1-dev5 to dev8;      */
/* game and engine: Muse (Meta Muse); refactor: ChatGPT GPT-6.2).  This     */
/* dialog only forwards keys and ticks to it and draws its commands with     */
/* OodGameView.cls.  Runs on Windows ooDialog and on ooDialog/WASM.           */
/*                                                                            */
/* The dialog class is not named CrateCrasher: a class of the program with    */
/* that name would hide the engine class of the same name.                    */
/*                                                                            */
/* One thread steps the game and draws it (the core asks for one simulation   */
/* thread): a key press is queued by the dialog and done by the game thread   */
/* before the next step.                                                      */
/*                                                                            */
/* Keys: Left or A, Right or D move the platform; Up, W or Space launch.      */
/*                                                                            */
/* This file is licensed under the Common Public License v1.0.               */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-12-10.            */
/*----------------------------------------------------------------------------*/
dlg = .CrateCrasherGame~new
dlg~execute("SHOWTOP")
return 0                               -- (a game has no result; closing it is not an error)

::requires "ooDialog.cls"
::requires "CrateCrasher.cls"
::requires "OodGameView.cls"

::class CrateCrasherGame subclass UserDialog

::method init
  expose engine keys running
  forward class (super) continue
  engine = .CrateCrasher~new
  keys = .queue~new
  running = .false
  self~create(20, 20, 260, 152, "Crate Crasher: clear the stack, mind the drop", "CENTER")

::method defineDialog
  self~createWhiteRect(100, 8, 8, 244, 122)
  self~createStaticText(101, 8, 132, 244, 9, , "Arrows or A/D move; Up, W or Space launches the ball.")
  self~createStaticText(102, 8, 142, 244, 9, , "")

::method initDialog
  expose engine view running
  view = .OodGameView~new(self, 100, engine~fieldW, engine~fieldH)
  self~connectKeyPress("onKey", "37, 38, 39, 32, 65, 68, 87")
  self~newStatic(102)~setText(engine~scoreText)
  running = .true
  self~start("gameLoop")

::method onKey unguarded               -- queued; the game thread does it
  expose keys
  use arg key
  keys~queue(key)

::method gameLoop unguarded            -- 20 frames a second: keys, one step, one frame
  expose engine view keys running
  do while running & self~isDialogActive
    do while keys~items > 0
      key = keys~pull
      select
        when key = 37 | key = 65 then engine~movePaddle(-1)
        when key = 39 | key = 68 then engine~movePaddle(1)
        otherwise engine~launch
      end
    end
    engine~step
    view~render(engine~commands)
    self~newStatic(102)~setText(engine~scoreText)
    call msSleep 50
  end

::method cancel unguarded
  expose running
  running = .false
  call msSleep 100
  return self~cancel:super

::method engine unguarded              -- (for a test)
  expose engine
  return engine

::method view unguarded                -- (for a test)
  expose view
  return view
