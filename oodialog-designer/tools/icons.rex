/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer. All rights reserved.                          */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Tom Dyer nor the names of the contributors             */
/* may be used to endorse or promote products derived from this               */
/* software without specific prior written permission.                        */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/

/* icons.rex -- draws the native designer's tree pictures and writes them as
   16 x 16 icons (.ico, 32 bits a pixel with alpha), which Windows ooDialog,
   ooDialog/WASM and the Qt6 renderer all load (.Image~getImage, ImageList
   addIcon).  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).

   usage: rexx tools/icons.rex [folder]        (default src/icons)

   Each picture is a list of shapes drawn in order on a 16 x 16 grid, 4 x 4
   samples a pixel, so edges are smoothed: a rectangle, a polygon or a
   circle, filled, or stroked by its outline's distance.  The pictures are
   the designer's own (no one else's artwork):
     form          a window: a blue title bar over a white body
     control       a button
     event         a lightning bolt, amber: an event with code
     eventEmpty    the same bolt, grey: an event with none
     methods       three lines: the form's methods
     method        a blue diamond: a method
     newMethod     a green circle with a white plus
     library       a folder: a library's classes (the class explorer)
     class         a class box: a name band over a body                     */
parse arg folder
if folder == "" then folder = "src/icons"
call SysMkDir folder
pics = .directory~new
pics["form"]       = .array~of("rect 1 2 15 14 #505a64", "rect 2 3 14 13 #ffffff", "rect 2 3 14 6 #2f6fb5")
pics["control"]    = .array~of("rect 1.5 4.5 14.5 11.5 #6b7380", "rect 2.5 5.5 13.5 10.5 #e6e9ed", "rect 5 7.5 11 8.5 #6b7380")
bolt = "9.5 0.8 2.6 9.2 7.4 9.2 5.6 15.2 13.4 6.2 8.6 6.2 10.8 0.8"
pics["event"]      = .array~of("poly #f2a516" bolt, "line 0.9 #9a5c00" bolt)
pics["eventEmpty"] = .array~of("poly #e3e5e8" bolt, "line 0.9 #9aa0a6" bolt)
pics["methods"]    = .array~of("rect 2 3 14 5 #3b78c4", "rect 2 7 14 9 #3b78c4", "rect 2 11 10 13 #3b78c4")
pics["method"]     = .array~of("poly #3b78c4 8 1.5 14.5 8 8 14.5 1.5 8", "line 0.9 #22508a 8 1.5 14.5 8 8 14.5 1.5 8")
pics["library"]    = .array~of("poly #c98a1a 1 3.5 6 3.5 7.5 5 15 5 15 14 1 14", "poly #f2c04f 1.8 6.5 14.2 6.5 14.2 13.2 1.8 13.2")
pics["class"]      = .array~of("rect 1.5 1.5 14.5 14.5 #1f6f64", "rect 2.5 2.5 13.5 13.5 #ffffff", "rect 2.5 2.5 13.5 6 #2a9d8f", "rect 4.5 8.5 11.5 9.5 #7a8a88", "rect 4.5 11 9.5 12 #7a8a88")
pics["newMethod"]  = .array~of("circle 8 8 6.6 #2e9d4a", "rect 7 4 9 12 #ffffff", "rect 4 7 12 9 #ffffff")
do name over pics~allIndexes~sort
  px = .Picture~new(16)
  do shape over pics[name]
    px~draw(shape)
  end
  f = folder"/"name".ico"
  call writeIco f, px
  say "icons:" f
end
return 0

writeIco: procedure
  use arg f, px
  n = px~size
  pixels = ""
  do y = n - 1 to 0 by -1                   -- bottom up
    do x = 0 to n - 1
      parse value px~at(x, y) with r g b a
      pixels = pixels || d2c(b) || d2c(g) || d2c(r) || d2c(a)
    end
  end
  maskRow = (n + 31) % 32 * 4               -- 1 bit a pixel, rows of whole 32-bit words
  mask = ""
  do y = n - 1 to 0 by -1
    bits = ""
    do x = 0 to n - 1
      parse value px~at(x, y) with . . . a
      bits = bits || (a = 0)
    end
    bits = bits~left(maskRow * 8, "0")
    mask = mask || x2c(b2x(bits))
  end
  header = le(40, 4) || le(n, 4) || le(2 * n, 4) || le(1, 2) || le(32, 2) || le(0, 4) || -
           le(pixels~length + mask~length, 4) || le(0, 4) || le(0, 4) || le(0, 4) || le(0, 4)
  image = header || pixels || mask
  dir = le(0, 2) || le(1, 2) || le(1, 2)
  entry = d2c(n // 256) || d2c(n // 256) || d2c(0) || d2c(0) || le(1, 2) || le(32, 2) || le(image~length, 4) || le(22, 4)
  s = .stream~new(f)
  s~open("WRITE REPLACE")
  s~charOut(dir || entry || image)
  s~close
  return

le: procedure                               -- a number as little-endian bytes
  use arg v, bytes
  return reverse(d2c(v, bytes))

/* A square of pixels, each "r g b a", drawn on with smoothed shapes. */
::class Picture
::attribute size get
::method init
  expose size cells
  use strict arg size
  cells = .array~new
  do i = 1 to size * size
    cells[i] = "0 0 0 0"
  end
::method at
  expose size cells
  use strict arg x, y
  return cells[y * size + x + 1]
::method draw                               -- "rect x0 y0 x1 y1 #rrggbb", "poly #rrggbb x y ...", "line width #rrggbb x y ...", "circle cx cy r #rrggbb"
  expose size cells
  use strict arg spec
  parse var spec kind rest
  select
    when kind == "rect" then do
      parse var rest x0 y0 x1 y1 colour
      test = .RectTest~new(x0, y0, x1, y1)
    end
    when kind == "poly" then do
      parse var rest colour pts
      test = .PolyTest~new(pts)
    end
    when kind == "line" then do
      parse var rest w colour pts
      test = .LineTest~new(pts, w / 2)
    end
    when kind == "circle" then do
      parse var rest cx cy r colour
      test = .CircleTest~new(cx, cy, r)
    end
  end
  parse value colour~substr(2) with rh +2 gh +2 bh +2
  cr = x2d(rh); cg = x2d(gh); cb = x2d(bh)
  do y = 0 to size - 1
    do x = 0 to size - 1
      hit = 0
      do sy = 0 to 3
        do sx = 0 to 3
          if test~inside(x + (sx + 0.5) / 4, y + (sy + 0.5) / 4) then hit += 1
        end
      end
      if hit = 0 then iterate
      cover = hit / 16
      i = y * size + x + 1
      parse value cells[i] with r g b a
      a = a / 255
      outA = cover + a * (1 - cover)
      r = (cr * cover + r * a * (1 - cover)) / outA
      g = (cg * cover + g * a * (1 - cover)) / outA
      b = (cb * cover + b * a * (1 - cover)) / outA
      cells[i] = format(r, , 0) format(g, , 0) format(b, , 0) format(outA * 255, , 0)
    end
  end

::class RectTest
::method init
  expose x0 y0 x1 y1
  use strict arg x0, y0, x1, y1
::method inside
  expose x0 y0 x1 y1
  use strict arg x, y
  return x >= x0 & x <= x1 & y >= y0 & y <= y1

::class CircleTest
::method init
  expose cx cy r
  use strict arg cx, cy, r
::method inside
  expose cx cy r
  use strict arg x, y
  return (x - cx) ** 2 + (y - cy) ** 2 <= r * r

::class PolyTest                            -- inside by the even-odd rule
::attribute xs
::attribute ys
::method init
  use strict arg pts
  xs = .array~new; ys = .array~new
  do while pts \= ""
    parse var pts px py pts
    xs~append(px); ys~append(py)
  end
  self~xs = xs; self~ys = ys
::method inside
  use strict arg x, y
  xs = self~xs; ys = self~ys
  n = xs~items
  in = .false
  j = n
  do i = 1 to n
    if (ys[i] > y) \= (ys[j] > y) then
      if x < (xs[j] - xs[i]) * (y - ys[i]) / (ys[j] - ys[i]) + xs[i] then in = \in
    j = i
  end
  return in

::class LineTest subclass PolyTest           -- within half a width of the closed outline
::attribute hw
::method init
  use strict arg pts, hw
  self~init:super(pts)
  self~hw = hw
::method inside
  use strict arg x, y
  xs = self~xs; ys = self~ys
  n = xs~items
  j = n
  do i = 1 to n
    if segDist(x, y, xs[j], ys[j], xs[i], ys[i]) <= self~hw then return .true
    j = i
  end
  return .false

::routine segDist                            -- the distance from a point to a segment
  use strict arg px, py, ax, ay, bx, by
  dx = bx - ax; dy = by - ay
  len2 = dx * dx + dy * dy
  t = 0
  if len2 > 0 then t = max(0, min(1, ((px - ax) * dx + (py - ay) * dy) / len2))
  qx = ax + t * dx - px; qy = ay + t * dy - py
  return sqrt(qx * qx + qy * qy)

::routine sqrt
  use strict arg v
  if v <= 0 then return 0
  r = v
  do 30
    r = (r + v / r) / 2
  end
  return r
