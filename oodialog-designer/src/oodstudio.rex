/* oodstudio.rex -- the ooDialog Designer's native front end (phase 1).
   usage: rexx oodstudio.rex [designer program]
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
parse arg file
file = file~strip
studio = .OodStudio~new(file)
if studio~initCode <> 0 then do
  say "oodstudio: the window could not be made"
  return 1
end
studio~execute("SHOWTOP")
return 0
::requires "OodStudio.cls"
