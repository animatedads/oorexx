/* RAISE HALT / NOMETHOD without RETURN in an INTERPRET string that nobody traps: the string runs in the activation, so
   the condition becomes its error there (RexxActivation::raiseExit, raiseBecomesError; trunk r13762, bug #2202) with
   the blocks still active, and a CATCH SYNTAX around the INTERPRET takes it. Compiled code sent the condition on to
   the caller, where it became the error (CATCH.testGroup TEST_INTERPRET_RAISE_HALT). One case per argument.
   Claude (Opus 5.5), 2026-12-19. */
parse arg case
select case case
  when 'A' then say 'A' .o~new~interp('raise halt')
  when 'B' then say 'B' .o~new~interp('raise nomethod')
  when 'C' then say 'C' .o~new~viaInternal
  when 'D' then call d      /* the caller traps HALT: no error, the HALT is its */
  when 'E' then do          /* the main program: its launcher traps nothing */
    do
      interpret 'raise halt'
    catch c = syntax
      say 'E caught' c~code
    end
  end
  when 'F' then say 'F' .o~new~withFinally
  otherwise say 'case?' case
end
say 'end' case
exit

d:
  signal on halt name trapped
  say 'D' .o~new~interp('raise halt description "d"')
  say 'D not trapped'
  return
trapped:
  say 'D trapped' condition('C') condition('D')
  return

::class o
::method interp
  use arg code
  out = 'not caught'
  do
    interpret code
  catch c = syntax
    out = 'caught' c~code
  end
  return out
::method viaInternal
  out = 'not caught'
  do
    call r
  catch c = syntax
    out = 'caught' c~code
  end
  return out
r: interpret 'raise halt'
::method withFinally
  out = ''
  do
    do
      interpret 'raise halt'
    finally
      out = out 'finally'
    end
  catch c = syntax
    out = out 'caught' c~code
  end
  return out
