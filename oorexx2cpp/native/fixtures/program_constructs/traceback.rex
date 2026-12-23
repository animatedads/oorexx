/* The TRACEBACK and POSITION of errors in compiled code: the clauses that ran, as the interpreter shows them.
   A an expression   B a built-in function   C internal routines   D methods calling methods   E a compiled COMPARE called by
   the interpreter's sortWith   F a routine that calls itself, trapped in it   G INTERPRET   H indentation in DO, IF,
   SELECT, OTHERWISE   I a loop ended by its own test (one less after a second pass), nested, LEAVE, ITERATE   J after
   SIGNAL   K a continued clause, comments, several clauses on a line   L deeper than 20 levels   M CATCH and FINALLY
   N RAISE in an internal routine, a method, a routine   O THROW   P a condition object passed on (RAISE PROPAGATE)
   Q an unknown method, an unknown routine   R a method's own trap   S WHILE, UNTIL, WHEN   T NOVALUE as an error
   U RAISE HALT and NOMETHOD that become errors, past FINALLY clauses
   Claude (Opus 5.6), 2026-12-23. */
parse arg k
do
  select case k
    when 'A' then x = 1 + 'a'
    when 'B' then x = substr('abc', 0)
    when 'C' then call inner 2
    when 'D' then .r~new~outer
    when 'E' then .array~of(3, 1, 2)~sortWith(.cmp~new)
    when 'F' then say 'F' ext(2)
    when 'G' then call strings
    when 'H' then do n = 1 to 4
      call shapes n
    end
    when 'I' then do n = 1 to 6
      call loops n
    end
    when 'J' then call jump
    when 'K' then call texts
    when 'L' then call deep 12
    when 'M' then call blocks
    when 'N' then do
      do; call raiser 1; catch c = any; call show 'N1', c; end
      do; .r~new~raiser; catch c = any; call show 'N2', c; end
      do; call raising; catch c = any; call show 'N3', c; end
    end
    when 'O' then do
      do; call thrower; catch c = any; call show 'O1', c; end
      do; .r~new~thrower; catch c = any; call show 'O2', c; end
    end
    when 'P' then do; .r~new~passing; catch c = syntax; call show 'P', c; end
    when 'P2' then call passer      /* RAISE PROPAGATE in an internal routine: for the top level only */
    when 'Q' then do
      do; 'abc'~nosuch; catch c = syntax; call show 'Q1', c; end
      do; call nosuchroutine; catch c = any; call show 'Q2', c; end
      do; .r~new~nosuch; catch c = syntax; call show 'Q3', c; end
    end
    when 'R' then say 'R' .r~new~trapping
    when 'S' then do n = 1 to 4
      call tests n
    end
    when 'T' then call novalues
    when 'U' then do
      do; call halting; catch c = syntax; call show 'U1', c; end
      do; .r~new~halting; catch c = syntax; call show 'U2', c; end
      do; call finals; catch c = syntax; call show 'U3', c; end
      do; .r~new~nometh; catch c = syntax; call show 'U4', c; end
    end
    otherwise say 'case?'
  end
catch c = syntax
  call show k, c
end
say 'end' k
exit

show: procedure
  use arg id, c
  say id c~condition c~code 'at' c~position
  do l over c~traceback
    say id '['l']'
  end
  return

inner: procedure
  use arg n
  if n > 0 then
    call inner n - 1
  else do i = 1 to 1
    say right('a', 'b')
  end
  return

shapes: procedure
  use arg n
  do
    if n = 1 then do
      do 1
        x = n + 'a'
      end
    end
    else if n = 2 then x = n + 'b'
    else select
      when n = 3 then
        x = n + 'c'
      otherwise
        nop
        x = n + 'd'
    end
  catch c = syntax
    call show 'H'n, c
  end
  return

loops: procedure
  use arg n
  do
    if n = 1 then do
      do i = 1 to 3; nop; end
      x = 1 + 'a'
    end
    if n = 2 then do
      do i = 1 to 1; nop; end
      x = 1 + 'b'
    end
    if n = 3 then do
      do i = 1 to 3; if i = 2 then leave; end
      x = 1 + 'c'
    end
    if n = 4 then do j = 1 to 2
      do i = 1 to 3; if i = 2 then iterate; end
      if j = 2 then x = 1 + 'd'
    end
    if n = 5 then do
      do i = 1 to 2; nop; end
      do i = 1 to 2; nop; end
      do label q
        do i = 1 to 2; nop; end
      end q
      call inner 0
    end
    if n = 6 then do
      do label q
        do i = 1 to 2; nop; end
        leave q
      end
      do i = 1 by 1 while i < 3; nop; end
      do until 1; nop; end
      x = 1 + 'f'
    end
  catch c = syntax
    call show 'I'n, c
  end
  return

jump: procedure
  signal on syntax name jumped
  do i = 1 to 3
    if i = 2 then do
      signal there
    end
  end
there:
  do 1
    x = 1 + 'a'
  end
jumped:
  call show 'J', condition('O')
  signal on syntax name again
  do 1
    if 1 then x = 2 + 'b'
  end
again:
  call show 'J2', condition('O')
  return

texts: procedure
  do; x = 1; y = x + 'a'; z = 3; catch c = syntax; call show 'K1', c; end
  do
    x = 1 + ,   /* a comment */
      'a'   -- and a line comment
  catch c = syntax
    call show 'K2', c
  end
  do
    x = "a ""quoted"" \ text" + 1  /* tail */
  catch c = syntax
    call show 'K3', c
  end
  do
    if 1 = 1 then /* here */ x = 'q' + 1; else nop
  catch c = syntax
    call show 'K4', c
  end
  return

deep: procedure
  use arg n
  do
    if n > 0 then call deep n - 1
    else x = 'z' + 1
  end
  return

blocks: procedure
  do
    do i = 1 to 2
      nop
    end
    x = 1 + 'a'
  catch c = syntax
    call show 'M1', c
    do
      y = 2 + 'b'
    catch d = syntax
      call show 'M2', d
    end
  finally
    do
      y = 3 + 'c'
    catch d = syntax
      call show 'M3', d
    end
  end
  return

raiser: procedure
  use arg n
  do 1
    raise syntax 40.1 array('RAISER')
  end

thrower: procedure
  do 1
    throw syntax 40.1 array('THROWER')
  end

passer: procedure
  do
    call passing
  catch c = syntax
    call show 'P', c
  end
  return

passing: procedure
  signal on syntax
  x = 1 + 'a'
  return
syntax:
  raise propagate

tests: procedure
  use arg n
  m = 0
  do
    if n = 1 then do while yes(m)
      m = m + 1
    end
    if n = 2 then do until m + 'a'
      m = m + 1
    end
    if n = 3 then select
      when m = 1 then nop
      when m + 'b' then nop
      otherwise nop
    end
    if n = 4 then do while yes(m)
      m = m + 1
      if m = 1 then do
        if 1 then iterate
      end
    end
  catch c = syntax
    call show 'S'n, c
  end
  return
yes: procedure
  use arg m
  if m = 0 then return 1
  return 'yes'

novalues: procedure
  signal on novalue
  do 1
    x = unset
  end
  return
novalue:
  call show 'T', condition('O')
  return

halting: procedure
  do 1
    raise halt return
  end

finals: procedure
  do
    call halting
  finally
    say 'U finally'
  end
  return

::routine ext
  use arg n
  signal on syntax
  if n > 0 then return ext(n - 1)
  do 1
    return 1 / n
  end
syntax:
  call lines condition('O')
  return 'trapped'
::routine lines
  use arg c
  say 'F' c~code 'at' c~position
  do l over c~traceback
    say 'F ['l']'
  end
::routine strings
  do 1
    interpret "x = 1; do; y = x + 'a'; end"
  end
::routine raising
  if 1 then do
    raise syntax 40.1 array('RAISING')
  end
::class r
::method outer
  do 1
    self~middle('q')
  end
::method middle
  use arg v
  loop k = 1 to 3
    nop
  end
  if 1 then
    y = v + 1
::method raiser
  do 1
    raise syntax 40.1 array('M')
  end
::method thrower
  do 1
    throw syntax 40.1 array('M')
  end
::method halting
  do 1
    raise halt
  end
::method nometh
  do 1
    raise nomethod description 'M' additional ('X') return
  end
::method passing
  signal on syntax
  do 1
    x = 1 + 'a'
  end
syntax:
  raise propagate
::method trapping
  signal on syntax
  do 1
    self~middle('q')
  end
  return 'not trapped'
syntax:
  call lines condition('O')
  return 'trapped'
::class cmp mixinclass comparator
::method compare
  use arg l, r
  if l > 0 then
    return l~nosuch(r)
