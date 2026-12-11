/* modeltest.rex: ooPaint's model without ooDialog: mixing, replay, save and load.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).
   Run from demos/oopaint: rexx tests/modeltest.rex (it writes modeltest.svg and modeltest.oop there). */
km = .PaintRegistry~mixer("KM")
rgb = .PaintRegistry~mixer("RGB")
yellow = .PaintColour~new(250, 204, 20)
blue = .PaintColour~new(30, 46, 160)
say "KM  yellow+blue:" km~mix(yellow, blue, 0.5)~makeString
say "RGB yellow+blue:" rgb~mix(yellow, blue, 0.5)~makeString
say "KM  white+blue :" km~mix(.PaintColour~new(250,249,242), blue, 0.5)~makeString
doc = .PaintDocument~new(600, 400)
doc~addLayer("Ground")
doc~addLayer("Paint")
call time "R"
.PaintDemo~paint(doc)
say "demo commands:" doc~commandCount "built in" time("E")~format(,2)
call time "R"
svg = .SvgRenderer~new
doc~replay(svg)
say "replay to SVG:" svg~marks~items "marks in" time("E")~format(,2) "s"
svg~saveAs("modeltest.svg")
doc~saveAs("modeltest.oop")
doc2 = .PaintDocument~load("modeltest.oop")
svg2 = .SvgRenderer~new
doc2~replay(svg2)
same = svg~marks~items == svg2~marks~items
if same then do i = 1 to svg~marks~items
  if svg~marks[i] \== svg2~marks[i] then do
    say "differs at" i
    say svg~marks[i]
    say svg2~marks[i]
    same = .false
    leave
  end
end
say "loaded replay identical:" same
svg3 = .SvgRenderer~new
doc~replay(svg3)
say "second replay identical:" (svg3~marks~makeString == svg~marks~makeString)
say "undo:" (doc~undo \== .nil) "commands now" doc~commandCount
say "wet cells layer 2:" doc~layer(2)~grid~wetCount
doc~dryAll
say "after Dry:" doc~layer(2)~grid~wetCount
say "pixel KM at mixing band:" doc~compositeAt(0.25*600, 0.37*400)~makeString
say "pixel RGB at mixing band:" doc~compositeAt(0.75*600, 0.37*400)~makeString
::requires "ooPaint.cls"
