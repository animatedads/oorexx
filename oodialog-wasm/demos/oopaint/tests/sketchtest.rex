/* sketchtest.rex: the sketch layer stays on top, is out of the paint, is seen through, and survives save and load.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/sketchtest.rex (it writes sketch.oop there). */
doc = .PaintDocument~new(1200, 800)
doc~addLayer("Ground")
doc~addLayer("Paint")
.PaintDemo~paint(doc)
names = ""
do L over doc~layers
  names = names L~name"("L~kind")"
end
say "layers:" names "active" doc~active
k = doc~firstSketch
say "a paint layer added now goes below the sketch:" doc~addLayer("Extra")~name "at" doc~active "sketch at" doc~firstSketch
doc~removeLayer(doc~active)
say "move a paint layer above the sketch refused:" (doc~moveLayer(2, 1) == 0)
svg = .SvgRenderer~new
doc~replay(svg)
last = svg~marks[svg~marks~items]
say "the last mark drawn is the sketch's:" (last~pos("<line") > 0)
x = 0.785 * 1200; y = 0.65 * 800
say "eyedropper at the sketched trunk sees the paint, not the sketch:" doc~compositeAt(x, y)~makeString "=" doc~compositeBelow(k, x, y)~makeString
r = .SvgRenderer~new
say "redraw from marks:" doc~redrawMarks(r) "identical:" (r~marks~makeString == svg~marks~makeString)
doc~saveAs("sketch.oop")
say "changed after save:" doc~changed
d2 = .PaintDocument~load("sketch.oop")
k2 = d2~firstSketch
say "loaded: sketch layer" k2 d2~layer(k2)~name d2~layer(k2)~opacity"% changed" d2~changed
r2 = .SvgRenderer~new
d2~replay(r2)
say "loaded replay identical:" (r2~marks~makeString == svg~marks~makeString)
::requires "ooPaint.cls"
