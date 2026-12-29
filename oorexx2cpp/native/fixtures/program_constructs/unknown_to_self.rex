/* An unknown message to SELF in a method called from an INTERPRET string, one a run. Claude (Opus 5.6), 2026-12-29 */
o = .t~new
e = ''
signal on any
parse arg n .
if n = 1 then interpret e'x = o~plain; say "x" x'
if n = 2 then interpret e'x = o~fire; say "x" x'
exit
any: say condition('O')~message; say 'main' condition('C') condition('D') sigl condition('O')~position condition('O')~propagated
do l over condition('O')~traceback; say l; end
exit

::class t
::method fire
  x = self~nosuch(1)
::method plain
  signal on any; self~fire; return 'no'
  any: say condition('C'); raise propagate
