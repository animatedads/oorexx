/* st16_components.rex -- components in the native studio (v0.57): a design
   with a logon panel (users file) and a mainframe screen (the demonstration
   bank's recorded 3270 screens, through the Terminal Machine's TN3270 wire)
   is opened; Project, Data map shows both endpoints; the logon panel's
   builder opened and accepted; Run: the user logs on, the LOGGEDON code
   connects the mainframe screen, which signs on with the same user and reads
   the balance from the account screen.  One set of steps for ooDialog/WASM
   and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).  TN3270: ChatGPT.      */
.OodUi~use("")
here = directory()
screens = filespec("location", .context~package~name)"../../examples/components/bank-screens.txt"
if \SysFileExists(screens) then screens = "examples/components/bank-screens.txt"   -- the page's tree
call copyFile screens, "bank-screens.txt"
-- TOM, password demo, as tools/oodusers.rex writes the line (salt, HMAC-SHA-512)
call put "users.txt", "TOM:1:00112233445566778899aabbccddeeff:3079e8be236845782c157fb254ecc5c7673d217c364b4e4b25497ffac79aa01de5411bfbfa213d59ba08cc4d24b71003477bbde1659081e4fd00396078b5ef38" || "0a"x
plugins = value("OOD_PLUGINS", , "ENVIRONMENT")    -- the Qt6 runner's; on the page, the tree's plugins/
if plugins == "" then do
  plugins = .File~new("plugins")~absolutePath
  .local["OOD.PLUGINS"] = plugins
end
shelf = .OodComponentShelf~new(plugins)
d = .OodDesign~new("Bank")
d~setProp("form", "w", 360); d~setProp("form", "h", 300)
d~setProp("form", "residency", "UK")
shelf~place(d, "logon", 10, 6)
shelf~place(d, "mainframe", 10, 78)
d~setProp("mainframe1", "settings", "endpoint=scripted:bank-screens.txt;residency=LOCAL;signon=logon1;navigate=wait:USERID|field:1=%u|field:2=%p|enter|wait:ACCOUNT SUMMARY;fields=BALANCE@6,20,14")
-- the test's own INIT: the user and password typed for it (a runner types into no program dialog on
-- every platform); the password is in this process only, never on disk or a command line
d~setEventCode("form", "INIT", "self~logon1User~setText(.local[""ST16.USER""])" || "0a"x || "self~logon1Password~setText(.local[""ST16.PW""])")
.local["ST16.USER"] = "TOM"; .local["ST16.PW"] = "demo"
d~setEventCode("logon1", "LOGGEDON", "self~mainframe1~connect")
d~setEventCode("mainframe1", "ERROR", "use arg why" || "0a"x || ".local[""ST16.ERROR""] = why")
d~setEventCode("logon1", "REFUSED", ".local[""ST16.ERROR""] = ""refused""")
d~setEventCode("mainframe1", "SCREEN", ".local[""ST16.BALANCE""] = self~mainframe1~field(""BALANCE"")")
call put "st16_bank.rex", d~generate
studio = .OodStudio~new("st16_bank.rex")
studio~execute("SHOWTOP")
if .local~hasIndex("ST16.ERROR") then say "error:" .local["ST16.ERROR"]
say "balance:" .local["ST16.BALANCE"]
say "users file kept no password:" (.stream~new("users.txt")~charIn(1, 999)~pos("demo") = 0)
say "st16 ended"
return 0
put: procedure
  use arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
  return
copyFile: procedure
  use arg a, b
  s = .stream~new(a); s~open("read"); t = s~charIn(1, s~chars); s~close
  call put b, t
  return
::requires "OodStudio.cls"
