/* RAISE and THROW ERROR / FAILURE with a signed number (feature request #892, trunk r13681): the code is written as
   CATCH writes it (THROW ERROR -3 is caught by CATCH ERROR -3); "-03" stays "-03", a plus sign is dropped; SIGNAL ON
   and CALL ON see the same RC. Claude (Opus 5.5), 2026-12-03. */
do
  throw error -3
catch c = error -3
  say 'throw error -3:' c~rc c~condition c~thrown
end
do
  throw failure -03 description 'neg'
catch c = failure -03
  say 'throw failure -03:' c~rc c~description
end
do
  throw error +7
catch c = error 7
  say 'throw error +7:' c~rc
end
do
  call raiser
catch c = error -12
  say 'raise error -12 from a routine:' c~rc c~thrown
end
do
  call failer
catch c = failure
  say 'raise failure -1:' c~rc
end
call on error name handler
call raiser
say 'after call on error, rc' rc
do
  throw error -2.50
catch c = error
  say 'throw error -2.50:' c~rc '('c~rc~length')'
end
do
  throw error (-3)
catch c = error -3
  say 'throw error (-3):' c~rc
end
exit
handler:
  say 'call on error handler: rc' rc condition('C')
  return
::routine raiser
  raise error -12
::routine failer
  raise failure -1 return 'r'
