/* DO name OVER every kind of source.   Claude (Opus 5.6), 2026-12-25. */
do x over 'abc'; say x; end
do x over '1' || '0a'x || '2'; say x; end
do x over 42; say x; end
do x over .mutablebuffer~new('l1' || '0a'x || 'l2'); say x; end
a = .array~of(1,,3); do x over a; say x; end
do x over .array~new; say 'never'; end
s.1 = 'a'; s.2 = 'b'; do x over s.; say x; end
do x over .mine~new; say x; end
do x over .array~of(3,1,2)~sort; say x; end
do x over .set~of('q'); say x; end
do x over .sparse~new; say x; end
g = .grows~new; do x over g; say x; if x < 4 then g~add(x + 1); end
b = .array~of(1, 2); do x over b; say x; b~append('late'); if b~items > 6 then leave; end; say b~items
do x over .suba~new; say x; end
do x over .sub2~of('u','v'); say x; end
do x over .asks~new; say x; end
do x over .directory~new~~put('v', 'k'); say x; end
do x over .queue~of('q1','q2'); say x; end
do x over .list~of('l1','l2'); say x; end
do i over .array~of(5,6) for 1; say i; end; do i over 'z' until 1; say i; end
do n = 1 to 6
  do
    select case n
      when 1 then do x over .object~new; say x; end
      when 2 then do x over .noarr~new; say x; end
      when 3 then do x over .nil; say x; end
      when 4 then do x over .nothing~new; say x; end
      when 5 then do; signal on nomethod; do x over .object~new; say x; end; end
      when 6 then do; signal on nostring; do x over .badask~new; say x; end; end
    end
  catch c = any
    say n c~condition c~code c~message c~position
  end
end
::class mine
::method makearray; return .array~of('m1', 'm2')
::class noarr
::method makearray; return 'zz'
::class nothing
::method makearray; x = 1
::class sparse
::method makearray; a = .array~new; a[2] = 'two'; a[4] = 'four'; a[9] = 9; a~remove(9); return a
::class grows
::method init; expose a; a = .array~of(1)
::method add; expose a; a~append(arg(1))
::method makearray; expose a; return a
::class suba subclass array
::method init; self~init:super; self[1] = 's1'; self[3] = 's3'
::method makearray; return .array~of('wrong')
::class sub2 subclass array
::class asks
::method request; return .array~of('asked', arg(1))
::class badask
::method request; return .nil
