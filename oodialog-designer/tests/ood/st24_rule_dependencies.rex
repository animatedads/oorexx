/* st24_rule_dependencies.rex -- rule dependencies in the studio (v0.68):
   the Rule library on a rule set made here (three rules in FEEL, Datalog and
   FEEL, each needing the one before, and one apart); Show to Dependencies;
   final chosen: the engine's plan, its dependency graph on the chart; Run
   plan on the objects typed: the results in order.  Native only, as st20.
   On the Linux Qt6 renderer, with the engine's dev7 or later in the estate.
   Architecture: Tom Dyer.  Business rules engine: ChatGPT.  Code: Claude
   (Fable 5.2).                                                             */
.OodUi~use("")
here = directory()
r = here"/st24.rules"
do l over .array~of("bind input.age INPUT age", "bind age RULE:age value", "bind answer.count RULE:infer value,items", -
    "rule age FEEL 1.5-profile2 st24_age.feel 1", "rule infer DATALOG positive-1 st24_infer.dl 1 InferenceRule", -
    "rule final FEEL 1.5-profile2 st24_final.feel 1 EligibilityRule", "rule other LITERAL-DECISION 1 st24_other.rule 1", -
    "depend infer age", "depend final infer")
  call lineout r, l
end
call lineout r
call charout here"/st24_age.feel", "input.age + 1"; call charout here"/st24_age.feel"
call charout here"/st24_infer.dl", "external age. eligible(X) :- age(X). ?- eligible(X)."; call charout here"/st24_infer.dl"
call charout here"/st24_final.feel", 'if answer.count > 0 then "approve" else "refer"'; call charout here"/st24_final.feel"
call charout here"/st24_other.rule", "ACCEPT"; call charout here"/st24_other.rule"
.local["OOD.RULES.FILE"] = r
d = .OodDesign~new("Plans")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Apply")
s = .stream~new("st24_bank.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
.local["ST23.PICKS"] = .queue~of("Rule library")
studio = .TestStudio~new("st24_bank.rex")
studio~execute("SHOWTOP")
say "monitored runs:" .local["OOD.RULES.ENGINE"]~monitor~snapshot["EVENTS"]~items
say "tabs:" studio~tabs~items
say "st24 ended"
return 0
::requires "OodStudio.cls"
-- Plugin views... chosen without its list's window (see st20_views)
::class TestStudio subclass OodStudio
::method pickOne
  use strict arg title, names
  want = .local["ST23.PICKS"]~pull
  i = names~index(want)
  if i == .nil then i = 0
  say "chosen:" want (i > 0)
  return i
