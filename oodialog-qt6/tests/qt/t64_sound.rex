/* t64_sound.rex -- v0.46.0: sound.  The renderer mixes into a file here (OODQT_SOUND), and the test reads what would be heard:
   the sides, the loudness, two at once, a loop, an end.  The program asks as Play() and a game do, by typeof.
   Architecture: Tom Dyer.  Coding: Claude (Opus 5.6).  1 Jan 2027.
   Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
call value "OODQT_SOUND", "heard.wav", "ENVIRONMENT"
js = .js~page["__ood"]
say "offered:" js~typeof("soundPlay") js~typeof("soundLoad") js~typeof("soundNone")
call wav "tone.wav", 300, "1"
call wav "two.wav", 300, "2"
call charout "broken.wav", "RIFFxxxxWAVEnothing"; call stream "broken.wav", "C", "CLOSE"
say "a file:       " js~soundLoad("tone", "tone.wav")
say "a data URL:   " js~soundLoad("url", "data:audio/wav;base64,"charin("tone.wav", 1, chars("tone.wav"))~encodeBase64)
say "two channels: " js~soundLoad("two", "two.wav")
say "broken, none: " js~soundLoad("bad", "broken.wav") js~soundLoad("bad", "none.wav") js~soundPlay("bad", 1, 0, 0)
say "left:         " heard("tone", 1, -1)
say "right, low:   " heard("tone", .25, 1)
say "middle:       " heard("url", 1, 0)
say "two channels: " heard("two", 1, 0)
say "no numbers:   " heard("tone", "", "")
say "loop:         " js~soundPlay("tone", .5, -1, 1) js~soundPlay("tone", .5, -1, 1) js~soundPlay("two", 0, 0, 1)
call SysSleep .7
say "  still:      " js~soundCount("tone") js~soundCount("two") js~soundCount("url")
say "  one name:   " js~soundStop("tone") js~soundCount("tone") js~soundCount("two")
say "  all:        " js~soundStop("") js~soundCount("two")
n = 0
do 70; n = n + js~soundPlay("tone", 0, 0, 1); end
say "at once:      " n
js~soundStop("")
say "done"

/* plays it to its end and answers the loudest of each side, in hundredths, and how long it was heard in tenths of a second */
::routine heard
  use arg name, volume, pan
  js = .js~page["__ood"]
  from = size()
  if js~soundPlay(name, volume, pan, 0) \== 1 then return "not played"
  do while js~soundCount(name) > 0; call SysSleep .02; end
  call SysSleep .1
  s = .stream~new("heard.wav"); s~open("read")
  bytes = s~charin(from + 1, s~chars - from); s~close
  left = 0; right = 0; n = 0
  do i = 1 to bytes~length - 3 by 4
    l = bytes~subStr(i, 2)~reverse~c2d(2)~abs; r = bytes~subStr(i + 2, 2)~reverse~c2d(2)~abs
    left = max(left, l); right = max(right, r)
    if l + r > 0 then n = n + 1
  end
  return format(left / 327.67, , 0) format(right / 327.67, , 0) "for" format(n / 4800, , 0)
::routine size                        -- the renderer's file so far, on a whole frame
  call SysSleep .1
  s = .stream~new("heard.wav"); if s~open("read") \== "READY:" then return 44
  n = s~chars; s~close
  return 44 + (n - 44) % 4 * 4

::routine wav                         -- a square wave of half height, 16 bits, 8000 a second; of two channels the left is silent
  use arg file, ms, channels
  n = ms * 8; data = .mutableBuffer~new
  do i = 0 to n - 1
    if channels == 2 then data~append("0000"x)
    data~append(.Le~d(16384 - 32768 * ((i * 880 % 8000) // 2), 2))
  end
  call charout file, "RIFF" || .Le~d(36 + data~length, 4) || "WAVEfmt " || .Le~d(16, 4) || .Le~d(1, 2) || .Le~d(channels, 2) || .Le~d(8000, 4) || .Le~d(16000 * channels, 4) || .Le~d(2 * channels, 2) || .Le~d(16, 2) || "data" || .Le~d(data~length, 4) || data~string
  call stream file, "C", "CLOSE"
::class Le
::method d class
  use arg n, size
  return n~d2c(size)~reverse

::requires "ooDialog.cls"
