/* st22_rules.rex -- business rules in the studio (v0.64): Tools > Plugin
   views opens Business rules on a rule set made here (its vocabulary, the
   rule eligible in FEEL and two tests); the rule chosen: its graph on the
   chart; Run on objects typed in the input line: the path taken on the
   graph; Run tests: one passes, one fails as it should; Edit: the source on
   its own tab, highlighted by the FEEL plugin, and marked where the plugin
   says when it is made wrong; then the Rule runs tab, the engine's monitor.
   Native only, as st20: the page's studio runner has no plugins laid out
   (t36_rules runs the plugin itself under ooRexx/WASM).  On the Linux Qt6
   renderer.  The view is chosen without the list's window (TestStudio), as
   st20 does.
   Architecture: Tom Dyer.  Business rules engine: ChatGPT.  Code: Claude
   (Opus 5.5).                                                              */
.OodUi~use("")
here = directory()
call lineout here"/st22.rules", "bind customer.age CUSTOMER age"
call lineout here"/st22.rules", "bind customer.debt CUSTOMER debt"
call lineout here"/st22.rules", "rule eligible FEEL 1.5-profile2 eligible.feel 1"
call lineout here"/st22.rules", "test adult eligible OK yes CUSTOMER:age=18,debt=4"
call lineout here"/st22.rules", "test minor eligible OK yes CUSTOMER:age=17,debt=4"
call lineout here"/st22.rules"
call charout here"/eligible.feel", 'if customer.age >= 18 and customer.debt < 5' || "0a"x || 'then "yes"' || "0a"x || 'else "no"' || "0a"x
call charout here"/eligible.feel"
.local["OOD.RULES.FILE"] = here"/st22.rules"
d = .OodDesign~new("Loans")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Apply")
s = .stream~new("st22_loans.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
.local["ST22.PICKS"] = .queue~of("Business rules", "Rule runs")   -- the views chosen in turn, by name
studio = .TestStudio~new("st22_loans.rex")
studio~execute("SHOWTOP")
e = .local["OOD.RULES.ENGINE"]
say "monitored runs:" e~monitor~snapshot["EVENTS"]~items
say "revision kept:" (charin(here"/st22.rules", 1, chars(here"/st22.rules"))~pos("eligible.feel 1") > 0)
say "tabs:" studio~tabs~items
say "st22 ended"
return 0
::requires "OodStudio.cls"
-- Plugin views... chosen without its list's window (see st20_views)
::class TestStudio subclass OodStudio
::method pickOne
  use strict arg title, names
  want = .local["ST22.PICKS"]~pull
  i = names~index(want)
  if i == .nil then i = 0
  say "chosen:" want (i > 0)
  return i
