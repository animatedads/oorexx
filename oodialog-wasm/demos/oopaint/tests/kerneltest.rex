/* kerneltest.rex: every raster kernel provider that loads here gives the same bytes as ooRexx's.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/kerneltest.rex ../../tests/t46_oopaint_sketch.files/sketch.bmp */
parse arg file
img = .PaintImage~read(file)
if \img~isA(.PaintImage) then do
  say "cannot use" file":" img
  return 1
end
ref = .RexxKernels~new
say "best here:" .PaintKernels~best~name
numeric digits 20
fails = 0
do entry over .PaintRegistry~kernelProviders
  k = entry[2]~tryNew
  if k == .nil then do
    say entry[1]~left(11) "does not load here"
    iterate
  end
  t = time("F")
  g1 = k~sample(img, 0, 0, img~width, img~height, 200, 133)
  g2 = ref~sample(img, 0, 0, img~width, img~height, 200, 133)
  h1 = k~histogram(g1)~makeString("L", " ")
  h2 = ref~histogram(g2)~makeString("L", " ")
  c1 = k~cropBox(g1, 200, 133, 128, 85)
  c2 = ref~cropBox(g2, 200, 133, 128, 85)
  parse var c2 x1 y1 x2 y2
  i1 = k~inkMask(g1, 200, x1, y1, x2, y2, 128)
  i2 = ref~inkMask(g2, 200, x1, y1, x2, y2, 128)
  w = x2 - x1 + 3
  h = y2 - y1 + 3
  s1 = k~solid(i2, w, h)
  s2 = ref~solid(i2, w, h)
  t1 = k~thin(i2, w, h)
  t2 = ref~thin(i2, w, h)
  d1 = k~sample(img, 0, 0, img~width, img~height, 200, 133, 2)
  d2 = ref~sample(img, 0, 0, img~width, img~height, 200, 133, 2)
  p1 = k~paper(d2, 200, 133, 16, 90, 100)
  p2 = ref~paper(d2, 200, 133, 16, 90, 100)
  lv = p2~translate("01"x, "00"x)                       -- every block with a level, as flatten wants
  f1 = k~flatten(d2, 200, 133, 16, lv)
  f2 = ref~flatten(d2, 200, 133, 16, lv)
  r1 = k~grow(i2, w, h)
  r2 = ref~grow(i2, w, h)
  same = (g1 == g2) (h1 == h2) (c1 == c2) (i1 == i2) (s1 == s2) (t1 == t2) (k~passes == ref~passes) (d1 == d2) (p1 == p2) (f1 == f2) (r1 == r2)
  if same~pos("0") > 0 then fails = fails + 1
  say entry[1]~left(11) "sample histogram crop ink solid thin passes dark-sample paper flatten grow:" same "-" ((time("F") - t) / 1e6)~format(, 2) "s with ooRexx's"
end
if fails == 0 then say "all providers agree"
return fails
::requires "ooPaint.cls"
