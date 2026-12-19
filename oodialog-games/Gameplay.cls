/* Architecture: Tom Dyer. Implementation: ChatGPT GPT-6.2. */
::requires 'GameCore.cls'
::class GameHealth public
::constant module_version '0.1-dev5'
::constant module_lastChanged '2026-12-10'
::attribute remaining get
::attribute damaged get
::attribute destroyed get
::method init
  expose remaining damaged destroyed
  use strict arg remaining
  if \remaining~datatype('W') | remaining<1 then raise syntax 93.900 array('Positive integer health required')
  damaged=.GameSignal~new
  destroyed=.GameSignal~new
::method hit
  expose remaining damaged destroyed
  if remaining=0 then return .false
  remaining=remaining-1
  if remaining=0 then destroyed~emit(self)
  else damaged~emit(self)
  return .true

::class GameScore public
::constant module_version '0.1-dev5'
::constant module_lastChanged '2026-12-10'
::attribute points get
::method init
  expose points
  points=0
::method add
  expose points
  use strict arg amount
  points=points+amount

::class GameLives public
::constant module_version '0.1-dev5'
::constant module_lastChanged '2026-12-10'
::attribute remaining get
::method init
  expose remaining
  use strict arg remaining
  if \remaining~datatype('W') | remaining<1 then raise syntax 93.900 array('Positive integer lives required')
::method lose
  expose remaining
  if remaining>0 then remaining=remaining-1
  return remaining

::class GameScoreAward public
::constant module_version '0.1-dev5'
::constant module_lastChanged '2026-12-10'
::method init
  expose score amount
  use strict arg score,amount
::method award
  expose score amount
  use strict arg event
  score~add(amount)
