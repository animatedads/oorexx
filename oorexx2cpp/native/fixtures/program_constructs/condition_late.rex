/* The condition object of a trapped condition is made when it is asked for (rx::LazyCondition): the same object then as
   one made at the error, whatever has happened since. Claude (Opus 5.6), 2026-12-27 */
do i = 1 to 9; call late i; end
call first; call inherited; call twice; call reset; call caught; call again; call entries; call objects; call depth 3
call onNotReady
exit
late: procedure
  parse arg n
  signal on any name l1
  x = 'before'
  select case n
    when 1 then x = 1 / 0
    when 2 then x = nosuch
    when 3 then
      x = 'a'~nosuch
    when 4 then call r4 n
    when 5 then x = abs('x')
    when 6 then call r6 n
    when 7 then interpret 'x = 5 +'
    when 8 then x = other(n)
    otherwise do 2; if 1 then x = x + 1; end
  end
l1: signal off any
  y = sigl
  do k = 1 to 3; if k = 2 then leave; end         /* clauses, blocks and an error since */
  call show n y
  return
r4: raise syntax 93.900 array('own' n) return
r6: raise user mine description ('d' n) additional (n) return
show: say 'case' arg(1) rc x; c = condition('O'); if c == .nil then say 'none'; else call tell c; return
tell: procedure
  use arg c
  say c~condition c~code c~rc c~position c~instruction c~propagated '|' c~description '|' c~message
  do l over c~traceback; say l; end
  return
first:
  signal on syntax name f1; x = 1 / 0; return
f1: c = condition('O'); c~extra = 'mine'; d = condition('O'); say (c == d) d~hasIndex('EXTRA') condition('C') condition('I') condition('D')'.' condition('E') condition('S') condition('A')~items
  return
inherited:
  signal on syntax name i1; x = 1 / 0; return
i1: call i2; return
i2: call tell condition('O'); say condition('C'); return
twice:
  signal on syntax name t1; x = 1 / 0; return
t1: first = condition('O'); signal on syntax name t2; x = 'a' + 1; return
t2: call tell first; call tell condition('O'); return
reset:
  signal on syntax name r1; x = 1 / 0; return
r1: say condition('C'); r = condition('R'); say (condition('O') == .nil) '<'condition('C')'>'; return
caught:
  do
    x = 1 / 0
  catch err = syntax
    call tell err; say condition('I') condition('O')~instruction
  end
  do; do; x = .nil~nosuch; catch syntax 42; say 'no'; end; catch syntax 97.1; call tell condition('O'); end
  return
again:
  signal on syntax name a1
  call again2
  return
again2: signal on syntax name a2; x = 1 / 0; return
a2: say 'a2' sigl; return
a1: say 'a1' sigl; call tell condition('O'); return
entries:
  signal on syntax name e1; x = substr('a', 'b'); return
e1: c = condition('O'); do k over c~allIndexes~sort; if wordpos(k, 'PACKAGE PROGRAM STACKFRAMES TRACEBACK') = 0 then say k '=' c[k]~string; end
  say c~additional~toString(, '/') c~errortext; return
objects:     /* an object among the substitutions: as it was at the error */
  a = .array~of(1); signal on syntax name o1; call r7; return
r7: raise syntax 93.900 array(a) return
o1: a~append(2); c = condition('O'); say c~additional[1]~items c~message; return
depth: procedure
  parse arg n; signal on syntax name d1
  if n > 0 then do; call depth n - 1; return; end
  x = 1 / 0
d1: call tell condition('O'); return
onNotReady: call on notready name nr; s = .stream~new('/no/such/file'); x = s~linein; say 'after'; return
nr: say 'nr' condition('C') condition('I') sigl; c = condition('O'); say c~position c~condition; return
::routine other
  return arg(1)~nosuch
