/* st23_rule_library.rex -- the rule library in the studio (v0.65): Tools >
   Plugin views opens Rule library on a rule set made here (the application's
   classes in a classes file, three rules with their rule classes, their
   associations and groups); PremiumCustomer chosen: the rules that apply,
   each slot's candidates and why, the class hierarchy on the chart; Run
   object; then Kinds and Groups with their charts.  Native only, as st20:
   the page's studio runner has no plugins laid out (t37_rule_library runs
   the view itself).  On the Linux Qt6 renderer, with the engine's dev6 or
   later in the estate.  The view is chosen without the list's window
   (TestStudio), as st20 does.
   Architecture: Tom Dyer.  Business rules engine: ChatGPT.  Code: Claude
   (Opus 5.5).                                                              */
.OodUi~use("")
here = directory()
call lineout here"/st23_customers.cls", "::class Customer public"
call lineout here"/st23_customers.cls", "::attribute age get"
call lineout here"/st23_customers.cls", "::method init"
call lineout here"/st23_customers.cls", "  expose age"
call lineout here"/st23_customers.cls", "  use strict arg age = 30"
call lineout here"/st23_customers.cls", "::class PremiumCustomer public subclass Customer"
call lineout here"/st23_customers.cls"
r = here"/st23.rules"
do l over .array~of("bind subject.age THIS age", "classes st23_customers.cls", -
    "rule age FEEL 1.5-profile2 st23_age.feel 1 EligibilityRule", "rule stdprice LITERAL-DECISION 1 st23_std.rule 1 PricingRule", -
    "rule premprice LITERAL-DECISION 1 st23_prem.rule 1 PricingRule", "associate Customer Age age", "associate Customer Price stdprice overridable", -
    "associate PremiumCustomer Price premprice overrides", "group Finance/Credit age", "group Finance/Pricing stdprice", "group Finance/Pricing premprice", -
    "group Compliance/UK age")
  call lineout r, l
end
call lineout r
call charout here"/st23_age.feel", "subject.age >= 18"; call charout here"/st23_age.feel"
call charout here"/st23_std.rule", "ACCEPT"; call charout here"/st23_std.rule"
call charout here"/st23_prem.rule", "DECLINE"; call charout here"/st23_prem.rule"
.local["OOD.RULES.FILE"] = r
d = .OodDesign~new("Bank")
b = d~addControl("PUSHBUTTON", 20, 20)
d~setProp(b, "text", "Apply")
s = .stream~new("st23_bank.rex"); s~open("WRITE REPLACE"); s~charOut(d~generate); s~close
.local["ST23.PICKS"] = .queue~of("Rule library")
studio = .TestStudio~new("st23_bank.rex")
studio~execute("SHOWTOP")
say "monitored runs:" .local["OOD.RULES.ENGINE"]~monitor~snapshot["EVENTS"]~items
say "tabs:" studio~tabs~items
say "st23 ended"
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
