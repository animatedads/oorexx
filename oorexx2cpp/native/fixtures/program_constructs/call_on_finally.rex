/* Pending CALL ON handlers when the clause is in a block with a FINALLY clause (trunk r13934, bug #2217): an EXIT in a
   handler ends the program after the FINALLY clauses (the other pending handlers are dropped: they were called inside
   the FINALLY clause, and their EXIT was 98.953); a SIGNAL ON trap that starts the FINALLY clauses holds the pending
   handlers until the jump reaches its label, and they are called at the end of the first clause there (they were
   called inside the FINALLY clause). One case per argument. Claude (Opus 5.5), 2026-12-11. */
parse arg case
select case case
  when 'A' then call exitA
  when 'B' then call signalB
  when 'C' then call signalC
  when 'D' then call signalD
  when 'E' then call exitE
  when 'F' then call signalF
  when 'G' then call twiceG
  when 'H' then call exitH
  when 'I' then call signalI
  otherwise say 'case?' case
end
say 'end' case
exit 0

/* A: EXIT in the first handler; the second is not called (it was, in the FINALLY clause, and its EXIT was 98.953) */
exitA:
  call on user u4 name hExit
  call on user u5 name hExitToo
  do
    x = four() five()
    say 'after the clause (not reached)'
  finally
    say 'A finally one'
    say 'A finally two'
  end
  return
four: raise user u4 return 1
five: raise user u5 return 1
hExit: say 'A handler exits'; exit 0
hExitToo: say 'A second handler (not reached)'; exit 0

/* B: a SIGNAL ON trap of the clause starts the FINALLY clause; the pending CALL ON handler waits for the label */
signalB:
  call on user u2 name hU2
  signal on user u3 name sig3
  do
    x = two() three()
    say 'not reached'
  finally
    say 'B finally one'
    say 'B finally two'
  end
  return
two: raise user u2 return 1
three: raise user u3 return 1
sig3:
  say 'B first clause at the label'
  say 'B second clause at the label'
  return
hU2: say 'B CALL handler u2'; return

/* C: B, and the FINALLY clause raises a CALL ON condition of its own: taken there; the held one at the label */
signalC:
  call on user u2 name hC2
  call on user u6 name hC6
  signal on user u3 name sigC
  do
    x = two() three()
    say 'not reached'
  finally
    say 'C finally one'
    y = six()
    say 'C finally two'
  end
  return
six: raise user u6 return 1
sigC:
  say 'C first clause at the label'
  say 'C second clause at the label'
  return
hC2: say 'C CALL handler u2'; return
hC6: say 'C CALL handler u6'; return

/* D: B with two blocks */
signalD:
  call on user u2 name hD2
  signal on user u3 name sigD
  do
    do
      x = two() three()
      say 'not reached'
    finally
      say 'D inner finally'
    end
  finally
    say 'D outer finally'
  end
  return
sigD:
  say 'D first clause at the label'
  say 'D second clause at the label'
  return
hD2: say 'D CALL handler u2'; return

/* E: A, and the FINALLY clause raises a CALL ON condition: its handler is called there */
exitE:
  call on user u4 name hExitE
  call on user u5 name hNotE
  call on user u7 name hSayE
  do
    x = four() five()
    say 'not reached'
  finally
    say 'E finally one'
    y = seven()
    say 'E finally two'
  end
  return
seven: raise user u7 return 1
hExitE: say 'E handler exits'; exit 0
hNotE: say 'E second handler (not reached)'; return
hSayE: say 'E handler u7 in the FINALLY clause'; return

/* F: an ERROR waiting (held) for the label, and the FINALLY clause raises ERROR again: ignored, as while it waits */
signalF:
  call on error name hErrF
  signal on user u3 name sigF
  do
    x = errorF(1) three()
    say 'not reached'
  finally
    say 'F finally one'
    y = errorF(2)
    say 'F finally two'
  end
  return
errorF: raise error (arg(1)) return 1
sigF:
  say 'F first clause at the label'
  say 'F second clause at the label'
  return
hErrF: say 'F ERROR handler rc' rc; return

/* G: two ERRORs in one clause for one CALL ON handler: the second is ignored (it is waiting) */
twiceG:
  call on error name hErrG
  x = errorF(3) errorF(4)
  say 'G after the clause'
  return
hErrG: say 'G ERROR handler rc' rc; return

/* H: A from an internal routine whose caller's block has the FINALLY clause */
exitH:
  call on user u4 name hExitH
  call on user u5 name hNotH
  do
    call raiseBoth
    say 'not reached'
  finally
    say 'H finally'
  end
  return
raiseBoth:
  x = four() five()
  say 'H after the clause in the routine (not reached)'
  return
hExitH: say 'H handler exits'; exit 0
hNotH: say 'H second handler (not reached)'; return

/* I: B with a FINALLY clause in an outer level only: the SIGNAL ON trap ends the internal routine first */
signalI:
  call on user u2 name hI2
  signal on user u3 name sigI
  do
    call signalInner
  finally
    say 'I finally'
  end
  return
signalInner:
  x = two() three()
  say 'not reached'
  return
sigI:
  say 'I first clause at the label'
  say 'I second clause at the label'
  return
hI2: say 'I CALL handler u2'; return
