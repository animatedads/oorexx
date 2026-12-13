/*----------------------------------------------------------------------------*/
/* CrateCrasher.cls -- the Crate Crasher game engine.                         */
/*                                                                            */
/* A Breakout-style arcade game: a loading platform bounces a steel ball to  */
/* smash a stack of crates.  Pure ooRexx -- no ooDialog dependency -- so    */
/* the whole game can be driven and tested headlessly.  The dialog (built    */
/* by cratecrasher_design.rex) only draws what this class reports and sends  */
/* it key presses and timer ticks.                                            */
/*                                                                            */
/* The field is 240 wide by 120 high.  The paddle is 36 wide, the ball is   */
/* 4 by 4, and the crates are 26 by 8 in 3 rows of 8.  The top row is steel  */
/* (two hits); breaking a steel crate drops a bonus that widens the paddle.  */
/* Three lives; clear all 24 crates to win.                                   */
/*                                                                            */
/* Original game design and code: MuSE (Meta Muse). Estate architecture: Tom Dyer. Refactor: ChatGPT GPT-6.2.                                   */
/*----------------------------------------------------------------------------*/

::requires 'Gameplay.cls'
::class CrateCrasher public
::constant module_version '0.1-dev5'
::constant module_lastChanged '2026-12-10' 

::method init
  expose fieldW fieldH padX padY padW padH padStep padWMax padW0 ballX ballY ballVX ballVY ballSize spd bricks broken totalBricks score lives state bonusX bonusY bonusActive bonusSize bonusFall prevX prevY
  fieldW = 240
  fieldH = 120
  padW0 = 36
  padW = padW0
  padWMax = 60
  padH = 5
  padStep = 5
  padY = fieldH - 8
  padX = (fieldW - padW) % 2
  ballSize = 4
  ballX = padX + (padW % 2) - (ballSize % 2)
  ballY = padY - ballSize
  ballVX = 0
  ballVY = 0
  spd = 2
  score = .GameScore~new
  lives = .GameLives~new(3)
  state = "ready"
  broken = 0
  totalBricks = 24
  bonusActive = .false
  bonusX = 0
  bonusY = 0
  bonusSize = 6
  bonusFall = 2
  prevX = ballX
  prevY = ballY
  bricks = .array~new
  self~buildBricks
  return self

::method buildBricks
  expose bricks score
  bricks = .array~new
  do row = 0 to 2
    y = 8 + row * 10
    do col = 0 to 7
      x = 9 + col * 28
      if row = 0 then b = .CrasherCrate~new(x,y,"steel",score)
      else b = .CrasherCrate~new(x,y,"normal",score)
      bricks~append(b)
    end
  end
  return .true

::method movePaddle
  expose fieldW padX padW padStep ballX ballY ballSize state padY
  use strict arg dir
  padX = padX + dir * padStep
  if padX < 0 then padX = 0
  if padX + padW > fieldW then padX = fieldW - padW
  if state = "ready" then do
    ballX = padX + (padW % 2) - (ballSize % 2)
    ballY = padY - ballSize
  end
  return .true

::method launch
  expose state ballVX ballVY spd
  if state = "ready" then do
    state = "play"
    ballVX = 1
    ballVY = 0 - spd
  end
  return .true

::method step
  expose fieldW fieldH padX padY padW padH ballX ballY ballVX ballVY ballSize spd bricks broken totalBricks score lives state bonusX bonusY bonusActive bonusSize bonusFall prevX prevY
  if state \= "play" then return .false
  prevX = ballX
  prevY = ballY
  ballX = ballX + ballVX
  ballY = ballY + ballVY
  /* walls: left, right, top */
  if ballX < 0 then do
    ballX = 0
    ballVX = ballVX~abs
  end
  if ballX + ballSize > fieldW then do
    ballX = fieldW - ballSize
    ballVX = 0 - ballVX~abs
  end
  if ballY < 0 then do
    ballY = 0
    ballVY = ballVY~abs
  end
  /* paddle: only when the ball is coming down onto it */
  if ballVY > 0 then do
    if ballY + ballSize >= padY & ballY < padY + padH & ballX + ballSize > padX & ballX < padX + padW then do
      self~bouncePaddle
    end
  end
  /* crates: at most one per tick, so a single hit cannot flip twice */
  self~hitBrick
  /* bonus, if one is falling */
  if bonusActive then self~stepBonus
  /* past the paddle: lose a life */
  if ballY > fieldH then self~loseBall
  return .true

::method bouncePaddle
  expose padX padW padY ballX ballY ballVX ballVY ballSize spd
  ballY = padY - ballSize
  ballVY = 0 - spd
  hitPos = ballX + (ballSize % 2) - padX
  third = padW % 3
  if hitPos < third then ballVX = 0 - spd
  else if hitPos < third * 2 then do
    if ballX + (ballSize % 2) >= padX + (padW % 2) then ballVX = 1
    else ballVX = 0 - 1
  end
  else ballVX = spd
  return .true

::method hitBrick
  expose ballX ballY ballVX ballVY ballSize bricks broken totalBricks score spd state bonusActive bonusX bonusY prevX prevY
  do i = 1 to bricks~items
    b = bricks[i]
    if b~broken then iterate
    if ballX + ballSize > b~x & ballX < b~x + b~w & ballY + ballSize > b~y & ballY < b~y + b~h then do
      /* came from above or below: flip vertical; from the side: flip horizontal */
      if prevY + ballSize <= b~y | prevY >= b~y + b~h then ballVY = 0 - ballVY
      else ballVX = 0 - ballVX
      if b~kind = "steel" & b~hits = 0 then do
        b~hit
      end
      else do
        b~hit
        broken = broken + 1
        if b~kind = "steel" then do
          if \ bonusActive then do
            bonusActive = .true
            bonusX = b~x + (b~w % 2) - 3
            bonusY = b~y + b~h
          end
        end
        self~updateSpeed
      end
      if broken = totalBricks then state = "won"
      return .true
    end
  end
  return .true

::method updateSpeed
  expose spd broken
  spd = 2 + (broken % 8)
  if spd > 4 then spd = 4
  return .true

::method stepBonus
  expose padX padY padW padH padWMax bonusX bonusY bonusActive bonusSize bonusFall score fieldH
  bonusY = bonusY + bonusFall
  if bonusY + bonusSize >= padY & bonusY < padY + padH & bonusX + bonusSize > padX & bonusX < padX + padW then do
    bonusActive = .false
    padW = padW + 12
    if padW > padWMax then padW = padWMax
    score~add(50)
  end
  else if bonusY > fieldH then bonusActive = .false
  return .true

::method loseBall
  expose lives state ballX ballY ballVX ballVY padX padW padW0 padY ballSize
  lives~lose
  if lives~remaining <= 0 then do
    state = "lost"
    return .true
  end
  padW = padW0
  state = "ready"
  ballX = padX + (padW % 2) - (ballSize % 2)
  ballY = padY - ballSize
  ballVX = 0
  ballVY = 0
  return .true

::method commands
  expose fieldW fieldH padX padY padW padH ballX ballY ballSize bricks bonusX bonusY bonusActive bonusSize
  output=.array~new
  output~append(.array~of('background',0,0,fieldW,fieldH))
  do b over bricks
    if b~broken then iterate
    appearance=b~kind
    if b~kind='steel' & b~hits=1 then appearance='steel-cracked'
    output~append(.array~of(appearance,b~x,b~y,b~w,b~h))
  end
  output~append(.array~of('paddle',padX,padY,padW,padH))
  output~append(.array~of('ball',ballX,ballY,ballSize,ballSize))
  if bonusActive then output~append(.array~of('bonus',bonusX,bonusY,bonusSize,bonusSize))
  return output

/* -- getters (explicit, one per value) -- */

::method score
  expose score
  return score~points

::method lives
  expose lives
  return lives~remaining

::method state
  expose state
  return state

::method scoreText
  expose score lives state broken totalBricks
  if state = "won" then return "You win!  Score: " || score~points
  if state = "lost" then return "Game over.  Score: " || score~points
  return "Score: " || score~points || "  Lives: " || lives~remaining || "  Crates left: " || (totalBricks - broken)

::method fieldW
  expose fieldW
  return fieldW

::method fieldH
  expose fieldH
  return fieldH

::method paddleX
  expose padX
  return padX

::method paddleW
  expose padW
  return padW

::method paddleY
  expose padY
  return padY

::method ballX
  expose ballX
  return ballX

::method ballY
  expose ballY
  return ballY

::method ballVX
  expose ballVX
  return ballVX

::method ballVY
  expose ballVY
  return ballVY

::method speed
  expose spd
  return spd

::method brokenCount
  expose broken
  return broken

::method cratesLeft
  expose broken totalBricks
  return totalBricks - broken

::method bonusActive
  expose bonusActive
  return bonusActive

::method bonusX
  expose bonusX
  return bonusX

::method bonusY
  expose bonusY
  return bonusY

::method brickAt
  expose bricks
  use strict arg n
  return bricks[n]~snapshot


/* MuSE's original game rules retained; crate state and score delegated. */
::class CrasherCrate public
::constant module_version '0.1-dev5'
::constant module_lastChanged '2026-12-10'
::attribute x get
::attribute y get
::attribute kind get
::constant w 26
::constant h 8
::method init
  expose x y kind health maximum
  use strict arg x,y,kind,score
  maximum=1
  if kind='steel' then maximum=2
  health=.GameHealth~new(maximum)
  if kind='steel' then do
    health~damaged~subscribe(.GameScoreAward~new(score,5),'AWARD')
    health~destroyed~subscribe(.GameScoreAward~new(score,25),'AWARD')
  end
  else health~destroyed~subscribe(.GameScoreAward~new(score,10),'AWARD')
::method hit
  expose health
  return health~hit
::method hits
  expose health maximum
  return maximum-health~remaining
::method broken
  expose health
  return health~remaining=0
::method snapshot
  snapshot=.directory~new
  do key over .array~of('x','y','w','h','kind','hits','broken')
    snapshot[key]=self~send(key)
  end
  return snapshot
