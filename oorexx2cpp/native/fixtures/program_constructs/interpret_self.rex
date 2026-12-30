/* An INTERPRET string in a method has its SELF: private messages, from every level. Claude (Opus 5.6), 2026-12-27 */
say .t~new~go(1)
say .t~new~go2
say .t~make
say .t~new~viaRoutine
x = .t~new; x~go3; say x~go4(2)
::class t
::method go; expose v
  use arg n
  interpret 'self~priv'
  return v
::method go2
  interpret 'x = self~priv2 .t~cpriv'
  return x
::method go3
  interpret 'say .context~executable~class (self~class == .t)'
  call sub
  return
sub: interpret 'say "in sub" self~priv2'; return
::method go4; expose v
  use arg n; v = 0
  interpret 'v = v + n; if n > 0 then x = self~go4(n - 1); else x = "end" self~priv2'
  return x v
::method priv private; expose v; v = 'p'
::method priv2 private; return 'p2'
::method make class; interpret 'x = self~cpriv'; return x
::method cpriv class private; return 'cp'
::method viaRoutine; return r(self)
::routine r
  use arg o
  signal on syntax name no
  interpret 'x = o~priv2'
  return x
no: return condition('O')~code
