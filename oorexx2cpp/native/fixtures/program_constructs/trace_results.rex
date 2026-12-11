/* TRACE A, R, L, C in compiled code: the clauses (*-*), results (>>>), keyword results (>K>), labels, commands and the
   entry and end of methods and routines (>I>, <I<), as the interpreter traces them (RexxActivation::traceClause,
   traceValue, traceTaggedValue, traceEntryOrExit). Was 98.900 "would produce trace output". One case per argument;
   each traces in a routine of its own. Claude (Opus 5.5), 2026-12-11. */
parse arg case
select case case
  when 'A' then call clauses        /* assignments, SAY, NOP, labels, continued clauses, ';' and comments */
  when 'B' then call ifs            /* IF / THEN / ELSE, a DO block as the branch, a condition list */
  when 'C' then call loops          /* DO / LOOP forms: TO BY FOR, WHILE, UNTIL, COUNTER, OVER, ITERATE, LEAVE */
  when 'D' then call selects        /* SELECT, SELECT CASE, OTHERWISE */
  when 'E' then call calls          /* CALL, RETURN, functions, PROCEDURE, USE ARG, expression lists */
  when 'F' then call parses         /* PARSE VALUE / VAR / ARG / UPPER / LOWER / VERSION / SOURCE, patterns */
  when 'G' then call others         /* NUMERIC, QUEUE / PUSH / PULL, SIGNAL VALUE, ADDRESS, RAISE */
  when 'H' then call blocks         /* CATCH and FINALLY clauses: the clause taken, FINALLY, the END */
  when 'I' then call commands       /* TRACE C and R: commands, their values and RC */
  when 'J' then call invocations    /* a method or routine whose first instruction turns tracing on: >I> and <I< */
  when 'K' then call settings       /* TRACE A, L, OFF, TRACE VALUE, TRACE() */
  when 'L' then call quirks         /* the indentation as RexxActivation keeps it: one less after a loop that ran twice */
  when 'M' then call quirksTop      /* the same at indentation 0 (unindent stops at 0, unindentTwice at 1) */
  otherwise say 'case?' case
end
say 'end' case
exit

clauses:
  trace r
  a = 1; b = 2   -- comment
  c = 3 /* c */ ; d = a + b
  x = 'a' ,
      || 'b'
  say x c
  nop
lab: nop
lab2:; say 'there'
  say
  return

ifs:
  trace r
  a = 1
  if a = 1 then say 'one'
  else say 'other'
  if a = 2 then do
    say 'two'
  end
  else nop
  if a = 1
    then say 'y'; else nop
  if a = 1, a < 2 then say 'list'
  if a = 1, a > 2 then nop
  if a = 1 then if a = 2 then nop; else say 'inner else'
  return

loops:
  trace r
  do i = 1 to 2
    b = i * 2
  end
  do 2; nop; end
  do; nop; end
  do j = 3 to 1 by -1 while j > 1
    nop
  end
  do k = 1 until k >= 2
    if k = 1 then iterate
    say k
  end
  do counter c 2
    nop
  end
  do x over .array~of('p', 'q') for 1
    say x
  end
  loop m = 1 for 3
    if m = 2 then leave
  end
  do while c < 3, c > 0
    c = c + 1
  end
  loop
    leave
  end
  return

selects:
  trace r
  a = 1
  select
    when a = 2 then say 'w2'
    when a = 1 then say 'w1'
    otherwise nop
  end
  select
    when a = 3 then nop
    otherwise
      say 'other'
      nop
  end
  select case a
    when 2, 1 then say 'case'
    otherwise nop
  end
  select
    when a = 1 then do
      nop
    end
  end
  return

calls:
  trace r
  call sub 5
  x = f(3)
  call sub2
  call sub3 'a'
  call sub3
  e = (1, 2)
  return

parses:
  trace r
  parse value 'abc' with x, y
  parse value 'abcdef' with 3 a +2 b =1 c -1 d .
  parse arg p1, p2
  parse upper value 'Hi there' with u v
  parse lower var u l
  parse source src
  d = 'b'
  t = 2
  parse value 'abc' with x1 (d) x2 >1 x3 <1 x4
  parse value 5678 with =(t) +1 r
  return

others:
  trace r
  numeric digits 12
  numeric fuzz 1
  numeric form engineering
  numeric form value 'SCIENTIFIC'
  numeric digits
  queue 'q1'
  push 'p1'
  parse pull v
  pull w
  signal value 'THERE'
  nop
there:
  address command
  address
  address
  address value 'COM' || 'MAND'
  call raiseSyntax
  call raiser 'a'
  call raiser
  return

blocks:
  trace r
  do
    x = 1/0
  catch syntax
    nop
  catch error
    nop
  end
  do i = 1 to 2
    nop
  catch syntax
    nop
  end
  do
    x = 1
  finally
    y = 2
  end
  do i = 1 to 2
    nop
  finally
    z = 3
  end
  do
    x = 1/0
  catch c = syntax
    nop
  catch error
    nop
  finally
    nop
  end
  do label blk
    leave blk
  finally
    say 'f'
  end
  select
    when 1 = 2 then nop
    otherwise nop
  catch syntax
    nop
  end
  return

commands:
  trace r
  address command 'true'
  trace c
  address command 'false'
  'exit 3'
  x = 1
  trace r
  address command 'false'
  'true'
  return

invocations:
  call r1
  .MyC~new~m
  .MyC~new~m2
  call r3
  call r4
  return

settings:
  trace a
  a = 1
  say a
  trace l
  b = 2
lab3: nop
  trace value 'R'
  say trace()
  trace off
  say 'quiet'
  return

quirks:
  trace r
  if 1 then do i = 1 to 2
    nop
  end
  nop
  do
    do j = 1 to 2; nop; end
    nop
  end
  nop
  do 2
    do k = 1 to 2; end
  end
  x = 1
  select
    when x = 1 then do m = 1 to 2; end
  end
  nop
  if x = 1 then if x = 1 then do n = 1 to 2; end
  else nop
  nop
  do o = 1 to 2
    if o = 1 then iterate
    do p = 1 to 2; end
    nop
  end
  nop
  return

sub: procedure
  return 6
f: return 2 * 3
sub2: return
sub3: procedure
  use arg p = 'dflt'
  return
raiser: procedure
  use arg p = 'dflt'
  raise error 5 description 'd' return

::routine quirksTop
  trace r
  if 1 then do i = 1 to 2
    nop
  end
  nop
  do
    do j = 1 to 2; nop; end
    nop
  end
  nop
  do 2
    do k = 1 to 2; end
  end
  x = 1
  select
    when x = 1 then do m = 1 to 2; end
  end
  nop
  if x = 1 then if x = 1 then do n = 1 to 2; end
  else nop
  nop
  do
    nop
  end
  return
::routine raiseSyntax
  trace r
  signal on syntax name trapped
  raise syntax 40.1 array('x')
trapped:
  return
::routine r1
  trace r
  say 'r1'
::routine r3
  trace value 'L'
  call lab
  return
lab: return
::routine r4
  a = 1
  trace r
  return a
::class "MyC"
::method m
  trace a
  return 3
::method m2
  expose y
  trace r
  y = 2
