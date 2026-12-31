/* phototest.rex: a photo of a pencil sketch on paper is taken as a photo and
   flattened, and the shadow down its side is not traced; the same drawing clean is not; every kernel provider traces the
   photo to the same record.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/phototest.rex */
dir = "../../tests/t54_oopaint_sketch.files/"
fails = 0
clean = trace(.PaintKernels~best, dir"sketch.bmp")
say "clean drawing: photo" clean[1]", lines" clean[2]", hatches" clean[3]
if clean[1] then fails = fails + 1
records = .array~new
do entry over .PaintRegistry~kernelProviders
  k = entry[2]~tryNew
  if k == .nil then iterate
  r = trace(k, dir"sketch_photo.bmp")
  say "photo," k~name~left(10) "photo" r[1]", lines" r[2]", hatches" r[3]
  if \r[1] then fails = fails + 1
  if r[2] * 2 < clean[2] then fails = fails + 1           -- at least half the clean drawing's lines
  records~append(r[4])
  say "  strokes wholly in the left edge strip:" r[5]
  if r[5] \== 0 then fails = fails + 1
end
same = 1
do i = 2 to records~items
  if records[i] \== records[1] then same = 0
end
say "providers give the same record:" same
if \same then fails = fails + 1
if fails == 0 then say "phototest passed"
else say "phototest failed:" fails
return fails

trace: procedure
  use arg k, file
  img = .PaintImage~read(file)
  doc = .PaintDocument~new(1200, 800)
  doc~addLayer("Ground")
  t = .SketchTracer~new
  t~kernels = k
  t~trace(img, doc, "sketch", 0)
  doc~saveAs("phototest.oop")
  s = .stream~new("phototest.oop")
  text = s~charin(1, s~chars)
  s~close
  call SysFileDelete "phototest.oop"
  parse value t~area with ax ay aw ah                    -- the shadow down the photo's left side must not be traced
  edge = ax + aw * 6 / 100
  inEdge = 0
  doc~replay(.NullRenderer~new)                          -- a stroke knows its box only once it has run
  L = doc~layer(doc~layers~items)
  do cmd over L~commands
    if cmd~bbox == .nil then iterate
    parse value cmd~bbox with x1 y1 x2 y2
    if x2 <= edge then inEdge = inEdge + 1
  end
  return .array~of(t~photo, t~lines, t~hatches, text, inEdge)
::requires "ooPaint.cls"
