/* SIGL and POSITION of an error in a clause that is not a statement of its own: the instruction running, as the
   interpreter has it. A loop's later tests run from its END, or from the CATCH / FINALLY clause its body runs into, or from
   the ITERATE; a WHEN is its own clause.
   A UNTIL   B WHILE, second pass   C the control variable's increment   D WHEN   E WHEN of SELECT CASE
   F a later WHEN on the SELECT's own line   G no WHEN true, no OTHERWISE (7.3)   H ITERATE   I a loop with CATCH
   J a loop with FINALLY   K SELECT with CATCH, 7.3   L CATCH inside: POSITION   M nested loops, the outer test
   N the first test (the DO itself)
   Claude (Opus 5.6), 2026-12-23. */
parse arg k
signal on syntax name t
n = 0
if k = 'A' then do until n + 'a'
  n = n + 1
end
if k = 'B' then do while f(n)
  n = n + 1

end
if k = 'C' then do i = 1 to 3
  i = 'z'
end i
if k = 'D' then select
  when n = 1 then nop
  when 1 + 'b' then nop
  otherwise nop
end
if k = 'E' then select case n
  when 1 then nop
  when 5,
       , 2 + 'b' then nop
  otherwise nop
end
if k = 'F' then select; when n = 1 then nop; when n + 'b' then nop
  otherwise nop
end
if k = 'G' then select
  when n = 1 then nop
  when n = 2 then nop

end
if k = 'H' then do while f(n)
  n = n + 1
  if n = 1 then
    iterate
  nop
end
if k = 'I' then do while f(n)
  n = n + 1
catch c = notready
  nop
end
if k = 'J' then do while f(n)
  n = n + 1
finally
  say 'J finally'
end
if k = 'K' then select
  when n = 1 then nop
  when n = 2 then nop
catch c = notready
  nop
end
if k = 'L' then do
  do until n + 'a'
    n = n + 1
  end
catch c = syntax
  say 'L' c~code 'at' c~position
end
if k = 'M' then do while f(n)
  n = n + 1
  do j = 1 to 2
    nop
  end j
end
if k = 'N' then do while n + 'a'
  nop
end
say k 'done'
exit
f: procedure
  use arg n
  if n = 1 then return 'x'
  return 1
t:
  c = condition('O')
  say k 'SIGL' sigl 'position' c~position c~code
