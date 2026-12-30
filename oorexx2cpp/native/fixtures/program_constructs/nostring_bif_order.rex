/* the order in which a built-in asks, CATCH clauses, an object that has a string, errors before NOSTRING, ANY.   Claude (Opus 5.6), 2026-12-25. */
o = .object~new; m = .makes~new; c = .counts~new
do; r = length(o); catch x = nostring; say 1 x~description x~position; end
do; r = substr('abc', 'q', o); catch x = any; say 2 x~condition x~code; end
do; r = substr(o, 'q'); catch x = any; say 3 x~condition x~code; end
do; r = pos(c, o); catch x = any; say 4 x~condition c~n; end
do; say length(m) translate(m) center(m, 9, '*'); catch x = any; say 5 x~condition; end
numeric digits 4
do; say max(m~class~defaultName~length, 7) datatype(o) trunc(o); catch x = nostring; say 6 x~description; end
signal on nostring name t1; say length(o); t1: say 7 condition('d')
signal on any name t2; say left(o, 2); t2: say 8 condition('c') condition('d')
signal off any; signal off nostring; say length(o) left(o, 5)
o1 = .object~new; v = 'abc'; q = .named~new
say value(q) symbol(q) var(q)
do; say value(q); catch x = nostring; say 9 x~description; end
do; say date('S', o); catch x = nostring; say 10 x~description; end
do; say linein(o); catch x = nostring; say 11 x~description; end
do; say arg(1, o); catch x = nostring; say 12 x~description; end
do; say random(1, o); catch x = nostring; say 13 x~description; end
do; say errortext(o); catch x = nostring; say 14 x~description; end
do; call length o; say result; catch x = nostring; say 15 x~description; end
do; say time('N', o); catch x = nostring; say 16 x~description; end
do; s. = o; x1 = s. 'z'; catch x = nostring; say 17 x~description; end
do; say arg(o); catch x = nostring; say 18 x~description; end
do; say arg(m); catch x = any; say 19 x~condition x~code x~message; end
do; say arg(0, o); catch x = any; say 20 x~condition x~code; end
s.=.object~new; say s.~string~class s.~string (s. || 'x')
t.=.array~of(1,2); say t.~string~class (t. || 'x') length(t.)
u.=.k~new;  say (u. || 'x') length(u.) u.~string
v.=s.; say (v. || 'x') (v. 'x'); w.=.mutablebuffer~new('buf'); say (w. || 'x') length(w.)
do; say (t. || 'x'); catch c=nostring; say 'NS' c~description c~additional~class; end
do; say (u. 'x'); catch c=nostring; say 'NS' c~description; end
do; say (v. || 'x'); catch c=nostring; say 'NS' c~description c~additional~class; end
exit
::class k
::method string; return 'str'
::method makestring; return 'made'
::class makes
::method makeString; return 'made'
::class counts
::attribute n
::method init; expose n; n = 0
::method makeString; expose n; n += 1; return 'x'
::class named
::method string; return 'V'
