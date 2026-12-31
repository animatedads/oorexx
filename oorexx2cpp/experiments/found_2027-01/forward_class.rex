/* cases: 1 2 3 4 5 6 7 */
parse arg n .
signal on syntax
select case n
 when 1 then say .prox~new~show(1, 2)
 when 2 then say .prox~new~args('ignored')
 when 3 then say .prox~new~arr
 when 4 then say .prox~new~cont(7)
 when 5 then say .up~new~show
 when 6 then say .prox~new~cls('z')
 when 7 then say .prox~new~show
end
exit
syntax: say condition("o")~code condition("o")~message "line" sigl; exit
::class real
::method show
  use arg a, b
  return 'show' a b arg() self~class~id
::method m class
  return 'class side' arg(1)
::class prox
::method init
  expose r
  r = .real~new
::method show
  expose r
  forward to (r)
::method args
  expose r
  forward to (r) message 'SHOW' arguments (.array~of('p', 'q'))
::method arr
  expose r
  forward to (r) message 'SHOW' array ('m', , 'n')
::method cont
  expose r
  forward to (r) message 'SHOW' continue
  say 'back with' result
  return 'done'
::method cls
  forward class (.real) message 'M' to (.real)
::class up subclass real
::method show
  forward class (super) array ('from up')
