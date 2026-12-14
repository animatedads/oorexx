/* t47: one paint appears in one step (v0.39.0).  The paint erases red, asks
   for a text's size (a call to the page, which sends what is queued), works
   for 150 ms, then paints green: the page must never show the red.  The slow
   paint works for 700 ms in the middle: past the page's 250 ms the red is
   shown, so a long paint is seen to progress.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .OnePaint~new
d~execute("SHOWTOP")
say "t47 ended"
::requires "ooDialog.cls"
::class OnePaint subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 220, 120, "One paint, one step")
::method defineDialog
  self~createPushButton(100, 10, 10, 120, 80, "OWNER", "")
  self~createPushButton(101, 140, 10, 70, 14, , "Paint", "onPaint")
  self~createPushButton(102, 140, 30, 70, 14, , "Slow", "onSlow")
  self~createStaticText(103, 10, 96, 200, 10, "", "ready")
  self~createPushButton(1, 170, 100, 40, 14, "DEFAULT", "Close")
::method initDialog
  self~connectDraw(100, "onDraw")
::method onDraw unguarded
  return .true
::method onPaint unguarded
  self~paint(150, "painted")
::method onSlow unguarded
  self~paint(700, "slow painted")
::method paint unguarded
  use strict arg ms, word
  numeric digits 20                             -- (time("F") has 18 digits)
  b = self~newPushButton(100)
  dc = b~getDC
  red = b~createBrush(255)                          -- red (a COLORREF: r + g*256 + b*65536)
  green = b~createBrush(128 * 256)                    -- green
  old = b~objectToDC(dc, red)
  b~rectangle(dc, 0, 0, 400, 300, "FILL")
  size = b~getTextExtent(dc, "Mg")              -- (answers: the queue goes to the page here)
  t = time("F")
  do until time("F") - t > ms * 1000
  end
  b~objectToDC(dc, green)
  b~rectangle(dc, 0, 0, 400, 300, "FILL")
  b~objectToDC(dc, old)
  b~freeDC(dc)
  self~newStatic(103)~setText(word)
