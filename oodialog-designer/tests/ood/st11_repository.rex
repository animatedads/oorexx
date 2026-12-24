/* st11_repository.rex -- the page's Repository... in the native studio
   (v0.55): a source-control plugin's store (a stand-in written here, as the
   page's tests stand one in for git or SSC): Calc.rex opened from it as the
   design, checked current, committed (a new version), its history read,
   the first version viewed and opened.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
-- unsaved work another test left would be the first thing the studio says (v0.81)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
call SysFileDelete tmp"/ood-designer-untitled.recovery"
nl = "0a"x
call SysMkDir "plugins/fakescm"
s = .stream~new("plugins/fakescm/FakeScmPlugin.cls"); s~open("WRITE REPLACE")
do l over .array~of( -
  "::class FakeScmPlugin public subclass OodPlugin", -
  "::attribute store", -
  "::method language", "  return ""en""", "::method provides", "  return ""scm""", -
  "::method keep", "  use strict arg path, text, msg", -
  "  if self~store == ""STORE"" then self~store = .directory~new", -
  "  v = self~store[path]", "  if v == .nil then do; v = .array~new; self~store[path] = v; end", -
  "  v~append(.array~of(v~items + 1, text, msg))", "  return v~items", -
  "::method scmList", "  out = ''", "  do p over self~store~allIndexes~sort; out = out || p || '09'x || '0a'x; end", "  return out", -
  "::method scmOpen", "  use strict arg path", "  v = self~store[path]", "  return 'REF' v~items || '0a'x || 'TEXT' || '0a'x || v[v~items][2]", -
  "::method scmStatus", "  use strict arg path, ref", "  v = self~store[path]", "  if ref = v~items then return 'STATE CURRENT'", "  return 'STATE MOVED'", -
  "::method scmCommit", "  use strict arg path, text, msg, ref", "  v = self~store[path]", -
  "  if v \== .nil & ref \== '' & ref \= v~items then return 'STATUS refused' || '0a'x || 'NOTE it moved on'", -
  "  return 'STATUS ok' || '0a'x || 'REF' self~keep(path, text, msg)", -
  "::method scmHistory", "  use strict arg path", "  v = self~store[path]", "  out = ''", -
  "  do i = v~items to 1 by -1; out = out || i || '09'x || '2026-12-12' || '09'x || 'tester' || '09'x || v[i][3] || '0a'x; end", "  return out", -
  "::method scmAt", "  use strict arg path, ref", "  return self~store[path][ref][2]", -
  "::requires ""OodPlugins.cls""")
  s~lineout(l)
end
s~close
s = .stream~new("plugins/index.txt"); s~open("WRITE APPEND")
s~lineout(""); s~lineout("plugin fakescm"); s~lineout("  class = FakeScmPlugin"); s~lineout("  main = fakescm/FakeScmPlugin.cls")
s~lineout("  provides = scm"); s~lineout("  title.en = A stand-in store"); s~close
.local["OOD.PLUGINS"] = "plugins"
calc = .OodDesign~new("Calc")
calc~addControl("EDIT", 10, 10)
studio = .TestStudio~new
p = studio~plugins~enable("fakescm")
p~keep("Calc.rex", calc~generate, "first")
studio~repoPlugin = "fakescm"
studio~execute("SHOWTOP")
say "design:" studio~design~getProp("form", "name")
say "versions:" p~store["Calc.rex"]~items "messages:" p~store["Calc.rex"][1][3] p~store["Calc.rex"][2][3]
say "st11 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
