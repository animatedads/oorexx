/* RAISE PROPAGATE with DESCRIPTION, ADDITIONAL, ARRAY, RETURN and EXIT, to a compiled caller and (101 ...) to an INTERPRET string: a case and a condition a run. Claude (Opus 5.6), 2026-12-29 */
parse arg k n .
if n == '' then n = 'syntax'
o = .t~new
signal on any
if k > 100 then do   /* from an INTERPRET string: the caller is the interpreter */
  names = .array~of('plain', 'descr', 'addi', 'arr', 'ret', 'retv', 'exi', 'all', 'badadd', 'internal', 'internalExit', 'none', 'order', 'descnum', 'objdesc', 'oncall')
  interpret 'x = o~'names[k - 100]'(n); say "x" x'
  exit
end
select case k
  when 1 then x = o~plain(n)
  when 2 then x = o~descr(n)
  when 3 then x = o~addi(n)
  when 4 then x = o~arr(n)
  when 5 then x = o~ret(n)
  when 6 then x = o~retv(n)
  when 7 then x = o~exi(n)
  when 8 then x = o~all(n)
  when 9 then x = o~badadd(n)
  when 10 then x = o~internal(n)
  when 11 then x = o~internalExit(n)
  when 12 then x = o~none(n)
  when 13 then x = o~order(n)
  when 14 then x = o~descnum(n)
  when 15 then x = o~objdesc(n)
  when 16 then x = o~oncall(n)
  when 17 then do; signal off any; call on user u name onU; call on error name onU; call on failure name onU; x = o~retv(n); say 'result' x; exit; end
  otherwise x = 'none'
end
say 'x' x
exit
any: call show 'main'; exit
onU: call show 'onU'; return
show: say arg(1) condition('C') sigl condition('I') '['condition('D')']'
c = condition('O')
do i over .array~of('CODE', 'RC', 'MESSAGE', 'ERRORTEXT', 'DESCRIPTION', 'POSITION', 'PROPAGATED', 'THROWN', 'INSTRUCTION')
  if c~hasIndex(i) then say ' ' i '['c[i]']'
end
a = c~additional
if a~isA(.array) then do; say '  ADDITIONAL' a~items; do z over a~allItems; say '   ' z; end; end
else say '  ADDITIONAL' a
if c~hasIndex('RESULT') then say '  RESULT' c~result
do l over c~traceback; say l; end
return
::class t
::method fire
  use arg n
  select case n
    when 'syntax' then x = 1 / 0
    when 'user' then raise user u description 'first' additional 'one'
    when 'error' then raise error 7 description 'first' return 'e'
    when 'nomethod' then x = self~nosuch(1)
    when 'novalue' then raise novalue description 'NN' additional 'q'
  end
  return
::method plain
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate
::method descr
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate description 'second'
::method addi
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate additional (.array~of('a', 'b'))
::method arr
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate array ('a', , n)
::method ret
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate return
::method retv
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate return ('value' n)
::method exi
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate exit 5
::method all
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate return 5 array ('x') description ('d' n)
::method badadd
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate additional 'text'
::method internal
  use arg n
  signal on any name top
  call inner n
  return 'back'
  inner: signal on any name in; self~fire(arg(1)); return
  in: raise propagate description 'inner' return 3
  top: say 'top' condition('C') sigl '['condition('D')']'; c = condition('O'); say c~propagated c~position; return 'top'
::method internalExit
  use arg n
  signal on any name top
  call inner n
  return 'back'
  inner: signal on any name in; self~fire(arg(1)); return
  in: raise propagate description 'inner' exit 3
  top: say 'top' condition('C'); return 'top'
::method none
  use arg n
  raise propagate description 'x' return (self~say2('evaluated'))
::method say2
  use arg v
  say v; return v
::method order
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate return (self~say2('r')) additional (.array~of(self~say2('a'))) description (self~say2('d'))
::method descnum
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate description 12.50 additional .nil
::method objdesc
  use arg n
  signal on any; self~fire(n); return 'no'
  any: raise propagate description (.object~new)
::method oncall
  use arg n
  call on user u name h; call on error name h; signal on syntax name h
  self~fire(n); say 'on'; return 'no'
  h: raise propagate description 'from the handler' return 9
