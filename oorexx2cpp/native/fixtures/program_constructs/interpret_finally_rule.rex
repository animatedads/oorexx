/* An INTERPRET in a FINALLY clause: what the string's code does that would leave the clause is 98.953 naming that
   instruction, when it runs (RexxActivation::checkFinallyExit): RETURN, EXIT, RAISE ... RETURN / EXIT, SIGNAL. Compiled
   code reported every one as RETURN. One case per argument. Claude (Opus 5.5), 2026-12-05. */
parse arg case
select case case
  when 'A' then call trapped 'v = 7; exit 3'                     /* EXIT, after an assignment the trap sees */
  when 'B' then call trapped 'raise user oops return 1'          /* RAISE ... RETURN */
  when 'C' then call trapped 'raise user oops exit'              /* RAISE ... EXIT */
  when 'D' then call trapped 'return 5'                          /* RETURN (as before) */
  when 'E' then call trapped 'if 0 then exit; v = 8'             /* an EXIT that does not run: nothing */
  when 'F' then call trapped 'interpret "exit"'                  /* a nested INTERPRET */
  when 'G' then call trapped 'v = 1 + "a"'                       /* another error goes on as itself */
  when 'H' then call trapped 'call leaves'                       /* EXIT of an internal routine the string calls */
  when 'I' then call trapped 'call raisesExit'                   /* RAISE ... EXIT there: RAISE */
  when 'J' then call trapped 'signal there'                      /* SIGNAL to a label of the routine */
  when 'K' then call caught 'exit'                               /* a routine with no trap: CATCH in its caller */
  when 'L' then call caught 'raise user oops return'
  otherwise say 'case?' case
end
say 'end' case
exit

::routine trapped
  use arg code
  v = 0
  signal on syntax
  do
    say 'body'
  finally
    say 'clause'
    interpret code
    say 'after the string, v =' v
  end
  say 'after the block'
  return
syntax:
  say 'SYNTAX' condition('O')~code condition('O')~message 'v =' v
  return
there:
  say 'there'
  return
leaves:
  exit 9
raisesExit:
  raise user oops exit

::routine caught
  use arg code
  do
    call plain code
  catch syntax
    say 'caught' condition('O')~code condition('O')~message
  end

::routine plain
  use arg code
  do
    nop
  finally
    interpret code
  end
  say 'plain went on'
