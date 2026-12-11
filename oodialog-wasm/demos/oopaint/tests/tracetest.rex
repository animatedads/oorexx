/* tracetest.rex: a picture of a line drawing becomes a sketch layer of pencil strokes.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/tracetest.rex ../../tests/t46_oopaint_sketch.files/sketch.bmp
   (it writes trace.svg and trace.oop there). */
parse arg file
img = .PaintImage~read(file)
if \img~isA(.PaintImage) then do
  say "cannot use" file":" img
  return 1
end
doc = .PaintDocument~new(1200, 800)
doc~addLayer("Ground")
doc~addLayer("Paint")
tr = .SketchTracer~new
tr~log = .Logger~new
call time "R"
pairs = tr~trace(img, doc, filespec("NAME", file), doc~clock)
say "traced in" time("E")~format(, 2) "s:" tr~lines "lines," tr~hatches "hatches," pairs~items "strokes"
svg = .SvgRenderer~new
call time "R"
doc~replay(svg)
say "replay:" svg~marks~items "marks in" time("E")~format(, 2) "s"
svg~saveAs("trace.svg")
doc~saveAs("trace.oop")
say "record:" .stream~new("trace.oop")~query("SIZE") "bytes"
::requires "ooPaint.cls"
::class Logger
::method say
  use arg text
  say time("L")~left(12) text
