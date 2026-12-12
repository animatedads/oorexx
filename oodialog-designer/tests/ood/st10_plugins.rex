/* st10_plugins.rex -- the page's Plugins..., findings and Ask... in the
   native studio (v0.54): Boston Crab switched on in Tools, Plugins; its
   finding (P1) under the open code, fixed from Code, Fix a finding; an
   assist plugin (a stand-in written here, as the page's tests stand one in
   for a provider) asked from Code, Ask..., its proposal applied.
   One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                         */
.OodUi~use("")
nl = "0a"x
-- the stand-in assist plugin, beside the laid-out ones
call SysMkDir "plugins/fakeassist"
s = .stream~new("plugins/fakeassist/FakeAssistPlugin.cls"); s~open("WRITE REPLACE")
s~lineout("::class FakeAssistPlugin public subclass OodPlugin")
s~lineout("::method provides"); s~lineout("  return ""assist""")
s~lineout("::method language"); s~lineout("  return ""en""")
s~lineout("::method propose"); s~lineout("  use strict arg task, code, context, kind = ""BODY""")
s~lineout("  r = .directory~new; r['STATUS'] = 'ok'; r['MODEL'] = 'stand-in'; r['COST'] = '$0'; r['NOTES'] = .array~new")
s~lineout("  r['CODE'] = code || '0a'x || 'say ''asked:' task''''"); s~lineout("  return r")
s~lineout("::requires ""OodPlugins.cls""")
s~close
s = .stream~new("plugins/index.txt"); s~open("WRITE APPEND")
s~lineout(""); s~lineout("plugin fakeassist"); s~lineout("  class = FakeAssistPlugin"); s~lineout("  main = fakeassist/FakeAssistPlugin.cls")
s~lineout("  provides = assist"); s~lineout("  title.en = A stand-in assistant"); s~close
.local["OOD.PLUGINS"] = "plugins"
d = .OodDesign~new("Till")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setEventCode(b, "CLICKED", "n = 1" || nl || "say '""'(n)'""'")
s = .stream~new("st10_till.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
studio = .TestStudio~new("st10_till.rex")
studio~execute("SHOWTOP")
say "code:" studio~design~getEventCode("btn1", "CLICKED")~changeStr(nl, " | ")
on = studio~pluginHost~enabledIds           -- (the agent box is on too where it can run: natively)
say "on:" (on~wordPos("bostoncrab") > 0) (on~wordPos("fakeassist") > 0)
say "st10 ended"
return 0
::requires "OodStudio.cls"
::class TestStudio subclass OodStudio
::method onPlugins unguarded               -- (the test) Boston Crab chosen as the dialog opens: a list's item is not picked the same way on both runners
  host = self~plugins
  .OodPluginsDlg~new(host, "bostoncrab")~execute("SHOWTOP")
  self~checkCode
  return 0
::method onAsk unguarded                   -- (the test) the stand-in assistant on
  self~plugins~enable("fakeassist")
  self~askPlugin = "fakeassist"           -- as if asked before (on the Linux renderer the agent box assists too)
  forward class (super)
