/* cases: 1 2 3 4 5 6 7 8 */
parse arg n .
signal on syntax
k = 2; s.1 = 'one'; s.2 = 'two'; names = 's.k q'; q = 'queue'
select case n
 when 1 then do; interpret 'call viaint 5'; say s.2 s.1; end
 when 2 then do; call on user go name handler; call raiser; say s.2 q; end
 when 3 then do; call rec 3; say s.2; end
 when 4 then do; call outer; say s.2 s.1; end
 when 5 then do; call over; say s.2; end
 when 6 then do; call passed; say s.2 s.7; end
 when 7 then do; call nov; end
 when 8 then do; s.k = .array~of(1, 2); call objects; say s.2~items; end
end
say 'end' s.2
exit
syntax: say condition("o")~code condition("o")~message; exit
viaint: procedure expose k s.k
  arg a; s.k = a; s.1 = 'mine'; return
handler: procedure expose (names)
  s.2 = 'handled' q; q = 'hq'; return
raiser: raise user go description 'd' return
rec: procedure expose (names) k names
  arg d; if d = 0 then return; s.k = s.k || d; call rec d - 1; s.k = s.k || '<'; return
outer: procedure expose k s.k
  s.1 = 'outer1'; call innermost; say s.1 s.2; return
innermost: procedure expose s. k
  s.1 = 'in1'; s.k = 'in2'; return
over: procedure expose s.2
  s.5 = 'five'; do t over s.; say t s.t; end; say s.~allItems~items; s.2 = 'afterover'; say s.2; return
passed: procedure expose s.2
  s.7 = 'seven'; call change s.; say s.2 s.7; return
change: use arg x.
  x.2 = 'bypass'; x.7 = 'seven2'; drop x.9; return
nov: procedure expose z.1
  signal on novalue; say symbol('z.1') var('z.1'); say z.1; return
novalue: say 'nv' condition('d'); return
objects: procedure expose k s.k
  s.k~append(3); say s.2~items; s.2 = .array~of(9); return
