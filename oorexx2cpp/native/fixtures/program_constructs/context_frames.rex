/* STACKFRAMES of conditions and contexts: type, name, line, target, arguments, one a run. Claude (Opus 5.6), 2026-12-30 */
parse arg n .
e = ''; o = .t~new
call on user u name onU
signal on syntax
select case n
  when 1 then x = o~deep(2)
  when 2 then x = .t~cls('a',,'c')
  when 3 then interpret e'x = o~deep(1)'
  when 4 then call sub 1, 2
  when 5 then call show .context~stackframes, 'main'
  when 6 then call sub2 'z'
  when 7 then do; c = .context; call ctxOf c; end
  when 8 then do; x = o~keep; signal on syntax name gone; say x~digits; end
  when 9 then do; a = .array~of(3, 1, 2); a~sortWith(.cmp~new); end
  when 10 then do; x = 1; do x = 1 to 2; o~raises; end; end
  when 11 then do; f = .context~stackframes[1]; say f f~class f~isA(.StackFrame) f~isA(.Object) f~isA(.String) f~defaultName; say f~executable~class f~context == .nil; end
  when 12 then do; c = .context; d = .context; say (c == d) c~isA(.RexxContext) c~class; numeric digits 20; say c~digits; signal on syntax name gone; c~copy; end
  when 13 then do; c = .context; say c~args~size c~args[1] c~variables~hasIndex('N') c~executable~class c~package~name == .context~package~name; end
  when 14 then do; call ext1 .context; end
end
exit
sub: procedure
  use arg a, b
  x = 1 / 0
  return
sub2: call show .context~stackframes, 'sub2'; return
ctxOf: use arg other; call show other~stackframes, 'other'; say other~line .context~line other~name .context~name; return
onU: call show condition('o')~stackframes, 'onU'; return
gone: say condition('o')~code condition('o')~message; exit
syntax: call show condition('o')~stackframes, condition('o')~code; exit
show: procedure
  use arg list, what
  say what list~items list~class
  do f over list
    say '  'f~type f~name f~line '['f~traceLine']' f~string == f~traceLine f~target~class f~arguments~items f~arguments~size
    do a over f~arguments~allIndexes; say '    'a f~arguments[a]; end
  end
  return
::routine ext1
  use arg c
  say c~digits c~line c~name
  interpret 'say c~line .context~line'
::class cmp
::method compare
  use arg a, b
  if a = 1 | b = 1 then x = 'abc'~nosuch
  return a - b
::class t
::method deep
  use arg n
  if n = 0 then return 1 / 0
  return self~deep(n - 1)
::method cls class
  use arg a, , c
  x = substr(a, 0)
::method keep
  return .context
::method raises
  raise user u description 'x' return 1
