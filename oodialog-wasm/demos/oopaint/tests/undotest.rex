/* undotest.rex: undoing a stroke made live puts its cells back (the grid's
   journal) without working its layer again, and leaves every grid as a
   picture that never had the stroke: colour, wetness, thickness, the wet
   cells and the layer's drying clock.  An oil stroke and an eraser stroke on
   the paint layer, undone in turn; then the same undo by the old way (the
   layer worked again from its record), timed beside it.  Then Dry all layers
   and its undo, and Clear and its undo.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/undotest.rex */
numeric digits 20
first = .PaintDocument~new(1200, 800)                    -- one demo picture, saved: every document below is loaded from it,
first~addLayer("Ground")                                 -- so their strokes' times (the document clock) are the same
first~addLayer("Paint")
.PaintDemo~paint(first)
first~saveAs("undotest.oop")
doc = picture()
ref = picture()
k = 2                                                    -- the paint layer
blue = .PaintColour~new(30, 46, 160)
call live doc, k, "Round", 24, "Oil", blue, 4711, "360 320 450 335 560 330 720 340"
call live doc, k, "Round", 30, "Eraser", blue, 4712, "400 300 480 350 560 380"
fails = 0
do n = 1 to 2
  step = doc~undo
  pair = step[1]
  call time "R"
  ok = doc~undoInPlace(pair[1], pair[2])
  drawn = doc~repaintRegion(.NullRenderer~new, pair[2]~bbox, .set~new, k)
  say "undo" n "("pair[2]~mediumName"): in place" ok", drawn" drawn "commands in" time("E")~format(, 2) "s"
  if \ok then fails = fails + 1
end
fails = fails + compare(doc, ref)
-- the old way, for the time: the same stroke undone by working the layer again
old = picture()
call live old, k, "Round", 24, "Oil", blue, 4711, "360 320 450 335 560 330 720 340"
step = old~undo
call time "R"
drawn = old~repaintRegion(.NullRenderer~new, step[1][2]~bbox, .set~of(k))
say "undo by working the layer again:" drawn "commands in" time("E")~format(, 2) "s"
fails = fails + compare(old, ref)
-- Dry all layers, then undo: the water, its cells and the drying clocks come back in place
wet = picture()
dryWet = wet~layer(k)~grid~wetCount
wet~dryAll
say "paint layer wet cells: before Dry" dryWet", after" wet~layer(k)~grid~wetCount
if dryWet == 0 | wet~layer(k)~grid~wetCount \== 0 then fails = fails + 1
step = wet~undo
do pair over step
  if \wet~undoInPlace(pair[1], pair[2]) then fails = fails + 1
end
say "paint layer wet cells after undo:" wet~layer(k)~grid~wetCount
fails = fails + compare(wet, picture())
-- Clear the paint layer as the dialog does, then undo in place
cleared = picture()
L = cleared~layer(k)
cmd = .ClearCommand~new
snap = L~grid~snapshot
prior = L~lastTime
box = cleared~layerBox(k)
cleared~record(.array~of(.array~of(L, cmd)))
cleared~keepUndo(cmd, .array~of(snap, prior, L~commands~items))
cleared~repaintRegion(.NullRenderer~new, box, .set~of(k))
say "paint layer wet cells after Clear:" L~grid~wetCount
if L~grid~wetCount \== 0 then fails = fails + 1
step = cleared~undo
call time "R"
if \cleared~undoInPlace(step[1][1], step[1][2]) then fails = fails + 1
say "undo of Clear in place:" time("E")~format(, 2) "s"
fails = fails + compare(cleared, picture())
call SysFileDelete "undotest.oop"
if fails == 0 then say "undotest passed"
else say "undotest failed:" fails
return fails

picture: procedure                                       -- the demo picture, loaded and worked
  d = .PaintDocument~load("undotest.oop")
  d~replay(.NullRenderer~new)
  return d

live: procedure                                          -- a stroke as CanvasView makes one, journal and all
  use arg d, k, brush, size, medium, colour, seed, path
  L = d~layer(k)
  t0 = L~lastTime + 5000                                 -- five seconds after the layer's last stroke: the same in every document
  cmd = .StrokeCommand~new(brush, size, medium, "KM", colour, seed, .false, t0)
  ctx = .PaintContext~new(d, k, .NullRenderer~new)
  prior = L~lastTime
  L~grid~startJournal
  cmd~begin(ctx)
  dt = 0
  do while path \== ""
    parse var path x y path
    cmd~addLive(ctx, x, y, dt)
    dt = dt + 40
  end
  cmd~finish(ctx)
  journal = L~grid~stopJournal
  d~record(.array~of(.array~of(L, cmd)))
  d~keepUndo(cmd, .array~of(journal, prior, L~commands~items))
  return

compare: procedure                                       -- 0 when every layer of a is as in b
  use arg a, b
  do k = 1 to a~layers~items
    g1 = a~layer(k)~grid
    g2 = b~layer(k)~grid
    if g1~wetCount \== g2~wetCount then do
      say "layer" k": wet cells" g1~wetCount "vs" g2~wetCount
      return 1
    end
    if a~layer(k)~lastTime \== b~layer(k)~lastTime then do
      say "layer" k": drying clock" a~layer(k)~lastTime "vs" b~layer(k)~lastTime
      return 1
    end
    do i = 1 to g1~cols * g1~rows
      parse value g1~centreOf(i) with x y
      c1 = g1~colourOf(i)
      c2 = g2~colourOf(i)
      if c1 == .nil then c1 = "-"
      else c1 = c1~makeString
      if c2 == .nil then c2 = "-"
      else c2 = c2~makeString
      v1 = c1 g1~wetAt(x, y) g1~thickAt(x, y)
      v2 = c2 g2~wetAt(x, y) g2~thickAt(x, y)
      if v1 \== v2 then do
        say "layer" k "cell" i":" v1 "vs" v2
        return 1
      end
    end
  end
  say "every grid as in a picture without the strokes: colour, wetness, thickness, wet cells, drying clock"
  return 0
::requires "ooPaint.cls"
