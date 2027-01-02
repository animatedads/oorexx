/* cases: 1 2 3 4 5 */
parse arg n .
select case n
 when 1 then call inner
 when 2 then do; signal on syntax; x = 'a' + 1; end
 when 3 then call proc
 when 4 then .k~new~m
 when 5 then do; signal on syntax name s5; .k~new~m; end
end
exit
syntax: raise propagate
inner: signal on syntax name isyn
  x = 1 / 0
isyn: raise propagate
proc: procedure
  signal on syntax name psyn
  x = substr('a', 0)
psyn: say condition('o')~position; raise propagate
s5: o = condition('o'); say o~position o~program~right(13) o~propagated; exit
::class k
::method m
  signal on syntax
  x = 'b' + 1
  syntax: raise propagate
