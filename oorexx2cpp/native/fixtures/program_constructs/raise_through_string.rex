/* Conditions and errors of routines, class methods and setters called from an INTERPRET string, one a run. Claude (Opus 5.6), 2026-12-29 */
parse arg n .
o = .t~new
e = ''
signal on any
if n = 1 then interpret e'x = work(); say "x" x'
if n = 2 then interpret e'call work2; say "x" result'
if n = 3 then interpret e'call work3; say "back"'
if n = 4 then interpret e'x = o~lines4; say "x" x'
if n = 5 then interpret e'call work5; say "back"'
if n = 6 then interpret e'x = o~raiser(1); say "x" x'
if n = 7 then interpret e'x = o~raiser(2); say "x" x'
if n = 8 then interpret e'x = o~raiser(3); say "x" x'
if n = 9 then interpret e'x = .t~classraise(3); say "x" x'
if n = 10 then interpret e'o~"set" = 4; say "back"'
exit
any: say condition('O')~message; say 'main' condition('C') condition('D') sigl condition('O')~position condition('O')~propagated
do l over condition('O')~traceback; say l; end
exit
::routine work
  x = 'abc'~nosuch(1)
  return x
::routine work2
  x = substr(.array~new, 1)
  return x
::routine work3
  raise user u description 'three'
::routine work5
  x = linein('/nonexistent/file')
  return x
::class t
::method lines4
  x = linein('/nonexistent/file') || lines('/nonexistent/file')
  return 'x' || x
::method raiser
  use arg n
  if n = 1 then x = self~nosuch(1)
  if n = 2 then return linein('/nonexistent/file') || 'z'
  self~string
  raise user u description (n) return 'val'
::method "set=" unguarded
  use arg v
  if v = 0 then self~string
  raise user u description (v)
::method classraise class
  use arg n
  self~string
  raise user u description (n) return 'val'
