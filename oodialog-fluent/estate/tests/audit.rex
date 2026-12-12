/* ooRexx 5.3 real interpreter gate. Architecture: Tom Dyer; code: ChatGPT. */
parse arg catalogue expected
if catalogue == '' then do; say 'FAIL missing catalogue'; exit 2; end
if expected == '' then expected = 16
s = .stream~new(catalogue)
if s~open('read') \== 'READY:' then do; say 'FAIL input not readable'; exit 2; end
header = s~linein
if header \== 'name' || '09'x || 'group' || '09'x || 'availability' || '09'x || 'renderer' || '09'x || 'legacy' || '09'x || 'properties' || '09'x || 'events' then do
  say 'FAIL catalogue header'; exit 2
end
source = ''
do while s~lines > 0
  source = source || s~linein || '0a'x
end
s~close
if source == '' then do; say 'FAIL empty input'; exit 2; end
sums = ''
do batch over .array~of(1, 2, 5, 7, 16, 17)
  job = .FluentCatalogueAudit~new(source, batch)
  acc = job~zero
  do step = 1 to job~steps
    acc = job~add(acc, job~compute(step))
  end
  say 'JOB_BATCH='batch job~report(acc)
  if word(acc,1) \== expected | word(acc,4) \== 0 then do; say 'FAIL row totals'; exit 1; end
  if sums == '' then sums = acc
  else if sums \== acc then do; say 'FAIL non-deterministic partial results'; exit 1; end
end
if expected == 16 then do
  if word(sums,2) \== 12 | word(sums,3) \== 4 then do; say 'FAIL sample group totals'; exit 1; end
end
if expected == 83 then do
  if word(sums,2) \== 79 | word(sums,3) \== 4 then do; say 'FAIL full catalogue group totals'; exit 1; end
end
say 'FLUENT_ESTATE_CONTRACT_PASS rows='expected
exit 0
::requires '../src/FluentCatalogueAudit.cls'
