/* cases: 1 2 3 4 5 */
/* An example of a hunt program: DO with odd BY, TO and FOR. One question a case; errors are shown, not left to end the run. */
parse arg n .
signal on syntax
select case n
  when 1 then do i = 5 to 1; say i; end
  when 2 then do i = 1 by -1 for 3; say i; end
  when 3 then do i = 0.5 to 2 by 0.5; say i; end
  when 4 then do i = 1 to 'x'; say i; end
  when 5 then do i = 1 to 3 for -1; say i; end
end
say 'after' i
exit
syntax: say condition('o')~code condition('o')~message 'line' sigl
