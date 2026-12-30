/* st28_cics.rex -- (v0.89) transactions on a tab of the studio: the example put into the project,
   its script played on AlchemyOS4, then the terminal worked from the input line.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/st28_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Main"); p~addForm(d)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
say "st28 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::attribute seen
::method onPluginViews unguarded               -- Tools, Plugin views... opens the view below
  self~seen = .array~new
  h = self~pluginHost; h~enable("cics")
  self~openPluginView(h~plugin("cics"), "cics")
::method pluginAct unguarded private
  use strict arg i
  r = self~pluginAct:super(i)
  v = self~shownPluginView
  self~seen~append("button" i", row" self~pluginRow":" v~rows[1]~toString("L", " | "))
  return r
