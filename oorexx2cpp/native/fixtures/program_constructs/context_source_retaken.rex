call list .context~executable~source,'a'
call list .context~executable~source,'b'
call list .context~executable~source,'c'



::routine list
  use arg s, name
  say name s~items s~size
  do i = 1 to s~size; say '  'i '['s[i]']'; end
