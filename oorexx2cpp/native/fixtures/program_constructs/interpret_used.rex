/* INTERPRET gives the string only the variables it names (interpretUsedSymbols), and all of them when it can reach
   others (CALL, SIGNAL, INTERPRET, DROP, VALUE, SYMBOL, .CONTEXT, a function that is not a built-in or is a label of
   the program). Each case compares with the interpreter; one case per argument. Claude (Opus 5.5), 2026-12-11. */
parse arg case
a = 1; b = 2; c = 3; x = 10; y = 20; str = 'abcdef'; i = 1; j = 2; k = 3
s.1 = 5; s.2.3 = 'old'
select case case
  when 'A' then do
    interpret 'x = x + y; fresh = "new"'
    say 'A' a b c x y str fresh symbol('FRESH')
  end
  when 'B' then do
    interpret 's.i = s.i + 1; s.j.k = "v" || s.j.k; t. = 0; t.k = 7'
    say 'B' s.1 s.2.3 t.9 t.3 symbol('T.')
  end
  when 'C' then do
    interpret 'z = value("Y") + value("A")'
    interpret 'say symbol("B") symbol("UNSET")'
    interpret 'say .context~variables~hasIndex("STR")'
    say 'C' z
  end
  when 'D' then do
    code = "w = str~substr(2, 3) || str~'LEFT'(2) || length(str) || '41'x /* call value( */ -- symbol("
    interpret code
    say 'D' w "value(y) call"
  end
  when 'E' then do
    interpret 'address system "exit 3"'
    say 'E rc' rc
  end
  when 'F' then do
    interpret "interpret 'u = a + b'"
    say 'F' u
  end
  when 'G' then do
    interpret 'v = twice(4) reverse("abc") x'
    say 'G' v x
  end
  when 'H' then do
    interpret 'n = 1e+2 + s.1 + 2E-1; m = s..1'
    say 'H' n m
  end
  when 'I' then do
    interpret 'drop x y'
    say 'I' symbol('X') symbol('Y') a
  end
  when 'J' then do
    call wide
    say 'J' result
  end
  when 'K' then do
    rc = 'kept'; result = 'r'
    interpret 'q = a'
    say 'K' rc result q
  end
  otherwise say 'case?' case
end
exit 0

twice: x = x + 1; return arg(1) * 2
reverse: return 'label'

wide: procedure
  p1 = 1; p2 = 2; p3 = 3; p4 = 4; p5 = 5; p6 = 6; p7 = 7; p8 = 8
  q. = 'q'; q.1 = 'one'
  interpret 'p3 = p3 * 10; q.p1 = q.p1 || "!"'
  return p1 p2 p3 p4 p5 p6 p7 p8 q.1 q.2
