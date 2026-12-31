/* Compiled routines called from an INTERPRET string: unknown messages, conditions, arguments, results, one a run. Claude (Opus 5.6), 2026-12-30 */
parse arg n .
e = ''
o = .t~new
signal on any
if n = 1 then interpret e'x = work(); say "x" x'
if n = 2 then interpret e'call work2 1,,3; say "x" result'
if n = 3 then interpret e'x = o~plain; say "x" x'
if n = 4 then interpret e'x = calc(3); say "x" x'
if n = 5 then interpret e'call work5; say "back"'
if n = 6 then do; a = 'x'; interpret e'call byref >a; say "a" a'; say a; end
if n = 7 then interpret e'x = work(,); say "x" x'
if n = 8 then interpret e'call noresult; say "x" symbol("RESULT")'
if n = 9 then do; signal off any; signal on syntax name any; interpret e'x = work(); say "x" x'; end
if n = 10 then do; signal off any; interpret e'x = work(); say "x" x'; end
if n = 11 then interpret e'x = inner(); say "x" x'
if n = 12 then interpret e'call raises 1; say "x" result'
if n = 13 then do; signal off any; call on user u name onU; interpret e'call raises 1; say "x" result'; end
if n = 14 then interpret e'x = work14(); say "x" x'
if n = 15 then do; signal off any; interpret e'x = work14(); say "x" x'; end
if n = 16 then interpret e'x = ctx(1,,2); say x'
exit
onU: say 'onU' condition('D') sigl; return
any: say condition('O')~message; say 'main' condition('C') condition('D') sigl condition('O')~position condition('O')~propagated
do l over condition('O')~traceback; say l; end
do l over condition('O')~stackframes; say l~type l~name l~line; end
exit
::routine work
  x = 'abc'~nosuch(1)
  return x
::routine work2
  use arg a, b, c
  return arg() arg(2,'o') a c arg(1,'A')~size
::routine calc
  use arg n
  return n * 2 + 1
::routine work5
  raise user u description 'five'
::routine byref
  use arg v
  v~value = v~value || 'changed'~reverse
::routine noresult
  x = 'abc'~reverse
::routine inner
  return deeper()
::routine deeper
  x = 'abc'
  return x~nosuch
::routine raises
  use arg n
  say 'abc'~reverse
  raise user u description (n) return 'val'
::routine work14
  signal on any; x = work(); return x
  any: raise propagate
::routine ctx
  s = ''
  do f over .context~stackFrames; s = s f~type f~line';'; end
  return s .context~name .context~args~size .context~line
::class t
::method plain
  return work()
