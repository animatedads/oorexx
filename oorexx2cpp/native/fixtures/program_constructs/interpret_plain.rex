/* INTERPRETs of plain strings: one level in the interpreter, the variables by three calls (rx::interpretPlainly), and the
   strings that look plain but are not. Each through a routine, so that no loop is rolled. Claude (Opus 5.6), 2026-12-27 */
a = 1; b = 'two'; s. = 'def'; s.1 = 'one'; l = .array~of(3, 4); result = 'res'
strings = .array~of('a = a + 1', 'a += 5; b ||= "x"', 's.a = b; s.new = 7', 'say s.1 s.zz s.7', 'x = l[1] + l~items', 'l[3] = "third"', 'l~append(9)', -
  'l~~append(10)~append(11)', 'say result', 'y = result', 'result = 5', 'nosuch = 3', 'say nosuch.', 'q.1 = 5; say q.1 q.2', 'if a > 3 then b = "big"; else b = "small"', -
  'do k = 1 to 3; if k = 2 then iterate; say k; end', 'do forever; leave; end', 'select; when a = 1 then z = 1; otherwise z = 2; end', 'parse var b c1 2 c2', -
  'parse upper value "x y" with d1 d2', 'parse value 5 6 with e1 e2 .', 'push "p"; queue "q"', 'nop', '', ' ', ';;', 'say "a" ";" "b"', "say 'it''s'", 'say ''x''"y"', -
  'say 1 / 3; numeric = 5', 'then = 5; say then', 'say = 4; say say', 'if = 1; if if then say "if"', 'x == 5', 'say (1 + 2) * 3', 'x = "41"x; say x', 'say 1e2 + .5', -
  'say .nil .array', 's.7.3 = "deep"; say s.7.3', 'x = a b; y = a||b', 'say max(1, 2) copies("ab", 2)', 'x = "ab"~length + 1', 'x = l~items~length', 'say digits() fuzz() form()', -
  'b = b"!"; b = b || "?"', 'a **= 2', 'a //= 7', 'x = \1; x = \(1 = 2)', 'x = 1 & 0 | 1 && 1', 'l~at(1)~length', 'l[1]', 'x = .rs', 'say -a', 'z = -a - 1', 'x = l~at(1) l~at(2)', -
  'say a -- a comment', 'say a /* another */', 'say a, b', 'a = 1, 2', 'parse arg w; say w', 'say arg(1)', 'rc = 4; say rc', 'say sigl', 'l~items "echo"', 'x = l~nosuch')
nums = 0
do i = 1 to strings~items; call one strings[i], i; end
say a b c1 c2 d1 d2 e1 e2 x y z k q.1 s.1 s.2 s.new l~toString(, ' ') queued()
do while queued() > 0; parse pull line; say line; end
/* errors, their lines and tracebacks; variables assigned before them */
do i = 1 to 9
  call err word('zero abs nomsg syntax end novar argnum paren undef', i)
end
/* settings of the level */
numeric digits 5; interpret 'say 2 / 3'; numeric fuzz 1; interpret 'say (1.0000 = 1.00001) fuzz()'; numeric form engineering; interpret 'say 1e10 / 3 form()'
numeric digits 9; numeric fuzz 0; numeric form
/* conditions the level traps */
call trap 'novalue', 'y = unset + 1'; call trap 'nomethod', 'x = "a"~foo'; call trap 'nostring', 'say l "a"'; call trap 'lostdigits', 'x = 12345678901 + 1'; call trap 'any', 'x = 1 / 0'
call trap 'syntax', 'x = 5; y = x~foo'; call trap 'notready', 'x = linein("/no/such/file")'
/* catch, finally, nested, recursive */
do 2; interpret 'x = 5'; x = nothing(x); catch syntax; say 'c'; finally; interpret 'say "finally" x'; end
do; interpret 'x = 7; x = 1 / 0'; catch syntax; say 'caught' x sigl condition('O')~position; end
do 1; do; interpret 'y = 8; x = 1 / 0'; finally; interpret 'say "fin" y'; end; catch syntax; say "out"; end
say fact(6) proc() .t~new~go(3)
interpret 'interpret "x = 12"; say x'; interpret 'x = fact(3); say x'; interpret 'x = other(4); say x'
signal on syntax name last
interpret 'u = 1; v = u~bar'
last: say 'last' u symbol('V') sigl rc condition('O')~message; do t over condition('O')~traceback; say t; end
exit
one: parse arg str, nr
  signal on syntax name oneError
  interpret str
  nums += 1
  return
oneError: say 'error in' nr':' str '-' condition('O')~code sigl; return
err: parse arg what
  signal on syntax name errError
  v = 'before'
  select case what
    when 'zero' then interpret 'v = "z"; v = 1 / 0'
    when 'abs' then interpret 'v = "z"; v = abs("x")'
    when 'nomsg' then
      interpret 'v = "z"; v = v~nosuch'
    when 'syntax' then interpret 'v = = 5'
    when 'end' then interpret 'do i = 1'
    when 'novar' then interpret 'v = novar.; v = novar + 1'
    when 'argnum' then do; interpret 'v = length(1, 2, 3)'; end
    when 'paren' then do 1; interpret 'v = (1'; end
    otherwise interpret 'v = ''abc'
  end
  return
errError: say what v rc sigl condition('O')~code condition('O')~position condition('O')~message
  do t over condition('O')~traceback; say '  'strip(t); end
  return
trap: procedure expose l
  parse arg cond, str
  select case cond
    when 'novalue' then signal on novalue name trapped
    when 'nomethod' then signal on nomethod name trapped
    when 'nostring' then signal on nostring name trapped
    when 'lostdigits' then signal on lostdigits name trapped
    when 'any' then signal on any name trapped
    when 'notready' then signal on notready name trapped
    otherwise signal on syntax name trapped
  end
  interpret str
  say cond 'not raised' x symbol('Y')
  return
trapped: say 'trapped' condition('C') sigl condition('D') condition('I'); return
nothing: return arg(1)~nosuch
fact: procedure; parse arg n; interpret 'm = n - 1'; if m < 1 then return 1; return n * fact(m)
proc: procedure expose a b; interpret 'a = "exposed"; hidden = 2'; return a hidden
::routine other
  parse arg n
  interpret 'n = n * 2'
  if n < 100 then return other(n)
  return n
::class t
::method init; expose v s.; v = 'attr'; s. = 0
::method go; expose v s.
  use arg n
  interpret 'v = v || n; s.n = v'
  interpret 'n = self~helper(n)'
  interpret 'self~priv'
  return v s.3 s.4 n
::method helper; return arg(1) * 2
::method priv private; expose v; interpret 'v = v"p"'
