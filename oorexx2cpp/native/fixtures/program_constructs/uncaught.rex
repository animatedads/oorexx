/* Errors that nothing traps, in the main program: the line and the exit code. Claude (Opus 5.6), 2026-12-27 */
parse arg n .
say 'start'
call one n
exit 5
one: procedure
  arg n
  if n = 1 then
    x = 1 / 0
  if n = 2 then x = .t~new~bad
  if n = 3 then raise syntax 93.900 array('mine')
  if n = 4 then interpret 'x = "a"~foo'
  if n = 5 then throw syntax 93.900 array('thrown')
  if n = 6 then x = .t~new~nomethod
  if n = 7 then throw user mine
  if n = 8 then raise user other
  if n = 9 then exit 9
  if n = 10 then x = nosuchroutine(1)
  if n = 11 then interpret 'x ='
  return
::class t
::method bad
  return self~deeper + 1
::method deeper
  return 'abc' + 1
