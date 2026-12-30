/* regiontest.rex: a region repaint after undo must leave the picture as a full replay would.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/regiontest.rex */
doc = .PaintDocument~new(600, 400)
doc~addLayer("Ground")
doc~addLayer("Paint")
.PaintDemo~paint(doc)
full = .SvgRenderer~new
doc~replay(full)
step = doc~undo
region = step[1][2]~bbox
say "undone" step[1][2]~kind "box" region
r = .SvgRenderer~new
call time "R"
dirtyK = doc~indexOf(step[1][1])
n = doc~repaintRegion(r, region, .set~of(dirtyK))
say "region repaint:" n "commands," r~marks~items "marks in" time("E")~format(,2) "s (full:" full~marks~items "marks)"
ref = .SvgRenderer~new
doc~replay(ref)
say "full replay after undo:" ref~marks~items "marks"
-- every grid cell the same after a region repaint as after a full replay
doc2 = .PaintDocument~new(600, 400)
doc2~addLayer("Ground")
doc2~addLayer("Paint")
.PaintDemo~paint(doc2)
doc2~replay(.NullRenderer~new)
doc2~undo
doc2~repaintRegion(.NullRenderer~new, region, .set~of(dirtyK))
same = .true
do k = 1 to doc~layers~items
  g1 = doc~layer(k)~grid
  g2 = doc2~layer(k)~grid
  do i = 1 to g1~cols * g1~rows
    a = g1~colourOf(i); b = g2~colourOf(i)
    if a == .nil then a = "-"; else a = a~makeString
    if b == .nil then b = "-"; else b = b~makeString
    if a \== b then do; same = .false; say "grid" k "cell" i a "vs" b; leave; end
  end
end
say "grids after region repaint equal a full replay:" same
::requires "ooPaint.cls"
