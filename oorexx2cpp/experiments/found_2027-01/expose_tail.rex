/* cases: 1 */
k = 2; s.2 = "y"
call p
say s.2 k
exit
p: procedure expose k s.k
  s.2 = "changed"; return
