/* Loops of INTERPRETs: they run in the interpreter as a whole (rules/LoopRoll.cls, rx::rollLoop), and go on in compiled
   code at the very clause when a string cannot run there. Architecture: Tom Dyer; Claude (Opus 5.6), 2026-12-26 */
/* the loop forms, and the control variable after them */
do i = 1 to 3; interpret 'a.i = i * 2'; end; say i a.1 a.2 a.3
do i = 10 to 1 by -4; interpret 'say "down" i'; end i; say i
do i = 1.5 by 0.5 for 3; interpret 'say "half" i'; end; say i
do i = 5 to 1; interpret 'say "never"'; end; say i
do i = 1 for 0; interpret 'say "never"'; end; say i
do i = 1 for 1; interpret 'say "once" i'; end; say i
do 3; interpret 'call charout , "."'; end; say
n = 0; do forever; interpret 'n = n + 1'; if n > 4 then leave; end; say n
n = 0; do while n < 3; interpret 'n = n + 1'; end; say n
n = 0; do until n >= 3; interpret 'n = n + 1'; end; say n
do i = 1 to 10 while a.1 < 9; interpret 'a.1 = a.1 + i'; end; say i a.1
do i = 1 to 10 until i = 4; interpret 'z = i'; end; say i z
do i = 1 to 3; interpret 'i = i + 1'; say 'in' i; end; say i
do i = 1 to 6
  if i // 2 then iterate
  interpret 'say "even"' i
  if i = 4 then leave i
end
say 'after leave' i
do i = 1 to 2
  do j = 1 to 3
    if j = 2 then iterate j
    interpret 'say i j'
  end
end
say i j
/* clauses of the body, on several lines */
total = 0; list = .array~new; s. = 'none'
do i = 1 to 4
  x = i * 10; x += 1
  parse value x 'tail' with first rest
  interpret 's.'i '= x'     /* a computed name */
  list~append(s.i)
  list[i] = list[i] + 0
  if i > 2 then
    total = total + first
  else
    total = total - 1
  nop; say i':' x rest,
    total
end
say total list~toString(, ' ') s.4 s.5
/* strings that cannot run there: the pass goes on in compiled code, once evaluated */
evals = 0
do i = 1 to 5
  say 'pass' i
  interpret stringOf(i)
  say 'rest of' i
end
say 'evals' evals
strings = .array~of('x = 1', 'say "two" x', 'call sub1 i', 'x = fun1(x) + 1', 'say "five" x', 'trace o', 'say "seven"')
do i = 1 to 7
  interpret strings[i]
  interpret 'y = x' || i
end
say x y
do i = 1 to 4
  interpret 'if i = 3 then call sub1 "third"; else say "plain" i'
end
do i = 1 to 3; interpret 'do k = 1 to 2; if k = 2 then leave; say i k; end'; end
do i = 1 to 3; interpret 'interpret "say ''nested''" i'; end
do i = 1 to 3; interpret 'drop s.'; end; say s.1
do i = 1 to 2; interpret 'numeric digits' (i + 4); say 1 / 3; end; say digits() 2 / 3; numeric digits 9
do i = 1 to 2; interpret 'address system "echo cmd" i'; say address(); end
do i = 1 to 2; interpret 'address value "sh"; "exit" i'; say rc; end
do i = 1 to 3; interpret value('i') 'min= 0'; end; say 'command' rc
do i = 1 to 2; interpret ''; interpret ' '; interpret 'nop;;nop'; end
/* many variables and names only known at run time */
do i = 1 to 300; interpret 'v'i '=' i; end
sum = 0; do i = 1 to 300; interpret 'sum = sum + v'i; end; say sum v300
do i = 1 to 3; interpret 'new'i '= symbol("new'i'")'; end; say new1 new2 symbol('NEW3')
do i = 1 to 2; interpret 'drop v'i; end; say v1 v2 v3
/* streams, clock and seed belong to the program */
f = '/tmp/rx2cpp_roll_test.txt'; call sysfiledelete f
do i = 1 to 3; interpret 'call lineout f, "line" i'; end; call lineout f
do i = 1 to 4; interpret 'say linein(f) lines(f)'; end; call stream f, 'c', 'close'; call sysfiledelete f
b1 = random(1, 1000, 7); b2 = random(1, 1000); b3 = random(1, 1000)
c1 = random(1, 1000, 7); do i = 2 to 3; interpret 'c'i '= random(1, 1000)'; end; say (b2 == c2) (b3 == c3)
/* traps */
call traps 1; call traps 2; call traps 3; call traps 4; call traps 5; call traps 6; call traps 7
/* procedures, exposed variables, stems, arguments */
e1 = 'exposed'; st.a = 1; st.b = 2
call proc 'arg one', , 'arg three'
say e1 st.a st.c
/* methods: SELF, object variables */
o = .thing~new; o~run(4); say o~count; o~leaves; say o~early(3)
/* the ways out */
say ways('RETURN 5'); call ways 'return'; say symbol('RESULT'); say ways('signal away'); say ways('leave'); say ways('iterate')
say ways('x = 1 +'); say ways('say 1/0'); say ways('say "ok"')
exit
stringOf: evals += 1; return .array~of('say "one"', 'call sub1 2', 'x = fun1(3)', 'say "four" x', 'do; nop; end')[arg(1)]
sub1: say 'sub1' arg(1) sigl; return
fun1: say 'fun1' sigl; return arg(1) * 10
traps: procedure
  use arg which
  select case which
    when 1 then do
      signal on syntax name caught
      do i = 1 to 3
        say 'traps' i

        interpret 'x =' i '/ (3 - i)'
      end
    end
    when 2 then do
      signal on novalue name caught
      do i = 1 to 3
        interpret 'x = i'
        if i = 2 then
          x = unknown
        interpret 'x = i'
      end
    end
    when 3 then do
      signal on novalue name caught
      do i = 1 to 3; interpret 'x = other'i; end
    end
    when 4 then do
      do i = 1 to 3
        do; interpret 'x = 1 / (i - 2)'; say 'fine' i x
        catch syntax; say 'catch' i condition('O')~code sigl; end
      end
      return
    end
    when 5 then do
      call on error name erred
      do i = 1 to 3; interpret '"exit" i - 1'; say 'rc' rc; end
      return
    end
    when 6 then do
      signal on syntax name caught
      do i = 1 to 3
        interpret 'x = i'
        x = x~nomessage(i)
      end
    end
    otherwise do
      signal on syntax name caught
      do i = 1 to 3 while x7(i); interpret 'x = i'; end
      do i = 1 to 'abc' - 1; interpret 'x = i'; end
    end
  end
  return
x7: return arg(1) < 2
erred: say 'erred' rc sigl; return
caught:
  c = condition('O')
  say 'caught' c~condition sigl c~position c~description i
  do l over c~traceback; say l; end
  return
proc: procedure expose e1 st.
  do i = 1 to 3
    interpret 'say arg('i', "E") arg('i')'
    interpret 'e1 = e1 || i; st.c = i'
    interpret 'hidden = i'
  end
  say hidden symbol('EVALS')
  return
ways:
  parse arg way
  signal on syntax name wayError
  do i = 1 to 3
    x = 'at' i
    if i = 2 then s1 = way
    else s1 = 'nop'
    interpret s1
    y = x
  end
  return 'through' i y
away: return 'away' i sigl
wayError: return 'error' condition('O')~code sigl i condition('O')~position
::class thing
::attribute count
::method init
  expose count data.
  count = 0; data. = 'd'
::method run
  expose count data.
  use arg n
  do i = 1 to n
    interpret 'count = count + i; data.i = self~class~id'
    interpret 'say self~name(i)'
  end
  say data.1 data.9
::method name
  return 'name' arg(1)
::method leaves
  expose count
  do forever
    interpret 'count -= 1'
    if count < 5 then leave
  end
  say count
::method early
  use arg limit
  do i = 1 to 10
    interpret 'if i = limit then return "early" i'
  end
  return 'late'
