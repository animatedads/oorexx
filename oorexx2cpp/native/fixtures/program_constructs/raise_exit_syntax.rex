/* RAISE SYNTAX without RETURN in an internal routine: CATCH clauses of the routine do not see it; it is raised at
   the level that called it (RexxActivation::raiseExit). Claude (Opus 5.5), 2026-12-10. */
parse arg case
select case case
  when 'A' then do; do; call r1; catch syntax; say 'main caught' condition('O')~code; end; end
  when 'B' then do; do; call r2; catch syntax; say 'main caught' condition('O')~code; end; end
  when 'C' then do; do; call r3; catch syntax; say 'main caught' condition('O')~code; end; end
  when 'D' then do; do; x = f1(); catch syntax; say 'main caught' condition('O')~code; end; end
  when 'E' then say .t~new~m
  when 'F' then do; do; call i1; catch syntax; say 'main caught' condition('O')~code; end; end   /* through INTERPRET */
  when 'G' then do; do; call i2; catch syntax; say 'main caught' condition('O')~code; end; end   /* an error there */
  when 'H' then say .t~new~viaLabel                                                            /* a label the string calls */
  when 'I' then do; do; call i3; catch syntax; say 'main caught' condition('O')~code; end; end   /* RETURN form */
  when 'J' then do; do; do; nop; finally; call r4; end; catch syntax; say 'J position' condition('O')~position 'sigl' sigl; end; end   /* POSITION is the RAISE's (trunk r13900, bug #2214) */
  otherwise nop
end
say 'end' case
exit 0
r4: nop
  raise syntax 40.1 additional('R4')
r1: do; raise syntax 40.1 additional('R1'); catch syntax; say 'r1 caught'; end; return
r2: do; raise syntax 40.1 additional('R2'); finally; say 'r2 finally'; end; return
r3: call r1; say 'r3 went on'; return
i1: do; interpret 'raise syntax 40.1 additional("I1")'; catch syntax; say 'i1 caught'; end; return
i2: do; interpret 'x = 1 + "a"'; catch syntax; say 'i2 caught' condition('O')~code; end; return
i3: do; interpret 'raise syntax 40.1 additional("I3") return'; catch syntax; say 'i3 caught (RETURN form)'; end; return
f1: do; raise syntax 40.1 additional('F1') return; catch syntax; say 'f1 caught (RETURN form)'; end; return 1
::class t
::method m
  do
    call inner
  catch syntax
    return 'method caught' condition('O')~code
  end
  return 'not caught'
  inner: do; raise syntax 40.1 additional('M'); catch syntax; say 'inner caught'; end; return
::method viaLabel
  do
    call level
  catch syntax
    return 'viaLabel caught' condition('O')~code
  end
  return 'not caught'
  level: do; interpret 'call raiser'; catch syntax; say 'level caught'; end; return
  raiser: raise syntax 40.1 additional('L')
