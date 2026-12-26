/* INTERPRET cost: a loop of INTERPRETs in the main code, in an internal routine, and in a routine whose level holds 40
   variables (rexx interpret_bench.rex [n]). Compiled, the time per INTERPRET must not grow with n (it did: local
   references kept in the program's native activation), and should not grow with the level's variables the string does
   not use. Claude (Opus 5.5), 2026-12-07; the 40-variable level 2026-12-11. */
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
call time 'R'
w = wide(n)
c = time('E')
say 'main' n 'interprets:' format(a, , 3) 's; in an internal routine:' format(b, , 3) 's; 40 variables:' format(c, , 3) 's; t =' t w
/* loops of computed strings: names, values, and a nested count (2026-12-26) */
call time 'R'; do i = 1 to n; interpret 'v'i '=' i '+ 1'; end; a = time('E')
call time 'R'; s = 0; do i = 1 to n; x = i // 7; interpret 's = s +' x; end; b = time('E')
call time 'R'; do 10; do n / 10; interpret 's = s + 1'; end; end; c = time('E')
say 'computed names:' format(a, , 3) 's; computed values:' format(b, , 3) 's; nested:' format(c, , 3) 's; s =' s value('v'n)
exit
inner:
  interpret 't = t + i'
  return
wide: procedure
  use arg n
  v01 = 1; v02 = 2; v03 = 3; v04 = 4; v05 = 5; v06 = 6; v07 = 7; v08 = 8; v09 = 9; v10 = 10
  v11 = 1; v12 = 2; v13 = 3; v14 = 4; v15 = 5; v16 = 6; v17 = 7; v18 = 8; v19 = 9; v20 = 10
  v21 = 1; v22 = 2; v23 = 3; v24 = 4; v25 = 5; v26 = 6; v27 = 7; v28 = 8; v29 = 9; v30 = 10
  v31 = 1; v32 = 2; v33 = 3; v34 = 4; v35 = 5; v36 = 6; v37 = 7; v38 = 8; v39 = 9
  s = 0
  do i = 1 to n
    interpret 's = s + v07'
  end
  return s
