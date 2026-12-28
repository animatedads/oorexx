/* st25_here.rex -- (v0.85) a plugin view that shows a place in its row's
   document: with "HERE" the person stays in the view, the keyboard in the
   input line; without it the document's own tab opens, as before; and a
   detail as long as a terminal's screen gets more of the pane.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.6). */
.OodUi~use("en")
here = directory(); dir = here"/st25_shop"; call SysMkDir dir
p = .OodProject~new("Shop"); d = .OodDesign~new("Shopfront"); p~addForm(d)
p~addDoc("NOTES", "NOTES.txt", "one" || "0a"x || "two" || "0a"x || "three" || "0a"x)
why = p~save(dir"/shop.oodproj"); if why \== "" then say "not saved:" why
studio = .TestStudio~new(dir"/shop.oodproj")
studio~execute("SHOWTOP")
do l over studio~seen; say l; end
say "st25 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::attribute seen
::attribute view
::method onPluginViews unguarded               -- Tools, Plugin views... opens the view below
  self~seen = .array~new
  self~view = self~openPluginView(.TestPlugin~new(self), "here")
::method pluginAct unguarded private       -- a button as ever; then what the person has
  use strict arg i
  r = self~pluginAct:super(i)
  l = self~newListView(self~IDPLV)~getRealSize~height; de = self~newEdit(self~IDPLD)~getRealSize~height
  self~seen~append("button" i":" self~tab~kind || ", chosen [" || self~docEditor~selectedText || "], detail taller than the list:" (de > l))
  return r
::class TestPlugin
::method init
  expose studio
  use strict arg studio
::method openView
  use strict arg kind, context
  return .TestView~new(context)
::class TestView subclass OodPluginView
::attribute long
::method init
  use strict arg context
  self~init:super(context)
  self~label = "Places"; self~long = .false
::method columns
  return .array~of(.array~of("Name", 80))
::method rows
  return .array~of(.array~of("NOTES"))
::method detail
  use strict arg n
  if \self~long then return "short"
  return "a line of a screen" || ("0a"x || "a line of a screen")~copies(23)
::method detailFixed                       -- prose while short, columns when long: the font goes there and back
  return self~long
::method doc
  use strict arg n
  if n = 0 then return .nil
  return self~context~project~docs[1]
::method actions
  return .array~of(.array~of("here", "Place here"), .array~of("long", "Long"), .array~of("tab", "Place on tab"))
::method act
  use strict arg id, n, input
  d = self~context~project~docs[1]
  select case id
    when "here" then do; self~showDoc = .array~of(d, 5, 3, "HERE"); return "Line 2, said" input; end
    when "long" then do; self~long = .true; return "Long now"; end
    otherwise do; self~showDoc = .array~of(d, 9, 5); return "Line 3"; end
  end
