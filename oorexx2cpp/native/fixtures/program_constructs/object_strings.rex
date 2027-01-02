/* cases: 1 2 3 4 5 6 7 8 9 10 */
parse arg n .
signal on syntax
u = .u~new; s = .s~new; m = .m~new; q = .q~new
select case n
 when 1 then do; say u; say 'x' u; say u || '!'; say length(u) left(u, 3); end
 when 2 then do; say s; say 'x' s; say s || '!'; say length(s) left(s, 3); end
 when 3 then do; say m; say 'x' m; say m || '!'; say length(m) left(m, 3); end
 when 4 then do; say q; say 'x' q; end
 when 5 then do; parse var u a b; say a b; a. = 0; a.u = 1; say a.u; x = (u == 'an U'); say x; end
 when 6 then do; parse var s a b; say a b; a. = 0; a.s = 1; say a.s; end
 when 7 then do; do v over u; say v; end; end
 when 8 then call ns
 when 9 then do; say .array~of(u, s)~toString(,','); say .sub~new; say .sub~new~show; end
 when 10 then do; say u + 1; end
end
exit
ns: signal on nostring
  say s
nostring: say 'NS' condition('d'); return
syntax: say condition("o")~code condition("o")~message; exit
::class u
::method unknown
  use arg name, args
  say '(unknown' name')'
  return 'unk' name
::class s
::method string
  say '(string)'
  return 'from-string'
::class m
::method makestring
  say '(makestring)'
  return 'from-make'
::class q
::method request
  use arg w
  say '(request' w')'
  return 'from-request'
::class sub subclass s
::method show
  say self
  return 'shown'
