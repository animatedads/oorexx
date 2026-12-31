/* .CONTEXT~EXECUTABLE~SOURCE: where a body begins and ends. Claude (Opus 5.6), 2026-12-31 */
o = .t~new
o~a; o~c; o~d; o~e; call r1; call r2
exit
show: return
::class t
::method a; call list .context~executable~source, 'a'; x = 2
  y = 3

::method c   -- note


  call list .context~executable~source, 'c'   -- end

-- before d
/* and d */ ::method d /* x
  y */ ; call list .context~executable~source, 'd' ; ::method e; call list .context~executable~source, 'e'
/* tail */
::routine r1
  call list .context~executable~source, 'r1' /* a
  ::method no */
::routine r2; call list .context~executable~source, ,
  'r2'
::routine list
  use arg s, name
  say name s~items s~class
  do i = 1 to s~items; say '  'i '['s[i]']'; end
