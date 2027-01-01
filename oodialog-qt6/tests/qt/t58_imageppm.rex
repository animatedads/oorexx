/* t58: the renderer's imagePPM (v0.38.0; asked for by the ooPaint chat, REQ-00016923).  A picture's bytes come back
   as a binary PPM: on white, turned as its EXIF orientation says, made smaller (never larger) to fit a size.
   A program reaches the call as winsystm.cls reaches the clipboard: .js~page["__ood"], after typeof says "function".
   This file is licensed under the Common Public License v1.0 (file LICENSE).
   Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.
   Architecture: Tom Dyer.  Coding: Claude (Fable 5.2), 2026-12-29. */
d = .PpmDlg~new
ret = d~execute("SHOWTOP")
say "t58 ended" ret
return 0
::requires "ooDialog.cls"
::class PpmDlg subclass UserDialog
::method init
  forward class (super) continue
  self~create(10, 10, 150, 40, "imagePPM")
::method defineDialog
  self~createPushButton(IDOK, 50, 20, 50, 14, "DEFAULT", "OK")
::method initDialog
  r = .js~page["__ood"]
  say "typeof" r~typeof("imagePPM")
  here = filespec("location", .context~package~name)
  -- a transparent PNG comes on white; its red block stays
  p = r~imagePPM(self~bytes(here"clear.png"))
  say "clear.png" self~head(p) "at 0,0" self~pixel(p, 0, 0) "at 30,20" self~pixel(p, 30, 20)
  -- a JPEG stored on its side is turned: 40 x 60, blue above, white below
  p = r~imagePPM(self~bytes(here"side.jpg"))
  say "side.jpg" self~head(p) "at 20,10" self~near(p, 20, 10) "at 20,50" self~near(p, 20, 50)
  -- a size to fit: smaller, in proportion; a larger size leaves the picture as it is
  p = r~imagePPM(self~bytes(here"wide.png"), 100, 100)
  say "wide.png in 100 x 100" self~head(p) "at 50,25" self~pixel(p, 50, 25)
  p = r~imagePPM(self~bytes(here"wide.png"), 1000, 1000)
  say "wide.png in 1000 x 1000" self~head(p)
  p = r~imagePPM(self~bytes(here"wide.png"), 0, 50)
  say "wide.png in any x 50" self~head(p)
  -- a phone's photo, 4000 x 3000 stored on its side: upright and fitted in ooPaint's 1200 x 800 (v0.40.0; the ooPaint chat asked)
  p = r~imagePPM(self~bytes(here"phone.jpg"), 1200, 800)
  say "phone.jpg in 1200 x 800" self~head(p) "at 300,100" self~near(p, 300, 100) "at 300,700" self~near(p, 300, 700)
  -- not a picture: a line that does not start with P6
  p = r~imagePPM(self~bytes(here"notes.txt"))
  say "notes.txt" p~left(34)
::method bytes
  use arg file
  s = .stream~new(file); s~open("read"); b = s~charIn(1, s~chars); s~close
  return b
::method head                               -- "P6 w h 255" and whether the length is the header's
  use arg p
  parse var p magic w h max "0a"x data
  return magic w h max (data~length == w * h * 3)
::method pixel
  use arg p, x, y
  parse var p . w . . "0a"x data
  return data~substr((y * w + x) * 3 + 1, 3)~c2x
::method near                               -- a JPEG's colours are not exact: blue, white or other
  use arg p, x, y
  parse value self~pixel(p, x, y) with r +2 g +2 b +2
  r = r~x2d; g = g~x2d; b = b~x2d
  if r < 40, g < 40, b > 215 then return "blue"
  if r > 215, g > 215, b > 215 then return "white"
  return "other" r g b
