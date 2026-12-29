/* RAISE ... RETURN and EXIT in a CALL ON handler, one a run. Claude (Opus 5.6), 2026-12-29 */
parse arg k .
signal on any
o = .t~new
x = o~m(k)
say 'x' x
exit
any: say 'main' condition('C') condition('D') sigl condition('I'); exit
::class t
::method m
  use arg k
  call on user u name h; call on user v name h2
  self~fire
  say 'after' k
  interpret 'self~fire; say "in string"'
  say 'after string'
  return 'done'
h: select case k
  when 1 then raise user u description 'again' return 9
  when 2 then raise user v description 'other' return 9
  when 3 then raise user w description 'nobody' return 9
  when 4 then raise user u description 'exit' exit 7
  when 5 then raise syntax 93.900 array ('bad') return 3
  when 6 then raise error 5 return 1
  when 7 then raise propagate return 9
  when 8 then raise propagate exit 8
  when 9 then raise halt return 9
  otherwise return
end
h2: say 'h2' condition('C') condition('D'); return
::method fire
  raise user u description 'first'
