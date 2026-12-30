/* NOSTRING taken by CATCH clauses and by SAY, PARSE and the operators of compiled instances (was: SIGNAL ON only, and
   not in those). Not yet: an object as an argument of a built-in function.   Claude (Opus 5.6), 2026-12-24. */
parse arg k
do
  select case k
    when 1 then x = '1' + .nil
    when 2 then x = .object~new || 'a'
    when 3 then say .object~new
    when 4 then x = .r~new || 'b'
    when 5 then do; do; x = .r~new || 'b'; catch c = nostring; say 5 c~condition c~description c~position c~additional~class; end; end
    when 6 then call sub
    when 7 then parse value .object~new with a b
    when 10 then do; do; .r~new~q; catch c = nomethod; say 'wrong' c~description; end; say 10; end
    when 11 then do; do; if .object~new = 'a' then nop; catch c = nostring; say 11 c~description; end; say 'end'; end
    when 12 then do; signal on nomethod name t; x = .object~new || 'a'; say x; end
    when 13 then do; signal on nostring name t; x = .object~new || 'a'; say x; end
    when 14 then do; signal on any name t; x = .object~new || 'a'; say x; end
  end
catch c = any
  say k c~condition c~position c~description
  do l over c~traceback; say l; end
end
exit
t: say condition('c') condition('d') condition('o')~position; exit
sub: x = .object~new || 'z'; say x; return
::class r
::method q
  x = self || 'a'
  say x
