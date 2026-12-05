/* An internal routine that runs off the end of the code ends the program or method, as EXIT does (RexxActivation:
   the end of the code is exitFrom); compiled code returned to the caller. One case per argument.
   Claude (Opus 5.5), 2026-12-05. */
parse arg case
select case case
  when 'A' then do; call f; say 'A back' result; end            /* CALL: the program ends */
  when 'B' then do; v = f(); say 'B back' v; end                 /* as a function: the program ends too */
  when 'C' then do; .c~new~m; say 'C after'; end                /* in a method: the method ends, no result */
  when 'D' then do; signal on syntax name d; say .c~new~m; end  /* ... so a method call that wants a result: 91.999 */
  otherwise say 'case?' case
end
say 'not reached unless' case
exit
d: say 'D' condition('O')~code; exit
f: say 'in f'
::class c
::method m
  call g
  return 'm went on'
  g: say 'in g'
