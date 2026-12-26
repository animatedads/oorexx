/* bug #2323: NAME= without a value removes the entry; bug #2316: a missing result of == or AVAILABLE is error 91.999.   Claude (Opus 5.6), 2026-12-25. */
do kind over .directory, .stringtable
  d = kind~new; d['NAME'] = 5; d['OTHER'] = 6
  d~'NAME='
  say kind~id d~items d~hasIndex('NAME') d['NAME'] d~name
  d~'ABSENT='
  say d~items d~hasIndex('ABSENT')
  d~'NAME='(7); say d~name d~items
  d~send('NAME='); say d~items d~hasIndex('NAME')
  d~sendWith('OTHER=', .array~new); say d~items
end
s = .stem~new; s['A'] = 1
call try 'array hasItem', 1
call try 'array index', 2
call try 'list hasItem', 3
call try 'directory hasItem', 4
call try 'array removeItem', 5
call try 'supplier loop', 6
call try 'set', 7
call try 'sort equal', 8
call try 'string sub', 9
call try 'array difference', 10
call try 'setmethod index', 11
call try 'queue hasItem', 12
call try 'relation', 13
exit
try: procedure
  use arg what, n
  signal on any
  select case n
    when 1 then r = .array~of(.mute~new, 1)~hasItem(.mute~new)
    when 2 then r = .array~of(.mute~new, 1)~index(.mute~new)
    when 3 then r = .list~of(.mute~new, 1)~hasItem(.mute~new)
    when 4 then do; d = .directory~new; d['A'] = .mute~new; r = d~hasItem(.mute~new); end
    when 5 then r = .array~of(.mute~new, 1)~removeItem(.mute~new)
    when 6 then r = 0
    when 7 then do; s = .set~new; s~put(.mute~new); s~put(.mute~new); r = s~items; end
    when 8 then r = .array~of(.mute~new, .mute~new)~isEmpty
    when 9 then r = .array~of(.mutestring~new('a'), 'b')~hasItem('a')
    when 10 then r = .array~of(.mute~new, 1)~difference(.array~of(.mute~new))~items
    when 11 then do; d = .directory~new; d~setMethod('NOTHING', 'x = 1'); d['B'] = 3; r = d~index(3) d~index(9); end
    when 12 then r = .queue~of(.mute~new, 1)~hasItem(.mute~new)
    when 13 then do; t = .relation~new; t[1] = .mute~new; r = t~hasItem(.mute~new, 1); end
  end
  say what':' r
  return
any:
  c = condition('o')
  say what': condition' c~condition c~code c~message 'line' c~position
  return
::class mute
::method '=='
  use arg o
::method hashCode
  return 'abcd'
::class mutestring subclass string
::method '=='
  use arg o
::class noend subclass supplier
::method available
  x = 1
