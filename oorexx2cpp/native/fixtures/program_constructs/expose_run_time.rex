/* cases: 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 */
parse arg n .
signal on syntax
k = 2; j = 'B'; s. = 'dflt'; s.1 = 'one'; s.2 = 'two'; s.b = 'bee'; t.2.b = 'deep'; u. = 0
select case n
 when 1 then do; call p1; say s.2 s.1 k s.9; end
 when 2 then do; list = 'k j s.k t.'; call p2; say s.2 k j t.2.b t.7 list; end
 when 3 then do; call p3; say s.1 s.2 s.~items; end
 when 4 then do; call p4; say t.2.b t.2.c; end
 when 5 then do; do i = 1 to 3; call p5 i; end; say u.1 u.2 u.3 u.4; end
 when 6 then do; call p6 3; say s.2; end
 when 7 then do; call p7; say s.9 symbol('s.9') s.~hasIndex(9) s.~hasIndex(8); end
 when 8 then do; call p8; say s.2 symbol('s.2'); end
 when 9 then do; list = 'k 1bad'; call p9; end
 when 10 then do; list = 'k .bad'; call p9; end
 when 11 then do; list = 'k b-d'; call p9; end
 when 12 then do; list = ''; call p9; say 'ok'; drop (list); list = 'k 9'; drop (list); end
 when 13 then do; call p13; say s.2 s.1; end
 when 14 then do; say f14(5) s.2; end
 when 15 then do; call p15; say s.2 s.1 s.9; end
 when 16 then do; call p16; say s.2 v.2; end
end
exit
syntax: say condition("o")~code condition("o")~message; exit
p1: procedure expose k s.k
  say s.k s.1 s.2; s.2 = 'changed'; s.1 = 'local'; return
p2: procedure expose (list)
  say k j s.2 s.1 t.2.b; k = 5; j = 'C'; s.2 = 'L2'; t.7 = 'new'; list = 'gone'; return
p3: procedure expose s.1 s.k
  say s.1 s.2 s.3 s.~items; s. = 'reset'; say s.1 s.5; s.1 = 'x'; return
p4: procedure expose k j t.k.j
  say t.k.j; t.k.j = 'D'; t.2.c = 'no'; return
p5: procedure expose i u.i
  do 4; u.i = u.i + i; end; u.4 = 99; return
p6: procedure expose k s.k
  arg d; s.k = s.k || d; if d > 0 then call p6 d - 1; say d s.2; return
p7: procedure expose s.9
  say s.9 symbol('s.9') symbol('s.8') s.8; return
p8: procedure expose s.2
  drop s.2; say s.2 symbol('s.2'); return
p9: procedure expose (list)
  say 'in' list; return
p13: procedure expose s. s.2
  s.2 = 'both'; s.1 = 'all'; return
f14: procedure expose s.2
  use arg a; s.2 = a + 1; s.3 = 1; x = 0; do i over s.; x = x + 1; end; return a * 2 x
p15: procedure expose s.2 s.9
  interpret 's.2 = "viaint"; s.1 = "loc"; s.9 = s.2 || 9'; say s.2 s.1 s.9; s.9 = 'after'; return
p16: procedure expose k s.k v.k
  parse value 'aa bb' with s.k v.k .; s.3 = 1; say s.2 v.2; return
