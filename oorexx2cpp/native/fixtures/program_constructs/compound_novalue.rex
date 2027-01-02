/* cases: 1 2 3 4 5 6 7 8 9 10 11 */
parse arg n .
t.1 = 'x'; i = 9; z.a = 1
if n = 1 then call a
if n = 2 then call b
if n = 3 then call c
if n = 4 then call d
if n = 5 then call e
if n = 6 then call f
if n = 7 then call g t.
if n = 8 then call h
if n = 9 then call k
if n = 10 then call m
if n = 11 then call o
exit
a: signal on novalue
  say t.9; return
b: signal on novalue
  say t.i; return
c: signal on novalue
  say z.b; return
d: signal on novalue
  drop t.1; say t.1; return
novalue: say 'nv' condition('d'); return
e: signal on novalue
  q. = .stem~new('NAMED.'); say symbol('q.3') var('q.3'); say q.3; return
f: signal on novalue
  w. = 'dd'; drop w.5; say w.4; x = w.5 + 1; return
g: use arg st.
  signal on novalue
  if st.1 = 'x' then say 'ok' st.1; if st.77 = 1 then nop; return
h: signal on any name novalue
  e = ''; do i over t.; say i; end; say t.['zz']; say t.e; return
k: signal on novalue
  call passes t.; say symbol('t.1') symbol('t.9') t.1; say t.i.i; return
passes: use arg p.; say p.~allIndexes~items; return
m: w. = 'dd'; call passes w.; w.1 = 2; say w.~at(1); drop w.5; say symbol('w.5') symbol('w.6') w.5 w.6; return
o: w. = 'dd'; w.1 = 1; drop w.5; call passes w.; say symbol('w.5') symbol('w.6') w.5 w.6 w.~hasIndex(5) w.~items; w.5 = 'back'; say w.5; return
