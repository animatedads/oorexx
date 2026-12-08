/* INTERPRET cost: a loop of INTERPRETs in the main code and in an internal routine (rexx interpret_bench.rex [n]). Compiled, the
   time per INTERPRET must not grow with n (it did: local references kept in the program's native activation).
   Claude (Opus 5.5), 2026-12-07. */
parse arg n .
if n == '' then n = 20000
t = 0
call time 'R'
do i = 1 to n
  interpret 't = t + 1'
end
a = time('E')
call time 'R'
do i = 1 to n
  call inner
end
b = time('E')
say 'main' n 'interprets:' format(a, , 3) 's; in an internal routine:' format(b, , 3) 's; t =' t
exit
inner:
  interpret 't = t + i'
  return
