/* soundbench.rex: listens to a sound card without ears: what the card put out drives a loudspeaker of Rexx-tronics, the air of
   Physics World carries it one metre, a microphone hears it, and the virtual oscilloscope shows the microphone's voltage.

     usage: rexx soundbench.rex RECORDING CHANNEL START [SHOW]
            RECORDING  16 bits, two channels, 48000 a second, no header: the monitor of the sound card (parec)
            CHANNEL    L or R;   START  the sample to start at;   SHOW  1: draw the scope's screen, 2: its first 10 ms in mV
            REXX_PATH  Rexx-tronics 0.1-dev33 src, and from its deps the rexx folders of Physics World, Units, Maths
            It takes two to three minutes: 70 ms are solved in steps of 50 us.

   The circuit, one for each side:

        sound card           R 8 ohm      L 1 mH      voice coil (back EMF)
      (+)---- DRIVE ----[ RW ]---- R_L ----[ LW ]---- COIL ----( EMF )----+
      (-)-----------------------------------------------------------------+---- ground
                                                                    |
                                                     diaphragm 10 g, 50 cm2, resonance 200 Hz
                                                                    |   1 m of air
                                                                    v
      scope <---- MICOUT ----( MIC 50 mV/Pa, 2.5 V bias )---- ground,  100 kohm across it

   Architecture: Tom Dyer (the bench, and the idea to listen this way).  Coding: Claude (Opus 5.6), 1 January 2027.
   The loudspeaker, the air and the microphone are wired as in Rexx-tronics' own test_physics_speaker_microphone_scope.rex.
   Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0.                                              */
numeric digits 20
parse arg file channel start show .
RATE = 48000; DT = 50                     -- the card's rate; a step of the solver, in microseconds
SETTLE = 30; WINDOW = 40                  -- milliseconds: the diaphragm starts from rest; then the scope looks
s = .stream~new(file); s~open("read")
need = trunc((SETTLE + WINDOW + 5) * RATE / 1000)
bytes = s~charIn(start * 4 + 1 + 2 * (channel == "R"), need * 4); s~close
volts = .array~new
do i = 1 to bytes~length - 1 by 4; volts~append(bytes~subStr(i, 2)~reverse~c2d(2) / 32768 * 2); end      -- 2 V at full scale
do while volts~items < need; volts~append(0); end

ctx = .Maths~defaultContext
zero = .MathVector3~new(0, 0, 0, ctx); axis = .MathVector3~new(1, 0, 0, ctx)
world = .PhysicalWorld~new
cone = .PhysicalBody~new("diaphragm", .SphereShape~new(.01), .PhysicalPose~identity(ctx))
basket = .PhysicalBody~new("frame", .SphereShape~new(.01), .PhysicalPose~new(.MathVector3~new(-.01, 0, 0, ctx), .nil, ctx))
world~addBody(cone); world~addBody(basket)
mass = .01
moving = .RigidBodyState~new(cone, .MechanicsMassProperties~pointMass(mass, .01), zero, zero)
frame = .RigidBodyState~new(basket, .MechanicsMassProperties~pointMass(1, .01), zero, zero, .true)
mechanics = .MechanicsSolver~new(world, zero)
mechanics~addBody(moving); mechanics~addBody(frame)
pi = RxCalcPi(16)
stiffness = mass * (2 * pi * 200) ** 2
mechanics~addSpring(.SpringConstraint~new(moving, frame, .01, stiffness, 2 * .15 * RxCalcSqrt(stiffness * mass), zero, zero))
coil = .LinearElectromechanicalTransducer~new("voice-coil", moving, zero, .PhysicalPose~identity(ctx), axis, .Units~q(4, .Units~newton / .Units~ampere), frame, zero)
radiator = .QuickPatch~new("radiator", moving, zero, axis, .Units~q(.005, .Units~squareMetre))
radiator~observe(.Units~q(0, .Units~second))

c = .Circuit~new
card = c~add(.SoundCardOutput~new("CARD", volts, RATE))
rw = c~add(.Resistor~new("RW", "8 ohm")); lw = c~add(.Inductor~new("LW", "1 mH", "0 A"))
emf = c~add(.PhysicsBackEmfSource~new("EMF", coil))
c~connectGround(card~negative); c~connectGround(emf~negative)
c~connect("DRIVE", .array~of(card~positive, rw~pin("A")))
c~connect("R_L", .array~of(rw~pin("B"), lw~pin("A")))
c~connect("COIL", .array~of(lw~pin("B"), emf~positive))
coupler = .TransientElectromechanicalCoupler~new(c, mechanics, .SimulationClock~new, .Units~q(DT, .Units~microsecond))
coupler~addBridge(.PhysicsElectromechanicalDriveBridge~new(emf))
coupler~begin
do (SETTLE + WINDOW) * 1000 % DT
  coupler~step
  radiator~observe(mechanics~timeQuantity)
end

air = .AcousticSolver~new(world)
ear = .AcousticMicrophone~new("air-mic", .PhysicalPose~new(.MathVector3~new(1, 0, 0, ctx), .nil, ctx))
buffer = .ContinuousMechanicalAcousticRenderer~render(radiator, air, ear, .Units~q(WINDOW / 1000, .Units~second), .Units~q(20000, .Units~hertz), .Units~q(SETTLE / 1000, .Units~second), .Units~q(600, .Units~hertz))
mic = .LinearMicrophoneTransducer~new("MIC", .Units~q(.05, .Units~volt / .Units~pascal), "2.5 V", "0 V", "5 V")
mic~bindAcousticBuffer(.AcousticSampleBuffer~new(buffer~samples, 20000, 0))       -- the microphone's clock starts with the window
m = .Circuit~new; load = .Resistor~new("MICLOAD", "100 kOhm")
m~add(mic); m~add(load)
m~connect("MICOUT", .array~of(mic~output, load~pin("A"))); m~connectGround(mic~reference); m~connectGround(load~pin("B"))
run = m~simulateTransient(.SimulationClock~new, .Units~q(WINDOW - .1, .Units~millisecond), .Units~q(50, .Units~microsecond))
trace = .VirtualOscilloscope~new~acquireSignal(run~signal("MICOUT"), .Units~q(0, .Units~millisecond), .Units~q(WINDOW - .2, .Units~millisecond), .Units~q(20, .Units~kilohertz))

v = .array~new; do one over trace~samples; v~append(one~voltage - 2.5); end
line = "swing" format((trace~maxVoltage - trace~minVoltage) * 1000, , 4)"mV"
best = 0; at = 0
do f = 440 to 900 by 4; a = level(v, f); if a > best then do; best = a; at = f; end; end
do f = at - 4 to at + 4 by .5; a = level(v, f); if a > best then do; best = a; at = f; end; end
if best < .0000001 then line = line "| silence"
else line = line "| strongest" format(at, , 1)"Hz"
line = line "| C" uv(523.25) "E" uv(659.26) "G" uv(783.99) "uV"
say line
if show == 1 then call screen v
if show == 2 then do; l = ""; do i = 1 to 200 by 2; l = l format(v[i] * 1000, , 3)~strip; end; say l; end
exit 0
uv: return format(level(v, arg(1)) * 1000000, , 1)

::routine level                           -- the amplitude at one frequency in the trace, in volts (a Hann window)
  use arg v, f
  n = v~items; re = 0; im = 0; w = 0; turn = 360 * f / 20000
  do i = 1 to n
    h = .5 - .5 * RxCalcCos(360 * (i - 1) / (n - 1), , "D"); w = w + h; a = turn * (i - 1) // 360
    re = re + v[i] * h * RxCalcCos(a, , "D"); im = im + v[i] * h * RxCalcSin(a, , "D")
  end
  return 2 * RxCalcSqrt(re * re + im * im) / w
::routine screen                          -- the first 10 ms
  use arg v
  top = 0; do i = 1 to 200; top = max(top, abs(v[i])); end
  if top == 0 then top = 1
  do row = 7 to -7 by -1
    l = ""
    do i = 1 to 200 by 2; if format(v[i] / top * 7, , 0) = row then l = l"*"; else if row = 0 then l = l"-"; else l = l" "; end
    say "  |"l"|"
  end
  say "   0 ms" copies(" ", 86) "10 ms"

/* A sound card's output as a part of a circuit: the voltage is what was recorded, in a straight line between the samples. */
::class SoundCardOutput subclass DCVoltageSource
::method init
  expose volts rate
  use strict arg id, volts, rate
  self~init:super(id, 0)
::method voltsAt
  expose volts rate
  numeric digits 30
  use strict arg time
  at = .RexxTronicsUnits~timePicoseconds(time) / .SimTime~PS_PER_S * rate
  i = at~trunc
  if i + 2 > volts~items then return 0
  return volts[i + 1] + (volts[i + 2] - volts[i + 1]) * (at - i)
::method transientStamp
  use strict arg context, deltaSeconds, timePs
  context~stampVoltageSource(self, self~positive, self~negative, self~voltsAt(timePs))
  return .true

/* The radiating patch of Physics World looks for a moment from the first one on.  These moments are evenly spaced. */
::class QuickPatch subclass RigidRadiatingPatch
::method observe
  expose kept
  if \var("KEPT") then kept = .array~new
  forward class (super) continue
  kept~append(self~observations~lastItem)
::method observationAt
  expose kept
  use strict arg t
  if kept~items < 2 then return kept[1]
  if t < kept[1]~time | t > kept[kept~items]~time then return .nil
  i = min(kept~items - 1, trunc((t - kept[1]~time) / (kept[2]~time - kept[1]~time)) + 1)
  a = kept[i]; b = kept[i + 1]; f = (t - a~time) / (b~time - a~time)
  return .RadiatingPatchObservation~new(t, a~position + (b~position - a~position) * f, a~normal, a~normalVelocity + (b~normalVelocity - a~normalVelocity) * f, a~normalAcceleration + (b~normalAcceleration - a~normalAcceleration) * f, self~area)

::requires "RexxTronicsElectromechanics.cls"
::requires "RexxTronicsAcoustics.cls"
::requires "DrivenAcoustics.cls"
::requires "rxmath" LIBRARY
