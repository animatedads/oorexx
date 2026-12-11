/* RC and SIGL when an error in an INTERPRET string goes to a trap or CATCH clause of the level: a FINALLY clause on the
   way sees them as the string left them (RexxActivation::finallyBeforeTrap); the trap or CATCH clause then sets them.
   Compiled code gave the FINALLY clause the values its INTERPRET helper's own trap had set. One case per argument.
   Claude (Opus 5.5), 2026-12-10. */
parse arg case
select case case
  when 'A' then call signalOn
  when 'B' then call caught
  when 'C' then call siglKept
  when 'D' then do; rc = 'outer'; call internal; say 'D rc' rc; end
  otherwise say 'case?' case
end
say 'end' case
exit 0

signalOn:
  seen = ''; rc = 'none'
  signal on syntax name trappedA
  do
    interpret "do; x = 1/0; finally; seen = seen '['condition('C') rc']'; end"
  finally
    seen = seen '['condition('C') rc']'
  end
trappedA: say 'A' seen '| rc' rc
  return

caught:
  seen = ''; rc = 'none'
  do
    do
      interpret "rc = 'mine'; x = 1/0"
    finally
      seen = seen '['rc']'
    end
  catch syntax
    say 'B' seen '| rc' rc
  end
  return

siglKept:
  seen = ''; drop sigl
  signal on syntax name trappedC
  do
    interpret "sigl = 'mine'; x = 1/0"
  finally
    seen = seen '['symbol('SIGL') sigl']'
  end
trappedC: say 'C' seen '| sigl' sigl
  return

internal:
  seen = ''
  do
    do
      interpret "drop rc; x = 1/0"
    finally
      seen = seen '['symbol('RC')']'
    end
  catch syntax
    say 'D' seen '| rc' rc
  end
  return
