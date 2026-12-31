/* cases: 1 */
list = "a"; a = 1
call p
say a
exit
p: procedure expose (list)
  a = 2; return
