/* cases: 1 2 3 4 5 6 7 8 */
parse arg n .
signal on syntax
select case n
 when 1 then do; a. = '-'; t = 'x y'; a.t = 1; T2 = 'X Y'; say a.t a.T2 a.['x y']; end
 when 2 then do; i = 1; j = 'b'; s.i.j = 'v'; say s.1.b s.i.j s.['1.b'] s.1.c; end
 when 3 then do; s. = 0; s.1 = 1; drop s.1; say s.1; drop s.; say s.1; end
 when 4 then do; a. = 'A'; a.1 = 1; b. = a.; b.2 = 2; say a.2 b.1 b.3; b. = 'new'; say a.1 b.1; end
 when 5 then do; s.3 = 'c'; s.1 = 'a'; say s.~items; do t over s.~allIndexes~sort; say t s.t; end; end
 when 6 then do; m.[1,2] = 'x'; say m.1.2 m.[1,2]; k = m.~allIndexes; say k[1]; end
 when 7 then do; say q.; say q.zz; k = 'lower'; say q.k; end
 when 8 then do; c. = .array~new; c.1~append(5); say c.2~items c.; end
end
exit
syntax: say condition("o")~code condition("o")~message "line" sigl
