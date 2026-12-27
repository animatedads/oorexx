/* The cost of a trapped error, by kind (rexx error_bench.rex [n]). Compiled, the time per error must not grow with n (it did:
   references never given back). Claude (Opus 5.6), 2026-12-27 */
parse arg n .; if n == '' then n = 5000
call time 'R'; do i = 1 to n; call e1 i; end; a = time('E')
call time 'R'; do i = 1 to n; do; x = 1 / 0; catch syntax; end; end; b = time('E')
call time 'R'; do i = 1 to n; call e2; end; c = time('E')
call time 'R'; do i = 1 to n; call e3; end; d = time('E')
call time 'R'; do i = 1 to n; do; raise syntax 93.900 array('x'); catch syntax; end; end; e = time('E')
say n 'errors: signal' format(a, , 3) 'catch' format(b, , 3) 'novalue' format(c, , 3) 'nomethod' format(d, , 3) 'raise' format(e, , 3)
exit
e1: signal on syntax name t1; x = 1 / 0; return
t1: return
e2: signal on novalue name t1; x = nosuch; return
e3: signal on syntax name t1; x = 'a'~nosuch; return
