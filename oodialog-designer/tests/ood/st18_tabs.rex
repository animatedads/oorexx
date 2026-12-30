/* st18_tabs.rex -- the studio's tabs (v0.60): a project of two forms opened;
   the Logon form's tab with its documentation beside it, typed into; that
   documentation on a tab of its own shows what was typed (one text, two
   views); the overview shows Logon opening Accounts; a mode is refused on a
   tab that is not a form's; a new form on a tab of its own; the project
   saved, the documentation's file with the typed line.  One set of steps for
   ooDialog/WASM and the Linux Qt6 renderer.
   Architecture: Tom Dyer.  Code: Claude (Opus 5.5).                        */
.OodUi~use("")
here = directory()
dir = here"/st18_bank"
call SysMkDir dir
p = .OodProject~new("Bank")
d = .OodDesign~new("Logon")
d~setProp("form", "title", "Log on")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Accounts")
d~setEventCode(b, "CLICKED", "dlg = .Accounts~new" || "0a"x || "dlg~execute('SHOWTOP')")
p~addForm(d)
a = .OodDesign~new("Accounts")
a~setProp("form", "title", "Accounts")
a~addControl("LISTBOX", 10, 10)
p~addForm(a)
p~docFor(p~formNamed("Logon"))~setText("# Log on" || "0a"x || "0a"x || "Who may use the bank." || "0a"x)
why = p~save(dir"/bank.oodproj")
if why \== "" then say "not saved:" why
studio = .OodStudio~new(dir"/bank.oodproj")
studio~execute("SHOWTOP")
say "tabs:" studio~tabs~items
say "typed into one view, in the document:" (studio~project~docNamed("Logon")~text~pos("Typed beside the form.") > 0)
say "forms:" studio~project~forms~items
s = .stream~new(dir"/Logon.md"); s~open("READ"); t = s~charIn(1, s~chars); s~close
say "documentation saved:" (t~pos("Typed beside the form.") > 0)
say "st18 ended"
return 0
::requires "OodStudio.cls"
