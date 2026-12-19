/* Architecture: Tom Dyer. Implementation: ChatGPT (GPT-6.2). */
::class GamePosition public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute x
::attribute y
::method init
  expose x y
  use strict arg x=0,y=0
::method translate
  expose x y
  use strict arg dx,dy
  x=x+dx
  y=y+dy

::class GameVelocity public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute x
::attribute y
::method init
  expose x y
  use strict arg x=0,y=0

::class GameMotion public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::method init
  expose position velocity
  use strict arg position,velocity
::method tick
  expose position velocity
  use strict arg dt
  position~translate(velocity~x*dt,velocity~y*dt)

::class GameActor public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute name get
::attribute position get
::method components
  expose components
  return components~copy
::method init
  expose name position components
  use strict arg name,position
  components=.array~new
::method add
  expose components
  use strict arg component
  components~append(component)
::method tick
  expose components
  use strict arg dt
  do component over components~copy
    if component~hasMethod('TICK') then component~tick(dt)
  end

::class GameScene public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::method init
  expose actors
  actors=.array~new
::method add
  expose actors
  use strict arg actor
  actors~append(actor)
::method tick
  expose actors
  use strict arg dt
  do actor over actors~copy
    actor~tick(dt)
  end
::method snapshot
  expose actors
  return actors~copy

::class GameBounds public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute position get
::attribute width get
::attribute height get
::method init
  expose position width height
  use strict arg position,width,height
  if width<=0 | height<=0 then raise syntax 93.900 array('Bounds must be positive')
::method overlaps
  expose position width height
  use strict arg other
  p=other~position
  return position~x < p~x+other~width & p~x < position~x+width & position~y < p~y+other~height & p~y < position~y+height

::class GameClock public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute ticks get
::method init
  expose step ticks
  use strict arg step
  if step<=0 then raise syntax 93.900 array('Step must be positive')
  ticks=0
::method advance
  expose step ticks
  use strict arg target,count
  if \count~datatype('W') | count<0 then raise syntax 93.900 array('Count must be a nonnegative integer')
  do count
    target~tick(step)
    ticks=ticks+1
  end

::class GameSignal public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::method init
  expose listeners
  listeners=.array~new
::method subscribe
  expose listeners
  use strict arg target,message
  if \target~hasMethod(message) then raise syntax 93.900 array('Unknown event handler')
  listeners~append(.array~of(target,message))
::method emit
  expose listeners
  use strict arg event
  do listener over listeners~copy
    listener[1]~send(listener[2],event)
  end

::class GameContact public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute first get
::attribute second get
::method init
  expose first second
  use strict arg first,second

::class GameContactMonitor public
::constant module_version '0.1-dev1'
::constant module_lastChanged '2026-12-10'
::attribute entered get
::attribute exited get
::method init
  expose first second active entered exited
  use strict arg first,second
  active=.false
  entered=.GameSignal~new
  exited=.GameSignal~new
::method tick
  expose first second active entered exited
  use strict arg dt
  now=first~overlaps(second)
  if now=active then return
  active=now
  event=.GameContact~new(first,second)
  if now then entered~emit(event)
  else exited~emit(event)
