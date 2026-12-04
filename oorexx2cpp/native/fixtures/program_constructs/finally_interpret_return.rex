/* A RETURN in an INTERPRET string run by a FINALLY clause is 98.953; a CATCH around the block takes it and the internal
   routine returns its own value (FINALLY.testGroup TEST_RULE_INTERPRET_NESTED / _OWN_FINALLY: a RETURN without a value
   left the "no result" mark behind, and the call reported 44.1). EXIT is not here: compiled code reports it as RETURN.
   Claude (Opus 5.5), 2026-12-04. */
codes = .array~of('interpret "return"', 'interpret "interpret ''return''"', 'interpret "return 7"', -
                  'interpret "do; return; finally; nop; end"', 'nop')
do code over codes
  call t code
  say .c~new~m(code)
end
exit
t:
  use arg code
  outcome = 'no'
  r = sub()
  say 'routine:' code '->' r outcome
  return
sub:
  do
    do i = 1 to 1
      do
        return 'pending'
      finally
        interpret code
        outcome = 'went on'
      end
    end
  catch syntax
    outcome = condition('O')~code condition('O')~message~word(1)
    return 'caught'
  end
  return 'no'
::class c
::method m
  use arg code
  outcome = 'no'
  r = sub()
  return 'method: ' || code '->' r outcome
  sub:
    do
      do i = 1 to 1
        do
          return 'pending'
        finally
          interpret code
          outcome = 'went on'
        end
      end
    catch syntax
      outcome = condition('O')~code condition('O')~message~word(1)
      return 'caught'
    end
    return 'no'
