/* sounddemo.rex (in the kit, demos/; in the repository tests/qt/t65_sounddemo.rex): to hear whether sound works on this PC.  Each button plays; the line above them says what should be heard.
   The sounds are made here, so nothing else is needed.
   Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6), 1 January 2027. */
.SoundDemo~new~execute("SHOWTOP")
return 0
::requires "ooDialog.cls"
::class SoundDemo subclass UserDialog
::method init
  expose js here
  forward class (super) continue
  js = .js~page["__ood"]
  here = js~typeof("soundPlay") == "function"
  self~create(20, 20, 220, 104, "Sound", "CENTER")
::method defineDialog
  self~createStaticText(100, 8, 8, 204, 20, , "")
  names = .array~of("Left", "Middle", "Right", "Quiet", "Chord", "Loop", "Stop", "Play()")
  do i = 1 to names~items
    self~createPushButton(200 + i, 8 + (i - 1) // 4 * 52, 34 + (i - 1) % 4 * 20, 48, 15, , names[i], "on"names[i]~changeStr("()", "File"))
  end
  self~createPushButton(IDCANCEL, 164, 82, 48, 15, "DEFAULT", "Close")
::method initDialog
  expose js here
  if \here then do
    self~tell("No sound device was found on this PC, so nothing will be heard.")
    return
  end
  do note over .array~of("C 523.25", "E 659.26", "G 783.99")
    parse var note name hertz
    call charout name".wav", bell(hertz, 1.2); call charout name".wav"
    ms = js~soundLoad(name, name".wav")
    if ms == 0 then self~tell("The sound" name "could not be read.")
  end
  self~tell("Press a button. It says here what should be heard.")
::method tell unguarded
  use arg words
  say words
  self~newStatic(100)~setText(words)
::method one private unguarded
  expose js
  use arg volume, pan, words
  if js~soundPlay("C", volume, pan, 0) then self~tell(words)
  else self~tell("It could not be played.")
::method onLeft unguarded;   self~one(.8, -1, "A bell on the left.")
::method onMiddle unguarded; self~one(.8, 0, "The same bell in the middle.")
::method onRight unguarded;  self~one(.8, 1, "The same bell on the right.")
::method onQuiet unguarded;  self~one(.1, 0, "The same bell, much quieter.")
::method onChord unguarded
  expose js
  ok = js~soundPlay("C", .5, -.7, 0) & js~soundPlay("E", .5, 0, 0) & js~soundPlay("G", .5, .7, 0)
  if ok then self~tell("Three bells at once, from left to right.")
  else self~tell("They could not be played.")
::method onLoop unguarded
  expose js
  if js~soundPlay("G", .4, 0, 1) then self~tell("A bell again and again, until Stop.")
  else self~tell("It could not be played.")
::method onStop unguarded
  expose js
  js~soundStop("")
  self~tell("Silence.")
::method onPlayFile unguarded
  if Play("E.wav", "YES") == 0 then self~tell("A higher bell, by ooDialog's own Play().")
  else self~tell("Play() could not play it.")

::routine bell                            -- a WAV of a struck bell: 16 bits, one channel, 22050 a second
  use arg hertz, seconds
  rate = 22050; n = trunc(rate * seconds); data = .mutableBuffer~new("", n * 2)
  turn = 360 * hertz / rate
  do i = 0 to n - 1
    fade = RxCalcExp(-4 * i / rate) * min(1, i / 100) * min(1, (n - i) / 1000)
    v = fade * (RxCalcSin(turn * i // 360, , "D") * .6 + RxCalcSin(turn * 2.76 * i // 360, , "D") * .25)
    data~append(.Le~d(trunc(v * 32000), 2))
  end
  return "RIFF" || .Le~d(36 + n * 2, 4) || "WAVEfmt " || .Le~d(16, 4) || .Le~d(1, 2) || .Le~d(1, 2) || .Le~d(rate, 4) || .Le~d(rate * 2, 4) || .Le~d(2, 2) || .Le~d(16, 2) || "data" || .Le~d(n * 2, 4) || data~string
::class Le
::method d class
  use arg n, size
  return n~d2c(size)~reverse
::requires "rxmath" LIBRARY
