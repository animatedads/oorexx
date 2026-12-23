/* st17_reader.rex -- Native only: the evidence reader component (v0.58) in
   the native studio.  A form with a reader (the estate's SLAM reader,
   Boston Crab) is opened; Project, Data map shows its endpoint LOCAL; Run:
   the INIT gives a story, a question and two choices; Ask: the answer the
   story supports.  The SLAM reader runs as a child process, which the page
   has not: Native only.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5). */
.OodUi~use("")
plugins = value("OOD_PLUGINS", , "ENVIRONMENT")
if plugins == "" then do
  plugins = .File~new("plugins")~absolutePath
  .local["OOD.PLUGINS"] = plugins
end
shelf = .OodComponentShelf~new(plugins)
d = .OodDesign~new("Reader")
d~setProp("form", "w", 360); d~setProp("form", "h", 230)
d~setProp("form", "residency", "UK")
shelf~place(d, "reader", 10, 6)
nl = '"0d0a"x'
d~setEventCode("form", "INIT", "self~reader1Document~setText(""Pip walked to the hedge."" ||" nl "|| ""Suddenly, the hedge began to shake."" ||" nl "|| ""A small ear appeared."" ||" nl "|| ""It was Tim the rabbit."")" || "0a"x || -
  "self~reader1Question~setText(""Who did Pip find in the hedge?"")" || "0a"x || "self~reader1Choices~setText(""A fox"" ||" nl "|| ""Tim the rabbit"")")
d~setEventCode("reader1", "ANSWERED", "use arg a" || "0a"x || ".local[""ST17.ANSWER""] = a~makeArray(""0a""x)[1]")
call put "st17_reader.rex", d~generate
studio = .OodStudio~new("st17_reader.rex")
studio~execute("SHOWTOP")
say "answer:" .local["ST17.ANSWER"]
say "st17 ended"
return 0
put: procedure
  use arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
  return
::requires "OodStudio.cls"
