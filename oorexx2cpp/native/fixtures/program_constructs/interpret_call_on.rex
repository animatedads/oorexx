/* CALL ON in force when a string is interpreted: a condition the trap takes in the string calls the handler at the
   string's own clause boundary (RexxActivation::processTraps), before the string's next clause. Compiled code called
   it after the whole string. One case per argument. Claude (Fable 5.2), 2026-12-07. */
parse arg case
select case case
  when 'A' then call main '"false"; say "next clause sees" flag'                    /* a command fails: handler, then the next clause */
  when 'B' then call main 'call fails; say "next clause sees" flag; call fails; say "again" flag'
  when 'C' then say 'C' .t~new~m('"false"; say "in the method" flag')               /* in a method */
  when 'D' then call main '"false"; say "not reached"', 'exit'                      /* the handler EXITs */
  when 'E' then call main 'x = 1; say "no condition" flag'
  otherwise say 'case?' case
end
say 'end' case
exit
main:
  flag = 'unset'
  how = arg(2)
  call on error name onError
  interpret arg(1)
  say 'after the string' flag
  return
onError:
  flag = 'handled' condition('C') 'rc' rc
  if how == 'exit' then do; say 'the handler exits'; exit 0; end   /* (0: the test script stops at any other exit code) */
  return
fails: raise error 9 return

::class t
::method m
  use arg code
  flag = 'unset'
  call on error name onError
  interpret code
  return 'method' flag
  onError:
    flag = 'handled' condition('C') 'rc' rc condition('D')
    return
