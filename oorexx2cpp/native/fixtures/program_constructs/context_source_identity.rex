/* .CONTEXT~EXECUTABLE is the method or routine itself, found by any way, and still has its SOURCE. */
.t~new~m
call r
exit
::class t public
::method m
  e = .context~executable
  f = self~class~method('M')
  say (e == f) (f == e) (e = f) (e \== f) e~class~id e~source~items
  a = .array~of(e)
  say a~hasItem(f) (a~index(f)) e~package~name~right(4)
::routine r
  e = .context~executable
  f = .context~package~findRoutine('R')
  say (e == f) (f == e) e~class~id e~source~items
