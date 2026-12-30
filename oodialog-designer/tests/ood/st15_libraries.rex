/* st15_libraries.rex -- libraries from providers in the native studio (v0.56):
   Tools, Libraries from providers: the provider of files on this computer, its
   one library (written here by the test, with a ::requires of its own), Use:
   installed in lib/ beside the design, with what it requires, and its
   ::requires added to the design.  One set of steps for ooDialog/WASM and the
   Linux Qt6 renderer.  Architecture: Tom Dyer.  Code: Claude (Opus 5.5).     */
.OodUi~use("")
here = directory()
call value "OOD_LOCAL_LIBRARIES", here"/st15_local", "ENVIRONMENT"
call SysMkDir here"/st15_local"
call SysMkDir here"/st15_local/greeter_v0.2"
call put here"/st15_local/greeter_v0.2/Greeter.cls", "::class Greeter public" || "0a"x || "::method hello" || "0a"x || "  return Words~hi" || "0a"x || '::requires "Words.cls"'
call put here"/st15_local/greeter_v0.2/Words.cls", "::class Words public" || "0a"x || "::method hi class" || "0a"x || "  return 'hello'"
d = .OodDesign~new("Lib")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Hi")
call put "st15_lib.rex", d~generate
studio = .OodStudio~new("st15_lib.rex")
studio~execute("SHOWTOP")
say "requires:" studio~design~requireNames
say "installed:" SysFileExists("lib/local/Greeter.cls") SysFileExists("lib/local/Words.cls")
say "st15 ended"
return 0
put: procedure
  use arg f, t
  s = .stream~new(f); s~open("WRITE REPLACE"); s~charOut(t); s~close
  return
::requires "OodStudio.cls"
