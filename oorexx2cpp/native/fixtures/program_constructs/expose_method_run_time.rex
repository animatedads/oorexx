/* cases: 1 2 3 4 5 6 */
parse arg n .
signal on syntax
o = .c~new
select case n
 when 1 then do; o~put(2, 'two'); o~put('x', 'ex'); say o~get(2) o~get('X') o~all; end
 when 2 then do; o~setk(3); o~byk('three'); say o~get(3) o~all; end
 when 3 then do; o~list('k s.', 7); say o~all o~k; o~list('K', 8); say o~all o~k; end
 when 4 then do; o~order; say o~all; end
 when 5 then do; o~count(50); say o~k; end
 when 6 then do; o~twice; say o~k; end
end
exit
syntax: say condition("o")~code condition("o")~message; exit
::class c
::method init
  expose s. k
  s. = '-'; k = 1
::method put
  expose s.
  use arg i, v
  i = i~upper; s.i = v
::method get
  expose s.
  use arg i
  return s.i
::method setk
  expose k
  use arg k
::method k
  expose k
  return k
::method byk
  expose k s.k
  use arg v
  say s.k s.1; s.k = v; s.1 = 'local'
::method list
  expose names k
  use arg names, v
  self~through(v)
::method through
  expose (names)
  use arg v
  s.1 = v; k = v
::method order
  expose s.k k
  s.1 = 'one?'; s.k = 'litk'; say k s.k
::method count
  expose v (v)
  use arg m
  v = 'K'
  self~count2(m)
::method count2
  expose (v)
  use arg m
  do i = 1 to m; k = k + i; end
::method twice
  expose k k
  k = k + 1
::method all
  expose s.
  return s.1 s.2 s.3 s.x s.k s.~items
