/* INSTRUCTION and PROPAGATED of trapped errors. Claude (Opus 5.6), 2026-12-27 */
do i = 1 to 13; call t i; end
do i = 1 to 13; call u i; end
exit
t: procedure; parse arg n
  signal on any name l
  select case n
    when 1 then x = 1 / 0
    when 2 then x = abs('x')
    when 3 then x = 'a'~substr('b')
    when 4 then x = .array~of(1)~foo
    when 5 then x = other(1)
    when 6 then x = inner(1)
    when 7 then interpret 'x = 1 / 0'
    when 8 then x = .t~m
    when 9 then x = .t~n
    when 10 then x = nosuchroutine(1)
    when 11 then call r2
    when 12 then x = .array~new(-1)
    otherwise x = .routine~new('r', 'return 1/0')~call
  end
l: c = condition('O'); say n c~condition c~code c~propagated c~instruction c~position; return
u: procedure; parse arg n
  do
  select case n
    when 1 then x = 1 / 0
    when 2 then x = abs('x')
    when 3 then x = 'a'~substr('b')
    when 4 then x = .array~of(1)~foo
    when 5 then x = other(1)
    when 6 then x = inner(1)
    when 7 then interpret 'x = 1 / 0'
    when 8 then x = .t~m
    when 9 then x = .t~n
    when 10 then x = nosuchroutine(1)
    when 11 then call r2
    when 12 then x = .array~new(-1)
    otherwise x = .routine~new('r', 'return 1/0')~call
  end
  catch c = any; say 'c' n c~condition c~code c~propagated c~instruction c~position
  end
  return
inner: return 1 / 0
r2: raise syntax 93.900 array('x') return
::routine other; return 1 / 0
::class t
::method m class; return 1 / 0
::method n class; raise syntax 93.900 array('n')
