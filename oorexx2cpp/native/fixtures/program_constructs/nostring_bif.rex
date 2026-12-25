/* NOSTRING of an object given to a built-in function: every string argument asks for its string.   Claude (Opus 5.6), 2026-12-25. */
o = .object~new; a = .array~of('x','yy'); s.='d'; s.1 = 'one'
call t 1; call t 2; call t 3; call t 4; call t 5; call t 6; call t 7; call t 8; call t 9; call t 10
do k = 11 to 40; call t k; end
exit
t: procedure expose o a s.
  use arg k
  signal on nostring
  r = '?'
  select case k
    when 1 then r = length(o)
    when 2 then r = translate(o)
    when 3 then r = substr(o, 1, 3)
    when 4 then r = pos('a', o)
    when 5 then r = pos(o, 'an Object')
    when 6 then r = word(o, 1)
    when 7 then r = words(o)
    when 8 then r = left(o, 2)
    when 9 then r = abbrev(o, 'an')
    when 10 then r = copies(o, 2)
    when 11 then r = datatype(o)
    when 12 then r = strip(o)
    when 13 then r = reverse(o)
    when 14 then r = c2x(o)
    when 15 then r = upper(o)
    when 16 then r = lower(o)
    when 17 then r = changestr('a', o, 'b')
    when 18 then r = countstr('a', o)
    when 19 then r = overlay(o, 'abc')
    when 20 then r = insert(o, 'abc')
    when 21 then r = verify(o, 'abc')
    when 22 then r = space(o)
    when 23 then r = wordpos(o, 'abc')
    when 24 then r = compare(o, 'abc')
    when 25 then r = value(o)
    when 26 then r = symbol(o)
    when 27 then r = max(1, o)
    when 28 then r = abs(o)
    when 29 then r = length(a)
    when 30 then r = s. || 'x'
    when 31 then r = 'x' || s.
    when 32 then r = s.~length
    when 33 then r = o || 'x'
    when 34 then r = 'x' || o
    when 35 then r = o 'x'
    when 36 then r = length(s.)
    when 37 then r = substr('abc', o)
    when 38 then r = xrange(o)
    when 39 then r = datatype('a', o)
    when 40 then r = delstr(o, 1, 1)
  end
  say k 'value' r
  return
nostring:
  c = condition('o')
  say k 'NOSTRING' (c~description) c~condition c~instruction (c~additional == .nil) c~position
  return
