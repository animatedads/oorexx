/* A condition raised by a method or routine called from an INTERPRET string, one a run: r direct, b without a result, p propagated. Claude (Opus 5.6), 2026-12-29 */
parse arg k n .
o = .t~new
e = ''; signal on any
select case k
  when 1 then interpret e||'o~fire(n); say "came back"'
  when 2 then interpret e||'x = o~fire(n); say "x" x'
  when 3 then interpret e||'call fire n; say "came back" result'
  when 4 then do; signal off any; call on user u name onU; interpret e||'x = o~fire(n); say "x" x'; end
  when 5 then do; signal off any; call on user u name onU; interpret e||'o~fire(n); say "back"'; end
  when 6 then do; signal off any; interpret e||'signal on user u name any; o~fire(n); say "back"'; end
end
say 'end'; exit
onU: say 'onU' condition('D') sigl; return
any: say 'main' condition('C') condition('D') sigl condition('O')~position condition('O')~propagated
do l over condition('O')~traceback; say l; end
exit
::routine fire
  use arg n
  raise user u description 'first' additional 'one' return 7
::class t
::method fire
  use arg n
  if n = 'r' then raise user u description 'first' additional 'one' return 7
  if n = 'p' then do; signal on user u; self~fire('b'); return 5; end
  raise user u description 'first' additional 'one'
  return 
  u: raise propagate return 9
