/* NOMETHOD (RexxObject::processUnknown, reportNomethod): a message nobody understands is the NOMETHOD condition of the
   activation that sent it when that traps it (SIGNAL ON, CATCH, ANY), else error 97.1. Strings, .nil, numbers, compiled
   and interpreter objects, operators, private methods (97.2), super sends, FORWARD (its activation is not there: the
   caller's), INTERPRET, sendWith, internal routines; an interpreted caller's trap does not see it; the runtime's own
   MAKESTRING is not one. Position and traceback too. Case 29's traceback is not shown (SENDWITH's frame is missing).
   Claude (Opus 5.6), 2026-12-24. */
parse arg first last; if last = '' then last = first
do k = first to last
  call one k
end
exit
one: procedure
  use arg k
  signal on syntax name failed
  select
    when k = 1 then call case1
    when k = 2 then call case2
    when k = 3 then call case3
    when k = 4 then call case4
    when k = 5 then call case5
    when k = 6 then call case6
    when k = 7 then call case7
    when k = 8 then call case8
    when k = 9 then call case9
    when k = 10 then call case10
    when k = 11 then call case11
    when k = 12 then call case12
    when k = 13 then call case13
    when k = 14 then call case14
    when k = 15 then call case15
    when k = 16 then call case16
    when k = 17 then call case17
    when k = 18 then call case18
    when k = 19 then call case19
    when k = 20 then call case20
    when k = 21 then call case21
    when k = 22 then call case22
    when k = 23 then call case23
    when k = 24 then call case24
    when k = 25 then call case25
    when k = 26 then call case26
    when k = 27 then call case27
    when k = 28 then call case28
    when k = 29 then call case29
    when k = 30 then call case30
    when k = 31 then call case31
    when k = 32 then call case32
    when k = 33 then call case33
    when k = 34 then call case34
    when k = 35 then call case35
    when k = 36 then call case36
    when k = 37 then call case37
    when k = 38 then call case38
    when k = 39 then call case39
    when k = 40 then call case40
    when k = 41 then call case41
    when k = 42 then call case42
    when k = 43 then call case43
    when k = 44 then call case44
    when k = 45 then call case45
  end
  return
failed: say k 'syntax' condition('o')~code '[' || condition('o')~message || ']'
  return
show: procedure
  use arg k, c
  a = c~additional; t = ''
  if a~isA(.array) then t = a~items a[1]
  else if a \== .nil then t = a~string
  say k c~condition '['c~description'] ['t'] position' c~position 'instruction' c~instruction 'propagated' c~propagated 'program' (c~program \== .nil)
  if k \== 29 & c~traceback \== .nil then do l over c~traceback; say '  ' l; end
  return
case1: do; 'abc'~nosuch; catch c = any; call show 1, c; end; return
case2: do; 'abc'~nosuch; catch c = nomethod; call show 2, c; end; return
case3: do; 'abc'~nosuch; catch c = syntax; say 3 c~condition c~code c~position; end; return
case4: signal on nomethod name t4; 'abc'~nosuch(1, 2); say no; return
t4: call show 4, condition('o'); say condition('c') condition('d') condition('i') condition('s') sigl; return
case5: signal on any name t5; .r~new~zork; say no; return
t5: call show 5, condition('o'); return
case6: do; .r~new~zork; catch c = nomethod; call show 6, c; end; return
case7: signal on nomethod name t7; .r~new~deep; say no; return
t7: say 7 wrong; return
case8: do; .r~new~super1; catch c = nomethod; call show 8, c; catch c = syntax; say 8 c~code c~message; end; return
case9: do; .r~new~fwd; catch c = nomethod; call show 9, c; catch c = syntax; say 9 c~code c~message; end; return
case10: do; .nil~nosuch; catch c = nomethod; call show 10, c; end; return
case11: do; .array~of(1,2)~nosuch; catch c = nomethod; call show 11, c; end; return
case12: do; x = 5; x~nosuch; catch c = nomethod; call show 12, c; end; return
case13: do; .r~nosuch; catch c = nomethod; call show 13, c; end; return
case14: do; .u~new~anything; say '14 ok'; .u~new~bad; catch c = nomethod; call show 14, c; catch c = syntax; say 14 c~code c~message; end; return
case15: do; .r~new~hidden; catch c = nomethod; call show 15, c; catch c = syntax; say 15 c~code c~message; end; return
case16: do; s. = 1; s.~nosuch; catch c = nomethod; call show 16, c; end; return
case17: do; call sub17; catch c = nomethod; call show 17, c; end; return
sub17: 'abc'~nosuch17; return
case18: do; call ext18; catch c = nomethod; call show 18, c; catch c = syntax; say 18 c~code; end; return
case19: signal on nomethod name t19; do; .r~new~zork; finally; say '19 finally'; end; return
t19: call show 19, condition('o'); return
case20: call on any name t20; 'abc'~nosuch; return
t20: say 20 wrong; return
case21: do; .r~new~caught; end; return
case22: do; x = .r~new; y = x + 1; catch c = nomethod; call show 22, c; catch c = syntax; say 22 c~code c~message; end; return
case23: do; interpret "'abc'~nosuch23"; catch c = nomethod; call show 23, c; end; return
case24: signal on nomethod name t24; interpret "'abc'~nosuch24"; return
t24: call show 24, condition('o'); return
case25: do; .r~new~~zork; catch c = nomethod; call show 25, c; end; return
case26: do; x = .r~new; x~zork = 3; catch c = nomethod; call show 26, c; end; return
case27: .r~new~trapsuper; return
case28: r = .routine~new('leak', .array~of('use arg o', 'signal on nomethod', 'o~deep', 'return no', 'nomethod: return leaked')); say 28 r~call(.r~new); return
case29: do; .r~new~sendWith('zork', .array~new); catch c = nomethod; call show 29, c; end; return
case30: .r~classpriv; return
case31: do; .r~new~fwdto; catch c = nomethod; call show 31, c; end; return
case32: do; .r~new~fwdown; catch c = nomethod; call show 32, c; end; return
case33: signal on any name t33; .r~new~hidden; return
t33: call show 33, condition('o'); return
case34: .r~new~fwdown; return
case35: do; .r~new~fwdto; catch c = syntax; say 35 c~code c~position; end; return
case36: do; .r~new~deepinterp; catch c = nomethod; call show 36, c; catch c = syntax; say 36 c~code c~position; end; return
case37: signal on any name t37; x = 'abc' + 1; return
t37: say 37 condition('c') condition('o')~position; return
case38: signal on lostdigits name t38; numeric digits 3; o = .list~of(1); x = '12345'~max(3); say 38 x; return
t38: say 38 condition('c') condition('o')~position condition('d'); return
case39: signal on nostring name t39; x = 'abc'~pos(.r~new); say 39 x; return
t39: say 39 condition('c') condition('o')~position condition('d'); return
case40: do; do i = 1 to 2; .r~new~zork(i); catch c = nomethod; say 40 c~description i; end; catch c = any; say wrong; end; return
case41: do; .nosuchclass~new; catch c = nomethod; call show 41, c; end; return
case42: do; .r~new~fwdsyn; catch c = syntax; say 42 c~code c~position; end; return
case43: do; .r~new~fwdcatch; catch c = nomethod; call show 43, c; end; return
case44: do; .r~new~fwdcont; catch c = any; call show 44, c; end; return
case45: numeric digits 3; say 45 '12345'~max(3) '12345'~abs 12345~sign; return
::routine ext18
  'abc'~nosuch18
::class base
::class r subclass base
::method deep
  self~reallynosuch
::method super1
  return self~super1:super
::method fwd
  forward class (super)
::method hidden private
  return 1
::method caught

  do; self~nothere; catch c = nomethod; say 21 c~condition c~description (c~additional == self) c~position; end
::method trapsuper
  do
    self~trapsuper:super
  catch c = nomethod
    say 27 c~condition c~description c~position
  end
::method fwdto
  forward to ('abc') message 'NOTTHERE'
::method fwdown
  signal on nomethod name mine
  forward class (super)
mine: say 'mine' condition('d'); return 5
::method fwdsyn
  signal on syntax
  forward message 'BAD1'
syntax: say 'wrong own' condition('o')~code; return 5
::method bad1
  return 1 + 'a'
::method fwdcatch
  do
    forward class (super)
  catch c = nomethod
    say 'wrong own catch'
  end
::method fwdcont
  signal on nomethod
  forward class (super) continue
  return
nomethod: say 44 'own' condition('d'); return 5
::method deepinterp
  interpret 'self~wayoff'
::method classpriv class
  signal on any name oops
  say 30 self~cp
  signal on nomethod name oops
  say 30 self~cp
  self~cp2
oops: say 30 condition('c') condition('d') condition('o')~position; return
::method cp class private
  return 'ok'
::class u
::method unknown
  use arg n, a
  if n = 'BAD' then self~init2:super
  return n
