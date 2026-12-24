/* db01_lab.rex -- Tools > Database Lab in the designer's studio: ChatGPT's
   native Database Lab (oorexx_oodialog_database_lab_native v0.2) opened on a
   disposable root through the database plugin, a database created in it,
   closed.  One set of steps for ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  The lab: ChatGPT.  This test: Claude (Opus 5.5).  */
.OodUi~use("")
-- unsaved work another test left would be the first thing the studio says (v0.81)
tmp = value("TMPDIR", , "ENVIRONMENT"); if tmp == "" then tmp = "/tmp"
call SysFileDelete tmp"/ood-designer-untitled.recovery"
studio = .OodStudio~new
studio~labRoot = "dblab"
studio~execute("SHOWTOP")
lab = .OodDatabaseLab~new("dblab")
say "databases:" lab~databaseNames~changeStr("0a"x, " ")~strip
say "db01 ended"
return 0
::requires "OodStudio.cls"
::requires "OodDatabaseLab.cls"
