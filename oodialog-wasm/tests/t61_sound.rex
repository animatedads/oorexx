/* t61_sound.rex -- Play() plays, waits, loops and stops, and answers 0 for success and 1 for failure as Windows does.
   Up to v0.43.3 it answered 0 and played nothing.  Found by lane game-mobile (REQ-00018531).
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
say "before a click, missing file:" Play("nothere.wav", "yes")
dlg = .Sounds~new
dlg~execute("SHOWTOP")
say "done"

::requires "ooDialog.cls"

::class Sounds subclass UserDialog
::method init
  forward class (super) continue
  self~create(30, 30, 200, 60, "t61 sound")
::method defineDialog
  self~createStaticText(101, 10, 10, 180, 10, , "waiting")
  self~createPushButton(201, 10, 35, 50, 14, , "Sounds", onSounds)
  self~createPushButton(202, 70, 35, 50, 14, , "Stop", onStop)
  self~createPushButton(IDOK, 130, 35, 50, 14, "DEFAULT", "Close")
::method onSounds unguarded
  call wav "short.wav", 400
  call charout "broken.wav", "RIFFxxxxWAVEnothing"
  call stream "broken.wav", "C", "CLOSE"
  say "missing file:" Play("nothere.wav", "yes")
  say "not a sound: " Play("broken.wav", "yes")
  t = time("E")
  say "waits:       " Play("short.wav")
  took = time("E") - t
  say "  for its length:" (took >= 0.35 & took < 3)
  call time "R"
  say "does not wait:" Play("SHORT.WAV", "Yes")
  say "  at once:   " (time("E") < 0.3)
  say "no name ends it:" Play()
  say "loop:        " Play("short.wav", "loop")
  self~newStatic(101)~setText("looping")
::method onStop unguarded
  say "stopSoundFile:" stopSoundFile()
  say "old names:   " playSoundFile("short.wav", "yes") playSoundFileInLoop("short.wav") stopSoundFile()
  self~newStatic(101)~setText("stopped")

::routine wav                         -- a tone of 440 Hz: 8 bits, one channel, 8000 a second
  use arg file, ms
  n = ms * 8
  data = .mutableBuffer~new
  do i = 0 to n - 1
    if (i * 880 % 8000) // 2 == 0 then data~append("90"x)
    else data~append("70"x)
  end
  le = .Le~new
  call charout file, "RIFF" || le~d(36 + n, 4) || "WAVEfmt " || le~d(16, 4) || le~d(1, 2) || le~d(1, 2) || le~d(8000, 4) || le~d(8000, 4) || le~d(1, 2) || le~d(8, 2) || "data" || le~d(n, 4) || data~string
  call stream file, "C", "CLOSE"
::class Le
::method d
  use arg n, size
  return n~d2c(size)~reverse
