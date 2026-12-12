/* FluentCatalogueAudit.cls -- estate emulator's no-GUI qualification job.
   Architecture: Tom Dyer. Code and tests: ChatGPT GPT-6.
   Only operates on the handed-in input. No shell, filesystem or network in an MI.
   This is an audit of catalogue semantics, not a WinUI renderer. */
::class FluentCatalogueAudit public
::method init
  expose lines batch
  use strict arg data, batch
  if \datatype(batch, 'W') | batch < 1 then raise syntax 88.900 array('rows must be a positive whole number')
  lines = .array~new
  do line over data~makeArray('0a'x)
    line = line~strip('T', '0d'x)
    if line \== '' then lines~append(line)
  end

::method steps
  expose lines batch
  return (lines~items + batch - 1) % batch

::method zero
  return '0 0 0 0'

::method add
  use strict arg a, b
  numeric digits 30
  out = ''
  do i = 1 to 4
    out = out (word(a, i) + word(b, i))
  end
  return out~strip

::method compute
  expose lines batch
  use strict arg k
  if \datatype(k, 'W') | k < 1 | k > self~steps then raise syntax 88.900 array('bad audit step')
  total = 0; stable = 0; experimental = 0; invalid = 0
  do i = (k-1)*batch+1 to min(k*batch, lines~items)
    fields = lines[i]~makeArray('09'x)
    total += 1
    if fields~items \== 7 then do
      invalid += 1
      iterate
    end
    valid = .true
    do j = 1 to 7
      if fields[j] == '' then valid = .false
    end
    if fields[3] == 'stable' then stable += 1
    else if fields[3] == 'experimental' then experimental += 1
    else valid = .false
    if fields[4] \== 'winui3' & fields[4] \== 'webview2' & fields[4] \== 'composition' then valid = .false
    if \valid then invalid += 1
  end
  return total stable experimental invalid

::method report
  use strict arg summary
  parse var summary total stable experimental invalid
  if invalid \== 0 | total \== stable + experimental then raise syntax 98.900 array('Fluent catalogue invalid, totals: ' summary)
  return 'count='total 'stable='stable 'experimental='experimental 'invalid='invalid
