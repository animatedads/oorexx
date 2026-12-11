/* t44: drawing calls are batched (v0.37.0).  The dialog draws 3,000 filled
   rectangles and 1,000 lines on a static control between one getDC and its
   freeDC, and says how long that took.  Before freeDC it reads a pixel of the
   last rectangle (getPixel answers, so it goes to the page at once): it must
   see the queued drawing before it.  The steps check the pixels and that the frame was whole.

   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
d = .BatchDlg~new
d~execute("SHOWTOP")
say "t44 ended"
::requires "ooDialog.cls"
::class BatchDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 240, 140, "Batched drawing")
::method defineDialog
  self~createStaticText(100, 5, 5, 230, 100, "", "")
  self~createStaticText(101, 5, 110, 160, 12, "", "waiting")
  self~createPushButton(1, 180, 120, 50, 14, "DEFAULT", "Close")
::method initDialog
  self~start("DRAW")
::method draw unguarded
  numeric digits 20
  call SysSleep 0.3
  ctl = self~newStatic(100)
  red = ctl~createBrush(13)
  blue = ctl~createBrush(16)
  t0 = time("F")
  dc = ctl~getDC
  do i = 1 to 3000
    if i // 2 then b = red; else b = blue
    x = (i // 60) * 6
    y = ((i % 60) // 25) * 6
    ctl~fillRect(dc, .Rect~new(x, y, x + 6, y + 6), b)
  end
  pen = ctl~createPen(1, "SOLID", 0)
  old = ctl~objectToDC(dc, pen)
  do i = 1 to 1000
    ctl~drawLine(dc, 0, 155, 300, 155)
  end
  last = ctl~getPixel(dc, 3 + (3000 // 60) * 6, 3 + ((3000 % 60) // 25) * 6)
  ctl~freeDC(dc)
  ms = ((time("F") - t0) / 1000)~format(, 0)
  self~newStatic(101)~setText("drew 4000 in" ms "ms; last pixel" last)
  say "t44 drew 4000 calls in" ms "ms"
