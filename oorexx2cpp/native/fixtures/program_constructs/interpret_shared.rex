/* The exposed variables of a method are one with those an INTERPRET string has, while the string calls methods, and the
   same for a routine's SELF (rx::InterpretShared). Claude (Opus 5.6), 2026-12-27 */
o = .c~new
o~a; o~b; o~c; o~d; o~e(3); o~f; o~g; say o~h; o~i
say .c~k; call viaInterp o
call rr
::class c
::method init; expose v w s. list; v = 0; w = 'w'; s. = 0; list = .array~new
::method show; expose v w s. new; say 'show' v w s.1 symbol('NEW')
::method bump; expose v s.; v += 1; s.1 += 1; return v
::method a; expose v; interpret 'v = v + 10; self~show; x = self~bump; say v x; v = v + 1; self~show'; say v
::method b; expose v w; interpret 'w = "changed"; self~bump; self~bump; say v w'; say v w
::method c; expose new v; interpret 'self~show; new = 1; self~show; say new'; say new; interpret 'drop new; self~show'; say symbol('NEW')
::method d; expose s. v; interpret 's.1 = 50; self~bump; say s.1 s.2'; say s.1
::method e; expose v; use arg n; interpret 'v = v + n; if n > 0 then self~e(n - 1); say n v'
::method f; expose v; signal on syntax name x; interpret 'v = 100; self~bump; v = v + 1; self~bump; y = 1 / 0'; return; x: say 'f' v sigl; self~show
::method g; expose v; interpret 'v = .array~of(1); self~arr; say v~items'; say v~items; v = 5
::method arr; expose v; v~append(2)
::method h; expose v list
  do i = 1 to 3
    interpret 'v = v + i; list~append(self~bump)'
    v = v * 2
  end
  return v list~toString(, ' ')
::method i; expose v; interpret 'self~dropit'; say symbol('V'); v = 1
::method dropit; expose v; drop v
::method k class; expose q; q = 1; interpret 'q = q + 1; say self~l q'; return q
::method l class; expose q; q = q * 10; return q
::routine viaInterp
  use arg o
  interpret 'say o~bump .context~executable~class; call rr'
::routine rr
  interpret 'say .context~executable~class'
