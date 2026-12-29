/* st26_cage.rex -- (v0.86) Steel Cage on a tab of the studio: a network made
   and opened, the chart in the form's place, Enter in the input line types at
   the chosen machine, a cable cut and all wound back.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/st26_net"; call SysMkDir dir
p = .OodProject~new("Net"); d = .OodDesign~new("Main"); p~addForm(d)
why = p~save(dir"/net.oodproj"); if why \== "" then say "not saved:" why
studio = .TestStudio~new(dir"/net.oodproj")
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
say "st26 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::attribute seen
::method onPluginViews unguarded               -- Tools, Plugin views... opens the view below
  self~seen = .array~new
  h = self~pluginHost; h~enable("cage")
  self~openPluginView(h~plugin("cage"), "cage")
::method pluginAct unguarded private       -- a button, or Enter, as ever; then what the person sees
  use strict arg i
  r = self~pluginAct:super(i)
  v = self~shownPluginView
  what = v~label": button" i", rows" self~newListView(self~IDPLV)~items", row" self~pluginRow
  if v~cage \== .nil then if v~played~items > 0 then do; e = v~played[v~played~items]; what = what", last:" e[1]">" e[2]; end
  g = v~graph(self~pluginRow); if g \== .nil then what = what", chart" g~nodes~items "nodes"
  self~seen~append(what)
  return r
