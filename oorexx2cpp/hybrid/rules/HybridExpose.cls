/* EXPOSE authorises read/write sharing with the object's fields. */
::class RxHybridExpose public
::method accepts
  use arg ctx
  return ctx~stream~is('EXPOSE')
::method emit
  use arg ctx
  s = ctx~stream
  s~expect('EXPOSE')
  if ctx~current~seenStatement then s~fail('EXPOSE must precede executable instructions')
  if s~peek~kind \= 'IDENT' & \s~is('(') then s~fail('EXPOSE needs variable names')
  do while s~peek~kind == 'IDENT' | s~is('(')
    if s~accept('(') then do
      if s~peek~kind \= 'IDENT' then s~fail('EXPOSE (name) requires a variable name')
      ctx~current~addExpose('(' || s~next~text)
      s~expect(')')
    end
    else ctx~current~addExpose(s~next~text)
  end
  if value('RX2CPP_HOST_API', , 'ENVIRONMENT') == '' & .RxExposeNames~dynamic(ctx~current~exposeNames) then
    s~fail('EXPOSE of a compound variable or a (list) needs the native library lane')
  s~separator
::requires 'hybrid/rules/ExposeNames.cls'
