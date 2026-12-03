/* SIGNAL ON / OFF and CALL OFF in an INTERPRET string change the trap settings of the activation it runs in
   (RexxActivation::trapOn / trapOff; ooTest CATCH TEST_INTERNAL_ROUTINE_INTERPRET_TRAP). Claude (Opus 5.5), 2026-12-03. */
out = ''
do
  call trapping
catch syntax
  out = 'catch'
end
say 'internal routine:' out
signal on syntax name mainTrap
interpret 'signal off syntax'
do
  x = 1 / 0
catch c = syntax
  say 'signal off in interpret: catch' c~code
end
interpret 'nop; signal on user boom name boomTrap'
call raiser
say 'never'
boomTrap:
say 'user trap:' condition('C')
interpret "signal on novalue"
say undefinedVariable
say 'never'
novalue:
say 'default label:' condition('D')
call quoted
call missing
say 'done'
exit
mainTrap:
say 'main trap, not expected'
exit
trapping:
  interpret 'signal on syntax name routineTrap'
  x = 1 / 0
  return
routineTrap:
  out = 'routine'
  return
quoted:
  interpret "if 1 then signal on syntax name 'QUOTEDTRAP'"
  y = 1 / 0
  return
quotedTrap:
  say 'quoted name:' condition('C')
  return
raiser:
  raise user boom return
missing:
  do
    interpret 'signal on syntax name noSuchLabel'
    z = 1 / 0
  catch c = syntax
    say 'a running CATCH wins over the interpreted trap (its label is missing):' c~code
  end
  return
