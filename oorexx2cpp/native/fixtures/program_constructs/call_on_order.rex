/* Pending CALL ON handlers in the order of trunk r13917 (bug #2212, ANSI 8.2.4): HALT, FAILURE, ERROR, NOTREADY, then
   the others as raised; a SIGNAL ON trap of the same clause first; an EXIT in a handler ends the program. Compiled
   code called them in the order raised. One case per argument. Claude (Opus 5.5), 2026-12-10. */
parse arg case
select case case
  when 'A' then call orderA
  when 'B' then call signalFirst
  when 'C' then call exitInHandler
  otherwise say 'case?' case
end
say 'end' case
exit 0

orderA:
  call on user u1 name hU
  call on error name hE
  call on failure name hF
  call on notready name hN
  /* one clause raises a USER, an ERROR, a NOTREADY, a FAILURE (each RAISE ... RETURN raises in this clause) */
  x = rU() rE() rN() rF()
  say 'after the clause'
  return
rU: raise user u1 return 1
rE: raise error 3 return 1
rN: raise notready return 1
rF: raise failure 4 return 1
hU: say 'handler USER' condition('C'); return
hE: say 'handler ERROR' condition('C'); return
hF: say 'handler FAILURE' condition('C'); return
hN: say 'handler NOTREADY' condition('C'); return

signalFirst:
  call on user u2 name hU2
  signal on user u3 name sig3
  x = two() three()
  say 'not reached'
  return
two: raise user u2 return 1
three: raise user u3 return 1
sig3: say 'SIGNAL trap first'; return
hU2: say 'CALL handler u2'; return

exitInHandler:
  call on user u4 name hExit
  call on user u5 name hNext
  x = four() five()
  say 'after the clause (not reached)'
  return
four: raise user u4 return 1
five: raise user u5 return 1
hExit: say 'handler exits'; exit 0
hNext: say 'second handler (not reached)'; return

