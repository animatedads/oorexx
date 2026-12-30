/* objects as tails of compound variables: their string, asked for as anywhere (MAKESTRING, STRING, NOSTRING).   Claude (Opus 5.6), 2026-12-25. */
o = .object~new; s. = 'none'; s.o = 1; say s.o s.['an Object']
k = .named~new; s.k = 2; say s.k s.['make'] k~asked
c = .string; s.c = 3; say s.['The String class']; n = .nil; s.n = 4; say s.['The NIL object']
b = .mutablebuffer~new('buf'); s.b = 5; say s.['buf'] s.b
a = .array~of(1,2); s.a.o = 6; say s.a.o s.['an Array.an Object']
t. = 'deep'; x = t.; s.x = 7; say s.['deep']; u. = o; y = u.; s.y = 8; say s.['an Object']
i = 3; s.i.k = 9; say s.['3.make'] value('S.I.K') symbol('S.I.K') var('S.K')
drop s.k; say s.k
parse value 'p q' with s.o s.k; say s.o s.k
do s.o = 1 to 2; end; say s.['an Object']
e = .datetime~new(2020,1,2); s.e = 'day'; say s.e s.['2020-01-02T00:00:00.000000']
do n = 1 to 4
  do
    select case n
      when 1 then s.o = 1
      when 2 then say s.o
      when 3 then say s.i.o
      when 4 then drop s.o
    end
    say n 'no condition'
  catch c = nostring
    say n c~condition c~description c~position
  end
end
exit
::class named
::attribute asked
::method init; expose asked; asked = ''
::method objectName; expose asked; asked ||= 'O'; z. = 0; q = 'x'; z.q = 1; return 'my name'
::method string; expose asked; asked ||= 'S'; return 'string'
::method makeString; expose asked; asked ||= 'M'; return 'make'
